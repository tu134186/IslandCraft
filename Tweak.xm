// IslandCraft v1.0 —— 全功能版（对照 ios16dao 功能清单，从零原创实现）
// 依据 iPhone 14 Pro Max / iOS 16.5 真机 dump 的视图层级与方法列表。
// 原则：每个功能独立开关；动画用 CoreAnimation 代码生成（不依赖外部素材）；全程异常保护。
// 未使用任何商业插件的代码 / 素材 / 授权机制。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// ---------- 偏好字段（与设置面板一一对应）----------
static NSString *const kDomain = @"com.islandcraft.tweak";
static NSString *const kNotify = @"com.islandcraft.tweak/reload";
static NSString *const kLogPath = @"/var/mobile/Media/islandcraft_v10.log";
static NSInteger const kOverlayTag = 99001;

// 基础
static BOOL ic_enabled = YES;          // 启用动态岛功能（总开关）
static BOOL ic_smallIsland = YES;      // 启用小岛总开关
static BOOL ic_hideOnRec = NO;         // 录屏隐藏原生岛
static BOOL ic_disableShadow = NO;     // 禁用岛阴影模糊
static BOOL ic_powerSave = NO;         // 省电模式
static CGFloat ic_animAlpha = 1.0;     // 动画透明度
static CGFloat ic_animScale = 1.0;     // 动画比例
static NSString *ic_blacklist = @"";   // 应用上岛屏蔽（bundle id，逗号分隔）
static NSString *ic_materialPath = @"";// 素材目录

// 渐变背景
static BOOL ic_grad = YES;
static CGFloat ic_hue1 = 0.62, ic_hue2 = 0.85, ic_alpha = 0.85;

// 灵动光圈
static BOOL ic_ring = NO;              // 默认关，装上先看原生+渐变
static BOOL ic_ringPersistent = NO;
static CGFloat ic_ringWidth = 3.0;
static NSInteger ic_ringStyle = 0;
static CGFloat ic_ringHue = 0.55;
static BOOL ic_ringShadow = YES;
static CGFloat ic_ringShadowWidth = 6.0;
static CGFloat ic_ringShadowAlpha = 0.6;
static CGFloat ic_ringShadowOffset = 2.0;
static CGFloat ic_ringFlicker = 2.0;

// 写轮眼 & 跳舞
static BOOL ic_left = NO, ic_right = NO, ic_rotateMask = YES;
static CGFloat ic_animSpeed = 1.0;
static CGFloat ic_leftSize = 40, ic_rightSize = 40;
static CGFloat ic_leftOffset = 30, ic_rightOffset = 30;
static NSInteger ic_quality = 1;

// ---------- 日志 ----------
static void ICLog(NSString *fmt, ...) {
    @try {
        va_list ap; va_start(ap, fmt);
        NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:kLogPath];
        if (!fh) { [[NSData data] writeToFile:kLogPath atomically:YES]; fh = [NSFileHandle fileHandleForWritingAtPath:kLogPath]; }
        [fh seekToEndOfFile];
        [fh writeData:[[s stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
        NSString *all = [NSString stringWithContentsOfFile:kLogPath encoding:NSUTF8StringEncoding error:nil];
        if (all.length) [UIPasteboard generalPasteboard].string = all;
    } @catch (NSException *e) {}
}

static void ic_load(void) {
    NSDictionary *p = [[NSUserDefaults standardUserDefaults] persistentDomainForName:kDomain];
    if (!p) return;
    id v;
#define IB(k,var) if ((v=p[@k])) var=[v boolValue]
#define IF(k,var) if ((v=p[@k])) var=[v floatValue]
#define II(k,var) if ((v=p[@k])) var=[v integerValue]
#define IS(k,var) if ((v=p[@k]) && [v isKindOfClass:[NSString class]]) var=v
    IB(@"enabled", ic_enabled);
    IB(@"smallIslandEnabled", ic_smallIsland);
    IB(@"hideOnRecording", ic_hideOnRec);
    IB(@"disableShadow", ic_disableShadow);
    IB(@"powerSave", ic_powerSave);
    IF(@"animAlpha", ic_animAlpha);
    IF(@"animScale", ic_animScale);
    IS(@"appBlacklist", ic_blacklist);
    IS(@"materialPath", ic_materialPath);
    IB(@"gradEnabled", ic_grad);
    IF(@"hue1", ic_hue1); IF(@"hue2", ic_hue2); IF(@"alpha", ic_alpha);
    IB(@"ringEnabled", ic_ring);
    IB(@"ringPersistent", ic_ringPersistent);
    IF(@"ringWidth", ic_ringWidth);
    II(@"ringStyle", ic_ringStyle);
    IF(@"ringHue", ic_ringHue);
    IB(@"ringShadow", ic_ringShadow);
    IF(@"ringShadowWidth", ic_ringShadowWidth);
    IF(@"ringShadowAlpha", ic_ringShadowAlpha);
    IF(@"ringShadowOffset", ic_ringShadowOffset);
    IF(@"ringFlicker", ic_ringFlicker);
    IB(@"leftEnabled", ic_left); IB(@"rightEnabled", ic_right); IB(@"rotateMask", ic_rotateMask);
    IF(@"animSpeed", ic_animSpeed);
    IF(@"leftSize", ic_leftSize); IF(@"rightSize", ic_rightSize);
    IF(@"leftOffset", ic_leftOffset); IF(@"rightOffset", ic_rightOffset);
    II(@"quality", ic_quality);
#undef IB
#undef IF
#undef II
#undef IS
}

static UIColor *ICHue(CGFloat h, CGFloat a) {
    return [UIColor colorWithHue:h saturation:0.85 brightness:0.95 alpha:a];
}

// ---------- 覆盖层：渐变 + 光圈 + 左右动画（代码生成，无素材依赖）----------
@interface ICIslandOverlay : UIView
@property (nonatomic, strong) CAGradientLayer *grad;
@property (nonatomic, strong) CAShapeLayer *ring;
@property (nonatomic, strong) CALayer *leftSpin, *rightSpin;
- (void)ic_refreshWithFrame:(CGRect)frame;
@end

@implementation ICIslandOverlay

// 生成一个"写轮眼"式旋转勾玉组
- (CALayer *)ic_makeSpinner:(UIColor *)color size:(CGFloat)size {
    CALayer *container = [CALayer layer];
    container.frame = CGRectMake(0, 0, size, size);
    container.contentsScale = ic_quality >= 2 ? 3.0 : 2.0;
    NSInteger petals = 6;
    for (NSInteger i = 0; i < petals; i++) {
        CAShapeLayer *petal = [CAShapeLayer layer];
        petal.frame = container.bounds;
        UIBezierPath *path = [UIBezierPath bezierPath];
        CGFloat cx = size/2, cy = size/2, r = size*0.42, pr = size*0.13;
        CGFloat a = (CGFloat)i / petals * M_PI * 2;
        CGFloat px = cx + cos(a)*r, py = cy + sin(a)*r;
        [path addArcWithCenter:CGPointMake(px, py) radius:pr startAngle:0 endAngle:M_PI*2 clockwise:YES];
        petal.path = path.CGPath;
        petal.fillColor = color.CGColor;
        [container addSublayer:petal];
    }
    if (ic_rotateMask) {
        CAShapeLayer *mask = [CAShapeLayer layer];
        mask.frame = container.bounds;
        mask.path = [UIBezierPath bezierPathWithOvalInRect:container.bounds].CGPath;
        mask.fillColor = [UIColor whiteColor].CGColor;
        container.mask = mask;
    }
    return container;
}

- (void)ic_refreshWithFrame:(CGRect)frame {
    @try {
        self.frame = frame;
        self.userInteractionEnabled = NO;
        self.clipsToBounds = NO;
        self.alpha = ic_animAlpha;
        self.transform = CGAffineTransformMakeScale(ic_animScale, ic_animScale);

        // 渐变背景层
        if (!self.grad) {
            self.grad = [CAGradientLayer layer];
            self.grad.startPoint = CGPointMake(0, 0);
            self.grad.endPoint = CGPointMake(1, 1);
            [self.layer insertSublayer:self.grad atIndex:0];
        }
        self.grad.frame = self.bounds;
        self.grad.cornerRadius = 18;
        self.grad.hidden = !ic_grad;
        self.grad.colors = @[(id)ICHue(ic_hue1, ic_alpha).CGColor, (id)ICHue(ic_hue2, ic_alpha).CGColor];

        // 灵动光圈（描边圆角矩形）
        if (!self.ring) {
            self.ring = [CAShapeLayer layer];
            [self.layer addSublayer:self.ring];
        }
        self.ring.frame = self.bounds;
        self.ring.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 2, 2) cornerRadius:16].CGPath;
        self.ring.fillColor = [UIColor clearColor].CGColor;
        self.ring.lineWidth = ic_ringWidth;
        self.ring.strokeColor = ic_ring ? ICHue(ic_ringHue, 1.0).CGColor : [UIColor clearColor].CGColor;
        if (ic_ringStyle == 1) self.ring.lineDashPattern = @[@6, @4];
        else self.ring.lineDashPattern = nil;
        if (ic_ringShadow && ic_ring) {
            self.ring.shadowColor = ICHue(ic_ringHue, 1.0).CGColor;
            self.ring.shadowOpacity = ic_ringShadowAlpha;
            self.ring.shadowRadius = ic_ringShadowWidth;
            self.ring.shadowOffset = CGSizeMake(0, ic_ringShadowOffset);
        } else {
            self.ring.shadowOpacity = 0;
        }
        [self.ring removeAnimationForKey:@"flick"];
        if (ic_ring && !ic_ringPersistent && ic_ringFlicker > 0) {
            CABasicAnimation *f = [CABasicAnimation animationWithKeyPath:@"opacity"];
            f.fromValue = @0.25; f.toValue = @1.0;
            f.duration = 1.0 / MAX(ic_ringFlicker, 0.1);
            f.autoreverses = YES; f.repeatCount = HUGE_VALF;
            [self.ring addAnimation:f forKey:@"flick"];
        }

        // 左右写轮眼动画
        [self.leftSpin removeFromSuperlayer]; [self.rightSpin removeFromSuperlayer];
        self.leftSpin = nil; self.rightSpin = nil;
        CGFloat dur = 4.0 / MAX(ic_animSpeed, 0.1);
        if (ic_powerSave) dur *= 2.0;
        if (ic_left) {
            CALayer *sp = [self ic_makeSpinner:ICHue(ic_ringHue, 0.95) size:ic_leftSize];
            sp.position = CGPointMake(-ic_leftOffset + ic_leftSize/2, self.bounds.size.height/2);
            CABasicAnimation *rot = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
            rot.toValue = @(M_PI*2); rot.duration = dur; rot.repeatCount = HUGE_VALF; rot.removedOnCompletion = NO;
            [sp addAnimation:rot forKey:@"rot"];
            [self.layer addSublayer:sp]; self.leftSpin = sp;
        }
        if (ic_right) {
            CALayer *sp = [self ic_makeSpinner:ICHue(ic_hue2, 0.95) size:ic_rightSize];
            sp.position = CGPointMake(self.bounds.size.width + ic_rightOffset - ic_rightSize/2, self.bounds.size.height/2);
            CABasicAnimation *rot = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
            rot.toValue = @(-M_PI*2); rot.duration = dur; rot.repeatCount = HUGE_VALF; rot.removedOnCompletion = NO;
            [sp addAnimation:rot forKey:@"rot"];
            [self.layer addSublayer:sp]; self.rightSpin = sp;
        }
    } @catch (NSException *e) {
        ICLog(@"[overlay] ERR %@", e.reason);
    }
}
@end

static void ICAttach(UIView *shell) {
    @try {
        ICIslandOverlay *ov = (ICIslandOverlay *)[shell viewWithTag:kOverlayTag];
        if (!ov) {
            ov = [[ICIslandOverlay alloc] initWithFrame:shell.bounds];
            ov.tag = kOverlayTag;
            [shell insertSubview:ov atIndex:1];
            ICLog(@"[attach] overlay created on %@", NSStringFromClass([shell class]));
        }
        // 扩大覆盖层，左右动画能画到岛外
        CGRect big = CGRectInset(shell.bounds, -70, -14);
        [ov ic_refreshWithFrame:big];
        ov.center = CGPointMake(shell.bounds.size.width/2, shell.bounds.size.height/2);
    } @catch (NSException *e) {
        ICLog(@"[attach] ERR %@", e.reason);
    }
}

// ---------- 私有类声明（真机确认存在）----------
@interface _UILumaTrackingBackdropView : UIView @end
@interface _SBAdaptiveKeyLineBackdropView : UIView @end
@interface _SBSystemApertureMagiciansCurtainView : UIView @end
@interface _SBGainMapView : UIView @end
@interface SBSystemApertureContainerView : UIView
- (void)setShadowStyle:(NSInteger)style;
- (void)_setCornerRadius:(CGFloat)radius;
@end
@interface SBSystemApertureController : NSObject
- (void)registerElement:(id)element;
@end

// ---------- Hook 1：活动岛黑底 → 挂覆盖层 ----------
%hook _UILumaTrackingBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        UIView *shell = self.superview;
        if (shell) ICAttach(shell);
    } @catch (NSException *e) { ICLog(@"[Luma] ERR %@", e.reason); }
}
%end

// ---------- Hook 2：彩边层 → 禁用阴影模糊时隐藏 ----------
%hook _SBAdaptiveKeyLineBackdropView
- (void)layoutSubviews {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width < 150 || sz.width > 220 || sz.height < 30 || sz.height > 50) return;
        self.hidden = (ic_enabled && ic_disableShadow);
    } @catch (NSException *e) {}
}
%end

// ---------- Hook 3：容器 → 阴影 / 圆角 / 记录 ----------
%hook SBSystemApertureContainerView
- (void)setShadowStyle:(NSInteger)style {
    if (ic_enabled && ic_disableShadow) { %orig(0); }
    else %orig;
}
- (void)layoutSubviews {
    %orig;
    @try {
        static dispatch_once_t once;
        dispatch_once(&once, ^{ ICLog(@"[Container] frame=%@ methods ok", NSStringFromCGRect(self.frame)); });
    } @catch (NSException *e) {}
}
%end

// ---------- Hook 4：闲置小岛 → 小岛总开关 ----------
%hook _SBSystemApertureMagiciansCurtainView
- (void)didMoveToWindow {
    %orig;
    @try { self.hidden = !(ic_enabled && ic_smallIsland); } @catch (NSException *e) {}
}
%end

// ---------- Hook 5：HDR 层 → 禁用阴影模糊时隐藏 ----------
%hook _SBGainMapView
- (void)didMoveToWindow {
    %orig;
    @try {
        CGSize sz = self.bounds.size;
        if (sz.width > 100 && sz.width < 220 && sz.height > 25 && sz.height < 50) {
            self.hidden = (ic_enabled && ic_disableShadow);
        }
    } @catch (NSException *e) {}
}
%end

// ---------- Hook 6：控制器 → 应用上岛屏蔽 ----------
%hook SBSystemApertureController
- (void)registerElement:(id)element {
    if (!ic_enabled || ic_blacklist.length == 0) { %orig; return; }
    @try {
        NSString *bid = nil;
        if ([element respondsToSelector:@selector(bundleIdentifier)]) bid = [element performSelector:@selector(bundleIdentifier)];
        if (!bid) bid = [element valueForKey:@"bundleIdentifier"];
        NSString *key = bid ?: [element description];
        if (key && [ic_blacklist rangeOfString:key].location != NSNotFound) {
            ICLog(@"[blacklist] blocked %@", key);
            return; // 阻止上岛
        }
    } @catch (NSException *e) {}
    %orig;
}
%end

// ---------- 录屏隐藏 ----------
static void ICApplyCaptureHidden(BOOL hidden) {
    @try {
        Class wcls = objc_getClass("SBSystemApertureWindow");
        if (!wcls) return;
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            if ([w isKindOfClass:wcls]) w.hidden = hidden;
        }
    } @catch (NSException *e) { ICLog(@"[capture] ERR %@", e.reason); }
}

%ctor {
    @autoreleasepool {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        d[@"enabled"]=@YES; d[@"smallIslandEnabled"]=@YES; d[@"hideOnRecording"]=@NO;
        d[@"disableShadow"]=@NO; d[@"powerSave"]=@NO; d[@"animAlpha"]=@1.0; d[@"animScale"]=@1.0;
        d[@"appBlacklist"]=@""; d[@"materialPath"]=@"";
        d[@"gradEnabled"]=@YES; d[@"hue1"]=@0.62; d[@"hue2"]=@0.85; d[@"alpha"]=@0.85;
        d[@"ringEnabled"]=@NO; d[@"ringPersistent"]=@NO; d[@"ringWidth"]=@3.0; d[@"ringStyle"]=@0;
        d[@"ringHue"]=@0.55; d[@"ringShadow"]=@YES; d[@"ringShadowWidth"]=@6.0;
        d[@"ringShadowAlpha"]=@0.6; d[@"ringShadowOffset"]=@2.0; d[@"ringFlicker"]=@2.0;
        d[@"leftEnabled"]=@NO; d[@"rightEnabled"]=@NO; d[@"rotateMask"]=@YES; d[@"animSpeed"]=@1.0;
        d[@"leftSize"]=@40.0; d[@"rightSize"]=@40.0; d[@"leftOffset"]=@30.0; d[@"rightOffset"]=@30.0; d[@"quality"]=@1;
        NSUserDefaults *ud = [[NSUserDefaults alloc] initWithSuiteName:kDomain];
        for (NSString *k in d) if (![ud objectForKey:k]) [ud setObject:d[k] forKey:k];
        [ud synchronize];

        ic_load();
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
            (CFNotificationCallback)ic_load, (__bridge CFStringRef)kNotify, NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately);

        // 录屏状态监听
        if (ic_hideOnRec) {
            ICApplyCaptureHidden([UIScreen mainScreen].isCaptured);
            [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenCapturedDidChangeNotification
                object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                    @autoreleasepool { if (ic_hideOnRec) ICApplyCaptureHidden([UIScreen mainScreen].isCaptured); }
                }];
        }
        ICLog(@"=== IslandCraft v1.0 ctor done ===");
    }
}
