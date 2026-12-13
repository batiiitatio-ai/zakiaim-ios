#import "menu.h"
#import "ZakaAim.h"
#import "aimbot.h"
#import "touch.h"
#import "log.h"

/* ---------------- FOV / target overlay ---------------- */

@interface ZKFOVView : UIView
@end

@implementation ZKFOVView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;
        self.opaque = NO;
    }
    return self;
}

- (void)drawRect:(CGRect)rect {
    ZKConfig *c = ZKConf();
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    CGSize size = self.bounds.size;
    CGPoint center = CGPointMake(size.width * 0.5f, size.height * 0.5f);

    if (c.drawFOV) {
        CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:0 green:1 blue:0.4 alpha:0.85].CGColor);
        CGContextSetLineWidth(ctx, 1.5);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(center.x - c.fov, center.y - c.fov, c.fov * 2, c.fov * 2));
    }

    CGPoint target;
    if (c.drawTarget && zk_game_target_screen(&target)) {
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:1 green:0.15 blue:0.15 alpha:0.95].CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(target.x - 4, target.y - 4, 8, 8));
        CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:1 green:0.15 blue:0.15 alpha:0.6].CGColor);
        CGContextSetLineWidth(ctx, 1.0);
        CGContextStrokeRect(ctx, CGRectMake(target.x - 22, target.y - 34, 44, 68));
    }
}

@end

/* ---------------- menu ---------------- */

@interface ZKMenu () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UIButton *button;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) ZKFOVView *overlay;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *fovValue;
@property (nonatomic, strong) UILabel *smoothValue;
@property (nonatomic, strong) UILabel *distValue;
@property (nonatomic, assign) BOOL panelVisible;
@end

@implementation ZKMenu

+ (instancetype)shared {
    static ZKMenu *m = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ m = [[ZKMenu alloc] init]; });
    return m;
}

/* ---------- helpers ---------- */

static UILabel *zk_label(NSString *text, CGRect frame, CGFloat size, UIColor *color) {
    UILabel *l = [[UILabel alloc] initWithFrame:frame];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
    l.textColor = color ?: [UIColor whiteColor];
    l.backgroundColor = [UIColor clearColor];
    return l;
}

static UISwitch *zk_switch(CGRect frame, BOOL on, int tag, id target, SEL action) {
    UISwitch *s = [[UISwitch alloc] initWithFrame:frame];
    s.on = on;
    s.tag = tag;
    s.transform = CGAffineTransformMakeScale(0.8, 0.8);
    [s addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    return s;
}

static UISlider *zk_slider(CGRect frame, float min, float max, float value, int tag, id target, SEL action) {
    UISlider *s = [[UISlider alloc] initWithFrame:frame];
    s.minimumValue = min;
    s.maximumValue = max;
    s.value = value;
    s.tag = tag;
    [s addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    return s;
}

/* ---------- window ---------- */

- (void)show {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self show]; });
        return;
    }
    if (self.window) {
        self.window.hidden = NO;
        return;
    }

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.windowLevel = UIWindowLevelAlert + 100;
    self.window.backgroundColor = [UIColor clearColor];

    UIViewController *vc = [[UIViewController alloc] init];
    vc.view.backgroundColor = [UIColor clearColor];
    self.window.rootViewController = vc;
    self.window.hidden = NO;

    /* overlay */
    self.overlay = [[ZKFOVView alloc] initWithFrame:self.window.bounds];
    self.overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [vc.view addSubview:self.overlay];

    /* floating button */
    CGFloat bw = 54;
    self.button = [UIButton buttonWithType:UIButtonTypeCustom];
    self.button.frame = CGRectMake(self.window.bounds.size.width - bw - 12, 110, bw, bw);
    self.button.layer.cornerRadius = bw / 2;
    self.button.backgroundColor = [UIColor colorWithRed:0.05 green:0.35 blue:0.9 alpha:0.85];
    self.button.layer.borderWidth = 1.5;
    self.button.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor;
    self.button.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    [self.button setTitle:@"ZK" forState:UIControlStateNormal];
    [self.button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.button addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [self.button addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragButton:)]];
    [vc.view addSubview:self.button];

    [self buildPanel];

    /* زرار التعرف على اللمس: مش بيمنع اللعبة من استقبال اللمس */
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w == self.window) continue;
        UILongPressGestureRecognizer *press =
            [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onPress:)];
        press.minimumPressDuration = 0.0;
        press.cancelsTouchesInView = NO;
        press.delaysTouchesBegan = NO;
        press.delaysTouchesEnded = NO;
        press.allowableMovement = CGFLOAT_MAX;
        [w addGestureRecognizer:press];
        break;
    }

    zk_log(@"Menu: ظهر — اللوج في %@", zk_log_path());
}

- (void)onPress:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) zk_game_set_touch_active(1);
    else if (g.state == UIGestureRecognizerStateEnded ||
             g.state == UIGestureRecognizerStateCancelled ||
             g.state == UIGestureRecognizerStateFailed) zk_game_set_touch_active(0);
}

- (void)dragButton:(UIPanGestureRecognizer *)p {
    CGPoint t = [p translationInView:self.window];
    CGPoint c = self.button.center;
    c.x += t.x;
    c.y += t.y;
    CGSize s = self.window.bounds.size;
    c.x = MAX(30, MIN(s.width - 30, c.x));
    c.y = MAX(60, MIN(s.height - 60, c.y));
    self.button.center = c;
    [p setTranslation:CGPointZero inView:self.window];
}

- (void)togglePanel {
    self.panelVisible = !self.panelVisible;
    self.panel.hidden = !self.panelVisible;
    if (self.panelVisible) [self refreshStatus];
}

/* ---------- panel ---------- */

- (void)buildPanel {
    ZKConfig *c = ZKConf();
    CGFloat w = 322, h = 508;
    CGRect screen = self.window.bounds;
    self.panel = [[UIView alloc] initWithFrame:CGRectMake((screen.size.width - w) / 2,
                                                        (screen.size.height - h) / 2, w, h)];
    self.panel.backgroundColor = [UIColor colorWithRed:0.07 green:0.08 blue:0.11 alpha:0.94];
    self.panel.layer.cornerRadius = 16;
    self.panel.layer.borderWidth = 1;
    self.panel.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.15].CGColor;
    self.panel.hidden = YES;
    [self.window.rootViewController.view addSubview:self.panel];

    CGFloat x = 16;
    CGFloat y = 12;

    UILabel *title = zk_label(@"ZakaAim  1.0", CGRectMake(x, y, w - 32, 24), 18, [UIColor whiteColor]);
    title.font = [UIFont boldSystemFontOfSize:18];
    [self.panel addSubview:title];
    y += 30;

    self.statusLabel = zk_label(@"...", CGRectMake(x, y, w - 32, 40), 11,
                                [UIColor colorWithRed:0.6 green:0.85 blue:1 alpha:1]);
    self.statusLabel.numberOfLines = 2;
    [self.panel addSubview:self.statusLabel];
    y += 44;

    /* enabled */
    [self.panel addSubview:zk_label(@"تشغيل المود", CGRectMake(x, y + 4, 200, 22), 14, nil)];
    [self.panel addSubview:zk_switch(CGRectMake(w - 74, y, 60, 28), c.enabled, 1, self, @selector(onSwitch:))];
    y += 38;

    [self.panel addSubview:zk_label(@"يشتغل بس مع اللمس", CGRectMake(x, y + 4, 200, 22), 14, nil)];
    [self.panel addSubview:zk_switch(CGRectMake(w - 74, y, 60, 28), c.aimOnTouch, 2, self, @selector(onSwitch:))];
    y += 38;

    [self.panel addSubview:zk_label(@"دايرة الـ FOV", CGRectMake(x, y + 4, 200, 22), 14, nil)];
    [self.panel addSubview:zk_switch(CGRectMake(w - 74, y, 60, 28), c.drawFOV, 3, self, @selector(onSwitch:))];
    y += 38;

    [self.panel addSubview:zk_label(@"طريقة التصويب", CGRectMake(x, y, 200, 22), 14, nil)];
    UISegmentedControl *mode = [[UISegmentedControl alloc] initWithItems:@[@"كاميرا", @"لمس"]];
    mode.frame = CGRectMake(x, y + 22, w - 32, 30);
    mode.selectedSegmentIndex = c.aimMode == 1 ? 1 : 0;
    mode.tag = 21;
    [mode addTarget:self action:@selector(onSegment:) forControlEvents:UIControlEventValueChanged];
    [self.panel addSubview:mode];
    y += 60;

    /* FOV slider */
    self.fovValue = zk_label([NSString stringWithFormat:@"%.0f", c.fov], CGRectMake(w - 66, y, 54, 20), 13,
                             [UIColor colorWithRed:0.6 green:0.85 blue:1 alpha:1]);
    self.fovValue.textAlignment = NSTextAlignmentRight;
    [self.panel addSubview:zk_label(@"حجم الـ FOV", CGRectMake(x, y, 180, 20), 13, [UIColor lightGrayColor])];
    [self.panel addSubview:self.fovValue];
    [self.panel addSubview:zk_slider(CGRectMake(x, y + 22, w - 32, 28), 30, 600, c.fov, 11, self, @selector(onSlider:))];
    y += 58;

    /* smooth */
    self.smoothValue = zk_label([NSString stringWithFormat:@"%.0f", c.smooth], CGRectMake(w - 66, y, 54, 20), 13,
                                [UIColor colorWithRed:0.6 green:0.85 blue:1 alpha:1]);
    self.smoothValue.textAlignment = NSTextAlignmentRight;
    [self.panel addSubview:zk_label(@"نعومة التصويب (Smooth)", CGRectMake(x, y, 220, 20), 13, [UIColor lightGrayColor])];
    [self.panel addSubview:self.smoothValue];
    [self.panel addSubview:zk_slider(CGRectMake(x, y + 22, w - 32, 28), 1, 20, c.smooth, 12, self, @selector(onSlider:))];
    y += 58;

    /* bone */
    [self.panel addSubview:zk_label(@"مكان التصويب", CGRectMake(x, y, 200, 20), 13, [UIColor lightGrayColor])];
    UISegmentedControl *bone = [[UISegmentedControl alloc] initWithItems:@[@"راس", @"رقبة", @"صدر"]];
    bone.frame = CGRectMake(x, y + 20, w - 32, 30);
    bone.selectedSegmentIndex = c.bone == 10 ? 0 : (c.bone == 9 ? 1 : 2);
    bone.tag = 22;
    [bone addTarget:self action:@selector(onSegment:) forControlEvents:UIControlEventValueChanged];
    [self.panel addSubview:bone];
    y += 58;

    /* distance */
    self.distValue = zk_label([NSString stringWithFormat:@"%.0f م", c.maxDistance], CGRectMake(w - 76, y, 64, 20), 13,
                              [UIColor colorWithRed:0.6 green:0.85 blue:1 alpha:1]);
    self.distValue.textAlignment = NSTextAlignmentRight;
    [self.panel addSubview:zk_label(@"أقصى مسافة", CGRectMake(x, y, 180, 20), 13, [UIColor lightGrayColor])];
    [self.panel addSubview:self.distValue];
    [self.panel addSubview:zk_slider(CGRectMake(x, y + 22, w - 32, 28), 10, 400, c.maxDistance, 13, self, @selector(onSlider:))];
    y += 58;

    /* buttons */
    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(x, y, 132, 38);
    [save setTitle:@"حفظ وإخفاء" forState:UIControlStateNormal];
    [save setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    save.backgroundColor = [UIColor colorWithRed:0.05 green:0.45 blue:0.95 alpha:1];
    save.layer.cornerRadius = 10;
    [save addTarget:self action:@selector(onSave) forControlEvents:UIControlEventTouchUpInside];
    [self.panel addSubview:save];

    UIButton *check = [UIButton buttonWithType:UIButtonTypeSystem];
    check.frame = CGRectMake(x + 142, y, 78, 38);
    [check setTitle:@"فحص" forState:UIControlStateNormal];
    [check setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    check.backgroundColor = [UIColor colorWithWhite:0.25 alpha:1];
    check.layer.cornerRadius = 10;
    [check addTarget:self action:@selector(onCheck) forControlEvents:UIControlEventTouchUpInside];
    [self.panel addSubview:check];

    UIButton *cls = [UIButton buttonWithType:UIButtonTypeSystem];
    cls.frame = CGRectMake(x + 230, y, 60, 38);
    [cls setTitle:@"مسح" forState:UIControlStateNormal];
    [cls setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    cls.backgroundColor = [UIColor colorWithWhite:0.25 alpha:1];
    cls.layer.cornerRadius = 10;
    [cls addTarget:self action:@selector(onClearLog) forControlEvents:UIControlEventTouchUpInside];
    [self.panel addSubview:cls];

    y += 46;
    UILabel *path = zk_label(@"اللوج: Documents/zk_log.txt", CGRectMake(x, y, w - 32, 18), 10, [UIColor grayColor]);
    [self.panel addSubview:path];
}

- (void)onSwitch:(UISwitch *)s {
    ZKConfig *c = ZKConf();
    if (s.tag == 1) c.enabled = s.on;
    if (s.tag == 2) c.aimOnTouch = s.on;
    if (s.tag == 3) c.drawFOV = s.on;
    [self refresh];
}

- (void)onSlider:(UISlider *)s {
    ZKConfig *c = ZKConf();
    if (s.tag == 11) { c.fov = s.value; self.fovValue.text = [NSString stringWithFormat:@"%.0f", s.value]; }
    if (s.tag == 12) { c.smooth = s.value; self.smoothValue.text = [NSString stringWithFormat:@"%.0f", s.value]; }
    if (s.tag == 13) { c.maxDistance = s.value; self.distValue.text = [NSString stringWithFormat:@"%.0f م", s.value]; }
    [self refresh];
}

- (void)onSegment:(UISegmentedControl *)s {
    ZKConfig *c = ZKConf();
    if (s.tag == 21) c.aimMode = (int)s.selectedSegmentIndex;
    if (s.tag == 22) {
        c.bone = (s.selectedSegmentIndex == 0) ? 10 : (s.selectedSegmentIndex == 1 ? 9 : 8);
    }
    [self refresh];
}

- (void)onSave {
    [ZKConf() save];
    self.panelVisible = NO;
    self.panel.hidden = YES;
    zk_log(@"Config: اتحفظ (enabled=%d fov=%.0f smooth=%.0f bone=%d mode=%d)",
           ZKConf().enabled, ZKConf().fov, ZKConf().smooth, ZKConf().bone, ZKConf().aimMode);
}

- (void)onCheck {
    zk_game_resolve();
    [self refreshStatus];
}

- (void)onClearLog {
    zk_log_clear();
    zk_log(@"اللوج اتمسح");
}

- (void)refreshStatus {
    self.statusLabel.text = zk_game_status();
}

- (void)refresh {
    [self.overlay setNeedsDisplay];
}

@end
