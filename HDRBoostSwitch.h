#import <Foundation/Foundation.h>

extern NSNotificationName const HDRBoostDidChange;

@interface HDRBoostSwitch : NSObject
@property (class, nonatomic) BOOL on;
@property (class, nonatomic, readonly) BOOL supported; // whether this screen can do hdr at all
@property (class, nonatomic, readonly) BOOL lowPower;  // low power mode in which there is none
@property (class, nonatomic, readonly) BOOL active;    // on with neither of them in the way
@end
