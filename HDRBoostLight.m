#import "HDRBoostLight.h"
#import <Metal/Metal.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import "HDRBoostSwitch.h"

@interface CAContext : NSObject
+ (instancetype)remoteContextWithOptions:(NSDictionary *)options;
@property (strong) CALayer *layer;
@property float level;
- (void)invalidate;
@end

extern NSString *const kCAContextDisplayable;
extern NSString *const kCAContextSecure;
extern NSString *const kCAContextIgnoresHitTest;

@interface CALayer (HDRBoost)
@property unsigned int disableUpdateMask;
@end

@interface UIScreen (HDRBoost)
- (CGFloat)_extendedDynamicRangeCurrentHeadroom; // ios 15
@end

@interface BLSBacklight : NSObject // ios 16
+ (instancetype)sharedBacklight;
- (NSInteger)backlightState;
- (void)addObserver:(id)observer;
@end

static const NSInteger HDRBoostScreenOn = 2; // 0 is off 1 the always-on display 3 dimmed before it turns off

static const float HDRBoostAbove = 1.0e7f;         // over the dynamic island too which has a high level itself
static const unsigned int HDRBoostNoCapture = 0x12; // screenshots and recordings stay as they are

static const CGFloat HDRBoostMost = 8.0; // times the light if the screen has that much room

static const NSInteger HDRBoostRate = 30;       // per second while the light changes
static const NSInteger HDRBoostPatience = 60;   // this many without a change and it only looks once in a while
static const NSTimeInterval HDRBoostLook = 1.0;
static const CGFloat HDRBoostEase = 0.18;

@implementation HDRBoostLight {
    CAContext *_context;
    CAMetalLayer *_layer;
    id<MTLCommandQueue> _queue;
    CADisplayLink *_link;
    NSTimer *_timer;
    BOOL _on;
    CGFloat _shown; // how bright it is on the screen right now the way it is stored
    NSInteger _still;
    BOOL _asleep;
}

+ (HDRBoostLight *)shared {
    static HDRBoostLight *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [self new]; });
    return shared;
}

- (void)start {
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(update) name:HDRBoostDidChange object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(wake) name:UIScreenBrightnessDidChangeNotification object:nil];
    BLSBacklight *backlight = [NSClassFromString(@"BLSBacklight") sharedBacklight];
    [backlight addObserver:self];
    _asleep = backlight && backlight.backlightState < HDRBoostScreenOn;
    if (!backlight) [self watchDisplay];
    [self update];
}

- (void)update {
    _on = HDRBoostSwitch.active;
    if (_asleep) return [self remove];
    if (_on && !_context) [self add];
    [self wake];
}

#pragma mark - The screen turning on and off

- (void)backlight:(id)backlight didCompleteUpdateToState:(NSInteger)state forEvent:(id)event { [self sleep:state < HDRBoostScreenOn]; }
- (void)backlight:(id)backlight didCompleteUpdateToState:(NSInteger)state forEvents:(id)events abortedEvents:(id)aborted { [self sleep:state < HDRBoostScreenOn]; }

- (void)watchDisplay {
    int token;
    notify_register_dispatch("com.apple.iokit.hid.displayStatus", &token, dispatch_get_main_queue(), ^(int changed) {
        uint64_t on = 1;
        notify_get_state(changed, &on);
        [self sleep:!on];
    });
}

- (void)sleep:(BOOL)asleep {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_asleep == asleep) return;
        self->_asleep = asleep;
        [self update];
    });
}

#pragma mark - The light

- (void)add {
    _layer = [CAMetalLayer layer];
    _layer.device = MTLCreateSystemDefaultDevice();
    _layer.pixelFormat = MTLPixelFormatRGBA16Float;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceExtendedSRGB);
    _layer.colorspace = space;
    CGColorSpaceRelease(space);
    _layer.drawableSize = CGSizeMake(1.0, 1.0);
    [_layer setValue:@YES forKey:@"wantsExtendedDynamicRangeContent"]; // only public since ios 16
    _layer.compositingFilter = @"multiplyBlendMode";
    if (!_queue) _queue = [_layer.device newCommandQueue];

    CGSize size = UIScreen.mainScreen.nativeBounds.size;
    CGFloat side = MAX(size.width, size.height);
    _layer.frame = CGRectMake(0.0, 0.0, side, side);
    _layer.disableUpdateMask = HDRBoostNoCapture;
    [self draw:_shown = 1.0]; // without a picture there would be nothing to multiply with

    _context = [CAContext remoteContextWithOptions:@{ kCAContextDisplayable: @YES, kCAContextSecure: @YES, kCAContextIgnoresHitTest: @YES }];
    _context.level = HDRBoostAbove;
    _context.layer = _layer;

    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(step)];
    _link.preferredFramesPerSecond = HDRBoostRate;
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    _timer = [NSTimer timerWithTimeInterval:HDRBoostLook target:self selector:@selector(look) userInfo:nil repeats:YES];
    _timer.tolerance = HDRBoostLook / 4.0;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
}

- (void)remove {
    [_link invalidate];
    [_timer invalidate];
    _context.layer = nil;
    [_context invalidate];
    _context = nil;
    _layer = nil;
    _link = nil;
    _timer = nil;
}

- (void)wake {
    _still = 0;
    _link.paused = NO;
}

- (CGFloat)room {
    CGFloat light;
    if (@available(iOS 16.0, *)) light = UIScreen.mainScreen.currentEDRHeadroom;
    else light = UIScreen.mainScreen._extendedDynamicRangeCurrentHeadroom;
    light = MIN(HDRBoostMost, light);
    return light <= 1.0 ? 1.0 : 1.055 * pow(light, 1.0 / 2.4) - 0.055;
}

- (void)look {
    if (fabs(self.room - _shown) > 0.01) [self wake];
}

- (void)step {
    CGFloat room = self.room, goal = _on ? room : 1.0;
    CGFloat next = fabs(goal - _shown) < 0.003 ? goal : _shown + (goal - _shown) * HDRBoostEase;
    next = MIN(next, room); // any more and everything bright would turn white
    if (next != _shown) {
        [self draw:_shown = next];
        _still = 0;
    } else if (!_on) {
        [self remove];
    } else if (++_still > HDRBoostPatience) {
        _link.paused = YES;
    }
}

- (void)draw:(CGFloat)light {
    id<CAMetalDrawable> drawable = [_layer nextDrawable];
    if (!drawable) return;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = drawable.texture;
    pass.colorAttachments[0].loadAction = MTLLoadActionClear;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(light, light, light, 1.0);
    id<MTLCommandBuffer> work = [_queue commandBuffer];
    [[work renderCommandEncoderWithDescriptor:pass] endEncoding];
    [work presentDrawable:drawable];
    [work commit];
}

@end
