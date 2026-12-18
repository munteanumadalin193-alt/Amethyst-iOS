#import "../Natives/AzaleaLWJGL.h"
#include <assert.h>
int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *libs = @(argv[1]);
        NSDictionary *fabric = @{@"id": @"fabric-loader-0.20.1-26.4"};
        NSDictionary *inherited = @{@"id": @"custom", @"inheritsFrom": @"26.4"};
        NSDictionary *manifest = @{@"libraries": @[@{@"name": @"org.lwjgl:lwjgl-spvc:3.4.3-mojang", @"skip": @YES}]};
        assert(AzaleaNeedsOitPool(fabric));
        assert(AzaleaNeedsOitPool(inherited));
        assert(AzaleaNeedsOitPool(@{@"id": @"26.4"}));
        assert(!AzaleaNeedsOitPool(@{@"id": @"26.40"}));
        assert(!AzaleaNeedsOitPool(@{@"id": @"fabric-loader-0.20.1-26.4.1"}));
        assert(!AzaleaNeedsOitPool(@{@"id": @"custom-26.4", @"inheritsFrom": @"1.21.4"}));
        assert(!AzaleaNeedsOitPool(@"installer.jar"));
        assert(AzaleaNeedsModernLWJGL(fabric));
        assert(AzaleaNeedsModernLWJGL(inherited));
        assert(AzaleaNeedsModernLWJGL(manifest));
        assert(AzaleaNeedsModernLWJGL(@{@"id": @"26.4"}));
        assert(!AzaleaNeedsModernLWJGL(@"installer.jar"));
        assert(!AzaleaNeedsModernLWJGL(@{@"id": @"fabric-loader-0.16.9-1.21.4"}));
        assert(!AzaleaNeedsModernLWJGL(@{@"id": @"1.12.2"}));
        assert(![NSFileManager.defaultManager fileExistsAtPath:[libs stringByAppendingPathComponent:@"lwjgl.jar"]]);
        for (int i = 0; i < 2; i++) {
            NSString *cp = AzaleaClasspath(libs, i);
            NSString *jar = [cp componentsSeparatedByString:@":"].lastObject;
            assert([jar hasSuffix:(i ? @"lwjgl-341/lwjgl.jar" : @"lwjgl-333/lwjgl.jar")]);
            assert([NSFileManager.defaultManager fileExistsAtPath:jar]);
        }
        NSLog(@"Verified LWJGL classpaths for Fabric 26.4 and legacy profiles");
    }
}
