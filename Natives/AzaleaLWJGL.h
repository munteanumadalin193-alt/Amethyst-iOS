#import <Foundation/Foundation.h>

// Prefer the resolved libraries, which survive the launcher skip flag.
// Custom Fabric profiles can also supply only the inherited game ID.
static inline BOOL AzaleaNeedsModernLWJGL(id target) {
    if (![target isKindOfClass:NSDictionary.class]) return NO;
    for (NSDictionary *library in target[@"libraries"]) {
        NSString *name = library[@"name"];
        if ([name hasPrefix:@"org.lwjgl:lwjgl:3.4."] ||
            [name hasPrefix:@"org.lwjgl:lwjgl-spvc:"] ||
            [name hasPrefix:@"org.lwjgl:lwjgl-sdl:"]) return YES;
    }
    NSString *version = target[@"inheritsFrom"] ?: target[@"id"];
    return [version isKindOfClass:NSString.class] &&
        [version rangeOfString:@"(^|-)26[.][0-9]+" options:NSRegularExpressionSearch].location != NSNotFound;
}

// 26.4's RenderPearl pool omits input attachments used by the OIT subpasses.
static inline BOOL AzaleaNeedsOitPool(id target) {
    if (![target isKindOfClass:NSDictionary.class]) return NO;
    NSString *version = target[@"inheritsFrom"] ?: target[@"id"];
    return [version isKindOfClass:NSString.class] &&
        ([version isEqualToString:@"26.4"] || [version hasSuffix:@"-26.4"]);
}

static inline NSString *AzaleaClasspath(NSString *libs, BOOL modern) {
    NSString *version = modern ? @"341" : @"333";
    NSString *jar = [NSString stringWithFormat:@"%@/lwjgl-%@/lwjgl.jar", libs, version];
    if (!modern && ![NSFileManager.defaultManager fileExistsAtPath:jar]) {
        return [libs stringByAppendingString:@"/*"]; // Other platforms ship the original layout.
    }
    return [NSString stringWithFormat:@"%@/*:%@", libs, jar];
}
