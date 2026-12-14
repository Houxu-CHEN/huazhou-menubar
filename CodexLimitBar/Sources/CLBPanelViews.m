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




static NSColor *CLBReadableAccentColor(NSColor *color, CGFloat lightDarkenFraction) {
    NSColor *base = color ?: CLBDailyColor();
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        BOOL isDark = [appearance bestMatchFromAppearancesWithNames:@[
            NSAppearanceNameAqua, NSAppearanceNameDarkAqua
        ]] == NSAppearanceNameDarkAqua;
        __block NSColor *resolved = base;
        [appearance performAsCurrentDrawingAppearance:^{
            NSColor *srgb = [base colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
            if (!srgb) return;
            resolved = isDark
                ? srgb
                : [srgb blendedColorWithFraction:lightDarkenFraction ofColor:NSColor.blackColor];
        }];
        return resolved;
    }];
}

@implementation CLBQuotaChartView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect track = NSMakeRect(0, 0, NSWidth(self.bounds), 8);
    NSBezierPath *capsule = [NSBezierPath bezierPathWithRoundedRect:track xRadius:4 yRadius:4];
    [NSGraphicsContext saveGraphicsState];
    [capsule addClip];
    NSColor *dailyAccent = CLBReadableAccentColor(self.accentColor, 0.20);
    NSColor *dailyTrack = [dailyAccent colorWithAlphaComponent:0.22];
    [dailyTrack setFill]; NSRectFill(track);
    [CLBReservePlanColor() setFill];
    NSRectFill(NSMakeRect(0, 0, NSWidth(track) * self.displayedAllocation.reserve / 100.0, 8));
    if (self.hasQuota) {
        CLBBarUsage usage = CLBMakeBarUsage(self.plan);
        [dailyAccent setFill];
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
    NSString *left = [NSString stringWithFormat:self.english ? @"Reserve %.0f%%" : @"保留 %.0f%%", self.displayedAllocation.reserve];
    NSString *right = [NSString stringWithFormat:self.english ? @"Daily Pool %.0f%%" : @"每日池 %.0f%%", 100 - self.displayedAllocation.reserve];
    [left drawAtPoint:NSMakePoint(0, 9) withAttributes:small];
    [right drawAtPoint:NSMakePoint(NSWidth(track) - [right sizeWithAttributes:small].width, 9) withAttributes:small];
}
@end

@implementation CLBDailyQuotaChartView
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    CGFloat width = NSWidth(self.bounds);
    CGFloat height = NSHeight(self.bounds);
    CGFloat topPad = 6.0;
    CGFloat bottomPad = 4.0;
    CGFloat plotHeight = MAX(1.0, height - topPad - bottomPad);
    CGFloat baselineY = bottomPad;

    // Subtle Apple Charts horizontal gridlines (0, 低 1/3, 中 2/3, 高 3/3)
    for (NSInteger line = 0; line <= 3; line++) {
        CGFloat y = baselineY + plotHeight * ((CGFloat)line / 3.0);
        NSBezierPath *grid = [NSBezierPath bezierPath];
        [grid moveToPoint:NSMakePoint(0.0, y)];
        [grid lineToPoint:NSMakePoint(width, y)];
        grid.lineWidth = 0.5;
        if (line > 0) {
            CGFloat dash[2] = {2.0, 2.5};
            [grid setLineDash:dash count:2 phase:0.0];
        }
        [[NSColor.separatorColor colorWithAlphaComponent:(line == 0 ? 0.38 : 0.20)] setStroke];
        [grid stroke];
    }

    double dailyPool = 0.0;
    double cumulative[7];
    for (NSInteger index = 0; index < 7; index++) {
        double value = MAX(0.0, self.displayedAllocation.dayQuotas[index]);
        dailyPool += value;
        cumulative[index] = dailyPool;
    }

    CGFloat columnWidth = (width - 18.0) / 7.0;
    NSPoint curvePoints[7];
    for (NSInteger index = 0; index < 7; index++) {
        CGFloat centerX = (columnWidth + 3.0) * index + columnWidth / 2.0;
        double cumRatio = dailyPool > 0.001 ? CLBClamp(cumulative[index] / dailyPool, 0.0, 1.0) : 0.0;
        curvePoints[index] = NSMakePoint(centerX, baselineY + plotHeight * cumRatio);
    }

    // Cumulative integral area + piecewise-linear curve (slope = daily quota)
    if (dailyPool > 0.001) {
        NSBezierPath *curve = [NSBezierPath bezierPath];
        [curve moveToPoint:curvePoints[0]];
        for (NSInteger index = 1; index < 7; index++) {
            [curve lineToPoint:curvePoints[index]];
        }

        NSBezierPath *area = [curve copy];
        [area lineToPoint:NSMakePoint(curvePoints[6].x, baselineY)];
        [area lineToPoint:NSMakePoint(curvePoints[0].x, baselineY)];
        [area closePath];

        NSColor *curveColor = [NSColor.labelColor colorWithAlphaComponent:0.68];
        NSGradient *areaGradient = [[NSGradient alloc]
            initWithStartingColor:[NSColor.labelColor colorWithAlphaComponent:0.12]
                      endingColor:[NSColor.labelColor colorWithAlphaComponent:0.015]];
        [NSGraphicsContext saveGraphicsState];
        [area addClip];
        [areaGradient drawInRect:NSMakeRect(0.0, baselineY, width, plotHeight) angle:270.0];
        [NSGraphicsContext restoreGraphicsState];

        curve.lineWidth = 1.5;
        curve.lineCapStyle = NSLineCapStyleRound;
        curve.lineJoinStyle = NSLineJoinStyleRound;
        [curveColor setStroke];
        [curve stroke];
    }

    // 7-day vertical bar chart aligned with workday columns (absolute 0/1/2/3 level scale)
    CGFloat barWidth = 16.0;
    NSColor *dailyColor = CLBReadableAccentColor(self.accentColor, 0.22);
    for (NSInteger index = 0; index < 7; index++) {
        NSInteger level = CLBClamp(self.displayedAllocation.dayLevels[index], 0, 3);
        CGFloat centerX = (columnWidth + 3.0) * index + columnWidth / 2.0;
        CGFloat barX = floor(centerX - barWidth / 2.0);
        BOOL isToday = (index == self.currentDayIndex);

        if (level == 0) {
            NSRect zeroBar = NSMakeRect(barX, baselineY, barWidth, 2.0);
            NSBezierPath *zeroPath = [NSBezierPath bezierPathWithRoundedRect:zeroBar xRadius:1.0 yRadius:1.0];
            [[NSColor.labelColor colorWithAlphaComponent:0.15] setFill];
            [zeroPath fill];
        } else {
            double ratio = (double)level / 3.0;
            CGFloat barHeight = MAX(5.0, round(plotHeight * ratio));
            NSRect barRect = NSMakeRect(barX, baselineY, barWidth, barHeight);
            CGFloat radius = MIN(4.0, barHeight / 2.0);
            NSBezierPath *barPath = [NSBezierPath bezierPathWithRoundedRect:barRect xRadius:radius yRadius:radius];
            NSColor *topColor = dailyColor;
            NSColor *bottomColor = [dailyColor colorWithAlphaComponent:0.86];
            NSGradient *barGradient = [[NSGradient alloc] initWithStartingColor:topColor endingColor:bottomColor];
            [NSGraphicsContext saveGraphicsState];
            [barPath addClip];
            [barGradient drawInRect:barRect angle:270.0];
            [NSGraphicsContext restoreGraphicsState];
        }

        // Integral node dot
        if (dailyPool > 0.001) {
            CGFloat dotRadius = isToday ? 2.6 : 1.8;
            NSPoint pt = curvePoints[index];
            NSRect dotRect = NSMakeRect(pt.x - dotRadius, pt.y - dotRadius, dotRadius * 2.0, dotRadius * 2.0);
            NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:dotRect];
            [NSColor.controlBackgroundColor setFill];
            [dot fill];
            [(isToday ? NSColor.controlAccentColor : [NSColor.labelColor colorWithAlphaComponent:0.65]) setStroke];
            dot.lineWidth = isToday ? 1.6 : 1.1;
            [dot stroke];
        }
    }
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
    CGFloat radius = self.customCornerRadius > 0.0 ? self.customCornerRadius : 8.0;
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.5, 1)
                                                        xRadius:radius yRadius:radius];
    BOOL highlighted = self.enabled && self.cell.isHighlighted;
    NSColor *fillColor = nil;
    NSColor *textColor = nil;
    if (self.secondary) {
        fillColor = [NSColor.labelColor colorWithAlphaComponent:
            !self.enabled ? 0.03 : (highlighted ? 0.14 : 0.075)];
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
    NSColor *accentColor = CLBReadableAccentColor(self.accentColor, 0.26);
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
    [percent drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - percentSize.width) / 2.0), 4.0)
          withAttributes:percentAttributes];

    NSArray<NSString *> *levels = self.english ? @[@"Off", @"Low", @"Med", @"High"] : @[@"无", @"低", @"中", @"高"];
    NSString *levelText = levels[(NSUInteger)clampedLevel];
    NSDictionary<NSAttributedStringKey, id> *levelAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:10.0 weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: selected ? accentColor : NSColor.tertiaryLabelColor,
    };
    NSSize levelSize = [levelText sizeWithAttributes:levelAttributes];
    [levelText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - levelSize.width) / 2.0), 38.0)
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
    [self.weekdayText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - weekdaySize.width) / 2.0), 73.0)
                   withAttributes:weekdayAttributes];
    [self.dateText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - dateSize.width) / 2.0), 85.0)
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

