#import "AzaleaHomeViewController.h"
#import "LauncherMenuViewController.h"
#import "LauncherNavigationController.h"
#import "PLProfiles.h"
#import "utils.h"

@interface AzaleaHomeViewController ()
@property(nonatomic, strong) UILabel *profileLabel;
@property(nonatomic, strong) UILabel *versionLabel;
@property(nonatomic, strong) UILabel *jitLabel;
@property(nonatomic, strong) UIStackView *shortcuts;
@property(nonatomic, strong) UIStackView *heading;
@end

@implementation AzaleaHomeViewController

- (instancetype)init {
    if ((self = [super init])) {
        self.title = @"Home";
    }
    return self;
}

- (NSString *)imageName {
    return @"house.fill";
}

- (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = [UIFontMetrics.defaultMetrics scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = color;
    label.numberOfLines = 0;
    return label;
}

- (UIButton *)shortcut:(NSString *)name symbol:(NSString *)symbol action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.backgroundColor = [UIColor colorWithRed:0.16 green:0.13 blue:0.21 alpha:1];
    button.layer.cornerRadius = 14;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.contentEdgeInsets = UIEdgeInsetsMake(14, 8, 14, 8);
    button.tintColor = [UIColor colorWithRed:1 green:0.70 blue:0.81 alpha:1];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    [button setTitle:[@"  " stringByAppendingString:name] forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.titleLabel.numberOfLines = 0;
    button.accessibilityLabel = name;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:50].active = YES;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.085 green:0.065 blue:0.12 alpha:1];
    UIColor *pink = [UIColor colorWithRed:1 green:0.66 blue:0.78 alpha:1];
    UIColor *muted = [UIColor colorWithWhite:0.8 alpha:1];
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:scroll];

    UILabel *wordmark = [self label:@"Azalea" size:32 weight:UIFontWeightHeavy color:pink];
    wordmark.accessibilityTraits = UIAccessibilityTraitHeader;
    self.jitLabel = [self label:nil size:13 weight:UIFontWeightSemibold color:muted];
    self.jitLabel.textAlignment = NSTextAlignmentRight;
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[wordmark, self.jitLabel]];
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 10;

    UILabel *caption = [self label:@"ACTIVE PROFILE" size:11 weight:UIFontWeightBold color:pink];
    self.profileLabel = [self label:nil size:24 weight:UIFontWeightBold color:UIColor.whiteColor];
    self.versionLabel = [self label:nil size:15 weight:UIFontWeightMedium color:muted];
    UIStackView *profile = [[UIStackView alloc] initWithArrangedSubviews:@[caption, self.profileLabel, self.versionLabel]];
    profile.axis = UILayoutConstraintAxisVertical;
    profile.spacing = 5;
    profile.layoutMarginsRelativeArrangement = YES;
    profile.layoutMargins = UIEdgeInsetsMake(16, 20, 16, 20);
    profile.backgroundColor = [UIColor colorWithRed:0.27 green:0.13 blue:0.24 alpha:1];
    profile.layer.cornerRadius = 20;
    profile.layer.cornerCurve = kCACornerCurveContinuous;
    profile.isAccessibilityElement = YES;

    UIButton *profiles = [self shortcut:localize(@"Profiles", nil) symbol:@"square.stack.3d.up.fill" action:@selector(openProfiles)];
    UIButton *controls = [self shortcut:@"Controls" symbol:@"gamecontroller.fill" action:@selector(openControls)];
    UIStackView *actions = [[UIStackView alloc] initWithArrangedSubviews:@[profiles, controls]];
    actions.spacing = 10;
    actions.distribution = UIStackViewDistributionFillEqually;
    self.shortcuts = actions;
    self.heading = header;

    UILabel *credit = [self label:@"Unofficial iOS launcher based on Amethyst" size:12 weight:UIFontWeightRegular color:muted];
    credit.textAlignment = NSTextAlignmentCenter;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[header, profile, actions, credit]];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    [scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *content = scroll.contentLayoutGuide;
    UILayoutGuide *frame = scroll.frameLayoutGuide;
    NSLayoutConstraint *fill = [stack.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-32];
    fill.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16],
        [stack.centerXAnchor constraintEqualToAnchor:frame.centerXAnchor],
        [stack.widthAnchor constraintLessThanOrEqualToConstant:620], fill,
        [content.widthAnchor constraintEqualToAnchor:frame.widthAnchor]
    ]];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(refresh:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(refresh:) name:AzaleaProfileDidChangeNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationItem.leftBarButtonItem = self.splitViewController.displayModeButtonItem;
    self.navigationItem.rightBarButtonItem = [sidebarViewController drawAccountButton];
    [self refresh:nil];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    BOOL narrow = self.view.safeAreaLayoutGuide.layoutFrame.size.width < 340 ||
        UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    UILayoutConstraintAxis axis = narrow ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    if (self.shortcuts.axis != axis) {
        self.shortcuts.axis = axis;
        self.heading.axis = axis;
        self.heading.alignment = narrow ? UIStackViewAlignmentLeading : UIStackViewAlignmentCenter;
    }
}

- (void)refresh:(NSNotification *)note {
    PLProfiles *profiles = PLProfiles.current;
    NSString *version = profiles.selectedProfile[@"lastVersionId"];
    self.profileLabel.text = profiles.selectedProfileName ?: @"Choose a profile";
    if ([version isEqualToString:@"latest-release"]) version = @"Latest release";
    if ([version isEqualToString:@"latest-snapshot"]) version = @"Latest snapshot";
    self.versionLabel.text = version.length ? version : @"Open Profiles to get started";
    self.profileLabel.superview.accessibilityLabel = [NSString stringWithFormat:@"Active profile, %@, %@", self.profileLabel.text, self.versionLabel.text];
    BOOL ready = isJITEnabled(false);
    self.jitLabel.text = ready ? @"JIT active" : @"JIT required";
    self.jitLabel.textColor = ready ? [UIColor colorWithRed:0.55 green:0.94 blue:0.75 alpha:1] : UIColor.systemOrangeColor;
}

- (void)openProfiles {
    [sidebarViewController showProfiles];
}

- (void)openControls {
    [(LauncherNavigationController *)self.navigationController enterCustomControls];
}

@end
