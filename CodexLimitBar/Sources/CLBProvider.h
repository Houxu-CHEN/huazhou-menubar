#import <Foundation/Foundation.h>
#import "QuotaReader.h"
#import "CLBPlanningModel.h"

typedef struct {
    CLBAllocation initialAllocation, allocation, allocationDraft;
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

typedef NSString *CLBProviderID NS_TYPED_EXTENSIBLE_ENUM;
FOUNDATION_EXPORT CLBProviderID const CLBProviderIDCodex;
FOUNDATION_EXPORT CLBProviderID const CLBProviderIDGemini;
FOUNDATION_EXPORT CLBProviderID const CLBProviderIDClaude;

@interface CLBScopedDefaults : NSUserDefaults
- (instancetype)initWithBacking:(NSUserDefaults *)backing namespaceKey:(NSString *)namespaceKey;
@end

@protocol CLBQuotaProvider <NSObject>
@property(nonatomic, readonly) CLBProviderID providerID;
@property(nonatomic, readonly) NSString *displayName;
@property(nonatomic, readonly) NSString *colorDefaultsKey;
@property(nonatomic, readonly) NSInteger defaultColorIndex;
@property(nonatomic, readonly) NSString *statusQuotaModeDefaultsKey;
@property(nonatomic, readonly) NSString *planningNamespaceKey;
@property(nonatomic, readonly) NSString *readerQueueLabel;
- (CLBQuotaSnapshot *)readQuotaSnapshotWithError:(NSError **)error;
@end

@interface CLBCodexQuotaProvider : NSObject <CLBQuotaProvider>
@end
@interface CLBGeminiQuotaProvider : NSObject <CLBQuotaProvider>
@end
@interface CLBClaudeQuotaProvider : NSObject <CLBQuotaProvider>
@end

@interface CLBProviderContext : NSObject
@property(nonatomic, readonly) id<CLBQuotaProvider> provider;
@property(nonatomic, readonly) CLBProviderState *statePtr;
- (void)initializePlanningIfNeeded;
@property(nonatomic, readonly) CLBScopedDefaults *defaults;
@property(nonatomic, readonly) dispatch_queue_t readerQueue;
@property(nonatomic) BOOL inFlight;
- (instancetype)initWithProvider:(id<CLBQuotaProvider>)provider defaults:(NSUserDefaults *)defaults;
@end

@interface CLBProviderRegistry : NSObject
@property(nonatomic, readonly) NSArray<CLBProviderContext *> *contexts;
- (void)registerProvider:(id<CLBQuotaProvider>)provider defaults:(NSUserDefaults *)defaults;
- (CLBProviderContext *)contextForID:(CLBProviderID)providerID;
- (CLBProviderContext *)contextAtIndex:(NSUInteger)index;
@end
