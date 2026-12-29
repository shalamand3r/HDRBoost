#import "HDRBoostSun.h"
#import <objc/runtime.h>
#import "HDRBoostSwitch.h"

@interface CALayer (HDRBoost)
@property (nonatomic) BOOL allowsGroupBlending;
@end

static const CGFloat HDRBoostSunSize = 120.0;
static const CGFloat HDRBoostRayStart = 31.0;
static const CGFloat HDRBoostRayWidth = 5.0;
static NSString *const HDRBoostRaysName = @"HDRBoostRays";

static CALayer *HDRBoostFind(CALayer *layer, NSString *name) {
    if ([layer.name isEqualToString:name]) return layer;
    for (CALayer *sublayer in layer.sublayers) {
        CALayer *found = HDRBoostFind(sublayer, name);
        if (found) return found;
    }
    return nil;
}

static CALayer *HDRBoostAddRays(CALayer *sun) {
    CAReplicatorLayer *rays = [CAReplicatorLayer layer];
    rays.name = HDRBoostRaysName;
    rays.frame = CGRectMake(0.0, 0.0, HDRBoostSunSize, HDRBoostSunSize);
    rays.instanceCount = 8;
    rays.instanceTransform = CATransform3DMakeRotation(M_PI_4, 0.0, 0.0, 1.0);
    rays.transform = CATransform3DMakeRotation(M_PI_4 / 2.0, 0.0, 0.0, 1.0);

    CALayer *ray = [CALayer layer];
    ray.anchorPoint = CGPointMake(0.5, 0.0);
    ray.position = CGPointMake(HDRBoostSunSize / 2.0, HDRBoostSunSize / 2.0 + HDRBoostRayStart);
    ray.bounds = CGRectMake(0.0, 0.0, HDRBoostRayWidth, 0.0);
    ray.cornerRadius = HDRBoostRayWidth / 2.0;
    ray.allowsEdgeAntialiasing = YES;
    ray.opacity = 0.0;
    [rays addSublayer:ray];
    [sun addSublayer:rays];
    return rays;
}

static void HDRBoostMatch(CALayer *layer, CALayer *apples) {
    layer.backgroundColor = apples.backgroundColor;
    layer.compositingFilter = apples.compositingFilter;
    layer.filters = apples.filters;
    layer.allowsGroupBlending = apples.allowsGroupBlending;
    layer.allowsGroupOpacity = apples.allowsGroupOpacity;
}

static void HDRBoostChange(CALayer *layer, NSString *path, id value, BOOL animated, BOOL bounces) {
    id from = [layer.presentationLayer valueForKeyPath:path] ?: [layer valueForKeyPath:path];
    [layer setValue:value forKeyPath:path];
    if (!animated) return [layer removeAnimationForKey:path];
    CASpringAnimation *spring = [CASpringAnimation animationWithKeyPath:path];
    spring.fromValue = from;
    spring.stiffness = 320.0;
    spring.damping = bounces ? 18.0 : 36.0;
    spring.duration = spring.settlingDuration;
    [layer addAnimation:spring forKey:path];
}

static void HDRBoostSwell(CALayer *sun) {
    CGFloat scale = [[sun valueForKeyPath:@"transform.scale"] doubleValue];
    CAKeyframeAnimation *swell = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    swell.values = @[@(scale), @(scale * 1.18), @(scale * 0.97), @(scale)];
    swell.keyTimes = @[@0.0, @0.35, @0.7, @1.0];
    swell.timingFunctions = @[
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],
    ];
    swell.duration = 0.5;
    [sun addAnimation:swell forKey:@"HDRBoostSwell"];
}

@implementation HDRBoostSun {
    __weak UIView *_view;
}

+ (void)addTo:(UIView *)view {
    if (!view) return;
    HDRBoostSun *sun = objc_getAssociatedObject(view, @selector(addTo:));
    if (!sun) {
        sun = [self new];
        sun->_view = view;
        [NSNotificationCenter.defaultCenter addObserver:sun selector:@selector(update) name:HDRBoostDidChange object:nil];
        objc_setAssociatedObject(view, @selector(addTo:), sun, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [sun update];
}

+ (void)update:(UIView *)view {
    [(HDRBoostSun *)objc_getAssociatedObject(view, @selector(addTo:)) update];
}

- (void)update {
    CALayer *glyph = _view.layer, *apples = HDRBoostFind(glyph, @"ray");
    CALayer *rays = HDRBoostFind(glyph, HDRBoostRaysName);
    BOOL on = HDRBoostSwitch.active;
    if (!apples || (!rays && !on)) return;
    if (!rays) rays = HDRBoostAddRays(apples.superlayer.superlayer);

    CGFloat length = on ? apples.bounds.size.height : 0.0; // shorter when its darker
    BOOL animated = _view.window != nil;

    CALayer *ray = rays.sublayers.firstObject;
    [CATransaction begin];
    CATransaction.disableActions = YES;
    HDRBoostMatch(rays, apples.superlayer);
    HDRBoostMatch(ray, apples);
    if (ray.bounds.size.height != length) {
        BOOL turnsOn = on && !ray.opacity;
        HDRBoostChange(ray, @"bounds.size.height", @(length), animated, on);
        HDRBoostChange(ray, @"opacity", on ? @1.0 : @0.0, animated, NO);
        if (animated && turnsOn) HDRBoostSwell(HDRBoostFind(glyph, @"brightness"));
    }
    [CATransaction commit];
}

@end
