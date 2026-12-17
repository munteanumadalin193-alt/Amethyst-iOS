#import <UIKit/UIKit.h>

@interface KeyboardInput : NSObject

+ (void)initKeycodeTable;
+ (void)releaseHardwareKeys;
+ (BOOL)sendKeyEvent:(UIKey *)key down:(BOOL)isDown;

@end
