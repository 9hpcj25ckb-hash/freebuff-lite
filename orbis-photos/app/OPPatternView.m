// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - 3x3 / 4x4 pattern lock drawing view.

#import "OPPatternView.h"
#import "OPCore.h"

@interface OPPatternView ()
@property (nonatomic, strong) NSMutableArray<NSNumber *> *selected;
@property (nonatomic, assign) CGPoint touchPoint;
@property (nonatomic, assign) BOOL tracking;
@end

@implementation OPPatternView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _gridSize = 3;
    _inputEnabled = YES;
    _selected = [NSMutableArray array];
    self.backgroundColor = [UIColor blackColor];
    self.opaque = YES;
    self.contentMode = UIViewContentModeRedraw;
    self.multipleTouchEnabled = NO;
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"Pattern lock";
    self.accessibilityHint = @"Drag across at least four dots";
    return self;
}

- (void)setGridSize:(NSInteger)gridSize {
    _gridSize = (gridSize == 4) ? 4 : 3;
    [self resetPattern];
    [self setNeedsDisplay];
}

- (void)setInputEnabled:(BOOL)inputEnabled {
    _inputEnabled = inputEnabled;
    if (!inputEnabled) [self resetPattern];
}

- (void)resetPattern {
    [self.selected removeAllObjects];
    self.tracking = NO;
    [self setNeedsDisplay];
}

#pragma mark - Geometry

- (CGFloat)cellSide {
    CGFloat side = MIN(self.bounds.size.width, self.bounds.size.height);
    return MAX(1.0, side / (CGFloat)self.gridSize);
}

- (CGPoint)centerForDot:(NSInteger)index {
    CGFloat cell = [self cellSide];
    NSInteger grid = self.gridSize;
    NSInteger row = index / grid;
    NSInteger column = index % grid;
    CGFloat originX = (self.bounds.size.width - cell * (CGFloat)grid) / 2.0;
    CGFloat originY = (self.bounds.size.height - cell * (CGFloat)grid) / 2.0;
    return CGPointMake(originX + cell * ((CGFloat)column + 0.5),
                       originY + cell * ((CGFloat)row + 0.5));
}

- (CGFloat)dotRadius {
    CGFloat cell = [self cellSide];
    return cell * (self.gridSize == 4 ? 0.095 : 0.115);
}

- (NSInteger)dotNearPoint:(CGPoint)point {
    CGFloat cell = [self cellSide];
    CGFloat maxDistance = cell * 0.36;
    NSInteger best = NSNotFound;
    CGFloat bestDistance = maxDistance;
    NSInteger total = self.gridSize * self.gridSize;
    for (NSInteger i = 0; i < total; i++) {
        CGPoint center = [self centerForDot:i];
        CGFloat dx = center.x - point.x;
        CGFloat dy = center.y - point.y;
        CGFloat distance = sqrt(dx * dx + dy * dy);
        if (distance < bestDistance) {
            bestDistance = distance;
            best = i;
        }
    }
    return best;
}

#pragma mark - Touch handling

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.inputEnabled) return;
    [self.selected removeAllObjects];
    self.tracking = YES;
    self.touchPoint = [[touches anyObject] locationInView:self];
    [self op_addDotAtPoint:self.touchPoint];
    [self setNeedsDisplay];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.inputEnabled || !self.tracking) return;
    self.touchPoint = [[touches anyObject] locationInView:self];
    [self op_addDotAtPoint:self.touchPoint];
    [self setNeedsDisplay];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.tracking) return;
    self.tracking = NO;
    self.touchPoint = [[touches anyObject] locationInView:self];
    [self op_addDotAtPoint:self.touchPoint];
    [self setNeedsDisplay];
    if (self.selected.count >= (NSUInteger)OP_LOCK_PATTERN_MIN_POINTS) {
        NSMutableString *pattern = [NSMutableString stringWithFormat:@"p%ld:", (long)self.gridSize];
        for (NSUInteger i = 0; i < self.selected.count; i++) {
            if (i > 0) [pattern appendString:@","];
            [pattern appendFormat:@"%ld", (long)self.selected[i].integerValue];
        }
        NSString *value = [pattern copy];
        if (self.onPatternComplete) self.onPatternComplete(value);
    } else {
        // Too short: clear after a moment so the dots are not left behind.
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            OPPatternView *strongSelf = weakSelf;
            if (strongSelf && !strongSelf.tracking) [strongSelf resetPattern];
        });
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)touches;
    (void)event;
    self.tracking = NO;
    [self resetPattern];
}

- (void)op_addDotAtPoint:(CGPoint)point {
    NSInteger dot = [self dotNearPoint:point];
    if (dot == NSNotFound) return;
    NSNumber *value = @(dot);
    if (![self.selected containsObject:value]) [self.selected addObject:value];
}

#pragma mark - Drawing

- (void)drawRect:(CGRect)rect {
    (void)rect;
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (!context) return;
    [[UIColor blackColor] setFill];
    UIRectFill(self.bounds);

    NSInteger total = self.gridSize * self.gridSize;
    CGFloat radius = [self dotRadius];
    BOOL isIPadLarge = (self.gridSize == 3);
    (void)isIPadLarge;

    // Lines between selected dots.
    UIBezierPath *path = [UIBezierPath bezierPath];
    path.lineWidth = 5.0;
    path.lineCapStyle = kCGLineCapRound;
    path.lineJoinStyle = kCGLineJoinRound;
    for (NSUInteger i = 0; i < self.selected.count; i++) {
        CGPoint center = [self centerForDot:self.selected[i].integerValue];
        if (i == 0) [path moveToPoint:center];
        else [path addLineToPoint:center];
    }
    if (self.tracking && self.selected.count > 0) {
        CGPoint last = [self centerForDot:self.selected.lastObject.integerValue];
        CGFloat dx = self.touchPoint.x - last.x;
        CGFloat dy = self.touchPoint.y - last.y;
        if (sqrt(dx * dx + dy * dy) > 4.0) [path addLineToPoint:self.touchPoint];
    }
    [[UIColor colorWithRed:0.12 green:0.48 blue:1.0 alpha:1.0] setStroke];
    [path stroke];

    // Dots.
    for (NSInteger i = 0; i < total; i++) {
        CGPoint center = [self centerForDot:i];
        BOOL chosen = [self.selected containsObject:@(i)];
        CGRect dotRect = CGRectMake(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0);
        if (chosen) {
            [[UIColor colorWithRed:0.12 green:0.48 blue:1.0 alpha:1.0] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:dotRect] fill];
            CGRect inner = CGRectInset(dotRect, radius * 0.62, radius * 0.62);
            [[UIColor whiteColor] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:inner] fill];
        } else {
            [[UIColor colorWithWhite:0.0 alpha:1.0] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:dotRect] fill];
            [[UIColor colorWithWhite:0.42 alpha:1.0] setStroke];
            UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(dotRect, 1.5, 1.5)];
            ring.lineWidth = 2.5;
            [ring stroke];
        }
    }
}

- (void)shake {
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    animation.values = @[@0.0, @-14.0, @14.0, @-10.0, @10.0, @-5.0, @5.0, @0.0];
    animation.duration = 0.42;
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self.layer addAnimation:animation forKey:@"OPPatternShake"];
}

@end
