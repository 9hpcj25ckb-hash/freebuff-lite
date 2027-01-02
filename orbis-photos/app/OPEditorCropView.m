// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - crop overlay for the editor.

#import "OPEditorCropView.h"

typedef NS_ENUM(NSInteger, OPCropGrab) {
    OPCropGrabNone = 0,
    OPCropGrabMove,
    OPCropGrabTopLeft,
    OPCropGrabTopRight,
    OPCropGrabBottomLeft,
    OPCropGrabBottomRight,
    OPCropGrabTop,
    OPCropGrabBottom,
    OPCropGrabLeft,
    OPCropGrabRight,
};

@interface OPEditorCropView ()
@property (nonatomic, assign) OPCropGrab grab;
@property (nonatomic, assign) CGRect startCrop;
@property (nonatomic, assign) CGPoint startPoint;
@end

@implementation OPEditorCropView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor clearColor];
    self.opaque = NO;
    self.contentMode = UIViewContentModeRedraw;
    self.multipleTouchEnabled = NO;
    _cropRectNormalized = CGRectMake(0.0, 0.0, 1.0, 1.0);
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"Crop area";
    self.accessibilityHint = @"Drag inside to move, or drag a corner to resize";
    return self;
}

- (void)setImageFrame:(CGRect)imageFrame {
    _imageFrame = imageFrame;
    [self setNeedsDisplay];
}

- (void)setCropRectNormalized:(CGRect)cropRectNormalized {
    _cropRectNormalized = cropRectNormalized;
    [self setNeedsDisplay];
}

- (CGRect)pixelCropRect {
    CGRect f = self.imageFrame;
    if (CGRectIsEmpty(f)) return CGRectZero;
    CGRect c = self.cropRectNormalized;
    return CGRectMake(f.origin.x + c.origin.x * f.size.width,
                      f.origin.y + c.origin.y * f.size.height,
                      c.size.width * f.size.width,
                      c.size.height * f.size.height);
}

#pragma mark - Drawing

- (void)drawRect:(CGRect)rect {
    (void)rect;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx || CGRectIsEmpty(self.imageFrame)) return;
    CGRect crop = [self pixelCropRect];

    // Dim everything outside the crop rectangle.
    UIBezierPath *dim = [UIBezierPath bezierPathWithRect:self.bounds];
    [dim appendPath:[UIBezierPath bezierPathWithRect:crop]];
    dim.usesEvenOddFillRule = YES;
    [[UIColor colorWithWhite:0.0 alpha:0.55] setFill];
    [dim fillWithBlendMode:kCGBlendModeNormal alpha:1.0];

    // Rule-of-thirds grid inside the crop rectangle.
    [[UIColor colorWithWhite:1.0 alpha:0.32] setStroke];
    UIBezierPath *grid = [UIBezierPath bezierPath];
    grid.lineWidth = 0.7;
    for (NSInteger i = 1; i < 3; i++) {
        CGFloat x = CGRectGetMinX(crop) + CGRectGetWidth(crop) * ((CGFloat)i / 3.0);
        [grid moveToPoint:CGPointMake(x, CGRectGetMinY(crop))];
        [grid addLineToPoint:CGPointMake(x, CGRectGetMaxY(crop))];
        CGFloat y = CGRectGetMinY(crop) + CGRectGetHeight(crop) * ((CGFloat)i / 3.0);
        [grid moveToPoint:CGPointMake(CGRectGetMinX(crop), y)];
        [grid addLineToPoint:CGPointMake(CGRectGetMaxX(crop), y)];
    }
    [grid stroke];

    // Crop border.
    UIBezierPath *border = [UIBezierPath bezierPathWithRect:crop];
    border.lineWidth = 1.5;
    [[UIColor colorWithWhite:1.0 alpha:0.95] setStroke];
    [border stroke];

    // Corner handles (L shapes).
    CGFloat arm = 22.0;
    CGFloat thickness = 4.0;
    [[UIColor whiteColor] setFill];
    NSArray<NSValue *> *corners = @[
        [NSValue valueWithCGPoint:CGPointMake(CGRectGetMinX(crop), CGRectGetMinY(crop))],
        [NSValue valueWithCGPoint:CGPointMake(CGRectGetMaxX(crop), CGRectGetMinY(crop))],
        [NSValue valueWithCGPoint:CGPointMake(CGRectGetMinX(crop), CGRectGetMaxY(crop))],
        [NSValue valueWithCGPoint:CGPointMake(CGRectGetMaxX(crop), CGRectGetMaxY(crop))],
    ];
    for (NSUInteger i = 0; i < corners.count; i++) {
        CGPoint p = corners[i].CGPointValue;
        CGFloat dirX = (i == 0 || i == 2) ? 1.0 : -1.0;
        CGFloat dirY = (i < 2) ? 1.0 : -1.0;
        CGRect horizontal = CGRectMake(dirX > 0 ? p.x : p.x - arm, dirY > 0 ? p.y : p.y - thickness,
                                       arm, thickness);
        CGRect vertical = CGRectMake(dirX > 0 ? p.x : p.x - thickness, dirY > 0 ? p.y : p.y - arm,
                                     thickness, arm);
        UIRectFill(horizontal);
        UIRectFill(vertical);
    }
}

#pragma mark - Touches

- (OPCropGrab)grabForPoint:(CGPoint)point {
    CGRect crop = [self pixelCropRect];
    if (CGRectIsEmpty(crop)) return OPCropGrabNone;
    CGFloat tolerance = 30.0;
    BOOL nearLeft = fabs(point.x - CGRectGetMinX(crop)) <= tolerance;
    BOOL nearRight = fabs(point.x - CGRectGetMaxX(crop)) <= tolerance;
    BOOL nearTop = fabs(point.y - CGRectGetMinY(crop)) <= tolerance;
    BOOL nearBottom = fabs(point.y - CGRectGetMaxY(crop)) <= tolerance;
    BOOL withinX = point.x >= CGRectGetMinX(crop) - tolerance && point.x <= CGRectGetMaxX(crop) + tolerance;
    BOOL withinY = point.y >= CGRectGetMinY(crop) - tolerance && point.y <= CGRectGetMaxY(crop) + tolerance;
    if (!withinX || !withinY) return OPCropGrabNone;
    if (nearLeft && nearTop) return OPCropGrabTopLeft;
    if (nearRight && nearTop) return OPCropGrabTopRight;
    if (nearLeft && nearBottom) return OPCropGrabBottomLeft;
    if (nearRight && nearBottom) return OPCropGrabBottomRight;
    BOOL inside = CGRectContainsPoint(crop, point);
    if (inside) {
        if (nearTop) return OPCropGrabTop;
        if (nearBottom) return OPCropGrabBottom;
        if (nearLeft) return OPCropGrabLeft;
        if (nearRight) return OPCropGrabRight;
        return OPCropGrabMove;
    }
    if (nearTop && point.x > CGRectGetMinX(crop) && point.x < CGRectGetMaxX(crop)) return OPCropGrabTop;
    if (nearBottom && point.x > CGRectGetMinX(crop) && point.x < CGRectGetMaxX(crop)) return OPCropGrabBottom;
    if (nearLeft && point.y > CGRectGetMinY(crop) && point.y < CGRectGetMaxY(crop)) return OPCropGrabLeft;
    if (nearRight && point.y > CGRectGetMinY(crop) && point.y < CGRectGetMaxY(crop)) return OPCropGrabRight;
    return OPCropGrabNone;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    CGPoint point = [[touches anyObject] locationInView:self];
    self.grab = [self grabForPoint:point];
    self.startPoint = point;
    self.startCrop = self.cropRectNormalized;
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.grab == OPCropGrabNone || CGRectIsEmpty(self.imageFrame)) return;
    CGPoint point = [[touches anyObject] locationInView:self];
    CGFloat dx = (point.x - self.startPoint.x) / self.imageFrame.size.width;
    CGFloat dy = (point.y - self.startPoint.y) / self.imageFrame.size.height;
    CGRect c = self.startCrop;
    const CGFloat minSize = 0.08;
    switch (self.grab) {
        case OPCropGrabMove: {
            c.origin.x = MIN(MAX(0.0, c.origin.x + dx), 1.0 - c.size.width);
            c.origin.y = MIN(MAX(0.0, c.origin.y + dy), 1.0 - c.size.height);
            break;
        }
        case OPCropGrabTopLeft: {
            CGFloat newX = MIN(MAX(0.0, c.origin.x + dx), CGRectGetMaxX(c) - minSize);
            CGFloat newY = MIN(MAX(0.0, c.origin.y + dy), CGRectGetMaxY(c) - minSize);
            c.size.width = CGRectGetMaxX(c) - newX;
            c.size.height = CGRectGetMaxY(c) - newY;
            c.origin = CGPointMake(newX, newY);
            break;
        }
        case OPCropGrabTopRight: {
            CGFloat newMaxX = MAX(MIN(1.0, CGRectGetMaxX(c) + dx), c.origin.x + minSize);
            CGFloat newY = MIN(MAX(0.0, c.origin.y + dy), CGRectGetMaxY(c) - minSize);
            c.size.width = newMaxX - c.origin.x;
            c.size.height = CGRectGetMaxY(c) - newY;
            c.origin.y = newY;
            break;
        }
        case OPCropGrabBottomLeft: {
            CGFloat newX = MIN(MAX(0.0, c.origin.x + dx), CGRectGetMaxX(c) - minSize);
            CGFloat newMaxY = MAX(MIN(1.0, CGRectGetMaxY(c) + dy), c.origin.y + minSize);
            c.size.width = CGRectGetMaxX(c) - newX;
            c.size.height = newMaxY - c.origin.y;
            c.origin.x = newX;
            break;
        }
        case OPCropGrabBottomRight: {
            CGFloat newMaxX = MAX(MIN(1.0, CGRectGetMaxX(c) + dx), c.origin.x + minSize);
            CGFloat newMaxY = MAX(MIN(1.0, CGRectGetMaxY(c) + dy), c.origin.y + minSize);
            c.size.width = newMaxX - c.origin.x;
            c.size.height = newMaxY - c.origin.y;
            break;
        }
        case OPCropGrabTop: {
            CGFloat newY = MIN(MAX(0.0, c.origin.y + dy), CGRectGetMaxY(c) - minSize);
            c.size.height = CGRectGetMaxY(c) - newY;
            c.origin.y = newY;
            break;
        }
        case OPCropGrabBottom: {
            CGFloat newMaxY = MAX(MIN(1.0, CGRectGetMaxY(c) + dy), c.origin.y + minSize);
            c.size.height = newMaxY - c.origin.y;
            break;
        }
        case OPCropGrabLeft: {
            CGFloat newX = MIN(MAX(0.0, c.origin.x + dx), CGRectGetMaxX(c) - minSize);
            c.size.width = CGRectGetMaxX(c) - newX;
            c.origin.x = newX;
            break;
        }
        case OPCropGrabRight: {
            CGFloat newMaxX = MAX(MIN(1.0, CGRectGetMaxX(c) + dx), c.origin.x + minSize);
            c.size.width = newMaxX - c.origin.x;
            break;
        }
        default:
            break;
    }
    self.cropRectNormalized = c;
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)touches;
    (void)event;
    if (self.grab != OPCropGrabNone && self.onCropChanged) {
        self.onCropChanged(self.cropRectNormalized);
    }
    self.grab = OPCropGrabNone;
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)touches;
    (void)event;
    self.grab = OPCropGrabNone;
}

@end
