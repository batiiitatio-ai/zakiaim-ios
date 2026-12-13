#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "ZakaAim.h"
#import "aimbot.h"
#import "unity.h"
#import "il2cpp_api.h"
#import "menu.h"
#import "log.h"
#import <QuartzCore/QuartzCore.h>

static ZKConfig *gConf = nil;
static CADisplayLink *gLink = nil;
static int gBootTries = 0;
static int gBootDone = 0;

ZKConfig *ZKConf(void) {
    if (!gConf) gConf = [ZKConfig shared];
    return gConf;
}

@implementation ZKConfig

+ (instancetype)shared {
    static ZKConfig *c = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = [[ZKConfig alloc] init];
        c.enabled = NO;
        c.aimOnTouch = YES;
        c.drawFOV = YES;
        c.drawTarget = YES;
        c.fov = 220.0f;
        c.smooth = 6.0f;
        c.bone = 9;
        c.maxDistance = 150.0f;
        c.aimMode = 0;
    });
    return c;
}

- (NSString *)path {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    if (!docs) docs = NSTemporaryDirectory();
    return [docs stringByAppendingPathComponent:@"zkaim.plist"];
}

- (void)load {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[self path]];
    if (!d) return;
    self.enabled     = [d[@"enabled"] boolValue];
    self.aimOnTouch  = [d[@"aimOnTouch"] boolValue];
    self.drawFOV     = [d[@"drawFOV"] boolValue];
    self.drawTarget  = [d[@"drawTarget"] boolValue];
    self.fov         = [d[@"fov"] floatValue];
    self.smooth      = [d[@"smooth"] floatValue];
    self.bone        = [d[@"bone"] intValue];
    self.maxDistance = [d[@"maxDistance"] floatValue];
    self.aimMode     = [d[@"aimMode"] intValue];
    if (self.fov < 30) self.fov = 220;
    if (self.smooth < 1) self.smooth = 6;
    if (self.bone < 8) self.bone = 9;
    if (self.maxDistance < 10) self.maxDistance = 150;
}

- (void)save {
    NSDictionary *d = @{
        @"enabled": @(self.enabled),
        @"aimOnTouch": @(self.aimOnTouch),
        @"drawFOV": @(self.drawFOV),
        @"drawTarget": @(self.drawTarget),
        @"fov": @(self.fov),
        @"smooth": @(self.smooth),
        @"bone": @(self.bone),
        @"maxDistance": @(self.maxDistance),
        @"aimMode": @(self.aimMode),
    };
    [d writeToFile:[self path] atomically:YES];
}

@end

/* ---------------- CADisplayLink proxy ---------------- */

@interface ZKFrameProxy : NSObject
- (void)onFrame;
@end

@implementation ZKFrameProxy
- (void)onFrame {
    if (!zk_can_call_il2cpp()) return;
    zk_game_tick();
    [[ZKMenu shared] refresh];
}
@end

static ZKFrameProxy *gProxy = nil;

/* ---------------- boot ---------------- */

static void zk_boot(void) {
    if (gBootDone) return;
    gBootTries++;

    if (zk_il2cpp_init()) {
        gBootDone = 1;
        zk_log(@"Boot: il2cpp جاهز بعد %d محاولة", gBootTries);

        if (!zk_unity_init()) zk_log(@"Boot: Unity ناقص");
        zk_game_resolve();
        zk_touch_init();

        gProxy = [ZKFrameProxy new];
        gLink = [CADisplayLink displayLinkWithTarget:gProxy selector:@selector(onFrame)];
        gLink.preferredFramesPerSecond = 60;
        [gLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        zk_log(@"Boot: CADisplayLink شغال");
        return;
    }

    if (gBootTries > 120) {
        zk_log(@"Boot: فشل — il2cpp مش موجود (مش Unity il2cpp أو الرمز مخفي)");
        gBootDone = 1;
        return;
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ zk_boot(); });
}

/* ---------------- entry ---------------- */

__attribute__((constructor)) static void zk_entry(void) {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            [ZKConf() load];
            zk_log(@"=== ZakaAim 1.0 اشتغل ===");
            zk_log(@"Log: %@", zk_log_path());
            [[ZKMenu shared] show];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ zk_boot(); });
        });
    }
}
