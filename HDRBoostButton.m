#import "HDRBoostButton.h"
#import "HDRBoostSwitch.h"

static UIImage *HDRBoostGlyph(void) {
    NSAttributedString *text = [[NSAttributedString alloc] initWithString:@"HDR" attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15.0 weight:UIFontWeightHeavy] }];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:text.size] imageWithActions:^(UIGraphicsImageRendererContext *_) { [text drawAtPoint:CGPointZero]; }];
}

static NSString *HDRBoostState(BOOL on) {
    NSBundle *apples = [NSBundle bundleForClass:NSClassFromString(@"CCUIDisplayModule")];
    NSString *key = on ? @"CONTROL_CENTER_STATUS_TRUE_TONE_ON" : @"CONTROL_CENTER_STATUS_TRUE_TONE_OFF";
    return [apples localizedStringForKey:key value:on ? @"On" : @"Off" table:nil];
}

static NSString *HDRBoostLowPower(void) {
    NSBundle *apples = [NSBundle bundleWithPath:@"/System/Library/ControlCenter/Bundles/LowPowerModule.bundle"];
    return [apples objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: @"Low Power Mode";
}

@implementation HDRBoostButton {
    UITapGestureRecognizer *_refusal;
}

+ (instancetype)button {
    HDRBoostButton *button = [[self alloc] initWithGlyphImage:HDRBoostGlyph() highlightColor:UIColor.systemYellowColor];
    button.title = @"HDR";
    button.labelsVisible = YES;
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _refusal = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(refuse)];
    [self.view addGestureRecognizer:_refusal];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(update) name:HDRBoostDidChange object:nil];
    [self update];
}

- (BOOL)_canShowWhileLocked {
    return YES;
}

- (void)update {
    NSString *problem = HDRBoostSwitch.lowPower ? HDRBoostLowPower() : HDRBoostSwitch.supported ? nil : @"Unsupported";
    self.inoperative = problem != nil; // grey and without a reaction to touches
    self.enabled = HDRBoostSwitch.active;
    self.subtitle = problem ?: HDRBoostState(HDRBoostSwitch.on);
    _refusal.enabled = problem != nil;
}

- (void)buttonTapped:(id)sender {
    HDRBoostSwitch.on = !HDRBoostSwitch.on;
}

- (void)refuse {
    CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    shake.values = @[@0, @-7, @6, @-5, @4, @-2, @0];
    shake.duration = 0.4;
    [self.view.layer addAnimation:shake forKey:nil];
    [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
}

@end
