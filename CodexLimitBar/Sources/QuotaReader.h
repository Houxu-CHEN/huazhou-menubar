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
@property(nonatomic, readonly) double fiveHourUsedPercent;
@property(nonatomic, readonly) double fiveHourRemainingPercent;
@property(nonatomic, readonly) NSTimeInterval fiveHourResetAt;
@property(nonatomic, readonly) NSInteger fiveHourWindowMinutes;
@property(nonatomic, readonly) BOOL hasFiveHourWindow;
@property(nonatomic, readonly, getter=isExpired) BOOL expired;
@property(nonatomic, readonly) BOOL fromAccountAPI;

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

// A nil root queries the account first. A local fallback keeps its original
// timestamp and returns the account-query error alongside the cached snapshot.
// An explicit root only reads that fixture/session directory.
FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBReadLatestWeeklyQuota(
    NSURL * _Nullable sessionsRoot,
    NSError **error
);

FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBQuotaSnapshotFromAccountUsage(
    NSDictionary *usage,
    NSTimeInterval now
);

FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBQuotaSnapshotFromAgyUsage(
    NSDictionary *payload, NSTimeInterval now
);
FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBQuotaSnapshotFromAgyClaudeUsage(
    NSDictionary *payload, NSTimeInterval now
);
FOUNDATION_EXPORT void CLBReadLatestAgyQuotas(CLBQuotaSnapshot * _Nullable * _Nullable geminiSnapshot,
    CLBQuotaSnapshot * _Nullable * _Nullable claudeSnapshot, NSError **error);
// This synchronous reader must be called on a background queue.
FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBReadLatestGeminiQuota(NSError **error);

// The file reader is local-only. An explicit URL overrides the environment and default path.
FOUNDATION_EXPORT NSURL *CLBDefaultClaudeQuotaFileURL(void);
FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBQuotaSnapshotFromClaudeUsage(
    NSDictionary *payload, NSTimeInterval now
);
FOUNDATION_EXPORT CLBQuotaSnapshot * _Nullable CLBReadLatestClaudeQuota(
    NSURL * _Nullable overrideURL, NSError **error
);

NS_ASSUME_NONNULL_END
