#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CLBQuotaSnapshot : NSObject

@property(nonatomic, readonly) double usedPercent;
@property(nonatomic, readonly) double remainingPercent;
@property(nonatomic, readonly) NSTimeInterval resetAt;
@property(nonatomic, readonly) NSInteger windowMinutes;
@property(nonatomic, readonly) NSTimeInterval cycleStart;
@property(nonatomic, copy, readonly) NSString *cycleIdentity;
@property(nonatomic, readonly) NSTimeInterval snapshotTimestamp;
@property(nonatomic, readonly) NSInteger currentPeriod;
@property(nonatomic, readonly, getter=isExpired) BOOL expired;

@end

FOUNDATION_EXPORT NSInteger CLBCurrentPeriodForCycle(
    NSTimeInterval now,
    NSTimeInterval resetAt,
    NSInteger windowMinutes
);
FOUNDATION_EXPORT NSString *CLBQuotaCycleIdentity(
    NSTimeInterval resetAt,
    NSInteger windowMinutes
);

FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBReadLatestWeeklyQuota(
    NSURL * _Nullable sessionsRoot,
    NSError **error
);

NS_ASSUME_NONNULL_END
