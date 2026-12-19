// IslandCraft v0.3 —— 基于真机 dump 重写的灵动岛美化 tweak
// 依据 iPhone 14 Pro Max / iOS 16.5 的 island_probe.log：
//   真实存在的类：SBSystemApertureContainerView(80方法,真正控制者)
//                _SBSystemApertureMagiciansCurtainView(闲置岛)
//                _SBSystemApertureContainerViewContentView(仅4方法,空壳)
// 本版只 hook 真机确认存在的类，全程异常保护，默认开启可见效果以便验证。
// 原创学习项目，未使用任何商业插件的代码/素材/授权机制。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kPrefsDomain = @"com.islandcraft.tweak";
static NSString *const kNotifyReload = @"com.islandcraft.tweak/reload";
static NSString *const kLogPath = @"/var/mobile/Media/islandcraft_v03.log";

// 默认值：默认开启背景色（用明显的红色半透明，确保一眼可见），闲置岛先保持显示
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

// 真机确认存在的类
@interface SBSystemApertureContainerView : UIView
@end
@interface _SBSystemApertureMagiciansCurtainView : UIView
@end

// ---- 1. 活动岛核心容器：改背景色（真正控制者，80 个方法）----
%hook SBSystemApertureContainerView
- (void)layoutSubviews {
    %orig;
    @try {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            ICLog(@"=== IslandCraft v0.3 %@ ===", [NSDate date]);
            ICLog(@"[ContainerView] frame=%@", NSStringFromCGRect(self.frame));
            NSArray *subs = self.subviews ?: @[];
            ICLog(@"[ContainerView] subviews=%lu", (unsigned long)subs.count);
            for (int i = 0; i < subs.count; i++) {
                UIView *v = subs[i];
                ICLog(@"  sub[%d] %@ frame=%@", i, NSStringFromClass([v class]), NSStringFromCGRect(v.frame));
            }
        });
        if (ic_colorEnabled) {
            UIColor *c = [UIColor colorWithRed:ic_red green:ic_green blue:ic_blue alpha:ic_alpha];
            self.backgroundColor = c;
            NSArray *subs = self.subviews ?: @[];
            // 背景层(更大一圈)与内容容器都上色，确保可见且不遮挡子视图
            for (int i = 0; i < subs.count && i < 2; i++) {
                UIView *v = subs[i];
                @try { v.backgroundColor = c; } @catch (NSException *e) {}
            }
        }
    } @catch (NSException *e) {
        ICLog(@"ERR ContainerView: %@", e.reason);
    }
}
%end

// ---- 2. 闲置小岛：改背景色 + 可选隐藏 ----
%hook _SBSystemApertureMagiciansCurtainView
- (void)layoutSubviews {
    %orig;
    @try {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            ICLog(@"[CurtainView] frame=%@ subviews=%lu",
                  NSStringFromCGRect(self.frame), (unsigned long)(self.subviews ?: @[]).count);
        });
        if (ic_colorEnabled) {
            UIColor *c = [UIColor colorWithRed:ic_red green:ic_green blue:ic_blue alpha:ic_alpha];
            self.backgroundColor = c;
            for (UIView *v in (self.subviews ?: @[])) {
                @try { v.backgroundColor = c; } @catch (NSException *e) {}
            }
        }
    } @catch (NSException *e) {
        ICLog(@"ERR CurtainView: %@", e.reason);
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
        // 首次安装写入默认开启的温和值（明显红色半透明，闲置岛保持显示）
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
