#import <UIKit/UIKit.h>

@interface HDRBoostSun : NSObject
+ (void)addTo:(UIView *)view; // the view that draws the sun
+ (void)update:(UIView *)view; // when control center has changed it other views are left alone
@end
