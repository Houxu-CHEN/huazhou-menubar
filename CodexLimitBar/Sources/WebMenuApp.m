#import <AppKit/AppKit.h>
#import "QuotaReader.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static NSString *const CLBChartModeDefaultsKey = @"HuazhouChartModeV1";
static NSString *const CLBDayQuotasDefaultsKey = @"HuazhouDayQuotasV1";
static NSString *const CLBReserveDefaultsKey = @"HuazhouReserveV1";
static NSString *const CLBInitialDayQuotasDefaultsKey = @"HuazhouInitialDayQuotasV1";
static NSString *const CLBInitialReserveDefaultsKey = @"HuazhouInitialReserveV1";
static NSString *const CLBPlanCycleIdentityDefaultsKey = @"HuazhouPlanCycleIdentityV1";
static NSString *const CLBSegmentCountDefaultsKey = @"HuazhouSegmentCountV1";
static NSString *const CLBReservePercentDefaultsKey = @"HuazhouReservePercentV1";
static NSString *const CLBWorkdayMaskDefaultsKey = @"HuazhouWorkdayMaskV1";
static NSString *const CLBSchedulePolicyDefaultsKey = @"HuazhouSchedulePolicyV1";
static NSString *const CLBPlanProfilesDefaultsKey = @"HuazhouPlanProfilesV2";
static NSString *const CLBPlanProfilesOfficialIdentityDefaultsKey = @"HuazhouPlanProfilesOfficialIdentityV2";
static NSString *const CLBStatusPositionMigrationKey = @"HuazhouStatusPositionV2Migrated";
static NSString *const CLBStatusPreferredPositionKey = @"NSStatusItem Preferred Position Item-0";
static NSString *const CLBStatusDailyLabel = @"日";
static NSString *const CLBStatusFiveHourLabel = @"5h";
static NSString *const CLBStatusQuotaModeDefaultsKey = @"HuazhouStatusQuotaModeV1";
static NSString *const CLBGeminiStatusQuotaModeDefaultsKey = @"HuazhouGeminiStatusQuotaModeV1";
static NSString *const CLBStatusDisplayModeDefaultsKey = @"HuazhouStatusDisplayModeV1";
static NSString *const CLBStatusProviderModeDefaultsKey = @"HuazhouStatusProviderModeV1";
static NSString *const CLBDualLayoutModeDefaultsKey = @"HuazhouDualLayoutModeV1";
static NSString *const CLBStatusMonochromeDefaultsKey = @"HuazhouStatusMonochromeV1";
static NSString *const CLBCodexColorDefaultsKey = @"HuazhouCodexColorV1";
static NSString *const CLBGeminiColorDefaultsKey = @"HuazhouGeminiColorV1";
static NSString *const CLBFiveHourClockDirectionDefaultsKey = @"HuazhouFiveHourClockDirectionV1";
static NSString *const CLBApprovalStatusDirectory = @"Library/Application Support/划粥/CodexApprovals";
static NSString *const CLBLegacyDefaultsDomain = @"com.cataster.HuazhouWebMenu";
static NSString *const CLBDefaultsMigrationKey = @"HuazhouPublicIdentityMigrationV1";
static const CGFloat CLBPanelWidth = 300.0;
static const CGFloat CLBPanelHeight = 304.0;
static const CGFloat CLBPlanningExpansion = 174.0;
static const NSUInteger CLBAllWorkdaysMask = 0x7f;
static void CLBMigrateChartModeToBar(NSUserDefaults *defaults) {
    if ([[defaults stringForKey:CLBChartModeDefaultsKey] isEqualToString:@"bar"]) return;
    [defaults setObject:@"bar" forKey:CLBChartModeDefaultsKey];
    [defaults synchronize];
}

typedef NS_ENUM(NSInteger, CLBQuotaTier) {
    CLBQuotaTierDaily,
    CLBQuotaTierReserve,
    CLBQuotaTierDanger,
};

typedef NS_ENUM(NSInteger, CLBStatusQuotaMode) {
    CLBStatusQuotaModeDaily,
    CLBStatusQuotaModeFiveHour,
};

typedef NS_ENUM(NSInteger, CLBStatusDisplayMode) {
    CLBStatusDisplayModeBattery,
    CLBStatusDisplayModeRing,
};

typedef NS_ENUM(NSInteger, CLBStatusProviderMode) {
    CLBStatusProviderCodex,
    CLBStatusProviderRotate,
    CLBStatusProviderSplitRing,
    CLBStatusProviderGemini,
};

static inline BOOL CLBProviderModeIsSingle(CLBStatusProviderMode mode) {
    return mode == CLBStatusProviderCodex || mode == CLBStatusProviderGemini;
}

static NSColor *CLBAgentColor(NSInteger index) {
    NSColor *base;
    switch (index) {
        case 0: base = NSColor.systemTealColor; break;
        case 1: base = NSColor.systemGreenColor; break;
        case 2: base = NSColor.systemBlueColor; break;
        case 3: base = NSColor.systemIndigoColor; break;
        case 4: base = NSColor.systemPurpleColor; break;
        case 5: base = NSColor.systemOrangeColor; break;
        case 6: base = NSColor.systemPinkColor; break;
        case 7: return NSColor.labelColor;
        default: base = NSColor.systemTealColor; break;
    }
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        __block NSColor *color;
        [appearance performAsCurrentDrawingAppearance:^{
            color = [[base colorUsingColorSpace:NSColorSpace.sRGBColorSpace] blendedColorWithFraction:0.18
                ofColor:[NSColor.labelColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]];
        }];
        return color;
    }];
}

static NSImage *CLBAgentColorSwatchImage(NSInteger index) {
    NSImage *image = [NSImage imageWithSize:NSMakeSize(12.0, 12.0)
                                    flipped:NO
                             drawingHandler:^BOOL(NSRect dstRect) {
        NSRect circleRect = NSInsetRect(dstRect, 1.0, 1.0);
        NSBezierPath *circle = [NSBezierPath bezierPathWithOvalInRect:circleRect];
        [CLBAgentColor(index) setFill];
        [circle fill];
        [[NSColor.labelColor colorWithAlphaComponent:0.22] setStroke];
        circle.lineWidth = 0.7;
        [circle stroke];
        return YES;
    }];
    image.template = NO;
    return image;
}

typedef NS_ENUM(NSInteger, CLBFiveHourClockDirection) {
    CLBFiveHourClockDirectionCountdown,
    CLBFiveHourClockDirectionCountUp,
};

typedef struct {
    double dayQuotas[7];
    double reserve;
    NSInteger segmentCount;
    NSUInteger workdayMask;
} CLBAllocation;

typedef struct {
    CLBAllocation initial;
    CLBAllocation active;
} CLBPlanState;

typedef struct {
    double used;
    double remaining;
    double rawTodayUsed;
    double todayUsed;
    double todayRemaining;
    double todayRemainingPercent;
    double amountAvailableToday;
    double signedDailyPercent;
    double dailyUsed;
    double reserveUsed;
    double dangerUsed;
    CLBQuotaTier tier;
    NSInteger currentPeriod;
    CLBAllocation allocation;
} CLBQuotaPlan;

typedef NS_ENUM(NSInteger, CLBUsedPhase) {
    CLBUsedPhaseNone,
    CLBUsedPhaseNormal,
    CLBUsedPhaseReserve,
    CLBUsedPhaseDanger,
};

typedef struct {
    double normalStart;
    double normalWidth;
    double reserveStart;
    double reserveWidth;
    double dangerStart;
    double dangerWidth;
    double frontier;
    CLBUsedPhase phase;
} CLBBarUsage;

static double CLBClamp(double value, double minimum, double maximum) {
    return MIN(maximum, MAX(minimum, value));
}

static NSInteger CLBValidSegmentCount(NSInteger segmentCount) {
    return MIN(7, MAX(1, segmentCount));
}

static NSInteger CLBValidReservePercent(NSInteger reservePercent, NSInteger segmentCount) {
    return MIN(100 - CLBValidSegmentCount(segmentCount), MAX(0, reservePercent));
}

static NSInteger CLBWorkdayCount(NSUInteger mask) {
    NSInteger count = 0;
    for (NSInteger index = 0; index < 7; index++) count += (mask >> index) & 1;
    return count;
}

static NSUInteger CLBSanitizeWorkdayMask(NSUInteger mask) {
    mask &= CLBAllWorkdaysMask;
    return mask == 0 ? CLBAllWorkdaysMask : mask;
}

static NSInteger CLBMaximumReservePercentForMask(NSUInteger mask) {
    return 100 - CLBWorkdayCount(CLBSanitizeWorkdayMask(mask));
}

static NSInteger CLBValidReservePercentForMask(NSInteger reservePercent, NSUInteger mask) {
    return MIN(CLBMaximumReservePercentForMask(mask), MAX(0, reservePercent));
}

static void CLBPersistSchedulePolicy(NSUserDefaults *defaults,
                                     NSUInteger workdayMask) {
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    [defaults setObject:@{
        @"version": @1,
        @"workdayMask": @(workdayMask),
    } forKey:CLBSchedulePolicyDefaultsKey];
    [defaults setInteger:CLBWorkdayCount(workdayMask) forKey:CLBSegmentCountDefaultsKey];
    [defaults setInteger:(NSInteger)workdayMask forKey:CLBWorkdayMaskDefaultsKey];
    [defaults synchronize];
}

static void CLBMigrateLegacyDefaults(NSUserDefaults *defaults) {
    if ([defaults boolForKey:CLBDefaultsMigrationKey]) return;
    NSString *currentDomain = NSBundle.mainBundle.bundleIdentifier;
    NSDictionary *legacy = [defaults persistentDomainForName:CLBLegacyDefaultsDomain];
    if (currentDomain.length > 0 && legacy.count > 0) {
        NSMutableDictionary *merged = [legacy mutableCopy];
        NSDictionary *current = [defaults persistentDomainForName:currentDomain];
        if (current) [merged addEntriesFromDictionary:current];
        [defaults setPersistentDomain:merged forName:currentDomain];
    }
    [defaults setBool:YES forKey:CLBDefaultsMigrationKey];
    [defaults synchronize];
}

static NSUInteger CLBNormalizeWorkdayMask(NSUInteger mask, NSInteger segmentCount) {
    segmentCount = CLBValidSegmentCount(segmentCount);
    if (segmentCount == 7) return CLBAllWorkdaysMask;
    mask &= CLBAllWorkdaysMask;
    for (NSInteger index = 6; CLBWorkdayCount(mask) > segmentCount && index >= 0; index--) {
        mask &= ~(1UL << index);
    }
    for (NSInteger index = 0; CLBWorkdayCount(mask) < segmentCount && index < 7; index++) {
        mask |= 1UL << index;
    }
    return mask;
}

static BOOL CLBWorkdayIsSelected(NSUInteger mask, NSInteger index) {
    return index >= 0 && index < 7 && (mask & (1UL << index)) != 0;
}

static CLBAllocation CLBDefaultAllocationForPreferences(NSInteger segmentCount,
                                                         NSInteger reservePercent,
                                                         NSUInteger workdayMask) {
    (void)segmentCount;
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    segmentCount = CLBWorkdayCount(workdayMask);
    reservePercent = CLBValidReservePercent(reservePercent, segmentCount);
    CLBAllocation allocation = {
        .reserve = reservePercent,
        .segmentCount = segmentCount,
        .workdayMask = workdayMask,
    };
    NSInteger normalTotal = 100 - reservePercent;
    NSInteger base = normalTotal / segmentCount;
    NSInteger remainder = normalTotal % segmentCount;
    NSInteger selectedIndex = 0;
    for (NSInteger index = 0; index < 7; index++) {
        if (!CLBWorkdayIsSelected(workdayMask, index)) continue;
        allocation.dayQuotas[index] = base + (selectedIndex < remainder ? 1.0 : 0.0);
        selectedIndex += 1;
    }
    return allocation;
}

static CLBAllocation CLBDefaultAllocationForMask(NSInteger segmentCount,
                                                  NSInteger reservePercent,
                                                  NSUInteger workdayMask) {
    return CLBDefaultAllocationForPreferences(segmentCount, reservePercent, workdayMask);
}

static CLBAllocation CLBDefaultAllocationForCount(NSInteger segmentCount) {
    return CLBDefaultAllocationForMask(segmentCount, 30,
                                       CLBNormalizeWorkdayMask(CLBAllWorkdaysMask, segmentCount));
}

static CLBAllocation CLBDefaultAllocation(void) {
    return CLBDefaultAllocationForCount(7);
}

static double CLBSumDays(CLBAllocation allocation, NSInteger endExclusive) {
    double total = 0.0;
    for (NSInteger index = 0; index < MIN(7, MAX(0, endExclusive)); index++) {
        total += allocation.dayQuotas[index];
    }
    return total;
}

static double CLBPlanBoundaryPercent(CLBAllocation allocation, NSInteger dayIndex) {
    return allocation.reserve + CLBSumDays(allocation, dayIndex);
}

static BOOL CLBAllocationIsValid(CLBAllocation allocation) {
    double total = allocation.reserve;
    if (allocation.segmentCount < 1 || allocation.segmentCount > 7
        || allocation.workdayMask != CLBSanitizeWorkdayMask(allocation.workdayMask)
        || allocation.segmentCount != CLBWorkdayCount(allocation.workdayMask)
        || !isfinite(allocation.reserve) || allocation.reserve < 0.0) return NO;
    for (NSInteger index = 0; index < 7; index++) {
        double value = allocation.dayQuotas[index];
        if (!isfinite(value) || value < 0.0) return NO;
        if (!CLBWorkdayIsSelected(allocation.workdayMask, index) && value > 0.001) return NO;
        total += value;
    }
    return fabs(total - 100.0) <= 0.001;
}

static CLBAllocation CLBEffectiveAllocation(CLBAllocation active, NSInteger currentPeriod) {
    if (currentPeriod != 7 || active.reserve <= 0.0) return active;
    active.dayQuotas[6] += active.reserve;
    active.reserve = 0.0;
    return active;
}

static BOOL CLBAllocationsEqual(CLBAllocation left, CLBAllocation right) {
    if (left.segmentCount != right.segmentCount
        || left.workdayMask != right.workdayMask
        || fabs(left.reserve - right.reserve) > 0.001) return NO;
    for (NSInteger index = 0; index < 7; index++) {
        if (fabs(left.dayQuotas[index] - right.dayQuotas[index]) > 0.001) return NO;
    }
    return YES;
}

static BOOL CLBPlanStateHasUndo(CLBPlanState state) {
    return !CLBAllocationsEqual(state.initial, state.active);
}

static BOOL CLBCanUndoPlanState(CLBPlanState state, BOOL snapshotExpired) {
    return !snapshotExpired && CLBPlanStateHasUndo(state);
}

static CLBPlanState CLBUndoPlanState(CLBPlanState state) {
    state.active = state.initial;
    return state;
}

static CLBQuotaPlan CLBMakePlan(double used, NSInteger currentPeriod, CLBAllocation allocation) {
    if (!CLBAllocationIsValid(allocation)) {
        allocation = CLBDefaultAllocationForMask(
            CLBValidSegmentCount(allocation.segmentCount),
            30,
            allocation.workdayMask
        );
    }
    used = MAX(0.0, used);
    currentPeriod = MIN(7, MAX(1, currentPeriod));
    allocation = CLBEffectiveAllocation(allocation, currentPeriod);
    double pastAllocation = CLBSumDays(allocation, currentPeriod - 1);
    double todayAllocation = allocation.dayQuotas[currentPeriod - 1];
    double unlocked = pastAllocation + todayAllocation;
    double rawTodayUsed = MAX(0.0, used - pastAllocation);
    double todayUsed = MIN(todayAllocation, rawTodayUsed);
    double todayRemaining = todayAllocation - todayUsed;
    double amountAvailableToday = unlocked - used;
    double signedDailyPercent = todayAllocation <= 0.0
        ? NAN
        : round(amountAvailableToday / todayAllocation * 100.0);
    double todayRemainingPercent = todayAllocation <= 0.0
        ? 0.0
        : round(CLBClamp((todayAllocation - rawTodayUsed) / todayAllocation * 100.0, 0.0, 100.0));
    double overToday = MAX(0.0, used - unlocked);
    double reserveUsed = MIN(overToday, allocation.reserve);
    double dangerUsed = MAX(0.0, overToday - allocation.reserve);
    CLBQuotaTier tier = dangerUsed > 0.0
        ? CLBQuotaTierDanger
        : (reserveUsed > 0.0 ? CLBQuotaTierReserve : CLBQuotaTierDaily);
    return (CLBQuotaPlan) {
        .used = used,
        .remaining = 100.0 - used,
        .rawTodayUsed = rawTodayUsed,
        .todayUsed = todayUsed,
        .todayRemaining = todayRemaining,
        .todayRemainingPercent = todayRemainingPercent,
        .amountAvailableToday = amountAvailableToday,
        .signedDailyPercent = signedDailyPercent,
        .dailyUsed = MIN(used, unlocked),
        .reserveUsed = reserveUsed,
        .dangerUsed = dangerUsed,
        .tier = tier,
        .currentPeriod = currentPeriod,
        .allocation = allocation,
    };
}

static CLBBarUsage CLBMakeBarUsage(CLBQuotaPlan plan) {
    double normalCapacity = CLBSumDays(plan.allocation, plan.currentPeriod);
    double normalUsed = MIN(plan.used, normalCapacity);
    double reserveUsed = CLBClamp(plan.used - normalCapacity, 0.0, plan.allocation.reserve);
    double dangerExcess = MAX(0.0, plan.used - normalCapacity - plan.allocation.reserve);
    CLBUsedPhase phase = dangerExcess > 0.0
        ? CLBUsedPhaseDanger
        : (reserveUsed > 0.0
            ? CLBUsedPhaseReserve
            : (normalUsed > 0.0 ? CLBUsedPhaseNormal : CLBUsedPhaseNone));
    double frontier = phase == CLBUsedPhaseDanger
        ? plan.allocation.reserve + normalCapacity + dangerExcess
        : (phase == CLBUsedPhaseReserve
            ? plan.allocation.reserve - reserveUsed
            : plan.allocation.reserve + normalUsed);
    return (CLBBarUsage) {
        .normalStart = plan.allocation.reserve,
        .normalWidth = normalUsed,
        .reserveStart = plan.allocation.reserve - reserveUsed,
        .reserveWidth = reserveUsed,
        .dangerStart = plan.allocation.reserve + normalCapacity,
        .dangerWidth = dangerExcess,
        .frontier = frontier,
        .phase = phase,
    };
}

static CGFloat CLBBarMarkerOffset(CLBBarUsage usage, CGFloat trackWidth) {
    if (usage.phase == CLBUsedPhaseNone) return NAN;
    return CLBClamp(trackWidth * usage.frontier / 100.0, 0.5, trackWidth - 0.5);
}

static void CLBChartDayLabelCenters(CLBAllocation allocation,
                                    CGFloat trackWidth,
                                    CGFloat centers[7]) {
    for (NSInteger index = 0; index < 7; index++) {
        double start = CLBPlanBoundaryPercent(allocation, index);
        centers[index] = trackWidth * (start + allocation.dayQuotas[index] / 2.0) / 100.0;
        if (index > 0) centers[index] = MAX(centers[index], centers[index - 1] + 12.0);
    }
    centers[6] = MIN(centers[6], trackWidth - 5.0);
    for (NSInteger index = 5; index >= 0; index--) {
        centers[index] = MIN(centers[index], centers[index + 1] - 12.0);
    }
}

static BOOL CLBReplanAllocation(CLBAllocation allocation,
                                double used,
                                NSInteger currentPeriod,
                                CLBAllocation *result) {
    if (!result || !CLBAllocationIsValid(allocation)) return NO;
    used = CLBClamp(used, 0.0, 100.0);
    currentPeriod = MIN(7, MAX(1, currentPeriod));
    if (currentPeriod == 7
        || !CLBWorkdayIsSelected(allocation.workdayMask, currentPeriod - 1)) return NO;
    CLBQuotaPlan plan = CLBMakePlan(used, currentPeriod, allocation);
    double overToday = MAX(0.0, used - CLBSumDays(plan.allocation, currentPeriod));
    if (overToday <= 0.001) return NO;

    CLBAllocation replanned = allocation;
    if (plan.dangerUsed <= 0.001) {
        replanned.dayQuotas[currentPeriod - 1] += overToday;
        replanned.reserve = MAX(0.0, replanned.reserve - overToday);
    } else {
        double past = CLBSumDays(allocation, currentPeriod - 1);
        replanned.dayQuotas[currentPeriod - 1] = used - past;
        NSInteger futureCount = 0;
        for (NSInteger index = currentPeriod; index < 7; index++) {
            if (CLBWorkdayIsSelected(allocation.workdayMask, index)) futureCount += 1;
        }
        NSInteger shareCount = futureCount + 1;
        double remaining = MAX(0.0, 100.0 - used);
        double base = floor(remaining / shareCount);
        double extra = remaining - base * shareCount;
        for (NSInteger index = currentPeriod; index < 7; index++) {
            if (!CLBWorkdayIsSelected(allocation.workdayMask, index)) continue;
            double addition = MIN(1.0, extra);
            replanned.dayQuotas[index] = base + addition;
            extra -= addition;
        }
        replanned.reserve = base + extra;
    }

    if (!CLBAllocationIsValid(replanned)) return NO;
    *result = replanned;
    return YES;
}

static BOOL CLBCanReplan(CLBQuotaPlan plan, BOOL snapshotExpired) {
    return !snapshotExpired
        && plan.currentPeriod < 7
        && CLBWorkdayIsSelected(plan.allocation.workdayMask, plan.currentPeriod - 1)
        && plan.used <= 100.001
        && plan.used > CLBSumDays(plan.allocation, plan.currentPeriod) + 0.001;
}

static BOOL CLBSnapshotOrderAllows(BOOL hasCachedSnapshot,
                                   NSTimeInterval cachedTimestamp,
                                   NSTimeInterval incomingTimestamp) {
    return !hasCachedSnapshot || incomingTimestamp >= cachedTimestamp;
}

static BOOL CLBRefreshRequestIsCurrent(NSInteger requestID,
                                       NSInteger lastAppliedRequestID) {
    return requestID >= lastAppliedRequestID;
}

static NSString *CLBProfileIdentity(NSString *officialIdentity,
                                    NSInteger segmentCount,
                                    NSInteger reservePercent,
                                    NSUInteger workdayMask) {
    if (officialIdentity.length == 0) return @"";
    (void)segmentCount;
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    segmentCount = CLBWorkdayCount(workdayMask);
    reservePercent = CLBValidReservePercent(reservePercent, segmentCount);
    return [NSString stringWithFormat:@"%@:segments:%ld:reserve:%ld:workdays:%lu",
            officialIdentity, (long)segmentCount, (long)reservePercent,
            (unsigned long)workdayMask];
}

static NSColor *CLBDailyColor(void) {
    return [NSColor colorWithSRGBRed:0x39 / 255.0 green:0x7f / 255.0 blue:0x56 / 255.0 alpha:1.0];
}

static NSColor *CLBDailyPlanColor(void) {
    return [NSColor colorWithSRGBRed:0xd2 / 255.0 green:0xe3 / 255.0 blue:0xd7 / 255.0 alpha:1.0];
}

static NSColor *CLBReserveColor(void) {
    return [NSColor colorWithSRGBRed:0xd6 / 255.0 green:0xa1 / 255.0 blue:0x2c / 255.0 alpha:1.0];
}

static NSColor *CLBReservePlanColor(void) {
    return [NSColor colorWithSRGBRed:0xea / 255.0 green:0xd8 / 255.0 blue:0xaa / 255.0 alpha:1.0];
}

static NSColor *CLBDangerColor(void) {
    return [NSColor colorWithSRGBRed:0xb9 / 255.0 green:0x34 / 255.0 blue:0x2f / 255.0 alpha:1.0];
}

static NSColor *CLBUnusedColor(void) {
    return [NSColor colorWithSRGBRed:0xe4 / 255.0 green:0xe7 / 255.0 blue:0xeb / 255.0 alpha:1.0];
}

static NSColor *CLBStatusWeeklyColor(void) {
    return NSColor.labelColor;
}

static NSColor *CLBStatusTodayColor(CLBQuotaPlan plan) {
    if (!isfinite(plan.signedDailyPercent)) {
        if (plan.tier == CLBQuotaTierDanger) return CLBDangerColor();
        if (plan.tier == CLBQuotaTierReserve) return CLBReserveColor();
        return CLBStatusWeeklyColor();
    }
    if (plan.signedDailyPercent > 100.0) return CLBDailyColor();
    if (plan.amountAvailableToday >= 0.0) return CLBStatusWeeklyColor();
    return -plan.amountAvailableToday <= plan.allocation.reserve + 0.001
        ? CLBReserveColor()
        : CLBDangerColor();
}

static NSColor *CLBColorForTier(CLBQuotaTier tier) {
    if (tier == CLBQuotaTierDanger) return CLBDangerColor();
    if (tier == CLBQuotaTierReserve) return CLBReserveColor();
    return CLBDailyColor();
}

static NSString *CLBTierName(CLBQuotaTier tier) {
    if (tier == CLBQuotaTierDanger) return @"危险";
    if (tier == CLBQuotaTierReserve) return @"保留";
    return @"日常";
}

static NSString *CLBDisplayNumber(double value) {
    double rounded = round(value * 10.0) / 10.0;
    return rounded == floor(rounded)
        ? [NSString stringWithFormat:@"%.0f", rounded]
        : [NSString stringWithFormat:@"%.1f", rounded];
}

static NSString *CLBSignedDisplayNumber(double value) {
    return value < 0.0
        ? [NSString stringWithFormat:@"−%@", CLBDisplayNumber(fabs(value))]
        : CLBDisplayNumber(value);
}

static NSString *CLBPercentString(double value) {
    return isfinite(value)
        ? [NSString stringWithFormat:@"%@%%", CLBSignedDisplayNumber(value)]
        : @"—";
}

static NSString *CLBFiveHourClockValueString(BOOL hasFiveHourWindow,
                                             NSTimeInterval resetAt,
                                             NSTimeInterval now,
                                             CLBFiveHourClockDirection direction) {
    if (!hasFiveHourWindow || !isfinite(resetAt) || resetAt <= 0.0 || !isfinite(now)) {
        return @"—";
    }
    NSTimeInterval windowSeconds = 300.0 * 60.0;
    NSTimeInterval secondsSinceStart = CLBClamp(now - (resetAt - windowSeconds), 0.0, windowSeconds);
    NSTimeInterval displayedSeconds = direction == CLBFiveHourClockDirectionCountUp
        ? secondsSinceStart : CLBClamp(resetAt - now, 0.0, windowSeconds);
    if (displayedSeconds >= 3600.0) {
        NSInteger totalMinutes = (NSInteger)(displayedSeconds / 60.0);
        return [NSString stringWithFormat:@"%ldh%02ld",
            (long)(totalMinutes / 60), (long)(totalMinutes % 60)];
    }
    if (displayedSeconds <= 0.0) return @"0m";
    NSInteger minutes = MAX(1, (NSInteger)(displayedSeconds / 60.0));
    return [NSString stringWithFormat:@"%ldm", (long)minutes];
}

static NSString *CLBAlignedFiveHourClockValueString(BOOL hasFiveHourWindow,
                                                    NSTimeInterval resetAt,
                                                    NSTimeInterval now,
                                                    CLBFiveHourClockDirection direction) {
    if (!hasFiveHourWindow || !isfinite(resetAt) || resetAt <= 0.0 || !isfinite(now)) {
        return @"—";
    }
    NSTimeInterval windowSeconds = 300.0 * 60.0;
    NSTimeInterval secondsSinceStart = CLBClamp(now - (resetAt - windowSeconds), 0.0, windowSeconds);
    NSTimeInterval displayedSeconds = direction == CLBFiveHourClockDirectionCountUp
        ? secondsSinceStart : CLBClamp(resetAt - now, 0.0, windowSeconds);
    if (displayedSeconds <= 0.0) return @"0h00";
    NSInteger totalMinutes = MAX(1, (NSInteger)(displayedSeconds / 60.0));
    return [NSString stringWithFormat:@"%ldh%02ld",
        (long)(totalMinutes / 60), (long)(totalMinutes % 60)];
}

static NSString *CLBCycleDateString(NSTimeInterval timestamp) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"zh_CN"];
    formatter.timeZone = NSTimeZone.localTimeZone;
    formatter.dateFormat = @"yyyy/MM/dd HH:mm";
    return [formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:timestamp]];
}

static NSString *CLBCycleRangeString(NSTimeInterval cycleStart, NSTimeInterval resetAt) {
    return [NSString stringWithFormat:@"%@ → %@",
        CLBCycleDateString(cycleStart), CLBCycleDateString(resetAt)];
}

static NSInteger CLBLocalTodayOrdinalForCycle(NSTimeInterval now,
                                              NSTimeInterval cycleStart) {
    if (!isfinite(now) || !isfinite(cycleStart) || cycleStart <= 0.0) return 0;
    NSCalendar *calendar = [NSCalendar currentCalendar];
    calendar.timeZone = NSTimeZone.localTimeZone;
    NSDate *cycleDay = [calendar startOfDayForDate:
        [NSDate dateWithTimeIntervalSince1970:cycleStart]];
    NSDate *today = [calendar startOfDayForDate:
        [NSDate dateWithTimeIntervalSince1970:now]];
    NSDateComponents *components = [calendar components:NSCalendarUnitDay
                                                fromDate:cycleDay
                                                  toDate:today
                                                 options:0];
    NSInteger ordinal = components.day + 1;
    return MIN(7, MAX(1, ordinal));
}

static NSString *CLBLocalTodayAXString(NSTimeInterval now) {
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:now];
    NSDateFormatter *weekday = [NSDateFormatter new];
    weekday.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"zh_CN"];
    weekday.timeZone = NSTimeZone.localTimeZone;
    weekday.dateFormat = @"EEE";
    NSDateFormatter *dateFormatter = [NSDateFormatter new];
    dateFormatter.locale = weekday.locale;
    dateFormatter.timeZone = weekday.timeZone;
    dateFormatter.dateFormat = @"M月d日";
    return [NSString stringWithFormat:@"今天，%@，%@",
        [weekday stringFromDate:date], [dateFormatter stringFromDate:date]];
}

static NSString *CLBBalanceHelpText(CLBQuotaPlan plan) {
    if (!isfinite(plan.signedDailyPercent)) return nil;
    BOOL abnormal = plan.signedDailyPercent < 0.0
        || plan.signedDailyPercent > 100.0
        || plan.amountAvailableToday < 0.0
        || plan.amountAvailableToday > 100.0;
    if (!abnormal) return nil;
    if (plan.signedDailyPercent > 100.0 || plan.amountAvailableToday > 100.0) {
        NSString *periodName = plan.allocation.segmentCount == 7 ? @"今天" : @"当前段";
        NSString *batteryName = @"日电池";
        NSString *allocationName = plan.allocation.segmentCount == 7 ? @"今日设定额度" : @"当前段设定额度";
        return [NSString stringWithFormat:
            @"前面时段未用完的额度结转到%@，当前结余%@%%个周额度百分点。面板与%@均按%@换算为%@%%。",
            periodName,
            CLBDisplayNumber(plan.amountAvailableToday),
            batteryName,
            allocationName,
            CLBDisplayNumber(plan.signedDailyPercent)];
    }

    double overage = -plan.amountAvailableToday;
    NSString *batteryName = @"日电池";
    NSString *allocationName = plan.allocation.segmentCount == 7 ? @"今日设定额度" : @"当前段设定额度";
    if (overage <= plan.allocation.reserve + 0.001) {
        return [NSString stringWithFormat:
            @"截至当前周期段累计计划已超出%@%%个周额度百分点，正在使用%@%%保留。面板与%@均按%@%@%%换算为%@%%。",
            CLBDisplayNumber(overage),
            CLBDisplayNumber(MIN(overage, plan.allocation.reserve)),
            batteryName,
            allocationName,
            CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
            CLBSignedDisplayNumber(plan.signedDailyPercent)];
    }

    return [NSString stringWithFormat:
        @"保留总额%@%%已用尽，并已穿透%@%%。面板与%@均按%@%@%%换算为%@%%。",
        CLBDisplayNumber(plan.allocation.reserve),
        CLBDisplayNumber(overage - plan.allocation.reserve),
        batteryName,
        allocationName,
        CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
        CLBSignedDisplayNumber(plan.signedDailyPercent)];
}

static BOOL CLBReadPersistedAllocation(NSUserDefaults *defaults,
                                       NSString *daysKey,
                                       NSString *reserveKey,
                                       NSInteger segmentCount,
                                       CLBAllocation *result) {
    if (!result) return NO;
    NSArray *values = [defaults arrayForKey:daysKey];
    NSNumber *reserve = [defaults objectForKey:reserveKey];
    segmentCount = CLBValidSegmentCount(segmentCount);
    if (values.count != (NSUInteger)segmentCount || ![reserve isKindOfClass:NSNumber.class]) return NO;

    CLBAllocation allocation = {
        .reserve = reserve.doubleValue,
        .segmentCount = segmentCount,
        .workdayMask = CLBNormalizeWorkdayMask(CLBAllWorkdaysMask, segmentCount),
    };
    for (NSInteger index = 0; index < segmentCount; index++) {
        id value = values[index];
        if (![value isKindOfClass:NSNumber.class]) return NO;
        allocation.dayQuotas[index] = [value doubleValue];
    }
    if (!CLBAllocationIsValid(allocation)) return NO;
    *result = allocation;
    return YES;
}

static NSArray<NSNumber *> *CLBPersistedDays(CLBAllocation allocation) {
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:7];
    for (NSInteger index = 0; index < 7; index++) {
        [values addObject:@(allocation.dayQuotas[index])];
    }
    return values;
}

static NSDictionary *CLBPlanStateDictionary(CLBPlanState state) {
    return @{
        @"initialDays": CLBPersistedDays(state.initial),
        @"initialReserve": @(state.initial.reserve),
        @"activeDays": CLBPersistedDays(state.active),
        @"activeReserve": @(state.active.reserve),
        @"segmentCount": @(state.active.segmentCount),
        @"workdayMask": @(state.active.workdayMask),
    };
}

static BOOL CLBAllocationFromStoredValues(NSArray *values,
                                          NSNumber *reserve,
                                          NSInteger segmentCount,
                                          NSUInteger workdayMask,
                                          CLBAllocation *result) {
    if (!result || ![values isKindOfClass:NSArray.class]
        || ![reserve isKindOfClass:NSNumber.class]) return NO;
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    if (CLBWorkdayCount(workdayMask) != CLBValidSegmentCount(segmentCount)) return NO;
    segmentCount = CLBWorkdayCount(workdayMask);
    BOOL compactLegacy = values.count == (NSUInteger)segmentCount && segmentCount < 7;
    if (values.count != 7 && !compactLegacy) return NO;
    CLBAllocation allocation = {
        .reserve = reserve.doubleValue,
        .segmentCount = segmentCount,
        .workdayMask = workdayMask,
    };
    NSInteger compactIndex = 0;
    for (NSInteger index = 0; index < 7; index++) {
        if (!CLBWorkdayIsSelected(workdayMask, index)) continue;
        NSInteger sourceIndex = compactLegacy ? compactIndex++ : index;
        if (![values[sourceIndex] isKindOfClass:NSNumber.class]) return NO;
        allocation.dayQuotas[index] = [values[sourceIndex] doubleValue];
    }
    if (!CLBAllocationIsValid(allocation)) return NO;
    *result = allocation;
    return YES;
}

static BOOL CLBPlanStateFromDictionary(NSDictionary *dictionary,
                                       NSInteger segmentCount,
                                       NSUInteger workdayMask,
                                       CLBPlanState *result) {
    if (!result || ![dictionary isKindOfClass:NSDictionary.class]) return NO;
    NSArray *initialDays = dictionary[@"initialDays"];
    NSArray *activeDays = dictionary[@"activeDays"];
    NSNumber *initialReserve = dictionary[@"initialReserve"];
    NSNumber *activeReserve = dictionary[@"activeReserve"];
    NSNumber *storedCount = dictionary[@"segmentCount"];
    NSNumber *storedMask = dictionary[@"workdayMask"];
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    if (CLBWorkdayCount(workdayMask) != CLBValidSegmentCount(segmentCount)) return NO;
    segmentCount = CLBWorkdayCount(workdayMask);
    if (![storedCount isKindOfClass:NSNumber.class]
        || storedCount.integerValue != segmentCount
        || (storedMask && (![storedMask isKindOfClass:NSNumber.class]
            || storedMask.unsignedIntegerValue != workdayMask))
        || ![initialReserve isKindOfClass:NSNumber.class]
        || ![activeReserve isKindOfClass:NSNumber.class]) return NO;
    CLBPlanState state;
    if (!CLBAllocationFromStoredValues(initialDays, initialReserve, segmentCount,
                                       workdayMask, &state.initial)
        || !CLBAllocationFromStoredValues(activeDays, activeReserve, segmentCount,
                                          workdayMask, &state.active)) return NO;
    *result = state;
    return YES;
}

static void CLBPersistPlanState(NSUserDefaults *defaults,
                                CLBPlanState state,
                                NSString *officialIdentity,
                                NSInteger reservePercent) {
    if (!CLBAllocationIsValid(state.initial)
        || !CLBAllocationIsValid(state.active)
        || state.initial.segmentCount != state.active.segmentCount
        || state.initial.workdayMask != state.active.workdayMask
        || officialIdentity.length == 0) return;
    reservePercent = CLBValidReservePercent(reservePercent, state.active.segmentCount);
    NSString *profileIdentity = CLBProfileIdentity(
        officialIdentity, state.active.segmentCount, reservePercent, state.active.workdayMask
    );
    NSString *storedOfficialIdentity = [defaults stringForKey:CLBPlanProfilesOfficialIdentityDefaultsKey];
    NSMutableDictionary *profiles = [NSMutableDictionary dictionary];
    if ([storedOfficialIdentity isEqualToString:officialIdentity]) {
        NSDictionary *storedProfiles = [defaults dictionaryForKey:CLBPlanProfilesDefaultsKey];
        if (storedProfiles) [profiles addEntriesFromDictionary:storedProfiles];
    }
    profiles[profileIdentity] = CLBPlanStateDictionary(state);
    [defaults setObject:profiles forKey:CLBPlanProfilesDefaultsKey];
    [defaults setObject:officialIdentity forKey:CLBPlanProfilesOfficialIdentityDefaultsKey];
    [defaults setObject:profileIdentity forKey:CLBPlanCycleIdentityDefaultsKey];
    [defaults setInteger:state.active.segmentCount forKey:CLBSegmentCountDefaultsKey];
    [defaults setInteger:reservePercent forKey:CLBReservePercentDefaultsKey];
    [defaults setInteger:(NSInteger)state.active.workdayMask forKey:CLBWorkdayMaskDefaultsKey];
    [defaults synchronize];
}

static CLBPlanState CLBLoadPlanStateForCycle(NSUserDefaults *defaults,
                                             NSString *officialIdentity,
                                             NSInteger segmentCount,
                                             NSInteger reservePercent,
                                             NSUInteger workdayMask,
                                             BOOL *didReset) {
    if (didReset) *didReset = NO;
    workdayMask = CLBSanitizeWorkdayMask(workdayMask);
    segmentCount = CLBWorkdayCount(workdayMask);
    reservePercent = CLBValidReservePercent(reservePercent, segmentCount);
    NSString *profileIdentity = CLBProfileIdentity(officialIdentity, segmentCount,
                                                   reservePercent, workdayMask);
    NSString *profilesOfficialIdentity = [defaults stringForKey:CLBPlanProfilesOfficialIdentityDefaultsKey];
    BOOL officialIdentityChanged = profilesOfficialIdentity.length > 0
        && ![profilesOfficialIdentity isEqualToString:officialIdentity];
    NSDictionary *profiles = officialIdentityChanged
        ? @{}
        : ([defaults dictionaryForKey:CLBPlanProfilesDefaultsKey] ?: @{});
    NSString *storedIdentity = [defaults stringForKey:CLBPlanCycleIdentityDefaultsKey];
    CLBPlanState state;
    NSDictionary *storedProfile = profiles[profileIdentity];
    if (!storedProfile) {
        NSString *legacyProfileIdentity = [NSString stringWithFormat:@"%@:segments:%ld:reserve:%ld",
            officialIdentity, (long)segmentCount, (long)reservePercent];
        storedProfile = profiles[legacyProfileIdentity];
    }
    if (!storedProfile && reservePercent == 30) {
        NSString *legacyIdentity = [NSString stringWithFormat:@"%@:segments:%ld",
            officialIdentity, (long)segmentCount];
        storedProfile = profiles[legacyIdentity];
    }
    if (CLBPlanStateFromDictionary(storedProfile, segmentCount, workdayMask, &state)) {
        CLBPersistPlanState(defaults, state, officialIdentity, reservePercent);
        return state;
    }

    BOOL legacyIdentityMatches = segmentCount == 7 && reservePercent == 30
        && workdayMask == CLBAllWorkdaysMask
        && !officialIdentityChanged
        && ([storedIdentity isEqualToString:officialIdentity]
            || [storedIdentity isEqualToString:profileIdentity]
            || (storedIdentity.length == 0 && profilesOfficialIdentity.length == 0));
    BOOL hasInitial = legacyIdentityMatches && CLBReadPersistedAllocation(defaults,
        CLBInitialDayQuotasDefaultsKey, CLBInitialReserveDefaultsKey, 7, &state.initial);
    BOOL hasActive = legacyIdentityMatches && CLBReadPersistedAllocation(defaults,
        CLBDayQuotasDefaultsKey, CLBReserveDefaultsKey, 7, &state.active);
    if (hasInitial || hasActive) {
        if (!hasInitial) state.initial = state.active;
        if (!hasActive) state.active = state.initial;
    } else {
        state.initial = CLBDefaultAllocationForMask(segmentCount, reservePercent, workdayMask);
        state.active = state.initial;
        if (didReset) *didReset = YES;
    }
    CLBPersistPlanState(defaults, state, officialIdentity, reservePercent);
    return state;
}

typedef struct { CGFloat start, end; BOOL clockwise; } CLBRingArc;

static CLBRingArc CLBRemainingRingArc(double value, NSInteger side) {
    double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
    if (side == 0) return (CLBRingArc){90, 90 + fill * 3.6, NO};
    return (CLBRingArc){-90, -90 + (side == 1 ? 1 : -1) * fill * 1.8, side == 2};
}

static NSRect CLBSplitBatteryFill(NSRect inner, double value, BOOL top) {
    CGFloat gap = 2.0;
    CGFloat height = MAX(1.0, (NSHeight(inner) - gap) / 2.0);
    double fill = isfinite(value) ? CLBClamp(value, 0, 100) : 0;
    return NSMakeRect(NSMinX(inner), NSMinY(inner) + (top ? height + gap : 0),
                      NSWidth(inner) * fill / 100.0, height);
}

@interface CLBBatteryStatusView : NSView
@property(nonatomic) BOOL hasQuota;
@property(nonatomic) CLBQuotaPlan plan;
@property(nonatomic) NSInteger segmentCount;
@property(nonatomic) CLBStatusQuotaMode quotaMode;
@property(nonatomic) CLBStatusDisplayMode displayMode;
@property(nonatomic) CLBFiveHourClockDirection fiveHourClockDirection;
@property(nonatomic) BOOL hasFiveHourQuota;
@property(nonatomic) double fiveHourRemainingPercent;
@property(nonatomic) NSTimeInterval fiveHourResetAt;
@property(nonatomic) NSTimeInterval countdownNow;
@property(nonatomic) NSInteger pendingApprovalCount;
@property(nonatomic) BOOL showsApprovalCount;
@property(nonatomic) CLBStatusProviderMode providerMode;
@property(nonatomic) BOOL showsGemini;
@property(nonatomic) BOOL monochrome;
@property(nonatomic) double codexWeeklyFill;
@property(nonatomic) double geminiWeeklyFill;
@property(nonatomic) double codexSecondaryFill;
@property(nonatomic) double geminiSecondaryFill;
@property(nonatomic, strong) NSColor *codexColor;
@property(nonatomic, strong) NSColor *geminiColor;
@property(nonatomic, copy) NSString *codexWeeklyText;
@property(nonatomic, copy) NSString *geminiWeeklyText;
@property(nonatomic, copy) NSString *codexSecondaryText;
@property(nonatomic, copy) NSString *geminiSecondaryText;
@property(nonatomic) BOOL codexHasFiveHour;
@property(nonatomic) BOOL geminiHasFiveHour;
@property(nonatomic) NSTimeInterval codexFiveHourReset;
@property(nonatomic) NSTimeInterval geminiFiveHourReset;
- (CGFloat)requiredWidth;
- (CGFloat)requiredWidthForWeeklyText:(NSString *)weeklyText todayText:(NSString *)todayText;
@end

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
    CLBRingArc geometry = CLBRemainingRingArc(fill, 0);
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
                  codex:(double)codex gemini:(double)gemini {
    CGFloat radius = 6.5;
    NSPoint center = NSMakePoint(x + radius, centerY);
    CGFloat gapDegrees = 12.0;
    CGFloat spanDegrees = 180.0 - gapDegrees * 2.0;
    NSArray<NSColor *> *colors = @[self.codexColor ?: NSColor.systemTealColor,
                                   self.geminiColor ?: NSColor.systemBlueColor];
    double fills[] = {codex, gemini};
    for (NSInteger i = 0; i < 2; i++) {
        BOOL rightSide = (i == 0);
        CGFloat startAngle = rightSide ? (-90.0 + gapDegrees) : (-90.0 - gapDegrees);
        CGFloat fullEndAngle = rightSide ? (90.0 - gapDegrees) : (-270.0 + gapDegrees);
        NSBezierPath *track = [NSBezierPath bezierPath];
        [track appendBezierPathWithArcWithCenter:center radius:radius
                                      startAngle:startAngle endAngle:fullEndAngle
                                       clockwise:!rightSide];
        track.lineWidth = 2.0;
        track.lineCapStyle = NSLineCapStyleButt;
        [[NSColor.labelColor colorWithAlphaComponent:0.25] setStroke];
        [track stroke];

        double fill = isfinite(fills[i]) ? CLBClamp(fills[i], 0.0, 100.0) : 0.0;
        if (fill <= 0) continue;
        CGFloat fillEndAngle = startAngle + (rightSide ? 1.0 : -1.0) * spanDegrees * (fill / 100.0);
        NSBezierPath *arc = [NSBezierPath bezierPath];
        [arc appendBezierPathWithArcWithCenter:center radius:radius
                                    startAngle:startAngle endAngle:fillEndAngle
                                     clockwise:!rightSide];
        arc.lineWidth = 2.0;
        arc.lineCapStyle = NSLineCapStyleButt;
        [colors[i] setStroke];
        [arc stroke];
    }
}

- (void)drawSplitBatteryAtX:(CGFloat)x centerY:(CGFloat)centerY
                      codex:(double)codex gemini:(double)gemini {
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
    double fills[] = {codex, gemini};
    NSArray<NSColor *> *colors = @[self.codexColor ?: NSColor.systemTealColor,
                                   self.geminiColor ?: NSColor.systemBlueColor];
    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithRoundedRect:inner xRadius:0.75 yRadius:0.75] addClip];
    for (NSInteger i = 0; i < 2; i++) {
        [colors[i] setFill];
        NSRectFill(CLBSplitBatteryFill(inner, fills[i], i == 0));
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
        return [NSString stringWithFormat:@"−%02ld%%", (long)labs(rounded)];
    }
    return [NSString stringWithFormat:@"%02ld%%", (long)rounded];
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

- (NSString *)otherTextForLabel:(NSString *)label {
    BOOL weekly = [label isEqualToString:@"周"];
    return self.showsGemini ? (weekly ? self.codexWeeklyText : self.codexSecondaryText)
        : (weekly ? self.geminiWeeklyText : self.geminiSecondaryText);
}

- (CGFloat)countdownSlotWidthForText:(NSString *)text color:(NSColor *)color {
    NSDictionary<NSAttributedStringKey, id> *attrs = [self numberAttributesWithColor:color];
    CGFloat actual = ceil([text sizeWithAttributes:attrs].width);
    if (CLBProviderModeIsSingle(self.providerMode)) return actual;
    CGFloat fixed = ceil([@"0h00" sizeWithAttributes:attrs].width);
    return MAX(actual, fixed);
}

- (CGFloat)cellWidthForLabel:(NSString *)label
                      number:(NSString *)number
                       color:(NSColor *)color {
    CGFloat labelWidth = ceil([label sizeWithAttributes:self.labelAttributes].width);
    CGFloat numberWidth = [self numberSlotWidthForText:number otherText:[self otherTextForLabel:label] color:color];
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
    CGFloat slotWidth = [self numberSlotWidthForText:number otherText:[self otherTextForLabel:label] color:color];
    CGFloat labelY = floor((NSHeight(self.bounds) - labelSize.height) / 2.0);
    [label drawAtPoint:NSMakePoint(x, labelY) withAttributes:labelAttributes];
    CGFloat indicatorX = x + labelWidth + 2.0;
    if (self.providerMode == CLBStatusProviderSplitRing) {
        BOOL weekly = [label isEqualToString:@"周"];
        double codex = weekly ? self.codexWeeklyFill : self.codexSecondaryFill;
        double gemini = weekly ? self.geminiWeeklyFill : self.geminiSecondaryFill;
        if (self.displayMode == CLBStatusDisplayModeRing)
            [self drawSplitRingAtX:indicatorX centerY:NSMidY(self.bounds) codex:codex gemini:gemini];
        else
            [self drawSplitBatteryAtX:indicatorX centerY:NSMidY(self.bounds) codex:codex gemini:gemini];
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
    CGFloat numberDrawX = numberX;
    if (!CLBProviderModeIsSingle(self.providerMode) && [number isEqualToString:@"—"]) {
        numberDrawX = numberX + floor((slotWidth - numberWidth) / 2.0);
    }
    CGFloat numberY = floor((NSHeight(self.bounds) - numberSize.height) / 2.0);
    [number drawAtPoint:NSMakePoint(numberDrawX, numberY) withAttributes:numberAttributes];
    return numberX + slotWidth;
}

- (CGFloat)requiredWidthForWeeklyText:(NSString *)weeklyText todayText:(NSString *)todayText {
    NSString *secondaryLabel = self.quotaMode == CLBStatusQuotaModeFiveHour
        ? CLBStatusFiveHourLabel : CLBStatusDailyLabel;
    return 1.0
        + [self cellWidthForLabel:@"周" number:weeklyText color:CLBStatusWeeklyColor()]
        + 4.0
        + [self cellWidthForLabel:secondaryLabel
                           number:todayText
                            color:CLBStatusWeeklyColor()];
}

- (CGFloat)requiredWidth {
    NSString *weeklyText = self.hasQuota ? [self percentStringForValue:self.plan.remaining] : @"—";
    double secondaryValue = self.quotaMode == CLBStatusQuotaModeFiveHour
        ? self.fiveHourRemainingPercent : self.plan.signedDailyPercent;
    NSString *todayText = self.hasQuota && (self.quotaMode != CLBStatusQuotaModeFiveHour
        || self.hasFiveHourQuota) ? [self percentStringForValue:secondaryValue] : @"—";
    CGFloat quotaWidth = [self requiredWidthForWeeklyText:weeklyText todayText:todayText];
    NSString *countdownText = [self countdownValueString];
    CGFloat clocksWidth = !CLBProviderModeIsSingle(self.providerMode) ? 27.0 : 13.0;
    CGFloat countdownWidth = 5.0 + clocksWidth + 2.0
        + [self countdownSlotWidthForText:countdownText color:CLBStatusWeeklyColor()] + 1.0;
    CGFloat fullWidth = quotaWidth + countdownWidth;
    if (self.pendingApprovalCount <= 0) return fullWidth;
    NSString *approvalText = [NSString stringWithFormat:@"!%ld", (long)self.pendingApprovalCount];
    CGFloat approvalWidth = ceil([approvalText sizeWithAttributes:[self numberAttributesWithColor:CLBReserveColor()]].width) + 8.0;
    return MAX(fullWidth, approvalWidth);
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    if (self.pendingApprovalCount > 0 && self.showsApprovalCount) {
        NSString *text = [NSString stringWithFormat:@"!%ld", (long)self.pendingApprovalCount];
        NSDictionary<NSAttributedStringKey, id> *attributes = [self numberAttributesWithColor:self.monochrome ? NSColor.labelColor : CLBReserveColor()];
        NSSize size = [text sizeWithAttributes:attributes];
        [text drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - size.width) / 2.0),
                                     floor((NSHeight(self.bounds) - size.height) / 2.0))
           withAttributes:attributes];
        return;
    }
    NSColor *weeklyColor = self.providerMode == CLBStatusProviderCodex
        ? CLBStatusWeeklyColor() : (self.showsGemini || self.providerMode == CLBStatusProviderGemini
            ? (self.geminiColor ?: NSColor.systemBlueColor)
            : (self.codexColor ?: NSColor.systemTealColor));
    if (self.monochrome && CLBProviderModeIsSingle(self.providerMode)) weeklyColor = NSColor.labelColor;
    BOOL showFiveHour = self.quotaMode == CLBStatusQuotaModeFiveHour;
    NSColor *todayColor = self.hasQuota && (!showFiveHour || self.hasFiveHourQuota)
        ? (showFiveHour ? CLBStatusWeeklyColor() : CLBStatusTodayColor(self.plan))
        : CLBStatusWeeklyColor();
    if (self.providerMode != CLBStatusProviderCodex) todayColor = weeklyColor;
    if (self.monochrome && CLBProviderModeIsSingle(self.providerMode)) todayColor = NSColor.labelColor;
    NSString *weeklyText = self.hasQuota ? [self percentStringForValue:self.plan.remaining] : @"—";
    double secondaryValue = showFiveHour ? self.fiveHourRemainingPercent : self.plan.signedDailyPercent;
    NSString *todayText = self.hasQuota && (!showFiveHour || self.hasFiveHourQuota)
        ? [self percentStringForValue:secondaryValue] : @"—";
    CGFloat startX = 1.0;
    CGFloat x = [self drawCellAtX:startX
                            label:@"周"
                           number:weeklyText
                            color:weeklyColor
                      fillPercent:self.hasQuota ? self.plan.remaining : 0.0
                      dangerBadge:NO];
    x = [self drawCellAtX:x + 4.0
                    label:showFiveHour ? CLBStatusFiveHourLabel : CLBStatusDailyLabel
                   number:todayText
                    color:todayColor
              fillPercent:self.hasQuota && isfinite(secondaryValue)
                  ? secondaryValue : 0.0
              dangerBadge:self.hasQuota && !showFiveHour && self.plan.tier == CLBQuotaTierDanger];

    NSString *countdownText = [self countdownValueString];
    CGFloat countdownX = x + 5.0;
    CGFloat clockWidth = !CLBProviderModeIsSingle(self.providerMode) ? 27.0 : 13.0;
    double elapsedPercent = self.hasFiveHourQuota
        ? CLBClamp((self.countdownNow - (self.fiveHourResetAt - 300.0 * 60.0)) / (300.0 * 60.0), 0.0, 1.0) * 100.0
        : 0.0;
    double clockPercent = self.fiveHourClockDirection == CLBFiveHourClockDirectionCountUp
        ? elapsedPercent : 100.0 - elapsedPercent;
    if (!CLBProviderModeIsSingle(self.providerMode)) {
        if (self.showsGemini) {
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

@interface CLBFiveHourDialView : NSView
@property(nonatomic) BOOL hasReset;
@property(nonatomic) NSTimeInterval resetAt;
@property(nonatomic) NSTimeInterval now;
@property(nonatomic) CLBFiveHourClockDirection direction;
@end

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


@interface CLBQuotaChartView : NSView
@property(nonatomic) BOOL hasQuota;
@property(nonatomic) CLBQuotaPlan plan;
@end

@implementation CLBQuotaChartView

- (BOOL)isFlipped {
    return YES;
}

- (NSArray<NSDictionary *> *)planSegments {
    if (!self.hasQuota) return @[];
    NSMutableArray<NSDictionary *> *segments = [NSMutableArray arrayWithCapacity:8];
    [segments addObject:@{@"value": @(self.plan.allocation.reserve),
                          @"planColor": CLBReservePlanColor(),
                          @"label": @"保留"}];
    for (NSInteger index = 0; index < 7; index++) {
        BOOL selected = CLBWorkdayIsSelected(self.plan.allocation.workdayMask, index);
        BOOL releasedFinal = index == 6 && self.plan.currentPeriod == 7
            && self.plan.allocation.dayQuotas[index] > 0.0;
        NSColor *planColor = (selected || releasedFinal) && index < self.plan.currentPeriod
            ? CLBDailyPlanColor()
            : CLBUnusedColor();
        [segments addObject:@{@"value": @(self.plan.allocation.dayQuotas[index]),
                              @"planColor": planColor,
                              @"label": [NSString stringWithFormat:@"%ld", (long)index + 1]}];
    }
    return segments;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    [self drawBar];
}

- (void)drawBar {
    NSRect track = NSMakeRect(0.0, 18.0, NSWidth(self.bounds), 6.0);
    NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect:track xRadius:3.0 yRadius:3.0];
    [NSGraphicsContext saveGraphicsState];
    [clip addClip];
    [CLBUnusedColor() setFill];
    NSRectFill(track);

    NSArray<NSDictionary *> *segments = self.planSegments;
    double total = 0.0;
    for (NSDictionary *segment in segments) total += [segment[@"value"] doubleValue];
    if (total <= 0.0) {
        [NSGraphicsContext restoreGraphicsState];
        return;
    }
    CGFloat cursor = NSMinX(track);
    for (NSDictionary *segment in segments) {
        CGFloat width = total <= 0.0 ? 0.0 : NSWidth(track) * [segment[@"value"] doubleValue] / total;
        [segment[@"planColor"] setFill];
        NSRectFill(NSMakeRect(cursor, NSMinY(track), width, NSHeight(track)));
        cursor += width;
    }

    CLBBarUsage usage = CLBMakeBarUsage(self.plan);
    if (usage.normalWidth > 0.0) {
        [CLBDailyColor() setFill];
        NSRectFill(NSMakeRect(NSMinX(track) + NSWidth(track) * usage.normalStart / total,
                              NSMinY(track),
                              NSWidth(track) * usage.normalWidth / total,
                              NSHeight(track)));
    }
    if (usage.reserveWidth > 0.0) {
        [CLBReserveColor() setFill];
        NSRectFill(NSMakeRect(NSMinX(track) + NSWidth(track) * usage.reserveStart / total,
                              NSMinY(track),
                              NSWidth(track) * usage.reserveWidth / total,
                              NSHeight(track)));
    }
    if (usage.dangerWidth > 0.0) {
        [CLBDangerColor() setFill];
        NSRectFill(NSMakeRect(NSMinX(track) + NSWidth(track) * usage.dangerStart / total,
                              NSMinY(track),
                              NSWidth(track) * usage.dangerWidth / total,
                              NSHeight(track)));
    }

    [[NSColor colorWithWhite:1.0 alpha:0.75] setStroke];
    for (NSInteger dayIndex = 0; dayIndex < 7; dayIndex++) {
        CGFloat boundaryX = NSMinX(track)
            + NSWidth(track) * CLBPlanBoundaryPercent(self.plan.allocation, dayIndex) / total;
        NSBezierPath *line = [NSBezierPath bezierPath];
        [line moveToPoint:NSMakePoint(boundaryX, NSMinY(track))];
        [line lineToPoint:NSMakePoint(boundaryX, NSMaxY(track))];
        line.lineWidth = 0.5;
        [line stroke];
    }
    [NSGraphicsContext restoreGraphicsState];

    if (usage.phase != CLBUsedPhaseNone) {
        CGFloat markerX = NSMinX(track) + CLBBarMarkerOffset(usage, NSWidth(track));
        [(usage.phase == CLBUsedPhaseDanger ? CLBDangerColor() : NSColor.labelColor) setFill];
        NSRectFill(NSMakeRect(markerX - 0.5, NSMidY(track) - 4.0, 1.0, 8.0));
    }

    NSDictionary<NSAttributedStringKey, id> *standardAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.labelColor,
    };
    NSDictionary<NSAttributedStringKey, id> *currentAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: NSColor.labelColor,
    };
    NSDictionary<NSAttributedStringKey, id> *futureAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.secondaryLabelColor,
    };
    NSDictionary<NSAttributedStringKey, id> *nonWorkingAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:10.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.tertiaryLabelColor,
        NSStrikethroughStyleAttributeName: @1,
    };

    CGFloat reserveWidth = total <= 0.0 ? 0.0 : NSWidth(track) * self.plan.allocation.reserve / total;
    CGFloat daysAreaWidth = MAX(0.0, NSWidth(track) - reserveWidth);
    BOOL compactDayLabels = daysAreaWidth < 96.0;
    CGFloat dayFontSize = compactDayLabels ? 9.0 : 10.5;
    NSDictionary<NSAttributedStringKey, id> *dayStandardAttributes = compactDayLabels ? @{
        NSFontAttributeName: [NSFont systemFontOfSize:dayFontSize weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.labelColor,
    } : standardAttributes;
    NSDictionary<NSAttributedStringKey, id> *dayCurrentAttributes = compactDayLabels ? @{
        NSFontAttributeName: [NSFont systemFontOfSize:dayFontSize weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: NSColor.labelColor,
    } : currentAttributes;
    NSDictionary<NSAttributedStringKey, id> *dayFutureAttributes = compactDayLabels ? @{
        NSFontAttributeName: [NSFont systemFontOfSize:dayFontSize weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.secondaryLabelColor,
    } : futureAttributes;
    NSDictionary<NSAttributedStringKey, id> *dayNonWorkingAttributes = compactDayLabels ? @{
        NSFontAttributeName: [NSFont systemFontOfSize:dayFontSize weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.tertiaryLabelColor,
        NSStrikethroughStyleAttributeName: @1,
    } : nonWorkingAttributes;

    CGFloat labelCenters[7];
    CLBChartDayLabelCenters(self.plan.allocation, NSWidth(track), labelCenters);
    if (compactDayLabels) {
        CGFloat minStep = 9.5;
        CGFloat span = MAX(minStep * 6.0, daysAreaWidth - 10.0);
        CGFloat rightEdge = NSWidth(track) - 5.0;
        CGFloat leftEdge = MAX(28.0, rightEdge - span);
        CGFloat step = (rightEdge - leftEdge) / 6.0;
        for (NSInteger i = 0; i < 7; i++) {
            labelCenters[i] = leftEdge + step * i;
        }
    }

    NSString *reserveLabel = @"保留";
    NSSize reserveSize = [reserveLabel sizeWithAttributes:standardAttributes];
    CGFloat reserveX = NSMinX(track) + (reserveWidth - reserveSize.width) / 2.0;
    CGFloat maxReserveX = NSMinX(track) + labelCenters[0] - 8.0 - reserveSize.width;
    reserveX = MAX(NSMinX(track), MIN(reserveX, maxReserveX));
    [reserveLabel drawAtPoint:NSMakePoint(reserveX, 0.0)
               withAttributes:standardAttributes];

    for (NSInteger dayIndex = 0; dayIndex < 7; dayIndex++) {
        CGFloat boundaryX = NSMinX(track)
            + NSWidth(track) * CLBPlanBoundaryPercent(self.plan.allocation, dayIndex) / total;
        BOOL drawSeparator = (dayIndex == 0 && !compactDayLabels)
            || (dayIndex == 0 && boundaryX < NSMinX(track) + labelCenters[0] - 4.5)
            || (dayIndex > 0 && !compactDayLabels
                && (labelCenters[dayIndex] - labelCenters[dayIndex - 1]) >= 18.0);
        if (drawSeparator) {
            [[NSColor.secondaryLabelColor colorWithAlphaComponent:0.55] setStroke];
            NSBezierPath *separator = [NSBezierPath bezierPath];
            [separator moveToPoint:NSMakePoint(boundaryX, 0.0)];
            [separator lineToPoint:NSMakePoint(boundaryX, 11.0)];
            separator.lineWidth = 1.0;
            [separator stroke];
        }

        BOOL selected = CLBWorkdayIsSelected(self.plan.allocation.workdayMask, dayIndex)
            || (dayIndex == 6 && self.plan.currentPeriod == 7
                && self.plan.allocation.dayQuotas[dayIndex] > 0.0);
        NSDictionary<NSAttributedStringKey, id> *attributes = dayIndex == self.plan.currentPeriod - 1
            ? dayCurrentAttributes
            : (!selected ? dayNonWorkingAttributes
                : (dayIndex >= self.plan.currentPeriod ? dayFutureAttributes : dayStandardAttributes));
        NSString *label = [NSString stringWithFormat:@"%ld", (long)dayIndex + 1];
        NSSize size = [label sizeWithAttributes:attributes];
        [label drawAtPoint:NSMakePoint(NSMinX(track) + labelCenters[dayIndex] - size.width / 2.0, compactDayLabels ? 1.0 : 0.0)
             withAttributes:attributes];
    }
}

@end

static BOOL CLBWriteViewPNG(NSView *view, NSString *path) {
    if (!view || path.length == 0) return NO;
    [view displayIfNeeded];
    NSBitmapImageRep *bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
    NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES];
}

static int CLBRenderBarSample(double used, NSString *path) {
    if (!isfinite(used) || used < 0.0 || used > 100.0 || path.length == 0) return 2;
    CLBQuotaChartView *view = [[CLBQuotaChartView alloc] initWithFrame:NSMakeRect(0, 0, 272, 56)];
    view.hasQuota = YES;
    view.plan = CLBMakePlan(used, 3, CLBDefaultAllocation());
    return CLBWriteViewPNG(view, path) ? 0 : 3;
}


@interface CLBKeyPanel : NSPanel
@end

@implementation CLBKeyPanel
- (BOOL)canBecomeKeyWindow { return YES; }
@end

@interface CLBPanelCard : NSView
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

@interface CLBConfirmButton : NSButton
@end
@implementation CLBConfirmButton
- (void)drawRect:(NSRect)dirtyRect {
    if (self.enabled) { [super drawRect:dirtyRect]; return; }
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1, 2)
                                                        xRadius:6 yRadius:6];
    [[NSColor.labelColor colorWithAlphaComponent:0.09] setFill];
    [path fill];
    NSDictionary *attributes = @{NSFontAttributeName: self.font ?: [NSFont systemFontOfSize:13],
        NSForegroundColorAttributeName: NSColor.secondaryLabelColor};
    NSSize size = [self.title sizeWithAttributes:attributes];
    [self.title drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - size.width) / 2),
                                        floor((NSHeight(self.bounds) - size.height) / 2))
             withAttributes:attributes];
}
@end

@interface CLBWorkdayButton : NSButton
@property(nonatomic, copy) NSString *weekdayText;
@property(nonatomic, copy) NSString *dateText;
@property(nonatomic) BOOL currentDay;
@end

@implementation CLBWorkdayButton
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    BOOL selected = self.state == NSControlStateValueOn;
    NSRect tile = NSInsetRect(self.bounds, 2.0, 2.0);
    [(selected ? [NSColor.controlAccentColor colorWithAlphaComponent:0.13]
               : [NSColor.labelColor colorWithAlphaComponent:0.04]) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:tile xRadius:8 yRadius:8] fill];
    NSColor *color = selected ? CLBDailyColor() : NSColor.secondaryLabelColor;
    NSDictionary<NSAttributedStringKey, id> *weekdayAttributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:11.0
            weight:self.currentDay ? NSFontWeightSemibold : NSFontWeightMedium],
        NSForegroundColorAttributeName: color,
    };
    NSDictionary<NSAttributedStringKey, id> *dateAttributes = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:9.5
            weight:self.currentDay ? NSFontWeightSemibold : NSFontWeightMedium],
        NSForegroundColorAttributeName: color,
    };
    NSSize weekdaySize = [self.weekdayText sizeWithAttributes:weekdayAttributes];
    NSSize dateSize = [self.dateText sizeWithAttributes:dateAttributes];
    [self.weekdayText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - weekdaySize.width) / 2.0), 16.0)
                   withAttributes:weekdayAttributes];
    [self.dateText drawAtPoint:NSMakePoint(floor((NSWidth(self.bounds) - dateSize.width) / 2.0), 34.0)
                withAttributes:dateAttributes];
    if (selected) {
        [NSColor.controlAccentColor setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMidX(self.bounds) - 2, NSHeight(self.bounds) - 11, 4, 4)] fill];
    }
    if (self.currentDay) {
        [NSColor.controlAccentColor setStroke];
        NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1.0, 1.0)
                                                                xRadius:8.0 yRadius:8.0];
        outline.lineWidth = 1.0;
        [outline stroke];
    }
    if (self.window.firstResponder == self) {
        [NSColor.keyboardFocusIndicatorColor setStroke];
        NSBezierPath *focus = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 3.0, 3.0)
                                                              xRadius:6.0 yRadius:6.0];
        focus.lineWidth = 2.0;
        [focus stroke];
    }
}
@end

// The Gemini plan uses the same persistence machinery in its own dictionary.
@interface CLBGeminiDefaults : NSUserDefaults
- (instancetype)initWithBacking:(NSUserDefaults *)backing;
@end
@implementation CLBGeminiDefaults {
    NSUserDefaults *_backing;
}
- (instancetype)initWithBacking:(NSUserDefaults *)backing {
    self = [super init];
    if (self) _backing = backing;
    return self;
}
- (id)objectForKey:(NSString *)key { return [_backing dictionaryForKey:@"HuazhouGeminiPlanningV1"][key]; }
- (void)setObject:(id)value forKey:(NSString *)key {
    NSMutableDictionary *values = [[_backing dictionaryForKey:@"HuazhouGeminiPlanningV1"] mutableCopy]
        ?: [NSMutableDictionary dictionary];
    values[key] = value;
    [_backing setObject:values forKey:@"HuazhouGeminiPlanningV1"];
}
- (void)setInteger:(NSInteger)value forKey:(NSString *)key { [self setObject:@(value) forKey:key]; }
- (NSInteger)integerForKey:(NSString *)key { return [[self objectForKey:key] integerValue]; }
- (NSString *)stringForKey:(NSString *)key { return [self objectForKey:key]; }
- (NSDictionary *)dictionaryForKey:(NSString *)key { return [self objectForKey:key]; }
- (NSArray *)arrayForKey:(NSString *)key { return [self objectForKey:key]; }
- (BOOL)synchronize { return [_backing synchronize]; }
@end

typedef struct {
    CLBAllocation initialAllocation, allocation;
    BOOL hasCachedQuota, cachedFromAccountAPI, cachedExpired, hasCachedFiveHourQuota;
    double cachedUsedPercent, cachedFiveHourRemainingPercent;
    NSTimeInterval cachedFiveHourResetAt, cachedCycleStart, cachedResetAt, cachedRefreshNow, cachedSnapshotTimestamp;
    NSInteger cachedWindowMinutes, cachedCurrentPeriod, cachedLocalTodayOrdinal;
    NSString *__strong cachedReadError;
    NSString *__strong cachedCycleIdentity;
    NSInteger segmentCount, reservePreference, reserveDraft;
    NSUInteger workdayMask, workdayDraftMask;
    NSString *__strong planningDraftOfficialIdentity;
    BOOL hasPlanningDraft;
} CLBProviderState;

@interface CLBWebMenuDelegate : NSObject <NSApplicationDelegate, NSPopoverDelegate>
- (BOOL)runWorkdayUITest;
- (void)updateStatusAtNow:(NSTimeInterval)now;
- (void)refreshApprovalStatus;
- (void)refreshGeminiQuota;
- (void)updateProviderStatus;
@end


@implementation CLBWebMenuDelegate {
    NSStatusItem *_statusItem;
    CLBBatteryStatusView *_statusContent;
    CLBFiveHourDialView *_fiveHourDialView;
    NSSegmentedControl *_clockDirectionControl;
    NSPanel *_panel;
    id _localClickMonitor;
    id _globalClickMonitor;
    NSTextField *_todayValue;
    NSTextField *_allocationValue;
    NSTextField *_weeklyValue;
    NSTextField *_todayTitle;
    NSTextField *_allocationTitle;
    NSTextField *_weeklyTitle;
    NSTextField *_tierValue;
    NSButton *_refreshButton;
    NSTextField *_periodValue;
    NSTextField *_fiveHourCountdownValue;
    NSTextField *_expiredValue;
    NSTextField *_cycleStartValue;
    NSTextField *_cycleArrowValue;
    NSTextField *_cycleEndValue;
    NSButton *_todayHelpButton;
    NSPopover *_helpPopover;
    NSTextField *_helpText;
    NSButton *_helpCloseButton;
    CLBQuotaChartView *_chartView;
    NSButton *_settingsButton;
    NSButton *_undoReplanButton;
    NSMenu *_contextMenu;
    NSMenu *_settingsMenu;
    NSMenuItem *_dailyStatusItem;
    NSMenuItem *_fiveHourStatusItem;
    NSMenuItem *_batteryDisplayItem;
    NSMenuItem *_ringDisplayItem;
    NSTextField *_planningStatus;
    NSButton *_cancelPlanningButton;
    NSButton *_confirmPlanningButton;
    NSSlider *_reserveSlider;
    NSTextField *_reserveDraftValue;
    NSView *_workdayCalendar;
    NSArray<NSButton *> *_workdayButtons;
    NSArray<NSView *> *_calendarShiftViews;
    BOOL _calendarLayoutVisible;
    NSTextField *_planNotice;
    NSInteger _planNoticeGeneration;
    NSTimer *_refreshTimer;
    NSTimer *_approvalStatusTimer;
    dispatch_queue_t _readerQueue;
    dispatch_queue_t _geminiReaderQueue;
    BOOL _geminiRefreshInFlight;
    CLBStatusProviderMode _statusProviderMode;
    CLBStatusProviderMode _dualLayoutMode;
    CLBStatusQuotaMode _geminiStatusQuotaMode;
    BOOL _statusShowsGemini;
    NSArray<NSMenuItem *> *_providerMenuItems;
    NSMenuItem *_showCodexItem;
    NSMenuItem *_showGeminiItem;
    NSMenuItem *_dualSplitItem;
    NSMenuItem *_dualRotateItem;
    NSMenuItem *_geminiDailyStatusItem;
    NSMenuItem *_geminiFiveHourStatusItem;
    NSMenu *_codexColorMenu;
    NSMenu *_geminiColorMenu;
    NSMenuItem *_monochromeItem;
    NSMenuItem *_colorModeItem;
    NSTimer *_providerTimer;
    CLBProviderState _codexProvider, _geminiProvider;
    BOOL _contextGemini;
    CLBGeminiDefaults *_geminiPreferences;
    NSSegmentedControl *_providerControl;
    CLBAllocation _initialAllocation;
    CLBAllocation _allocation;
    BOOL _hasCachedQuota;
    BOOL _cachedFromAccountAPI;
    NSString *_cachedReadError;
    BOOL _cachedExpired;
    double _cachedUsedPercent;
    double _cachedFiveHourRemainingPercent;
    NSTimeInterval _cachedFiveHourResetAt;
    BOOL _hasCachedFiveHourQuota;
    NSTimeInterval _cachedCycleStart;
    NSTimeInterval _cachedResetAt;
    NSTimeInterval _cachedRefreshNow;
    NSTimeInterval _cachedSnapshotTimestamp;
    NSInteger _refreshGeneration;
    NSInteger _refreshRequestGeneration;
    NSInteger _lastAppliedRefreshRequestID;
    NSInteger _manualRefreshRequestGeneration;
    NSInteger _refreshFeedbackGeneration;
    NSInteger _pendingApprovalCount;
    BOOL _showsApprovalCount;
    BOOL _manualRefreshPending;
    BOOL _manualRefreshGemini;
    BOOL _settingsMenuOpen;
    NSInteger _cachedWindowMinutes;
    NSString *_cachedCycleIdentity;
    NSInteger _cachedCurrentPeriod;
    NSInteger _cachedLocalTodayOrdinal;
    CLBStatusQuotaMode _statusQuotaMode;
    CLBStatusDisplayMode _statusDisplayMode;
    CLBFiveHourClockDirection _fiveHourClockDirection;
    NSInteger _segmentCount;
    NSInteger _reservePreference;
    NSUInteger _workdayMask;
    NSUInteger _workdayDraftMask;
    NSInteger _reserveDraft;
    NSString *_planningDraftOfficialIdentity;
    BOOL _hasPlanningDraft;
    NSUserDefaults *_preferences;
}

- (NSUserDefaults *)preferences {
    return _preferences ?: NSUserDefaults.standardUserDefaults;
}

- (NSUserDefaults *)planPreferences {
    if (!_contextGemini) return self.preferences;
    if (!_geminiPreferences) _geminiPreferences = [[CLBGeminiDefaults alloc] initWithBacking:self.preferences];
    return _geminiPreferences;
}

- (void)saveProviderState {
    CLBProviderState *state = _contextGemini ? &_geminiProvider : &_codexProvider;
#define CLB_SAVE(name) state->name = _##name
    CLB_SAVE(initialAllocation); CLB_SAVE(allocation); CLB_SAVE(hasCachedQuota);
    CLB_SAVE(cachedFromAccountAPI); CLB_SAVE(cachedExpired); CLB_SAVE(hasCachedFiveHourQuota);
    CLB_SAVE(cachedUsedPercent); CLB_SAVE(cachedFiveHourRemainingPercent); CLB_SAVE(cachedFiveHourResetAt);
    CLB_SAVE(cachedCycleStart); CLB_SAVE(cachedResetAt); CLB_SAVE(cachedRefreshNow); CLB_SAVE(cachedSnapshotTimestamp);
    CLB_SAVE(cachedWindowMinutes); CLB_SAVE(cachedCurrentPeriod); CLB_SAVE(cachedLocalTodayOrdinal);
    CLB_SAVE(cachedReadError); CLB_SAVE(cachedCycleIdentity); CLB_SAVE(segmentCount); CLB_SAVE(reservePreference);
    CLB_SAVE(workdayMask); CLB_SAVE(workdayDraftMask); CLB_SAVE(reserveDraft);
    CLB_SAVE(planningDraftOfficialIdentity); CLB_SAVE(hasPlanningDraft);
#undef CLB_SAVE
}

- (void)switchProviderContext:(BOOL)gemini {
    if (_contextGemini == gemini) return;
    [self saveProviderState];
    _contextGemini = gemini;
    CLBProviderState *state = gemini ? &_geminiProvider : &_codexProvider;
#define CLB_LOAD(name) _##name = state->name
    CLB_LOAD(initialAllocation); CLB_LOAD(allocation); CLB_LOAD(hasCachedQuota);
    CLB_LOAD(cachedFromAccountAPI); CLB_LOAD(cachedExpired); CLB_LOAD(hasCachedFiveHourQuota);
    CLB_LOAD(cachedUsedPercent); CLB_LOAD(cachedFiveHourRemainingPercent); CLB_LOAD(cachedFiveHourResetAt);
    CLB_LOAD(cachedCycleStart); CLB_LOAD(cachedResetAt); CLB_LOAD(cachedRefreshNow); CLB_LOAD(cachedSnapshotTimestamp);
    CLB_LOAD(cachedWindowMinutes); CLB_LOAD(cachedCurrentPeriod); CLB_LOAD(cachedLocalTodayOrdinal);
    CLB_LOAD(cachedReadError); CLB_LOAD(cachedCycleIdentity); CLB_LOAD(segmentCount); CLB_LOAD(reservePreference);
    CLB_LOAD(workdayMask); CLB_LOAD(workdayDraftMask); CLB_LOAD(reserveDraft);
    CLB_LOAD(planningDraftOfficialIdentity); CLB_LOAD(hasPlanningDraft);
#undef CLB_LOAD
}

- (void)initializeGeminiPlanning {
    if (_geminiProvider.segmentCount) return;
    if (!_geminiPreferences) _geminiPreferences = [[CLBGeminiDefaults alloc] initWithBacking:self.preferences];
    NSDictionary *policy = [_geminiPreferences dictionaryForKey:CLBSchedulePolicyDefaultsKey];
    NSNumber *mask = policy[@"workdayMask"];
    NSUInteger workdays = [mask isKindOfClass:NSNumber.class] ? mask.unsignedIntegerValue : CLBAllWorkdaysMask;
    workdays = CLBSanitizeWorkdayMask(workdays);
    NSInteger reserve = [_geminiPreferences objectForKey:CLBReservePercentDefaultsKey]
        ? [_geminiPreferences integerForKey:CLBReservePercentDefaultsKey] : 30;
    _geminiProvider.workdayMask = workdays;
    _geminiProvider.segmentCount = CLBWorkdayCount(workdays);
    _geminiProvider.reservePreference = CLBValidReservePercentForMask(reserve, workdays);
    _geminiProvider.initialAllocation = CLBDefaultAllocationForMask(_geminiProvider.segmentCount,
        _geminiProvider.reservePreference, workdays);
    _geminiProvider.allocation = _geminiProvider.initialAllocation;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    _readerQueue = dispatch_queue_create("io.github.Houxu-CHEN.Huazhou.quota-reader",
                                         DISPATCH_QUEUE_SERIAL);
    _geminiReaderQueue = dispatch_queue_create("io.github.Houxu-CHEN.Huazhou.gemini-reader",
                                               DISPATCH_QUEUE_SERIAL);
    NSUserDefaults *defaults = self.preferences;
    CLBMigrateLegacyDefaults(defaults);
    CLBMigrateChartModeToBar(defaults);
    NSInteger legacySegmentCount = [defaults objectForKey:CLBSegmentCountDefaultsKey]
        ? [defaults integerForKey:CLBSegmentCountDefaultsKey]
        : 7;
    NSDictionary *storedPolicy = [defaults dictionaryForKey:CLBSchedulePolicyDefaultsKey];
    NSUInteger legacyMask = [defaults objectForKey:CLBWorkdayMaskDefaultsKey]
        ? (NSUInteger)[defaults integerForKey:CLBWorkdayMaskDefaultsKey]
        : CLBNormalizeWorkdayMask(CLBAllWorkdaysMask, legacySegmentCount);
    NSNumber *policyVersion = storedPolicy[@"version"];
    NSNumber *policyMask = storedPolicy[@"workdayMask"];
    BOOL validPolicy = [policyVersion isKindOfClass:NSNumber.class]
        && policyVersion.integerValue == 1
        && [policyMask isKindOfClass:NSNumber.class]
        && (policyMask.unsignedIntegerValue & CLBAllWorkdaysMask) != 0;
    _workdayMask = CLBSanitizeWorkdayMask(
        validPolicy ? policyMask.unsignedIntegerValue : legacyMask
    );
    _segmentCount = CLBWorkdayCount(_workdayMask);
    NSInteger storedReserve = [defaults objectForKey:CLBReservePercentDefaultsKey]
        ? [defaults integerForKey:CLBReservePercentDefaultsKey]
        : 30;
    _reservePreference = CLBValidReservePercentForMask(storedReserve, _workdayMask);
    _statusQuotaMode = [defaults integerForKey:CLBStatusQuotaModeDefaultsKey]
        == CLBStatusQuotaModeFiveHour ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
    _geminiStatusQuotaMode = [defaults objectForKey:CLBGeminiStatusQuotaModeDefaultsKey]
        ? ([defaults integerForKey:CLBGeminiStatusQuotaModeDefaultsKey] == CLBStatusQuotaModeFiveHour
            ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily)
        : _statusQuotaMode;
    _statusDisplayMode = [defaults integerForKey:CLBStatusDisplayModeDefaultsKey]
        == CLBStatusDisplayModeRing ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery;
    NSInteger providerMode = [defaults integerForKey:CLBStatusProviderModeDefaultsKey];
    _statusProviderMode = providerMode >= CLBStatusProviderCodex && providerMode <= CLBStatusProviderGemini
        ? providerMode : CLBStatusProviderCodex;
    NSInteger dualLayout = [defaults objectForKey:CLBDualLayoutModeDefaultsKey]
        ? [defaults integerForKey:CLBDualLayoutModeDefaultsKey]
        : (_statusProviderMode == CLBStatusProviderRotate ? CLBStatusProviderRotate : CLBStatusProviderSplitRing);
    _dualLayoutMode = dualLayout == CLBStatusProviderRotate
        ? CLBStatusProviderRotate : CLBStatusProviderSplitRing;
    _fiveHourClockDirection = [defaults integerForKey:CLBFiveHourClockDirectionDefaultsKey]
        == CLBFiveHourClockDirectionCountUp
        ? CLBFiveHourClockDirectionCountUp : CLBFiveHourClockDirectionCountdown;
    CLBPersistSchedulePolicy(defaults, _workdayMask);
    [defaults setInteger:_reservePreference forKey:CLBReservePercentDefaultsKey];
    _initialAllocation = CLBDefaultAllocationForMask(
        _segmentCount, _reservePreference, _workdayMask
    );
    _allocation = _initialAllocation;
    [self initializeGeminiPlanning];
    [self buildContextMenu];
    [self buildPanel];
    [self buildStatusItem];
    [self refreshQuota];
    [self refreshApprovalStatus];

    __weak typeof(self) weakSelf = self;
    _refreshTimer = [NSTimer timerWithTimeInterval:30.0 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf refreshQuota];
    }];
    [NSRunLoop.mainRunLoop addTimer:_refreshTimer forMode:NSRunLoopCommonModes];

    _approvalStatusTimer = [NSTimer timerWithTimeInterval:1.5 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf refreshApprovalStatus];
    }];
    [NSRunLoop.mainRunLoop addTimer:_approvalStatusTimer forMode:NSRunLoopCommonModes];
    _providerTimer = [NSTimer timerWithTimeInterval:5.0 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        typeof(self) self = weakSelf;
        if (!self || CLBProviderModeIsSingle(self->_statusProviderMode)
            || NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) return;
        self->_statusShowsGemini = !self->_statusShowsGemini;
        [self updateProviderStatus];
    }];
    [NSRunLoop.mainRunLoop addTimer:_providerTimer forMode:NSRunLoopCommonModes];
    [NSNotificationCenter.defaultCenter addObserver:self
                                             selector:@selector(refreshFromMenu:)
                                                 name:NSApplicationDidBecomeActiveNotification
                                               object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self
                                             selector:@selector(refreshFromMenu:)
                                                 name:NSSystemClockDidChangeNotification
                                               object:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self
                                                         selector:@selector(refreshFromMenu:)
                                                             name:NSWorkspaceDidWakeNotification
                                                           object:nil];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [_refreshTimer invalidate];
    [_approvalStatusTimer invalidate];
    [_providerTimer invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [self closePanel];
}

- (NSTextField *)labelWithString:(NSString *)string frame:(NSRect)frame font:(NSFont *)font {
    NSTextField *label = [NSTextField labelWithString:string];
    label.frame = frame;
    label.font = font;
    return label;
}

- (void)layoutCycleStart:(NSString *)startText end:(NSString *)endText {
    CGFloat calendarOffset = _calendarLayoutVisible ? CLBPlanningExpansion : 0.0;
    NSFont *dateFont = [NSFont systemFontOfSize:14.0 weight:NSFontWeightMedium];
    NSFont *arrowFont = [NSFont systemFontOfSize:12.0 weight:NSFontWeightRegular];
    CGFloat startWidth = ceil([startText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
    CGFloat endWidth = ceil([endText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
    CGFloat arrowWidth = ceil([@"→" sizeWithAttributes:@{NSFontAttributeName: arrowFont}].width);
    CGFloat totalWidth = startWidth + 6.0 + arrowWidth + 6.0 + endWidth;
    if (totalWidth > 272.0) {
        dateFont = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
        startWidth = ceil([startText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
        endWidth = ceil([endText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
        totalWidth = startWidth + 6.0 + arrowWidth + 6.0 + endWidth;
    }
    CGFloat x = 14.0 + floor((272.0 - totalWidth) / 2.0);
    _cycleStartValue.font = dateFont;
    _cycleStartValue.stringValue = startText;
    _cycleStartValue.frame = NSMakeRect(x, 167 + calendarOffset, startWidth, 17);
    x += startWidth + 6.0;
    _cycleArrowValue.font = arrowFont;
    _cycleArrowValue.frame = NSMakeRect(x, 168 + calendarOffset, arrowWidth, 16);
    x += arrowWidth + 6.0;
    _cycleEndValue.font = dateFont;
    _cycleEndValue.stringValue = endText;
    _cycleEndValue.frame = NSMakeRect(x, 167 + calendarOffset, endWidth, 17);
    _cycleStartValue.textColor = NSColor.labelColor;
    _cycleEndValue.textColor = NSColor.labelColor;
    _cycleStartValue.accessibilityLabel = [NSString stringWithFormat:@"周期开始%@", startText];
    _cycleEndValue.accessibilityLabel = [NSString stringWithFormat:@"周期结束%@", endText];
}

- (void)buildStatusItem {
    NSUserDefaults *defaults = self.preferences;
    if (![defaults boolForKey:CLBStatusPositionMigrationKey]) {
        [defaults setInteger:100 forKey:CLBStatusPreferredPositionKey];
        [defaults setBool:YES forKey:CLBStatusPositionMigrationKey];
        [defaults synchronize];
    }
    _statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSStatusBarButton *button = _statusItem.button;
    button.title = @"";
    button.target = self;
    button.action = @selector(handleStatusItem:);
    [button sendActionOn:NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp];

    _statusContent = [[CLBBatteryStatusView alloc] initWithFrame:button.bounds];
    _statusContent.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _statusContent.hasQuota = NO;
    _statusContent.segmentCount = _segmentCount;
    _statusContent.quotaMode = _statusQuotaMode;
    _statusContent.displayMode = _statusDisplayMode;
    _statusContent.providerMode = _statusProviderMode;
    _statusContent.fiveHourClockDirection = _fiveHourClockDirection;
    _statusContent.pendingApprovalCount = 0;
    _statusContent.showsApprovalCount = NO;
    _statusContent.accessibilityElement = NO;
    [button addSubview:_statusContent];
    _statusItem.length = _statusContent.requiredWidth;
    button.accessibilityLabel = [NSString stringWithFormat:
        @"划粥，本周与%@额度暂不可用。左键打开，右键设置",
        _statusQuotaMode == CLBStatusQuotaModeFiveHour ? @"5h" : @"今日"];
    [self updateProviderStatus];
}

- (void)refreshApprovalStatus {
    NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:CLBApprovalStatusDirectory];
    NSArray<NSString *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSInteger count = 0;
    for (NSString *file in files) {
        if (![file hasSuffix:@".json"]) continue;
        NSString *path = [directory stringByAppendingPathComponent:file];
        NSDictionary *attributes = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
        NSDate *modified = attributes[NSFileModificationDate];
        // ponytail: stale hook records expire after seven days; Codex exposes no approval-resolved hook.
        if (modified && now - modified.timeIntervalSince1970 > 7.0 * 24.0 * 60.0 * 60.0) continue;
        count += 1;
    }
    BOOL reduceMotion = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    if (count == _pendingApprovalCount && _statusContent.pendingApprovalCount == count) {
        if (count > 0 && reduceMotion && !_showsApprovalCount) {
            _showsApprovalCount = YES;
            _statusContent.showsApprovalCount = YES;
            [_statusContent setNeedsDisplay:YES];
        } else if (count > 0 && !reduceMotion) {
            _showsApprovalCount = !_showsApprovalCount;
            _statusContent.showsApprovalCount = _showsApprovalCount;
            [_statusContent setNeedsDisplay:YES];
        }
        return;
    }
    _pendingApprovalCount = count;
    _showsApprovalCount = count > 0;
    _statusContent.pendingApprovalCount = count;
    _statusContent.showsApprovalCount = _showsApprovalCount;
    _statusItem.length = _statusContent.requiredWidth;
    [_statusContent setNeedsDisplay:YES];
    if (_hasCachedQuota) {
        [self updateAccessibility];
    } else {
        _statusItem.button.accessibilityLabel = count > 0
            ? [NSString stringWithFormat:@"划粥，%ld 条 Codex 请求等待人工审批。左键打开，右键设置", (long)count]
            : @"划粥，本周与额度暂不可用。左键打开，右键设置";
        _statusItem.button.toolTip = count > 0
            ? [NSString stringWithFormat:@"Codex 有 %ld 条请求等待人工审批", (long)count]
            : nil;
    }
    [self updateProviderStatus];
}

- (void)buildPanel {
    [self initializeGeminiPlanning];
    NSViewController *controller = [NSViewController new];
    NSVisualEffectView *content = [[NSVisualEffectView alloc]
        initWithFrame:NSMakeRect(0, 0, CLBPanelWidth, CLBPanelHeight)];
    content.material = NSVisualEffectMaterialPopover;
    content.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    content.state = NSVisualEffectStateActive;
    content.wantsLayer = YES;
    content.layer.cornerRadius = 12.0;
    content.layer.masksToBounds = YES;
    controller.view = content;
    CLBPanelCard *primaryCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 185, 288, 88)];
    CLBPanelCard *cycleCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 178, 288, 181)];
    CLBPanelCard *controlCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 96, 288, 75)];
    [content addSubview:primaryCard];
    [content addSubview:cycleCard];
    [content addSubview:controlCard];
    _providerControl = [[NSSegmentedControl alloc] initWithFrame:NSMakeRect(87, 278, 126, 23)];
    _providerControl.segmentCount = 2;
    _providerControl.segmentStyle = NSSegmentStyleTexturedRounded;
    [_providerControl setLabel:@"Codex" forSegment:0];
    [_providerControl setLabel:@"Gemini" forSegment:1];
    _providerControl.selectedSegment = 0;
    _providerControl.target = self;
    _providerControl.action = @selector(selectPanelProvider:);
    _providerControl.accessibilityLabel = @"额度来源";
    [content addSubview:_providerControl];

    _todayTitle = [self labelWithString:@"今日剩余"
                                  frame:NSMakeRect(14, 253, 100, 16)
                                   font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    [content addSubview:_todayTitle];
    NSImage *helpImage = [NSImage imageWithSystemSymbolName:@"questionmark.circle"
                                  accessibilityDescription:@"解释今日剩余异常"];
    _todayHelpButton = [NSButton buttonWithImage:helpImage
                                           target:self
                                           action:@selector(toggleBalanceHelp:)];
    _todayHelpButton.frame = NSMakeRect(68, 254, 14, 14);
    _todayHelpButton.bordered = NO;
    _todayHelpButton.imageScaling = NSImageScaleProportionallyDown;
    _todayHelpButton.hidden = YES;
    _todayHelpButton.accessibilityLabel = @"解释今日剩余异常";
    _todayHelpButton.accessibilityExpanded = NO;
    [content addSubview:_todayHelpButton];
    _allocationTitle = [self labelWithString:@"今日设定额度"
                                       frame:NSMakeRect(119, 253, 89, 16)
                                        font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    [content addSubview:_allocationTitle];
    _weeklyTitle = [self labelWithString:@"本周剩余"
                                   frame:NSMakeRect(215, 253, 71, 16)
                                    font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    [content addSubview:_weeklyTitle];
    _todayValue = [self labelWithString:@"--"
                                  frame:NSMakeRect(14, 220, 100, 34)
                                   font:[NSFont monospacedDigitSystemFontOfSize:30.0 weight:NSFontWeightSemibold]];
    _todayValue.lineBreakMode = NSLineBreakByClipping;
    _todayValue.maximumNumberOfLines = 1;
    [content addSubview:_todayValue];
    _allocationValue = [self labelWithString:@"--"
                                       frame:NSMakeRect(119, 229, 89, 20)
                                        font:[NSFont monospacedDigitSystemFontOfSize:13.0 weight:NSFontWeightSemibold]];
    [content addSubview:_allocationValue];
    _weeklyValue = [self labelWithString:@"--"
                                   frame:NSMakeRect(215, 229, 71, 20)
                                    font:[NSFont monospacedDigitSystemFontOfSize:13.0 weight:NSFontWeightSemibold]];
    [content addSubview:_weeklyValue];

    _periodValue = [self labelWithString:@"--"
                                   frame:NSMakeRect(14, 205, 200, 17)
                                   font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _periodValue.textColor = NSColor.secondaryLabelColor;
    [content addSubview:_periodValue];
    _fiveHourCountdownValue = [self labelWithString:@"—"
        frame:NSMakeRect(49, 190, 154, 14) font:[NSFont monospacedDigitSystemFontOfSize:11.0
                                                                       weight:NSFontWeightMedium]];
    _fiveHourCountdownValue.textColor = NSColor.secondaryLabelColor;
    _fiveHourCountdownValue.hidden = YES;
    [content addSubview:_fiveHourCountdownValue];
    _tierValue = [self labelWithString:@"--"
                                 frame:NSMakeRect(208, 204, 48, 18)
                                 font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightSemibold]];
    _tierValue.alignment = NSTextAlignmentRight;
    [content addSubview:_tierValue];
    NSImage *refreshImage = [NSImage imageWithSystemSymbolName:@"arrow.clockwise"
                                  accessibilityDescription:@"刷新额度和周期"];
    _refreshButton = [NSButton buttonWithImage:refreshImage
                                         target:self
                                         action:@selector(refreshFromMenu:)];
    _refreshButton.frame = NSMakeRect(260, 202, 26, 22);
    _refreshButton.bordered = NO;
    _refreshButton.imageScaling = NSImageScaleProportionallyDown;
    _refreshButton.contentTintColor = NSColor.secondaryLabelColor;
    _refreshButton.toolTip = @"刷新额度和周期";
    _refreshButton.accessibilityLabel = @"刷新额度和周期";
    [content addSubview:_refreshButton];
    _expiredValue = [self labelWithString:@"等待刷新"
                                    frame:NSMakeRect(14, 189, 80, 14)
                                     font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _expiredValue.textColor = CLBReserveColor();
    _expiredValue.hidden = YES;
    _expiredValue.accessibilityLabel = @"快照已过期，等待刷新";
    [content addSubview:_expiredValue];

    NSBox *separator = [[NSBox alloc] initWithFrame:NSMakeRect(14, 187, 272, 1)];
    separator.boxType = NSBoxSeparator;
    [content addSubview:separator];

    NSFont *cycleDateFont = [NSFont systemFontOfSize:14.0 weight:NSFontWeightMedium];
    _cycleStartValue = [self labelWithString:@"—"
                                       frame:NSMakeRect(14, 167, 120, 17)
                                        font:cycleDateFont];
    _cycleArrowValue = [self labelWithString:@"→"
                                       frame:NSMakeRect(140, 168, 12, 16)
                                        font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightRegular]];
    _cycleArrowValue.textColor = NSColor.secondaryLabelColor;
    _cycleArrowValue.accessibilityElement = NO;
    _cycleEndValue = [self labelWithString:@"—"
                                     frame:NSMakeRect(158, 167, 120, 17)
                                      font:cycleDateFont];
    [content addSubview:_cycleStartValue];
    [content addSubview:_cycleArrowValue];
    [content addSubview:_cycleEndValue];

    _chartView = [[CLBQuotaChartView alloc] initWithFrame:NSMakeRect(14, 107, 272, 56)];
    _chartView.hasQuota = NO;
    _chartView.accessibilityElement = YES;
    _chartView.accessibilityRole = NSAccessibilityImageRole;
    [content addSubview:_chartView];

    _fiveHourDialView = [[CLBFiveHourDialView alloc] initWithFrame:NSMakeRect(13, 190, 30, 30)];
    _fiveHourDialView.hasReset = NO;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    _fiveHourDialView.hidden = YES;
    [content addSubview:_fiveHourDialView];

    NSTextField *calendarLabel = [self labelWithString:@"官方周期内的 7 个日期"
                                                 frame:NSMakeRect(14, 257, 180, 16)
                                                  font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    calendarLabel.textColor = NSColor.secondaryLabelColor;
    [content addSubview:calendarLabel];
    _workdayCalendar = [[NSView alloc] initWithFrame:NSMakeRect(14, 190, 272, 62)];
    NSMutableArray<NSButton *> *workdayButtons = [NSMutableArray arrayWithCapacity:7];
    for (NSInteger index = 0; index < 7; index++) {
        CGFloat left = 272.0 * index / 7.0;
        CGFloat right = 272.0 * (index + 1) / 7.0;
        CLBWorkdayButton *button = [[CLBWorkdayButton alloc] initWithFrame:NSMakeRect(
            left, 0, right - left, 62
        )];
        [button setButtonType:NSButtonTypePushOnPushOff];
        button.bordered = NO;
        button.title = @"";
        button.alignment = NSTextAlignmentCenter;
        button.tag = index + 1;
        button.target = self;
        button.action = @selector(changeWorkday:);
        button.toolTip = [NSString stringWithFormat:@"周期第%ld天", (long)index + 1];
        [_workdayCalendar addSubview:button];
        [workdayButtons addObject:button];
    }
    _workdayButtons = workdayButtons;
    _workdayCalendar.accessibilityRole = NSAccessibilityGroupRole;
    [content addSubview:_workdayCalendar];

    _planningStatus = [self labelWithString:@""
                                      frame:NSMakeRect(0, 0, 1, 1)
                                       font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _planningStatus.textColor = NSColor.clearColor;
    _planningStatus.accessibilityRole = NSAccessibilityStaticTextRole;
    [content addSubview:_planningStatus];

    NSTextField *reserveLabel = [self labelWithString:@"保留额度"
                                                frame:NSMakeRect(14, 141, 72, 17)
                                                 font:[NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium]];
    [content addSubview:reserveLabel];
    _reserveSlider = [NSSlider sliderWithValue:_reservePreference
                                      minValue:0.0
                                      maxValue:100.0 - _segmentCount
                                        target:self
                                        action:@selector(changeReserveDraft:)];
    _reserveSlider.frame = NSMakeRect(91, 138, 146, 21);
    _reserveSlider.continuous = YES;
    _reserveSlider.altIncrementValue = 1.0;
    _reserveSlider.accessibilityLabel = @"保留额度百分比";
    [content addSubview:_reserveSlider];
    _reserveDraftValue = [self labelWithString:@"0%"
                                          frame:NSMakeRect(242, 141, 44, 17)
                                           font:[NSFont monospacedDigitSystemFontOfSize:13.0
                                                                                weight:NSFontWeightMedium]];
    _reserveDraftValue.alignment = NSTextAlignmentRight;
    [content addSubview:_reserveDraftValue];

    _cancelPlanningButton = [NSButton buttonWithTitle:@"取消"
                                                 target:self
                                                 action:@selector(cancelPlanningDraft:)];
    _cancelPlanningButton.frame = NSMakeRect(14, 103, 132, 28);
    _cancelPlanningButton.bezelStyle = NSBezelStyleRounded;
    _cancelPlanningButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    _cancelPlanningButton.hidden = YES;
    _cancelPlanningButton.enabled = NO;
    _cancelPlanningButton.accessibilityLabel = @"取消工作日期与保留额度草稿";
    [content addSubview:_cancelPlanningButton];

    _confirmPlanningButton = [[CLBConfirmButton alloc] initWithFrame:NSZeroRect];
    _confirmPlanningButton.title = @"确定";
    _confirmPlanningButton.target = self;
    _confirmPlanningButton.action = @selector(confirmPlanningDraft:);
    _confirmPlanningButton.frame = NSMakeRect(14, 103, 272, 28);
    _confirmPlanningButton.bezelStyle = NSBezelStyleRounded;
    _confirmPlanningButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    _confirmPlanningButton.enabled = NO;
    _confirmPlanningButton.accessibilityLabel = @"确认工作日期与保留额度";
    [content addSubview:_confirmPlanningButton];
    _undoReplanButton = [NSButton buttonWithTitle:@"撤销再次规划"
                                           target:self
                                           action:@selector(undoReplan:)];
    NSImage *settingsImage = [NSImage imageWithSystemSymbolName:@"gearshape"
                                  accessibilityDescription:@"设置"];
    _settingsButton = [NSButton buttonWithImage:settingsImage
                                           target:self
                                           action:@selector(showSettingsMenu:)];
    _settingsButton.frame = NSMakeRect(205, 6, 28, 27);
    _settingsButton.bordered = NO;
    _settingsButton.imageScaling = NSImageScaleProportionallyDown;
    _settingsButton.contentTintColor = NSColor.secondaryLabelColor;
    _settingsButton.toolTip = @"设置";
    _settingsButton.accessibilityLabel = @"设置";
    _settingsButton.accessibilityIdentifier = @"Huazhou.settings";
    [content addSubview:_settingsButton];

    _clockDirectionControl = [[NSSegmentedControl alloc]
        initWithFrame:NSMakeRect(14, 6, 174, 24)];
    _clockDirectionControl.segmentCount = 2;
    [_clockDirectionControl setLabel:@"倒计时" forSegment:0];
    [_clockDirectionControl setLabel:@"正计时" forSegment:1];
    [_clockDirectionControl setWidth:87.0 forSegment:0];
    [_clockDirectionControl setWidth:87.0 forSegment:1];
    _clockDirectionControl.trackingMode = NSSegmentSwitchTrackingSelectOne;
    _clockDirectionControl.selectedSegment = _fiveHourClockDirection;
    _clockDirectionControl.target = self;
    _clockDirectionControl.action = @selector(selectFiveHourClockDirection:);
    _clockDirectionControl.accessibilityLabel = @"五小时表盘计时方向";
    _clockDirectionControl.toolTip = @"切换表盘与状态栏钟显示剩余时间或已流逝时间";
    [content addSubview:_clockDirectionControl];

    _undoReplanButton.frame = NSMakeRect(50, 36, 106, 27);
    _undoReplanButton.bezelStyle = NSBezelStyleInline;
    _undoReplanButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    _undoReplanButton.hidden = YES;
    [content addSubview:_undoReplanButton];
    NSButton *quit = [NSButton buttonWithTitle:@"退出" target:self action:@selector(quit:)];
    quit.frame = NSMakeRect(242, 6, 44, 27);
    quit.bezelStyle = NSBezelStyleInline;
    quit.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    [content addSubview:quit];

    _planNotice = [self labelWithString:@""
                                  frame:NSMakeRect(14, 62, 272, 34)
                                   font:[NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium]];
    _planNotice.alignment = NSTextAlignmentCenter;
    _planNotice.lineBreakMode = NSLineBreakByWordWrapping;
    _planNotice.maximumNumberOfLines = 2;
    _planNotice.drawsBackground = YES;
    _planNotice.backgroundColor = [NSColor.windowBackgroundColor colorWithAlphaComponent:0.96];
    _planNotice.wantsLayer = YES;
    _planNotice.layer.cornerRadius = 7.0;
    _planNotice.layer.masksToBounds = YES;
    _planNotice.hidden = YES;
    _planNotice.accessibilityRole = NSAccessibilityStaticTextRole;
    [content addSubview:_planNotice];

    _calendarShiftViews = @[
        primaryCard, _chartView, _cycleStartValue, _cycleArrowValue, _cycleEndValue, separator,
        _expiredValue, _periodValue, _fiveHourCountdownValue, _fiveHourDialView, _tierValue, _todayTitle, _todayHelpButton,
        _refreshButton,
        _allocationTitle, _weeklyTitle, _todayValue, _allocationValue, _weeklyValue, _providerControl,
    ];

    CGFloat panelHeight = CLBPanelHeight + (_calendarLayoutVisible ? CLBPlanningExpansion : 0.0);
    _panel = [[CLBKeyPanel alloc]
        initWithContentRect:NSMakeRect(0, 0, CLBPanelWidth, panelHeight)
                  styleMask:NSWindowStyleMaskBorderless
                    backing:NSBackingStoreBuffered
                      defer:NO];
    _panel.contentViewController = controller;
    _panel.opaque = NO;
    _panel.backgroundColor = NSColor.clearColor;
    _panel.hasShadow = NO;
    _panel.level = NSPopUpMenuWindowLevel;
    _panel.hidesOnDeactivate = NO;
    _panel.releasedWhenClosed = NO;
    _panel.becomesKeyOnlyIfNeeded = NO;
    _panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces
        | NSWindowCollectionBehaviorFullScreenAuxiliary;
    [self updatePlanControls];
}

- (void)selectPanelProvider:(NSSegmentedControl *)sender {
    [self switchProviderContext:sender.selectedSegment == 1];
    [_helpPopover close];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)setRefreshButtonSymbol:(NSString *)symbol
                       label:(NSString *)label
                       color:(NSColor *)color {
    _refreshButton.image = [NSImage imageWithSystemSymbolName:symbol
                                      accessibilityDescription:label];
    _refreshButton.contentTintColor = color;
    _refreshButton.toolTip = label;
    _refreshButton.accessibilityLabel = label;
}

- (void)restoreRefreshButton {
    _refreshFeedbackGeneration += 1;
    _manualRefreshRequestGeneration = 0;
    _manualRefreshPending = NO;
    _refreshButton.enabled = YES;
    [self setRefreshButtonSymbol:@"arrow.clockwise"
                           label:@"刷新额度和周期"
                           color:NSColor.secondaryLabelColor];
}

- (void)beginManualRefreshFeedback {
    _manualRefreshPending = YES;
    _manualRefreshGemini = _contextGemini;
    _refreshButton.enabled = NO;
    [self setRefreshButtonSymbol:@"arrow.clockwise"
                           label:@"正在刷新额度和周期"
                           color:NSColor.controlAccentColor];
}

- (void)completeManualRefresh:(BOOL)success requestID:(NSInteger)requestID {
    if (requestID == 0 || requestID != _manualRefreshRequestGeneration) return;
    _manualRefreshRequestGeneration = 0;
    _manualRefreshPending = NO;
    _refreshButton.enabled = NO;
    NSString *label = success ? @"刷新完成" : @"刷新失败，额度数据暂不可用";
    [self setRefreshButtonSymbol:success ? @"checkmark.circle.fill"
                                          : @"exclamationmark.triangle.fill"
                           label:label
                           color:success ? NSColor.systemGreenColor : NSColor.systemRedColor];
    NSAccessibilityPostNotificationWithUserInfo(
        _refreshButton,
        NSAccessibilityAnnouncementRequestedNotification,
        @{NSAccessibilityAnnouncementKey: label,
          NSAccessibilityPriorityKey: @(NSAccessibilityPriorityMedium)}
    );
    NSInteger feedbackGeneration = ++_refreshFeedbackGeneration;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (self && self->_refreshFeedbackGeneration == feedbackGeneration) {
            [self restoreRefreshButton];
        }
    });
}

- (NSMenuItem *)sectionHeaderItemWithTitle:(NSString *)title {
    if (@available(macOS 14.0, *)) {
        return [NSMenuItem sectionHeaderWithTitle:title];
    }
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
    item.enabled = NO;
    return item;
}

- (void)buildContextMenu {
    _contextMenu = [NSMenu new];
    NSMenuItem *refresh = [[NSMenuItem alloc] initWithTitle:@"立即刷新"
                                                     action:@selector(refreshFromMenu:)
                                              keyEquivalent:@"r"];
    refresh.target = self;
    [_contextMenu addItem:refresh];

    _settingsMenu = [NSMenu new];

    // 1. 显示模型
    [_settingsMenu addItem:[self sectionHeaderItemWithTitle:@"显示模型"]];
    _showCodexItem = [[NSMenuItem alloc] initWithTitle:@"显示 Codex"
                                                action:@selector(toggleShowCodex:)
                                         keyEquivalent:@""];
    _showCodexItem.target = self;
    [_settingsMenu addItem:_showCodexItem];

    _showGeminiItem = [[NSMenuItem alloc] initWithTitle:@"显示 Gemini"
                                                 action:@selector(toggleShowGemini:)
                                          keyEquivalent:@""];
    _showGeminiItem.target = self;
    [_settingsMenu addItem:_showGeminiItem];

    _dualSplitItem = [[NSMenuItem alloc] initWithTitle:@"双模型：同屏（双色/中缝）"
                                                action:@selector(selectDualLayout:)
                                         keyEquivalent:@""];
    _dualSplitItem.target = self;
    _dualSplitItem.tag = CLBStatusProviderSplitRing;
    [_settingsMenu addItem:_dualSplitItem];

    _dualRotateItem = [[NSMenuItem alloc] initWithTitle:@"双模型：定时轮转"
                                                 action:@selector(selectDualLayout:)
                                          keyEquivalent:@""];
    _dualRotateItem.target = self;
    _dualRotateItem.tag = CLBStatusProviderRotate;
    [_settingsMenu addItem:_dualRotateItem];

    NSMenuItem *legacyCodex = [[NSMenuItem alloc] initWithTitle:@"仅显示 Codex"
                                                         action:@selector(selectStatusProvider:)
                                                  keyEquivalent:@""];
    legacyCodex.target = self;
    legacyCodex.tag = CLBStatusProviderCodex;
    NSMenuItem *legacyGemini = [[NSMenuItem alloc] initWithTitle:@"仅显示 Gemini"
                                                          action:@selector(selectStatusProvider:)
                                                   keyEquivalent:@""];
    legacyGemini.target = self;
    legacyGemini.tag = CLBStatusProviderGemini;
    _providerMenuItems = @[legacyCodex, _dualRotateItem, _dualSplitItem, legacyGemini];

    // 2. 额度口径（各模型独立）
    [_settingsMenu addItem:NSMenuItem.separatorItem];
    [_settingsMenu addItem:[self sectionHeaderItemWithTitle:@"额度口径"]];

    NSMenuItem *codexQuotaParent = [[NSMenuItem alloc] initWithTitle:@"Codex 显示"
                                                              action:nil
                                                       keyEquivalent:@""];
    NSMenu *codexQuotaMenu = [NSMenu new];
    _dailyStatusItem = [[NSMenuItem alloc] initWithTitle:@"日额度"
                                                   action:@selector(selectStatusQuota:)
                                            keyEquivalent:@""];
    _dailyStatusItem.target = self;
    _dailyStatusItem.tag = CLBStatusQuotaModeDaily;
    [codexQuotaMenu addItem:_dailyStatusItem];

    _fiveHourStatusItem = [[NSMenuItem alloc] initWithTitle:@"5h 额度"
                                                      action:@selector(selectStatusQuota:)
                                               keyEquivalent:@""];
    _fiveHourStatusItem.target = self;
    _fiveHourStatusItem.tag = CLBStatusQuotaModeFiveHour;
    [codexQuotaMenu addItem:_fiveHourStatusItem];
    codexQuotaParent.submenu = codexQuotaMenu;
    [_settingsMenu addItem:codexQuotaParent];

    NSMenuItem *geminiQuotaParent = [[NSMenuItem alloc] initWithTitle:@"Gemini 显示"
                                                               action:nil
                                                        keyEquivalent:@""];
    NSMenu *geminiQuotaMenu = [NSMenu new];
    _geminiDailyStatusItem = [[NSMenuItem alloc] initWithTitle:@"日额度"
                                                        action:@selector(selectGeminiStatusQuota:)
                                                 keyEquivalent:@""];
    _geminiDailyStatusItem.target = self;
    _geminiDailyStatusItem.tag = CLBStatusQuotaModeDaily;
    [geminiQuotaMenu addItem:_geminiDailyStatusItem];

    _geminiFiveHourStatusItem = [[NSMenuItem alloc] initWithTitle:@"5h 额度"
                                                           action:@selector(selectGeminiStatusQuota:)
                                                    keyEquivalent:@""];
    _geminiFiveHourStatusItem.target = self;
    _geminiFiveHourStatusItem.tag = CLBStatusQuotaModeFiveHour;
    [geminiQuotaMenu addItem:_geminiFiveHourStatusItem];
    geminiQuotaParent.submenu = geminiQuotaMenu;
    [_settingsMenu addItem:geminiQuotaParent];

    // 3. 外观与配色
    [_settingsMenu addItem:NSMenuItem.separatorItem];
    [_settingsMenu addItem:[self sectionHeaderItemWithTitle:@"外观与配色"]];

    _batteryDisplayItem = [[NSMenuItem alloc] initWithTitle:@"电池样式"
                                                      action:@selector(selectStatusDisplayMode:)
                                               keyEquivalent:@""];
    _batteryDisplayItem.target = self;
    _batteryDisplayItem.tag = CLBStatusDisplayModeBattery;
    [_settingsMenu addItem:_batteryDisplayItem];

    _ringDisplayItem = [[NSMenuItem alloc] initWithTitle:@"环形样式"
                                                   action:@selector(selectStatusDisplayMode:)
                                            keyEquivalent:@""];
    _ringDisplayItem.target = self;
    _ringDisplayItem.tag = CLBStatusDisplayModeRing;
    [_settingsMenu addItem:_ringDisplayItem];

    [_settingsMenu addItem:NSMenuItem.separatorItem];

    _monochromeItem = [[NSMenuItem alloc] initWithTitle:@"纯白模式"
                                                 action:@selector(selectMonochromeMode:)
                                          keyEquivalent:@""];
    _monochromeItem.target = self;
    _monochromeItem.tag = 1;
    [_settingsMenu addItem:_monochromeItem];

    _colorModeItem = [[NSMenuItem alloc] initWithTitle:@"彩色模式"
                                                action:@selector(selectMonochromeMode:)
                                         keyEquivalent:@""];
    _colorModeItem.target = self;
    _colorModeItem.tag = 0;
    [_settingsMenu addItem:_colorModeItem];

    NSArray *names = @[@"青绿", @"翠绿", @"天蓝", @"靛蓝", @"紫色", @"橙色", @"粉红", @"跟随系统"];
    NSArray *orders = @[@[@0, @1, @2, @3, @4, @5, @6, @7], @[@2, @3, @4, @0, @1, @5, @6, @7]];
    NSArray *keys = @[CLBCodexColorDefaultsKey, CLBGeminiColorDefaultsKey];
    for (NSInteger provider = 0; provider < 2; provider++) {
        NSMenuItem *parent = [[NSMenuItem alloc] initWithTitle:provider == 0 ? @"Codex 色调" : @"Gemini 色调"
            action:nil keyEquivalent:@""];
        NSMenu *submenu = [NSMenu new];
        for (NSNumber *choice in orders[provider]) {
            NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:names[choice.integerValue]
                action:@selector(selectAgentColor:) keyEquivalent:@""];
            item.target = self;
            item.tag = choice.integerValue;
            item.representedObject = keys[provider];
            item.image = CLBAgentColorSwatchImage(choice.integerValue);
            [submenu addItem:item];
        }
        parent.submenu = submenu;
        [_settingsMenu addItem:parent];
        if (provider == 0) _codexColorMenu = submenu; else _geminiColorMenu = submenu;
    }

    NSMenuItem *settingsItem = [[NSMenuItem alloc] initWithTitle:@"设置"
                                                           action:nil
                                                    keyEquivalent:@""];
    settingsItem.submenu = _settingsMenu;
    [_contextMenu addItem:settingsItem];

    [_contextMenu addItem:NSMenuItem.separatorItem];

    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"退出划粥"
                                                  action:@selector(quit:)
                                           keyEquivalent:@"q"];
    quit.target = self;
    [_contextMenu addItem:quit];
    [self updatePlanControls];
    [self updateStatusMenu];
    [self updateStatusDisplayMenu];
    [self updateProviderMenu];
    [self updateAgentColorMenus];
}

- (void)updateMonochromeMenu {
    BOOL mono = [self.preferences boolForKey:CLBStatusMonochromeDefaultsKey];
    _monochromeItem.state = mono ? NSControlStateValueOn : NSControlStateValueOff;
    _colorModeItem.state = mono ? NSControlStateValueOff : NSControlStateValueOn;
}

- (void)toggleMonochrome:(id)sender {
    (void)sender;
    BOOL enabled = ![self.preferences boolForKey:CLBStatusMonochromeDefaultsKey];
    [self.preferences setBool:enabled forKey:CLBStatusMonochromeDefaultsKey];
    [self updateMonochromeMenu];
    [self updateProviderStatus];
}

- (void)selectMonochromeMode:(NSMenuItem *)sender {
    BOOL enabled = sender.tag == 1;
    [self.preferences setBool:enabled forKey:CLBStatusMonochromeDefaultsKey];
    [self updateMonochromeMenu];
    [self updateProviderStatus];
}

- (void)updateAgentColorMenus {
    [self updateMonochromeMenu];
    NSArray *menus = @[_codexColorMenu, _geminiColorMenu];
    NSArray *keys = @[CLBCodexColorDefaultsKey, CLBGeminiColorDefaultsKey];
    for (NSInteger provider = 0; provider < 2; provider++) {
        NSInteger selected = [self.preferences objectForKey:keys[provider]]
            ? [self.preferences integerForKey:keys[provider]] : (provider == 0 ? 0 : 2);
        if (selected < 0 || selected > 7) selected = provider == 0 ? 0 : 2;
        for (NSMenuItem *item in [menus[provider] itemArray]) {
            item.state = item.tag == selected ? NSControlStateValueOn : NSControlStateValueOff;
            item.image = CLBAgentColorSwatchImage(item.tag);
        }
        NSMenuItem *parentItem = [_settingsMenu itemWithTitle:provider == 0 ? @"Codex 色调" : @"Gemini 色调"];
        parentItem.image = CLBAgentColorSwatchImage(selected);
    }
}

- (void)selectAgentColor:(NSMenuItem *)sender {
    NSString *key = sender.representedObject;
    if ((![key isEqualToString:CLBCodexColorDefaultsKey] && ![key isEqualToString:CLBGeminiColorDefaultsKey])
        || sender.tag < 0 || sender.tag > 7) return;
    [self.preferences setInteger:sender.tag forKey:key];
    [self.preferences setBool:NO forKey:CLBStatusMonochromeDefaultsKey];
    [self updateAgentColorMenus];
    [self updateProviderStatus];
}

- (void)updateProviderMenu {
    BOOL showCodex = _statusProviderMode != CLBStatusProviderGemini;
    BOOL showGemini = _statusProviderMode != CLBStatusProviderCodex;
    BOOL isDual = !CLBProviderModeIsSingle(_statusProviderMode);
    _showCodexItem.state = showCodex ? NSControlStateValueOn : NSControlStateValueOff;
    _showGeminiItem.state = showGemini ? NSControlStateValueOn : NSControlStateValueOff;
    _dualSplitItem.state = (isDual && _statusProviderMode == CLBStatusProviderSplitRing)
        ? NSControlStateValueOn : NSControlStateValueOff;
    _dualRotateItem.state = (isDual && _statusProviderMode == CLBStatusProviderRotate)
        ? NSControlStateValueOn : NSControlStateValueOff;
    for (NSMenuItem *item in _providerMenuItems)
        item.state = item.tag == _statusProviderMode ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)applyProviderMode:(CLBStatusProviderMode)mode {
    _statusProviderMode = mode;
    if (mode == CLBStatusProviderRotate || mode == CLBStatusProviderSplitRing) {
        _dualLayoutMode = mode;
        [self.preferences setInteger:_dualLayoutMode forKey:CLBDualLayoutModeDefaultsKey];
    }
    _statusShowsGemini = (mode == CLBStatusProviderGemini);
    [self.preferences setInteger:_statusProviderMode forKey:CLBStatusProviderModeDefaultsKey];
    [self updateProviderMenu];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)toggleShowCodex:(id)sender {
    (void)sender;
    BOOL showCodex = _statusProviderMode != CLBStatusProviderGemini;
    BOOL showGemini = _statusProviderMode != CLBStatusProviderCodex;
    if (showCodex && !showGemini) return; // 至少保留一个模型
    if (showCodex) {
        [self applyProviderMode:CLBStatusProviderGemini];
    } else {
        [self applyProviderMode:_dualLayoutMode];
    }
}

- (void)toggleShowGemini:(id)sender {
    (void)sender;
    BOOL showCodex = _statusProviderMode != CLBStatusProviderGemini;
    BOOL showGemini = _statusProviderMode != CLBStatusProviderCodex;
    if (showGemini && !showCodex) return; // 至少保留一个模型
    if (showGemini) {
        [self applyProviderMode:CLBStatusProviderCodex];
    } else {
        [self applyProviderMode:_dualLayoutMode];
    }
}

- (void)selectDualLayout:(NSMenuItem *)sender {
    CLBStatusProviderMode layout = sender.tag == CLBStatusProviderRotate
        ? CLBStatusProviderRotate : CLBStatusProviderSplitRing;
    [self applyProviderMode:layout];
}

- (void)selectStatusProvider:(NSMenuItem *)sender {
    if (sender.tag < CLBStatusProviderCodex || sender.tag > CLBStatusProviderGemini) return;
    [self applyProviderMode:sender.tag];
}

- (void)updateStatusMenu {
    _dailyStatusItem.state = _statusQuotaMode == CLBStatusQuotaModeDaily
        ? NSControlStateValueOn : NSControlStateValueOff;
    _fiveHourStatusItem.state = _statusQuotaMode == CLBStatusQuotaModeFiveHour
        ? NSControlStateValueOn : NSControlStateValueOff;
    _geminiDailyStatusItem.state = _geminiStatusQuotaMode == CLBStatusQuotaModeDaily
        ? NSControlStateValueOn : NSControlStateValueOff;
    _geminiFiveHourStatusItem.state = _geminiStatusQuotaMode == CLBStatusQuotaModeFiveHour
        ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)selectGeminiStatusQuota:(NSMenuItem *)sender {
    _geminiStatusQuotaMode = sender.tag == CLBStatusQuotaModeFiveHour
        ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
    [self.preferences setInteger:_geminiStatusQuotaMode forKey:CLBGeminiStatusQuotaModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusMenu];
    if (_hasCachedQuota) {
        [self updateStatus];
    } else {
        [self showUnavailableStatus];
    }
}

- (void)selectStatusQuota:(NSMenuItem *)sender {
    _statusQuotaMode = sender.tag == CLBStatusQuotaModeFiveHour
        ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
    [self.preferences setInteger:_statusQuotaMode forKey:CLBStatusQuotaModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusMenu];
    if (_hasCachedQuota) {
        [self updateStatus];
    } else {
        [self showUnavailableStatus];
    }
}

- (void)updateStatusDisplayMenu {
    _batteryDisplayItem.state = _statusDisplayMode == CLBStatusDisplayModeBattery
        ? NSControlStateValueOn : NSControlStateValueOff;
    _ringDisplayItem.state = _statusDisplayMode == CLBStatusDisplayModeRing
        ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)selectStatusDisplayMode:(NSMenuItem *)sender {
    _statusDisplayMode = sender.tag == CLBStatusDisplayModeRing
        ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery;
    [self.preferences setInteger:_statusDisplayMode forKey:CLBStatusDisplayModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusDisplayMenu];
    _statusContent.displayMode = _statusDisplayMode;
    _statusItem.length = _statusContent.requiredWidth;
    [_statusContent setNeedsDisplay:YES];
    if (_hasCachedQuota) [self updateAccessibility];
    [self updateProviderStatus];
}

- (void)selectFiveHourClockDirection:(NSSegmentedControl *)sender {
    _fiveHourClockDirection = sender.selectedSegment == 1
        ? CLBFiveHourClockDirectionCountUp : CLBFiveHourClockDirectionCountdown;
    _clockDirectionControl.selectedSegment = _fiveHourClockDirection;
    [self.preferences setInteger:_fiveHourClockDirection
                          forKey:CLBFiveHourClockDirectionDefaultsKey];
    [self.preferences synchronize];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)layoutWorkdayCalendar {
    if (!_workdayCalendar) return;
    BOOL visible = YES;
    if (_calendarLayoutVisible != visible) {
        CGFloat delta = visible ? CLBPlanningExpansion : -CLBPlanningExpansion;
        for (NSView *view in _calendarShiftViews) {
            NSRect frame = view.frame;
            frame.origin.y += delta;
            view.frame = frame;
        }
        if (_panel) {
            CGFloat top = NSMaxY(_panel.frame);
            [_panel setContentSize:NSMakeSize(
                CLBPanelWidth, CLBPanelHeight + (visible ? CLBPlanningExpansion : 0.0)
            )];
            if (_panel.visible) {
                NSRect frame = _panel.frame;
                frame.origin.y = top - NSHeight(frame);
                [_panel setFrame:frame display:YES];
            }
        }
        _calendarLayoutVisible = visible;
    }
    _workdayCalendar.hidden = NO;
}

- (void)updateWorkdayCalendar {
    [self layoutWorkdayCalendar];
    NSUInteger mask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    NSDateFormatter *weekdayFormatter = [NSDateFormatter new];
    weekdayFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"zh_CN"];
    weekdayFormatter.timeZone = NSTimeZone.localTimeZone;
    weekdayFormatter.dateFormat = @"EEE";
    NSDateFormatter *dateFormatter = [NSDateFormatter new];
    dateFormatter.locale = weekdayFormatter.locale;
    dateFormatter.timeZone = weekdayFormatter.timeZone;
    dateFormatter.dateFormat = @"M/d";
    for (NSInteger index = 0; index < 7; index++) {
        CLBWorkdayButton *button = (CLBWorkdayButton *)_workdayButtons[index];
        if (!_hasCachedQuota || _cachedCycleStart <= 0.0) {
            button.weekdayText = [NSString stringWithFormat:@"第%ld", (long)index + 1];
            button.dateText = @"—";
            button.state = CLBWorkdayIsSelected(mask, index)
                ? NSControlStateValueOn : NSControlStateValueOff;
            button.accessibilityLabel = [NSString stringWithFormat:
                @"周期第%ld天，日期等待额度快照，草稿中%@",
                (long)index + 1,
                CLBWorkdayIsSelected(mask, index) ? @"已选工作日" : @"非工作日"];
            [button setNeedsDisplay:YES];
            continue;
        }
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:_cachedCycleStart + index * 86400.0];
        NSString *weekday = [weekdayFormatter stringFromDate:date];
        NSString *dateText = [dateFormatter stringFromDate:date];
        BOOL selected = CLBWorkdayIsSelected(mask, index);
        BOOL current = index + 1 == _cachedLocalTodayOrdinal;
        BOOL officialCurrent = index + 1 == _cachedCurrentPeriod;
        button.weekdayText = weekday;
        button.dateText = dateText;
        button.state = selected ? NSControlStateValueOn : NSControlStateValueOff;
        button.currentDay = current;
        NSString *localTodayText = current
            ? [NSString stringWithFormat:@"，今天，%@，%@", weekday, dateText]
            : @"";
        NSString *officialText = officialCurrent ? @"，官方当前段" : @"";
        button.accessibilityLabel = [NSString stringWithFormat:
            @"周期第%ld天，%@，%@，草稿中%@%@%@",
            (long)index + 1, weekday, dateText,
            selected ? @"已选工作日" : @"非工作日",
            localTodayText, officialText];
        button.accessibilityValue = selected ? @"已选择" : @"未选择";
        button.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.workday.%ld",
                                           (long)index + 1];
        [button setNeedsDisplay:YES];
    }
    _workdayCalendar.accessibilityLabel = [NSString stringWithFormat:
        @"工作日期草稿选择，已选%ld天，共7天；蓝框为本地今天，官方当前段为第%ld段",
        (long)CLBWorkdayCount(mask), (long)_cachedCurrentPeriod];
}

- (void)updateChartAccessibilityForPlan:(CLBQuotaPlan)plan preview:(BOOL)preview {
    _chartView.accessibilityLabel = [NSString stringWithFormat:
        @"%@%@档。官方周期第%ld段，保留区%@%%，7个官方日槽中选择%ld个工作日；保留已用%@%%，危险超出%@%%",
        preview ? @"未确认规划预览。" : @"",
        CLBTierName(plan.tier),
        (long)plan.currentPeriod,
        CLBDisplayNumber(plan.allocation.reserve),
        (long)plan.allocation.segmentCount,
        CLBDisplayNumber(plan.reserveUsed),
        CLBDisplayNumber(plan.dangerUsed)];
}

- (void)updatePrimaryMetricForPlan:(CLBQuotaPlan)plan {
    BOOL usesDailyTerms = plan.allocation.segmentCount == 7;
    NSString *title = usesDailyTerms ? @"今日剩余" : @"当前段剩余";
    _todayTitle.stringValue = title;
    _todayValue.stringValue = CLBPercentString(plan.signedDailyPercent);
    _todayValue.accessibilityLabel = isfinite(plan.signedDailyPercent)
        ? [NSString stringWithFormat:@"%@%@%%", title,
             CLBSignedDisplayNumber(plan.signedDailyPercent)]
        : [NSString stringWithFormat:@"%@无设定额度，显示破折号", title];
    [self fitPrimaryMetricText];
    CGFloat titleWidth = ceil([title sizeWithAttributes:@{
        NSFontAttributeName: _todayTitle.font
    }].width);
    _todayHelpButton.frame = NSMakeRect(MIN(88.0, 14.0 + titleWidth + 3.0),
                                       254 + (_calendarLayoutVisible ? CLBPlanningExpansion : 0.0),
                                       14, 14);
}

- (void)fitPrimaryMetricText {
    CGFloat pointSize = 30.0;
    CGFloat availableWidth = NSWidth(_todayValue.bounds);
    while (pointSize > 16.0) {
        NSFont *font = [NSFont monospacedDigitSystemFontOfSize:pointSize
                                                       weight:NSFontWeightSemibold];
        CGFloat width = ceil([_todayValue.stringValue sizeWithAttributes:@{
            NSFontAttributeName: font
        }].width);
        if (width <= availableWidth) break;
        pointSize -= 0.5;
    }
    _todayValue.font = [NSFont monospacedDigitSystemFontOfSize:pointSize
                                                       weight:NSFontWeightSemibold];
}

- (void)updatePlanControls {
    NSUInteger draftMask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    NSInteger draftCount = CLBWorkdayCount(CLBSanitizeWorkdayMask(draftMask));
    NSInteger draftReserve = _hasPlanningDraft
        ? CLBValidReservePercentForMask(_reserveDraft, draftMask)
        : _reservePreference;
    BOOL dirty = draftMask != _workdayMask || draftReserve != _reservePreference;
    _planningStatus.stringValue = dirty ? @"规划草稿尚未确认" : @"";
    _planningStatus.accessibilityLabel = _planningStatus.stringValue;
    _cancelPlanningButton.hidden = !dirty;
    _cancelPlanningButton.enabled = dirty;
    _confirmPlanningButton.enabled = dirty;
    _confirmPlanningButton.frame = dirty
        ? NSMakeRect(154, 103, 132, 28)
        : NSMakeRect(14, 103, 272, 28);
    NSInteger maximumReserve = CLBMaximumReservePercentForMask(draftMask);
    _reserveSlider.minValue = 0.0;
    _reserveSlider.maxValue = maximumReserve;
    _reserveSlider.integerValue = draftReserve;
    _reserveSlider.accessibilityHelp = [NSString stringWithFormat:
        @"可选择0到%ld的整数百分比", (long)maximumReserve];
    _reserveSlider.accessibilityValue = [NSString stringWithFormat:@"%ld%%", (long)draftReserve];
    _reserveDraftValue.stringValue = [NSString stringWithFormat:@"%ld%%", (long)draftReserve];
    _reserveDraftValue.accessibilityLabel = [NSString stringWithFormat:
        @"保留额度草稿%ld%%", (long)draftReserve];
    if (_hasCachedQuota) {
        CLBAllocation previewAllocation = dirty
            ? CLBDefaultAllocationForMask(draftCount, draftReserve, draftMask)
            : _allocation;
        CLBQuotaPlan previewPlan = CLBMakePlan(
            _cachedUsedPercent, _cachedCurrentPeriod, previewAllocation
        );
        _chartView.plan = previewPlan;
        [_chartView setNeedsDisplay:YES];
        [self updateChartAccessibilityForPlan:previewPlan preview:dirty];
        [self updatePrimaryMetricForPlan:previewPlan];
        _todayValue.textColor = CLBStatusTodayColor(previewPlan);
        _tierValue.stringValue = CLBTierName(previewPlan.tier);
        _tierValue.textColor = CLBColorForTier(previewPlan.tier);
    }
    [self updateWorkdayCalendar];
}

- (void)beginPlanningDraftIfNeeded {
    if (_hasPlanningDraft) return;
    _workdayDraftMask = _workdayMask;
    _reserveDraft = _reservePreference;
    _planningDraftOfficialIdentity = _cachedCycleIdentity;
    _hasPlanningDraft = YES;
}

- (void)changeReserveDraft:(NSSlider *)sender {
    [self beginPlanningDraftIfNeeded];
    _reserveDraft = CLBValidReservePercentForMask(lround(sender.doubleValue), _workdayDraftMask);
    [self updatePlanControls];
    [_panel makeFirstResponder:sender];
}

- (void)changeWorkday:(NSButton *)sender {
    NSUInteger bit = 1UL << (sender.tag - 1);
    NSUInteger mask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    if ((mask & bit) && CLBWorkdayCount(mask) == 1) {
        [_panel makeFirstResponder:sender];
        [self showPlanNotice:@"至少保留 1 个工作日"];
        return;
    }
    [self beginPlanningDraftIfNeeded];
    _workdayDraftMask = mask ^ bit;
    NSInteger clampedReserve = CLBValidReservePercentForMask(_reserveDraft, _workdayDraftMask);
    if (clampedReserve != _reserveDraft) {
        _reserveDraft = clampedReserve;
        [self showPlanNotice:[NSString stringWithFormat:
            @"保留额度草稿已调整至 %ld%%", (long)_reserveDraft]];
    }
    [self updatePlanControls];
    [_panel makeFirstResponder:sender];
}

- (void)confirmPlanningDraft:(id)sender {
    (void)sender;
    if (!_hasPlanningDraft) return;
    if (_planningDraftOfficialIdentity.length > 0
        && ![_planningDraftOfficialIdentity isEqualToString:_cachedCycleIdentity]) {
        _hasPlanningDraft = NO;
        _planningDraftOfficialIdentity = nil;
        [self updatePlanControls];
        [self showPlanNotice:@"官方周期已更新，请重新调整规划"];
        return;
    }
    NSUInteger nextMask = CLBSanitizeWorkdayMask(_workdayDraftMask);
    NSInteger nextReserve = CLBValidReservePercentForMask(_reserveDraft, nextMask);
    BOOL changed = nextMask != _workdayMask || nextReserve != _reservePreference;
    _hasPlanningDraft = NO;
    _planningDraftOfficialIdentity = nil;
    if (changed) {
        _planNoticeGeneration += 1;
        _planNotice.hidden = YES;
        _planNotice.stringValue = @"";
        _planNotice.accessibilityLabel = @"";
        [self requestPlanPreferencesForReserve:nextReserve workdayMask:nextMask];
    }
    else [self updatePlanControls];
    [_panel makeFirstResponder:_confirmPlanningButton];
}

- (void)cancelPlanningDraft:(id)sender {
    (void)sender;
    if (!_hasPlanningDraft) return;
    _hasPlanningDraft = NO;
    _workdayDraftMask = _workdayMask;
    _reserveDraft = _reservePreference;
    _planningDraftOfficialIdentity = nil;
    _planNoticeGeneration += 1;
    _planNotice.hidden = YES;
    _planNotice.stringValue = @"";
    _planNotice.accessibilityLabel = @"";
    [self updatePlanControls];
    [_panel makeFirstResponder:_reserveSlider];
}

- (void)requestPlanPreferencesForReserve:(NSInteger)requestedReserve
                              workdayMask:(NSUInteger)requestedMask {
    NSUInteger nextMask = CLBSanitizeWorkdayMask(requestedMask);
    NSInteger nextCount = CLBWorkdayCount(nextMask);
    NSInteger nextReserve = CLBValidReservePercentForMask(requestedReserve, nextMask);
    BOOL reserveWasClamped = nextReserve != requestedReserve;
    if (nextCount == _segmentCount && nextReserve == _reservePreference
        && nextMask == _workdayMask && !reserveWasClamped) {
        [self updatePlanControls];
        return;
    }

    _segmentCount = nextCount;
    _reservePreference = nextReserve;
    _workdayMask = nextMask;
    _hasPlanningDraft = NO;
    _planningDraftOfficialIdentity = nil;
    NSUserDefaults *defaults = self.planPreferences;
    CLBPersistSchedulePolicy(defaults, _workdayMask);
    [defaults setInteger:_reservePreference forKey:CLBReservePercentDefaultsKey];
    if (_hasCachedQuota) {
        CLBPlanState state;
        state.initial = CLBDefaultAllocationForMask(
            _segmentCount, _reservePreference, _workdayMask
        );
        state.active = state.initial;
        CLBPersistPlanState(defaults, state, _cachedCycleIdentity, _reservePreference);
        _initialAllocation = state.initial;
        _allocation = state.active;
        _cachedCurrentPeriod = CLBCurrentPeriodForCycle(
            NSDate.date.timeIntervalSince1970,
            _cachedResetAt,
            _cachedWindowMinutes
        );
        [self updateStatus];
    } else {
        _initialAllocation = CLBDefaultAllocationForMask(
            _segmentCount, _reservePreference, _workdayMask
        );
        _allocation = _initialAllocation;
        _statusContent.segmentCount = _segmentCount;
        _statusItem.length = _statusContent.requiredWidth;
        [_statusContent setNeedsDisplay:YES];
    }
    [self updatePlanControls];
    if (reserveWasClamped) {
        [self showPlanNotice:[NSString stringWithFormat:
            @"保留额度超出当前上限，已调整至 %ld%%", (long)nextReserve]];
    }
}

- (void)showPlanNotice:(NSString *)notice {
    _planNoticeGeneration += 1;
    NSInteger generation = _planNoticeGeneration;
    _planNotice.stringValue = notice;
    _planNotice.accessibilityLabel = notice;
    _planNotice.hidden = NO;
    NSAccessibilityPostNotificationWithUserInfo(
        _planNotice,
        NSAccessibilityAnnouncementRequestedNotification,
        @{NSAccessibilityAnnouncementKey: notice,
          NSAccessibilityPriorityKey: @(NSAccessibilityPriorityMedium)}
    );
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (self->_planNoticeGeneration == generation) self->_planNotice.hidden = YES;
    });
}

- (void)removePanelEventMonitors {
    if (_localClickMonitor) [NSEvent removeMonitor:_localClickMonitor];
    if (_globalClickMonitor) [NSEvent removeMonitor:_globalClickMonitor];
    _localClickMonitor = nil;
    _globalClickMonitor = nil;
}

- (void)closePanel {
    [_helpPopover close];
    [_settingsMenu cancelTracking];
    _settingsMenuOpen = NO;
    [self restoreRefreshButton];
    [_panel orderOut:nil];
    [self removePanelEventMonitors];
}

- (void)showSettingsMenu:(id)sender {
    if (!_settingsMenu || ![sender isKindOfClass:NSButton.class]) return;
    NSButton *button = (NSButton *)sender;
    _settingsMenuOpen = YES;
    [_settingsMenu popUpMenuPositioningItem:nil
                                atLocation:NSMakePoint(0.0, NSHeight(button.bounds))
                                    inView:button];
    _settingsMenuOpen = NO;
}

- (void)toggleBalanceHelp:(id)sender {
    (void)sender;
    if (_helpPopover.shown) {
        [_helpPopover close];
        return;
    }
    if (!_hasCachedQuota) return;
    NSString *description = CLBBalanceHelpText(
        CLBMakePlan(_cachedUsedPercent, _cachedCurrentPeriod, _allocation)
    );
    if (!description) return;

    if (!_helpPopover) {
        NSViewController *controller = [NSViewController new];
        NSView *content = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 266, 70)];
        _helpText = [NSTextField wrappingLabelWithString:@""];
        _helpText.frame = NSMakeRect(12, 10, 226, 50);
        _helpText.font = [NSFont systemFontOfSize:12.0];
        _helpText.maximumNumberOfLines = 3;
        [content addSubview:_helpText];
        _helpCloseButton = [NSButton buttonWithTitle:@"×" target:self action:@selector(closeBalanceHelp:)];
        _helpCloseButton.frame = NSMakeRect(240, 46, 18, 18);
        _helpCloseButton.bordered = NO;
        _helpCloseButton.toolTip = @"关闭解释";
        [content addSubview:_helpCloseButton];
        controller.view = content;
        controller.preferredContentSize = NSMakeSize(266, 70);
        _helpPopover = [NSPopover new];
        _helpPopover.behavior = NSPopoverBehaviorTransient;
        _helpPopover.delegate = self;
        _helpPopover.contentViewController = controller;
    }
    _helpText.stringValue = description;
    _helpText.accessibilityLabel = description;
    _helpCloseButton.accessibilityLabel = _segmentCount == 7
        ? @"关闭今日剩余解释"
        : @"关闭当前段剩余解释";
    _todayHelpButton.accessibilityHelp = description;
    _todayHelpButton.accessibilityExpanded = YES;
    [_helpPopover showRelativeToRect:_todayHelpButton.bounds
                              ofView:_todayHelpButton
                       preferredEdge:NSRectEdgeMaxY];
}

- (void)closeBalanceHelp:(id)sender {
    (void)sender;
    [_helpPopover close];
}

- (void)popoverDidClose:(NSNotification *)notification {
    if (notification.object == _helpPopover) _todayHelpButton.accessibilityExpanded = NO;
}

- (void)showPanel {
    [self fitPrimaryMetricText];
    NSStatusBarButton *button = _statusItem.button;
    NSRect buttonRect = [button convertRect:button.bounds toView:nil];
    buttonRect = [button.window convertRectToScreen:buttonRect];
    NSScreen *screen = button.window.screen ?: NSScreen.mainScreen;
    CGFloat x = round(NSMidX(buttonRect) - CLBPanelWidth / 2.0);
    x = MIN(NSMaxX(screen.frame) - CLBPanelWidth - 1.0, MAX(NSMinX(screen.frame) + 1.0, x));
    CGFloat y = NSMaxY(screen.visibleFrame) - NSHeight(_panel.frame) - 1.0;
    [_panel setFrameOrigin:NSMakePoint(x, y)];
    [NSApp activateIgnoringOtherApps:YES];
    [_panel makeKeyAndOrderFront:nil];

    __weak typeof(self) weakSelf = self;
    _localClickMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:
        NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskKeyDown
        handler:^NSEvent *(NSEvent *event) {
            typeof(self) self = weakSelf;
            if (self && event.type == NSEventTypeKeyDown
                && (event.keyCode == 123 || event.keyCode == 124)) {
                NSUInteger index = [self->_workdayButtons indexOfObjectIdenticalTo:
                    (id)self->_panel.firstResponder];
                if (index != NSNotFound) {
                    NSInteger offset = event.keyCode == 123 ? -1 : 1;
                    NSUInteger next = (index + 7 + offset) % 7;
                    [self->_panel makeFirstResponder:self->_workdayButtons[next]];
                    return nil;
                }
            }
            if (self && self->_panel.visible
                && !self->_settingsMenuOpen
                && event.window != self->_panel
                && event.window != self->_statusItem.button.window) {
                [self closePanel];
            }
            return event;
        }];
    _globalClickMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:
        NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown
        handler:^(NSEvent *event) {
            (void)event;
            [weakSelf closePanel];
        }];
}

- (void)handleStatusItem:(id)sender {
    (void)sender;
    NSEvent *event = NSApp.currentEvent;
    if (event.type == NSEventTypeRightMouseUp) {
        [self closePanel];
        NSStatusBarButton *button = _statusItem.button;
        [_contextMenu popUpMenuPositioningItem:nil
                                    atLocation:NSMakePoint(0.0, NSMinY(button.bounds))
                                        inView:button];
        return;
    }

    if (_panel.visible) {
        [self closePanel];
        return;
    }
    [self refreshQuota];
    [self showPanel];
}

- (void)undoReplan:(id)sender {
    (void)sender;
    CLBPlanState currentState = {.initial = _initialAllocation, .active = _allocation};
    if (!_hasCachedQuota || !CLBCanUndoPlanState(currentState, _cachedExpired)) return;
    CLBPlanState state = CLBUndoPlanState(
        currentState
    );
    _allocation = state.active;
    CLBPersistPlanState(self.planPreferences,
                        (CLBPlanState){.initial = _initialAllocation, .active = _allocation},
                        _cachedCycleIdentity,
                        _reservePreference);
    [self updateStatus];
}

- (void)refreshFromMenu:(id)sender {
    if (sender == _refreshButton) {
        if (!_refreshButton.enabled || _manualRefreshPending) return;
        [self beginManualRefreshFeedback];
    }
    [self refreshQuota];
}

- (void)quit:(id)sender {
    (void)sender;
    [NSApp terminate:nil];
}

- (void)refreshQuota {
    [self refreshGeminiQuota];
    BOOL manual = _manualRefreshPending;
    _manualRefreshPending = NO;
    NSInteger requestID = ++_refreshRequestGeneration;
    if (manual) _manualRefreshRequestGeneration = requestID;
    dispatch_async(_readerQueue, ^{
        NSTimeInterval refreshNow = NSDate.date.timeIntervalSince1970;
        NSError *error = nil;
        CLBQuotaSnapshot *snapshot = CLBReadLatestWeeklyQuota(nil, &error);
        BOOL success = snapshot
            && isfinite(snapshot.usedPercent)
            && snapshot.usedPercent >= 0.0
            && snapshot.usedPercent <= 100.0
            && isfinite(snapshot.cycleStart)
            && isfinite(snapshot.resetAt)
            && snapshot.windowMinutes > 0
            && snapshot.cycleIdentity.length > 0
            && isfinite(snapshot.snapshotTimestamp);
        NSInteger refreshOrdinal = success
            ? CLBCurrentPeriodForCycle(refreshNow, snapshot.resetAt, snapshot.windowMinutes)
            : 0;
        success = success && refreshOrdinal >= 1 && refreshOrdinal <= 7;

        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL restoreGemini = self->_contextGemini;
            [self switchProviderContext:NO];
            @try {
            if (!CLBRefreshRequestIsCurrent(requestID, self->_lastAppliedRefreshRequestID)) {
                if (manual && !self->_manualRefreshGemini) [self completeManualRefresh:NO requestID:requestID];
                return;
            }
            self->_lastAppliedRefreshRequestID = requestID;
            if (!success) {
                self->_cachedFromAccountAPI = NO;
                self->_cachedReadError = error.localizedDescription;
                if (manual && !self->_manualRefreshGemini) [self completeManualRefresh:NO requestID:requestID];
                if (!self->_hasCachedQuota) {
                    [self showUnavailableStatus];
                } else {
                    self->_cachedExpired = refreshNow >= self->_cachedResetAt;
                    [self updateStatusAtNow:refreshNow];
                }
                return;
            }
            if (!CLBSnapshotOrderAllows(self->_hasCachedQuota,
                                        self->_cachedSnapshotTimestamp,
                                        snapshot.snapshotTimestamp)) {
                self->_cachedFromAccountAPI = NO;
                self->_cachedReadError = error.localizedDescription;
                if (manual && !self->_manualRefreshGemini) [self completeManualRefresh:NO requestID:requestID];
                if (self->_hasCachedQuota) {
                    self->_cachedExpired = refreshNow >= self->_cachedResetAt;
                    [self updateStatusAtNow:refreshNow];
                }
                return;
            }
            CLBPlanState planState = CLBLoadPlanStateForCycle(
                self.planPreferences,
                snapshot.cycleIdentity,
                self->_segmentCount,
                self->_reservePreference,
                self->_workdayMask,
                NULL
            );
            self->_initialAllocation = planState.initial;
            self->_allocation = planState.active;
            if (![self->_cachedCycleIdentity isEqualToString:snapshot.cycleIdentity]) {
                self->_hasPlanningDraft = NO;
                self->_planningDraftOfficialIdentity = nil;
            }
            self->_hasCachedQuota = YES;
            self->_cachedFromAccountAPI = snapshot.fromAccountAPI;
            self->_cachedReadError = error.localizedDescription;
            self->_cachedExpired = refreshNow >= snapshot.resetAt;
            self->_cachedUsedPercent = snapshot.usedPercent;
            self->_hasCachedFiveHourQuota = snapshot.hasFiveHourWindow
                && isfinite(snapshot.fiveHourRemainingPercent)
                && isfinite(snapshot.fiveHourResetAt);
            self->_cachedFiveHourRemainingPercent = self->_hasCachedFiveHourQuota
                ? snapshot.fiveHourRemainingPercent : 0.0;
            self->_cachedFiveHourResetAt = self->_hasCachedFiveHourQuota
                ? snapshot.fiveHourResetAt : 0.0;
            self->_cachedCycleStart = snapshot.cycleStart;
            self->_cachedResetAt = snapshot.resetAt;
            self->_cachedSnapshotTimestamp = snapshot.snapshotTimestamp;
            self->_cachedWindowMinutes = snapshot.windowMinutes;
            self->_cachedCycleIdentity = snapshot.cycleIdentity;
            self->_cachedCurrentPeriod = refreshOrdinal;
            self->_refreshGeneration += 1;
            self->_statusItem.button.accessibilityIdentifier = [NSString stringWithFormat:
                @"Huazhou.status.refresh.%ld", (long)self->_refreshGeneration];
            [self updateStatusAtNow:refreshNow];
            if (manual && !self->_manualRefreshGemini)
                [self completeManualRefresh:snapshot.fromAccountAPI requestID:requestID];
            } @finally {
                if (restoreGemini) {
                    [self switchProviderContext:YES];
                    if (self->_hasCachedQuota) [self updateStatus];
                    else [self showUnavailableStatus];
                }
            }
        });
    });
}

- (void)refreshGeminiQuota {
    if (_geminiRefreshInFlight) return;
    _geminiRefreshInFlight = YES;
    dispatch_async(_geminiReaderQueue, ^{
        NSError *error = nil;
        CLBQuotaSnapshot *snapshot = CLBReadLatestGeminiQuota(&error);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_geminiRefreshInFlight = NO;
            [self applyGeminiSnapshot:snapshot error:error];
            if (self->_manualRefreshGemini && self->_manualRefreshRequestGeneration != 0)
                [self completeManualRefresh:snapshot != nil requestID:self->_manualRefreshRequestGeneration];
        });
    });
}

- (void)applyGeminiSnapshot:(CLBQuotaSnapshot *)snapshot error:(NSError *)error {
    BOOL restoreCodex = !_contextGemini;
    [self switchProviderContext:YES];
    if (snapshot) {
        if (![_cachedCycleIdentity isEqualToString:snapshot.cycleIdentity]) {
            _hasPlanningDraft = NO;
            _planningDraftOfficialIdentity = nil;
        }
        CLBPlanState plan = CLBLoadPlanStateForCycle(self.planPreferences,
            snapshot.cycleIdentity, _segmentCount, _reservePreference, _workdayMask, NULL);
        _initialAllocation = plan.initial;
        _allocation = plan.active;
        _hasCachedQuota = YES;
        _cachedUsedPercent = snapshot.usedPercent;
        _cachedCycleIdentity = snapshot.cycleIdentity;
        _cachedCycleStart = snapshot.cycleStart;
        _cachedResetAt = snapshot.resetAt;
        _cachedWindowMinutes = snapshot.windowMinutes;
        _cachedSnapshotTimestamp = snapshot.snapshotTimestamp;
        _hasCachedFiveHourQuota = snapshot.hasFiveHourWindow;
        _cachedFiveHourRemainingPercent = snapshot.fiveHourRemainingPercent;
        _cachedFiveHourResetAt = snapshot.fiveHourResetAt;
        _cachedFromAccountAPI = YES;
    } else if (_hasCachedQuota) {
        _cachedFromAccountAPI = NO;
    }
    _cachedReadError = error.localizedDescription;
    _cachedExpired = _hasCachedQuota && NSDate.date.timeIntervalSince1970 >= _cachedResetAt;
    if (restoreCodex) [self switchProviderContext:NO];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)showUnavailableStatus {
    _statusContent.hasQuota = NO;
    _statusContent.segmentCount = _segmentCount;
    _statusContent.quotaMode = _statusQuotaMode;
    _statusContent.displayMode = _statusDisplayMode;
    _statusContent.fiveHourClockDirection = _fiveHourClockDirection;
    _statusContent.hasFiveHourQuota = NO;
    _statusContent.fiveHourRemainingPercent = 0.0;
    _statusContent.fiveHourResetAt = 0.0;
    _statusContent.countdownNow = NSDate.date.timeIntervalSince1970;
    _fiveHourDialView.hasReset = NO;
    _fiveHourDialView.now = _statusContent.countdownNow;
    _fiveHourDialView.resetAt = 0.0;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    CGFloat calendarOffset = _calendarLayoutVisible ? CLBPlanningExpansion : 0.0;
    _fiveHourDialView.frame = NSMakeRect(13, 190 + calendarOffset, 30, 30);
    _fiveHourDialView.accessibilityLabel = @"五小时额度重置时间暂不可用";
    _fiveHourDialView.hidden = !_contextGemini && _statusQuotaMode != CLBStatusQuotaModeFiveHour;
    _fiveHourCountdownValue.hidden = _fiveHourDialView.hidden;
    _fiveHourCountdownValue.stringValue = @"5h 倒计时：—";
    [_fiveHourDialView setNeedsDisplay:YES];
    _statusItem.length = _statusContent.requiredWidth;
    _chartView.hasQuota = NO;
    [_statusContent setNeedsDisplay:YES];
    [_chartView setNeedsDisplay:YES];
    _todayValue.stringValue = @"—";
    [self fitPrimaryMetricText];
    _todayValue.textColor = CLBStatusWeeklyColor();
    _allocationValue.stringValue = @"—";
    _weeklyValue.stringValue = @"—";
    _periodValue.stringValue = (_contextGemini || _statusQuotaMode == CLBStatusQuotaModeFiveHour)
        ? @"5h 重置：—" : @"—";
    if (_contextGemini || _statusQuotaMode == CLBStatusQuotaModeFiveHour) {
        _periodValue.frame = NSMakeRect(49, 205 + calendarOffset, 156, 17);
        _periodValue.font = [NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium];
        _fiveHourDialView.hidden = NO;
    } else {
        _periodValue.frame = NSMakeRect(14, 205 + calendarOffset, 200, 17);
        _periodValue.font = [NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium];
        _fiveHourDialView.hidden = YES;
    }
    _expiredValue.hidden = YES;
    [self layoutCycleStart:@"—" end:@"—"];
    _tierValue.stringValue = @"—";
    _todayTitle.stringValue = _segmentCount == 7 ? @"今日剩余" : @"当前段剩余";
    _allocationTitle.stringValue = _segmentCount == 7 ? @"今日设定额度" : @"当前段设定额度";
    _undoReplanButton.hidden = YES;
    _todayHelpButton.hidden = YES;
    [_helpPopover close];
    NSString *statusDisplayName = _statusDisplayMode == CLBStatusDisplayModeRing ? @"环形" : @"电量";
    _statusItem.button.accessibilityLabel = [NSString stringWithFormat:
        @"划粥，本周与%@额度暂不可用，五小时额度%@暂不可用，状态栏%@显示%@。左键打开，右键设置",
        _statusQuotaMode == CLBStatusQuotaModeFiveHour ? @"5h" : @"今日",
        _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"正计时" : @"倒计时",
        statusDisplayName,
        _pendingApprovalCount > 0
            ? [NSString stringWithFormat:@"；%ld条Codex请求等待人工审批", (long)_pendingApprovalCount]
            : @""];
    _statusItem.button.toolTip = _pendingApprovalCount > 0
        ? [NSString stringWithFormat:@"Codex 有 %ld 条请求等待人工审批", (long)_pendingApprovalCount]
        : nil;
    [self updatePlanControls];
    [self updateProviderStatus];
}

- (void)updateStatus {
    [self updateStatusAtNow:NSDate.date.timeIntervalSince1970];
}

- (void)updateStatusAtNow:(NSTimeInterval)now {
    _cachedRefreshNow = now;
    _cachedCurrentPeriod = CLBCurrentPeriodForCycle(
        now,
        _cachedResetAt,
        _cachedWindowMinutes
    );
    _cachedLocalTodayOrdinal = CLBLocalTodayOrdinalForCycle(now, _cachedCycleStart);
    CLBQuotaPlan plan = CLBMakePlan(_cachedUsedPercent, _cachedCurrentPeriod, _allocation);
    _statusContent.hasQuota = YES;
    _statusContent.plan = plan;
    _statusContent.segmentCount = _segmentCount;
    _statusContent.quotaMode = _statusQuotaMode;
    _statusContent.displayMode = _statusDisplayMode;
    _statusContent.fiveHourClockDirection = _fiveHourClockDirection;
    _statusContent.hasFiveHourQuota = _hasCachedFiveHourQuota;
    _statusContent.fiveHourRemainingPercent = _cachedFiveHourRemainingPercent;
    _statusContent.fiveHourResetAt = _cachedFiveHourResetAt;
    _statusContent.countdownNow = now;
    _fiveHourDialView.hasReset = _hasCachedFiveHourQuota;
    _fiveHourDialView.resetAt = _cachedFiveHourResetAt;
    _fiveHourDialView.now = now;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    CGFloat calendarOffset = _calendarLayoutVisible ? CLBPlanningExpansion : 0.0;
    _fiveHourDialView.frame = NSMakeRect(13, 190 + calendarOffset, 30, 30);
    _fiveHourDialView.hidden = !_contextGemini && _statusQuotaMode != CLBStatusQuotaModeFiveHour;
    _fiveHourCountdownValue.hidden = _fiveHourDialView.hidden;
    _fiveHourCountdownValue.stringValue = [NSString stringWithFormat:@"5h %@ · %@：%@",
        _hasCachedFiveHourQuota ? CLBPercentString(_cachedFiveHourRemainingPercent) : @"—",
        _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"已流逝" : @"倒计时",
        CLBFiveHourClockValueString(_hasCachedFiveHourQuota, _cachedFiveHourResetAt, now, _fiveHourClockDirection)];
    _expiredValue.frame = NSMakeRect((_contextGemini || _statusQuotaMode == CLBStatusQuotaModeFiveHour) ? 208 : 14,
        189 + calendarOffset, 78, 14);
    _fiveHourDialView.accessibilityLabel = _hasCachedFiveHourQuota
        ? [NSString stringWithFormat:@"五小时双针%@圆盘，%@%@",
            _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"正计时" : @"倒计时",
            _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"已流逝" : @"剩余",
            CLBFiveHourClockValueString(YES, _cachedFiveHourResetAt, now, _fiveHourClockDirection)]
        : @"五小时表盘，官方重置时间暂不可用";
    [_fiveHourDialView setNeedsDisplay:YES];
    _statusItem.length = _statusContent.requiredWidth;
    _chartView.hasQuota = YES;
    _chartView.plan = plan;
    [_statusContent setNeedsDisplay:YES];
    [_chartView setNeedsDisplay:YES];

    [self updatePrimaryMetricForPlan:plan];
    _todayValue.textColor = CLBStatusTodayColor(plan);
    _allocationValue.stringValue = [NSString stringWithFormat:@"%@%%",
                                     CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1])];
    _weeklyValue.stringValue = [NSString stringWithFormat:@"%@%%", CLBDisplayNumber(plan.remaining)];
    BOOL usesDailyTerms = _segmentCount == 7;
    NSString *periodAllocationTitle = usesDailyTerms ? @"今日设定额度" : @"当前段设定额度";
    _allocationTitle.stringValue = periodAllocationTitle;
    _todayHelpButton.accessibilityLabel = [NSString stringWithFormat:@"解释%@异常",
        usesDailyTerms ? @"今日剩余" : @"当前段剩余"];
    _allocationValue.accessibilityLabel = [NSString stringWithFormat:@"%@%@%%", periodAllocationTitle,
                                           CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1])];
    _weeklyValue.accessibilityLabel = [NSString stringWithFormat:@"本周剩余%@%%",
                                       CLBDisplayNumber(plan.remaining)];
    if (_contextGemini || _statusQuotaMode == CLBStatusQuotaModeFiveHour) {
        NSString *resetText = _hasCachedFiveHourQuota
            ? CLBCycleDateString(_cachedFiveHourResetAt) : @"—";
        _periodValue.stringValue = [NSString stringWithFormat:@"5h 重置：%@", resetText];
        _periodValue.accessibilityLabel = [NSString stringWithFormat:@"5h额度重置%@", resetText];
        _periodValue.frame = NSMakeRect(49, 205 + calendarOffset, 156, 17);
        _periodValue.font = [NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium];
        _fiveHourDialView.hidden = NO;
    } else {
        _periodValue.stringValue = [NSString stringWithFormat:@"第 %ld 段", (long)plan.currentPeriod];
        _periodValue.accessibilityLabel = [NSString stringWithFormat:@"第%ld段", (long)plan.currentPeriod];
        _periodValue.frame = NSMakeRect(14, 205 + calendarOffset, 200, 17);
        _periodValue.font = [NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium];
        _fiveHourDialView.hidden = YES;
    }
    _expiredValue.hidden = !_cachedExpired && _cachedFromAccountAPI;
    if (!_cachedFromAccountAPI) {
        NSDateFormatter *timeFormat = [NSDateFormatter new];
        timeFormat.dateFormat = @"HH:mm";
        _expiredValue.stringValue = [@"缓存 " stringByAppendingString:
            [timeFormat stringFromDate:[NSDate dateWithTimeIntervalSince1970:_cachedSnapshotTimestamp]]];
        _expiredValue.accessibilityLabel = [NSString stringWithFormat:@"旧额度数据，更新于%@，%@",
            CLBCycleDateString(_cachedSnapshotTimestamp), _cachedReadError ?: @"账户查询未成功"];
    } else {
        _expiredValue.stringValue = @"等待刷新";
        _expiredValue.accessibilityLabel = @"快照已过期，等待刷新";
    }
    NSString *cycleStartText = CLBCycleDateString(_cachedCycleStart);
    NSString *cycleEndText = CLBCycleDateString(_cachedResetAt);
    [self layoutCycleStart:cycleStartText end:cycleEndText];
    _tierValue.stringValue = CLBTierName(plan.tier);
    _tierValue.textColor = CLBColorForTier(plan.tier);
    NSString *help = CLBBalanceHelpText(plan);
    _todayHelpButton.hidden = help == nil;
    _todayHelpButton.toolTip = help;
    _todayHelpButton.accessibilityHelp = help;
    _todayHelpButton.contentTintColor = plan.signedDailyPercent > 100.0
        ? CLBDailyColor()
        : (plan.tier == CLBQuotaTierDanger
            ? CLBDangerColor()
            : (plan.tier == CLBQuotaTierReserve ? CLBReserveColor() : NSColor.secondaryLabelColor));
    if (!help) {
        [_helpPopover close];
    } else if (_helpPopover.shown) {
        _helpText.stringValue = help;
        _helpText.accessibilityLabel = help;
    }
    CLBPlanState currentPlanState = {.initial = _initialAllocation, .active = _allocation};
    BOOL canUndo = CLBPlanStateHasUndo(currentPlanState);
    _undoReplanButton.hidden = !canUndo;
    _undoReplanButton.enabled = CLBCanUndoPlanState(currentPlanState, _cachedExpired);
    [self updateChartAccessibilityForPlan:plan preview:NO];
    [self updatePlanControls];
    [self updateAccessibility];
    [self updateProviderStatus];
}

- (void)updateProviderStatus {
    if (!_statusContent) return;
    [self saveProviderState];
    CLBProviderState *codex = &_codexProvider;
    CLBProviderState *gemini = &_geminiProvider;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    _statusContent.providerMode = _statusProviderMode;
    _statusContent.showsGemini = _statusShowsGemini;
    _statusContent.monochrome = [self.preferences boolForKey:CLBStatusMonochromeDefaultsKey];
    NSInteger codexColor = [self.preferences objectForKey:CLBCodexColorDefaultsKey]
        ? [self.preferences integerForKey:CLBCodexColorDefaultsKey] : 0;
    NSInteger geminiColor = [self.preferences objectForKey:CLBGeminiColorDefaultsKey]
        ? [self.preferences integerForKey:CLBGeminiColorDefaultsKey] : 2;
    _statusContent.codexColor = CLBAgentColor(codexColor >= 0 && codexColor <= 7 ? codexColor : 0);
    _statusContent.geminiColor = CLBAgentColor(geminiColor >= 0 && geminiColor <= 7 ? geminiColor : 2);
    if (_statusContent.monochrome) {
        _statusContent.codexColor = NSColor.labelColor;
        _statusContent.geminiColor = NSColor.labelColor;
    }
    if (_statusProviderMode == CLBStatusProviderCodex) {
        _statusContent.quotaMode = _statusQuotaMode;
        _statusContent.hasQuota = codex->hasCachedQuota;
        if (codex->hasCachedQuota) _statusContent.plan = CLBMakePlan(codex->cachedUsedPercent,
            CLBCurrentPeriodForCycle(now, codex->cachedResetAt, codex->cachedWindowMinutes), codex->allocation);
        _statusContent.hasFiveHourQuota = codex->hasCachedFiveHourQuota;
        _statusContent.fiveHourRemainingPercent = codex->cachedFiveHourRemainingPercent;
        _statusContent.fiveHourResetAt = codex->cachedFiveHourResetAt;
        _statusContent.countdownNow = now;
        if (_contextGemini) {
            NSString *text = codex->hasCachedQuota
                ? [NSString stringWithFormat:@"Codex：周%@，日%@，5h%@，计时%@",
                    CLBPercentString(_statusContent.plan.remaining),
                    CLBPercentString(_statusContent.plan.signedDailyPercent),
                    codex->hasCachedFiveHourQuota ? CLBPercentString(codex->cachedFiveHourRemainingPercent) : @"—",
                    CLBFiveHourClockValueString(codex->hasCachedFiveHourQuota, codex->cachedFiveHourResetAt,
                                               now, _fiveHourClockDirection)] : @"Codex：—";
            _statusItem.button.toolTip = text;
            _statusItem.button.accessibilityLabel = text;
        }
        _statusItem.length = _statusContent.requiredWidth;
        [_statusContent setNeedsDisplay:YES];
        return;
    }
    if (_statusProviderMode == CLBStatusProviderGemini) {
        _statusContent.showsGemini = YES;
        _statusContent.quotaMode = _geminiStatusQuotaMode;
        _statusContent.hasQuota = gemini->hasCachedQuota;
        if (gemini->hasCachedQuota) _statusContent.plan = CLBMakePlan(gemini->cachedUsedPercent,
            CLBCurrentPeriodForCycle(now, gemini->cachedResetAt, gemini->cachedWindowMinutes), gemini->allocation);
        _statusContent.hasFiveHourQuota = gemini->hasCachedFiveHourQuota;
        _statusContent.fiveHourRemainingPercent = gemini->cachedFiveHourRemainingPercent;
        _statusContent.fiveHourResetAt = gemini->cachedFiveHourResetAt;
        _statusContent.countdownNow = now;
        NSString *text = gemini->hasCachedQuota
            ? [NSString stringWithFormat:@"Gemini：周%@，日%@，5h%@，计时%@",
                CLBPercentString(_statusContent.plan.remaining),
                CLBPercentString(_statusContent.plan.signedDailyPercent),
                gemini->hasCachedFiveHourQuota ? CLBPercentString(gemini->cachedFiveHourRemainingPercent) : @"—",
                CLBFiveHourClockValueString(gemini->hasCachedFiveHourQuota, gemini->cachedFiveHourResetAt,
                                           now, _fiveHourClockDirection)] : @"Gemini：—";
        _statusItem.button.toolTip = text;
        _statusItem.button.accessibilityLabel = text;
        _statusItem.length = _statusContent.requiredWidth;
        [_statusContent setNeedsDisplay:YES];
        return;
    }
    CLBQuotaPlan codexPlan = CLBMakePlan(codex->cachedUsedPercent,
        codex->hasCachedQuota ? CLBCurrentPeriodForCycle(now, codex->cachedResetAt, codex->cachedWindowMinutes) : 1,
        codex->allocation);
    CLBQuotaPlan geminiPlan = CLBMakePlan(gemini->cachedUsedPercent,
        gemini->hasCachedQuota ? CLBCurrentPeriodForCycle(now, gemini->cachedResetAt, gemini->cachedWindowMinutes) : 1,
        gemini->allocation);
    BOOL codexFive = _statusQuotaMode == CLBStatusQuotaModeFiveHour;
    BOOL geminiFive = _geminiStatusQuotaMode == CLBStatusQuotaModeFiveHour;
    _statusContent.quotaMode = _statusShowsGemini ? _geminiStatusQuotaMode : _statusQuotaMode;
    _statusContent.codexWeeklyText = codex->hasCachedQuota
        ? [_statusContent percentStringForValue:codexPlan.remaining] : @"—";
    _statusContent.geminiWeeklyText = gemini->hasCachedQuota
        ? [_statusContent percentStringForValue:geminiPlan.remaining] : @"—";
    _statusContent.codexSecondaryText = codex->hasCachedQuota && (!codexFive || codex->hasCachedFiveHourQuota)
        ? [_statusContent percentStringForValue:codexFive ? codex->cachedFiveHourRemainingPercent : codexPlan.signedDailyPercent] : @"—";
    _statusContent.geminiSecondaryText = gemini->hasCachedQuota && (!geminiFive || gemini->hasCachedFiveHourQuota)
        ? [_statusContent percentStringForValue:geminiFive ? gemini->cachedFiveHourRemainingPercent : geminiPlan.signedDailyPercent] : @"—";
    _statusContent.codexHasFiveHour = codex->hasCachedFiveHourQuota;
    _statusContent.geminiHasFiveHour = gemini->hasCachedFiveHourQuota;
    _statusContent.codexFiveHourReset = codex->cachedFiveHourResetAt;
    _statusContent.geminiFiveHourReset = gemini->cachedFiveHourResetAt;
    _statusContent.codexWeeklyFill = codex->hasCachedQuota ? codexPlan.remaining : 0;
    _statusContent.geminiWeeklyFill = gemini->hasCachedQuota ? geminiPlan.remaining : 0;
    _statusContent.codexSecondaryFill = codex->hasCachedQuota
        ? (codexFive ? (codex->hasCachedFiveHourQuota ? codex->cachedFiveHourRemainingPercent : 0) : codexPlan.signedDailyPercent) : 0;
    _statusContent.geminiSecondaryFill = gemini->hasCachedQuota
        ? (geminiFive ? (gemini->hasCachedFiveHourQuota ? gemini->cachedFiveHourRemainingPercent : 0) : geminiPlan.signedDailyPercent) : 0;
    _statusContent.hasQuota = _statusShowsGemini ? gemini->hasCachedQuota : codex->hasCachedQuota;
    _statusContent.plan = _statusShowsGemini ? geminiPlan : codexPlan;
    _statusContent.hasFiveHourQuota = _statusShowsGemini ? gemini->hasCachedFiveHourQuota : codex->hasCachedFiveHourQuota;
    _statusContent.fiveHourRemainingPercent = _statusShowsGemini
        ? gemini->cachedFiveHourRemainingPercent : codex->cachedFiveHourRemainingPercent;
    _statusContent.fiveHourResetAt = _statusShowsGemini ? gemini->cachedFiveHourResetAt : codex->cachedFiveHourResetAt;
    _statusContent.countdownNow = now;
    _statusItem.length = _statusContent.requiredWidth;
    [_statusContent setNeedsDisplay:YES];
    NSString *(^description)(NSString *, BOOL, CLBQuotaPlan, BOOL, double, NSTimeInterval) =
        ^NSString *(NSString *name, BOOL available, CLBQuotaPlan plan, BOOL hasFive, double remaining, NSTimeInterval reset) {
        if (!available) return [NSString stringWithFormat:@"%@：—", name];
        NSString *daily = isfinite(plan.signedDailyPercent) ? CLBPercentString(plan.signedDailyPercent) : @"—";
        NSString *fiveText = hasFive ? CLBPercentString(remaining) : @"—";
        NSString *clock = CLBFiveHourClockValueString(hasFive, reset, now, self->_fiveHourClockDirection);
        return [NSString stringWithFormat:@"%@：周%@，日%@，5h%@，计时%@", name,
            CLBPercentString(plan.remaining), daily, fiveText, clock];
    };
    NSString *text = [NSString stringWithFormat:@"%@；%@", description(@"Codex", codex->hasCachedQuota,
        codexPlan, codex->hasCachedFiveHourQuota, codex->cachedFiveHourRemainingPercent, codex->cachedFiveHourResetAt),
        description(@"Gemini", gemini->hasCachedQuota, geminiPlan, gemini->hasCachedFiveHourQuota,
                    gemini->cachedFiveHourRemainingPercent, gemini->cachedFiveHourResetAt)];
    _statusItem.button.toolTip = text;
    _statusItem.button.accessibilityLabel = text;
}

- (void)updateAccessibility {
    if (!_hasCachedQuota) return;
    CLBQuotaPlan plan = CLBMakePlan(_cachedUsedPercent, _cachedCurrentPeriod, _allocation);
    NSString *cycleRange = CLBCycleRangeString(_cachedCycleStart, _cachedResetAt);
    BOOL usesDailyTerms = _segmentCount == 7;
    NSString *batteryName = @"日电池";
    NSString *allocationName = usesDailyTerms ? @"今日分配" : @"当前段分配";
    NSString *todayBalance;
    if (!isfinite(plan.signedDailyPercent)) {
        todayBalance = [NSString stringWithFormat:@"%@无设定额度，显示破折号", batteryName];
    } else if (plan.signedDailyPercent > 100.0) {
        todayBalance = [NSString stringWithFormat:@"%@结余超量%@%%，绿色", batteryName,
                        CLBSignedDisplayNumber(plan.signedDailyPercent)];
    } else if (plan.amountAvailableToday >= 0.0) {
        todayBalance = [NSString stringWithFormat:@"%@余额%@%%，白色", batteryName,
                        CLBSignedDisplayNumber(plan.signedDailyPercent)];
    } else if (-plan.amountAvailableToday <= plan.allocation.reserve + 0.001) {
        todayBalance = [NSString stringWithFormat:@"%@余额%@%%，动用保留，黄色", batteryName,
                        CLBSignedDisplayNumber(plan.signedDailyPercent)];
    } else {
        todayBalance = [NSString stringWithFormat:@"%@余额%@%%，穿透保留，红色危险", batteryName,
                        CLBSignedDisplayNumber(plan.signedDailyPercent)];
    }
    NSString *statusMetric = _statusQuotaMode == CLBStatusQuotaModeFiveHour
        ? (_hasCachedFiveHourQuota
            ? [NSString stringWithFormat:@"5h电池剩余%@%%",
               CLBDisplayNumber(_cachedFiveHourRemainingPercent)]
            : @"5h电池额度暂不可用")
        : todayBalance;
    NSString *statusDisplayName = _statusDisplayMode == CLBStatusDisplayModeRing ? @"环形" : @"电量";
    NSString *countdownText = CLBFiveHourClockValueString(
        _hasCachedFiveHourQuota, _cachedFiveHourResetAt, _cachedRefreshNow, _fiveHourClockDirection);
    NSString *clockDirectionText = _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp
        ? @"已流逝" : @"后重置";
    NSString *countdownAccessibility = _hasCachedFiveHourQuota
        ? [NSString stringWithFormat:@"；5小时%@%@", countdownText, clockDirectionText]
        : @"；5小时额度计时暂不可用";
    _statusItem.button.accessibilityLabel = [NSString stringWithFormat:
        @"划粥，周电池剩余%@%%，动态中性色；%@%@；%@档，%@，官方周期第%ld段，选择%ld个工作日%@，周期%@，%@%@%%，计划保留%@%%，状态栏%@显示%@。左键打开，右键设置",
        CLBDisplayNumber(plan.remaining),
        statusMetric,
        countdownAccessibility,
        CLBTierName(plan.tier),
        CLBLocalTodayAXString(_cachedRefreshNow),
        (long)_cachedCurrentPeriod,
        (long)_segmentCount,
        _cachedExpired ? @"，快照已过期，等待刷新" : @"",
        cycleRange,
        allocationName,
        CLBDisplayNumber(plan.allocation.dayQuotas[_cachedCurrentPeriod - 1]),
        CLBDisplayNumber(plan.allocation.reserve),
        statusDisplayName,
        _pendingApprovalCount > 0
            ? [NSString stringWithFormat:@"；%ld条Codex请求等待人工审批", (long)_pendingApprovalCount]
            : @""];
    _statusItem.button.toolTip = _pendingApprovalCount > 0
        ? [NSString stringWithFormat:@"Codex 有 %ld 条请求等待人工审批；%@", (long)_pendingApprovalCount,
            _hasCachedFiveHourQuota
                ? [NSString stringWithFormat:@"5小时额度%@%@", countdownText, clockDirectionText]
                : @"5小时额度计时暂不可用"]
        : (_hasCachedFiveHourQuota
            ? [NSString stringWithFormat:@"5小时额度%@%@", countdownText, clockDirectionText]
            : nil);
    NSString *source = [NSString stringWithFormat:@"%@，更新于%@%@",
        _cachedFromAccountAPI ? @"账户额度" : @"旧额度数据",
        CLBCycleDateString(_cachedSnapshotTimestamp),
        !_cachedFromAccountAPI && _cachedReadError.length
            ? [@"；" stringByAppendingString:_cachedReadError] : @""];
    _statusItem.button.toolTip = _statusItem.button.toolTip.length
        ? [NSString stringWithFormat:@"%@；%@", source, _statusItem.button.toolTip] : source;
    _statusItem.button.accessibilityLabel = [NSString stringWithFormat:@"%@；%@",
        _statusItem.button.accessibilityLabel, source];
}

- (BOOL)runWorkdayUITest {
    NSString *suite = [NSString stringWithFormat:@"io.github.Houxu-CHEN.Huazhou.ui-selftest.%d",
                       NSProcessInfo.processInfo.processIdentifier];
    NSUserDefaults *testDefaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    [testDefaults removePersistentDomainForName:suite];
    _preferences = testDefaults;
    [self buildContextMenu];

    _segmentCount = 6;
    _reservePreference = 30;
    _workdayMask = 119;
    _initialAllocation = CLBDefaultAllocationForMask(6, 30, _workdayMask);
    _allocation = _initialAllocation;
    _hasCachedQuota = YES;
    _cachedExpired = NO;
    _cachedUsedPercent = 50.0;
    _cachedWindowMinutes = 10080;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    _cachedCycleStart = now - 86400.0;
    _cachedResetAt = _cachedCycleStart + 7.0 * 86400.0;
    _cachedCycleIdentity = CLBQuotaCycleIdentity(_cachedResetAt, _cachedWindowMinutes);
    _statusContent = [[CLBBatteryStatusView alloc] initWithFrame:NSMakeRect(0, 0, 200, 24)];
    _statusContent.displayMode = _statusDisplayMode;
    [self buildPanel];
    [self updateStatus];

    CLBAllocation activeBeforeDraft = _allocation;
    CLBQuotaPlan statusBeforeDraft = _statusContent.plan;
    NSString *todayBeforeDraft = _todayValue.stringValue;
    NSString *allocationBeforeDraft = _allocationValue.stringValue;
    NSString *weeklyBeforeDraft = _weeklyValue.stringValue;
    NSString *tierBeforeDraft = _tierValue.stringValue;
    NSColor *todayColorBeforeDraft = _todayValue.textColor;
    NSColor *tierColorBeforeDraft = _tierValue.textColor;
    NSDictionary *defaultsBeforeDraft = self.preferences.dictionaryRepresentation;

    BOOL buttonGeometry = _workdayButtons.count == 7
        && fabs(NSMinX(_workdayButtons.firstObject.frame)) < 0.001
        && fabs(NSMaxX(_workdayButtons.lastObject.frame) - 272.0) < 0.001
        && NSHeight(_workdayButtons.firstObject.frame) == 62.0;
    for (NSInteger index = 1; index < 7 && buttonGeometry; index++) {
        buttonGeometry = fabs(NSMinX(_workdayButtons[index].frame)
            - NSMaxX(_workdayButtons[index - 1].frame)) < 0.001;
    }
    BOOL activeUI = !_workdayCalendar.hidden
        && NSHeight(_panel.frame) == CLBPanelHeight + CLBPlanningExpansion
        && [_todayValue.stringValue isEqual:@"−217%"]
        && [_allocationValue.stringValue isEqual:@"12%"]
        && [_tierValue.stringValue isEqual:@"保留"]
        && [_todayValue.textColor isEqual:CLBReserveColor()]
        && [_tierValue.textColor isEqual:CLBReserveColor()]
        && [_workdayCalendar.accessibilityLabel containsString:@"已选6天"];
    BOOL refreshButtonPassed = _refreshButton.target == self
        && [NSStringFromSelector(_refreshButton.action)
            isEqual:NSStringFromSelector(@selector(refreshFromMenu:))]
        && [_refreshButton.accessibilityLabel isEqual:@"刷新额度和周期"]
        && NSWidth(_refreshButton.frame) == 26.0;
    NSMenuItem *settingsItem = [_contextMenu itemWithTitle:@"设置"];
    BOOL settingsButtonPassed = _settingsButton.target == self
        && [NSStringFromSelector(_settingsButton.action)
            isEqual:NSStringFromSelector(@selector(showSettingsMenu:))]
        && [_settingsButton.accessibilityLabel isEqual:@"设置"]
        && NSMinX(_settingsButton.frame) == 205.0
        && settingsItem.submenu == _settingsMenu
        && _settingsMenu.numberOfItems >= 15
        && [_settingsMenu indexOfItem:_showCodexItem] != NSNotFound
        && [_settingsMenu indexOfItem:_showGeminiItem] != NSNotFound
        && [_settingsMenu indexOfItem:_monochromeItem] != NSNotFound
        && [_settingsMenu indexOfItem:_colorModeItem] != NSNotFound;
    _manualRefreshRequestGeneration = 1;
    _refreshButton.enabled = NO;
    [self completeManualRefresh:YES requestID:1];
    BOOL refreshSuccessPassed = !_refreshButton.enabled
        && [_refreshButton.accessibilityLabel isEqual:@"刷新完成"];
    [self restoreRefreshButton];
    _manualRefreshRequestGeneration = 2;
    _refreshButton.enabled = NO;
    [self completeManualRefresh:NO requestID:2];
    BOOL refreshFailurePassed = !_refreshButton.enabled
        && [_refreshButton.accessibilityLabel isEqual:@"刷新失败，额度数据暂不可用"];
    [self restoreRefreshButton];
    BOOL refreshQuietPassed = _refreshButton.enabled
        && !_manualRefreshPending
        && [_refreshButton.accessibilityLabel isEqual:@"刷新额度和周期"];

    _reserveSlider.doubleValue = 0.0;
    [self changeReserveDraft:_reserveSlider];
    BOOL previewPassed = _reserveDraft == 0
        && _reservePreference == 30
        && _reserveSlider.maxValue == 94.0
        && _hasPlanningDraft
        && _workdayDraftMask == 119
        && _workdayMask == 119
        && _segmentCount == 6
        && CLBAllocationsEqual(_allocation, activeBeforeDraft)
        && CLBAllocationsEqual(_statusContent.plan.allocation, statusBeforeDraft.allocation)
        && _statusContent.plan.signedDailyPercent == statusBeforeDraft.signedDailyPercent
        && [_todayValue.stringValue isEqual:@"−94%"]
        && [_todayTitle.stringValue isEqual:@"当前段剩余"]
        && [_todayValue.accessibilityLabel isEqual:@"当前段剩余−94%"]
        && [_allocationValue.stringValue isEqual:allocationBeforeDraft]
        && [_weeklyValue.stringValue isEqual:weeklyBeforeDraft]
        && [_tierValue.stringValue isEqual:@"危险"]
        && [_todayValue.textColor isEqual:CLBDangerColor()]
        && [_tierValue.textColor isEqual:CLBDangerColor()]
        && [self.preferences.dictionaryRepresentation isEqualToDictionary:defaultsBeforeDraft]
        && _chartView.plan.allocation.workdayMask == 119
        && _chartView.plan.allocation.segmentCount == 6
        && _chartView.plan.allocation.reserve == 0.0
        && CLBSumDays(_chartView.plan.allocation, 7) == 100.0
        && !_cancelPlanningButton.hidden
        && _cancelPlanningButton.enabled
        && _confirmPlanningButton.enabled
        && NSMinX(_cancelPlanningButton.frame) == 14.0
        && NSMaxX(_cancelPlanningButton.frame) <= NSMinX(_confirmPlanningButton.frame)
        && NSMaxX(_confirmPlanningButton.frame) == 286.0
        && [_planningStatus.stringValue isEqual:@"规划草稿尚未确认"]
        && NSWidth(_planningStatus.frame) == 1.0
        && NSHeight(_planningStatus.frame) == 1.0
        && _chartView.accessibilityElement
        && [_chartView.accessibilityLabel hasPrefix:@"未确认规划预览。"]
        && [_reserveDraftValue.stringValue isEqual:@"0%"]
        && _reserveSlider.maxValue == 94.0;

    BOOL cancelKeyboardPassed = _cancelPlanningButton.target == self
        && [NSStringFromSelector(_cancelPlanningButton.action)
            isEqual:NSStringFromSelector(@selector(cancelPlanningDraft:))];
    [_cancelPlanningButton performClick:nil];
    BOOL cancelPassed = !_hasPlanningDraft
        && _cancelPlanningButton.hidden
        && !_cancelPlanningButton.enabled
        && !_confirmPlanningButton.enabled
        && [_todayValue.stringValue isEqual:todayBeforeDraft]
        && [_allocationValue.stringValue isEqual:allocationBeforeDraft]
        && [_weeklyValue.stringValue isEqual:weeklyBeforeDraft]
        && [_tierValue.stringValue isEqual:tierBeforeDraft]
        && [_todayValue.textColor isEqual:todayColorBeforeDraft]
        && [_tierValue.textColor isEqual:tierColorBeforeDraft]
        && CLBAllocationsEqual(_chartView.plan.allocation, activeBeforeDraft)
        && ![_chartView.accessibilityLabel hasPrefix:@"未确认规划预览。"]
        && [self.preferences.dictionaryRepresentation isEqualToDictionary:defaultsBeforeDraft]
        && _planNotice.hidden;

    _cachedUsedPercent = 15.0;
    [self updateStatus];
    _reserveSlider.doubleValue = 0.0;
    [self changeReserveDraft:_reserveSlider];
    BOOL previewColorsPassed = [_todayValue.stringValue isEqual:@"112%"]
        && [_todayValue.textColor isEqual:CLBDailyColor()]
        && [_tierValue.stringValue isEqual:@"日常"];
    [self cancelPlanningDraft:nil];
    _cachedUsedPercent = 20.0;
    [self updateStatus];
    _reserveSlider.doubleValue = 0.0;
    [self changeReserveDraft:_reserveSlider];
    previewColorsPassed = previewColorsPassed
        && [_todayValue.stringValue isEqual:@"82%"]
        && [_todayValue.textColor isEqual:CLBStatusWeeklyColor()]
        && [_tierValue.stringValue isEqual:@"日常"];
    [self cancelPlanningDraft:nil];
    _cachedUsedPercent = 50.0;
    [self updateStatus];

    [self changeWorkday:_workdayButtons[1]];
    BOOL nonWorkingPreviewPassed = _workdayDraftMask == 117
        && [_todayValue.stringValue isEqual:@"—"]
        && [_todayTitle.stringValue isEqual:@"当前段剩余"]
        && [_todayValue.accessibilityLabel isEqual:@"当前段剩余无设定额度，显示破折号"]
        && [_allocationValue.stringValue isEqual:allocationBeforeDraft]
        && _statusContent.plan.signedDailyPercent == statusBeforeDraft.signedDailyPercent
        && _chartView.plan.allocation.dayQuotas[1] == 0.0
        && [_tierValue.stringValue isEqual:@"危险"]
        && [_todayValue.textColor isEqual:CLBDangerColor()];
    [self cancelPlanningDraft:nil];
    nonWorkingPreviewPassed = nonWorkingPreviewPassed
        && [_todayValue.stringValue isEqual:todayBeforeDraft]
        && _chartView.plan.allocation.dayQuotas[1] == 12.0
        && [_tierValue.stringValue isEqual:tierBeforeDraft]
        && [_todayValue.textColor isEqual:todayColorBeforeDraft]
        && _cancelPlanningButton.hidden;

    _reserveSlider.doubleValue = 0.0;
    [self changeReserveDraft:_reserveSlider];
    [self confirmPlanningDraft:nil];
    NSString *committedIdentity = [testDefaults stringForKey:CLBPlanCycleIdentityDefaultsKey];
    BOOL commitPassed = _reservePreference == 0
        && _workdayMask == 119
        && _allocation.reserve == 0.0
        && [_todayValue.stringValue isEqual:@"−94%"]
        && [_allocationValue.stringValue isEqual:@"17%"]
        && _statusContent.plan.signedDailyPercent == -94.0
        && _statusContent.plan.tier == CLBQuotaTierDanger
        && [_todayValue.textColor isEqual:CLBDangerColor()]
        && [_tierValue.stringValue isEqual:@"危险"]
        && [testDefaults integerForKey:CLBReservePercentDefaultsKey] == 0
        && [testDefaults integerForKey:CLBWorkdayMaskDefaultsKey] == 119
        && [committedIdentity hasSuffix:@":segments:6:reserve:0:workdays:119"]
        && _cancelPlanningButton.hidden
        && !_confirmPlanningButton.enabled
        && _planNotice.hidden
        && _planNotice.stringValue.length == 0;

    NSArray<NSString *> *fitSamples = @[@"100%", @"−999%", @"−1000%", @"−9999%", @"−9999999%"];
    BOOL fitPassed = YES;
    for (NSString *sample in fitSamples) {
        _todayValue.stringValue = sample;
        _todayValue.accessibilityLabel = sample;
        [self fitPrimaryMetricText];
        CGFloat measured = ceil([sample sizeWithAttributes:@{
            NSFontAttributeName: _todayValue.font
        }].width);
        BOOL sampleFits = measured <= NSWidth(_todayValue.bounds)
            && _todayValue.font.pointSize >= 16.0
            && _todayValue.font.pointSize <= 30.0
            && [_todayValue.accessibilityLabel isEqual:sample];
        if (!sampleFits) {
            fprintf(stderr, "fit sample=%s font=%.1f measured=%.1f available=%.1f\n",
                    sample.UTF8String, _todayValue.font.pointSize, measured,
                    NSWidth(_todayValue.bounds));
        }
        fitPassed = fitPassed && sampleFits;
        if ([sample isEqual:@"100%"] && _todayValue.font.pointSize != 30.0) fitPassed = NO;
    }
    [self updateStatus];

    CLBAllocation historicalAllocation;
    BOOL madeHistory = CLBReplanAllocation(
        _allocation, _cachedUsedPercent, _cachedCurrentPeriod, &historicalAllocation
    );
    if (madeHistory) {
        _initialAllocation = _allocation;
        _allocation = historicalAllocation;
        [self updateStatus];
    }
    BOOL noReplanEntry = YES;
    for (NSView *view in _panel.contentView.subviews) {
        if ([view isKindOfClass:NSButton.class]
            && [((NSButton *)view).title isEqual:@"一键再次规划"]) noReplanEntry = NO;
    }
    BOOL undoUIPassed = madeHistory
        && noReplanEntry
        && !_undoReplanButton.hidden
        && _undoReplanButton.enabled
        && NSMinX(_undoReplanButton.frame) == 50.0
        && [_undoReplanButton.title isEqual:@"撤销再次规划"];
    [_undoReplanButton performClick:nil];
    undoUIPassed = undoUIPassed
        && CLBAllocationsEqual(_allocation, _initialAllocation)
        && _undoReplanButton.hidden;
    _hasCachedFiveHourQuota = YES;
    _cachedFiveHourRemainingPercent = 89.0;
    _cachedFiveHourResetAt = now + 5.0 * 3600.0;
    [self updateStatus];
    BOOL statusQuotaModePassed = _dailyStatusItem.state == NSControlStateValueOn
        && _fiveHourStatusItem.state == NSControlStateValueOff;
    [self selectStatusQuota:_fiveHourStatusItem];
    statusQuotaModePassed = statusQuotaModePassed
        && _statusQuotaMode == CLBStatusQuotaModeFiveHour
        && _statusContent.quotaMode == CLBStatusQuotaModeFiveHour
        && _statusContent.hasFiveHourQuota
        && _statusContent.fiveHourRemainingPercent == 89.0
        && [_periodValue.stringValue isEqual:[NSString stringWithFormat:
            @"5h 重置：%@", CLBCycleDateString(_cachedFiveHourResetAt)]]
        && [_periodValue.accessibilityLabel isEqual:[NSString stringWithFormat:
            @"5h额度重置%@", CLBCycleDateString(_cachedFiveHourResetAt)]]
        && [testDefaults integerForKey:CLBStatusQuotaModeDefaultsKey]
            == CLBStatusQuotaModeFiveHour
        && _fiveHourStatusItem.state == NSControlStateValueOn;
    [self selectStatusQuota:_dailyStatusItem];
    statusQuotaModePassed = statusQuotaModePassed
        && _statusQuotaMode == CLBStatusQuotaModeDaily
        && _statusContent.quotaMode == CLBStatusQuotaModeDaily
        && [testDefaults integerForKey:CLBStatusQuotaModeDefaultsKey]
            == CLBStatusQuotaModeDaily
        && _dailyStatusItem.state == NSControlStateValueOn;
    CLBQuotaPlan statusPlanBeforeDisplay = _statusContent.plan;
    BOOL statusDisplayModePassed = _batteryDisplayItem.state == NSControlStateValueOn
        && _ringDisplayItem.state == NSControlStateValueOff
        && _statusDisplayMode == CLBStatusDisplayModeBattery
        && _statusContent.displayMode == CLBStatusDisplayModeBattery;
    [self selectStatusDisplayMode:_ringDisplayItem];
    statusDisplayModePassed = statusDisplayModePassed
        && _statusDisplayMode == CLBStatusDisplayModeRing
        && _statusContent.displayMode == CLBStatusDisplayModeRing
        && CLBAllocationsEqual(_statusContent.plan.allocation, statusPlanBeforeDisplay.allocation)
        && _statusContent.plan.used == statusPlanBeforeDisplay.used
        && [testDefaults integerForKey:CLBStatusDisplayModeDefaultsKey]
            == CLBStatusDisplayModeRing
        && _ringDisplayItem.state == NSControlStateValueOn;
    NSString *ringScreenshot = NSProcessInfo.processInfo.environment[
        @"HUAZHOU_SELFTEST_RING_SCREENSHOT"
    ];
    if (ringScreenshot.length > 0) {
        statusDisplayModePassed = statusDisplayModePassed
            && CLBWriteViewPNG(_statusContent, ringScreenshot);
    }
    [self selectStatusDisplayMode:_batteryDisplayItem];
    statusDisplayModePassed = statusDisplayModePassed
        && _statusDisplayMode == CLBStatusDisplayModeBattery
        && _statusContent.displayMode == CLBStatusDisplayModeBattery
        && [[testDefaults objectForKey:CLBStatusDisplayModeDefaultsKey] integerValue]
            == CLBStatusDisplayModeBattery
        && _batteryDisplayItem.state == NSControlStateValueOn;
    NSString *nonWorkingScreenshot = NSProcessInfo.processInfo.environment[
        @"HUAZHOU_SELFTEST_NONWORK_SCREENSHOT"
    ];
    if (nonWorkingScreenshot.length > 0) {
        activeUI = activeUI && CLBWriteViewPNG(_panel.contentView, nonWorkingScreenshot);
    }

    _workdayMask = 31;
    _segmentCount = CLBWorkdayCount(_workdayMask);
    _reservePreference = 30;
    _hasPlanningDraft = NO;
    _planningDraftOfficialIdentity = nil;
    _initialAllocation = CLBDefaultAllocationForMask(5, 30, _workdayMask);
    _allocation = _initialAllocation;
    _cachedUsedPercent = 79.0;
    _cachedResetAt = now + 1.0;
    _cachedCycleStart = _cachedResetAt - 7.0 * 86400.0;
    [self updateStatus];
    BOOL finalDayUI = _cachedCurrentPeriod == 7
        && [_todayValue.stringValue isEqual:@"70%"]
        && [_allocationValue.stringValue isEqual:@"30%"]
        && [_tierValue.stringValue isEqual:@"日常"]
        && [_periodValue.stringValue isEqual:@"第 7 段"]
        && _chartView.plan.allocation.reserve == 0.0
        && _chartView.plan.allocation.dayQuotas[6] == 30.0;
    NSString *finalScreenshot = NSProcessInfo.processInfo.environment[
        @"HUAZHOU_SELFTEST_DAY7_SCREENSHOT"
    ];
    if (finalScreenshot.length > 0) {
        finalDayUI = finalDayUI && CLBWriteViewPNG(_panel.contentView, finalScreenshot);
    }
    NSInteger codexReserveStored = [testDefaults integerForKey:CLBReservePercentDefaultsKey];
    _reserveSlider.doubleValue = 25;
    [self changeReserveDraft:_reserveSlider];
    NSISO8601DateFormatter *iso = [NSISO8601DateFormatter new];
    NSString *weeklyReset = [iso stringFromDate:[NSDate dateWithTimeIntervalSince1970:now + 5 * 86400.0]];
    NSString *fiveReset = [iso stringFromDate:[NSDate dateWithTimeIntervalSince1970:now + 3600.0]];
    NSDictionary *payload = @{@"status": @"SUCCESS", @"command": @{@"data": @{@"groups": @[
        @{@"name": @"Gemini Models", @"buckets": @[
            @{@"id": @"gemini-weekly", @"remaining_fraction": @0.51, @"reset_time": weeklyReset},
            @{@"id": @"gemini-5h", @"remaining_fraction": @0.96, @"reset_time": fiveReset}]}]}}};
    CLBQuotaSnapshot *geminiFixture = CLBQuotaSnapshotFromAgyUsage(payload, now);
    [self applyGeminiSnapshot:geminiFixture error:nil];
    [self applyGeminiSnapshot:nil error:[NSError errorWithDomain:@"test" code:1 userInfo:nil]];
    _providerControl.selectedSegment = 1;
    [self selectPanelProvider:_providerControl];
    BOOL providerPassed = _contextGemini && !_fiveHourDialView.hidden
        && geminiFixture != nil && _hasCachedQuota && !_cachedFromAccountAPI
        && [_periodValue.stringValue hasPrefix:@"5h 重置"]
        && !_fiveHourCountdownValue.hidden && [_fiveHourCountdownValue.stringValue containsString:@"倒计时"]
        && _statusContent.plan.remaining == 21.0;
    _reserveSlider.doubleValue = 20;
    [self changeReserveDraft:_reserveSlider];
    providerPassed = providerPassed && _hasPlanningDraft && _reserveDraft == 20
        && _statusContent.plan.remaining == 21.0;
    _providerControl.selectedSegment = 0;
    [self selectPanelProvider:_providerControl];
    providerPassed = providerPassed && !_contextGemini && _hasPlanningDraft && _reserveDraft == 25;
    [self cancelPlanningDraft:nil];
    _providerControl.selectedSegment = 1;
    [self selectPanelProvider:_providerControl];
    providerPassed = providerPassed && _hasPlanningDraft && _reserveDraft == 20;
    [self confirmPlanningDraft:nil];
    providerPassed = providerPassed && _reservePreference == 20
        && [testDefaults integerForKey:CLBReservePercentDefaultsKey] == codexReserveStored
        && [testDefaults dictionaryForKey:@"HuazhouGeminiPlanningV1"] != nil;
    CLBGeminiDefaults *reloadedGemini = [[CLBGeminiDefaults alloc] initWithBacking:testDefaults];
    CLBPlanState reloadedPlan = CLBLoadPlanStateForCycle(reloadedGemini, _cachedCycleIdentity,
        _segmentCount, _reservePreference, _workdayMask, NULL);
    providerPassed = providerPassed && reloadedPlan.active.reserve == 20.0;
    _reserveSlider.doubleValue = 10;
    [self changeReserveDraft:_reserveSlider];
    [self cancelPlanningDraft:nil];
    providerPassed = providerPassed && _reservePreference == 20 && !_hasPlanningDraft;
    [self selectStatusProvider:_providerMenuItems[CLBStatusProviderSplitRing]];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderSplitRing
        && _statusContent.codexWeeklyFill == 21.0 && _statusContent.geminiWeeklyFill == 51.0
        && _providerMenuItems[CLBStatusProviderSplitRing].state == NSControlStateValueOn
        && [testDefaults integerForKey:CLBStatusProviderModeDefaultsKey] == CLBStatusProviderSplitRing;
    _statusShowsGemini = YES;
    [self updateProviderStatus];
    providerPassed = providerPassed && _statusContent.showsGemini
        && _statusContent.plan.remaining == 51.0 && _statusContent.fiveHourRemainingPercent == 96.0
        && _statusContent.codexHasFiveHour && _statusContent.geminiHasFiveHour
        && _statusContent.codexFiveHourReset != _statusContent.geminiFiveHourReset;
    double activeGeminiFill = _statusContent.geminiSecondaryFill;
    _reserveSlider.doubleValue = 10;
    [self changeReserveDraft:_reserveSlider];
    [self updateProviderStatus];
    providerPassed = providerPassed && _statusContent.geminiSecondaryFill == activeGeminiFill;
    [self cancelPlanningDraft:nil];
    CLBRingArc full = CLBRemainingRingArc(100, 0);
    CLBRingArc eighty = CLBRemainingRingArc(80, 0);
    CLBRingArc right = CLBRemainingRingArc(50, 1);
    CLBRingArc left = CLBRemainingRingArc(50, 2);
    CLBRingArc rightFull = CLBRemainingRingArc(100, 1);
    CLBRingArc leftFull = CLBRemainingRingArc(100, 2);
    NSRect inner = NSMakeRect(0, 0, 15, 8);
    NSRect topFill = CLBSplitBatteryFill(inner, 80, YES);
    NSRect bottomFill = CLBSplitBatteryFill(inner, 40, NO);
    BOOL indicatorPassed = full.start == 90 && full.end == 450 && !full.clockwise
        && fabs(eighty.end - 378) < 0.001 && !eighty.clockwise
        && right.start == -90 && fabs(right.end) < 0.001 && !right.clockwise
        && left.start == -90 && left.end == -180 && left.clockwise
        && rightFull.end == 90 && leftFull.end == -270
        && fabs(NSWidth(topFill) - 12) < 0.001 && fabs(NSWidth(bottomFill) - 6) < 0.001
        && fabs((NSMinY(topFill) - NSMaxY(bottomFill)) - 2.0) < 0.001;
    BOOL geometryPassed = indicatorPassed;
    CLBBatteryStatusView *alignmentView = [[CLBBatteryStatusView alloc] initWithFrame:NSMakeRect(0, 0, 240, 24)];
    alignmentView.providerMode = CLBStatusProviderRotate;
    alignmentView.displayMode = CLBStatusDisplayModeBattery;
    alignmentView.codexWeeklyText = @"97%";
    alignmentView.geminiWeeklyText = @"51%";
    alignmentView.codexSecondaryText = @"08%";
    alignmentView.geminiSecondaryText = @"51%";
    NSColor *testColor = NSColor.labelColor;
    CGFloat twoDigitWidth = ceil([@"00%" sizeWithAttributes:[alignmentView numberAttributesWithColor:testColor]].width);
    CGFloat slot = [alignmentView numberSlotWidthForText:@"97%" otherText:@"51%" color:testColor];
    CGFloat widthCodex = [alignmentView requiredWidthForWeeklyText:@"97%" todayText:@"08%"];
    alignmentView.showsGemini = YES;
    CGFloat widthGemini = [alignmentView requiredWidthForWeeklyText:@"51%" todayText:@"51%"];
    CGFloat largerSlot = [alignmentView numberSlotWidthForText:@"51%" otherText:@"100%" color:testColor];
    CGFloat negativeSlot = [alignmentView numberSlotWidthForText:@"08%" otherText:@"−05%" color:testColor];
    CGFloat clockRotateWidth = alignmentView.requiredWidth;
    alignmentView.providerMode = CLBStatusProviderSplitRing;
    CGFloat clockDoubleWidth = alignmentView.requiredWidth;
    CGFloat batteryWidth = alignmentView.requiredWidth;
    alignmentView.displayMode = CLBStatusDisplayModeRing;
    CGFloat ringWidth = alignmentView.requiredWidth;
    indicatorPassed = indicatorPassed && slot == twoDigitWidth && widthCodex == widthGemini
        && largerSlot > slot && negativeSlot > slot && clockDoubleWidth == clockRotateWidth
        && batteryWidth - ringWidth == 12
        && [[alignmentView percentStringForValue:8] isEqual:@"08%"]
        && [[alignmentView percentStringForValue:-5] isEqual:@"−05%"];
    BOOL alignmentPassed = indicatorPassed;
    indicatorPassed = indicatorPassed && [[_codexColorMenu itemWithTag:0] state] == NSControlStateValueOn
        && [[_geminiColorMenu itemWithTag:2] state] == NSControlStateValueOn
        && [_codexColorMenu itemWithTag:0].image != nil
        && [_geminiColorMenu itemWithTag:2].image != nil
        && [_settingsMenu itemWithTitle:@"Codex 色调"].image != nil
        && [_settingsMenu itemWithTitle:@"Gemini 色调"].image != nil;
    BOOL initialColorsPassed = indicatorPassed;
    [self selectAgentColor:[_codexColorMenu itemWithTag:4]];
    [self selectAgentColor:[_geminiColorMenu itemWithTag:5]];
    indicatorPassed = indicatorPassed && [testDefaults integerForKey:CLBCodexColorDefaultsKey] == 4
        && [testDefaults integerForKey:CLBGeminiColorDefaultsKey] == 5
        && [[_codexColorMenu itemWithTag:4] state] == NSControlStateValueOn
        && [[_geminiColorMenu itemWithTag:5] state] == NSControlStateValueOn
        && [[_statusContent.codexColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]
            isEqual:[CLBAgentColor(4) colorUsingColorSpace:NSColorSpace.sRGBColorSpace]]
        && [[_statusContent.geminiColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]
            isEqual:[CLBAgentColor(5) colorUsingColorSpace:NSColorSpace.sRGBColorSpace]];
    [self toggleMonochrome:nil];
    indicatorPassed = indicatorPassed && [testDefaults boolForKey:CLBStatusMonochromeDefaultsKey]
        && _monochromeItem.state == NSControlStateValueOn && _statusContent.monochrome
        && [_statusContent.codexColor isEqual:NSColor.labelColor]
        && [_statusContent.geminiColor isEqual:NSColor.labelColor];
    NSString *monoScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_MONO_SCREENSHOT"];
    if (monoScreenshot.length) {
        [_statusContent setFrameSize:NSMakeSize(_statusContent.requiredWidth, NSHeight(_statusContent.frame))];
        indicatorPassed = indicatorPassed && CLBWriteViewPNG(_statusContent, monoScreenshot);
    }
    [self toggleMonochrome:nil];
    indicatorPassed = indicatorPassed && ![testDefaults boolForKey:CLBStatusMonochromeDefaultsKey]
        && !_statusContent.monochrome && _monochromeItem.state == NSControlStateValueOff;
    if (!indicatorPassed) fprintf(stderr, "indicator stages geometry=%d alignment=%d defaults=%d colors=%d\n",
        geometryPassed, alignmentPassed, initialColorsPassed, indicatorPassed);
    NSString *geminiScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_GEMINI_SCREENSHOT"];
    if (geminiScreenshot.length) providerPassed = providerPassed && CLBWriteViewPNG(_panel.contentView, geminiScreenshot);
    NSString *splitScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_SPLIT_SCREENSHOT"];
    if (splitScreenshot.length) {
        [_statusContent setFrameSize:NSMakeSize(_statusContent.requiredWidth, NSHeight(_statusContent.frame))];
        providerPassed = providerPassed && CLBWriteViewPNG(_statusContent, splitScreenshot);
    }
    [self selectStatusProvider:_providerMenuItems[CLBStatusProviderRotate]];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderRotate
        && _providerMenuItems[CLBStatusProviderRotate].state == NSControlStateValueOn;
    [self toggleShowCodex:nil];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderGemini
        && _showCodexItem.state == NSControlStateValueOff
        && _showGeminiItem.state == NSControlStateValueOn
        && _statusContent.plan.remaining == 51.0
        && [testDefaults integerForKey:CLBStatusProviderModeDefaultsKey] == CLBStatusProviderGemini;
    [self selectGeminiStatusQuota:_geminiFiveHourStatusItem];
    providerPassed = providerPassed && _geminiStatusQuotaMode == CLBStatusQuotaModeFiveHour
        && _statusQuotaMode == CLBStatusQuotaModeDaily
        && _statusContent.quotaMode == CLBStatusQuotaModeFiveHour
        && [testDefaults integerForKey:CLBGeminiStatusQuotaModeDefaultsKey] == CLBStatusQuotaModeFiveHour;
    [self selectGeminiStatusQuota:_geminiDailyStatusItem];
    [self selectStatusProvider:_providerMenuItems[CLBStatusProviderCodex]];
    providerPassed = providerPassed && _statusContent.plan.remaining == 21.0
        && _showCodexItem.state == NSControlStateValueOn
        && _showGeminiItem.state == NSControlStateValueOff
        && _providerMenuItems[CLBStatusProviderCodex].state == NSControlStateValueOn;
    BOOL passed = buttonGeometry && activeUI && previewPassed && previewColorsPassed
        && refreshButtonPassed && refreshSuccessPassed && refreshFailurePassed
        && refreshQuietPassed
        && settingsButtonPassed
        && cancelKeyboardPassed
        && cancelPassed && nonWorkingPreviewPassed && commitPassed
        && fitPassed && undoUIPassed && statusQuotaModePassed && statusDisplayModePassed && finalDayUI
        && providerPassed && indicatorPassed;
    if (!indicatorPassed) fprintf(stderr, "status indicator self-test failed\n");
    if (!providerPassed) fprintf(stderr, "dual provider self-test failed\n");
    if (!passed) {
        fprintf(stderr, "ui geometry=%d active=%d refresh=%d success=%d failure=%d quiet=%d settings=%d preview=%d colors=%d keyboard=%d cancel=%d nonwork=%d commit=%d fit=%d undo=%d quotaMode=%d displayMode=%d final=%d panel=%.0f today=%s alloc=%s tier=%s period=%ld reserve=%.0f day7=%.0f\n",
                buttonGeometry, activeUI, refreshButtonPassed, refreshSuccessPassed,
                refreshFailurePassed, refreshQuietPassed, settingsButtonPassed,
                previewPassed, previewColorsPassed,
                cancelKeyboardPassed, cancelPassed,
                nonWorkingPreviewPassed, commitPassed, fitPassed, undoUIPassed,
                statusQuotaModePassed, statusDisplayModePassed, finalDayUI,
                NSHeight(_panel.frame),
                _todayValue.stringValue.UTF8String, _allocationValue.stringValue.UTF8String,
                _tierValue.stringValue.UTF8String, (long)_cachedCurrentPeriod,
                _chartView.plan.allocation.reserve, _chartView.plan.allocation.dayQuotas[6]);
    }
    [_panel close];
    [testDefaults removePersistentDomainForName:suite];
    return passed;
}

@end


static int CLBRunSelfTest(void) {
    CLBAllocation defaults = CLBDefaultAllocation();
    CLBAllocation five = CLBDefaultAllocationForMask(5, 30, 31);
    CLBAllocation fiveZero = CLBDefaultAllocationForMask(5, 0, 31);
    CLBAllocation mask61 = CLBDefaultAllocationForMask(5, 30, 61);
    BOOL defaultsPassed = CLBAllocationIsValid(defaults)
        && defaults.workdayMask == 127 && defaults.reserve == 30.0
        && CLBSumDays(defaults, 7) == 70.0
        && five.workdayMask == 31 && five.reserve == 30.0
        && five.dayQuotas[0] == 14.0 && five.dayQuotas[4] == 14.0
        && five.dayQuotas[5] == 0.0 && five.dayQuotas[6] == 0.0
        && fiveZero.reserve == 0.0
        && fiveZero.dayQuotas[0] == 20.0 && fiveZero.dayQuotas[4] == 20.0
        && fiveZero.dayQuotas[5] == 0.0 && fiveZero.dayQuotas[6] == 0.0
        && CLBEffectiveAllocation(fiveZero, 7).dayQuotas[6] == 0.0
        && mask61.dayQuotas[0] == 14.0 && mask61.dayQuotas[1] == 0.0
        && mask61.dayQuotas[2] == 14.0 && mask61.dayQuotas[5] == 14.0
        && mask61.dayQuotas[6] == 0.0
        && CLBNormalizeWorkdayMask(61, 3) == 13
        && CLBNormalizeWorkdayMask(13, 5) == 31
        && CLBNormalizeWorkdayMask(31, 7) == 127;

    NSTimeInterval cycleStart = 1786000000.0;
    NSTimeInterval resetAt = cycleStart + 7.0 * 86400.0;
    BOOL periodsPassed = CLBCurrentPeriodForCycle(cycleStart, resetAt, 10080) == 1
        && CLBCurrentPeriodForCycle(cycleStart + 86399.0, resetAt, 10080) == 1
        && CLBCurrentPeriodForCycle(cycleStart + 86400.0, resetAt, 10080) == 2
        && CLBCurrentPeriodForCycle(cycleStart + 6.0 * 86400.0, resetAt, 10080) == 7;
    NSString *identityA = CLBQuotaCycleIdentity(resetAt, 10080);
    NSString *identityB = CLBQuotaCycleIdentity(resetAt + 1.0, 10080);
    BOOL refreshOrderingPassed = periodsPassed
        && CLBRefreshRequestIsCurrent(2, 1)
        && !CLBRefreshRequestIsCurrent(1, 2)
        && ![identityA isEqualToString:identityB]
        && CLBCurrentPeriodForCycle(cycleStart + 86400.0, resetAt, 10080) == 2;

    NSCalendar *localCalendar = [NSCalendar currentCalendar];
    localCalendar.timeZone = NSTimeZone.localTimeZone;
    NSDateComponents *cycleComponents =
        [localCalendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay)
                          fromDate:NSDate.date];
    cycleComponents.hour = 20;
    cycleComponents.minute = 37;
    cycleComponents.second = 0;
    NSDate *localCycleDate = [localCalendar dateFromComponents:cycleComponents];
    NSDate *localCycleDay = [localCalendar startOfDayForDate:localCycleDate];
    NSDate *localTuesdayDay = [localCalendar dateByAddingUnit:NSCalendarUnitDay
                                                         value:5
                                                        toDate:localCycleDay
                                                       options:0];
    NSDateComponents *tuesdayComponents =
        [localCalendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay)
                          fromDate:localTuesdayDay];
    tuesdayComponents.hour = 13;
    tuesdayComponents.minute = 0;
    tuesdayComponents.second = 0;
    NSDate *localTuesday13 = [localCalendar dateFromComponents:tuesdayComponents];
    tuesdayComponents.hour = 21;
    NSDate *localTuesday21 = [localCalendar dateFromComponents:tuesdayComponents];
    NSDate *localWednesdayDay = [localCalendar dateByAddingUnit:NSCalendarUnitDay
                                                            value:1
                                                           toDate:localTuesdayDay
                                                          options:0];
    NSDateComponents *wednesdayComponents =
        [localCalendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay)
                          fromDate:localWednesdayDay];
    wednesdayComponents.hour = 0;
    wednesdayComponents.minute = 1;
    wednesdayComponents.second = 0;
    NSDate *localWednesday001 = [localCalendar dateFromComponents:wednesdayComponents];
    BOOL localTodayPassed = CLBLocalTodayOrdinalForCycle(
        localTuesday13.timeIntervalSince1970, localCycleDate.timeIntervalSince1970
    ) == 6
        && CLBLocalTodayOrdinalForCycle(
            localTuesday21.timeIntervalSince1970, localCycleDate.timeIntervalSince1970
        ) == 6
        && CLBLocalTodayOrdinalForCycle(
            localWednesday001.timeIntervalSince1970, localCycleDate.timeIntervalSince1970
        ) == 7;

    CLBAllocation nonWorking = CLBDefaultAllocationForMask(5, 30, 117);
    CLBQuotaPlan nonWorkingNormal = CLBMakePlan(10.0, 2, nonWorking);
    CLBQuotaPlan nonWorkingReserve = CLBMakePlan(15.0, 2, nonWorking);
    CLBQuotaPlan nonWorkingDanger = CLBMakePlan(45.0, 2, nonWorking);
    BOOL nonWorkingPassed = nonWorking.dayQuotas[1] == 0.0
        && isnan(nonWorkingNormal.signedDailyPercent)
        && isnan(nonWorkingReserve.signedDailyPercent)
        && isnan(nonWorkingDanger.signedDailyPercent)
        && nonWorkingNormal.tier == CLBQuotaTierDaily
        && nonWorkingReserve.tier == CLBQuotaTierReserve
        && nonWorkingDanger.tier == CLBQuotaTierDanger
        && [CLBPercentString(nonWorkingReserve.signedDailyPercent) isEqual:@"—"]
        && [CLBStatusTodayColor(nonWorkingNormal) isEqual:CLBStatusWeeklyColor()]
        && [CLBStatusTodayColor(nonWorkingReserve) isEqual:CLBReserveColor()]
        && [CLBStatusTodayColor(nonWorkingDanger) isEqual:CLBDangerColor()]
        && !CLBCanReplan(nonWorkingReserve, NO);

    CLBQuotaPlan n7Surplus = CLBMakePlan(15.0, 3, defaults);
    CLBQuotaPlan n7Normal = CLBMakePlan(25.0, 3, defaults);
    CLBQuotaPlan n7Reserve = CLBMakePlan(35.0, 3, defaults);
    CLBQuotaPlan n7Danger = CLBMakePlan(61.0, 3, defaults);
    CLBQuotaPlan n5Surplus = CLBMakePlan(14.0, 3, five);
    CLBQuotaPlan n5Normal = CLBMakePlan(35.0, 3, five);
    CLBQuotaPlan n5Reserve = CLBMakePlan(44.0, 3, five);
    CLBQuotaPlan n5Danger = CLBMakePlan(73.0, 3, five);
    BOOL balancePassed = n7Surplus.signedDailyPercent == 150.0
        && n7Normal.signedDailyPercent == 50.0
        && n7Reserve.signedDailyPercent == -50.0
        && n7Danger.signedDailyPercent == -310.0
        && n5Surplus.signedDailyPercent == 200.0
        && n5Normal.signedDailyPercent == 50.0
        && n5Reserve.signedDailyPercent == -14.0
        && n5Danger.signedDailyPercent == -221.0
        && [CLBStatusTodayColor(n5Surplus) isEqual:CLBDailyColor()]
        && [CLBStatusTodayColor(n5Normal) isEqual:CLBStatusWeeklyColor()]
        && [CLBStatusTodayColor(n5Reserve) isEqual:CLBReserveColor()]
        && [CLBStatusTodayColor(n5Danger) isEqual:CLBDangerColor()]
        && [CLBPercentString(n5Reserve.signedDailyPercent) isEqual:@"−14%"];

    CLBAllocation finalUnderlying = five;
    CLBAllocation finalEffective = CLBEffectiveAllocation(finalUnderlying, 7);
    CLBQuotaPlan final79 = CLBMakePlan(79.0, 7, finalUnderlying);
    CLBQuotaPlan final100 = CLBMakePlan(100.0, 7, finalUnderlying);
    CLBQuotaPlan final101 = CLBMakePlan(101.0, 7, finalUnderlying);
    BOOL finalReleasePassed = finalUnderlying.reserve == 30.0
        && finalUnderlying.dayQuotas[6] == 0.0
        && finalEffective.reserve == 0.0
        && finalEffective.dayQuotas[6] == 30.0
        && final79.signedDailyPercent == 70.0
        && final79.tier == CLBQuotaTierDaily
        && final100.signedDailyPercent == 0.0
        && final101.tier == CLBQuotaTierDanger
        && final101.dangerUsed == 1.0
        && !CLBCanReplan(final79, NO);

    CLBAllocation mild = mask61;
    CLBAllocation danger = mask61;
    BOOL replannedMild = CLBReplanAllocation(mask61, 31.0, 3, &mild);
    BOOL replannedDanger = CLBReplanAllocation(mask61, 65.0, 3, &danger);
    BOOL replanPassed = replannedMild
        && mild.dayQuotas[0] == 14.0 && mild.dayQuotas[1] == 0.0
        && mild.dayQuotas[2] == 17.0 && mild.reserve == 27.0
        && replannedDanger
        && danger.dayQuotas[0] == 14.0 && danger.dayQuotas[1] == 0.0
        && danger.dayQuotas[2] == 51.0
        && danger.dayQuotas[3] == 9.0 && danger.dayQuotas[4] == 9.0
        && danger.dayQuotas[5] == 9.0 && danger.dayQuotas[6] == 0.0
        && danger.reserve == 8.0;

    CLBAllocation directional = {
        .dayQuotas = {10, 10, 10, 10, 10, 24, 10},
        .reserve = 16,
        .segmentCount = 7,
        .workdayMask = 127,
    };
    CLBBarUsage usage74 = CLBMakeBarUsage(CLBMakePlan(74.0, 6, directional));
    CLBBarUsage usage75 = CLBMakeBarUsage(CLBMakePlan(75.0, 6, directional));
    CLBBarUsage usage91 = CLBMakeBarUsage(CLBMakePlan(91.0, 6, directional));
    BOOL directionalPassed = usage74.normalStart == 16.0 && usage74.normalWidth == 74.0
        && usage75.reserveStart == 15.0 && usage75.reserveWidth == 1.0
        && usage91.dangerStart == 90.0 && usage91.dangerWidth == 1.0;

    NSString *officialIdentity = CLBQuotaCycleIdentity(resetAt, 10080);
    NSString *profile61 = CLBProfileIdentity(officialIdentity, 5, 30, 61);
    NSString *profile31 = CLBProfileIdentity(officialIdentity, 5, 30, 31);
    NSString *suite = [NSString stringWithFormat:@"io.github.Houxu-CHEN.Huazhou.selftest.%d",
                       NSProcessInfo.processInfo.processIdentifier];
    NSUserDefaults *testDefaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    [testDefaults removePersistentDomainForName:suite];
    CLBPlanState state61 = {.initial = mask61, .active = mild};
    CLBPersistPlanState(testDefaults, state61, officialIdentity, 30);
    BOOL loadReset = YES;
    CLBPlanState loaded61 = CLBLoadPlanStateForCycle(
        testDefaults, officialIdentity, 5, 30, 61, &loadReset
    );
    BOOL otherReset = NO;
    CLBPlanState loaded31 = CLBLoadPlanStateForCycle(
        testDefaults, officialIdentity, 5, 30, 31, &otherReset
    );
    BOOL profilePassed = !loadReset && CLBAllocationsEqual(loaded61.initial, mask61)
        && CLBAllocationsEqual(loaded61.active, mild)
        && otherReset && CLBAllocationsEqual(loaded31.initial, five)
        && ![profile61 isEqualToString:profile31]
        && [[testDefaults stringForKey:CLBPlanCycleIdentityDefaultsKey] isEqual:profile31]
        && [testDefaults integerForKey:CLBWorkdayMaskDefaultsKey] == 31;

    NSString *legacySuite = [suite stringByAppendingString:@".legacy"];
    NSUserDefaults *legacyDefaults = [[NSUserDefaults alloc] initWithSuiteName:legacySuite];
    [legacyDefaults removePersistentDomainForName:legacySuite];
    NSString *legacyIdentity = [NSString stringWithFormat:@"%@:segments:5:reserve:30", officialIdentity];
    NSDictionary *legacyPlan = @{
        @"segmentCount": @5,
        @"initialReserve": @30,
        @"activeReserve": @30,
        @"initialDays": @[@14, @14, @14, @14, @14],
        @"activeDays": @[@14, @14, @14, @14, @14],
    };
    [legacyDefaults setObject:@{legacyIdentity: legacyPlan} forKey:CLBPlanProfilesDefaultsKey];
    [legacyDefaults setObject:officialIdentity forKey:CLBPlanProfilesOfficialIdentityDefaultsKey];
    BOOL legacyReset = YES;
    CLBPlanState migrated = CLBLoadPlanStateForCycle(
        legacyDefaults, officialIdentity, 5, 30, 31, &legacyReset
    );
    BOOL legacyPassed = !legacyReset && CLBAllocationsEqual(migrated.initial, five)
        && [[legacyDefaults stringForKey:CLBPlanCycleIdentityDefaultsKey] isEqual:profile31];

    CLBPlanState undoState = CLBUndoPlanState(state61);
    BOOL undoPassed = CLBPlanStateHasUndo(state61)
        && CLBAllocationsEqual(undoState.active, mask61)
        && !CLBPlanStateHasUndo(undoState);

    CLBBatteryStatusView *statusView = [[CLBBatteryStatusView alloc]
        initWithFrame:NSMakeRect(0, 0, 200, 24)];
    CGFloat width = [statusView requiredWidthForWeeklyText:@"21%" todayText:@"−310%"];
    NSFont *labelFont = statusView.labelAttributes[NSFontAttributeName];
    NSFont *numberFont = [statusView numberAttributesWithColor:NSColor.labelColor][NSFontAttributeName];
    CGFloat fiveLabelCenters[7];
    CLBChartDayLabelCenters(five, 272.0, fiveLabelCenters);
    BOOL fiveLabelsReadable = fiveLabelCenters[6] <= 267.0;
    for (NSInteger index = 1; index < 7 && fiveLabelsReadable; index++) {
        fiveLabelsReadable = fiveLabelCenters[index] - fiveLabelCenters[index - 1] >= 12.0;
    }
    BOOL statusPassed = [CLBStatusDailyLabel isEqual:@"日"]
        && width > 0.0 && labelFont.pointSize == numberFont.pointSize
        && fiveLabelsReadable
        && CLBWorkdayCount(61) == 5
        && fabs(((272.0 - 3.0 * 6.0) / 7.0) * 7.0 + 3.0 * 6.0 - 272.0) < 0.001;
    BOOL workdayUIPassed = [[CLBWebMenuDelegate new] runWorkdayUITest];

    [testDefaults removePersistentDomainForName:suite];
    [legacyDefaults removePersistentDomainForName:legacySuite];

    BOOL passed = defaultsPassed && periodsPassed && refreshOrderingPassed && localTodayPassed
        && nonWorkingPassed && balancePassed
        && finalReleasePassed && replanPassed && directionalPassed
        && profilePassed && legacyPassed && undoPassed && statusPassed
        && workdayUIPassed
        && CLBSnapshotOrderAllows(NO, 0.0, 1.0)
        && !CLBSnapshotOrderAllows(YES, 2.0, 1.0);
    if (!passed) {
        fprintf(stderr, "checks defaults=%d periods=%d refresh=%d localToday=%d nonwork=%d balance=%d final=%d replan=%d directional=%d profile=%d legacy=%d undo=%d status=%d ui=%d\n",
                defaultsPassed, periodsPassed, refreshOrderingPassed, localTodayPassed, nonWorkingPassed, balancePassed, finalReleasePassed,
                replanPassed, directionalPassed, profilePassed, legacyPassed,
                undoPassed, statusPassed, workdayUIPassed);
    }
    fprintf(passed ? stdout : stderr,
            "WebMenuApp self-test: %s (mask61=%lu profile=%s statusWidth=%.0f)\n",
            passed ? "PASS" : "FAIL", (unsigned long)mask61.workdayMask,
            profile61.UTF8String, width);
    return passed ? 0 : 1;
}
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--self-test") == 0) return CLBRunSelfTest();
        if (argc == 4 && strcmp(argv[1], "--render-bar-sample") == 0) {
            return CLBRenderBarSample(strtod(argv[2], NULL), @(argv[3]));
        }
        NSApplication *application = NSApplication.sharedApplication;
        CLBWebMenuDelegate *delegate = [CLBWebMenuDelegate new];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
