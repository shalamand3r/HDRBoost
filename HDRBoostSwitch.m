#import "HDRBoostSwitch.h"
#import <UIKit/UIKit.h>

NSNotificationName const HDRBoostDidChange = @"HDRBoostDidChange";
static NSString *const HDRBoostOnKey = @"enabled";
static NSUserDefaults *HDRBoostDefaults;

@interface UIScreen (HDRBoost)
- (CGFloat)_extendedDynamicRangePotentialHeadroom; // ios 15
@end

@implementation HDRBoostSwitch

+ (void)initialize {
    HDRBoostDefaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.shalamand3r.hdrboost"];
    [NSNotificationCenter.defaultCenter addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *_) { [self tell]; }];
}

+ (void)tell {
    [NSNotificationCenter.defaultCenter postNotificationName:HDRBoostDidChange object:nil];
}

+ (BOOL)on {
    return [HDRBoostDefaults boolForKey:HDRBoostOnKey];
}

+ (void)setOn:(BOOL)on {
    [HDRBoostDefaults setBool:on forKey:HDRBoostOnKey];
    [self tell];
}

+ (BOOL)supported {
    if (@available(iOS 16.0, *)) return UIScreen.mainScreen.potentialEDRHeadroom > 1.0;
    return UIScreen.mainScreen._extendedDynamicRangePotentialHeadroom > 1.0;
}

+ (BOOL)lowPower {
    return NSProcessInfo.processInfo.lowPowerModeEnabled;
}

+ (BOOL)active {
    return self.on && self.supported && !self.lowPower;
}

@end
