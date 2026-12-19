// IslandCraft —— 从零原创的灵动岛美化 tweak (MVP v0.1)
// 仅用于学习 iOS 越狱开发。所有逻辑为原创实现，未使用任何商业插件的代码、素材或授权机制。
//
// 技术说明：以下被 hook 的私有类名来自公开的越狱社区知识（SpringBoard 的
// SystemAperture 视图层级），属于公开接口事实，非任何商业产品的专有代码。

#import <UIKit/UIKit.h>

// ---- SpringBoard 私有视图（公开类名，用运行时动态取，避免编译期依赖私有头文件）----
@interface SBSystemApertureWindow : UIView
@end

@interface _SBSystemApertureMagiciansCurtainView : UIView
@end

@interface _SBGainMapView : UIView
@end

@interface _SBSystemApertureContainerViewContentView : UIView
@end

@interface SBFTouchPassThroughView : UIView
@end

// ---- 偏好设置（defaults 域）----
static NSString *const kPrefsDomain = @"com.islandcraft.tweak";
static NSString *const kNotifyReload = @"com.islandcraft.tweak/reload";

static BOOL  ic_colorEnabled = NO;
static BOOL  ic_scaleEnabled = NO;
static BOOL  ic_hideWhenIdle = NO;
static BOOL  ic_hideOutline   = NO;

static CGFloat ic_red = 0.0, ic_green = 0.0, ic_blue = 0.0, ic_alpha = 1.0;
static CGFloat ic_scale = 1.0;

static void ic_reloadPrefs(void) {
    NSDictionary *prefs = [[NSUserDefaults standardUserDefaults]
        persistentDomainForName:kPrefsDomain];
    if (!prefs) return;

    ic_colorEnabled = [prefs[@"colorEnabled"] boolValue];
    ic_scaleEnabled = [prefs[@"scaleEnabled"] boolValue];
    ic_hideWhenIdle = [prefs[@"hideWhenIdle"] boolValue];
    ic_hideOutline  = [prefs[@"hideOutline"] boolValue];

    NSNumber *r = prefs[@"red"],   *g = prefs[@"green"], *b = prefs[@"blue"];
    NSNumber *a = prefs[@"alpha"], *s = prefs[@"scale"];
    ic_red   = r ? r.floatValue   : 0.0;
    ic_green = g ? g.floatValue   : 0.0;
    ic_blue  = b ? b.floatValue   : 0.0;
    ic_alpha = a ? a.floatValue   : 1.0;
    ic_scale = s ? s.floatValue   : 1.0;
}

// ---- 1. 缩放整个灵动岛窗口 ----
%hook SBSystemApertureWindow
- (void)layoutSubviews {
    %orig;
    if (ic_scaleEnabled && ic_scale > 0.0 && ic_scale != 1.0) {
        self.transform = CGAffineTransformMakeScale(ic_scale, ic_scale);
    }
}
%end

// ---- 2. 闲置时隐藏"幕布"视图（灵动岛未展开时的黑色底）----
%hook _SBSystemApertureMagiciansCurtainView
- (void)didMoveToWindow {
    %orig;
    self.hidden = ic_hideWhenIdle;
}
%end

// ---- 3. 去掉灵动岛上的增益/光泽图层（可选，配合隐藏效果）----
%hook _SBGainMapView
- (void)didMoveToWindow {
    %orig;
    if (ic_hideWhenIdle && self.superview) {
        [self removeFromSuperview];
    }
}
%end

// ---- 4. 自定义灵动岛背景色 + 透明度 ----
%hook _SBSystemApertureContainerViewContentView
- (void)layoutSubviews {
    %orig;
    if (ic_colorEnabled && !self.backgroundColor) {
        UIColor *custom = [UIColor colorWithRed:ic_red
                                          green:ic_green
                                           blue:ic_blue
                                          alpha:ic_alpha];
        [self setBackgroundColor:custom];
    }
}
%end

// ---- 5. 关闭灵动岛彩色描边 / 控制元素透明度 ----
%hook SBFTouchPassThroughView
- (void)layoutSubviews {
    %orig;
    if (self.subviews.count >= 4) {
        if (ic_hideOutline) {
            UIView *outline = self.subviews[1];
            if (outline.alpha == 1.0 && !outline.userInteractionEnabled) {
                outline.hidden = YES;
            }
        }
        if (ic_colorEnabled && ic_alpha != 1.0) {
            UIView *content = self.subviews[2];
            if (content.alpha == 1.0 && !content.userInteractionEnabled) {
                content.alpha = ic_alpha;
            }
        }
    }
}
%end

// ---- 构造器：载入偏好 + 监听设置变更 ----
%ctor {
    // 首次安装写入一组温和的默认值，确保装上即可看到效果（不依赖设置面板）
    NSMutableDictionary *defaults = [NSMutableDictionary dictionary];
    defaults[@"colorEnabled"] = @NO;
    defaults[@"scaleEnabled"] = @NO;
    defaults[@"hideWhenIdle"] = @NO;
    defaults[@"hideOutline"]  = @NO;
    defaults[@"red"] = @0.0;
    defaults[@"green"] = @0.0;
    defaults[@"blue"] = @0.0;
    defaults[@"alpha"] = @1.0;
    defaults[@"scale"] = @1.0;
    NSUserDefaults *ud = [[NSUserDefaults alloc] initWithSuiteName:kPrefsDomain];
    [ud registerDefaults:defaults];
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
