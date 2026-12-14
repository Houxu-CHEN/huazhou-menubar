#import "CLBPlanningModel.h"
#import "CLBLocalization.h"
#include <math.h>

NSString *const CLBChartModeDefaultsKey = @"HuazhouChartModeV1";
NSString *const CLBDayQuotasDefaultsKey = @"HuazhouDayQuotasV1";
NSString *const CLBReserveDefaultsKey = @"HuazhouReserveV1";
NSString *const CLBInitialDayQuotasDefaultsKey = @"HuazhouInitialDayQuotasV1";
NSString *const CLBInitialReserveDefaultsKey = @"HuazhouInitialReserveV1";
NSString *const CLBPlanCycleIdentityDefaultsKey = @"HuazhouPlanCycleIdentityV1";
NSString *const CLBSegmentCountDefaultsKey = @"HuazhouSegmentCountV1";
NSString *const CLBReservePercentDefaultsKey = @"HuazhouReservePercentV1";
NSString *const CLBWorkdayMaskDefaultsKey = @"HuazhouWorkdayMaskV1";
NSString *const CLBSchedulePolicyDefaultsKey = @"HuazhouSchedulePolicyV1";
NSString *const CLBPlanProfilesDefaultsKey = @"HuazhouPlanProfilesV2";
NSString *const CLBPlanProfilesOfficialIdentityDefaultsKey = @"HuazhouPlanProfilesOfficialIdentityV2";
NSString *const CLBStatusPositionMigrationKey = @"HuazhouStatusPositionV2Migrated";
NSString *const CLBStatusPreferredPositionKey = @"NSStatusItem Preferred Position Item-0";
NSString *const CLBStatusDailyLabel = @"日";
NSString *const CLBStatusFiveHourLabel = @"5h";
NSString *const CLBStatusQuotaModeDefaultsKey = @"HuazhouStatusQuotaModeV1";
NSString *const CLBStatusWindowsMaskDefaultsKey = @"HuazhouStatusWindowsMaskV1";
NSUInteger CLBStatusWindowsMask(NSUserDefaults *defaults) {
    NSUInteger mask = [defaults objectForKey:CLBStatusWindowsMaskDefaultsKey]
        ? (NSUInteger)[defaults integerForKey:CLBStatusWindowsMaskDefaultsKey] : 3;
    mask &= 7;
    return mask ? mask : 1;
}
NSString *const CLBGeminiStatusQuotaModeDefaultsKey = @"HuazhouGeminiStatusQuotaModeV1";
NSString *const CLBStatusDisplayModeDefaultsKey = @"HuazhouStatusDisplayModeV1";
NSString *const CLBStatusProviderModeDefaultsKey = @"HuazhouStatusProviderModeV1";
NSString *const CLBVisibleProvidersMaskDefaultsKey = @"HuazhouVisibleProvidersMaskV1";
NSString *const CLBDualLayoutModeDefaultsKey = @"HuazhouDualLayoutModeV1";
NSString *const CLBStatusMonochromeDefaultsKey = @"HuazhouStatusMonochromeV1";
NSString *const CLBCodexColorDefaultsKey = @"HuazhouCodexColorV1";
NSString *const CLBGeminiColorDefaultsKey = @"HuazhouGeminiColorV1";
NSString *const CLBTrackGeminiThirdPartyDefaultsKey = @"HuazhouTrackGeminiThirdPartyV1";
NSString *const CLBClaudeColorDefaultsKey = @"HuazhouClaudeColorV1";
NSString *const CLBClaudeStatusQuotaModeDefaultsKey = @"HuazhouClaudeStatusQuotaModeV1";
NSString *const CLBFiveHourClockDirectionDefaultsKey = @"HuazhouFiveHourClockDirectionV1";
NSString *const CLBRotateIntervalSecondsDefaultsKey = @"HuazhouRotateIntervalSeconds";
NSString *const CLBLegacyDefaultsDomain = @"com.cataster.HuazhouWebMenu";
NSString *const CLBDefaultsMigrationKey = @"HuazhouPublicIdentityMigrationV1";
const CGFloat CLBPanelWidth = 300.0;
const CGFloat CLBPanelHeight = 340.0;
const CGFloat CLBPlanningExpansion = 228.0;
const NSUInteger CLBAllWorkdaysMask = 0x7f;

void CLBMigrateChartModeToBar(NSUserDefaults *defaults) {
    if ([[defaults stringForKey:CLBChartModeDefaultsKey] isEqualToString:@"bar"]) return;
    [defaults setObject:@"bar" forKey:CLBChartModeDefaultsKey];
    [defaults synchronize];
}

BOOL CLBProviderModeIsSingle(CLBStatusProviderMode mode) {
    return mode == CLBStatusProviderCodex || mode == CLBStatusProviderGemini || mode == CLBStatusProviderClaude
        || mode == CLBStatusProviderClaudeThirdParty;
}

NSArray<NSNumber *> *CLBProviderRotateIntervalChoices(void) {
    return @[@1, @2, @3, @5, @10, @15, @30];
}

NSTimeInterval CLBSanitizeProviderRotateInterval(NSTimeInterval interval) {
    for (NSNumber *choice in CLBProviderRotateIntervalChoices()) {
        if (fabs(interval - choice.doubleValue) < 0.0001) return choice.doubleValue;
    }
    return 5.0;
}

NSTimeInterval CLBLoadProviderRotateInterval(NSUserDefaults *defaults) {
    if (![defaults objectForKey:CLBRotateIntervalSecondsDefaultsKey]) return 5.0;
    return CLBSanitizeProviderRotateInterval(
        [defaults doubleForKey:CLBRotateIntervalSecondsDefaultsKey]
    );
}

CLBVisibleProvidersMask CLBLoadVisibleProvidersMask(NSUserDefaults *defaults) {
    NSUInteger stored = [defaults integerForKey:CLBVisibleProvidersMaskDefaultsKey];
    CLBVisibleProvidersMask mask = stored & CLBAllVisibleProviders;
    if (!mask) {
        switch ([defaults integerForKey:CLBStatusProviderModeDefaultsKey]) {
            case CLBStatusProviderGemini: mask = CLBVisibleProviderGemini; break;
            case CLBStatusProviderClaude: mask = CLBVisibleProviderClaude; break;
            case CLBStatusProviderClaudeThirdParty: mask = CLBVisibleProviderGemini; break;
            case CLBStatusProviderRotate:
            case CLBStatusProviderSplitRing: mask = CLBVisibleProviderCodex | CLBVisibleProviderGemini; break;
            default: mask = CLBVisibleProviderCodex; break;
        }
    }
    if (mask != stored) [defaults setInteger:mask forKey:CLBVisibleProvidersMaskDefaultsKey];
    return mask;
}

CLBVisibleProvidersMask CLBNextVisibleProvider(CLBVisibleProvidersMask mask, CLBVisibleProvidersMask current) {
    CLBVisibleProvidersMask first = 0;
    for (CLBVisibleProvidersMask provider = CLBVisibleProviderCodex;
         provider <= CLBVisibleProviderClaude; provider <<= 1) {
        if (!(mask & provider)) continue;
        if (!first) first = provider;
        if (provider > current) return provider;
    }
    return first;
}

CLBStatusProviderMode CLBStatusProviderModeForMask(CLBVisibleProvidersMask mask, CLBStatusProviderMode multiLayout) {
    switch (mask) {
        case CLBVisibleProviderCodex: return CLBStatusProviderCodex;
        case CLBVisibleProviderGemini: return CLBStatusProviderGemini;
        case CLBVisibleProviderClaude: return CLBStatusProviderClaude;
        case CLBVisibleProviderClaudeThirdParty: return CLBStatusProviderClaudeThirdParty;
        default: return multiLayout == CLBStatusProviderRotate ? CLBStatusProviderRotate : CLBStatusProviderSplitRing;
    }
}

double CLBClamp(double value, double minimum, double maximum) {
    return MIN(maximum, MAX(minimum, value));
}

NSInteger CLBValidSegmentCount(NSInteger segmentCount) {
    return MIN(7, MAX(1, segmentCount));
}

NSInteger CLBValidReservePercent(NSInteger reservePercent, NSInteger segmentCount) {
    return MIN(100 - CLBValidSegmentCount(segmentCount), MAX(0, reservePercent));
}

NSInteger CLBWorkdayCount(NSUInteger mask) {
    NSInteger count = 0;
    for (NSInteger index = 0; index < 7; index++) count += (mask >> index) & 1;
    return count;
}

NSUInteger CLBSanitizeWorkdayMask(NSUInteger mask) {
    mask &= CLBAllWorkdaysMask;
    return mask == 0 ? CLBAllWorkdaysMask : mask;
}

NSInteger CLBMaximumReservePercentForMask(NSUInteger mask) {
    return 100 - CLBWorkdayCount(CLBSanitizeWorkdayMask(mask));
}

NSInteger CLBValidReservePercentForMask(NSInteger reservePercent, NSUInteger mask) {
    return MIN(CLBMaximumReservePercentForMask(mask), MAX(0, reservePercent));
}

void CLBPersistSchedulePolicy(NSUserDefaults *defaults,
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

void CLBMigrateLegacyDefaults(NSUserDefaults *defaults) {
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

NSUInteger CLBNormalizeWorkdayMask(NSUInteger mask, NSInteger segmentCount) {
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

BOOL CLBWorkdayIsSelected(NSUInteger mask, NSInteger index) {
    return index >= 0 && index < 7 && (mask & (1UL << index)) != 0;
}

CLBAllocation CLBDefaultAllocationForPreferences(NSInteger segmentCount,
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
        allocation.dayLevels[index] = 2;
        allocation.dayQuotas[index] = base + (selectedIndex < remainder ? 1.0 : 0.0);
        selectedIndex += 1;
    }
    return allocation;
}

CLBAllocation CLBDefaultAllocationForMask(NSInteger segmentCount,
                                                  NSInteger reservePercent,
                                                  NSUInteger workdayMask) {
    return CLBDefaultAllocationForPreferences(segmentCount, reservePercent, workdayMask);
}

CLBAllocation CLBDefaultAllocationForCount(NSInteger segmentCount) {
    return CLBDefaultAllocationForMask(segmentCount, 30,
                                       CLBNormalizeWorkdayMask(CLBAllWorkdaysMask, segmentCount));
}

CLBAllocation CLBDefaultAllocation(void) {
    return CLBDefaultAllocationForCount(7);
}

// Distribute an integer pool using the largest remainders, with stable day-order ties.
static void CLBDistributePool(CLBAllocation *allocation, NSInteger pool, NSUInteger mask, BOOL equal) {
    double weights[7] = {0}, fractions[7] = {0}, total = 0;
    for (NSInteger i = 0; i < 7; i++) {
        if (mask & (1UL << i)) weights[i] = equal ? 1.0 : allocation->dayQuotas[i];
        total += weights[i];
    }
    if (total <= 0) {
        for (NSInteger i = 0; i < 7; i++) if (mask & (1UL << i)) { weights[i] = 1; total++; }
    }
    NSInteger remaining = pool;
    for (NSInteger i = 0; i < 7; i++) {
        double share = total > 0 ? pool * weights[i] / total : 0;
        allocation->dayQuotas[i] = floor(share);
        fractions[i] = weights[i] > 0 ? share - floor(share) : -1;
        remaining -= (NSInteger)allocation->dayQuotas[i];
    }
    while (remaining-- > 0) {
        NSInteger best = 0;
        for (NSInteger i = 1; i < 7; i++) if (fractions[i] > fractions[best]) best = i;
        allocation->dayQuotas[best]++;
        fractions[best] = -1;
    }
}

CLBAllocation CLBAdjustDayQuotaInAllocation(CLBAllocation allocation, NSInteger dayIndex, double targetQuota) {
    if (dayIndex < 0 || dayIndex >= 7 || !isfinite(targetQuota)) return allocation;
    NSInteger pool = (NSInteger)llround(100.0 - allocation.reserve);
    NSUInteger others = allocation.workdayMask & ~(1UL << dayIndex);
    NSInteger target = (NSInteger)llround(CLBClamp(targetQuota, 0, pool));
    if (!others) target = pool;
    CLBDistributePool(&allocation, pool - target, others, NO);
    allocation.dayQuotas[dayIndex] = target;
    allocation.dayLevels[dayIndex] = target > 0 ? MAX(1, allocation.dayLevels[dayIndex]) : 0;
    allocation.workdayMask = 0;
    for (NSInteger i = 0; i < 7; i++) {
        if (allocation.dayQuotas[i] > 0) {
            allocation.workdayMask |= 1UL << i;
            if (allocation.dayLevels[i] == 0) allocation.dayLevels[i] = 2;
        } else {
            allocation.dayLevels[i] = 0;
        }
    }
    allocation.segmentCount = CLBWorkdayCount(allocation.workdayMask);
    return allocation;
}

CLBAllocation CLBSetDayLevelInAllocation(CLBAllocation allocation, NSInteger dayIndex, NSInteger level) {
    if (dayIndex < 0 || dayIndex >= 7 || level < 0 || level > 3) return allocation;
    if (level == 0 && CLBWorkdayCount(allocation.workdayMask) <= 1
        && CLBWorkdayIsSelected(allocation.workdayMask, dayIndex)) return allocation;
    NSInteger levels[7];
    NSUInteger mask = 0;
    NSInteger totalWeight = 0;
    for (NSInteger index = 0; index < 7; index++) {
        NSInteger current = index == dayIndex ? level : allocation.dayLevels[index];
        if (current < 0 || current > 3 || (index != dayIndex && current == 0
            && CLBWorkdayIsSelected(allocation.workdayMask, index)))
            current = CLBWorkdayIsSelected(allocation.workdayMask, index) ? 2 : 0;
        levels[index] = current;
        if (current > 0) {
            mask |= 1UL << index;
            totalWeight += current;
        }
    }
    if (totalWeight == 0) return allocation;
    allocation.workdayMask = mask;
    allocation.segmentCount = CLBWorkdayCount(mask);
    for (NSInteger index = 0; index < 7; index++) allocation.dayLevels[index] = levels[index];
    NSInteger pool = (NSInteger)llround(100.0 - allocation.reserve);
    NSInteger remaining = pool;
    double fractions[7] = {0};
    for (NSInteger index = 0; index < 7; index++) {
        if (levels[index] == 0) {
            allocation.dayQuotas[index] = 0;
            fractions[index] = -1;
            continue;
        }
        double share = (double)pool * levels[index] / totalWeight;
        allocation.dayQuotas[index] = floor(share);
        fractions[index] = share - floor(share);
        remaining -= (NSInteger)allocation.dayQuotas[index];
    }
    while (remaining-- > 0) {
        NSInteger best = -1;
        for (NSInteger index = 0; index < 7; index++)
            if (fractions[index] > 0 && (best < 0 || fractions[index] > fractions[best])) best = index;
        if (best < 0) break;
        allocation.dayQuotas[best] += 1;
        fractions[best] = -1;
    }
    return allocation;
}

CLBAllocation CLBZeroDayInAllocation(CLBAllocation allocation, NSInteger dayIndex) {
    if (dayIndex < 0 || dayIndex >= 7 || !(allocation.workdayMask & ~(1UL << dayIndex))) return allocation;
    return CLBAdjustDayQuotaInAllocation(allocation, dayIndex, 0);
}

CLBAllocation CLBEvenlyDistributeAllocation(CLBAllocation allocation) {
    CLBDistributePool(&allocation, (NSInteger)llround(100.0 - allocation.reserve), allocation.workdayMask, YES);
    for (NSInteger index = 0; index < 7; index++) {
        allocation.dayLevels[index] = CLBWorkdayIsSelected(allocation.workdayMask, index) ? 2 : 0;
    }
    return allocation;
}

CLBAllocation CLBScaleAllocationToReserve(CLBAllocation allocation, NSInteger reserve) {
    double minimum = 100, maximum = 0;
    for (NSInteger i = 0; i < 7; i++) if (CLBWorkdayIsSelected(allocation.workdayMask, i)) {
        minimum = MIN(minimum, allocation.dayQuotas[i]);
        maximum = MAX(maximum, allocation.dayQuotas[i]);
    }
    allocation.reserve = reserve;
    CLBDistributePool(&allocation, 100 - reserve, allocation.workdayMask, maximum - minimum <= 1.0);
    return allocation;
}

double CLBSumDays(CLBAllocation allocation, NSInteger endExclusive) {
    double total = 0.0;
    for (NSInteger index = 0; index < MIN(7, MAX(0, endExclusive)); index++) {
        total += allocation.dayQuotas[index];
    }
    return total;
}

double CLBPlanBoundaryPercent(CLBAllocation allocation, NSInteger dayIndex) {
    return allocation.reserve + CLBSumDays(allocation, dayIndex);
}

BOOL CLBAllocationIsValid(CLBAllocation allocation) {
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

CLBAllocation CLBEffectiveAllocation(CLBAllocation active, NSInteger currentPeriod) {
    if (currentPeriod != 7 || active.reserve <= 0.0) return active;
    active.dayQuotas[6] += active.reserve;
    active.reserve = 0.0;
    return active;
}

BOOL CLBAllocationsEqual(CLBAllocation left, CLBAllocation right) {
    if (left.segmentCount != right.segmentCount
        || left.workdayMask != right.workdayMask
        || fabs(left.reserve - right.reserve) > 0.001) return NO;
    for (NSInteger index = 0; index < 7; index++) {
        if (fabs(left.dayQuotas[index] - right.dayQuotas[index]) > 0.001
            || left.dayLevels[index] != right.dayLevels[index]) return NO;
    }
    return YES;
}

BOOL CLBPlanStateHasUndo(CLBPlanState state) {
    return !CLBAllocationsEqual(state.initial, state.active);
}

BOOL CLBCanUndoPlanState(CLBPlanState state, BOOL snapshotExpired) {
    return !snapshotExpired && CLBPlanStateHasUndo(state);
}

CLBPlanState CLBUndoPlanState(CLBPlanState state) {
    state.active = state.initial;
    return state;
}

CLBQuotaPlan CLBMakePlan(double used, NSInteger currentPeriod, CLBAllocation allocation) {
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

CLBBarUsage CLBMakeBarUsage(CLBQuotaPlan plan) {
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

CGFloat CLBBarMarkerOffset(CLBBarUsage usage, CGFloat trackWidth) {
    if (usage.phase == CLBUsedPhaseNone) return NAN;
    return CLBClamp(trackWidth * usage.frontier / 100.0, 0.5, trackWidth - 0.5);
}

void CLBChartDayLabelCenters(CLBAllocation allocation,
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

BOOL CLBReplanAllocation(CLBAllocation allocation,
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

BOOL CLBCanReplan(CLBQuotaPlan plan, BOOL snapshotExpired) {
    return !snapshotExpired
        && plan.currentPeriod < 7
        && CLBWorkdayIsSelected(plan.allocation.workdayMask, plan.currentPeriod - 1)
        && plan.used <= 100.001
        && plan.used > CLBSumDays(plan.allocation, plan.currentPeriod) + 0.001;
}

BOOL CLBSnapshotOrderAllows(BOOL hasCachedSnapshot,
                                   NSTimeInterval cachedTimestamp,
                                   NSTimeInterval incomingTimestamp) {
    return !hasCachedSnapshot || incomingTimestamp >= cachedTimestamp;
}

BOOL CLBRefreshRequestIsCurrent(NSInteger requestID,
                                       NSInteger lastAppliedRequestID) {
    return requestID >= lastAppliedRequestID;
}

NSString *CLBProfileIdentity(NSString *officialIdentity,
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

NSColor *CLBDailyColor(void) {
    return [NSColor colorWithSRGBRed:0x39 / 255.0 green:0x7f / 255.0 blue:0x56 / 255.0 alpha:1.0];
}

NSColor *CLBDailyPlanColor(void) {
    return [NSColor colorWithSRGBRed:0xd2 / 255.0 green:0xe3 / 255.0 blue:0xd7 / 255.0 alpha:1.0];
}

NSColor *CLBReserveColor(void) {
    return [NSColor colorWithSRGBRed:0xd6 / 255.0 green:0xa1 / 255.0 blue:0x2c / 255.0 alpha:1.0];
}

NSColor *CLBReservePlanColor(void) {
    return [NSColor colorWithSRGBRed:0xea / 255.0 green:0xd8 / 255.0 blue:0xaa / 255.0 alpha:1.0];
}

NSColor *CLBDangerColor(void) {
    return [NSColor colorWithSRGBRed:0xb9 / 255.0 green:0x34 / 255.0 blue:0x2f / 255.0 alpha:1.0];
}

NSColor *CLBUnusedColor(void) {
    return [NSColor colorWithSRGBRed:0xe4 / 255.0 green:0xe7 / 255.0 blue:0xeb / 255.0 alpha:1.0];
}

NSColor *CLBStatusWeeklyColor(void) {
    return NSColor.labelColor;
}

NSColor *CLBStatusTodayColor(CLBQuotaPlan plan) {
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

NSColor *CLBColorForTier(CLBQuotaTier tier) {
    if (tier == CLBQuotaTierDanger) return CLBDangerColor();
    if (tier == CLBQuotaTierReserve) return CLBReserveColor();
    return CLBDailyColor();
}

NSString *CLBTierName(CLBQuotaTier tier) {
    if (tier == CLBQuotaTierDanger) return @"危险";
    if (tier == CLBQuotaTierReserve) return @"保留";
    return @"日常";
}

NSString *CLBDisplayNumber(double value) {
    double rounded = round(value * 10.0) / 10.0;
    return rounded == floor(rounded)
        ? [NSString stringWithFormat:@"%.0f", rounded]
        : [NSString stringWithFormat:@"%.1f", rounded];
}

NSString *CLBSignedDisplayNumber(double value) {
    return value < 0.0
        ? [NSString stringWithFormat:@"−%@", CLBDisplayNumber(fabs(value))]
        : CLBDisplayNumber(value);
}

NSString *CLBPercentString(double value) {
    return isfinite(value)
        ? [NSString stringWithFormat:@"%@%%", CLBSignedDisplayNumber(value)]
        : @"—";
}

NSString *CLBFiveHourClockValueString(BOOL hasFiveHourWindow,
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

NSString *CLBAlignedFiveHourClockValueString(BOOL hasFiveHourWindow,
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

NSString *CLBCycleDateString(NSTimeInterval timestamp) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"zh_CN"];
    formatter.timeZone = NSTimeZone.localTimeZone;
    formatter.dateFormat = @"yyyy/MM/dd HH:mm";
    return [formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:timestamp]];
}

NSString *CLBCycleRangeString(NSTimeInterval cycleStart, NSTimeInterval resetAt) {
    return [NSString stringWithFormat:@"%@ → %@",
        CLBCycleDateString(cycleStart), CLBCycleDateString(resetAt)];
}

NSInteger CLBLocalTodayOrdinalForCycle(NSTimeInterval now,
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

NSString *CLBLocalTodayAXString(NSTimeInterval now) {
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

NSString *CLBBalanceHelpText(CLBQuotaPlan plan) {
    if (!isfinite(plan.signedDailyPercent)) return nil;
    BOOL abnormal = plan.signedDailyPercent < 0.0
        || plan.signedDailyPercent > 100.0
        || plan.amountAvailableToday < 0.0
        || plan.amountAvailableToday > 100.0;
    if (!abnormal) return nil;
    if (plan.signedDailyPercent > 100.0 || plan.amountAvailableToday > 100.0) {
        NSString *periodName = plan.allocation.segmentCount == 7 ? @"今天" : @"当前段";
        NSString *allocationName = plan.allocation.segmentCount == 7 ? @"今日设定额度" : @"当前段设定额度";
        return [NSString stringWithFormat:
            @"前几天省下的额度结转到了%@，累计可用 %@%% 周额度（按%@折算为 %@%%）。",
            periodName,
            CLBDisplayNumber(plan.amountAvailableToday),
            allocationName,
            CLBDisplayNumber(plan.signedDailyPercent)];
    }

    double overage = -plan.amountAvailableToday;
    NSString *allocationName = plan.allocation.segmentCount == 7 ? @"今日设定额度" : @"当前段设定额度";
    if (overage <= plan.allocation.reserve + 0.001) {
        return [NSString stringWithFormat:
            @"累计用量比计划多出 %@%% 周额度，正借用保留额度（已用 %@%%）；按%@ %@%% 折算为 %@%%。",
            CLBDisplayNumber(overage),
            CLBDisplayNumber(MIN(overage, plan.allocation.reserve)),
            allocationName,
            CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
            CLBSignedDisplayNumber(plan.signedDailyPercent)];
    }

    return [NSString stringWithFormat:
        @"%@%% 保留额度已用完，额外超支 %@%% 周额度（按%@ %@%% 折算为 %@%%）。",
        CLBDisplayNumber(plan.allocation.reserve),
        CLBDisplayNumber(overage - plan.allocation.reserve),
        allocationName,
        CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
        CLBSignedDisplayNumber(plan.signedDailyPercent)];
}

NSString *CLBBalanceHelpTextLocalized(CLBQuotaPlan plan, BOOL english) {
    if (!english || !isfinite(plan.signedDailyPercent)) return CLBBalanceHelpText(plan);
    BOOL abnormal = plan.signedDailyPercent < 0.0 || plan.signedDailyPercent > 100.0
        || plan.amountAvailableToday < 0.0 || plan.amountAvailableToday > 100.0;
    if (!abnormal) return nil;
    NSString *periodName = plan.allocation.segmentCount == 7 ? @"today" : @"this period";
    NSString *capName = plan.allocation.segmentCount == 7 ? @"Daily Cap" : @"Period Cap";
    if (plan.signedDailyPercent > 100.0 || plan.amountAvailableToday > 100.0) {
        return [NSString stringWithFormat:
            @"Unused quota from earlier days carries forward to %@. %@%% of weekly quota is available, equal to %@%% of your %@.",
            periodName, CLBDisplayNumber(plan.amountAvailableToday),
            CLBDisplayNumber(plan.signedDailyPercent), capName];
    }
    double overage = -plan.amountAvailableToday;
    if (overage <= plan.allocation.reserve + 0.001) {
        return [NSString stringWithFormat:
            @"Usage is %@%% of weekly quota above plan. %@%% of the reserve is now in use; against your %@ of %@%%, that leaves %@%%.",
            CLBDisplayNumber(overage), CLBDisplayNumber(MIN(overage, plan.allocation.reserve)),
            capName, CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
            CLBSignedDisplayNumber(plan.signedDailyPercent)];
    }
    return [NSString stringWithFormat:
        @"The %@%% reserve is exhausted, with another %@%% of weekly quota over plan. Your %@ is %@%%, leaving %@%%.",
        CLBDisplayNumber(plan.allocation.reserve), CLBDisplayNumber(overage - plan.allocation.reserve),
        capName, CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1]),
        CLBSignedDisplayNumber(plan.signedDailyPercent)];
}

BOOL CLBReadPersistedAllocation(NSUserDefaults *defaults,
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
        allocation.dayLevels[index] = 2;
    }
    if (!CLBAllocationIsValid(allocation)) return NO;
    *result = allocation;
    return YES;
}

NSArray<NSNumber *> *CLBPersistedDays(CLBAllocation allocation) {
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:7];
    for (NSInteger index = 0; index < 7; index++) {
        [values addObject:@(allocation.dayQuotas[index])];
    }
    return values;
}

static NSArray<NSNumber *> *CLBPersistedLevels(CLBAllocation allocation) {
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:7];
    for (NSInteger index = 0; index < 7; index++) [values addObject:@(allocation.dayLevels[index])];
    return values;
}

NSDictionary *CLBPlanStateDictionary(CLBPlanState state) {
    return @{
        @"initialDays": CLBPersistedDays(state.initial),
        @"initialLevels": CLBPersistedLevels(state.initial),
        @"initialReserve": @(state.initial.reserve),
        @"activeDays": CLBPersistedDays(state.active),
        @"activeLevels": CLBPersistedLevels(state.active),
        @"activeReserve": @(state.active.reserve),
        @"segmentCount": @(state.active.segmentCount),
        @"workdayMask": @(state.active.workdayMask),
    };
}

BOOL CLBAllocationFromStoredValues(NSArray *values,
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
        allocation.dayLevels[index] = 2;
    }
    if (!CLBAllocationIsValid(allocation)) return NO;
    *result = allocation;
    return YES;
}

BOOL CLBPlanStateFromDictionary(NSDictionary *dictionary,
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
    NSArray *initialLevels = dictionary[@"initialLevels"];
    NSArray *activeLevels = dictionary[@"activeLevels"];
    NSArray *levelArrays[] = {initialLevels, activeLevels};
    CLBAllocation *allocations[] = {&state.initial, &state.active};
    for (NSInteger allocationIndex = 0; allocationIndex < 2; allocationIndex++) {
        NSArray *levels = levelArrays[allocationIndex];
        CLBAllocation *allocation = allocations[allocationIndex];
        if (!levels) continue;
        if (![levels isKindOfClass:NSArray.class] || levels.count != 7) return NO;
        for (NSInteger index = 0; index < 7; index++) {
            id value = levels[index];
            if (![value isKindOfClass:NSNumber.class]
                || [value integerValue] < 0 || [value integerValue] > 3) return NO;
            allocation->dayLevels[index] = [value integerValue];
            if ((allocation->dayLevels[index] > 0) != CLBWorkdayIsSelected(allocation->workdayMask, index)) return NO;
        }
    }
    *result = state;
    return YES;
}

void CLBPersistPlanState(NSUserDefaults *defaults,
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

CLBPlanState CLBLoadPlanStateForCycle(NSUserDefaults *defaults,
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

