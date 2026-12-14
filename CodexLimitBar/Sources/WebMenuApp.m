#import "CLBWebMenuDelegateInternal.h"
#import "CLBSelfTest.h"

static NSString *const CLBClaudeQuotaDidChange = @"io.github.Houxu-CHEN.Huazhou.ClaudeQuotaDidChange";

const NSTimeInterval CLBProviderRotateIntervalSeconds = 5.0;

typedef struct {
    CLBQuotaPlan plan;
    BOOL available;
    BOOL hasFiveHour;
    double fiveHourRemaining;
    NSTimeInterval fiveHourReset;
} CLBProviderStatusQuota;

static double CLBStatusSecondaryValue(CLBProviderStatusQuota quota, CLBStatusQuotaMode mode) {
    if (!quota.available) return NAN;
    if (mode == CLBStatusQuotaModeFiveHour) return quota.hasFiveHour ? quota.fiveHourRemaining : NAN;
    return quota.plan.signedDailyPercent;
}

static NSString *CLBStatusQuotaDescription(NSString *name, CLBProviderStatusQuota quota, NSTimeInterval now,
                                           CLBFiveHourClockDirection direction, BOOL english) {
    if (!quota.available) return [NSString stringWithFormat:english ? @"%@: unavailable" : @"%@：—", name];
    NSString *daily = isfinite(quota.plan.signedDailyPercent) ? CLBPercentString(quota.plan.signedDailyPercent) : @"—";
    NSString *fiveHour = quota.hasFiveHour ? CLBPercentString(quota.fiveHourRemaining) : @"—";
    NSString *clock = CLBFiveHourClockValueString(quota.hasFiveHour, quota.fiveHourReset, now, direction);
    return english
        ? [NSString stringWithFormat:@"%@ · Week %@ · Day %@ · 5h %@ · %@ %@", name,
            CLBPercentString(quota.plan.remaining), daily, fiveHour,
            direction == CLBFiveHourClockDirectionCountUp ? @"Used" : @"Left", clock]
        : [NSString stringWithFormat:@"%@：周%@，日%@，5h%@，计时%@", name,
            CLBPercentString(quota.plan.remaining), daily, fiveHour, clock];
}

@implementation CLBWebMenuDelegate
- (void)dealloc {
    [NSDistributedNotificationCenter.defaultCenter removeObserver:self name:CLBClaudeQuotaDidChange object:nil];
}

- (NSUserDefaults *)preferences {
    return _preferences ?: NSUserDefaults.standardUserDefaults;
}

- (CLBProviderRegistry *)providerRegistry {
    if (!_providerRegistry) {
        _providerRegistry = [CLBProviderRegistry new];
        [_providerRegistry registerProvider:[CLBCodexQuotaProvider new] defaults:self.preferences];
        [_providerRegistry registerProvider:[CLBGeminiQuotaProvider new] defaults:self.preferences];
        [_providerRegistry registerProvider:[CLBClaudeQuotaProvider new] defaults:self.preferences];
    }
    return _providerRegistry;
}

- (NSUserDefaults *)planPreferences {
    if (!_contextGemini) return self.preferences;
    return [self.providerRegistry contextForID:_contextProviderID].defaults;
}

- (void)saveProviderState {
    CLBProviderState *state = [self.providerRegistry contextForID:_contextProviderID ?: CLBProviderIDCodex].statePtr;
#define CLB_SAVE(name) state->name = _##name
    CLB_SAVE(initialAllocation); CLB_SAVE(allocation); CLB_SAVE(allocationDraft); CLB_SAVE(hasCachedQuota);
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
    [self switchToProviderID:gemini ? CLBProviderIDGemini : CLBProviderIDCodex];
}

- (void)switchToProviderID:(CLBProviderID)providerID {
    if ([(_contextProviderID ?: CLBProviderIDCodex) isEqualToString:providerID]) return;
    [self saveProviderState];
    _contextProviderID = providerID;
    _contextGemini = ![providerID isEqualToString:CLBProviderIDCodex];
    CLBProviderContext *context = [self.providerRegistry contextForID:providerID];
    [context initializePlanningIfNeeded];
    CLBProviderState *state = context.statePtr;
#define CLB_LOAD(name) _##name = state->name
    CLB_LOAD(initialAllocation); CLB_LOAD(allocation); CLB_LOAD(allocationDraft); CLB_LOAD(hasCachedQuota);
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
    [[self.providerRegistry contextForID:CLBProviderIDGemini] initializePlanningIfNeeded];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    (void)self.providerRegistry;
    NSUserDefaults *defaults = self.preferences;
    _providerRotateInterval = CLBLoadProviderRotateInterval(defaults);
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
    _statusWindowsMask = CLBStatusWindowsMask(defaults);
    _geminiStatusQuotaMode = [defaults objectForKey:CLBGeminiStatusQuotaModeDefaultsKey]
        ? ([defaults integerForKey:CLBGeminiStatusQuotaModeDefaultsKey] == CLBStatusQuotaModeFiveHour
            ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily)
        : _statusQuotaMode;
    _claudeStatusQuotaMode = [defaults integerForKey:CLBClaudeStatusQuotaModeDefaultsKey] == CLBStatusQuotaModeFiveHour
        ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
    _statusDisplayMode = [defaults integerForKey:CLBStatusDisplayModeDefaultsKey]
        == CLBStatusDisplayModeRing ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery;
    NSInteger providerMode = [defaults integerForKey:CLBStatusProviderModeDefaultsKey];
    _statusProviderMode = providerMode >= CLBStatusProviderCodex && providerMode <= CLBStatusProviderClaude
        ? providerMode : CLBStatusProviderCodex;
    NSInteger dualLayout = [defaults objectForKey:CLBDualLayoutModeDefaultsKey]
        ? [defaults integerForKey:CLBDualLayoutModeDefaultsKey]
        : (_statusProviderMode == CLBStatusProviderRotate ? CLBStatusProviderRotate : CLBStatusProviderSplitRing);
    _dualLayoutMode = dualLayout == CLBStatusProviderRotate
        ? CLBStatusProviderRotate : CLBStatusProviderSplitRing;
    _visibleProviderMask = CLBLoadVisibleProvidersMask(defaults);
    _statusProviderMode = CLBStatusProviderModeForMask(_visibleProviderMask, _dualLayoutMode);
    _statusTextProvider = CLBNextVisibleProvider(_visibleProviderMask, 0);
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
    if (_statusProviderMode == CLBStatusProviderClaude) [self switchToProviderID:CLBProviderIDClaude];
    [self buildContextMenu];
    [self buildPanel];
    [self buildStatusItem];
    [self observeClaudeQuotaChanges];
    [self refreshQuota];

    __weak typeof(self) weakSelf = self;
    _refreshTimer = [NSTimer timerWithTimeInterval:30.0 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf refreshQuota];
    }];
    [NSRunLoop.mainRunLoop addTimer:_refreshTimer forMode:NSRunLoopCommonModes];

    [self restartProviderTimer];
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
    [_providerTimer invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [self closePanel];
}

- (void)restartProviderTimer {
    [_providerTimer invalidate];
    _providerRotateInterval = CLBSanitizeProviderRotateInterval(_providerRotateInterval);
    __weak typeof(self) weakSelf = self;
    _providerTimer = [NSTimer timerWithTimeInterval:_providerRotateInterval
                                            repeats:YES
                                              block:^(NSTimer *timer) {
        (void)timer;
        typeof(self) self = weakSelf;
        if (NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) return;
        [self advanceStatusTextProvider];
    }];
    [NSRunLoop.mainRunLoop addTimer:_providerTimer forMode:NSRunLoopCommonModes];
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
    _statusContent.statusWindowsMask = _statusWindowsMask;
    _statusContent.english = CLBIsEnglish(self.preferences);
    _statusContent.displayMode = _statusDisplayMode;
    _statusContent.providerMode = _statusProviderMode;
    _statusContent.fiveHourClockDirection = _fiveHourClockDirection;
    _statusContent.accessibilityElement = NO;
    [button addSubview:_statusContent];
    _statusItem.length = _statusContent.requiredWidth;
    button.accessibilityLabel = [NSString stringWithFormat:
        @"划粥，本周与%@额度暂不可用。左键打开，右键设置",
        _statusQuotaMode == CLBStatusQuotaModeFiveHour ? @"5h" : @"今日"];
    [self updateProviderStatus];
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

- (void)refreshQuota {
    BOOL manual = _manualRefreshPending;
    _manualRefreshPending = NO;
    NSInteger requestID = ++_refreshRequestGeneration;
    if (manual) _manualRefreshRequestGeneration = requestID;
    [self refreshGeminiQuota];
    if ((_visibleProviderMask & CLBVisibleProviderClaude) || [_contextProviderID isEqualToString:CLBProviderIDClaude]) {
        [self refreshClaudeQuota];
    }
    BOOL manualCodex = manual && [_manualRefreshProviderID isEqualToString:CLBProviderIDCodex];
    CLBProviderContext *context = [self.providerRegistry contextForID:CLBProviderIDCodex];
    dispatch_async(context.readerQueue, ^{
        NSTimeInterval refreshNow = NSDate.date.timeIntervalSince1970;
        NSError *error = nil;
        CLBQuotaSnapshot *snapshot = [context.provider readQuotaSnapshotWithError:&error];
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
            CLBProviderID previousProvider = self->_contextProviderID ?: CLBProviderIDCodex;
            [self switchProviderContext:NO];
            @try {
            if (!CLBRefreshRequestIsCurrent(requestID, self->_lastAppliedRefreshRequestID)) {
                if (manualCodex) [self completeManualRefresh:NO requestID:requestID];
                return;
            }
            self->_lastAppliedRefreshRequestID = requestID;
            if (!success) {
                self->_cachedFromAccountAPI = NO;
                self->_cachedReadError = error.localizedDescription;
                if (manualCodex) [self completeManualRefresh:NO requestID:requestID];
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
                if (manualCodex) [self completeManualRefresh:NO requestID:requestID];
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
            if (manualCodex)
                [self completeManualRefresh:snapshot.fromAccountAPI requestID:requestID];
            } @finally {
                if (![previousProvider isEqualToString:CLBProviderIDCodex]) {
                    [self switchToProviderID:previousProvider];
                    if (self->_hasCachedQuota) [self updateStatus];
                    else [self showUnavailableStatus];
                }
            }
        });
    });
}

- (void)refreshGeminiQuota {
    CLBProviderContext *context = [self.providerRegistry contextForID:CLBProviderIDGemini];
    if (context.inFlight) return;
    context.inFlight = YES;
    dispatch_async(context.readerQueue, ^{
        NSError *error = nil;
        CLBQuotaSnapshot *snapshot = nil;
        CLBQuotaSnapshot *claudeSnapshot = nil;
        CLBReadLatestAgyQuotas(&snapshot, &claudeSnapshot, &error);
        dispatch_async(dispatch_get_main_queue(), ^{
            context.inFlight = NO;
            if (claudeSnapshot) self->_geminiThirdPartySnapshot = claudeSnapshot;
            [self applyGeminiSnapshot:snapshot error:error];
            if ([self->_manualRefreshProviderID isEqualToString:CLBProviderIDGemini]) {
                [self completeManualRefresh:snapshot != nil requestID:self->_manualRefreshRequestGeneration];
            }
        });
    });
}

- (void)applyGeminiSnapshot:(CLBQuotaSnapshot *)snapshot error:(NSError *)error {
    [self applyProviderSnapshot:snapshot error:error providerID:CLBProviderIDGemini];
}

- (void)observeClaudeQuotaChanges {
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(claudeQuotaDidChange:)
        name:CLBClaudeQuotaDidChange object:nil suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];
}

- (void)claudeQuotaDidChange:(NSNotification *)notification {
    NSString *reportedPath = notification.object;
    NSString *configuredPath = CLBDefaultClaudeQuotaFileURL().path.stringByResolvingSymlinksInPath;
    if (reportedPath && ![reportedPath.stringByResolvingSymlinksInPath isEqual:configuredPath]) return;
    dispatch_async(dispatch_get_main_queue(), ^{ [self refreshClaudeQuota]; });
}

- (void)refreshClaudeQuota {
    CLBProviderContext *context = [self.providerRegistry contextForID:CLBProviderIDClaude];
    if (context.inFlight) {
        _claudeRefreshQueued = YES;
        return;
    }
    context.inFlight = YES;
    NSInteger manualRequest = [_manualRefreshProviderID isEqualToString:CLBProviderIDClaude]
        ? _manualRefreshRequestGeneration : 0;
    dispatch_async(context.readerQueue, ^{
        NSError *error = nil;
        CLBQuotaSnapshot *snapshot = [context.provider readQuotaSnapshotWithError:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            context.inFlight = NO;
            [self applyProviderSnapshot:snapshot error:error providerID:CLBProviderIDClaude];
            [self completeManualRefresh:snapshot != nil requestID:manualRequest];
            if (self->_claudeRefreshQueued) {
                self->_claudeRefreshQueued = NO;
                [self refreshClaudeQuota];
            }
        });
    });
}

- (void)applyProviderSnapshot:(CLBQuotaSnapshot *)snapshot error:(NSError *)error providerID:(CLBProviderID)providerID {
    CLBProviderID previousProvider = _contextProviderID ?: CLBProviderIDCodex;
    [self switchToProviderID:providerID];
    if (snapshot) {
        if (![_cachedCycleIdentity isEqualToString:snapshot.cycleIdentity]) {
            _hasPlanningDraft = NO;
            _planningDraftOfficialIdentity = nil;
        }
        if (![providerID isEqualToString:CLBProviderIDClaude] || !_hasCachedQuota
            || ![_cachedCycleIdentity isEqualToString:snapshot.cycleIdentity]) {
            CLBPlanState plan = CLBLoadPlanStateForCycle(self.planPreferences,
                snapshot.cycleIdentity, _segmentCount, _reservePreference, _workdayMask, NULL);
            _initialAllocation = plan.initial;
            _allocation = plan.active;
        }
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
    [self switchToProviderID:previousProvider];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)showUnavailableStatus {
    _statusContent.hasQuota = NO;
    _statusContent.segmentCount = _segmentCount;
    _statusContent.quotaMode = _statusQuotaMode;
    _statusContent.statusWindowsMask = _statusWindowsMask;
    _statusContent.english = CLBIsEnglish(self.preferences);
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
    _fiveHourDialView.frame = NSMakeRect(258, 256 + calendarOffset, 26, 26);
    _fiveHourDialView.accessibilityLabel = @"五小时额度重置时间暂不可用";
    _fiveHourDialView.hidden = NO;
    _fiveHourCountdownValue.hidden = NO;
    _fiveHourValue.stringValue = @"—";
    _fiveHourValue.accessibilityLabel = @"5h剩余暂不可用";
    _fiveHourCountdownValue.stringValue = @"倒计时 — · —";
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
    _weeklyValue.toolTip = [_contextProviderID isEqualToString:CLBProviderIDClaude] ? _cachedReadError : nil;
    _periodValue.stringValue = @"—";
    _periodValue.frame = NSMakeRect(14, 236 + calendarOffset, 130, 14);
    _periodValue.font = [NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium];
    _expiredValue.hidden = YES;
    [self layoutCycleStart:@"—" end:@"—"];
    _tierValue.stringValue = @"—";
    _todayTitle.stringValue = _segmentCount == 7 ? @"今日剩余" : @"当前段剩余";
    _allocationTitle.stringValue = _segmentCount == 7
        ? CLBLocalizedStringForDefaults(self.preferences, @"今日设定额度", @"Daily Cap")
        : CLBLocalizedStringForDefaults(self.preferences, @"当前段设定额度", @"Period Cap");
    _undoReplanButton.hidden = YES;
    _todayHelpButton.hidden = YES;
    [_helpPopover close];
    NSString *statusDisplayName = _statusDisplayMode == CLBStatusDisplayModeRing ? @"环形" : @"电量";
    _statusItem.button.accessibilityLabel = [NSString stringWithFormat:
        @"划粥，本周与%@额度暂不可用，五小时额度%@暂不可用，状态栏%@显示。左键打开，右键设置",
        _statusQuotaMode == CLBStatusQuotaModeFiveHour ? @"5h" : @"今日",
        _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"正计时" : @"倒计时",
        statusDisplayName];
    _statusItem.button.toolTip = nil;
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
    _statusContent.statusWindowsMask = _statusWindowsMask;
    _statusContent.english = CLBIsEnglish(self.preferences);
    _statusContent.displayMode = _statusDisplayMode;
    _statusContent.fiveHourClockDirection = _fiveHourClockDirection;
    _statusContent.hasFiveHourQuota = _hasCachedFiveHourQuota;
    _statusContent.fiveHourRemainingPercent = _cachedFiveHourRemainingPercent;
    _statusContent.fiveHourResetAt = _cachedFiveHourResetAt;
    _statusContent.countdownNow = now;
    _fiveHourDialView.hasReset = _hasCachedFiveHourQuota && _cachedFiveHourResetAt > 0;
    _fiveHourDialView.resetAt = _cachedFiveHourResetAt;
    _fiveHourDialView.now = now;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    CGFloat calendarOffset = _calendarLayoutVisible ? CLBPlanningExpansion : 0.0;
    _fiveHourDialView.frame = NSMakeRect(258, 256 + calendarOffset, 26, 26);
    _fiveHourDialView.hidden = NO;
    _fiveHourCountdownValue.hidden = NO;
    BOOL english = CLBIsEnglish(self.preferences);
    _fiveHourValue.stringValue = _hasCachedFiveHourQuota
        ? [NSString stringWithFormat:@"%@%%", CLBDisplayNumber(_cachedFiveHourRemainingPercent)] : @"—";
    _fiveHourValue.accessibilityLabel = _hasCachedFiveHourQuota
        ? [NSString stringWithFormat:english ? @"5h left %@%%" : @"5h剩余%@%%", CLBDisplayNumber(_cachedFiveHourRemainingPercent)]
        : (english ? @"5h quota unavailable" : @"5h剩余暂不可用");
    NSDateFormatter *fiveHourTimeFormat = [NSDateFormatter new];
    fiveHourTimeFormat.dateFormat = @"HH:mm";
    NSString *fiveHourResetText = _hasCachedFiveHourQuota && _cachedFiveHourResetAt > 0
        ? [fiveHourTimeFormat stringFromDate:[NSDate dateWithTimeIntervalSince1970:_cachedFiveHourResetAt]] : @"—";
    NSString *fiveHourClockText = CLBFiveHourClockValueString(
        _hasCachedFiveHourQuota, _cachedFiveHourResetAt, now, _fiveHourClockDirection
    );
    _fiveHourCountdownValue.stringValue = [NSString stringWithFormat:@"%@ %@ · %@",
        _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp
            ? (english ? @"Used" : @"正计时") : (english ? @"Left" : @"倒计时"),
        fiveHourClockText, fiveHourResetText];
    _fiveHourCountdownValue.toolTip = [NSString stringWithFormat:english ? @"5-hour window: %@, resets at %@" : @"5 小时%@，%@ 重置",
        _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp
            ? (english ? @"used" : @"已用") : (english ? @"remaining" : @"剩余"),
        fiveHourResetText];
    _expiredValue.frame = NSMakeRect(14, 236 + calendarOffset, 130, 14);
    _fiveHourDialView.accessibilityLabel = english
        ? [NSString stringWithFormat:@"5-hour %@ clock, %@", _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"elapsed" : @"remaining", fiveHourClockText]
        : _hasCachedFiveHourQuota && _cachedFiveHourResetAt > 0
        ? [NSString stringWithFormat:@"五小时双针%@圆盘，%@%@",
            _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"正计时" : @"倒计时",
            _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"已流逝" : @"剩余",
            CLBFiveHourClockValueString(YES, _cachedFiveHourResetAt, now, _fiveHourClockDirection)]
        : @"五小时表盘，官方重置时间暂不可用";
    [_fiveHourDialView setNeedsDisplay:YES];
    _statusItem.length = _statusContent.requiredWidth;
    _chartView.hasQuota = YES;
    _chartView.plan = plan;
    _chartView.displayedAllocation = _allocation;
    [_statusContent setNeedsDisplay:YES];
    [_chartView setNeedsDisplay:YES];

    [self updatePrimaryMetricForPlan:plan];
    _todayValue.textColor = CLBStatusTodayColor(plan);
    _allocationValue.stringValue = [NSString stringWithFormat:@"%@%%",
                                     CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1])];
    _weeklyValue.stringValue = [NSString stringWithFormat:@"%@%%", CLBDisplayNumber(plan.remaining)];
    _weeklyValue.toolTip = nil;
    BOOL usesDailyTerms = _segmentCount == 7;
    NSString *periodAllocationTitle = CLBLocalizedStringForDefaults(self.preferences,
        usesDailyTerms ? @"今日设定额度" : @"当前段设定额度",
        usesDailyTerms ? @"Daily Cap" : @"Period Cap");
    _allocationTitle.stringValue = periodAllocationTitle;
    _todayHelpButton.accessibilityLabel = english
        ? [NSString stringWithFormat:@"Explain the %@ balance", usesDailyTerms ? @"daily" : @"current period"]
        : [NSString stringWithFormat:@"解释%@异常", usesDailyTerms ? @"今日剩余" : @"当前段剩余"];
    _allocationValue.accessibilityLabel = [NSString stringWithFormat:@"%@ %@%%", periodAllocationTitle,
                                           CLBDisplayNumber(plan.allocation.dayQuotas[plan.currentPeriod - 1])];
    _weeklyValue.accessibilityLabel = [NSString stringWithFormat:english ? @"Weekly %@%%" : @"本周剩余%@%%",
                                       CLBDisplayNumber(plan.remaining)];
    _periodValue.stringValue = CLBIsEnglish(self.preferences)
        ? [NSString stringWithFormat:@"Day %ld", (long)plan.currentPeriod]
        : [NSString stringWithFormat:@"第%ld段", (long)plan.currentPeriod];
    _periodValue.accessibilityLabel = _periodValue.stringValue;
    _periodValue.frame = NSMakeRect(14, 236 + calendarOffset, 130, 14);
    _periodValue.font = [NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium];
    _expiredValue.hidden = !_cachedExpired && _cachedFromAccountAPI;
    if (!_cachedFromAccountAPI) {
        _expiredValue.stringValue = [NSString stringWithFormat:CLBIsEnglish(self.preferences) ? @"Cached %@" : @"缓存 %@",
            [fiveHourTimeFormat stringFromDate:[NSDate dateWithTimeIntervalSince1970:
                _cachedSnapshotTimestamp]] ?: @"—"];
        _expiredValue.accessibilityLabel = [NSString stringWithFormat:@"旧额度数据，更新于%@，%@",
            CLBCycleDateString(_cachedSnapshotTimestamp), _cachedReadError ?: @"账户查询未成功"];
    } else {
        _expiredValue.stringValue = CLBLocalizedStringForDefaults(self.preferences, @"过期", @"Stale");
        _expiredValue.accessibilityLabel = @"快照已过期，等待刷新";
    }
    _periodValue.hidden = !_expiredValue.hidden;
    NSString *cycleStartText = CLBCycleDateString(_cachedCycleStart);
    NSString *cycleEndText = CLBCycleDateString(_cachedResetAt);
    [self layoutCycleStart:cycleStartText end:cycleEndText];
    _tierValue.stringValue = CLBTierName(plan.tier);
    _tierValue.textColor = CLBColorForTier(plan.tier);
    NSString *help = CLBBalanceHelpTextLocalized(plan, CLBIsEnglish(self.preferences));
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

- (void)advanceStatusTextProvider {
    if (CLBProviderModeIsSingle(_statusProviderMode)) return;
    _statusTextProvider = CLBNextVisibleProvider(_visibleProviderMask, _statusTextProvider);
    [self updateProviderStatus];
}

- (void)updateProviderStatus {
    if (!_statusContent) return;
    [self saveProviderState];
    CLBProviderState *codex = [self.providerRegistry contextForID:CLBProviderIDCodex].statePtr;
    CLBProviderState *gemini = [self.providerRegistry contextForID:CLBProviderIDGemini].statePtr;
    CLBProviderState *claude = [self.providerRegistry contextForID:CLBProviderIDClaude].statePtr;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    _statusContent.providerMode = _statusProviderMode;
    _statusContent.visibleProviderMask = _visibleProviderMask;
    _statusContent.showsGemini = _statusTextProvider == CLBVisibleProviderGemini;
    _statusContent.showsClaude = _statusTextProvider == CLBVisibleProviderClaude;
    _statusContent.showsClaudeThirdParty = _statusTextProvider == CLBVisibleProviderClaudeThirdParty;
    _statusContent.trackGeminiThirdParty = [self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey];
    _statusContent.monochrome = [self.preferences boolForKey:CLBStatusMonochromeDefaultsKey];
    NSInteger codexColor = [self.preferences objectForKey:CLBCodexColorDefaultsKey]
        ? [self.preferences integerForKey:CLBCodexColorDefaultsKey] : 0;
    NSInteger geminiColor = [self.preferences objectForKey:CLBGeminiColorDefaultsKey]
        ? [self.preferences integerForKey:CLBGeminiColorDefaultsKey] : 2;
    _statusContent.codexColor = CLBAgentColor(codexColor >= 0 && codexColor <= 7 ? codexColor : 0);
    _statusContent.geminiColor = CLBAgentColor(geminiColor >= 0 && geminiColor <= 7 ? geminiColor : 2);
    NSInteger claudeColor = [self.preferences objectForKey:CLBClaudeColorDefaultsKey] ? [self.preferences integerForKey:CLBClaudeColorDefaultsKey] : 5;
    NSColor *thirdPartyColor = CLBAgentColor(claudeColor >= 0 && claudeColor <= 7 ? claudeColor : 5);
    _statusContent.claudeColor = thirdPartyColor;
    CLBQuotaSnapshot *thirdParty = _geminiThirdPartySnapshot;
    _thirdPartyQuotaValue.hidden = ![_contextProviderID isEqualToString:CLBProviderIDGemini]
        || !_statusContent.trackGeminiThirdParty;
    BOOL english = CLBIsEnglish(self.preferences);
    NSString *thirdPartyName = english ? @"3P Claude" : @"第三方 Claude";
    NSString *thirdPartyText = [NSString stringWithFormat:@"%@：—", thirdPartyName];
    if (thirdParty) {
        NSString *five = thirdParty.hasFiveHourWindow ? CLBPercentString(thirdParty.fiveHourRemainingPercent) : @"—";
        thirdPartyText = english
            ? [NSString stringWithFormat:@"3P Claude: Week %@ · 5h %@", CLBPercentString(thirdParty.remainingPercent), five]
            : [NSString stringWithFormat:@"第三方 Claude：周 %@ · 5h %@", CLBPercentString(thirdParty.remainingPercent), five];
        if (thirdParty.hasFiveHourWindow && thirdParty.fiveHourResetAt > 0) {
            thirdPartyText = [thirdPartyText stringByAppendingFormat:english ? @" · Left %@" : @" · 倒计时 %@",
                CLBFiveHourClockValueString(YES, thirdParty.fiveHourResetAt, now, CLBFiveHourClockDirectionCountdown)];
        }
    }
    NSMutableAttributedString *thirdPartyLabel = [[NSMutableAttributedString alloc] initWithString:[@"● " stringByAppendingString:thirdPartyText]
        attributes:@{NSFontAttributeName: _thirdPartyQuotaValue.font ?: [NSFont systemFontOfSize:11 weight:NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.secondaryLabelColor}];
    [thirdPartyLabel addAttribute:NSForegroundColorAttributeName value:thirdPartyColor range:NSMakeRange(0, 1)];
    _thirdPartyQuotaValue.attributedStringValue = thirdPartyLabel;
    if (_statusContent.monochrome) {
        _statusContent.codexColor = NSColor.labelColor;
        _statusContent.geminiColor = NSColor.labelColor;
        _statusContent.claudeColor = NSColor.labelColor;
    }
    CLBQuotaPlan thirdPartyPlan = CLBMakePlan(thirdParty.usedPercent, thirdParty
        ? CLBCurrentPeriodForCycle(now, thirdParty.resetAt, thirdParty.windowMinutes) : 1, CLBDefaultAllocation());
    CLBProviderStatusQuota giftQuota = {thirdPartyPlan, thirdParty != nil, thirdParty.hasFiveHourWindow,
        thirdParty.fiveHourRemainingPercent, thirdParty.fiveHourResetAt};
    CLBProviderState *states[] = {codex, gemini, claude, NULL};
    CLBStatusQuotaMode quotaModes[] = {_statusQuotaMode, _geminiStatusQuotaMode, _claudeStatusQuotaMode,
        _claudeStatusQuotaMode};
    CLBProviderStatusQuota quotas[4];
    double weeklyFill[4], dailyFill[4], fiveHourFill[4];
    NSMutableArray<NSString *> *weeklyText = [NSMutableArray arrayWithCapacity:4];
    NSMutableArray<NSString *> *dailyText = [NSMutableArray arrayWithCapacity:4];
    NSMutableArray<NSString *> *fiveHourText = [NSMutableArray arrayWithCapacity:4];
    for (NSUInteger index = 0; index < 3; index++) {
        CLBProviderState *state = states[index];
        CLBQuotaPlan plan = CLBMakePlan(state->cachedUsedPercent, state->hasCachedQuota
            ? CLBCurrentPeriodForCycle(now, state->cachedResetAt, state->cachedWindowMinutes) : 1, state->allocation);
        quotas[index] = (CLBProviderStatusQuota){plan, state->hasCachedQuota, state->hasCachedFiveHourQuota,
            state->cachedFiveHourRemainingPercent, state->cachedFiveHourResetAt};
        double daily = CLBStatusSecondaryValue(quotas[index], CLBStatusQuotaModeDaily);
        double fiveHour = CLBStatusSecondaryValue(quotas[index], CLBStatusQuotaModeFiveHour);
        weeklyFill[index] = state->hasCachedQuota ? plan.remaining : 0;
        dailyFill[index] = isfinite(daily) ? daily : 0;
        fiveHourFill[index] = isfinite(fiveHour) ? fiveHour : 0;
        [weeklyText addObject:state->hasCachedQuota ? [_statusContent percentStringForValue:plan.remaining] : @"—"];
        [dailyText addObject:[_statusContent percentStringForValue:daily]];
        [fiveHourText addObject:[_statusContent percentStringForValue:fiveHour]];
    }
    quotas[3] = giftQuota;
    double giftDaily = CLBStatusSecondaryValue(giftQuota, CLBStatusQuotaModeDaily);
    double giftFiveHour = CLBStatusSecondaryValue(giftQuota, CLBStatusQuotaModeFiveHour);
    weeklyFill[3] = giftQuota.available ? thirdPartyPlan.remaining : 0;
    dailyFill[3] = isfinite(giftDaily) ? giftDaily : 0;
    fiveHourFill[3] = isfinite(giftFiveHour) ? giftFiveHour : 0;
    [weeklyText addObject:giftQuota.available ? [_statusContent percentStringForValue:thirdPartyPlan.remaining] : @"—"];
    [dailyText addObject:[_statusContent percentStringForValue:giftDaily]];
    [fiveHourText addObject:[_statusContent percentStringForValue:giftFiveHour]];
    _statusContent.codexWeeklyFill = weeklyFill[0];
    _statusContent.geminiWeeklyFill = weeklyFill[1];
    _statusContent.claudeWeeklyFill = weeklyFill[2];
    _statusContent.codexSecondaryFill = dailyFill[0];
    _statusContent.geminiSecondaryFill = dailyFill[1];
    _statusContent.claudeSecondaryFill = dailyFill[2];
    _statusContent.codexFiveHourFill = fiveHourFill[0];
    _statusContent.geminiFiveHourFill = fiveHourFill[1];
    _statusContent.claudeFiveHourFill = fiveHourFill[2];
    _statusContent.codexWeeklyText = weeklyText[0];
    _statusContent.geminiWeeklyText = weeklyText[1];
    _statusContent.claudeWeeklyText = weeklyText[2];
    _statusContent.codexSecondaryText = dailyText[0];
    _statusContent.geminiSecondaryText = dailyText[1];
    _statusContent.claudeSecondaryText = dailyText[2];
    _statusContent.codexFiveHourText = fiveHourText[0];
    _statusContent.geminiFiveHourText = fiveHourText[1];
    _statusContent.claudeFiveHourText = fiveHourText[2];
    _statusContent.claudeThirdPartyWeeklyFill = weeklyFill[3];
    _statusContent.claudeThirdPartySecondaryFill = dailyFill[3];
    _statusContent.claudeThirdPartyFiveHourFill = fiveHourFill[3];
    _statusContent.claudeThirdPartyWeeklyText = weeklyText[3];
    _statusContent.claudeThirdPartySecondaryText = dailyText[3];
    _statusContent.claudeThirdPartyFiveHourText = fiveHourText[3];
    _statusContent.codexHasFiveHour = quotas[0].hasFiveHour;
    _statusContent.geminiHasFiveHour = quotas[1].hasFiveHour;
    _statusContent.claudeHasFiveHour = quotas[2].hasFiveHour;
    _statusContent.codexFiveHourReset = quotas[0].fiveHourReset;
    _statusContent.geminiFiveHourReset = quotas[1].fiveHourReset;
    _statusContent.claudeFiveHourReset = quotas[2].fiveHourReset;

    _statusContent.geminiThirdPartyWeeklyFill = giftQuota.available ? thirdPartyPlan.remaining : 0;
    _statusContent.geminiThirdPartySecondaryFill = isfinite(giftDaily) ? giftDaily : 0;
    _statusContent.geminiThirdPartyFiveHourFill = isfinite(giftFiveHour) ? giftFiveHour : 0;

    NSUInteger activeIndex = _statusTextProvider == CLBVisibleProviderClaudeThirdParty ? 3
        : _statusContent.showsClaude ? 2 : _statusContent.showsGemini ? 1 : 0;
    CLBProviderStatusQuota active = quotas[activeIndex];
    _statusContent.segmentCount = states[activeIndex] ? states[activeIndex]->segmentCount
        : CLBDefaultAllocation().segmentCount;
    _statusContent.quotaMode = quotaModes[activeIndex];
    _statusContent.statusWindowsMask = _statusWindowsMask;
    _statusContent.english = CLBIsEnglish(self.preferences);
    _statusContent.hasQuota = active.available;
    _statusContent.plan = active.plan;
    _statusContent.hasFiveHourQuota = active.hasFiveHour;
    _statusContent.fiveHourRemainingPercent = active.fiveHourRemaining;
    _statusContent.fiveHourResetAt = active.fiveHourReset;
    _statusContent.countdownNow = now;
    _statusItem.length = _statusContent.requiredWidth;
    [_statusContent setNeedsDisplay:YES];

    if (_statusProviderMode == CLBStatusProviderCodex && !_contextGemini) return;
    NSArray<NSString *> *names = @[@"Codex", @"Gemini", @"Claude", english ? @"3P Claude" : @"Claude (3P)"];
    CLBVisibleProvidersMask providerMasks[] = {CLBVisibleProviderCodex, CLBVisibleProviderGemini,
        CLBVisibleProviderClaude, CLBVisibleProviderClaudeThirdParty};
    NSMutableArray<NSString *> *descriptions = [NSMutableArray arrayWithCapacity:4];
    for (NSUInteger index = 0; index < names.count; index++) {
        if (!(_visibleProviderMask & providerMasks[index])) continue;
        [descriptions addObject:CLBStatusQuotaDescription(names[index], quotas[index], now, _fiveHourClockDirection, english)];
    }
    if (!CLBProviderModeIsSingle(_statusProviderMode) && (_visibleProviderMask & CLBVisibleProviderGemini)
        && _statusContent.trackGeminiThirdParty && !(_visibleProviderMask & CLBVisibleProviderClaudeThirdParty)) {
        [descriptions addObject:CLBStatusQuotaDescription(english ? @"3P Claude" : @"Claude (3P)", giftQuota, now, _fiveHourClockDirection, english)];
    }
    NSString *text = [descriptions componentsJoinedByString:english ? @"; " : @"；"];
    _statusItem.button.toolTip = text;
    _statusItem.button.accessibilityLabel = text;
}

- (void)updateAccessibility {
    if (!_hasCachedQuota) return;
    CLBQuotaPlan plan = CLBMakePlan(_cachedUsedPercent, _cachedCurrentPeriod, _allocation);
    NSString *cycleRange = CLBCycleRangeString(_cachedCycleStart, _cachedResetAt);
    if (CLBIsEnglish(self.preferences)) {
        NSMutableArray<NSString *> *windows = [NSMutableArray arrayWithCapacity:3];
        if (_statusWindowsMask & CLBStatusWindowsDay)
            [windows addObject:[NSString stringWithFormat:@"Day %@", CLBPercentString(plan.signedDailyPercent)]];
        if (_statusWindowsMask & CLBStatusWindowsFiveHour)
            [windows addObject:[NSString stringWithFormat:@"5h %@", _hasCachedFiveHourQuota
                ? CLBPercentString(_cachedFiveHourRemainingPercent) : @"—"]];
        if (_statusWindowsMask & CLBStatusWindowsWeek)
            [windows addObject:[NSString stringWithFormat:@"Week %@", CLBPercentString(plan.remaining)]];
        NSString *cycle = cycleRange.length ? [NSString stringWithFormat:@"Cycle %@", cycleRange] : @"";
        NSString *source = _cachedFromAccountAPI ? @"Live quota data" : @"Cached quota data";
        NSString *stale = _cachedExpired ? @" · Stale; waiting for refresh" : @"";
        NSString *clock = CLBFiveHourClockValueString(_hasCachedFiveHourQuota,
            _cachedFiveHourResetAt, _cachedRefreshNow, _fiveHourClockDirection);
        NSString *direction = _fiveHourClockDirection == CLBFiveHourClockDirectionCountUp ? @"Used" : @"Left";
        NSString *text = [NSString stringWithFormat:@"%@ · %@ · %@ %@ · %@ · Reserve %@%%%@ · %@",
            _contextProviderID ?: @"Codex", [windows componentsJoinedByString:@" · "], direction,
            clock, cycle, CLBDisplayNumber(plan.allocation.reserve), stale, source];
        _statusItem.button.toolTip = text;
        _statusItem.button.accessibilityLabel = text;
        return;
    }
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
        @"划粥，周电池剩余%@%%，动态中性色；%@%@；%@档，%@，官方周期第%ld段，选择%ld个工作日%@，周期%@，%@%@%%，计划保留%@%%，状态栏%@显示。左键打开，右键设置",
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
        statusDisplayName];
    _statusItem.button.toolTip = _hasCachedFiveHourQuota
            ? [NSString stringWithFormat:@"5小时额度%@%@", countdownText, clockDirectionText]
            : nil;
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


@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--self-test") == 0) return CLBRunSelfTest();
        if (argc == 3 && strcmp(argv[1], "--render-shots") == 0) return CLBRenderRefactorShots(@(argv[2]));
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
