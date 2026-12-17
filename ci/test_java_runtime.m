#import "../Natives/AZJavaRuntime.h"
#include <assert.h>

int main(int argc, const char **argv) {
    @autoreleasepool {
        assert(argc == 2);
        NSString *root = [NSString stringWithUTF8String:argv[1]];
        NSString *tag = @"1_17_newer";
        NSString *java25 = [root stringByAppendingPathComponent:@"java-25-openjdk"];
        NSDictionary *old = @{@"0": @{tag: @"21"}, @"8": @"internal",
                              @"17": @"internal", @"21": @"internal"};
        NSMutableDictionary *updated = AZJavaHomes(old);
        assert([updated[@"25"] isEqual:@"internal"]);
        assert([updated[@"0"][tag] isEqual:@"21"]);
        assert([AZResolveJava(old, tag, 25, root, nil) isEqual:java25]);
        assert([AZResolveJava(@{@"0": @{tag: @"25"}}, tag, 25, root, nil) isEqual:java25]);
        assert([AZResolveJava(@{@"25": @"removed"}, tag, 25, root, root) isEqual:java25]);
        assert([AZResolveJava(@{@"25": @"java-21-openjdk"}, tag, 25, root, root) isEqual:java25]);
        assert(AZResolveJava(old, tag, 26, root, nil) == nil);
        assert(AZResolveJava(old, tag, 25, @"/nonexistent", nil) == nil);
        assert(AZRuntimeMajor(AZResolveJava(old, tag, 17, root, nil)) == 21);
        assert(AZRuntimeMajor(AZResolveJava(nil, tag, 17, root, nil)) == 17);
        assert(AZRuntimeMajor(AZResolveJava(nil, @"1_16_5_older", 8, root, nil)) == 8);
        assert(AZRuntimeMajor(AZResolveJava(nil, tag, 20, root, nil)) == 21);
        updated[@"25"] = @"java-25-openjdk";
        assert([AZResolveJava(updated, tag, 25, @"/nonexistent", root) isEqual:java25]);
        NSLog(@"Passed Java runtime selection checks against packaged runtimes");
    }
    return 0;
}
