// IslandCraft v0.6 —— 好看的渐变 + 隐藏闲置岛 + 缩放
// 基于真机 dump 的正确落点：黑底层 _UILumaTrackingBackdropView
// 默认蓝紫渐变（色相可调），不再是刺眼的红色。全程异常保护。
// 原创学习项目，未使用任何商业插件的代码/素材/授权机制。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kPrefsDomain = @"com.islandcraft.tweak";
static NSString *const kNotifyReload = @"com.islandcraft.tweak/reload";
static NSString *const kLogPath = @"/var/mobile/Media/islandcraft_v06.log";
static NSInteger const kOverlayTag = 99001;

// 默认值：蓝紫渐变、不隐藏、不缩放、85% 不透明度
static BOOL ic_gradEnabled = YES;
static BOOL ic_hideIdle     = NO;
static CGFloat ic_hue1 = 0.62;   // 起始色相：蓝
static CGFloat ic_hue2 = 0.85;   // 结束色相：紫
static CGFloat ic_alpha = 0.85;
static CGFloat ic_scale = 1.0;

static void ICLog(NSString *fmt, ...) {
    @try {
        va_list args; va_start(args, fmt);
        NSString *s = [[NSString alloc] initWithFormat:fmt arguments:args]; va_end(args);
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:kLogPath];
        if (!fh) {
            [[NSData data] writeToFile:kLogPath atomically:YES];
            fh = [NSFileHandle fileHandleForWritingAtPath:kLogPath];
        }
        [fh seekToEndOfFile];
        [fh writeData:[[s stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
        NSString *all = [NSString stringWithContentsOfFile:kLogPath encoding:NSUTF8StringEncoding error:nil];
        if (all.length) [UIPasteboard generalPasteboard].string = all;
    } @catch (NSException *e) {}
}

static void ic_reloadPrefs(void) {
    NSDictionary *p = [[NSUserDefaults standardUserDefaults] persistentDomainForName:kPrefsDomain];
    if (!p) return;
    id v;
    if ((v = p[@"gradEnabled"])) ic_gradEnabled = [v boolValue];
    if ((v = p[@"hideWhenIdle"])) ic_hideIdle    = [v boolValue];
    NSNumber *h1 = p[@"hue1"], *h2 = p[@"hue2"], *a = p[@"alpha"], *s = p[@"scale"];
    if (h1) ic_hue1  = h1.floatValue;
    if (h2) ic_hue2  = h2.floatValue;
    if (a)  ic_alpha = a.floatValue;
    if (s)  ic_scale = s.floatValue;
}

static UIColor *ICColor1(void) {
    return [UIColor colorWithHue:ic_hue1 saturation:0.85 brightness:0.95 alpha:ic_alpha];
}
static UIColor *ICColor2(void) {
    return [UIColor colorWithHue:ic_hue2 saturation:0.85 brightness:0.95 alpha:ic_alpha];
}

// 往视图插入/更新渐变色块（tag 标记避免重复）
static void ICApplyColor(UIView *view, NSInteger idx, NSString *tag) {
    @try {
        UIView *ov = [view viewWithTag:kOverlayTag];
        if (!ov) {
            ov = [[UIView alloc] initWithFrame:view.bounds];
            ov.tag = kOverlayTag;
            ov.layer.cornerRadius = 18;
            ov.layer.masksToBounds = YES;
            ov.userInteractionEnabled = NO;
            ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            [view insertSubview:ov atIndex:idx];
            ICLog(@"[%@] INSERT gradient view bounds=%@", tag, NSStringFromCGRect(view.bounds));
        }
        ov.frame = view.bounds;
        ov.layer.cornerRadius = 18;

        // 找到/建立渐变层
        CAGradientLayer *grad = nil;
        for (CALayer *l in (ov.layer.sublayers ?: @[])) {
            if ([l isKindOfClass:[CAGradientLayer class]]) { grad = (CAGradientLayer *)l; break; }
        }
        if (!grad) {
            grad = [CAGradientLayer layer];
            grad.startPoint = CGPointMake(0, 0);
            grad.endPoint = CGPointMake(1, 1);
            [ov.layer insertSublayer:grad atIndex:0];
        }
        grad.frame = ov.bounds;
        grad.cornerRadius = 18;
        if (ic_gradEnabled) {
            grad.colors = @[(id)ICColor1().CGColor, (id)ICColor2().CGColor];
            grad.hidden = NO;
        } else {
            grad.hidden = YES;
        }
    } @catch (NSException *e) {
        ICLog(@"[%@] ERR %@", tag, e.reason);
    }
}

// 私有类声明（真机日志确认存在）
@interface _UILumaTrackingBackdropView : UIView
@end
@interface _SBAdaptiveKeyLineBackdropView : UIView
@end
@interface _SBSystemApertureMagiciansCurtainView : UIView
@end

// ---- 1. 活动岛黑底：盖渐变 + 缩放 ----
%hook _UILumaTrackingBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            ICLog(@"=== FOUND _UILumaTrackingBackdropView size=%@ ===", NSStringFromCGSize(sz));
        });
        UIView *shell = self.superview;
        if (shell) {
            ICApplyColor(shell, 1, @"Luma");
            // 缩放：只在值变化时设置，避免布局循环
            CGAffineTransform target = CGAffineTransformMakeScale(ic_scale, ic_scale);
            if (!CGAffineTransformEqualToTransform(shell.transform, target)) {
                shell.transform = target;
            }
        }
    } @catch (NSException *e) {
        ICLog(@"ERR Luma: %@", e.reason);
    }
}
%end

// ---- 2. 彩边层：同步渐变，避免黑边突兀 ----
%hook _SBAdaptiveKeyLineBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        @try {
            self.backgroundColor = ic_gradEnabled ? ICColor1() : [UIColor clearColor];
        } @catch (NSException *e) {}
    } @catch (NSException *e) {}
}
%end

// ---- 3. 闲置小岛：渐变 + 隐藏 ----
%hook _SBSystemApertureMagiciansCurtainView
- (void)layoutSubviews {
    %orig;
    @try {
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            ICLog(@"[Curtain] frame=%@ subviews=%lu",
                  NSStringFromCGRect(self.frame), (unsigned long)(self.subviews ?: @[]).count);
        });
        ICApplyColor(self, 0, @"Curtain");
    } @catch (NSException *e) {
        ICLog(@"ERR Curtain: %@", e.reason);
    }
}
- (void)didMoveToWindow {
    %orig;
    @try {
        self.hidden = ic_hideIdle;
        // 重载偏好时也能响应：下次 didMoveToWindow 会重设
    } @catch (NSException *e) {}
}
%end

// ---- 构造器 ----
%ctor {
    @autoreleasepool {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        d[@"gradEnabled"] = @YES;
        d[@"hideWhenIdle"] = @NO;
        d[@"hue1"] = @0.62; d[@"hue2"] = @0.85;
        d[@"alpha"] = @0.85; d[@"scale"] = @1.0;
        NSUserDefaults *ud = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
        for (NSString *k in d) {
            if (![ud objectForKey:k]) [ud setObject:d[k] forKey:k];
        }
        [ud synchronize];

        ic_reloadPrefs();
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            (CFNotificationCallback)ic_reloadPrefs,
            (__bridge CFStringRef)kNotifyReload,
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
    }
}
