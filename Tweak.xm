#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "HDRBoostButton.h"
#import "HDRBoostLight.h"
#import "HDRBoostSun.h"

static const CGFloat HDRBoostLabelRoom = 4.0; // on each side
static const CGFloat HDRBoostRowGap = 24.0;

static id HDRBoostPart(id owner, const char *name) {
    Ivar part = class_getInstanceVariable([owner class], name);
    return part ? object_getIvar(owner, part) : nil;
}

%hook CCUIDisplayBackgroundViewController

- (void)setFooterButtons:(NSArray<UIViewController *> *)buttons {
    %orig([buttons arrayByAddingObject:[HDRBoostButton button]]);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [HDRBoostSun addTo:HDRBoostPart(self, "_packageView")];
}

- (void)_updateFooterButtonsLayoutIfNecessary {
    %orig;
    NSArray<UIViewController *> *buttons = HDRBoostPart(self, "_footerButtons");
    if (buttons.count < 4) return;
    CGRect first = buttons.firstObject.view.frame, last = buttons.lastObject.view.frame;
    if (first.origin.y == last.origin.y) {
        for (UIViewController *button in buttons) button.view.frame = CGRectInset(button.view.frame, -HDRBoostLabelRoom, 0.0);
        return;
    }
    CGFloat width = first.size.width / 2.0, height = 0.0, rows = (buttons.count + 1) / 2;
    for (UIViewController *button in buttons) height = MAX(height, button.view.frame.size.height);
    CGFloat step = height + HDRBoostRowGap, top = (first.origin.y + CGRectGetMaxY(last) - rows * step + HDRBoostRowGap) / 2.0;
    [buttons enumerateObjectsUsingBlock:^(UIViewController *button, NSUInteger i, BOOL *_) {
        button.view.frame = CGRectIntegral(CGRectMake(first.origin.x + i % 2 * width, top + i / 2 * step, width, height));
    }];
}

%end

%hook CCUIDisplayModuleViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    id slider = HDRBoostPart(self, "_sliderView");
    [HDRBoostSun addTo:HDRBoostPart(slider, "_activeGlyphView")];
    [HDRBoostSun addTo:HDRBoostPart(slider, "_compensatingGlyphView")];
}

%end

%hook CCUICAPackageView

- (void)setStateName:(NSString *)name {
    %orig;
    [HDRBoostSun update:self];
}

%end

%ctor {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *_) {
        [HDRBoostLight.shared start];
        dlopen("/System/Library/ControlCenter/Bundles/DisplayModule.bundle/DisplayModule", RTLD_NOW); // ios only does it later
        %init;
    }];
}
