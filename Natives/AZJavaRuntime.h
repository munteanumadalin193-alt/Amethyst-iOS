#pragma once
#import <Foundation/Foundation.h>

// Keep the picker usable with older global and isolated preferences.
// A saved default version and the directory for that version are separate keys.
static inline NSMutableDictionary *AZJavaHomes(NSDictionary *saved) {
    NSMutableDictionary *homes = [@{@"8": @"internal", @"17": @"internal",
                                    @"21": @"internal", @"25": @"internal"} mutableCopy];
    NSMutableDictionary *defaults = [@{@"1_16_5_older": @"8", @"1_17_newer": @"17",
                                       @"execute_jar": @"8"} mutableCopy];
    if ([saved isKindOfClass:NSDictionary.class]) {
        [homes addEntriesFromDictionary:saved];
        if ([saved[@"0"] isKindOfClass:NSDictionary.class]) {
            [defaults addEntriesFromDictionary:saved[@"0"]];
        }
    }
    homes[@"0"] = defaults;
    return homes;
}

static inline NSInteger AZRuntimeMajor(NSString *home) {
    NSString *release = [NSString stringWithContentsOfFile:[home stringByAppendingPathComponent:@"release"]
                                                encoding:NSUTF8StringEncoding error:NULL];
    for (NSString *line in [release componentsSeparatedByString:@"\n"]) {
        NSString *prefix = @"JAVA_VERSION=\"";
        if (![line hasPrefix:prefix]) continue;
        NSString *version = [line substringFromIndex:prefix.length];
        if ([version hasPrefix:@"1."]) version = [version substringFromIndex:2];
        return version.integerValue;
    }
    return 0;
}

static inline BOOL AZUsableJava(NSString *home, NSInteger major) {
    if (AZRuntimeMajor(home) != major) return NO;
    NSString *jli = major == 8 ? @"lib/jli/libjli.dylib" : @"lib/libjli.dylib";
    NSFileManager *fm = NSFileManager.defaultManager;
    return [fm fileExistsAtPath:[home stringByAppendingPathComponent:jli]] &&
           [fm fileExistsAtPath:[home stringByAppendingPathComponent:@"lib/server/libjvm.dylib"]];
}

static inline NSString *AZResolveJava(NSDictionary *saved, NSString *tag, NSInteger minimum,
                                      NSString *bundledRoot, NSString *externalRoot) {
    NSDictionary *homes = AZJavaHomes(saved);
    NSMutableOrderedSet<NSString *> *order = [NSMutableOrderedSet orderedSet];
    id preferred = homes[@"0"][tag];
    if ([preferred respondsToSelector:@selector(integerValue)]) {
        [order addObject:@([preferred integerValue]).stringValue];
    }
    NSArray *keys = [homes.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [a compare:b options:NSNumericSearch];
    }];
    [order addObjectsFromArray:keys];
    for (NSString *key in order) {
        NSInteger major = key.integerValue;
        if (major <= 0 || major < minimum) continue;
        NSString *folder = homes[key];
        if ([folder isKindOfClass:NSString.class] && folder.length &&
            ![folder isEqualToString:@"internal"] && [folder isEqualToString:folder.lastPathComponent]) {
            NSString *external = [externalRoot stringByAppendingPathComponent:folder];
            if (AZUsableJava(external, major)) return external;
        }
        // A missing or stale mapping must never send a Java 25 game to Java 21.
        NSString *name = [NSString stringWithFormat:@"java-%ld-openjdk", (long)major];
        NSString *internal = [bundledRoot stringByAppendingPathComponent:name];
        if (AZUsableJava(internal, major)) return internal;
    }
    return nil;
}
