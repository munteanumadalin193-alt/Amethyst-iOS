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

// Reuse the launcher actions, excluding navigation and the client menu itself.
static const int clientItems[] = {4, 8, 6, 7, 9, 10, 11, 12, 13, 14, 15};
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
        @"Floating client button", @"Mod shortcut (Right Shift)"];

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
    button.accessibilityHint = @"Opens Azalea features. Drag to reposition.";
    [button setImage:[UIImage systemImageNamed:@"gamecontroller.fill"] forState:UIControlStateNormal];
    [button addTarget:self action:@selector(pressClientShortcut) forControlEvents:UIControlEventTouchUpInside];
    [button addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(moveClientShortcut:)]];
    [self.rootView addSubview:button];
    self.clientShortcut = button;
    [self layoutClientShortcut];
}

- (void)dismissClientMenu {
    [self.clientMenu.superview removeFromSuperview];
    self.clientMenu = nil;
}

- (void)layoutClientMenu {
    if (!self.clientMenu) return;
    CGRect safe = UIEdgeInsetsInsetRect(self.view.bounds, self.view.safeAreaInsets);
    CGFloat width = MIN(344, MAX(0, safe.size.width - 32));
    CGFloat height = MIN(52 + self.clientMenu.rowHeight * (sizeof(clientItems)/sizeof(clientItems[0])),
                         MAX(0, safe.size.height - 24));
    self.clientMenu.frame = CGRectMake(CGRectGetMidX(safe) - width/2,
                                       CGRectGetMidY(safe) - height/2, width, height);
}

- (void)pressClientShortcut {
    if (self.clientMenu) return;
    // Keep the game view in place. The shade consumes taps outside the panel.
    UIControl *shade = [[UIControl alloc] initWithFrame:self.view.bounds];
    shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    shade.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.45];
    shade.accessibilityViewIsModal = YES;
    [shade addTarget:self action:@selector(dismissClientMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:shade];

    UITableView *menu = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.clientMenu = menu;
    menu.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    menu.layer.cornerRadius = 18;
    menu.rowHeight = 52;
    menu.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    menu.dataSource = self;
    menu.delegate = self;
    [shade addSubview:menu];
    [self layoutClientMenu];

    UIButton *header = [UIButton buttonWithType:UIButtonTypeSystem];
    header.frame = CGRectMake(0, 0, menu.bounds.size.width, 52);
    header.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    [header setTitle:@"Azalea Client     ×" forState:UIControlStateNormal];
    header.accessibilityLabel = @"Close Azalea Client";
    [header addTarget:self action:@selector(dismissClientMenu) forControlEvents:UIControlEventTouchUpInside];
    menu.tableHeaderView = header;
    [menu reloadData];
    [menu flashScrollIndicators];
}

- (void)setGameZoom:(BOOL)zoom {
    self.clientZoomed = zoom;
    // SDL embeds its own Metal view alongside GameSurfaceView. Magnify the
    // shared viewport around its center without changing SDL drawable dimensions.
    BOOL external = self.surfaceView.superview != self.touchView;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.touchView.layer.sublayerTransform = zoom && !external
        ? CATransform3DMakeScale(2, 2, 1) : CATransform3DIdentity;
    self.surfaceView.transform = zoom && external ? CGAffineTransformMakeScale(2, 2)
                                                  : CGAffineTransformIdentity;
    [CATransaction commit];
}

// SDL can attach a Metal descendant after the launcher surface has been created.
static CAMetalLayer *frontMetalLayer(UIView *view) {
    if (view.hidden || view.alpha == 0) return nil;
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        CAMetalLayer *layer = frontMetalLayer(child);
        if (layer) return layer;
    }
    return [view.layer isKindOfClass:CAMetalLayer.class] ? (CAMetalLayer *)view.layer : nil;
}

- (BOOL)applyMetalHUD:(BOOL)visible {
    if (@available(iOS 16, tvOS 16, *)) {
        CAMetalLayer *layer = frontMetalLayer(self.touchView) ?: frontMetalLayer(self.surfaceView);
        if (!layer) return NO;
        if (layer != self.surfaceView.layer && [self.surfaceView.layer isKindOfClass:CAMetalLayer.class]) {
            ((CAMetalLayer *)self.surfaceView.layer).developerHUDProperties = nil;
        }
        layer.developerHUDProperties = visible ? @{@"mode": @"default"} : nil;
        return YES;
    }
    return NO;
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
    if (tableView == self.clientMenu) return sizeof(clientItems)/sizeof(clientItems[0]);
    return self.menuArray.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"cell"];

    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"cell"];
    }
    cell.backgroundColor = UIColor.systemFillColor;

    NSInteger row = tableView == self.clientMenu ? clientItems[indexPath.row] : indexPath.row;
    cell.textLabel.text = row < 4 ? localize(self.menuArray[row], nil) : self.menuArray[row];
    cell.textLabel.adjustsFontSizeToFitWidth = YES;
    cell.detailTextLabel.text = row == 4 ? @"F3 + B" : row == 5 ? @"Open Azalea features" :
        row == 15 ? @"Requires a compatible client mod" : row == 8 && !isGrabbing ? @"Available in gameplay" : nil;
    BOOL enabled = (row == 6 && self.sprintLocked) || (row == 7 && self.sneakLocked) ||
        (row == 8 && self.clientZoomed) ||
        (row == 9 && self.inputHUD && !self.inputHUD.hidden) ||
        (row == 10 && getPrefBool(@"video.performance_hud")) ||
        (row == 14 && [NSUserDefaults.standardUserDefaults boolForKey:@"azalea.client.enabled"]);
    cell.accessoryType = enabled ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    int item = (int)indexPath.row;
    if (tableView == self.clientMenu) {
        item = clientItems[item];
        [self dismissClientMenu];
    }
    [self didSelectMenuItem:item];
}

- (void)releaseOverlayKeys {
    if (self.sprintLocked) AZLockKey(GLFW_KEY_LEFT_CONTROL, NO);
    if (self.sneakLocked) AZLockKey(GLFW_KEY_LEFT_SHIFT, NO);
    self.sprintLocked = self.sneakLocked = NO;
    [self setGameZoom:NO];
    [self.menuView reloadData];
    [self.clientMenu reloadData];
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
            [self pressClientShortcut];
            break;
        case 15:
        case 11:
        case 12: {
            int key = item == 15 ? GLFW_KEY_RIGHT_SHIFT : item == 11 ? GLFW_KEY_F5 : GLFW_KEY_F3;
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
            if (isGrabbing) [self setGameZoom:!self.clientZoomed];
            else showDialog(@"2× zoom", @"Resume gameplay before zooming.");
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
            BOOL on = !getPrefBool(@"video.performance_hud");
            if ([self applyMetalHUD:on]) setPrefBool(@"video.performance_hud", on);
            else showDialog(@"Metal FPS HUD", @"Requires a Metal surface on iOS 16 or later.");
            break;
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
