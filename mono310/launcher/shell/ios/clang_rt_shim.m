// Newly authored. The two availability helpers that clang emits for @available / __builtin_available. Xcode links them
// from its compiler runtime (libclang_rt.ios.a), which a Linux LLVM does not ship for iOS; xcbuild_lite.py links this instead.
#import <Foundation/Foundation.h>
#include <stdint.h>

int32_t __isOSVersionAtLeast(int32_t major, int32_t minor, int32_t subminor)
{
    NSOperatingSystemVersion v = { major, minor, subminor };
    return [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:v] ? 1 : 0;
}

int32_t __isPlatformVersionAtLeast(uint32_t platform, uint32_t major, uint32_t minor, uint32_t subminor)
{
    (void)platform;      // this binary only runs on iOS
    return __isOSVersionAtLeast((int32_t)major, (int32_t)minor, (int32_t)subminor);
}
