#import <AppKit/AppKit.h>

FOUNDATION_EXPORT NSString *const CLBChartModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBDayQuotasDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBReserveDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBInitialDayQuotasDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBInitialReserveDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBPlanCycleIdentityDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBSegmentCountDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBReservePercentDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBWorkdayMaskDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBSchedulePolicyDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBPlanProfilesDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBPlanProfilesOfficialIdentityDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBStatusPositionMigrationKey;
FOUNDATION_EXPORT NSString *const CLBStatusPreferredPositionKey;
FOUNDATION_EXPORT NSString *const CLBStatusDailyLabel;
FOUNDATION_EXPORT NSString *const CLBStatusFiveHourLabel;
FOUNDATION_EXPORT NSString *const CLBStatusQuotaModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBStatusWindowsMaskDefaultsKey;
FOUNDATION_EXPORT NSUInteger CLBStatusWindowsMask(NSUserDefaults *defaults);
enum {
    CLBStatusWindowsDay = 1,
    CLBStatusWindowsFiveHour = 2,
    CLBStatusWindowsWeek = 4,
};
FOUNDATION_EXPORT NSString *const CLBGeminiStatusQuotaModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBStatusDisplayModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBStatusProviderModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBVisibleProvidersMaskDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBDualLayoutModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBStatusMonochromeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBCodexColorDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBGeminiColorDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBTrackGeminiThirdPartyDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBClaudeColorDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBClaudeStatusQuotaModeDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBFiveHourClockDirectionDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBRotateIntervalSecondsDefaultsKey;
FOUNDATION_EXPORT NSString *const CLBLegacyDefaultsDomain;
FOUNDATION_EXPORT NSString *const CLBDefaultsMigrationKey;
FOUNDATION_EXPORT const CGFloat CLBPanelWidth;
FOUNDATION_EXPORT const CGFloat CLBPanelHeight;
FOUNDATION_EXPORT const CGFloat CLBPlanningExpansion;
FOUNDATION_EXPORT const NSUInteger CLBAllWorkdaysMask;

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
    CLBStatusProviderClaude = 4,
    CLBStatusProviderClaudeThirdParty = 5,
};

typedef NS_OPTIONS(NSUInteger, CLBVisibleProvidersMask) {
    CLBVisibleProviderCodex = 1 << 0,
    CLBVisibleProviderGemini = 1 << 1,
    CLBVisibleProviderClaude = 1 << 2,
    CLBVisibleProviderClaudeThirdParty = 1 << 3,
    CLBAllVisibleProviders = CLBVisibleProviderCodex | CLBVisibleProviderGemini | CLBVisibleProviderClaude,
};

typedef NS_ENUM(NSInteger, CLBFiveHourClockDirection) {
    CLBFiveHourClockDirectionCountdown,
    CLBFiveHourClockDirectionCountUp,
};

typedef struct {
    double dayQuotas[7];
    NSInteger dayLevels[7];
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


FOUNDATION_EXPORT void CLBMigrateChartModeToBar(NSUserDefaults *defaults);
FOUNDATION_EXPORT BOOL CLBProviderModeIsSingle(CLBStatusProviderMode mode);
FOUNDATION_EXPORT NSArray<NSNumber *> *CLBProviderRotateIntervalChoices(void);
FOUNDATION_EXPORT NSTimeInterval CLBSanitizeProviderRotateInterval(NSTimeInterval interval);
FOUNDATION_EXPORT NSTimeInterval CLBLoadProviderRotateInterval(NSUserDefaults *defaults);
FOUNDATION_EXPORT CLBVisibleProvidersMask CLBLoadVisibleProvidersMask(NSUserDefaults *defaults);
FOUNDATION_EXPORT CLBVisibleProvidersMask CLBNextVisibleProvider(CLBVisibleProvidersMask mask,
                                                               CLBVisibleProvidersMask current);
FOUNDATION_EXPORT CLBStatusProviderMode CLBStatusProviderModeForMask(CLBVisibleProvidersMask mask,
                                                                  CLBStatusProviderMode multiLayout);
FOUNDATION_EXPORT double CLBClamp(double value, double minimum, double maximum);
FOUNDATION_EXPORT NSInteger CLBValidSegmentCount(NSInteger segmentCount);
FOUNDATION_EXPORT NSInteger CLBValidReservePercent(NSInteger reservePercent, NSInteger segmentCount);
FOUNDATION_EXPORT NSInteger CLBWorkdayCount(NSUInteger mask);
FOUNDATION_EXPORT NSUInteger CLBSanitizeWorkdayMask(NSUInteger mask);
FOUNDATION_EXPORT NSInteger CLBMaximumReservePercentForMask(NSUInteger mask);
FOUNDATION_EXPORT NSInteger CLBValidReservePercentForMask(NSInteger reservePercent, NSUInteger mask);
FOUNDATION_EXPORT void CLBPersistSchedulePolicy(NSUserDefaults *defaults,
                                     NSUInteger workdayMask);
FOUNDATION_EXPORT void CLBMigrateLegacyDefaults(NSUserDefaults *defaults);
FOUNDATION_EXPORT NSUInteger CLBNormalizeWorkdayMask(NSUInteger mask, NSInteger segmentCount);
FOUNDATION_EXPORT BOOL CLBWorkdayIsSelected(NSUInteger mask, NSInteger index);
FOUNDATION_EXPORT CLBAllocation CLBDefaultAllocationForPreferences(NSInteger segmentCount,
                                                         NSInteger reservePercent,
                                                         NSUInteger workdayMask);
FOUNDATION_EXPORT CLBAllocation CLBDefaultAllocationForMask(NSInteger segmentCount,
                                                  NSInteger reservePercent,
                                                  NSUInteger workdayMask);
FOUNDATION_EXPORT CLBAllocation CLBDefaultAllocationForCount(NSInteger segmentCount);
FOUNDATION_EXPORT CLBAllocation CLBDefaultAllocation(void);
FOUNDATION_EXPORT CLBAllocation CLBAdjustDayQuotaInAllocation(CLBAllocation allocation, NSInteger dayIndex, double targetQuota);
FOUNDATION_EXPORT CLBAllocation CLBSetDayLevelInAllocation(CLBAllocation allocation, NSInteger dayIndex, NSInteger level);
FOUNDATION_EXPORT CLBAllocation CLBZeroDayInAllocation(CLBAllocation allocation, NSInteger dayIndex);
FOUNDATION_EXPORT CLBAllocation CLBEvenlyDistributeAllocation(CLBAllocation allocation);
FOUNDATION_EXPORT CLBAllocation CLBScaleAllocationToReserve(CLBAllocation allocation, NSInteger reserve);
FOUNDATION_EXPORT double CLBSumDays(CLBAllocation allocation, NSInteger endExclusive);
FOUNDATION_EXPORT double CLBPlanBoundaryPercent(CLBAllocation allocation, NSInteger dayIndex);
FOUNDATION_EXPORT BOOL CLBAllocationIsValid(CLBAllocation allocation);
FOUNDATION_EXPORT CLBAllocation CLBEffectiveAllocation(CLBAllocation active, NSInteger currentPeriod);
FOUNDATION_EXPORT BOOL CLBAllocationsEqual(CLBAllocation left, CLBAllocation right);
FOUNDATION_EXPORT BOOL CLBPlanStateHasUndo(CLBPlanState state);
FOUNDATION_EXPORT BOOL CLBCanUndoPlanState(CLBPlanState state, BOOL snapshotExpired);
FOUNDATION_EXPORT CLBPlanState CLBUndoPlanState(CLBPlanState state);
FOUNDATION_EXPORT CLBQuotaPlan CLBMakePlan(double used, NSInteger currentPeriod, CLBAllocation allocation);
FOUNDATION_EXPORT CLBBarUsage CLBMakeBarUsage(CLBQuotaPlan plan);
FOUNDATION_EXPORT CGFloat CLBBarMarkerOffset(CLBBarUsage usage, CGFloat trackWidth);
FOUNDATION_EXPORT void CLBChartDayLabelCenters(CLBAllocation allocation,
                                    CGFloat trackWidth,
                                    CGFloat centers[7]);
FOUNDATION_EXPORT BOOL CLBReplanAllocation(CLBAllocation allocation,
                                double used,
                                NSInteger currentPeriod,
                                CLBAllocation *result);
FOUNDATION_EXPORT BOOL CLBCanReplan(CLBQuotaPlan plan, BOOL snapshotExpired);
FOUNDATION_EXPORT BOOL CLBSnapshotOrderAllows(BOOL hasCachedSnapshot,
                                   NSTimeInterval cachedTimestamp,
                                   NSTimeInterval incomingTimestamp);
FOUNDATION_EXPORT BOOL CLBRefreshRequestIsCurrent(NSInteger requestID,
                                       NSInteger lastAppliedRequestID);
FOUNDATION_EXPORT NSString *CLBProfileIdentity(NSString *officialIdentity,
                                    NSInteger segmentCount,
                                    NSInteger reservePercent,
                                    NSUInteger workdayMask);
FOUNDATION_EXPORT NSColor *CLBDailyColor(void);
FOUNDATION_EXPORT NSColor *CLBDailyPlanColor(void);
FOUNDATION_EXPORT NSColor *CLBReserveColor(void);
FOUNDATION_EXPORT NSColor *CLBReservePlanColor(void);
FOUNDATION_EXPORT NSColor *CLBDangerColor(void);
FOUNDATION_EXPORT NSColor *CLBUnusedColor(void);
FOUNDATION_EXPORT NSColor *CLBStatusWeeklyColor(void);
FOUNDATION_EXPORT NSColor *CLBStatusTodayColor(CLBQuotaPlan plan);
FOUNDATION_EXPORT NSColor *CLBColorForTier(CLBQuotaTier tier);
FOUNDATION_EXPORT NSString *CLBTierName(CLBQuotaTier tier);
FOUNDATION_EXPORT NSString *CLBDisplayNumber(double value);
FOUNDATION_EXPORT NSString *CLBSignedDisplayNumber(double value);
FOUNDATION_EXPORT NSString *CLBPercentString(double value);
FOUNDATION_EXPORT NSString *CLBFiveHourClockValueString(BOOL hasFiveHourWindow,
                                             NSTimeInterval resetAt,
                                             NSTimeInterval now,
                                             CLBFiveHourClockDirection direction);
FOUNDATION_EXPORT NSString *CLBAlignedFiveHourClockValueString(BOOL hasFiveHourWindow,
                                                    NSTimeInterval resetAt,
                                                    NSTimeInterval now,
                                                    CLBFiveHourClockDirection direction);
FOUNDATION_EXPORT NSString *CLBCycleDateString(NSTimeInterval timestamp);
FOUNDATION_EXPORT NSString *CLBCycleRangeString(NSTimeInterval cycleStart, NSTimeInterval resetAt);
FOUNDATION_EXPORT NSInteger CLBLocalTodayOrdinalForCycle(NSTimeInterval now,
                                              NSTimeInterval cycleStart);
FOUNDATION_EXPORT NSString *CLBLocalTodayAXString(NSTimeInterval now);
FOUNDATION_EXPORT NSString *CLBBalanceHelpText(CLBQuotaPlan plan);
FOUNDATION_EXPORT NSString *CLBBalanceHelpTextLocalized(CLBQuotaPlan plan, BOOL english);
FOUNDATION_EXPORT BOOL CLBReadPersistedAllocation(NSUserDefaults *defaults,
                                       NSString *daysKey,
                                       NSString *reserveKey,
                                       NSInteger segmentCount,
                                       CLBAllocation *result);
FOUNDATION_EXPORT NSArray<NSNumber *> *CLBPersistedDays(CLBAllocation allocation);
FOUNDATION_EXPORT NSDictionary *CLBPlanStateDictionary(CLBPlanState state);
FOUNDATION_EXPORT BOOL CLBAllocationFromStoredValues(NSArray *values,
                                          NSNumber *reserve,
                                          NSInteger segmentCount,
                                          NSUInteger workdayMask,
                                          CLBAllocation *result);
FOUNDATION_EXPORT BOOL CLBPlanStateFromDictionary(NSDictionary *dictionary,
                                       NSInteger segmentCount,
                                       NSUInteger workdayMask,
                                       CLBPlanState *result);
FOUNDATION_EXPORT void CLBPersistPlanState(NSUserDefaults *defaults,
                                CLBPlanState state,
                                NSString *officialIdentity,
                                NSInteger reservePercent);
FOUNDATION_EXPORT CLBPlanState CLBLoadPlanStateForCycle(NSUserDefaults *defaults,
                                             NSString *officialIdentity,
                                             NSInteger segmentCount,
                                             NSInteger reservePercent,
                                             NSUInteger workdayMask,
                                             BOOL *didReset);
