#import <Foundation/Foundation.h>

@interface HDRBoostLight : NSObject
@property (class, nonatomic, readonly) HDRBoostLight *shared;
- (void)start;
@end
