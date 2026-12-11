// Newly authored. iOS side of the first-run screen (TftfLauncher.cs / TftfBootstrap.cs, [DllImport("__Internal")]):
// the system document picker for the game files, free space, and the end of the first install (iOS apps cannot
// start themselves again, so the player is asked to reopen the app). Also a crash log in Documents/tftf/crash.log.
#import <UIKit/UIKit.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
#include <dlfcn.h>
#include <execinfo.h>
#include <pthread.h>
#include <sys/ucontext.h>
#include <exception>

extern UIViewController* UnityGetGLViewController(void);

enum { kSlots = 3, kIdle = 0, kBusy = 1, kDone = 2, kFailed = 3 };
static volatile int s_state[kSlots];
static NSString* s_name[kSlots];

@interface TftfPickerDelegate : NSObject <UIDocumentPickerDelegate>
@property (nonatomic) int slot;
@property (nonatomic, copy) NSString* destination;
@end

static TftfPickerDelegate* s_delegate;      // the picker keeps only a weak reference

@implementation TftfPickerDelegate
- (void)finish:(int)state name:(NSString*)name
{
    s_name[self.slot] = [name copy];
    s_state[self.slot] = state;
    s_delegate = nil;
}

- (void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls
{
    NSURL* url = urls.firstObject;
    if (url == nil) { [self finish:kIdle name:@""]; return; }
    NSString* name = url.lastPathComponent ?: @"";
    NSString* dest = self.destination;
    int slot = self.slot;
    // Import mode hands over a private copy in the app's temporary folder: move it next to the game data (copy as a fallback).
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [url startAccessingSecurityScopedResource];
        NSFileManager* fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:[dest stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:nil];
        [fm removeItemAtPath:dest error:nil];
        NSError* err = nil;
        BOOL ok = [fm moveItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:&err];
        if (!ok) ok = [fm copyItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:&err];
        if (scoped) [url stopAccessingSecurityScopedResource];
        if (!ok) NSLog(@"[TFTF] could not import %@: %@", name, err);
        dispatch_async(dispatch_get_main_queue(), ^{
            s_name[slot] = [name copy];
            s_state[slot] = ok ? kDone : kFailed;
        });
    });
    s_delegate = nil;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController*)controller
{
    [self finish:kIdle name:@""];
}
@end

static char* HeapString(NSString* s)
{
    const char* u = (s ?: @"").UTF8String;
    return strdup(u ? u : "");      // the IL2CPP marshaller frees returned strings
}

// ---- crash log: Documents/tftf/crash.log (Files app), for reports from players who have no Mac or Xcode.
// Installed when the framework loads, before the engine starts; a later handler (the engine's) replaces it.
static char s_crashPath[1024];
static struct sigaction s_prev[32];

static void CrashWrite(int fd, const char* s) { if (s) write(fd, s, strlen(s)); }

static void CrashHex(int fd, uintptr_t v)
{
    char b[19] = "0x"; int i = 18; b[i] = 0;
    for (int n = 0; n < 16; n++) { b[--i] = "0123456789abcdef"[v & 15]; v >>= 4; }
    write(fd, b, 18);
}

static void CrashTrace(int fd)
{
    void* frames[64];
    int n = backtrace(frames, 64);
    for (int i = 0; i < n; i++)
    {
        Dl_info info;
        CrashHex(fd, (uintptr_t)frames[i]);
        if (dladdr(frames[i], &info) && info.dli_fname)
        {
            const char* slash = strrchr(info.dli_fname, '/');
            CrashWrite(fd, " "); CrashWrite(fd, slash ? slash + 1 : info.dli_fname);
            CrashWrite(fd, " +"); CrashHex(fd, (uintptr_t)frames[i] - (uintptr_t)info.dli_fbase);
            if (info.dli_sname) { CrashWrite(fd, " "); CrashWrite(fd, info.dli_sname); }
        }
        CrashWrite(fd, "\n");
    }
}

static void CrashAddr(int fd, const char* label, uintptr_t a)
{
    Dl_info info;
    CrashWrite(fd, label); CrashHex(fd, a);
    if (a && dladdr((void*)a, &info) && info.dli_fname)
    {
        const char* slash = strrchr(info.dli_fname, '/');
        CrashWrite(fd, " "); CrashWrite(fd, slash ? slash + 1 : info.dli_fname);
        CrashWrite(fd, " +"); CrashHex(fd, a - (uintptr_t)info.dli_fbase);
        if (info.dli_sname) { CrashWrite(fd, " "); CrashWrite(fd, info.dli_sname); }
    }
    CrashWrite(fd, "\n");
}

static volatile int s_crashLock;

static void CrashSignal(int sig, siginfo_t* si, void* ctx)
{
    while (__sync_lock_test_and_set(&s_crashLock, 1)) usleep(1000);     // one thread's report at a time
    int fd = open(s_crashPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0)
    {
        char tname[64] = "";
        pthread_getname_np(pthread_self(), tname, sizeof(tname));
        CrashWrite(fd, "signal "); char num[4] = { (char)('0' + sig / 10), (char)('0' + sig % 10), '\n', 0 }; CrashWrite(fd, num);
        CrashWrite(fd, "thread "); CrashWrite(fd, tname); CrashWrite(fd, pthread_main_np() ? " (main)\n" : "\n");
        CrashWrite(fd, "fault address "); CrashHex(fd, (uintptr_t)(si ? si->si_addr : 0)); CrashWrite(fd, "\n");
#if defined(__arm64__)
        if (ctx)
        {
            const _STRUCT_ARM_THREAD_STATE64& ss = ((ucontext_t*)ctx)->uc_mcontext->__ss;
            CrashAddr(fd, "pc ", (uintptr_t)__darwin_arm_thread_state64_get_pc(ss));
            CrashAddr(fd, "lr ", (uintptr_t)__darwin_arm_thread_state64_get_lr(ss));
            CrashAddr(fd, "fp ", (uintptr_t)__darwin_arm_thread_state64_get_fp(ss));
            for (int r = 0; r < 29; r++)
            {
                char lab[6] = { 'x', (char)('0' + r / 10), (char)('0' + r % 10), ' ', 0 };
                CrashWrite(fd, lab); CrashHex(fd, (uintptr_t)ss.__x[r]); CrashWrite(fd, (r % 4 == 3) ? "\n" : "  ");
            }
            CrashWrite(fd, "\n");
        }
#endif
        CrashTrace(fd);
        close(fd);
    }
    __sync_lock_release(&s_crashLock);
    sigaction(sig, &s_prev[sig], NULL);     // let the previous handler or the system crash report run
    raise(sig);
}

static void CrashException(NSException* e)
{
    NSString* s = [NSString stringWithFormat:@"uncaught %@: %@\n%@\n", e.name, e.reason, [e.callStackSymbols componentsJoinedByString:@"\n"]];
    int fd = open(s_crashPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) { CrashWrite(fd, s.UTF8String); close(fd); }
}

static void CrashTerminate()
{
    int fd = open(s_crashPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) { CrashWrite(fd, "std::terminate\n"); CrashTrace(fd); close(fd); }
    abort();
}

__attribute__((constructor)) static void TftfCrashLogInstall(void)
{
    NSString* docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (docs == nil) return;
    NSString* dir = [docs stringByAppendingPathComponent:@"tftf"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSString* path = [dir stringByAppendingPathComponent:@"crash.log"];
    strlcpy(s_crashPath, path.fileSystemRepresentation, sizeof(s_crashPath));
    // mark each start, so the log shows how far the last run got
    NSString* head = [NSString stringWithFormat:@"--- start %@ (iOS %@)\n", [NSDate date], [UIDevice currentDevice].systemVersion];
    int fd = open(s_crashPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) { CrashWrite(fd, head.UTF8String); close(fd); }
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_sigaction = CrashSignal;
    sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
    static const int sigs[] = { SIGSEGV, SIGBUS, SIGILL, SIGABRT, SIGFPE, SIGTRAP };
    for (int sig : sigs)
        sigaction(sig, &sa, &s_prev[sig]);
    NSSetUncaughtExceptionHandler(CrashException);
    std::set_terminate(CrashTerminate);
}

extern "C" {

void TftfIosPickFile(int slot, const char* destination)
{
    if (slot < 0 || slot >= kSlots || s_state[slot] == kBusy) return;
    s_state[slot] = kBusy;
    NSString* dest = [NSString stringWithUTF8String:destination ?: ""];
    dispatch_async(dispatch_get_main_queue(), ^{
        // APKs, .xapk/.apks/.apkm packages: any file (they have no registered type on iOS)
        UIDocumentPickerViewController* picker =
            [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.item", @"public.data", @"public.content"]
                                                                   inMode:UIDocumentPickerModeImport];
        s_delegate = [TftfPickerDelegate new];
        s_delegate.slot = slot;
        s_delegate.destination = dest;
        picker.delegate = s_delegate;
        picker.allowsMultipleSelection = NO;
        picker.modalPresentationStyle = UIModalPresentationFormSheet;
        UIViewController* root = UnityGetGLViewController();
        if (root == nil) { s_state[slot] = kFailed; s_delegate = nil; return; }
        [root presentViewController:picker animated:YES completion:nil];
    });
}

int TftfIosPickState(int slot)
{
    return slot >= 0 && slot < kSlots ? s_state[slot] : kIdle;
}

char* TftfIosTakePicked(int slot)
{
    if (slot < 0 || slot >= kSlots) return HeapString(@"");
    char* r = HeapString(s_name[slot]);
    if (s_state[slot] != kBusy) s_state[slot] = kIdle;
    return r;
}

long long TftfIosFreeBytes(const char* path)
{
    NSURL* url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path ?: "/"]];
    if (@available(iOS 11.0, *))
    {
        NSNumber* n = nil;
        if ([url getResourceValue:&n forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:nil] && n != nil)
            return n.longLongValue;
    }
    NSDictionary* a = [[NSFileManager defaultManager] attributesOfFileSystemForPath:url.path error:nil];
    NSNumber* f = a[NSFileSystemFreeSize];
    return f != nil ? f.longLongValue : -1;
}

void TftfIosFinishInstall(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController* a = [UIAlertController alertControllerWithTitle:@"Installation complete"
            message:@"Open the app again to start the game. It will close now."
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction*) { exit(0); }]];
        UIViewController* root = UnityGetGLViewController();
        if (root == nil) exit(0);
        [root presentViewController:a animated:YES completion:nil];
    });
}

}
