#import "CLBProvider.h"

CLBProviderID const CLBProviderIDCodex = @"codex";
CLBProviderID const CLBProviderIDGemini = @"gemini";
CLBProviderID const CLBProviderIDClaude = @"claude";

@implementation CLBScopedDefaults {
    NSUserDefaults *_backing;
    NSString *_namespaceKey;
}
- (instancetype)initWithBacking:(NSUserDefaults *)backing namespaceKey:(NSString *)namespaceKey {
    self = [super init];
    if (self) { _backing = backing; _namespaceKey = [namespaceKey copy]; }
    return self;
}
- (id)objectForKey:(NSString *)key {
    return _namespaceKey ? [_backing dictionaryForKey:_namespaceKey][key] : [_backing objectForKey:key];
}
- (void)setObject:(id)value forKey:(NSString *)key {
    if (!_namespaceKey) { [_backing setObject:value forKey:key]; return; }
    NSMutableDictionary *values = [[_backing dictionaryForKey:_namespaceKey] mutableCopy]
        ?: [NSMutableDictionary dictionary];
    values[key] = value;
    [_backing setObject:values forKey:_namespaceKey];
}
- (void)removeObjectForKey:(NSString *)key {
    if (!_namespaceKey) { [_backing removeObjectForKey:key]; return; }
    NSMutableDictionary *values = [[_backing dictionaryForKey:_namespaceKey] mutableCopy];
    [values removeObjectForKey:key];
    if (values) [_backing setObject:values forKey:_namespaceKey];
}
- (void)setInteger:(NSInteger)value forKey:(NSString *)key { [self setObject:@(value) forKey:key]; }
- (NSInteger)integerForKey:(NSString *)key { return [[self objectForKey:key] integerValue]; }
- (void)setBool:(BOOL)value forKey:(NSString *)key { [self setObject:@(value) forKey:key]; }
- (BOOL)boolForKey:(NSString *)key { return [[self objectForKey:key] boolValue]; }
- (void)setFloat:(float)value forKey:(NSString *)key { [self setObject:@(value) forKey:key]; }
- (float)floatForKey:(NSString *)key { return [[self objectForKey:key] floatValue]; }
- (void)setDouble:(double)value forKey:(NSString *)key { [self setObject:@(value) forKey:key]; }
- (double)doubleForKey:(NSString *)key { return [[self objectForKey:key] doubleValue]; }
- (NSString *)stringForKey:(NSString *)key { return [self objectForKey:key]; }
- (NSDictionary *)dictionaryForKey:(NSString *)key { return [self objectForKey:key]; }
- (NSArray *)arrayForKey:(NSString *)key { return [self objectForKey:key]; }
- (BOOL)synchronize { return [_backing synchronize]; }
@end

@implementation CLBCodexQuotaProvider
- (CLBProviderID)providerID { return CLBProviderIDCodex; }
- (NSString *)displayName { return @"Codex"; }
- (NSString *)colorDefaultsKey { return @"HuazhouCodexColorV1"; }
- (NSInteger)defaultColorIndex { return 0; }
- (NSString *)statusQuotaModeDefaultsKey { return @"HuazhouStatusQuotaModeV1"; }
- (NSString *)planningNamespaceKey { return nil; }
- (NSString *)readerQueueLabel { return @"io.github.Houxu-CHEN.Huazhou.quota-reader"; }
- (CLBQuotaSnapshot *)readQuotaSnapshotWithError:(NSError **)error { return CLBReadLatestWeeklyQuota(nil, error); }
@end

@implementation CLBGeminiQuotaProvider
- (CLBProviderID)providerID { return CLBProviderIDGemini; }
- (NSString *)displayName { return @"Gemini"; }
- (NSString *)colorDefaultsKey { return @"HuazhouGeminiColorV1"; }
- (NSInteger)defaultColorIndex { return 2; }
- (NSString *)statusQuotaModeDefaultsKey { return @"HuazhouGeminiStatusQuotaModeV1"; }
- (NSString *)planningNamespaceKey { return @"HuazhouGeminiPlanningV1"; }
- (NSString *)readerQueueLabel { return @"io.github.Houxu-CHEN.Huazhou.gemini-reader"; }
- (CLBQuotaSnapshot *)readQuotaSnapshotWithError:(NSError **)error { return CLBReadLatestGeminiQuota(error); }
@end

@implementation CLBClaudeQuotaProvider
- (CLBProviderID)providerID { return CLBProviderIDClaude; }
- (NSString *)displayName { return @"Claude"; }
- (NSString *)colorDefaultsKey { return CLBClaudeColorDefaultsKey; }
- (NSInteger)defaultColorIndex { return 5; }
- (NSString *)statusQuotaModeDefaultsKey { return CLBClaudeStatusQuotaModeDefaultsKey; }
- (NSString *)planningNamespaceKey { return @"HuazhouClaudePlanningV1"; }
- (NSString *)readerQueueLabel { return @"io.github.Houxu-CHEN.Huazhou.claude-reader"; }
- (CLBQuotaSnapshot *)readQuotaSnapshotWithError:(NSError **)error {
    NSError *fileError = nil;
    CLBQuotaSnapshot *snapshot = CLBReadLatestClaudeQuota(nil, &fileError);
    BOOL missing = [fileError.domain isEqualToString:NSCocoaErrorDomain]
        && (fileError.code == NSFileReadNoSuchFileError || fileError.code == NSFileNoSuchFileError);
    if (missing && [NSProcessInfo.processInfo.environment[@"HUAZHOU_CLAUDE_QUOTA_FILE"] length] == 0) {
        CLBReadLatestAgyQuotas(NULL, &snapshot, NULL);
    }
    if (error) *error = snapshot ? nil : fileError;
    return snapshot;
}
@end

@implementation CLBProviderContext {
    CLBProviderState _state;
}
- (CLBProviderState *)statePtr { return &_state; }
- (void)initializePlanningIfNeeded {
    if (_state.segmentCount) return;
    NSDictionary *policy = [_defaults dictionaryForKey:CLBSchedulePolicyDefaultsKey];
    NSNumber *mask = policy[@"workdayMask"];
    NSUInteger workdays = [mask isKindOfClass:NSNumber.class] ? mask.unsignedIntegerValue : CLBAllWorkdaysMask;
    workdays = CLBSanitizeWorkdayMask(workdays);
    NSInteger reserve = [_defaults objectForKey:CLBReservePercentDefaultsKey]
        ? [_defaults integerForKey:CLBReservePercentDefaultsKey] : 30;
    _state.workdayMask = workdays;
    _state.segmentCount = CLBWorkdayCount(workdays);
    _state.reservePreference = CLBValidReservePercentForMask(reserve, workdays);
    _state.initialAllocation = CLBDefaultAllocationForMask(_state.segmentCount,
        _state.reservePreference, workdays);
    _state.allocation = _state.initialAllocation;
}
- (instancetype)initWithProvider:(id<CLBQuotaProvider>)provider defaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) {
        _provider = provider;
        _defaults = [[CLBScopedDefaults alloc] initWithBacking:defaults namespaceKey:provider.planningNamespaceKey];
        _readerQueue = dispatch_queue_create(provider.readerQueueLabel.UTF8String, DISPATCH_QUEUE_SERIAL);
    }
    return self;
}
@end

@implementation CLBProviderRegistry {
    NSMutableArray<CLBProviderContext *> *_registeredContexts;
}
- (instancetype)init {
    self = [super init];
    if (self) _registeredContexts = [NSMutableArray array];
    return self;
}
- (NSArray<CLBProviderContext *> *)contexts { return [_registeredContexts copy]; }
- (void)registerProvider:(id<CLBQuotaProvider>)provider defaults:(NSUserDefaults *)defaults {
    NSParameterAssert(provider);
    NSAssert(![self contextForID:provider.providerID], @"Duplicate provider ID");
    [_registeredContexts addObject:[[CLBProviderContext alloc] initWithProvider:provider defaults:defaults]];
}
- (CLBProviderContext *)contextForID:(CLBProviderID)providerID {
    for (CLBProviderContext *context in _registeredContexts)
        if ([context.provider.providerID isEqualToString:providerID]) return context;
    return nil;
}
- (CLBProviderContext *)contextAtIndex:(NSUInteger)index {
    return index < _registeredContexts.count ? _registeredContexts[index] : nil;
}
@end
