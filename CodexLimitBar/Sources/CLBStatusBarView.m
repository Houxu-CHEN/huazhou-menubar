#import "CLBStatusBarView.h"
#include <math.h>


static NSBezierPath *ClaudeSparkleBezierPath(NSRect targetRect) {
    NSBezierPath *path = [NSBezierPath bezierPath];

    [path moveToPoint:NSMakePoint(4.709, 15.955)];
    [path relativeLineToPoint:NSMakePoint(4.72, -2.647)];
    [path relativeLineToPoint:NSMakePoint(0.08, -0.23)];
    [path relativeLineToPoint:NSMakePoint(-0.08, -0.128)];
    [path lineToPoint:NSMakePoint(9.2, path.currentPoint.y)];
    [path relativeLineToPoint:NSMakePoint(-0.79, -0.048)];
    [path relativeLineToPoint:NSMakePoint(-2.698, -0.073)];
    [path relativeLineToPoint:NSMakePoint(-2.339, -0.097)];
    [path relativeLineToPoint:NSMakePoint(-2.266, -0.122)];
    [path relativeLineToPoint:NSMakePoint(-0.571, -0.121)];
    [path lineToPoint:NSMakePoint(0.0, 11.784)];
    [path relativeLineToPoint:NSMakePoint(0.055, -0.352)];
    [path relativeLineToPoint:NSMakePoint(0.48, -0.321)];
    [path relativeLineToPoint:NSMakePoint(0.686, 0.06)];
    [path relativeLineToPoint:NSMakePoint(1.52, 0.103)];
    [path relativeLineToPoint:NSMakePoint(2.278, 0.158)];
    [path relativeLineToPoint:NSMakePoint(1.652, 0.097)];
    [path relativeLineToPoint:NSMakePoint(2.449, 0.255)];
    [path relativeLineToPoint:NSMakePoint(0.389, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.055, -0.157)];
    [path relativeLineToPoint:NSMakePoint(-0.134, -0.098)];
    [path relativeLineToPoint:NSMakePoint(-0.103, -0.097)];
    [path relativeLineToPoint:NSMakePoint(-2.358, -1.596)];
    [path relativeLineToPoint:NSMakePoint(-2.552, -1.688)];
    [path relativeLineToPoint:NSMakePoint(-1.336, -0.972)];
    [path relativeLineToPoint:NSMakePoint(-0.724, -0.491)];
    [path relativeLineToPoint:NSMakePoint(-0.364, -0.462)];
    [path relativeLineToPoint:NSMakePoint(-0.158, -1.008)];
    [path relativeLineToPoint:NSMakePoint(0.656, -0.722)];
    [path relativeLineToPoint:NSMakePoint(0.881, 0.06)];
    [path relativeLineToPoint:NSMakePoint(0.225, 0.061)];
    [path relativeLineToPoint:NSMakePoint(0.893, 0.686)];
    [path relativeLineToPoint:NSMakePoint(1.908, 1.476)];
    [path relativeLineToPoint:NSMakePoint(2.491, 1.833)];
    [path relativeLineToPoint:NSMakePoint(0.365, 0.304)];
    [path relativeLineToPoint:NSMakePoint(0.145, -0.103)];
    [path relativeLineToPoint:NSMakePoint(0.019, -0.073)];
    [path relativeLineToPoint:NSMakePoint(-0.164, -0.273)];
    [path relativeLineToPoint:NSMakePoint(-1.355, -2.446)];
    [path relativeLineToPoint:NSMakePoint(-1.445, -2.489)];
    [path relativeLineToPoint:NSMakePoint(-0.643, -1.032)];
    [path relativeLineToPoint:NSMakePoint(-0.17, -0.619)];

    // SVG: a 2.957 2.957 0 0 1 -0.104 -0.729
    {
        NSPoint p0 = path.currentPoint;
        NSPoint p1 = NSMakePoint(p0.x - 0.104, p0.y - 0.729);
        CGFloat r = 2.957;
        CGFloat dx = p1.x - p0.x;
        CGFloat dy = p1.y - p0.y;
        CGFloat d = hypot(dx, dy);
        CGFloat h = sqrt(MAX(0.0, r * r - (d * d) / 4.0));
        NSPoint mid = NSMakePoint((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5);
        // sweepFlag = 1 in SVG (Y-down) -> center is to the right of p0->p1
        NSPoint center = NSMakePoint(mid.x - (dy / d) * h, mid.y + (dx / d) * h);
        CGFloat startAngle = atan2(p0.y - center.y, p0.x - center.x) * 180.0 / M_PI;
        CGFloat endAngle = atan2(p1.y - center.y, p1.x - center.x) * 180.0 / M_PI;
        [path appendBezierPathWithArcWithCenter:center
                                         radius:r
                                     startAngle:startAngle
                                       endAngle:endAngle
                                      clockwise:NO];
    }

    [path lineToPoint:NSMakePoint(6.283, 0.134)];
    [path lineToPoint:NSMakePoint(6.696, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.996, 0.134)];
    [path relativeLineToPoint:NSMakePoint(0.42, 0.364)];
    [path relativeLineToPoint:NSMakePoint(0.62, 1.414)];
    [path relativeLineToPoint:NSMakePoint(1.002, 2.229)];
    [path relativeLineToPoint:NSMakePoint(1.555, 3.03)];
    [path relativeLineToPoint:NSMakePoint(0.456, 0.898)];
    [path relativeLineToPoint:NSMakePoint(0.243, 0.832)];
    [path relativeLineToPoint:NSMakePoint(0.091, 0.255)];
    [path relativeLineToPoint:NSMakePoint(0.158, 0.0)];
    [path lineToPoint:NSMakePoint(path.currentPoint.x, 9.01)];
    [path relativeLineToPoint:NSMakePoint(0.128, -1.706)];
    [path relativeLineToPoint:NSMakePoint(0.237, -2.095)];
    [path relativeLineToPoint:NSMakePoint(0.23, -2.695)];
    [path relativeLineToPoint:NSMakePoint(0.08, -0.76)];
    [path relativeLineToPoint:NSMakePoint(0.376, -0.91)];
    [path relativeLineToPoint:NSMakePoint(0.747, -0.492)];
    [path relativeLineToPoint:NSMakePoint(0.584, 0.28)];
    [path relativeLineToPoint:NSMakePoint(0.48, 0.685)];
    [path relativeLineToPoint:NSMakePoint(-0.067, 0.444)];
    [path relativeLineToPoint:NSMakePoint(-0.286, 1.851)];
    [path relativeLineToPoint:NSMakePoint(-0.559, 2.903)];
    [path relativeLineToPoint:NSMakePoint(-0.364, 1.942)];
    [path relativeLineToPoint:NSMakePoint(0.212, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.243, -0.242)];
    [path relativeLineToPoint:NSMakePoint(0.985, -1.306)];
    [path relativeLineToPoint:NSMakePoint(1.652, -2.064)];
    [path relativeLineToPoint:NSMakePoint(0.73, -0.82)];
    [path relativeLineToPoint:NSMakePoint(0.85, -0.904)];
    [path relativeLineToPoint:NSMakePoint(0.547, -0.431)];
    [path relativeLineToPoint:NSMakePoint(1.033, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.76, 1.129)];
    [path relativeLineToPoint:NSMakePoint(-0.34, 1.166)];
    [path relativeLineToPoint:NSMakePoint(-1.064, 1.347)];
    [path relativeLineToPoint:NSMakePoint(-0.881, 1.142)];
    [path relativeLineToPoint:NSMakePoint(-1.264, 1.7)];
    [path relativeLineToPoint:NSMakePoint(-0.79, 1.36)];
    [path relativeLineToPoint:NSMakePoint(0.073, 0.11)];
    [path relativeLineToPoint:NSMakePoint(0.188, -0.02)];
    [path relativeLineToPoint:NSMakePoint(2.856, -0.606)];
    [path relativeLineToPoint:NSMakePoint(1.543, -0.28)];
    [path relativeLineToPoint:NSMakePoint(1.841, -0.315)];
    [path relativeLineToPoint:NSMakePoint(0.833, 0.388)];
    [path relativeLineToPoint:NSMakePoint(0.091, 0.395)];
    [path relativeLineToPoint:NSMakePoint(-0.328, 0.807)];
    [path relativeLineToPoint:NSMakePoint(-1.969, 0.486)];
    [path relativeLineToPoint:NSMakePoint(-2.309, 0.462)];
    [path relativeLineToPoint:NSMakePoint(-3.439, 0.813)];
    [path relativeLineToPoint:NSMakePoint(-0.042, 0.03)];
    [path relativeLineToPoint:NSMakePoint(0.049, 0.061)];
    [path relativeLineToPoint:NSMakePoint(1.549, 0.146)];
    [path relativeLineToPoint:NSMakePoint(0.662, 0.036)];
    [path relativeLineToPoint:NSMakePoint(1.622, 0.0)];
    [path relativeLineToPoint:NSMakePoint(3.02, 0.225)];
    [path relativeLineToPoint:NSMakePoint(0.79, 0.522)];
    [path relativeLineToPoint:NSMakePoint(0.474, 0.638)];
    [path relativeLineToPoint:NSMakePoint(-0.079, 0.485)];
    [path relativeLineToPoint:NSMakePoint(-1.215, 0.62)];
    [path relativeLineToPoint:NSMakePoint(-1.64, -0.389)];
    [path relativeLineToPoint:NSMakePoint(-3.829, -0.91)];
    [path relativeLineToPoint:NSMakePoint(-1.312, -0.329)];
    [path relativeLineToPoint:NSMakePoint(-0.182, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.0, 0.11)];
    [path relativeLineToPoint:NSMakePoint(1.093, 1.068)];
    [path relativeLineToPoint:NSMakePoint(2.006, 1.81)];
    [path relativeLineToPoint:NSMakePoint(2.509, 2.33)];
    [path relativeLineToPoint:NSMakePoint(0.127, 0.578)];
    [path relativeLineToPoint:NSMakePoint(-0.322, 0.455)];
    [path relativeLineToPoint:NSMakePoint(-0.34, -0.049)];
    [path relativeLineToPoint:NSMakePoint(-2.205, -1.657)];
    [path relativeLineToPoint:NSMakePoint(-0.851, -0.747)];
    [path relativeLineToPoint:NSMakePoint(-1.926, -1.62)];
    [path relativeLineToPoint:NSMakePoint(-0.128, 0.0)];
    [path relativeLineToPoint:NSMakePoint(0.0, 0.17)];
    [path relativeLineToPoint:NSMakePoint(0.444, 0.649)];
    [path relativeLineToPoint:NSMakePoint(2.345, 3.521)];
    [path relativeLineToPoint:NSMakePoint(0.122, 1.08)];
    [path relativeLineToPoint:NSMakePoint(-0.17, 0.353)];
    [path relativeLineToPoint:NSMakePoint(-0.608, 0.213)];
    [path relativeLineToPoint:NSMakePoint(-0.668, -0.122)];
    [path relativeLineToPoint:NSMakePoint(-1.374, -1.925)];
    [path relativeLineToPoint:NSMakePoint(-1.415, -2.167)];
    [path relativeLineToPoint:NSMakePoint(-1.143, -1.943)];
    [path relativeLineToPoint:NSMakePoint(-0.14, 0.08)];
    [path relativeLineToPoint:NSMakePoint(-0.674, 7.254)];
    [path relativeLineToPoint:NSMakePoint(-0.316, 0.37)];
    [path relativeLineToPoint:NSMakePoint(-0.729, 0.28)];
    [path relativeLineToPoint:NSMakePoint(-0.607, -0.461)];
    [path relativeLineToPoint:NSMakePoint(-0.322, -0.747)];
    [path relativeLineToPoint:NSMakePoint(0.322, -1.476)];
    [path relativeLineToPoint:NSMakePoint(0.389, -1.924)];
    [path relativeLineToPoint:NSMakePoint(0.315, -1.53)];
    [path relativeLineToPoint:NSMakePoint(0.286, -1.9)];
    [path relativeLineToPoint:NSMakePoint(0.17, -0.632)];
    [path relativeLineToPoint:NSMakePoint(-0.012, -0.042)];
    [path relativeLineToPoint:NSMakePoint(-0.14, 0.018)];
    [path relativeLineToPoint:NSMakePoint(-1.434, 1.967)];
    [path relativeLineToPoint:NSMakePoint(-2.18, 2.945)];
    [path relativeLineToPoint:NSMakePoint(-1.726, 1.845)];
    [path relativeLineToPoint:NSMakePoint(-0.414, 0.164)];
    [path relativeLineToPoint:NSMakePoint(-0.717, -0.37)];
    [path relativeLineToPoint:NSMakePoint(0.067, -0.662)];
    [path relativeLineToPoint:NSMakePoint(0.401, -0.589)];
    [path relativeLineToPoint:NSMakePoint(2.388, -3.036)];
    [path relativeLineToPoint:NSMakePoint(1.44, -1.882)];
    [path relativeLineToPoint:NSMakePoint(0.93, -1.086)];
    [path relativeLineToPoint:NSMakePoint(-0.006, -0.158)];
    [path relativeLineToPoint:NSMakePoint(-0.055, 0.0)];
    [path lineToPoint:NSMakePoint(4.132, 18.56)];
    [path relativeLineToPoint:NSMakePoint(-1.13, 0.146)];
    [path relativeLineToPoint:NSMakePoint(-0.487, -0.456)];
    [path relativeLineToPoint:NSMakePoint(0.061, -0.746)];
    [path relativeLineToPoint:NSMakePoint(0.231, -0.243)];
    [path relativeLineToPoint:NSMakePoint(1.908, -1.312)];
    [path relativeLineToPoint:NSMakePoint(-0.006, 0.006)];
    [path closePath];

    // 将 SVG (Y 轴向下, 24x24) 翻转并缩放到目标矩形
    NSAffineTransform *transform = [NSAffineTransform transform];
    [transform translateXBy:NSMinX(targetRect) yBy:NSMaxY(targetRect)];
    [transform scaleXBy:NSWidth(targetRect) / 24.0 yBy:-NSHeight(targetRect) / 24.0];
    [path transformUsingAffineTransform:transform];

    return path;
}

static CLBRingArc CLBRemainingRingArc(double value, CGFloat tailCW, CGFloat headCCW) {
    double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
    return (CLBRingArc){tailCW, tailCW + (headCCW - tailCW) * fill / 100.0, NO};
}

CLBRingArc CLBStatusSlotRingArc(double value, NSUInteger index, NSUInteger count,
                               BOOL alignsClaude, BOOL inner) {
    if (count == 3) {
        // Keep the three provider settlement boundaries at 12, 4, and 8 o'clock.
        // Angles decrease clockwise in AppKit's coordinate system.
        // 12, 4, and 8 o'clock in AppKit angles (positive is counterclockwise).
        const CGFloat starts[] = {90.0, -30.0, -150.0};
        CGFloat start = starts[index];
        CGFloat end = start - 120.0;
        if (!inner) end += 12.0;
        double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
        return (CLBRingArc){start, start + (end - start) * fill / 100.0, YES};
    }
    if (count == 4) {
        const CGFloat starts[] = {90.0, 0.0, -90.0, 180.0};
        CGFloat start = starts[index];
        CGFloat span = inner ? 90.0 : 82.0;
        double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
        return (CLBRingArc){start, start - span * fill / 100.0, YES};
    }
    const CGFloat gap = 12.0;
    const CGFloat slotSpan = 360.0 / count;
    const CGFloat slotStart = 90.0 - slotSpan * index;
    const CGFloat slotEnd = slotStart - slotSpan;
    if (inner) return CLBRemainingRingArc(value, slotEnd, slotStart);
    // With both Claude arcs visible, move every gap before its boundary.
    // The equal outer tracks then begin on the nominal radii, including the shared endpoint.
    CGFloat leadingGap = alignsClaude ? 0.0 : gap / 2.0;
    return CLBRemainingRingArc(value, slotEnd + gap - leadingGap, slotStart - leadingGap);
}

NSRect CLBStatusBatterySlot(NSRect inner, NSUInteger index, NSUInteger count) {
    const CGFloat gap = count == 2 ? 2.0 : 1.0;
    CGFloat height = (NSHeight(inner) - gap * (count - 1)) / count;
    return NSMakeRect(NSMinX(inner), NSMaxY(inner) - height - index * (height + gap),
                      NSWidth(inner), height);
}

CLBGeminiBatterySegments CLBGeminiBatterySlotSegments(NSRect row) {
    const CGFloat gap = 1.0;
    CGFloat width = NSWidth(row) - gap;
    NSRect main = row;
    main.size.width = width * 0.75;
    NSRect thirdParty = NSMakeRect(NSMaxX(main) + gap, NSMinY(row), width * 0.25, NSHeight(row));
    return (CLBGeminiBatterySegments){main, thirdParty};
}

NSRect CLBStatusBatteryFill(NSRect slot, double value) {
    double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
    slot.size.width *= fill / 100.0;
    return slot;
}

static void CLBStrokeStatusArc(NSPoint center, CGFloat radius, CGFloat lineWidth,
                               CLBRingArc geometry, NSColor *color) {
    if (geometry.start == geometry.end) return;
    NSBezierPath *arc = [NSBezierPath bezierPath];
    [arc appendBezierPathWithArcWithCenter:center radius:radius
                                startAngle:geometry.start endAngle:geometry.end
                                 clockwise:geometry.clockwise];
    arc.lineWidth = lineWidth;
    arc.lineCapStyle = NSLineCapStyleButt;
    [color setStroke];
    [arc stroke];
}

typedef struct {
    CLBVisibleProvidersMask provider;
    double fill;
} CLBStatusSlot;

@implementation CLBBatteryStatusView

- (NSView *)hitTest:(NSPoint)point {
    (void)point;
    return nil;
}

- (void)drawBatteryAtX:(CGFloat)x
               centerY:(CGFloat)centerY
                 color:(NSColor *)color
           fillPercent:(double)fillPercent
           dangerBadge:(BOOL)dangerBadge {
    NSRect body = NSMakeRect(x, floor(centerY - 5.0), 18.0, 10.0);
    NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:body xRadius:2.25 yRadius:2.25];
    [color setStroke];
    outline.lineWidth = 1.0;
    [outline stroke];

    [color setFill];
    NSRect terminal = NSMakeRect(NSMaxX(body) + 1.0, NSMidY(body) - 2.0, 2.0, 4.0);
    [[NSBezierPath bezierPathWithRoundedRect:terminal xRadius:1.0 yRadius:1.0] fill];

    NSRect inner = NSInsetRect(body, 1.5, 1.5);
    CGFloat fillWidth = NSWidth(inner) * CLBClamp(fillPercent, 0.0, 100.0) / 100.0;
    if (fillWidth > 0.0) {
        [NSGraphicsContext saveGraphicsState];
        [[NSBezierPath bezierPathWithRoundedRect:inner xRadius:0.75 yRadius:0.75] addClip];
        NSRectFill(NSMakeRect(NSMinX(inner), NSMinY(inner), fillWidth, NSHeight(inner)));
        [NSGraphicsContext restoreGraphicsState];
    }

    if (dangerBadge) {
        NSDictionary<NSAttributedStringKey, id> *badgeAttributes = @{
            NSFontAttributeName: [NSFont systemFontOfSize:6.0 weight:NSFontWeightBold],
            NSForegroundColorAttributeName: color,
        };
        [@"!" drawAtPoint:NSMakePoint(NSMaxX(body) - 1.0, NSMaxY(body) - 4.0)
            withAttributes:badgeAttributes];
    }
}

- (void)drawRingAtX:(CGFloat)x
           centerY:(CGFloat)centerY
             color:(NSColor *)color
       fillPercent:(double)fillPercent {
    CGFloat radius = 6.5;
    NSPoint center = NSMakePoint(x + radius, centerY);
    NSBezierPath *track = [NSBezierPath bezierPathWithOvalInRect:
        NSMakeRect(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)];
    track.lineWidth = 2.0;
    [[color colorWithAlphaComponent:0.30] setStroke];
    [track stroke];

    double fill = isfinite(fillPercent) ? CLBClamp(fillPercent, 0.0, 100.0) : 0;
    if (fill <= 0.0) return;
    CLBRingArc geometry = CLBRemainingRingArc(fill, 90.0, 450.0);
    NSBezierPath *arc = fill >= 100.0
        ? [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x - radius, center.y - radius,
                                                            radius * 2.0, radius * 2.0)]
        : [NSBezierPath bezierPath];
    if (fill < 100.0) {
        [arc appendBezierPathWithArcWithCenter:center radius:radius
                                    startAngle:geometry.start endAngle:geometry.end
                                     clockwise:geometry.clockwise];
    }
    arc.lineWidth = 2.0;
    arc.lineCapStyle = NSLineCapStyleRound;
    [color setStroke];
    [arc stroke];
}

- (void)drawSplitRingAtX:(CGFloat)x centerY:(CGFloat)centerY
                   slots:(const CLBStatusSlot *)slots count:(NSUInteger)count
              thirdParty:(double)thirdParty colors:(NSArray<NSColor *> *)colors {
    const CGFloat radius = 6.5;
    NSPoint center = NSMakePoint(x + radius, centerY);
    CLBVisibleProvidersMask claudePair = CLBVisibleProviderGemini | CLBVisibleProviderClaude;
    BOOL alignsClaude = self.trackGeminiThirdParty && (self.visibleProviderMask & claudePair) == claudePair;
    for (NSUInteger index = 0; index < count; index++) {
        NSColor *slotColor = colors[index];
        CLBStrokeStatusArc(center, radius, 2.0,
            CLBStatusSlotRingArc(100, index, count, alignsClaude, NO), [slotColor colorWithAlphaComponent:0.30]);
        CLBStrokeStatusArc(center, radius, 2.0,
            CLBStatusSlotRingArc(slots[index].fill, index, count, alignsClaude, NO), slotColor);
        if (slots[index].provider == CLBVisibleProviderGemini && self.trackGeminiThirdParty) {
            NSColor *color = self.claudeColor ?: NSColor.systemPurpleColor;
            CLBStrokeStatusArc(center, 3.8, 1.6,
                CLBStatusSlotRingArc(100, index, count, alignsClaude, YES), [color colorWithAlphaComponent:0.30]);
            CLBStrokeStatusArc(center, 3.8, 1.6,
                CLBStatusSlotRingArc(thirdParty, index, count, alignsClaude, YES), color);
        }
    }
}

- (void)drawSplitBatteryAtX:(CGFloat)x centerY:(CGFloat)centerY
                      slots:(const CLBStatusSlot *)slots count:(NSUInteger)count
                 thirdParty:(double)thirdParty colors:(NSArray<NSColor *> *)colors {
    NSRect body = NSMakeRect(x, floor(centerY - 5.5), 18.0, 11.0);
    NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:body xRadius:2.25 yRadius:2.25];
    outline.lineWidth = 1.0;
    NSColor *frameColor = self.monochrome ? NSColor.labelColor : NSColor.secondaryLabelColor;
    [frameColor setStroke];
    [outline stroke];
    [frameColor setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(NSMaxX(body) + 1, NSMidY(body) - 2, 2, 4)
                                    xRadius:1 yRadius:1] fill];
    NSRect inner = NSInsetRect(body, 1.5, 1.5);
    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithRoundedRect:inner xRadius:0.75 yRadius:0.75] addClip];
    for (NSUInteger index = 0; index < count; index++) {
        NSRect row = CLBStatusBatterySlot(inner, index, count);
        if (slots[index].provider == CLBVisibleProviderGemini && self.trackGeminiThirdParty) {
            CLBGeminiBatterySegments segments = CLBGeminiBatterySlotSegments(row);
            [(self.claudeColor ?: NSColor.systemPurpleColor) setFill];
            NSRectFill(CLBStatusBatteryFill(segments.thirdParty, thirdParty));
            row = segments.main;
        }
        [colors[index] setFill];
        NSRectFill(CLBStatusBatteryFill(row, slots[index].fill));
    }
    [NSGraphicsContext restoreGraphicsState];
}

- (void)drawGeminiStarAtX:(CGFloat)x centerY:(CGFloat)centerY color:(NSColor *)color {
    CGFloat radius = 6.2;
    NSPoint c = NSMakePoint(x + radius, centerY);
    NSBezierPath *star = [NSBezierPath bezierPath];
    [star moveToPoint:NSMakePoint(c.x, c.y + radius)];
    [star curveToPoint:NSMakePoint(c.x + radius, c.y)
         controlPoint1:NSMakePoint(c.x + radius * 0.14, c.y + radius * 0.18)
         controlPoint2:NSMakePoint(c.x + radius * 0.18, c.y + radius * 0.14)];
    [star curveToPoint:NSMakePoint(c.x, c.y - radius)
         controlPoint1:NSMakePoint(c.x + radius * 0.18, c.y - radius * 0.14)
         controlPoint2:NSMakePoint(c.x + radius * 0.14, c.y - radius * 0.18)];
    [star curveToPoint:NSMakePoint(c.x - radius, c.y)
         controlPoint1:NSMakePoint(c.x - radius * 0.14, c.y - radius * 0.18)
         controlPoint2:NSMakePoint(c.x - radius * 0.18, c.y - radius * 0.14)];
    [star curveToPoint:NSMakePoint(c.x, c.y + radius)
         controlPoint1:NSMakePoint(c.x - radius * 0.18, c.y + radius * 0.14)
         controlPoint2:NSMakePoint(c.x - radius * 0.14, c.y + radius * 0.18)];
    [star closePath];
    [color setFill];
    [star fill];
}

- (void)drawCodexLogoAtX:(CGFloat)x centerY:(CGFloat)centerY color:(NSColor *)color {
    CGFloat radius = 6.2;
    NSPoint c = NSMakePoint(x + radius, centerY);
    CGFloat hexR = 2.05;
    CGFloat loopR = 2.55;
    CGFloat loopDist = 2.75;
    [color setStroke];
    for (NSInteger i = 0; i < 6; i++) {
        double a0 = (90.0 - i * 60.0) * M_PI / 180.0;
        double a1 = (90.0 - (i + 1) * 60.0) * M_PI / 180.0;
        NSPoint v0 = NSMakePoint(c.x + cos(a0) * hexR, c.y + sin(a0) * hexR);
        NSPoint v1 = NSMakePoint(c.x + cos(a1) * hexR, c.y + sin(a1) * hexR);
        double midDeg = 90.0 - i * 60.0 - 30.0;
        double midRad = midDeg * M_PI / 180.0;
        NSPoint pc = NSMakePoint(c.x + cos(midRad) * loopDist, c.y + sin(midRad) * loopDist);

        NSBezierPath *petal = [NSBezierPath bezierPath];
        [petal moveToPoint:v0];
        [petal lineToPoint:v1];
        double startDeg = atan2(v1.y - pc.y, v1.x - pc.x) * 180.0 / M_PI;
        double endDeg = startDeg + 195.0;
        [petal appendBezierPathWithArcWithCenter:pc
                                          radius:loopR
                                      startAngle:startDeg
                                        endAngle:endDeg
                                       clockwise:NO];
        petal.lineWidth = 1.15;
        petal.lineCapStyle = NSLineCapStyleRound;
        petal.lineJoinStyle = NSLineJoinStyleRound;
        [petal stroke];
    }
}

- (void)drawClaudeLogoAtX:(CGFloat)x centerY:(CGFloat)centerY color:(NSColor *)color {
    [color setFill];
    [ClaudeSparkleBezierPath(NSMakeRect(x, centerY - 6.2, 12.4, 12.4)) fill];
}

- (void)drawCountdownClockAtX:(CGFloat)x
                      centerY:(CGFloat)centerY
                        color:(NSColor *)color
                progressPercent:(double)progressPercent {
    CGFloat radius = 6.25;
    NSPoint center = NSMakePoint(x + radius, centerY);
    double progress = CLBClamp(progressPercent, 0.0, 100.0);

    NSBezierPath *track = [NSBezierPath bezierPathWithOvalInRect:
        NSMakeRect(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)];
    track.lineWidth = 1.7;
    [[color colorWithAlphaComponent:0.28] setStroke];
    [track stroke];

    if (progress > 0.0) {
        NSBezierPath *remainingArc;
        if (progress >= 99.9) {
            remainingArc = [NSBezierPath bezierPathWithOvalInRect:
                NSMakeRect(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)];
        } else {
            remainingArc = [NSBezierPath bezierPath];
            [remainingArc appendBezierPathWithArcWithCenter:center
                                                    radius:radius
                                                startAngle:90.0
                                                  endAngle:90.0 - progress * 3.6
                                                 clockwise:YES];
        }
        remainingArc.lineWidth = 1.7;
        remainingArc.lineCapStyle = NSLineCapStyleRound;
        [color setStroke];
        [remainingArc stroke];
    }

    for (NSInteger tick = 0; tick < 5; tick++) {
        double angle = (90.0 - tick * 72.0) * M_PI / 180.0;
        NSPoint outer = NSMakePoint(center.x + cos(angle) * (radius + 0.7),
                                    center.y + sin(angle) * (radius + 0.7));
        NSPoint inner = NSMakePoint(center.x + cos(angle) * (radius - 0.7),
                                    center.y + sin(angle) * (radius - 0.7));
        NSBezierPath *mark = [NSBezierPath bezierPath];
        [mark moveToPoint:inner];
        [mark lineToPoint:outer];
        mark.lineWidth = 0.8;
        [[color colorWithAlphaComponent:0.72] setStroke];
        [mark stroke];
    }

    double hourAngle = (90.0 - progress * 3.6) * M_PI / 180.0;
    double remainingMinutes = 300.0 * progress / 100.0;
    double minuteAngle = (90.0 - fmod(remainingMinutes, 60.0) * 6.0) * M_PI / 180.0;
    CGFloat hourX = cos(hourAngle);
    CGFloat hourY = sin(hourAngle);
    NSPoint fiveHourBase = NSMakePoint(center.x + hourX * (radius * 0.42),
                                       center.y + hourY * (radius * 0.42));
    NSBezierPath *fiveHourHand = [NSBezierPath bezierPath];
    [fiveHourHand moveToPoint:center];
    [fiveHourHand lineToPoint:fiveHourBase];
    fiveHourHand.lineWidth = 1.1;
    fiveHourHand.lineCapStyle = NSLineCapStyleRound;
    [color setStroke];

    [fiveHourHand stroke];
    NSBezierPath *fiveHourTip = [NSBezierPath bezierPath];
    CGFloat markerBaseRadius = radius * 0.78;
    CGFloat markerTipRadius = radius + 0.15;
    CGFloat markerHalfWidth = radius * 0.12;
    NSPoint markerBase = NSMakePoint(center.x + hourX * markerBaseRadius,
                                     center.y + hourY * markerBaseRadius);
    [fiveHourTip moveToPoint:NSMakePoint(center.x + hourX * markerTipRadius,
                                         center.y + hourY * markerTipRadius)];
    [fiveHourTip lineToPoint:NSMakePoint(markerBase.x - hourY * markerHalfWidth,
                                         markerBase.y + hourX * markerHalfWidth)];
    [fiveHourTip lineToPoint:NSMakePoint(markerBase.x + hourY * markerHalfWidth,
                                         markerBase.y - hourX * markerHalfWidth)];
    [fiveHourTip closePath];
    [color setFill];
    [fiveHourTip fill];

    NSBezierPath *minuteHand = [NSBezierPath bezierPath];
    [minuteHand moveToPoint:center];
    [minuteHand lineToPoint:NSMakePoint(center.x + cos(minuteAngle) * (radius * 0.82),
                                        center.y + sin(minuteAngle) * (radius * 0.82))];
    minuteHand.lineWidth = 0.65;
    minuteHand.lineCapStyle = NSLineCapStyleRound;
    [color setStroke];
    [minuteHand stroke];

    NSBezierPath *pin = [NSBezierPath bezierPathWithOvalInRect:
        NSMakeRect(center.x - 0.7, center.y - 0.7, 1.4, 1.4)];
    [color setFill];
    [pin fill];
}

- (NSDictionary<NSAttributedStringKey, id> *)numberAttributesWithColor:(NSColor *)color {
    NSFont *menuFont = [NSFont menuBarFontOfSize:0.0];
    return @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:menuFont.pointSize
                                                             weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: color,
    };
}

- (NSDictionary<NSAttributedStringKey, id> *)labelAttributes {
    return @{
        NSFontAttributeName: [NSFont menuBarFontOfSize:0.0],
        NSForegroundColorAttributeName: CLBStatusWeeklyColor(),
    };
}

- (NSString *)percentStringForValue:(double)value {
    if (CLBProviderModeIsSingle(self.providerMode)) {
        if (self.providerMode == CLBStatusProviderGemini && isfinite(value)) {
            NSInteger rounded = (NSInteger)llround(value);
            return rounded < 0
                ? [NSString stringWithFormat:@"−%ld%%", (long)labs(rounded)]
                : [NSString stringWithFormat:@"%ld%%", (long)rounded];
        }
        return CLBPercentString(value);
    }
    if (!isfinite(value)) return @"—";
    NSInteger rounded = (NSInteger)llround(value);
    if (rounded < 0) {
        return [NSString stringWithFormat:@"−%ld%%", (long)labs(rounded)];
    }
    return [NSString stringWithFormat:@"%ld%%", (long)rounded];
}

- (NSString *)countdownValueString {
    if (CLBProviderModeIsSingle(self.providerMode)) {
        return CLBFiveHourClockValueString(
            self.hasFiveHourQuota, self.fiveHourResetAt, self.countdownNow, self.fiveHourClockDirection);
    }
    return CLBAlignedFiveHourClockValueString(
        self.hasFiveHourQuota, self.fiveHourResetAt, self.countdownNow, self.fiveHourClockDirection);
}

- (CGFloat)numberSlotWidthForText:(NSString *)number otherText:(NSString *)other color:(NSColor *)color {
    NSDictionary<NSAttributedStringKey, id> *attrs = [self numberAttributesWithColor:color];
    CGFloat actual = ceil([number sizeWithAttributes:attrs].width);
    if (CLBProviderModeIsSingle(self.providerMode)) return actual;
    CGFloat fixed = ceil([@"00%" sizeWithAttributes:attrs].width);
    CGFloat otherWidth = ceil([(other ?: @"—") sizeWithAttributes:attrs].width);
    return MAX(MAX(actual, otherWidth), fixed);
}

- (CGFloat)numberSlotWidthForLabel:(NSString *)label number:(NSString *)number color:(NSColor *)color {
    NSDictionary<NSAttributedStringKey, id> *attrs = [self numberAttributesWithColor:color];
    BOOL weekly = [label isEqualToString:@"周"] || [label isEqualToString:@"Week"];
    BOOL fiveHour = [label isEqualToString:CLBStatusFiveHourLabel];
    CGFloat minFixed = ceil([(weekly || fiveHour ? @"100%" : @"−100%") sizeWithAttributes:attrs].width);
    CGFloat width = MAX([self numberSlotWidthForText:number otherText:nil color:color], minFixed);
    if (CLBProviderModeIsSingle(self.providerMode)) return width;
    NSArray<NSString *> *texts = @[
        (weekly ? self.codexWeeklyText : fiveHour ? (self.codexFiveHourText ?: self.codexSecondaryText) : self.codexSecondaryText) ?: @"—",
        (weekly ? self.geminiWeeklyText : fiveHour ? (self.geminiFiveHourText ?: self.geminiSecondaryText) : self.geminiSecondaryText) ?: @"—",
        (weekly ? self.claudeWeeklyText : fiveHour ? (self.claudeFiveHourText ?: self.claudeSecondaryText) : self.claudeSecondaryText) ?: @"—",
        (weekly ? self.claudeThirdPartyWeeklyText : fiveHour ? (self.claudeThirdPartyFiveHourText ?: self.claudeThirdPartySecondaryText) : self.claudeThirdPartySecondaryText) ?: @"—"];
    CLBVisibleProvidersMask providers[] = {CLBVisibleProviderCodex, CLBVisibleProviderGemini,
        CLBVisibleProviderClaude, CLBVisibleProviderClaudeThirdParty};
    for (NSUInteger index = 0; index < texts.count; index++) {
        if (self.visibleProviderMask & providers[index]) {
            width = MAX(width, [self numberSlotWidthForText:number otherText:texts[index] color:color]);
        }
    }
    return width;
}

- (CGFloat)countdownSlotWidthForText:(NSString *)text color:(NSColor *)color {
    NSDictionary<NSAttributedStringKey, id> *attrs = [self numberAttributesWithColor:color];
    CGFloat actual = ceil([text sizeWithAttributes:attrs].width);
    CGFloat fixed = ceil([@"0h00" sizeWithAttributes:attrs].width);
    return MAX(actual, fixed);
}

- (CGFloat)cellWidthForLabel:(NSString *)label
                      number:(NSString *)number
                       color:(NSColor *)color {
    CGFloat labelWidth = ceil([label sizeWithAttributes:self.labelAttributes].width);
    CGFloat numberWidth = [self numberSlotWidthForLabel:label number:number color:color];
    CGFloat indicatorWidth = self.displayMode == CLBStatusDisplayModeRing ? 15.0 : 21.0;
    return labelWidth + 2.0 + indicatorWidth + 2.0 + numberWidth;
}

- (CGFloat)drawCellAtX:(CGFloat)x
                  label:(NSString *)label
                 number:(NSString *)number
                 color:(NSColor *)color
            fillPercent:(double)fillPercent
            dangerBadge:(BOOL)dangerBadge {
    NSDictionary<NSAttributedStringKey, id> *labelAttributes = self.labelAttributes;
    NSDictionary<NSAttributedStringKey, id> *numberAttributes = [self numberAttributesWithColor:color];
    NSSize labelSize = [label sizeWithAttributes:labelAttributes];
    NSSize numberSize = [number sizeWithAttributes:numberAttributes];
    CGFloat labelWidth = ceil(labelSize.width);
    CGFloat numberWidth = ceil(numberSize.width);
    CGFloat slotWidth = [self numberSlotWidthForLabel:label number:number color:color];
    CGFloat labelY = floor((NSHeight(self.bounds) - labelSize.height) / 2.0);
    [label drawAtPoint:NSMakePoint(x, labelY) withAttributes:labelAttributes];
    CGFloat indicatorX = x + labelWidth + 2.0;
    BOOL weekly = [label isEqualToString:@"周"] || [label isEqualToString:@"Week"];
    BOOL fiveHour = [label isEqualToString:CLBStatusFiveHourLabel];
    if (self.providerMode == CLBStatusProviderSplitRing) {
        double fills[] = {
            weekly ? self.codexWeeklyFill : (fiveHour ? self.codexFiveHourFill : self.codexSecondaryFill),
            weekly ? self.geminiWeeklyFill : (fiveHour ? self.geminiFiveHourFill : self.geminiSecondaryFill),
            weekly ? self.claudeWeeklyFill : (fiveHour ? self.claudeFiveHourFill : self.claudeSecondaryFill),
            weekly ? self.claudeThirdPartyWeeklyFill : (fiveHour ? self.claudeThirdPartyFiveHourFill : self.claudeThirdPartySecondaryFill)};
        NSArray<NSColor *> *allColors = @[self.codexColor ?: NSColor.systemTealColor,
            self.geminiColor ?: NSColor.systemBlueColor, self.claudeColor ?: NSColor.systemPurpleColor,
            self.claudeColor ?: NSColor.systemPurpleColor];
        CLBVisibleProvidersMask providers[] = {CLBVisibleProviderCodex, CLBVisibleProviderGemini,
            CLBVisibleProviderClaude, CLBVisibleProviderClaudeThirdParty};
        CLBStatusSlot slots[4];
        NSMutableArray<NSColor *> *colors = [NSMutableArray arrayWithCapacity:4];
        NSUInteger count = 0;
        for (NSUInteger index = 0; index < 4; index++) {
            CLBVisibleProvidersMask provider = providers[index];
            if (!(self.visibleProviderMask & provider)) continue;
            slots[count++] = (CLBStatusSlot){provider, fills[index]};
            [colors addObject:allColors[index]];
        }
        double thirdParty = weekly ? self.geminiThirdPartyWeeklyFill
            : (fiveHour ? self.geminiThirdPartyFiveHourFill : self.geminiThirdPartySecondaryFill);
        if (self.displayMode == CLBStatusDisplayModeRing)
            [self drawSplitRingAtX:indicatorX centerY:NSMidY(self.bounds)
                            slots:slots count:count thirdParty:thirdParty colors:colors];
        else
            [self drawSplitBatteryAtX:indicatorX centerY:NSMidY(self.bounds)
                               slots:slots count:count thirdParty:thirdParty colors:colors];
    } else if (!CLBProviderModeIsSingle(self.providerMode) && self.showsGemini && self.trackGeminiThirdParty) {
        double thirdParty = weekly ? self.geminiThirdPartyWeeklyFill
            : (fiveHour ? self.geminiThirdPartyFiveHourFill : self.geminiThirdPartySecondaryFill);
        CLBVisibleProvidersMask activeProvider = self.showsClaudeThirdParty
            ? CLBVisibleProviderClaudeThirdParty : self.showsClaude ? CLBVisibleProviderClaude
            : self.showsGemini ? CLBVisibleProviderGemini : CLBVisibleProviderCodex;
        CLBStatusSlot slot = {activeProvider, fillPercent};
        if (self.displayMode == CLBStatusDisplayModeRing)
            [self drawSplitRingAtX:indicatorX centerY:NSMidY(self.bounds)
                            slots:&slot count:1 thirdParty:thirdParty colors:@[color]];
        else
            [self drawSplitBatteryAtX:indicatorX centerY:NSMidY(self.bounds)
                               slots:&slot count:1 thirdParty:thirdParty colors:@[color]];
    } else if (self.displayMode == CLBStatusDisplayModeRing) {
        [self drawRingAtX:indicatorX
                 centerY:NSMidY(self.bounds)
                   color:color
             fillPercent:fillPercent];
    } else {
        [self drawBatteryAtX:indicatorX
                     centerY:NSMidY(self.bounds)
                       color:color
                 fillPercent:fillPercent
                 dangerBadge:dangerBadge];
    }
    CGFloat indicatorWidth = self.displayMode == CLBStatusDisplayModeRing ? 15.0 : 21.0;
    CGFloat numberX = indicatorX + indicatorWidth + 2.0;
    CGFloat numberDrawX = [number isEqualToString:@"—"]
        ? numberX + floor((slotWidth - numberWidth) / 2.0)
        : numberX + (slotWidth - numberWidth);
    CGFloat numberY = floor((NSHeight(self.bounds) - numberSize.height) / 2.0);
    [number drawAtPoint:NSMakePoint(numberDrawX, numberY) withAttributes:numberAttributes];
    return numberX + slotWidth;
}

- (CGFloat)requiredWidthForWeeklyText:(NSString *)weeklyText todayText:(NSString *)todayText {
    NSString *secondaryLabel = self.quotaMode == CLBStatusQuotaModeFiveHour
        ? CLBStatusFiveHourLabel : self.english ? @"Day" : CLBStatusDailyLabel;
    return 1.0
        + [self cellWidthForLabel:@"周" number:weeklyText color:CLBStatusWeeklyColor()]
        + 4.0
        + [self cellWidthForLabel:secondaryLabel
                           number:todayText
                            color:CLBStatusWeeklyColor()];
}

- (CGFloat)requiredWidth {
    NSString *weeklyText = self.hasQuota ? [self percentStringForValue:self.plan.remaining] : @"—";
    NSString *weekLabel = self.english ? @"Week" : @"周";
    NSString *dayLabel = self.english ? @"Day" : CLBStatusDailyLabel;
    NSUInteger mask = self.statusWindowsMask ? self.statusWindowsMask : (CLBStatusWindowsDay | CLBStatusWindowsFiveHour);
    CGFloat quotaWidth = 1.0;
    NSUInteger count = 0;
    if (mask & CLBStatusWindowsWeek) {
        quotaWidth += [self cellWidthForLabel:weekLabel number:weeklyText color:CLBStatusWeeklyColor()];
        count++;
    }
    if (mask & CLBStatusWindowsDay) {
        quotaWidth += [self cellWidthForLabel:dayLabel number:[self percentStringForValue:self.plan.signedDailyPercent] color:CLBStatusWeeklyColor()];
        count++;
    }
    if (mask & CLBStatusWindowsFiveHour) {
        quotaWidth += [self cellWidthForLabel:CLBStatusFiveHourLabel number:(self.hasFiveHourQuota ? [self percentStringForValue:self.fiveHourRemainingPercent] : @"—") color:CLBStatusWeeklyColor()];
        count++;
    }
    if (count > 1) quotaWidth += 4.0 * (count - 1);
    NSString *countdownText = [self countdownValueString];
    CGFloat clocksWidth = !CLBProviderModeIsSingle(self.providerMode) ? 27.0 : 13.0;
    CGFloat countdownWidth = 5.0 + clocksWidth + 2.0
        + [self countdownSlotWidthForText:countdownText color:CLBStatusWeeklyColor()] + 1.0;
    return quotaWidth + countdownWidth;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSColor *weeklyColor = (self.providerMode == CLBStatusProviderClaude || self.showsClaude
        || self.showsClaudeThirdParty || self.providerMode == CLBStatusProviderClaudeThirdParty)
        ? (self.claudeColor ?: NSColor.systemPurpleColor) : self.providerMode == CLBStatusProviderCodex
        ? CLBStatusWeeklyColor() : (self.showsGemini || self.providerMode == CLBStatusProviderGemini
            ? (self.geminiColor ?: NSColor.systemBlueColor)
            : (self.codexColor ?: NSColor.systemTealColor));
    if (self.monochrome && CLBProviderModeIsSingle(self.providerMode)) weeklyColor = NSColor.labelColor;
    NSUInteger mask = self.statusWindowsMask ? self.statusWindowsMask : (CLBStatusWindowsDay | CLBStatusWindowsFiveHour);
    NSColor *todayColor = self.hasQuota
        ? CLBStatusTodayColor(self.plan)
        : CLBStatusWeeklyColor();
    if (self.providerMode != CLBStatusProviderCodex) todayColor = weeklyColor;
    if (self.monochrome && CLBProviderModeIsSingle(self.providerMode)) todayColor = NSColor.labelColor;
    NSString *weeklyText = self.hasQuota ? [self percentStringForValue:self.plan.remaining] : @"—";
    NSString *weekLabel = self.english ? @"Week" : @"周";
    NSString *dayLabel = self.english ? @"Day" : CLBStatusDailyLabel;
    CGFloat startX = 1.0;
    CGFloat x = startX;
    BOOL firstWindow = YES;
    if (mask & CLBStatusWindowsWeek) {
        x = [self drawCellAtX:x label:weekLabel number:weeklyText color:weeklyColor
            fillPercent:self.hasQuota ? self.plan.remaining : 0.0 dangerBadge:NO];
        firstWindow = NO;
    }
    if (mask & CLBStatusWindowsDay) {
        if (!firstWindow) x += 4.0;
        NSString *dayText = self.hasQuota ? [self percentStringForValue:self.plan.signedDailyPercent] : @"—";
        x = [self drawCellAtX:x label:dayLabel number:dayText color:todayColor
            fillPercent:self.hasQuota ? self.plan.signedDailyPercent : 0.0
            dangerBadge:self.hasQuota && self.plan.tier == CLBQuotaTierDanger];
        firstWindow = NO;
    }
    if (mask & CLBStatusWindowsFiveHour) {
        if (!firstWindow) x += 4.0;
        NSString *fiveText = self.hasFiveHourQuota ? [self percentStringForValue:self.fiveHourRemainingPercent] : @"—";
        x = [self drawCellAtX:x label:CLBStatusFiveHourLabel number:fiveText color:weeklyColor
            fillPercent:self.hasFiveHourQuota ? self.fiveHourRemainingPercent : 0.0 dangerBadge:NO];
    }

    NSString *countdownText = [self countdownValueString];
    CGFloat countdownX = x + 5.0;
    CGFloat clockWidth = !CLBProviderModeIsSingle(self.providerMode) ? 27.0 : 13.0;
    double elapsedPercent = self.hasFiveHourQuota && self.fiveHourResetAt > 0
        ? CLBClamp((self.countdownNow - (self.fiveHourResetAt - 300.0 * 60.0)) / (300.0 * 60.0), 0.0, 1.0) * 100.0
        : 0.0;
    double clockPercent = self.fiveHourClockDirection == CLBFiveHourClockDirectionCountUp
        ? elapsedPercent : 100.0 - elapsedPercent;
    if (!CLBProviderModeIsSingle(self.providerMode)) {
        if (self.showsClaude || self.showsClaudeThirdParty) {
            [self drawClaudeLogoAtX:countdownX centerY:NSMidY(self.bounds) color:weeklyColor];
        } else if (self.showsGemini) {
            [self drawGeminiStarAtX:countdownX centerY:NSMidY(self.bounds) color:weeklyColor];
        } else {
            [self drawCodexLogoAtX:countdownX centerY:NSMidY(self.bounds) color:weeklyColor];
        }
        [self drawCountdownClockAtX:countdownX + 14.5 centerY:NSMidY(self.bounds)
                              color:weeklyColor progressPercent:clockPercent];
    } else {
        [self drawCountdownClockAtX:countdownX centerY:NSMidY(self.bounds)
                              color:weeklyColor progressPercent:clockPercent];
    }
    NSDictionary<NSAttributedStringKey, id> *countdownAttributes =
        [self numberAttributesWithColor:weeklyColor];
    NSSize countdownSize = [countdownText sizeWithAttributes:countdownAttributes];
    CGFloat countdownSlotWidth = [self countdownSlotWidthForText:countdownText color:weeklyColor];
    CGFloat countdownTextX = countdownX + clockWidth + 2.0;
    if (!CLBProviderModeIsSingle(self.providerMode)) {
        CGFloat textWidth = ceil(countdownSize.width);
        countdownTextX = [countdownText isEqualToString:@"—"]
            ? countdownTextX + floor((countdownSlotWidth - textWidth) / 2.0)
            : countdownTextX + (countdownSlotWidth - textWidth);
    }
    CGFloat countdownY = floor((NSHeight(self.bounds) - countdownSize.height) / 2.0);
    [countdownText drawAtPoint:NSMakePoint(countdownTextX, countdownY)
                withAttributes:countdownAttributes];
}

@end

