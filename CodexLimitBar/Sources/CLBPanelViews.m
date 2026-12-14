#import "CLBPanelViews.h"
#include <math.h>



@implementation CLBFiveHourDialView

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    CGFloat radius = MIN(NSWidth(self.bounds), NSHeight(self.bounds)) * 0.38;
    NSPoint center = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
    double elapsed = self.hasReset
        ? CLBClamp((self.now - (self.resetAt - 300.0 * 60.0)) / (300.0 * 60.0), 0.0, 1.0)
        : 0.0;
    double progress = self.hasReset
        ? (self.direction == CLBFiveHourClockDirectionCountUp ? elapsed : 1.0 - elapsed)
        : 0.0;
    NSBezierPath *track = [NSBezierPath bezierPathWithOvalInRect:
        NSMakeRect(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)];
    track.lineWidth = MAX(1.0, radius * 0.11);
    [NSColor.separatorColor setStroke];
    [track stroke];

    for (NSInteger tick = 0; tick < 5; tick++) {
        double angle = (90.0 - tick * 72.0) * M_PI / 180.0;
        NSPoint outer = NSMakePoint(center.x + cos(angle) * (radius + 0.1),
                                    center.y + sin(angle) * (radius + 0.1));
        NSPoint inner = NSMakePoint(center.x + cos(angle) * (radius - radius * 0.2),
                                    center.y + sin(angle) * (radius - radius * 0.2));
        NSBezierPath *mark = [NSBezierPath bezierPath];
        [mark moveToPoint:inner];
        [mark lineToPoint:outer];
        mark.lineWidth = MAX(0.7, radius * 0.055);
        [NSColor.secondaryLabelColor setStroke];
        [mark stroke];
    }

    if (!self.hasReset) return;
    if (progress > 0.0) {
        NSBezierPath *arc = progress >= 0.999
            ? [NSBezierPath bezierPathWithOvalInRect:
                NSMakeRect(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)]
            : [NSBezierPath bezierPath];
        if (progress < 0.999) {
            [arc appendBezierPathWithArcWithCenter:center radius:radius
                                        startAngle:90.0 endAngle:90.0 - progress * 360.0 clockwise:YES];
        }
        arc.lineWidth = MAX(1.0, radius * 0.11);
        arc.lineCapStyle = NSLineCapStyleRound;
        [NSColor.labelColor setStroke];
        [arc stroke];
    }
    double hourAngle = (90.0 - progress * 360.0) * M_PI / 180.0;
    double displayedMinutes = progress * 300.0;
    double minuteAngle = (90.0 - fmod(displayedMinutes, 60.0) * 6.0) * M_PI / 180.0;
    CGFloat hx = cos(hourAngle), hy = sin(hourAngle);
    NSPoint handEnd = NSMakePoint(center.x + hx * radius * 0.42,
                                  center.y + hy * radius * 0.42);
    NSBezierPath *fiveHourHand = [NSBezierPath bezierPath];
    [fiveHourHand moveToPoint:center];
    [fiveHourHand lineToPoint:handEnd];
    fiveHourHand.lineWidth = MAX(1.1, radius * 0.10);
    fiveHourHand.lineCapStyle = NSLineCapStyleRound;
    [NSColor.labelColor setStroke];
    [fiveHourHand stroke];
    NSBezierPath *tip = [NSBezierPath bezierPath];
    CGFloat arrowWidth = MAX(0.8, radius * 0.08);
    CGFloat markerBaseRadius = radius * 0.78;
    NSPoint markerBase = NSMakePoint(center.x + hx * markerBaseRadius,
                                     center.y + hy * markerBaseRadius);
    [tip moveToPoint:NSMakePoint(center.x + hx * (radius + 0.25), center.y + hy * (radius + 0.25))];
    [tip lineToPoint:NSMakePoint(markerBase.x - hy * arrowWidth,
                                 markerBase.y + hx * arrowWidth)];
    [tip lineToPoint:NSMakePoint(markerBase.x + hy * arrowWidth,
                                 markerBase.y - hx * arrowWidth)];
    [tip closePath];
    [NSColor.labelColor setFill];
    [tip fill];

    NSBezierPath *minuteHand = [NSBezierPath bezierPath];
    [minuteHand moveToPoint:center];
    [minuteHand lineToPoint:NSMakePoint(center.x + cos(minuteAngle) * radius * 0.82,
                                        center.y + sin(minuteAngle) * radius * 0.82)];
    minuteHand.lineWidth = MAX(0.65, radius * 0.045);
    minuteHand.lineCapStyle = NSLineCapStyleRound;
    [NSColor.secondaryLabelColor setStroke];
    [minuteHand stroke];
    [NSColor.labelColor setFill];
    CGFloat pinRadius = MAX(0.8, radius * 0.08);
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x - pinRadius, center.y - pinRadius,
                                                       pinRadius * 2.0, pinRadius * 2.0)] fill];
}

@end




@implementation CLBQuotaChartView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect track = NSMakeRect(0, 0, NSWidth(self.bounds), 8);
    NSBezierPath *capsule = [NSBezierPath bezierPathWithRoundedRect:track xRadius:4 yRadius:4];
    [NSGraphicsContext saveGraphicsState];
    [capsule addClip];
    [CLBDailyPlanColor() setFill]; NSRectFill(track);
    [CLBReservePlanColor() setFill];
    NSRectFill(NSMakeRect(0, 0, NSWidth(track) * self.displayedAllocation.reserve / 100.0, 8));
    if (self.hasQuota) {
        CLBBarUsage usage = CLBMakeBarUsage(self.plan);
        [CLBDailyColor() setFill];
        NSRectFill(NSMakeRect(NSWidth(track) * usage.normalStart / 100.0, 0, NSWidth(track) * usage.normalWidth / 100.0, 8));
        [CLBReserveColor() setFill];
        NSRectFill(NSMakeRect(NSWidth(track) * usage.reserveStart / 100.0, 0, NSWidth(track) * usage.reserveWidth / 100.0, 8));
        [CLBDangerColor() setFill];
        NSRectFill(NSMakeRect(NSWidth(track) * usage.dangerStart / 100.0, 0, NSWidth(track) * usage.dangerWidth / 100.0, 8));
    }
    [NSGraphicsContext restoreGraphicsState];
    if (!self.hasQuota) return;
    CLBBarUsage usage = CLBMakeBarUsage(self.plan);
    if (usage.phase != CLBUsedPhaseNone) {
        [NSColor.labelColor setFill];
        NSRectFill(NSMakeRect(CLBBarMarkerOffset(usage, NSWidth(track)) - 0.5, 0, 1, 8));
    }
    NSDictionary *small = @{NSFontAttributeName: [NSFont systemFontOfSize:9 weight:NSFontWeightMedium],
                             NSForegroundColorAttributeName: NSColor.secondaryLabelColor};
    NSString *left = [NSString stringWithFormat:@"保留 %.0f%%", self.displayedAllocation.reserve];
    NSString *right = [NSString stringWithFormat:@"每日池 %.0f%%", 100 - self.displayedAllocation.reserve];
    [left drawAtPoint:NSMakePoint(0, 9) withAttributes:small];
    [right drawAtPoint:NSMakePoint(NSWidth(track) - [right sizeWithAttributes:small].width, 9) withAttributes:small];
}
@end
BOOL CLBWriteViewPNG(NSView *view, NSString *path) {
    if (!view || path.length == 0) return NO;
    [view displayIfNeeded];
    NSBitmapImageRep *bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
    NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES];
}

int CLBRenderBarSample(double used, NSString *path) {
    if (!isfinite(used) || used < 0.0 || used > 100.0 || path.length == 0) return 2;
    CLBQuotaChartView *view = [[CLBQuotaChartView alloc] initWithFrame:NSMakeRect(0, 0, 272, 56)];
    view.hasQuota = YES;
    view.plan = CLBMakePlan(used, 3, CLBDefaultAllocation());
    view.displayedAllocation = CLBDefaultAllocation();
    return CLBWriteViewPNG(view, path) ? 0 : 3;
}




@implementation CLBKeyPanel
- (BOOL)canBecomeKeyWindow { return YES; }
@end


@implementation CLBPanelCard
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.5, 0.5)
                                                        xRadius:12 yRadius:12];
    [[NSColor.controlBackgroundColor colorWithAlphaComponent:0.58] setFill];
    [path fill];
    [[NSColor.separatorColor colorWithAlphaComponent:0.5] setStroke];
    path.lineWidth = 0.5;
    [path stroke];
}
@end


@implementation CLBConfirmButton
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.5, 1)
                                                        xRadius:8 yRadius:8];
    BOOL highlighted = self.enabled && self.cell.isHighlighted;
    NSColor *fillColor = nil;
    NSColor *textColor = nil;
    if (self.secondary) {
        fillColor = [NSColor.labelColor colorWithAlphaComponent:
            !self.enabled ? 0.04 : (highlighted ? 0.14 : 0.08)];
        textColor = self.enabled ? NSColor.labelColor : NSColor.tertiaryLabelColor;
    } else {
        if (!self.enabled) {
            fillColor = [NSColor.labelColor colorWithAlphaComponent:0.07];
            textColor = NSColor.tertiaryLabelColor;
        } else {
            fillColor = highlighted
                ? [NSColor.controlAccentColor blendedColorWithFraction:0.16 ofColor:NSColor.blackColor]
                : NSColor.controlAccentColor;
            textColor = NSColor.whiteColor;
        }
    }
    [fillColor setFill];
    [path fill];
    NSDictionary *attributes = @{NSFontAttributeName: self.font ?: [NSFont systemFontOfSize:13],
        NSForegroundColorAttributeName: textColor};
    NSSize size = [self.title sizeWithAttributes:attributes];
    [self.title drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - size.width) / 2),
                                        floor((NSHeight(self.bounds) - size.height) / 2))
             withAttributes:attributes];
}
@end


@implementation CLBStepButton
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect pillRect = NSInsetRect(self.bounds, 0.5, 0.5);
    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:pillRect xRadius:5.5 yRadius:5.5];
    BOOL highlighted = self.enabled && self.cell.isHighlighted;
    CGFloat bgAlpha = !self.enabled ? 0.025 : (highlighted ? 0.14 : 0.065);
    [[NSColor.labelColor colorWithAlphaComponent:bgAlpha] setFill];
    [pill fill];

    CGFloat cx = NSMidX(self.bounds);
    CGFloat cy = NSMidY(self.bounds);
    CGFloat arm = 3.5;
    NSBezierPath *glyph = [NSBezierPath bezierPath];
    glyph.lineCapStyle = NSLineCapStyleRound;
    glyph.lineWidth = 1.4;
    [glyph moveToPoint:NSMakePoint(cx - arm, cy)];
    [glyph lineToPoint:NSMakePoint(cx + arm, cy)];
    if ([self.symbolName isEqualToString:@"plus"]) {
        [glyph moveToPoint:NSMakePoint(cx, cy - arm)];
        [glyph lineToPoint:NSMakePoint(cx, cy + arm)];
    }
    NSColor *glyphColor = !self.enabled
        ? [NSColor.tertiaryLabelColor colorWithAlphaComponent:0.45]
        : (highlighted ? NSColor.labelColor : NSColor.secondaryLabelColor);
    [glyphColor setStroke];
    [glyph stroke];
}
@end


@implementation CLBWorkdayButton
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSInteger clampedLevel = CLBClamp(self.quotaLevel, 0, 3);
    BOOL selected = clampedLevel > 0;
    NSColor *accentColor = CLBDailyColor();
    NSRect tile = NSInsetRect(self.bounds, 0.5, 0.5);
    NSBezierPath *card = [NSBezierPath bezierPathWithRoundedRect:tile xRadius:10.0 yRadius:10.0];
    if (clampedLevel == 0) {
        [[NSColor.labelColor colorWithAlphaComponent:0.03] setFill];
        [card fill];
    } else {
        CGFloat baseAlpha = clampedLevel == 3 ? 0.92 : (clampedLevel == 2 ? 0.86 : 0.78);
        [[NSColor.controlBackgroundColor colorWithAlphaComponent:baseAlpha] setFill];
        [card fill];
        if (clampedLevel >= 2) {
            CGFloat tintAlpha = clampedLevel == 3 ? 0.09 : 0.045;
            [[accentColor colorWithAlphaComponent:tintAlpha] setFill];
            [card fill];
        }
    }
    NSColor *borderColor = clampedLevel == 3
        ? [accentColor colorWithAlphaComponent:0.32]
        : [NSColor.separatorColor colorWithAlphaComponent:(selected ? 0.28 : 0.22)];
    [borderColor setStroke];
    card.lineWidth = 0.5;
    [card stroke];

    NSDictionary<NSAttributedStringKey, id> *percentAttributes = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:9.5 weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: selected ? NSColor.labelColor : NSColor.tertiaryLabelColor,
    };
    NSString *percent = [NSString stringWithFormat:@"%.0f%%", self.quotaPercent];
    NSSize percentSize = [percent sizeWithAttributes:percentAttributes];
    [percent drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - percentSize.width) / 2.0), 5.0)
          withAttributes:percentAttributes];

    CGFloat barWidth = 15.0;
    CGFloat barHeight = 3.0;
    CGFloat barGap = 2.5;
    CGFloat barX = floor((NSWidth(self.bounds) - barWidth) / 2.0);
    CGFloat topBarY = 41.0;
    for (NSInteger barIndex = 0; barIndex < 3; barIndex++) {
        NSInteger threshold = 3 - barIndex;
        BOOL filled = clampedLevel >= threshold;
        NSRect barRect = NSMakeRect(barX, topBarY + barIndex * (barHeight + barGap), barWidth, barHeight);
        NSBezierPath *barPath = [NSBezierPath bezierPathWithRoundedRect:barRect xRadius:1.5 yRadius:1.5];
        [(filled ? accentColor : [NSColor.labelColor colorWithAlphaComponent:0.09]) setFill];
        [barPath fill];
    }

    NSArray<NSString *> *levels = @[@"无", @"低", @"中", @"高"];
    NSString *levelText = levels[(NSUInteger)clampedLevel];
    NSDictionary<NSAttributedStringKey, id> *levelAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:9.5 weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: selected ? accentColor : NSColor.tertiaryLabelColor,
    };
    NSSize levelSize = [levelText sizeWithAttributes:levelAttributes];
    [levelText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - levelSize.width) / 2.0), 59.0)
            withAttributes:levelAttributes];

    NSColor *weekdayColor = self.currentDay
        ? NSColor.controlAccentColor
        : (selected ? [NSColor.labelColor colorWithAlphaComponent:0.85] : NSColor.tertiaryLabelColor);
    NSColor *dateColor = self.currentDay
        ? [NSColor.controlAccentColor colorWithAlphaComponent:0.85]
        : (selected ? NSColor.secondaryLabelColor : NSColor.tertiaryLabelColor);
    NSDictionary<NSAttributedStringKey, id> *weekdayAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:9.5
            weight:self.currentDay ? NSFontWeightSemibold : NSFontWeightMedium],
        NSForegroundColorAttributeName: weekdayColor,
    };
    NSDictionary<NSAttributedStringKey, id> *dateAttributes = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:8.5
            weight:self.currentDay ? NSFontWeightSemibold : NSFontWeightMedium],
        NSForegroundColorAttributeName: dateColor,
    };
    NSSize weekdaySize = [self.weekdayText sizeWithAttributes:weekdayAttributes];
    NSSize dateSize = [self.dateText sizeWithAttributes:dateAttributes];
    [self.weekdayText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - weekdaySize.width) / 2.0), 93.0)
                   withAttributes:weekdayAttributes];
    [self.dateText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - dateSize.width) / 2.0), 105.0)
                withAttributes:dateAttributes];

    if (self.currentDay) {
        [NSColor.controlAccentColor setStroke];
        NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.75, 0.75)
                                                                xRadius:10.0 yRadius:10.0];
        outline.lineWidth = 1.5;
        [outline stroke];
    }
    if (self.window.firstResponder == self) {
        [NSColor.keyboardFocusIndicatorColor setStroke];
        NSBezierPath *focus = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 3.0, 3.0)
                                                              xRadius:7.0 yRadius:7.0];
        focus.lineWidth = 2.0;
        [focus stroke];
    }
}
@end

