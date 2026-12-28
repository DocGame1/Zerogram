#import <UIKit/UIKit.h>

static NSString *const ZGThemeKey = @"org.zerogram.lite.theme.v1";

static UIColor *ZGColor(uint32_t rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0
                           green:((rgb >> 8) & 255) / 255.0
                            blue:(rgb & 255) / 255.0 alpha:1];
}

static NSArray<NSDictionary *> *ZGThemes(void) {
    return @[
        @{@"name":@"Classic", @"accent":@0x998DAF, @"mode":@0, @"detail":@"Системное оформление"},
        @{@"name":@"ZERO", @"accent":@0xA576FF, @"mode":@2, @"detail":@"Чёрный и фиолетовый"},
        @{@"name":@"Imperior", @"accent":@0x6EABFF, @"mode":@1, @"detail":@"Светлый минимализм"},
        @{@"name":@"Sakura", @"accent":@0xED8EBF, @"mode":@1, @"detail":@"Мягкий розовый"},
        @{@"name":@"Geass", @"accent":@0xE94F5D, @"mode":@2, @"detail":@"Монохром и красный"},
        @{@"name":@"Void", @"accent":@0xC6C7CD, @"mode":@2, @"detail":@"Чёрная палитра"},
        @{@"name":@"Crystal", @"accent":@0x74D1E6, @"mode":@1, @"detail":@"Прохладный голубой"},
        @{@"name":@"Lelouch", @"accent":@0xC9A255, @"mode":@2, @"detail":@"Фиолетовый и золото"},
        @{@"name":@"Light", @"accent":@0x9E7153, @"mode":@1, @"detail":@"Тёплый бумажный тон"},
        @{@"name":@"Misa", @"accent":@0xFF66B0, @"mode":@2, @"detail":@"Чёрно-розовая палитра"},
        @{@"name":@"L", @"accent":@0xA4ADBC, @"mode":@2, @"detail":@"Нейтральный монохром"}
    ];
}

static NSInteger ZGSelected(void) {
    NSInteger value = [[NSUserDefaults standardUserDefaults] integerForKey:ZGThemeKey];
    return value >= 0 && value < (NSInteger)ZGThemes().count ? value : 0;
}

static UIWindow *ZGKeyWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow && window.windowLevel == UIWindowLevelNormal &&
                window.rootViewController) return window;
        }
    }
    return nil;
}

// The reference application has a custom UIWindow / root navigation stack.
// A separate transparent window gives our controls their own UIKit hit-testing;
// outside those controls, touches still go to the underlying messenger window.
@interface ZGOverlayWindow : UIWindow
@property(nonatomic, weak) UIButton *entryButton;
@property(nonatomic) BOOL panelActive;
@end

@implementation ZGOverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return nil;
    if (self.panelActive) return [super hitTest:point withEvent:event];
    UIButton *button = self.entryButton;
    if (!button || button.hidden || !button.enabled) return nil;
    CGPoint local = [button convertPoint:point fromView:self];
    if (![button pointInside:local withEvent:event]) return nil;
    return [button hitTest:local withEvent:event] ?: button;
}
@end

@interface ZGThemePanel : UIViewController
@property(nonatomic, copy) void (^selection)(NSInteger);
@property(nonatomic, copy) void (^closed)(void);
@property(nonatomic, strong) NSMutableArray<UIButton *> *rows;
@property(nonatomic, strong) UILabel *selectedLabel;
@end

@implementation ZGThemePanel

- (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.textColor = color;
    label.numberOfLines = 0;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = ZGColor(0x0F0B17);
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.rows = [NSMutableArray new];

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setTitle:@"Готово" forState:UIControlStateNormal];
    close.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    close.tintColor = ZGColor(0xBB9AFF);
    close.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
    [close.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [close addTarget:self action:@selector(closePanel) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:close];

    [stack addArrangedSubview:[self label:@"Zerogram" size:36 weight:UIFontWeightBold color:UIColor.whiteColor]];
    [stack addArrangedSubview:[self label:@"Настройки · 0.1.1" size:15 weight:UIFontWeightMedium color:ZGColor(0xA99CB8)]];
    self.selectedLabel = [self label:@"" size:17 weight:UIFontWeightSemibold color:ZGColor(0xC6A7FF)];
    [stack addArrangedSubview:self.selectedLabel];
    [stack addArrangedSubview:[self label:@"Оформление и акцент Zerogram. Некоторые экраны базового клиента используют собственные темы." size:13 weight:UIFontWeightRegular color:ZGColor(0xB0A6BE)]];

    [ZGThemes() enumerateObjectsUsingBlock:^(NSDictionary *theme, NSUInteger i, BOOL *stop) {
        UIButton *row = [UIButton buttonWithType:UIButtonTypeSystem];
        row.tag = (NSInteger)i;
        row.layer.cornerRadius = 16;
        row.backgroundColor = ZGColor(0x1C1628);
        row.layer.borderWidth = 1;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        row.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", theme[@"name"], theme[@"detail"]];
        [row addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:68].active = YES;

        UIView *swatch = [UIView new];
        swatch.backgroundColor = ZGColor([theme[@"accent"] unsignedIntValue]);
        swatch.layer.cornerRadius = 16;
        swatch.userInteractionEnabled = NO;
        swatch.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:swatch];
        UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[
            [self label:theme[@"name"] size:17 weight:UIFontWeightSemibold color:UIColor.whiteColor],
            [self label:theme[@"detail"] size:13 weight:UIFontWeightRegular color:ZGColor(0xA99CB8)]
        ]];
        labels.axis = UILayoutConstraintAxisVertical;
        labels.spacing = 4;
        labels.userInteractionEnabled = NO;
        labels.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:labels];
        UIImageView *check = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        check.tag = 100;
        check.tintColor = ZGColor(0xBB9AFF);
        check.userInteractionEnabled = NO;
        check.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:check];
        [NSLayoutConstraint activateConstraints:@[
            [swatch.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14],
            [swatch.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [swatch.widthAnchor constraintEqualToConstant:32],
            [swatch.heightAnchor constraintEqualToConstant:32],
            [labels.leadingAnchor constraintEqualToAnchor:swatch.trailingAnchor constant:12],
            [labels.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor constant:10],
            [labels.bottomAnchor constraintLessThanOrEqualToAnchor:row.bottomAnchor constant:-10],
            [labels.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [labels.trailingAnchor constraintLessThanOrEqualToAnchor:check.leadingAnchor constant:-8],
            [check.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14],
            [check.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [check.widthAnchor constraintEqualToConstant:22],
            [check.heightAnchor constraintEqualToConstant:22]
        ]];
        [self.rows addObject:row];
        [stack addArrangedSubview:row];
    }];

    [stack addArrangedSubview:[self label:@"Основа: Reza 13.5 · Telegram iOS. Независимая экспериментальная модификация." size:12 weight:UIFontWeightRegular color:ZGColor(0xA99CB8)]];
    [self refresh];
}

- (void)pick:(UIButton *)sender {
    [[NSUserDefaults standardUserDefaults] setInteger:sender.tag forKey:ZGThemeKey];
    if (self.selection) self.selection(sender.tag);
    [self refresh];
}

- (void)refresh {
    NSInteger selected = ZGSelected();
    self.selectedLabel.text = [NSString stringWithFormat:@"Активный пресет: %@", ZGThemes()[selected][@"name"]];
    for (UIButton *row in self.rows) {
        BOOL active = row.tag == selected;
        row.layer.borderColor = (active ? ZGColor(0xA576FF) : ZGColor(0x352C42)).CGColor;
        [row viewWithTag:100].hidden = !active;
        row.accessibilityTraits = UIAccessibilityTraitButton | (active ? UIAccessibilityTraitSelected : 0);
    }
}

- (void)closePanel {
    if (self.closed) self.closed();
}
@end

@interface ZGManager : NSObject
@property(nonatomic, weak) UIWindow *window;
@property(nonatomic, strong) UIButton *button;
@property(nonatomic, strong) ZGOverlayWindow *overlayWindow;
@property(nonatomic, strong) ZGThemePanel *panel;
@property(nonatomic, strong) UIColor *originalTint;
@property(nonatomic) UIUserInterfaceStyle originalStyle;
@property(nonatomic) BOOL ownsStyle;
@end

@implementation ZGManager

+ (instancetype)shared {
    static ZGManager *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [ZGManager new]; });
    return instance;
}

- (void)start {
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(attach:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:self selector:@selector(attach:) name:UIWindowDidBecomeKeyNotification object:nil];
    [self attach:nil];
}

- (void)applyTheme {
    if (!self.window) return;
    NSInteger theme = ZGSelected();
    if (theme == 0) {
        if (self.ownsStyle) {
            self.window.tintColor = self.originalTint;
            self.window.overrideUserInterfaceStyle = self.originalStyle;
            self.ownsStyle = NO;
        }
    } else {
        if (!self.ownsStyle) {
            self.originalTint = self.window.tintColor;
            self.originalStyle = self.window.overrideUserInterfaceStyle;
            self.ownsStyle = YES;
        }
        NSDictionary *preset = ZGThemes()[theme];
        self.window.tintColor = ZGColor([preset[@"accent"] unsignedIntValue]);
        self.window.overrideUserInterfaceStyle = (UIUserInterfaceStyle)[preset[@"mode"] integerValue];
    }
    self.button.backgroundColor = ZGColor(0x31204B);
}

- (void)attach:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self attach:nil]; });
        return;
    }
    UIWindow *window = ZGKeyWindow();
    if (!window || !window.windowScene) return;
    if (self.window == window && self.overlayWindow.windowScene == window.windowScene) {
        [self applyTheme];
        return;
    }
    if (self.ownsStyle && self.window) {
        self.window.tintColor = self.originalTint;
        self.window.overrideUserInterfaceStyle = self.originalStyle;
    }
    self.ownsStyle = NO;
    [self closePanel];
    self.overlayWindow.hidden = YES;
    self.overlayWindow = nil;
    self.window = window;

    ZGOverlayWindow *overlay = [[ZGOverlayWindow alloc] initWithWindowScene:window.windowScene];
    overlay.windowLevel = UIWindowLevelNormal + 1;
    overlay.backgroundColor = UIColor.clearColor;
    UIViewController *root = [UIViewController new];
    root.view.backgroundColor = UIColor.clearColor;
    overlay.rootViewController = root;
    self.overlayWindow = overlay;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    self.button = button;
    overlay.entryButton = button;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setTitle:@"Z" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightHeavy];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.layer.cornerRadius = 18;
    button.layer.borderWidth = 1;
    button.layer.borderColor = ZGColor(0xB18AFF).CGColor;
    button.accessibilityLabel = @"Настройки Zerogram";
    button.accessibilityHint = @"Открывает пресеты оформления";
    [button addTarget:self action:@selector(showPanel) forControlEvents:UIControlEventTouchUpInside];
    [root.view addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.leadingAnchor constraintEqualToAnchor:root.view.safeAreaLayoutGuide.leadingAnchor constant:8],
        [button.centerYAnchor constraintEqualToAnchor:root.view.safeAreaLayoutGuide.centerYAnchor],
        [button.widthAnchor constraintEqualToConstant:44],
        [button.heightAnchor constraintEqualToConstant:44]
    ]];
    // Do not steal the key window from the messenger or its keyboard.
    overlay.hidden = NO;
    [self applyTheme];
}

- (void)showPanel {
    if (self.panel || !self.overlayWindow || self.overlayWindow.hidden) return;
    UIViewController *root = self.overlayWindow.rootViewController;
    ZGThemePanel *panel = [ZGThemePanel new];
    __weak ZGManager *weakSelf = self;
    panel.selection = ^(NSInteger index) { [weakSelf applyTheme]; };
    panel.closed = ^{ [weakSelf closePanel]; };
    self.panel = panel;
    self.overlayWindow.panelActive = YES;
    self.button.hidden = YES;
    [root addChildViewController:panel];
    panel.view.translatesAutoresizingMaskIntoConstraints = NO;
    [root.view addSubview:panel.view];
    [NSLayoutConstraint activateConstraints:@[
        [panel.view.leadingAnchor constraintEqualToAnchor:root.view.leadingAnchor],
        [panel.view.trailingAnchor constraintEqualToAnchor:root.view.trailingAnchor],
        [panel.view.topAnchor constraintEqualToAnchor:root.view.topAnchor],
        [panel.view.bottomAnchor constraintEqualToAnchor:root.view.bottomAnchor]
    ]];
    [panel didMoveToParentViewController:root];
    panel.view.accessibilityViewIsModal = YES;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, panel.view);
}

- (void)closePanel {
    ZGThemePanel *panel = self.panel;
    if (!panel) return;
    [panel willMoveToParentViewController:nil];
    [panel.view removeFromSuperview];
    [panel removeFromParentViewController];
    self.panel = nil;
    self.overlayWindow.panelActive = NO;
    self.button.hidden = NO;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.button);
}

@end

__attribute__((constructor))
static void ZGLoad(void) {
    dispatch_async(dispatch_get_main_queue(), ^{ [[ZGManager shared] start]; });
}
