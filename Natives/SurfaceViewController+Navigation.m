#import "ios_uikit_bridge.h"
#include "glfw_keycodes.h"
#import <QuartzCore/CAMetalLayer.h>
#import "CustomControlsViewController.h"
#import "LauncherPreferences.h"
#import "LauncherPreferencesViewController.h"
#import "PLProfiles.h"
#import "SurfaceViewController.h"
#import "utils.h"

@implementation SurfaceViewController(Navigation)

static UIView *menuSwipeView;
- (void)initCategory_Navigation {
    UIPanGestureRecognizer *menuPanGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleRightEdge:)];
    menuPanGesture.delegate = self;

    UIView *menuSwipeLineView = [[UIView alloc] initWithFrame:CGRectMake(11.0, self.view.frame.size.height/2 - 100.0, 8.0, 200.0)];
    menuSwipeLineView.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    menuSwipeLineView.backgroundColor = UIColor.whiteColor;
    menuSwipeLineView.layer.cornerRadius = 4;
    menuSwipeLineView.userInteractionEnabled = NO;

    UIView *menuSwipeView = [[UIView alloc] initWithFrame:CGRectMake(self.view.frame.size.width, 0, 30.0, self.view.frame.size.height)];
    menuSwipeView.autoresizingMask = UIViewAutoresizingFlexibleHeight | UIViewAutoresizingFlexibleLeftMargin;
    menuSwipeView.backgroundColor = [UIColor colorWithRed:0 green:0 blue:0 alpha:0.1];
    [menuSwipeView addGestureRecognizer:menuPanGesture];
    [menuSwipeView addSubview:menuSwipeLineView];
    [self.rootView addSubview:menuSwipeView];

    self.menuArray = @[@"game.menu.force_close", @"game.menu.log_output", @"game.menu.custom_controls", @"Settings",
        @"Hitboxes", @"Client menu", @"Sprint lock", @"Sneak lock", @"2× zoom",
        @"Keystrokes", @"Metal FPS HUD", @"Perspective", @"Debug screen", @"Skin & cape",
        @"Floating client button"];

    self.menuView = [[UITableView alloc] initWithFrame:CGRectMake(self.view.frame.size.width + 30.0, 0, 
        self.view.frame.size.width * 0.3 - 36.0 * 0.7, self.view.frame.size.height)];

    //menuView.backgroundColor = [UIColor colorWithRed:240.0/255.0 green:240.0/255.0 blue:240.0/255.0 alpha:1];
    self.menuView.dataSource = self;
    self.menuView.delegate = self;
    self.menuView.hidden = YES;
    self.menuView.layer.cornerRadius = 12;
    self.menuView.scrollEnabled = YES;
    self.menuView.separatorInset = UIEdgeInsetsZero;
    [self.view addSubview:self.menuView];
}

- (void)setupCategory_Navigation {
    self.edgeGesture = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleRightEdge:)];
    self.edgeGesture.edges = UIRectEdgeRight;
    self.edgeGesture.delegate = self;
    [self.touchView addGestureRecognizer:self.edgeGesture];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.bounds = CGRectMake(0, 0, 48, 48);
    button.layer.cornerRadius = 16;
    button.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.6];
    button.tintColor = UIColor.whiteColor;
    button.accessibilityLabel = @"Client menu";
    button.accessibilityHint = @"Sends Right Shift to a compatible client mod. Drag to reposition.";
    [button setImage:[UIImage systemImageNamed:@"gamecontroller.fill"] forState:UIControlStateNormal];
    [button addTarget:self action:@selector(pressClientShortcut) forControlEvents:UIControlEventTouchUpInside];
    [button addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(moveClientShortcut:)]];
    [self.rootView addSubview:button];
    self.clientShortcut = button;
    [self layoutClientShortcut];
}

- (void)pressClientShortcut {
    CallbackBridge_nativeSendKey(GLFW_KEY_RIGHT_SHIFT, 0, 1, 0);
    CallbackBridge_nativeSendKey(GLFW_KEY_RIGHT_SHIFT, 0, 0, 0);
}

- (CGRect)shortcutArea {
    return CGRectInset(UIEdgeInsetsInsetRect(self.view.bounds, self.view.safeAreaInsets), 26, 26);
}

- (void)layoutClientShortcut {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    self.clientShortcut.hidden = !isGrabbing || ![defaults boolForKey:@"azalea.client.enabled"];
    CGRect area = [self shortcutArea];
    CGPoint p = CGPointFromString([defaults stringForKey:@"azalea.client.position"] ?: @"{0, 0.32}");
    self.clientShortcut.center = CGPointMake(area.origin.x + area.size.width*p.x,
                                             area.origin.y + area.size.height*p.y);
}

- (void)moveClientShortcut:(UIPanGestureRecognizer *)sender {
    CGRect area = [self shortcutArea];
    if (CGRectIsEmpty(area)) return;
    CGPoint point = [sender locationInView:self.rootView];
    point.x = MAX(CGRectGetMinX(area), MIN(point.x, CGRectGetMaxX(area)));
    point.y = MAX(CGRectGetMinY(area), MIN(point.y, CGRectGetMaxY(area)));
    self.clientShortcut.center = point;
    if (sender.state == UIGestureRecognizerStateEnded) {
        CGPoint unit = CGPointMake((point.x-area.origin.x)/area.size.width,
                                   (point.y-area.origin.y)/area.size.height);
        [NSUserDefaults.standardUserDefaults setObject:NSStringFromCGPoint(unit) forKey:@"azalea.client.position"];
    }
}

static CGPoint lastCenterPoint;
- (void)animateMenuScale:(CGFloat)scale duration:(CGFloat)duration {
    CGFloat centerX = self.rootView.bounds.size.width / 2;
    CGFloat centerY = self.rootView.bounds.size.height / 2;
    [UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        lastCenterPoint.x = centerX * scale;
        self.rootView.center = CGPointMake(lastCenterPoint.x, centerY);
        self.rootView.transform = CGAffineTransformScale(CGAffineTransformIdentity, scale, scale);
        self.menuView.transform = CGAffineTransformScale(CGAffineTransformIdentity, (1.1-scale)*2.5, (1.1-scale)*2.5);
        self.menuView.frame = CGRectMake(self.rootView.frame.size.width, self.rootView.frame.origin.y, self.menuView.frame.size.width, MIN(self.menuView.contentSize.height, self.view.safeAreaLayoutGuide.layoutFrame.size.height * 0.88));
    } completion:^(BOOL finished) {
        self.menuView.hidden = scale == 1.0;
        [self setNeedsUpdateOfHomeIndicatorAutoHidden];
        [self setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
        [self setNeedsStatusBarAppearanceUpdate];
    }];
}

- (void)handleRightEdge:(UIPanGestureRecognizer *)sender {
    if (lastCenterPoint.y == 0) {
        lastCenterPoint.x = self.rootView.center.x;
        lastCenterPoint.y = 1;
    }

    CGFloat centerX = self.rootView.bounds.size.width / 2;
    CGFloat centerY = self.rootView.bounds.size.height / 2;

    CGPoint translation = [sender translationInView:sender.view];

    if (sender.state == UIGestureRecognizerStateBegan) {
        self.menuView.hidden = NO;
    } else if (sender.state == UIGestureRecognizerStateChanged) {
        self.rootView.center = CGPointMake(lastCenterPoint.x + translation.x/2, centerY + translation.y/10.0);
        CGFloat scale = MAX(0.7, self.rootView.center.x / centerX);
        self.rootView.transform = CGAffineTransformScale(CGAffineTransformIdentity, scale, scale);

        self.menuView.frame = CGRectMake(self.rootView.frame.size.width, self.rootView.frame.origin.y, self.menuView.frame.size.width,  MIN(self.menuView.contentSize.height, self.view.safeAreaLayoutGuide.layoutFrame.size.height * 0.88));
        // scale is in range of 0.7-1
        // 1.1 - scale produces in range of 0.4-0.1
        // result in transform scale range of 1-0.25
        self.menuView.transform = CGAffineTransformScale(CGAffineTransformIdentity, (1.1-scale)*2.5, (1.1-scale)*2.5);
    } else {
        CGPoint velocity = [sender velocityInView:sender.view];
        CGFloat scale = (velocity.x >= 0) ? 1 : 0.7;

        // calculate duration to produce smooth movement
        // FIXME: any better way?
        CGFloat duration = fabs(self.rootView.center.x - centerX * scale) / centerX + 0.1;
        duration = MIN(0.4, duration);
        //(110 - MIN(100, fabs(velocity.x))) / 100

        [self animateMenuScale:scale duration:duration];
    }
}

- (void)actionForceClose {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:nil
        message:localize(@"game.menu.confirm.force_close", nil)
        preferredStyle:UIAlertControllerStyleAlert];

    UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:localize(@"Cancel", nil) style:UIAlertActionStyleDefault handler:nil];
    [alert addAction:cancelAction];

    UIAlertAction* okAction = [UIAlertAction actionWithTitle:localize(@"OK", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction * action) {
        [UIView animateWithDuration:0.4 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
            self.rootView.center = CGPointMake(self.rootView.bounds.size.width/-2, self.rootView.center.y);
            self.menuView.frame = CGRectMake(self.view.frame.size.width, 0, 0, 0);
        } completion:^(BOOL finished) {
            if (fatalExitGroup == nil) {
                exit(0);
            } else {
                dispatch_group_leave(fatalExitGroup);
            }
        }];
    }];
    [alert addAction:okAction];

    [self presentViewController:alert animated:YES completion:nil];
}

- (void)actionOpenCustomControls {
    [self animateMenuScale:1 duration:0.5];
    [self.ctrlView removeAllButtons];
    CustomControlsViewController *vc = [[CustomControlsViewController alloc] init];
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    vc.setDefaultCtrl = ^(NSString *name){
        if (PLProfiles.current.selectedProfile[@"defaultTouchCtrl"]) {
            // Save default to current profile
            PLProfiles.current.selectedProfile[@"defaultTouchCtrl"] = name;
        } else {
            // Save default to preferences
            setPrefObject(@"control.default_ctrl", name);
        }
    };
    vc.getDefaultCtrl = ^{
        return [PLProfiles resolveKeyForCurrentProfile:@"defaultTouchCtrl"];
    };
    [self presentViewController:vc animated:NO completion:nil];
}

- (void)actionOpenPreferences {
    LauncherPreferencesViewController *vc = [[LauncherPreferencesViewController alloc] init];
    [self presentViewController:vc animated:YES completion:nil];
}

- (void)actionOpenNavigationMenu {
    BOOL opening = self.menuView.hidden;
    if (opening) {
        self.menuView.hidden = NO;
        [self.menuView layoutIfNeeded];
    }
    [self animateMenuScale:opening ? 0.7 : 1 duration:0.2];
}

- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures {
    if (!self.menuView.hidden) {
        return 0;
    }
    return UIRectEdgeBottom | UIRectEdgeRight;
}

- (BOOL)prefersHomeIndicatorAutoHidden {
    return self.menuView.hidden &&
        getPrefBool(@"debug.debug_hide_home_indicator");
}

- (BOOL)prefersStatusBarHidden {
    return self.menuView.hidden;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.menuArray.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"cell"];

    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"cell"];
    }
    cell.backgroundColor = UIColor.systemFillColor;

    NSInteger row = indexPath.row;
    cell.textLabel.text = row < 4 ? localize(self.menuArray[row], nil) : self.menuArray[row];
    cell.textLabel.adjustsFontSizeToFitWidth = YES;
    cell.detailTextLabel.text = row == 4 ? @"F3 + B" : row == 5 ? @"Right Shift · mod" : nil;
    BOOL enabled = (row == 6 && self.sprintLocked) || (row == 7 && self.sneakLocked) ||
        (row == 8 && !CGAffineTransformIsIdentity(self.surfaceView.transform)) ||
        (row == 9 && self.inputHUD && !self.inputHUD.hidden) ||
        (row == 10 && getPrefBool(@"video.performance_hud")) ||
        (row == 14 && [NSUserDefaults.standardUserDefaults boolForKey:@"azalea.client.enabled"]);
    cell.accessoryType = enabled ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    [self didSelectMenuItem:indexPath.row];
}

- (void)releaseOverlayKeys {
    if (self.sprintLocked) AZLockKey(GLFW_KEY_LEFT_CONTROL, NO);
    if (self.sneakLocked) AZLockKey(GLFW_KEY_LEFT_SHIFT, NO);
    self.sprintLocked = self.sneakLocked = NO;
    self.surfaceView.transform = CGAffineTransformIdentity;
    [self.menuView reloadData];
}

- (void)didSelectMenuItem:(int)item {
    switch (item) {
        case 0:
            [self actionForceClose];
            break;
        case 1:
            [self.logOutputView actionToggleLogOutput];
            break;
        case 2:
            [self actionOpenCustomControls];
            break;
        case 3:
            [self actionOpenPreferences];
            break;
        case 4: {
            // Let both SDL's held state and GLFW's key buffer see F3 during B.
            CallbackBridge_nativeSendKey(GLFW_KEY_F3, 0, 1, 0);
            CallbackBridge_nativeSendKey(GLFW_KEY_B, 0, 1, 0);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100*NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                CallbackBridge_nativeSendKey(GLFW_KEY_B, 0, 0, 0);
                CallbackBridge_nativeSendKey(GLFW_KEY_F3, 0, 0, 0);
            });
            break;
        }
        case 5:
        case 11:
        case 12: {
            int key = item == 5 ? GLFW_KEY_RIGHT_SHIFT : item == 11 ? GLFW_KEY_F5 : GLFW_KEY_F3;
            CallbackBridge_nativeSendKey(key, 0, 1, 0);
            CallbackBridge_nativeSendKey(key, 0, 0, 0);
            break;
        }
        case 6:
            self.sprintLocked = !self.sprintLocked;
            AZLockKey(GLFW_KEY_LEFT_CONTROL, self.sprintLocked);
            break;
        case 7:
            self.sneakLocked = !self.sneakLocked;
            AZLockKey(GLFW_KEY_LEFT_SHIFT, self.sneakLocked);
            break;
        case 8:
            if (isGrabbing) self.surfaceView.transform = CGAffineTransformIsIdentity(self.surfaceView.transform)
                ? CGAffineTransformMakeScale(2, 2) : CGAffineTransformIdentity;
            break;
        case 9:
            if (!self.inputHUD) {
                UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(24, 24, 1, 1)];
                label.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightBold];
                label.textColor = UIColor.whiteColor;
                label.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.65];
                label.userInteractionEnabled = NO;
                self.inputHUD = label;
                [self.rootView addSubview:label];
            } else self.inputHUD.hidden = !self.inputHUD.hidden;
            break;
        case 10: {
            if (@available(iOS 16, tvOS 16, *)) {
                if ([self.surfaceView.layer isKindOfClass:CAMetalLayer.class]) {
                    BOOL on = !getPrefBool(@"video.performance_hud");
                    setPrefBool(@"video.performance_hud", on);
                    ((CAMetalLayer *)self.surfaceView.layer).developerHUDProperties = on ? @{@"mode":@"default"} : nil;
                    break;
                }
            }
            showDialog(@"Metal FPS HUD", @"Requires a Metal surface on iOS 16 or later.");
            return;
        }
        case 13:
            [self showAppearance];
            return;
        case 14: {
            NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
            [defaults setBool:![defaults boolForKey:@"azalea.client.enabled"] forKey:@"azalea.client.enabled"];
            [self layoutClientShortcut];
            break;
        }
    }
    if (item >= 4) {
        [self.menuView reloadData];
        if (!self.menuView.hidden) [self animateMenuScale:1 duration:0.2];
    }
}

- (void)viewWillTransitionToSize_Navigation:(CGRect)frame {
    if (self.rootView.transform.a != 0) {
        CGFloat centerX = self.rootView.bounds.size.width / 2;
        CGFloat centerY = self.rootView.bounds.size.height / 2;
        self.rootView.center = lastCenterPoint = CGPointMake(centerX * self.rootView.transform.a, centerY);
    }

    self.menuView.frame = CGRectMake(self.rootView.frame.size.width, self.rootView.frame.origin.y,
        frame.size.width*0.3 - 30.0*0.7, MIN(self.menuView.contentSize.height, self.view.safeAreaLayoutGuide.layoutFrame.size.height * 0.88));
}

@end
