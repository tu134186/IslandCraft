// IslandCraft v0.5 —— 基于真机 dump 修正落点
// 依据 island_probe.log 的视图层级：
//   活动岛黑底 = _UILumaTrackingBackdropView (在岛外壳 UIView 里)
//   彩边       = _SBAdaptiveKeyLineBackdropView
//   闲置岛     = _SBSystemApertureMagiciansCurtainView
//   v0.3 改的 SBSystemApertureContainerView 是内容层(透明)，被黑底盖住 → 看不见
// 本版往黑底之上插入自定义色块，确保可见且不影响内容显示。全程异常保护。
// 原创学习项目，未使用任何商业插件的代码/素材/授权机制。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kPrefsDomain = @"com.islandcraft.tweak";
static NSString *const kNotifyReload = @"com.islandcraft.tweak/reload";
static NSString *const kLogPath = @"/var/mobile/Media/islandcraft_v05.log";
static NSInteger const kOverlayTag = 99001;

static BOOL ic_colorEnabled = YES;
static BOOL ic_hideIdle     = NO;
static CGFloat ic_red = 1.0, ic_green = 0.15, ic_blue = 0.15, ic_alpha = 0.72;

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
        // 同步到剪贴板，方便直接粘贴发我
        NSString *all = [NSString stringWithContentsOfFile:kLogPath encoding:NSUTF8StringEncoding error:nil];
        if (all.length) [UIPasteboard generalPasteboard].string = all;
    } @catch (NSException *e) {}
}

static void ic_reloadPrefs(void) {
    NSDictionary *p = [[NSUserDefaults standardUserDefaults] persistentDomainForName:kPrefsDomain];
    if (!p) return;
    id v;
    if ((v = p[@"colorEnabled"])) ic_colorEnabled = [v boolValue];
    if ((v = p[@"hideWhenIdle"])) ic_hideIdle     = [v boolValue];
    NSNumber *r = p[@"red"], *g = p[@"green"], *b = p[@"blue"], *a = p[@"alpha"];
    if (r) ic_red   = r.floatValue;
    if (g) ic_green = g.floatValue;
    if (b) ic_blue  = b.floatValue;
    if (a) ic_alpha = a.floatValue;
}

static UIColor *ICColor(void) {
    return [UIColor colorWithRed:ic_red green:ic_green blue:ic_blue alpha:ic_alpha];
}

// 往视图插入/更新色块（tag 标记避免重复）
static void ICApplyColor(UIView *view, NSInteger idx, NSString *tag) {
    @try {
        UIView *ov = [view viewWithTag:kOverlayTag];
        if (ic_colorEnabled) {
            if (!ov) {
                ov = [[UIView alloc] initWithFrame:view.bounds];
                ov.tag = kOverlayTag;
                ov.layer.cornerRadius = 18;
                ov.layer.masksToBounds = YES;
                ov.userInteractionEnabled = NO;
                ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                [view insertSubview:ov atIndex:idx];
                ICLog(@"[%@] INSERT color view bounds=%@", tag, NSStringFromCGRect(view.bounds));
            }
            ov.backgroundColor = ICColor();
            ov.hidden = NO;
        } else if (ov) {
            ov.hidden = YES;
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

// ---- 1. 活动岛黑底：找到它，往它的父视图(岛外壳)插入色块盖住黑色 ----
%hook _UILumaTrackingBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        // 只处理灵动岛尺寸 (活动岛约 182x37)，避免影响别处的 backdrop
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            ICLog(@"=== FOUND _UILumaTrackingBackdropView size=%@ ===", NSStringFromCGSize(sz));
            ICLog(@"[Luma] superview=%@", NSStringFromClass([self.superview class]));
        });
        UIView *shell = self.superview;
        if (shell) {
            // 插到 index 1：黑底(index0)之上、彩边与内容之下
            ICApplyColor(shell, 1, @"Luma");
        }
    } @catch (NSException *e) {
        ICLog(@"ERR Luma: %@", e.reason);
    }
}
%end

// ---- 2. 彩边层：也上色，双保险 ----
%hook _SBAdaptiveKeyLineBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        @try { self.backgroundColor = ICColor(); } @catch (NSException *e) {}
    } @catch (NSException *e) {}
}
%end

// ---- 3. 闲置小岛：插入色块 + 可选隐藏 ----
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
    @try { self.hidden = ic_hideIdle; } @catch (NSException *e) {}
}
%end

// ---- 构造器 ----
%ctor {
    @autoreleasepool {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        d[@"colorEnabled"] = @YES;
        d[@"hideWhenIdle"] = @NO;
        d[@"red"] = @1.0; d[@"green"] = @0.15; d[@"blue"] = @0.15; d[@"alpha"] = @0.72;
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
