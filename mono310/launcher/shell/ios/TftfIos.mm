// Newly authored. iOS side of the first-run screen (TftfLauncher.cs / TftfBootstrap.cs, [DllImport("__Internal")]):
// the system document picker for the game files, free space, and the end of the first install (iOS apps cannot
// start themselves again, so the player is asked to reopen the app).
#import <UIKit/UIKit.h>
#include <stdlib.h>
#include <string.h>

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
