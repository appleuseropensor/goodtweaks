#import <UIKit/UIKit.h>
#import <math.h>

// Приватные классы iOS 12
@interface VolumeControl : NSObject
- (float)getMediaVolume;
@end

@interface AVSystemController : NSObject
+ (instancetype)sharedAVSystemController;
- (BOOL)getActiveCategoryVolume:(float *)volume andName:(NSString **)name;
@end

static const CGFloat kWidth = 46.0, kHeight = 180.0, kX = 12.0, kY = 118.0;
static const CGFloat kMaxStretch = 30.0;

#pragma mark - Window

@interface SVWindow : UIWindow
@end

@implementation SVWindow
- (BOOL)_ignoresHitTest { return YES; }
- (BOOL)_shouldCreateContextAsSecure { return YES; } // видно на экране блокировки
@end

#pragma mark - HUD

@interface SVHUD : NSObject
+ (instancetype)shared;
- (void)showVolume:(float)volume;
- (void)stretch:(int)direction;
@end

@implementation SVHUD {
    SVWindow *_window;
    UIView *_container;          // тень + позиция
    UIVisualEffectView *_glass;  // капсула
    UIView *_fill;
    CAShapeLayer *_icon;
    float _volume;
    CGFloat _stretch;
    int _direction;
    int _presses;
    BOOL _visible;
}

+ (instancetype)shared {
    static SVHUD *hud;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ hud = [SVHUD new]; });
    return hud;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;

    _window = [[SVWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    _window.windowLevel = UIWindowLevelStatusBar + 1100.0;
    _window.backgroundColor = UIColor.clearColor;
    _window.userInteractionEnabled = NO;
    _window.hidden = YES;

    _container = [[UIView alloc] initWithFrame:CGRectMake(kX, kY, kWidth, kHeight)];
    _container.alpha = 0.0;
    _container.layer.shadowColor = UIColor.blackColor.CGColor;
    _container.layer.shadowOpacity = 0.25;
    _container.layer.shadowRadius = 10.0;
    _container.layer.shadowOffset = CGSizeMake(0, 4);
    [_window addSubview:_container];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleDark];
    _glass = [[UIVisualEffectView alloc] initWithEffect:blur];
    _glass.frame = _container.bounds;
    _glass.clipsToBounds = YES;
    _glass.layer.cornerRadius = kWidth / 2.0;
    _glass.layer.borderWidth = 0.5;
    _glass.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    [_container addSubview:_glass];

    _fill = [UIView new];
    _fill.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.92];
    [_glass.contentView addSubview:_fill];

    // Значок динамика
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(0, 5)];
    [p addLineToPoint:CGPointMake(4, 5)];
    [p addLineToPoint:CGPointMake(10, 0)];
    [p addLineToPoint:CGPointMake(10, 16)];
    [p addLineToPoint:CGPointMake(4, 11)];
    [p addLineToPoint:CGPointMake(0, 11)];
    [p closePath];
    _icon = [CAShapeLayer layer];
    _icon.path = p.CGPath;
    _icon.bounds = CGRectMake(0, 0, 10, 16);
    _icon.fillColor = [UIColor colorWithWhite:0.5 alpha:1.0].CGColor;
    [_glass.contentView.layer addSublayer:_icon];

    return self;
}

// Вся геометрия зависит от _volume и _stretch
- (void)applyLayout {
    CGFloat w = kWidth - _stretch * 0.3;              // сужение, как у резины
    CGFloat h = kHeight + _stretch;
    CGFloat y = (_direction > 0) ? kY - _stretch : kY; // тянем от противоположного края
    CGFloat x = kX + (kWidth - w) / 2.0;

    _container.frame = CGRectMake(x, y, w, h);
    _glass.frame = CGRectMake(0, 0, w, h);
    _glass.layer.cornerRadius = w / 2.0;

    CGFloat fh = h * _volume;
    _fill.frame = CGRectMake(0, h - fh, w, fh);
    _icon.position = CGPointMake(w / 2.0, h - 24.0);
}

- (void)showVolume:(float)volume {
    _volume = fminf(fmaxf(volume, 0.0f), 1.0f);

    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hide) object:nil];
    [self performSelector:@selector(hide) withObject:nil afterDelay:1.6];

    if (!_visible) {
        _visible = YES;
        _stretch = 0;
        _window.hidden = NO;
        [self applyLayout];
        _container.transform = CGAffineTransformMakeTranslation(-70, 0);
    }

    [UIView animateWithDuration:0.28
                          delay:0
         usingSpringWithDamping:0.85
          initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        self->_container.alpha = 1.0;
        self->_container.transform = CGAffineTransformIdentity;
        [self applyLayout];
    } completion:nil];
}

- (void)stretch:(int)direction {
    if (direction != _direction) _presses = 0;
    _direction = direction;
    _presses++;
    // Чем дольше тянем, тем сильнее сопротивление
    _stretch = kMaxStretch * (1.0 - exp(-0.6 * _presses));

    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(release_) object:nil];
    [UIView animateWithDuration:0.14
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut
                     animations:^{ [self applyLayout]; }
                     completion:nil];
    [self performSelector:@selector(release_) withObject:nil afterDelay:0.22];
}

- (void)release_ {
    _presses = 0;
    _stretch = 0;
    [UIView animateWithDuration:0.55
                          delay:0
         usingSpringWithDamping:0.45
          initialSpringVelocity:0.6
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ [self applyLayout]; }
                     completion:nil];
}

- (void)hide {
    _visible = NO;
    [UIView animateWithDuration:0.25
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        self->_container.alpha = 0.0;
        self->_container.transform = CGAffineTransformMakeTranslation(-70, 0);
    } completion:^(BOOL finished) {
        if (!self->_visible) self->_window.hidden = YES;
    }];
}

@end

#pragma mark - Hooks

static float SVCurrentVolume(VolumeControl *control) {
    Class cls = NSClassFromString(@"AVSystemController");
    float v = 0;
    NSString *name = nil;
    if (cls && [[cls sharedAVSystemController] getActiveCategoryVolume:&v andName:&name]) return v;
    return [control getMediaVolume];
}

%hook VolumeControl

- (void)increaseVolume {
    BOOL atLimit = SVCurrentVolume(self) >= 0.999f;
    %orig;
    if (atLimit) {
        [[SVHUD shared] showVolume:1.0f];
        [[SVHUD shared] stretch:1];
    }
}

- (void)decreaseVolume {
    BOOL atLimit = SVCurrentVolume(self) <= 0.001f;
    %orig;
    if (atLimit) {
        [[SVHUD shared] showVolume:0.0f];
        [[SVHUD shared] stretch:-1];
    }
}

// Вместо квадратного системного HUD показываем свой
- (void)_presentVolumeHUDWithMode:(int)mode volume:(float)volume {
    [[SVHUD shared] showVolume:volume];
}

%end

#pragma mark - Пункт управления

static const CGFloat kCCMaxStretch = 24.0;

@class SVStretcher;
@interface CCUIModuleSliderView : UIControl
@property (nonatomic, retain) SVStretcher *svStretcher;
- (float)value;
@end

@interface SVStretcher : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) CCUIModuleSliderView *slider;
@end

@implementation SVStretcher {
    __weak UIView *_target;
    CGAffineTransform _base;
    CGFloat _anchorY;
    int _direction;   // 1 = вверх, -1 = вниз, 0 = не тянем
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

// Самый верхний предок того же размера: вместе с ним тянутся фон и скругления модуля
- (UIView *)stretchTarget {
    UIView *view = self.slider;
    CGSize size = view.bounds.size;
    while (view.superview &&
           fabs(view.superview.bounds.size.width - size.width) < 8.0 &&
           fabs(view.superview.bounds.size.height - size.height) < 8.0) {
        view = view.superview;
    }
    return view;
}

- (void)pan:(UIPanGestureRecognizer *)g {
    CCUIModuleSliderView *slider = self.slider;
    if (!slider) return;

    if (g.state == UIGestureRecognizerStateBegan) {
        [self release_];
    } else if (g.state != UIGestureRecognizerStateChanged) {
        [self release_];
        return;
    }

    CGFloat y = [g locationInView:nil].y; // координаты окна не зависят от transform
    CGFloat vy = [g velocityInView:nil].y;
    float value = [slider value];

    if (_direction == 0) {
        if (value >= 0.999f && vy < 0) _direction = 1;
        else if (value <= 0.001f && vy > 0) _direction = -1;
        else return;
        _anchorY = y;
        _target = [self stretchTarget];
        _base = _target.transform;
    }

    CGFloat over = (_direction > 0) ? _anchorY - y : y - _anchorY;
    if (over <= 0) { [self release_]; return; }

    UIView *target = _target;
    CGFloat w = target.bounds.size.width, h = target.bounds.size.height;
    if (w <= 0 || h <= 0) return;

    CGFloat s = kCCMaxStretch * (1.0 - exp(-over / 80.0));
    CGAffineTransform t = CGAffineTransformMakeTranslation(0, -_direction * s / 2.0);
    t = CGAffineTransformScale(t, 1.0 - s * 0.3 / w, 1.0 + s / h);
    target.transform = CGAffineTransformConcat(t, _base);
}

- (void)release_ {
    if (_direction == 0) return;
    _direction = 0;
    UIView *target = _target;
    CGAffineTransform base = _base;
    [UIView animateWithDuration:0.55
                          delay:0
         usingSpringWithDamping:0.45
          initialSpringVelocity:0.6
                        options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{ target.transform = base; }
                     completion:nil];
}

@end

%hook CCUIModuleSliderView
%property (nonatomic, retain) SVStretcher *svStretcher;

- (void)didMoveToWindow {
    %orig;
    if (!self.window || self.svStretcher) return;

    SVStretcher *stretcher = [SVStretcher new];
    stretcher.slider = self;
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:stretcher action:@selector(pan:)];
    pan.delegate = stretcher;
    pan.cancelsTouchesInView = NO; // сам ползунок работает как раньше
    pan.delaysTouchesEnded = NO;
    [self addGestureRecognizer:pan];
    self.svStretcher = stretcher;
}

%end
