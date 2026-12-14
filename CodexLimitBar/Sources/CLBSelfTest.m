#import "CLBWebMenuDelegateInternal.h"
#import "CLBSelfTest.h"

@interface CLBShotBackground : NSView
@end

@interface CLBTestStatusItem : NSObject
@property(nonatomic, strong) NSButton *button;
@property(nonatomic) CGFloat length;
@end
@implementation CLBTestStatusItem
@end

static BOOL CLBCaptureStatusView(CLBBatteryStatusView *status, NSString *path) {
    NSRect previousFrame = status.frame;
    [status setFrameSize:NSMakeSize(status.requiredWidth, 24)];
    const CGFloat scale = 4;
    const CGFloat padding = 6;
    NSRect canvas = NSInsetRect(status.bounds, -padding, -padding);
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL pixelsWide:(NSInteger)ceil(NSWidth(canvas) * scale)
        pixelsHigh:(NSInteger)ceil(NSHeight(canvas) * scale) bitsPerSample:8 samplesPerPixel:4
        hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext, scale, scale);
    CGContextTranslateCTM(NSGraphicsContext.currentContext.CGContext, padding, padding);
    [[NSColor colorWithWhite:0.16 alpha:1.0] setFill];
    NSRectFill(canvas);
    [[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua] performAsCurrentDrawingAppearance:^{
        [status drawRect:status.bounds];
    }];
    [NSGraphicsContext restoreGraphicsState];
    status.frame = previousFrame;
    NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES];
}

@implementation CLBShotBackground
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    [[NSColor colorWithWhite:0.16 alpha:1.0] setFill];
    NSRectFill(self.bounds);
}
@end

static CLBQuotaSnapshot *CLBThirdPartyFixture(void) {
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSString *reset = [[NSISO8601DateFormatter new] stringFromDate:[NSDate dateWithTimeIntervalSince1970:now + 86400]];
    return CLBQuotaSnapshotFromAgyClaudeUsage(@{@"status": @"SUCCESS", @"command": @{@"data": @{@"groups": @[
        @{@"name": @"Claude and GPT models", @"buckets": @[
            @{@"id": @"3p-weekly", @"remaining_fraction": @0.27, @"reset_time": reset},
            @{@"id": @"3p-5h", @"remaining_fraction": @0.38, @"reset_time": NSNull.null}
        ]}
    ]}}}, now);
}

static BOOL CLBStatusHasClaudeTint(CLBBatteryStatusView *view) {
    // Draw the AppKit view and look for warm-colored pixels in the rendered bars and text.
    NSAppearance *appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    view.appearance = appearance;
    view.frame = NSMakeRect(0, 0, view.requiredWidth, 24);
    NSImage *image = [[NSImage alloc] initWithSize:view.bounds.size];
    [image lockFocus];
    [appearance performAsCurrentDrawingAppearance:^{ [view drawRect:view.bounds]; }];
    [image unlockFocus];
    NSBitmapImageRep *bitmap = [NSBitmapImageRep imageRepWithData:image.TIFFRepresentation];
    for (NSInteger y = 0; y < bitmap.pixelsHigh; y++) {
        for (NSInteger x = 0; x < bitmap.pixelsWide; x++) {
            NSColor *color = [[bitmap colorAtX:x y:y] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
            if (color.alphaComponent > 0.5 && color.redComponent > color.greenComponent + 0.15
                && color.redComponent > color.blueComponent + 0.15) return YES;
        }
    }
    return NO;
}

@implementation CLBWebMenuDelegate (SelfTest)
- (BOOL)runWorkdayUITest {
    NSMenuItem *dailyModeSender = [NSMenuItem new];
    dailyModeSender.tag = CLBStatusQuotaModeDaily;
    NSMenuItem *fiveHourModeSender = [NSMenuItem new];
    fiveHourModeSender.tag = CLBStatusQuotaModeFiveHour;
    NSString *suite = [NSString stringWithFormat:@"io.github.Houxu-CHEN.Huazhou.ui-selftest.%d",
                       NSProcessInfo.processInfo.processIdentifier];
    NSUserDefaults *testDefaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    [testDefaults removePersistentDomainForName:suite];
    [testDefaults setInteger:CLBLanguageModeSystem forKey:CLBLanguageModeDefaultsKey];
    BOOL systemLanguageModePassed = CLBCurrentLanguageMode(testDefaults) == CLBLanguageModeSystem;
    [testDefaults setInteger:CLBLanguageModeChinese forKey:CLBLanguageModeDefaultsKey];
    BOOL chineseLanguageModePassed = CLBCurrentLanguageMode(testDefaults) == CLBLanguageModeChinese
        && !CLBIsEnglish(testDefaults);
    [testDefaults setInteger:CLBLanguageModeEnglish forKey:CLBLanguageModeDefaultsKey];
    BOOL englishLanguageModePassed = CLBCurrentLanguageMode(testDefaults) == CLBLanguageModeEnglish
        && CLBIsEnglish(testDefaults);
    [testDefaults setInteger:CLBLanguageModeChinese forKey:CLBLanguageModeDefaultsKey];
    BOOL languageModesPassed = systemLanguageModePassed && chineseLanguageModePassed && englishLanguageModePassed;
    fprintf(languageModesPassed ? stdout : stderr, "language mode self-test: %s\n",
        languageModesPassed ? "PASS" : "FAIL");
    CLBProviderRegistry *registry = [CLBProviderRegistry new];
    [registry registerProvider:[CLBCodexQuotaProvider new] defaults:testDefaults];
    [registry registerProvider:[CLBGeminiQuotaProvider new] defaults:testDefaults];
    CLBProviderContext *codexContext = [registry contextForID:CLBProviderIDCodex];
    CLBProviderContext *geminiContext = [registry contextForID:CLBProviderIDGemini];
    [codexContext.defaults setInteger:17 forKey:@"provider-isolation-test"];
    [geminiContext.defaults setInteger:29 forKey:@"provider-isolation-test"];
    BOOL providersPassed = registry.contexts.count == 2
        && [registry contextAtIndex:0] == codexContext
        && [registry contextAtIndex:1] == geminiContext
        && [registry contextAtIndex:2] == nil
        && [registry contextForID:@"missing"] == nil
        && [testDefaults integerForKey:@"provider-isolation-test"] == 17
        && [codexContext.defaults integerForKey:@"provider-isolation-test"] == 17
        && [geminiContext.defaults integerForKey:@"provider-isolation-test"] == 29
        && [[testDefaults dictionaryForKey:@"HuazhouGeminiPlanningV1"][@"provider-isolation-test"] integerValue] == 29;
    [geminiContext.defaults removeObjectForKey:@"provider-isolation-test"];
    providersPassed = providersPassed && [geminiContext.defaults objectForKey:@"provider-isolation-test"] == nil
        && [codexContext.defaults integerForKey:@"provider-isolation-test"] == 17;
    _preferences = testDefaults;
    _statusWindowsMask = CLBStatusWindowsDay | CLBStatusWindowsFiveHour;
    [testDefaults setInteger:(NSInteger)_statusWindowsMask forKey:CLBStatusWindowsMaskDefaultsKey];
    _visibleProviderMask = CLBVisibleProviderCodex;
    _statusTextProvider = CLBVisibleProviderCodex;
    _dualLayoutMode = CLBStatusProviderSplitRing;
    _segmentCount = 5;
    _reservePreference = 22;
    _workdayMask = 31;
    _allocation = CLBDefaultAllocationForMask(5, 22, 31);
    _reserveDraft = 24;
    _hasPlanningDraft = YES;
    [self switchProviderContext:YES];
    _segmentCount = 6;
    _reservePreference = 35;
    _workdayMask = 63;
    _allocation = CLBDefaultAllocationForMask(6, 35, 63);
    _reserveDraft = 40;
    _hasPlanningDraft = NO;
    [self switchProviderContext:NO];
    providersPassed = providersPassed && _segmentCount == 5 && _reservePreference == 22
        && _workdayMask == 31 && _reserveDraft == 24 && _hasPlanningDraft
        && CLBAllocationsEqual(_allocation, CLBDefaultAllocationForMask(5, 22, 31));
    [self switchProviderContext:YES];
    providersPassed = providersPassed && _segmentCount == 6 && _reservePreference == 35
        && _workdayMask == 63 && _reserveDraft == 40 && !_hasPlanningDraft
        && CLBAllocationsEqual(_allocation, CLBDefaultAllocationForMask(6, 35, 63));
    [self switchToProviderID:CLBProviderIDClaude];
    _reserveDraft = 19; _hasPlanningDraft = YES; _cachedUsedPercent = 73; _hasCachedQuota = YES;
    _hasCachedFiveHourQuota = YES; _cachedFiveHourRemainingPercent = 38; _cachedFiveHourResetAt = 0;
    [self switchToProviderID:CLBProviderIDGemini];
    providersPassed = providersPassed && _reserveDraft == 40 && !_hasPlanningDraft;
    [self switchToProviderID:CLBProviderIDClaude];
    providersPassed = providersPassed && _reserveDraft == 19 && _hasPlanningDraft && _cachedUsedPercent == 73;
    [self switchProviderContext:NO];
    _hasPlanningDraft = NO;
    _hasCachedFiveHourQuota = YES;
    _cachedFiveHourRemainingPercent = 38.0;
    _cachedFiveHourResetAt = 0.0;
    _geminiThirdPartySnapshot = CLBThirdPartyFixture();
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
    CGFloat providerTopBeforeToggle = NSMinY(_providerControl.frame);
    BOOL filteredProviderControlPassed = _providerControl.segmentCount == 1
        && [[_providerControl labelForSegment:0] isEqual:@"Codex"]
        && [_providerControl.accessibilityLabel isEqual:@"额度来源"];
    [self toggleThirdParty:nil];
    providersPassed = providersPassed && filteredProviderControlPassed
        && _providerControl.segmentCount == 1
        && [testDefaults boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]
        && providerTopBeforeToggle > 400.0
        && NSMinY(_providerControl.frame) == providerTopBeforeToggle;
    [self toggleThirdParty:nil];
    providersPassed = providersPassed && _providerControl.segmentCount == 1
        && _thirdPartyQuotaValue.hidden;
    [self switchProviderContext:NO];
    _providerControl.selectedSegment = 0;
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
        && NSHeight(_workdayButtons.firstObject.frame) == 100.0
        && _workdayIncreaseButtons.count == 7 && _workdayDecreaseButtons.count == 7;
    for (NSInteger index = 1; index < 7 && buttonGeometry; index++) {
        buttonGeometry = fabs(NSMinX(_workdayButtons[index].frame)
            - NSMaxX(_workdayButtons[index - 1].frame) - 3.0) < 0.001;
    }
    BOOL activeUI = !_workdayCalendar.hidden
        && NSHeight(_panel.frame) == CLBPanelHeight + CLBPlanningExpansion
        && [_todayValue.stringValue isEqual:@"−217%"]
        && [_allocationValue.stringValue isEqual:@"12%"]
        && [_tierValue.stringValue isEqual:@"保留"]
        && [_todayValue.textColor isEqual:CLBReserveColor()]
        && [_tierValue.textColor isEqual:CLBReserveColor()]
        && [_workdayCalendar.accessibilityLabel containsString:@"已选6天"];
    BOOL fiveHourHeroPassed = !_contextGemini
        && _statusQuotaMode != CLBStatusQuotaModeFiveHour
        && !_weeklyValue.hidden && !_fiveHourValue.hidden
        && !_fiveHourDialView.hidden && !_fiveHourCountdownValue.hidden
        && _weeklyValue.font.pointSize >= 26.0 && _fiveHourValue.font.pointSize >= 26.0
        && _weeklyValue.font.pointSize > _todayValue.font.pointSize
        && _weeklyValue.font.pointSize > _allocationValue.font.pointSize
        && [_fiveHourValue.stringValue isEqual:[NSString stringWithFormat:@"%@%%",
            CLBDisplayNumber(_cachedFiveHourRemainingPercent)]]
        && [_fiveHourValue.accessibilityLabel isEqual:[NSString stringWithFormat:@"5h剩余%@%%",
            CLBDisplayNumber(_cachedFiveHourRemainingPercent)]]
        && [_weeklyValue.accessibilityLabel hasPrefix:@"本周剩余"]
        && NSHeight(_panel.frame) == CLBPanelHeight + CLBPlanningExpansion;
    BOOL fiveHourEmptyPassed = YES;
    BOOL priorFiveHourAvailable = _hasCachedFiveHourQuota;
    _hasCachedFiveHourQuota = NO;
    [self updateStatus];
    fiveHourEmptyPassed = [_fiveHourValue.stringValue isEqual:@"—"]
        && [_fiveHourValue.accessibilityLabel isEqual:@"5h剩余暂不可用"]
        && !_fiveHourDialView.hidden && !_fiveHourCountdownValue.hidden
        && [_fiveHourCountdownValue.stringValue containsString:@"—"];
    _hasCachedFiveHourQuota = priorFiveHourAvailable;
    [self updateStatus];
    NSArray<NSView *> *primaryMetrics = @[
        _weeklyValue, _fiveHourValue, _fiveHourDialView, _todayValue, _allocationValue,
        _tierValue, _refreshButton, _expiredValue
    ];
    CLBPanelCard *primaryCard = nil;
    for (NSView *view in _panel.contentView.subviews) {
        if ([view isKindOfClass:CLBPanelCard.class] && NSMinX(view.frame) == 6.0
            && NSWidth(view.frame) == 288.0 && NSHeight(view.frame) == 151.0) {
            primaryCard = (CLBPanelCard *)view;
        }
    }
    CLBPanelCard *cycleCard = nil;
    CLBPanelCard *controlCard = nil;
    NSTextField *calendarTitle = nil;
    NSTextField *reserveTitle = nil;
    for (NSView *view in _panel.contentView.subviews) {
        if ([view isKindOfClass:NSTextField.class]) {
            NSTextField *label = (NSTextField *)view;
            if ([label.stringValue isEqual:@"每日用量"]) calendarTitle = label;
            if ([label.stringValue isEqual:@"保留额度"]) reserveTitle = label;
        }
        if (![view isKindOfClass:CLBPanelCard.class] || NSMinX(view.frame) != 6.0
            || NSWidth(view.frame) != 288.0 || view == primaryCard) continue;
        if (NSHeight(view.frame) == 274.0) cycleCard = (CLBPanelCard *)view;
        if (NSHeight(view.frame) == 75.0) controlCard = (CLBPanelCard *)view;
    }
    BOOL primaryGeometryPassed = primaryCard != nil;
    NSRect cardBounds = primaryCard.frame;
    for (NSView *metric in primaryMetrics) {
        primaryGeometryPassed = primaryGeometryPassed
            && NSContainsRect(cardBounds, metric.frame);
    }
    for (NSUInteger first = 0; first < primaryMetrics.count; first++) {
        NSView *a = primaryMetrics[first];
        if (a.hidden) continue;
        for (NSUInteger second = first + 1; second < primaryMetrics.count; second++) {
            NSView *b = primaryMetrics[second];
            if (!b.hidden && NSIntersectsRect(a.frame, b.frame)) primaryGeometryPassed = NO;
        }
    }
    BOOL cycleGeometryPassed = cycleCard != nil && controlCard != nil;
    if (cycleGeometryPassed) {
        NSRect cycleBounds = cycleCard.frame;
        NSArray<NSView *> *cycleContents = @[
            _cycleStartValue, _cycleArrowValue, _cycleEndValue, _chartView,
            _thirdPartyQuotaValue, calendarTitle, _clearWorkdaysButton,
            _midLevelWorkdaysButton, _reuseWorkdaysButton, _dailyChartView, _workdayCalendar
        ];
        for (NSView *view in cycleContents) {
            if (view == _thirdPartyQuotaValue && view.hidden) continue;
            cycleGeometryPassed = cycleGeometryPassed && NSContainsRect(cycleBounds, view.frame);
        }
        for (NSUInteger first = 0; first < cycleContents.count; first++) {
            NSView *a = cycleContents[first];
            if (a.hidden) continue;
            for (NSUInteger second = first + 1; second < cycleContents.count; second++) {
                NSView *b = cycleContents[second];
                if (!b.hidden && NSIntersectsRect(a.frame, b.frame)) cycleGeometryPassed = NO;
            }
        }
        NSRect controlBounds = controlCard.frame;
        NSArray<NSView *> *controlContents = @[
            reserveTitle, _reserveSlider, _reserveDraftValue,
            _cancelPlanningButton, _confirmPlanningButton
        ];
        for (NSView *view in controlContents)
            cycleGeometryPassed = cycleGeometryPassed && NSContainsRect(controlBounds, view.frame);
        for (NSButton *button in _workdayButtons) {
            NSRect buttonFrame = [_workdayCalendar convertRect:button.frame toView:_panel.contentView];
            CLBWorkdayButton *dayButton = (CLBWorkdayButton *)button;
            cycleGeometryPassed = cycleGeometryPassed && NSContainsRect(cycleBounds, buttonFrame);
            cycleGeometryPassed = cycleGeometryPassed
                && dayButton.increaseButton != nil && dayButton.decreaseButton != nil
                && NSContainsRect(dayButton.bounds, dayButton.increaseButton.frame)
                && NSContainsRect(dayButton.bounds, dayButton.decreaseButton.frame);
        }
        cycleGeometryPassed = cycleGeometryPassed
            && NSMinY(primaryCard.frame) - NSMaxY(cycleCard.frame) >= 8.0
            && NSMinY(cycleCard.frame) - NSMaxY(controlCard.frame) >= 8.0
            && NSMinY(controlCard.frame) - 33.0 >= 8.0
            && !NSIntersectsRect(primaryCard.frame, cycleCard.frame)
            && !NSIntersectsRect(cycleCard.frame, controlCard.frame)
            && !NSIntersectsRect(primaryCard.frame, controlCard.frame)
            && NSMinX(_periodValue.frame) == 14.0
            && NSWidth(_periodValue.frame) == 130.0
            && NSMinX(_expiredValue.frame) == 14.0
            && NSWidth(_expiredValue.frame) == 130.0
            && NSMinY(_periodValue.frame) == NSMinY(_fiveHourCountdownValue.frame)
            && NSMaxX(_periodValue.frame) <= NSMinX(_fiveHourCountdownValue.frame)
            && !NSIntersectsRect(_todayHelpButton.frame, _todayValue.frame)
            && fabs(NSMinX(_todayHelpButton.frame) - (NSMinX(_todayTitle.frame)
                + ceil([_todayTitle.stringValue sizeWithAttributes:@{
                    NSFontAttributeName: _todayTitle.font
                }].width) + 3.0)) < 0.001
            && fabs(NSMidY(_todayHelpButton.frame) - NSMidY(_todayTitle.frame)) <= 1.0;
    }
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
    NSString *rotateTitle = [NSString stringWithFormat:@"多模型：定时轮转（每 %.0f 秒）",
                             _providerRotateInterval];
    BOOL rotateIntervalPassed = fabs(_providerRotateInterval - 5.0) < 0.001
        && fabs(CLBProviderRotateIntervalSeconds - 5.0) < 0.001
        && fabs(CLBLoadProviderRotateInterval(testDefaults) - 5.0) < 0.001
        && [testDefaults objectForKey:CLBRotateIntervalSecondsDefaultsKey] == nil
        && [_dualRotateItem.title isEqual:rotateTitle]
        && [_rotateIntervalItem.title isEqual:@"轮换间隔（5 秒）"]
        && _rotateIntervalItem.enabled
        && [_rotateIntervalItem.submenu itemWithTag:1] != nil
        && [_rotateIntervalItem.submenu itemWithTag:2] != nil
        && fabs(CLBSanitizeProviderRotateInterval(1.0) - 1.0) < 0.001
        && [[_rotateIntervalItem.submenu itemWithTag:5] state] == NSControlStateValueOn
        && [[_rotateIntervalItem.submenu itemWithTag:10] state] == NSControlStateValueOff;
    [testDefaults setInteger:7 forKey:CLBRotateIntervalSecondsDefaultsKey];
    rotateIntervalPassed = rotateIntervalPassed
        && fabs(CLBLoadProviderRotateInterval(testDefaults) - 5.0) < 0.001;
    [testDefaults removeObjectForKey:CLBRotateIntervalSecondsDefaultsKey];
    if (!rotateIntervalPassed) fprintf(stderr, "rotate interval title=%s interval=%.3f\n",
        _dualRotateItem.title.UTF8String, _providerRotateInterval);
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

    [self beginPlanningDraftIfNeeded];
    [self decreaseWorkdayLevel:_workdayDecreaseButtons[1]];
    [self decreaseWorkdayLevel:_workdayDecreaseButtons[1]];
    BOOL nonWorkingPreviewPassed = _workdayDraftMask == 117
        && [_todayValue.stringValue isEqual:@"—"]
        && [_todayTitle.stringValue isEqual:@"当前段剩余"]
        && [_todayValue.accessibilityLabel isEqual:@"当前段剩余无设定额度，显示破折号"]
        && [_allocationValue.stringValue isEqual:allocationBeforeDraft]
        && _statusContent.plan.signedDailyPercent == statusBeforeDraft.signedDailyPercent
        && _chartView.plan.allocation.dayQuotas[1] == 0.0
        && [_tierValue.stringValue isEqual:@"危险"]
        && [_todayValue.textColor isEqual:CLBDangerColor()];
    if (!nonWorkingPreviewPassed) fprintf(stderr, "nonwork stage mask=%lu today=%s title=%s ax=%s alloc=%s tier=%s plan=%.1f color=%d\n",
        (unsigned long)_workdayDraftMask, _todayValue.stringValue.UTF8String,
        _todayTitle.stringValue.UTF8String, _todayValue.accessibilityLabel.UTF8String,
        _allocationValue.stringValue.UTF8String, _tierValue.stringValue.UTF8String,
        _statusContent.plan.signedDailyPercent, [_todayValue.textColor isEqual:CLBDangerColor()]);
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

    NSArray<NSString *> *fitSamples = @[@"100%", @"−217%", @"+125%", @"−999%", @"−1000%", @"−9999%", @"−9999999%"];
    BOOL fitPassed = YES;
    for (NSString *sample in fitSamples) {
        _todayValue.stringValue = sample;
        _todayValue.accessibilityLabel = sample;
        [self fitPrimaryMetricText];
        CGFloat measured = ceil([sample sizeWithAttributes:@{
            NSFontAttributeName: _todayValue.font
        }].width);
        BOOL sampleFits = measured <= NSWidth(_todayValue.bounds)
            && _todayValue.font.pointSize >= 12.0
            && _todayValue.font.pointSize <= 16.0
            && [_todayValue.accessibilityLabel isEqual:sample];
        if (!sampleFits) {
            fprintf(stderr, "fit sample=%s font=%.1f measured=%.1f available=%.1f\n",
                    sample.UTF8String, _todayValue.font.pointSize, measured,
                    NSWidth(_todayValue.bounds));
        }
        fitPassed = fitPassed && sampleFits;
        if ([sample isEqual:@"100%"] && _todayValue.font.pointSize != 16.0) fitPassed = NO;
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
        && NSMinX(_undoReplanButton.frame) == 14.0
        && NSMaxX(_undoReplanButton.frame) <= NSMinX(_confirmPlanningButton.frame)
        && [_undoReplanButton.title isEqual:@"撤销再次规划"];
    [_undoReplanButton performClick:nil];
    undoUIPassed = undoUIPassed
        && CLBAllocationsEqual(_allocation, _initialAllocation)
        && _undoReplanButton.hidden;
    _hasCachedFiveHourQuota = YES;
    _cachedFiveHourRemainingPercent = 89.0;
    _cachedFiveHourResetAt = now + 5.0 * 3600.0;
    [self updateStatus];
    NSMenuItem *windowSender = [NSMenuItem new];
    windowSender.tag = (NSInteger)CLBStatusWindowsFiveHour;
    [self toggleStatusWindow:windowSender];
    BOOL statusQuotaModePassed = _statusWindowsMask == CLBStatusWindowsDay
        && _statusContent.statusWindowsMask == CLBStatusWindowsDay
        && _statusContent.requiredWidth > 0;
    windowSender.tag = (NSInteger)CLBStatusWindowsDay;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed
        && _statusWindowsMask == CLBStatusWindowsDay;
    windowSender.tag = (NSInteger)CLBStatusWindowsWeek;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == 5;
    windowSender.tag = (NSInteger)CLBStatusWindowsDay;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == CLBStatusWindowsWeek;
    windowSender.tag = (NSInteger)CLBStatusWindowsFiveHour;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == 6;
    windowSender.tag = (NSInteger)CLBStatusWindowsWeek;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == CLBStatusWindowsFiveHour;
    windowSender.tag = (NSInteger)CLBStatusWindowsDay;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == 3;
    CLBStatusDisplayMode savedDisplayMode = _statusContent.displayMode;
    BOOL everyWindowSetRendered = YES;
    for (NSInteger display = CLBStatusDisplayModeBattery; display <= CLBStatusDisplayModeRing; display++) {
        _statusContent.displayMode = (CLBStatusDisplayMode)display;
        for (NSUInteger windows = 1; windows <= 7; windows++) {
            _statusContent.statusWindowsMask = windows;
            CGFloat width = _statusContent.requiredWidth;
            _statusContent.frame = NSMakeRect(0.0, 0.0, width, 24.0);
            NSBitmapImageRep *representation = [_statusContent bitmapImageRepForCachingDisplayInRect:_statusContent.bounds];
            everyWindowSetRendered = everyWindowSetRendered && width > 0.0 && representation != nil;
            if (representation) [_statusContent cacheDisplayInRect:_statusContent.bounds toBitmapImageRep:representation];
        }
    }
    _statusContent.displayMode = savedDisplayMode;
    _statusContent.statusWindowsMask = _statusWindowsMask;
    _statusItem.length = _statusContent.requiredWidth;
    statusQuotaModePassed = statusQuotaModePassed && everyWindowSetRendered;
    windowSender.tag = (NSInteger)CLBStatusWindowsWeek;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed
        && _statusWindowsMask == 7 && _statusContent.statusWindowsMask == 7
        && _statusContent.requiredWidth > 0;
    windowSender.tag = (NSInteger)CLBStatusWindowsDay;
    [self toggleStatusWindow:windowSender];
    windowSender.tag = (NSInteger)CLBStatusWindowsWeek;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == 2;
    windowSender.tag = (NSInteger)CLBStatusWindowsDay;
    [self toggleStatusWindow:windowSender];
    statusQuotaModePassed = statusQuotaModePassed && _statusWindowsMask == 3;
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
        && [_periodValue.stringValue isEqual:@"第7段"]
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
    [self toggleVisibleProvider:_showGeminiItem];
    providersPassed = providersPassed && _providerControl.segmentCount == 2;
    _providerControl.selectedSegment = 1;
    [self selectPanelProvider:_providerControl];
    BOOL providerPassed = _contextGemini && !_fiveHourDialView.hidden
        && geminiFixture != nil && _hasCachedQuota && !_cachedFromAccountAPI
        && [_fiveHourValue.stringValue isEqual:@"96%"]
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
    CLBScopedDefaults *reloadedGemini = [[CLBScopedDefaults alloc] initWithBacking:testDefaults namespaceKey:@"HuazhouGeminiPlanningV1"];
    CLBPlanState reloadedPlan = CLBLoadPlanStateForCycle(reloadedGemini, _cachedCycleIdentity,
        _segmentCount, _reservePreference, _workdayMask, NULL);
    providerPassed = providerPassed && reloadedPlan.active.reserve == 20.0;
    _reserveSlider.doubleValue = 10;
    [self changeReserveDraft:_reserveSlider];
    [self cancelPlanningDraft:nil];
    providerPassed = providerPassed && _reservePreference == 20 && !_hasPlanningDraft;
    [self selectDualLayout:_dualSplitItem];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderSplitRing
        && _statusContent.codexWeeklyFill == 21.0 && _statusContent.geminiWeeklyFill == 51.0
        && _dualSplitItem.state == NSControlStateValueOn
        && [testDefaults integerForKey:CLBStatusProviderModeDefaultsKey] == CLBStatusProviderSplitRing;
    [self advanceStatusTextProvider];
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
    BOOL indicatorPassed = !_statusContent.isFlipped;
    CLBBatteryStatusView *alignmentView = [[CLBBatteryStatusView alloc] initWithFrame:NSMakeRect(0, 0, 240, 24)];
    alignmentView.providerMode = CLBStatusProviderRotate;
    alignmentView.visibleProviderMask = CLBAllVisibleProviders;
    alignmentView.displayMode = CLBStatusDisplayModeBattery;
    alignmentView.codexWeeklyText = @"97%";
    alignmentView.geminiWeeklyText = @"51%";
    alignmentView.codexSecondaryText = @"08%";
    alignmentView.geminiSecondaryText = @"51%";
    alignmentView.claudeWeeklyText = @"100%";
    alignmentView.claudeSecondaryText = @"−105%";
    NSColor *testColor = NSColor.labelColor;
    CGFloat twoDigitWidth = ceil([@"00%" sizeWithAttributes:[alignmentView numberAttributesWithColor:testColor]].width);
    CGFloat slot = [alignmentView numberSlotWidthForText:@"97%" otherText:@"51%" color:testColor];
    CGFloat widthCodex = [alignmentView requiredWidthForWeeklyText:@"97%" todayText:@"08%"];
    alignmentView.showsGemini = YES;
    CGFloat widthGemini = [alignmentView requiredWidthForWeeklyText:@"51%" todayText:@"51%"];
    CGFloat widthClaude = [alignmentView requiredWidthForWeeklyText:@"100%" todayText:@"−105%"];
    CGFloat largerSlot = [alignmentView numberSlotWidthForText:@"51%" otherText:@"100%" color:testColor];
    CGFloat negativeSlot = [alignmentView numberSlotWidthForText:@"08%" otherText:@"−05%" color:testColor];
    CGFloat clockRotateWidth = alignmentView.requiredWidth;
    alignmentView.providerMode = CLBStatusProviderSplitRing;
    CGFloat clockDoubleWidth = alignmentView.requiredWidth;
    CGFloat batteryWidth = alignmentView.requiredWidth;
    alignmentView.displayMode = CLBStatusDisplayModeRing;
    CGFloat ringWidth = alignmentView.requiredWidth;
    indicatorPassed = indicatorPassed && slot == twoDigitWidth && widthCodex == widthGemini && widthGemini == widthClaude
        && largerSlot > slot && negativeSlot > slot && clockDoubleWidth == clockRotateWidth
        && batteryWidth - ringWidth == 12
        && [[alignmentView percentStringForValue:8] isEqual:@"8%"]
        && [[alignmentView percentStringForValue:-5] isEqual:@"−5%"];
    BOOL alignmentPassed = indicatorPassed;
    indicatorPassed = indicatorPassed && [[_codexColorMenu itemWithTag:0] state] == NSControlStateValueOn
        && [[_geminiColorMenu itemWithTag:2] state] == NSControlStateValueOn
        && [[_claudeColorMenu itemWithTag:5] state] == NSControlStateValueOn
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
    if (!indicatorPassed) fprintf(stderr, "indicator stages alignment=%d defaults=%d colors=%d\n",
        alignmentPassed, initialColorsPassed, indicatorPassed);
    NSString *geminiScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_GEMINI_SCREENSHOT"];
    if (geminiScreenshot.length) providerPassed = providerPassed && CLBWriteViewPNG(_panel.contentView, geminiScreenshot);
    NSString *splitScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_SPLIT_SCREENSHOT"];
    if (splitScreenshot.length) {
        [_statusContent setFrameSize:NSMakeSize(_statusContent.requiredWidth, NSHeight(_statusContent.frame))];
        providerPassed = providerPassed && CLBWriteViewPNG(_statusContent, splitScreenshot);
    }
    [self selectDualLayout:_dualRotateItem];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderRotate
        && _dualRotateItem.state == NSControlStateValueOn;
    [self toggleVisibleProvider:_showCodexItem];
    providerPassed = providerPassed && _statusContent.providerMode == CLBStatusProviderGemini
        && _showCodexItem.state == NSControlStateValueOff
        && _showGeminiItem.state == NSControlStateValueOn
        && _statusContent.plan.remaining == 51.0
        && [testDefaults integerForKey:CLBStatusProviderModeDefaultsKey] == CLBStatusProviderGemini;
    [self selectGeminiStatusQuota:fiveHourModeSender];
    providerPassed = providerPassed && _geminiStatusQuotaMode == CLBStatusQuotaModeFiveHour
        && _statusQuotaMode == CLBStatusQuotaModeDaily
        && _statusContent.quotaMode == CLBStatusQuotaModeFiveHour
        && [testDefaults integerForKey:CLBGeminiStatusQuotaModeDefaultsKey] == CLBStatusQuotaModeFiveHour;
    [self selectGeminiStatusQuota:dailyModeSender];
    [self toggleVisibleProvider:_showCodexItem];
    [self toggleVisibleProvider:_showGeminiItem];
    providerPassed = providerPassed && _statusContent.plan.remaining == 21.0
        && _showCodexItem.state == NSControlStateValueOn
        && _showGeminiItem.state == NSControlStateValueOff;
    [self toggleVisibleProvider:_showGeminiItem];
    _providerControl.selectedSegment = [self panelSegmentForProviderID:CLBProviderIDGemini];
    [self selectPanelProvider:_providerControl];
    CLBQuotaSnapshot *claudeFixture = CLBQuotaSnapshotFromClaudeUsage(@{
        @"weekly": @{@"used_percent": @30, @"resets_at": @(now + 4 * 86400)},
        @"five_hour": @{@"used_percent": @45, @"resets_at": @(now + 3 * 3600)}
    }, now);
    [self applyProviderSnapshot:claudeFixture error:nil providerID:CLBProviderIDClaude];
    CLBAllocation beforeButtons = _allocation;
    NSInteger buttonDay = _cachedCurrentPeriod - 1;
    NSInteger nextLevel = MIN(3, beforeButtons.dayLevels[buttonDay] + 1);
    [_workdayIncreaseButtons[buttonDay] performClick:nil];
    NSArray<NSString *> *levelNames = @[@"无", @"低", @"中", @"高"];
    BOOL levelButtonPassed = _hasPlanningDraft
        && _allocationDraft.dayLevels[buttonDay] == nextLevel
        && CLBSumDays(_allocationDraft, 7) == 100 - beforeButtons.reserve
        && CLBAllocationsEqual(_allocation, beforeButtons)
        && [_workdayButtons[buttonDay].accessibilityValue isEqual:levelNames[(NSUInteger)nextLevel]];
    while (_allocationDraft.dayLevels[buttonDay] < 3) {
        [self increaseWorkdayLevel:_workdayIncreaseButtons[buttonDay]];
        levelButtonPassed = levelButtonPassed
            && [_workdayButtons[buttonDay].accessibilityValue
                isEqual:levelNames[(NSUInteger)_allocationDraft.dayLevels[buttonDay]]];
    }
    levelButtonPassed = levelButtonPassed && _allocationDraft.dayLevels[buttonDay] == 3
        && !_workdayIncreaseButtons[buttonDay].enabled;
    while (_allocationDraft.dayLevels[buttonDay] > 0) {
        [self decreaseWorkdayLevel:_workdayDecreaseButtons[buttonDay]];
        levelButtonPassed = levelButtonPassed
            && [_workdayButtons[buttonDay].accessibilityValue
                isEqual:levelNames[(NSUInteger)_allocationDraft.dayLevels[buttonDay]]];
    }
    levelButtonPassed = levelButtonPassed && _allocationDraft.dayLevels[buttonDay] == 0
        && !_workdayDecreaseButtons[buttonDay].enabled
        && CLBSumDays(_allocationDraft, 7) == 100 - beforeButtons.reserve;
    CLBAllocation beforeSingleDayBoundary = _allocationDraft;
    NSUInteger beforeSingleDayMask = _workdayDraftMask;
    NSInteger beforeSingleDayReserve = _reserveDraft;
    _allocationDraft = CLBDefaultAllocationForMask(1, 0, 1);
    _allocationDraft.dayLevels[0] = 1;
    _workdayDraftMask = 1;
    _reserveDraft = 0;
    [self updatePlanControls];
    levelButtonPassed = levelButtonPassed && !_workdayDecreaseButtons[0].enabled
        && [_workdayButtons[0].accessibilityIdentifier isEqual:@"Huazhou.workday.1"]
        && [_workdayButtons[0].accessibilityLabel containsString:@"低档"];
    [_clearWorkdaysButton performClick:nil];
    levelButtonPassed = levelButtonPassed && _hasPlanningDraft
        && _workdayDraftMask == 0
        && CLBSumDays(_allocationDraft, 7) == 0.0
        && _cancelPlanningButton.enabled
        && !_confirmPlanningButton.enabled
        && !_clearWorkdaysButton.enabled;
    [self increaseWorkdayLevel:_workdayIncreaseButtons[0]];
    levelButtonPassed = levelButtonPassed && _workdayDraftMask == 1
        && _allocationDraft.dayLevels[0] == 1
        && _confirmPlanningButton.enabled
        && _clearWorkdaysButton.enabled;
    [_midLevelWorkdaysButton performClick:nil];
    levelButtonPassed = levelButtonPassed && _workdayDraftMask == CLBAllWorkdaysMask
        && _allocationDraft.dayLevels[0] == 2 && _allocationDraft.dayLevels[6] == 2
        && !_midLevelWorkdaysButton.enabled;
    CLBProviderContext *reuseSourceContext = [self.providerRegistry contextForID:CLBProviderIDCodex];
    [reuseSourceContext initializePlanningIfNeeded];
    CLBAllocation savedCodexAlloc = reuseSourceContext.statePtr->allocation;
    CLBAllocation customSource = CLBDefaultAllocationForMask(5, 25, 31);
    customSource.dayLevels[0] = 3;
    reuseSourceContext.statePtr->allocation = customSource;
    [self applyReusedWorkdaysFromProviderID:CLBProviderIDCodex];
    levelButtonPassed = levelButtonPassed && _workdayDraftMask == 31
        && _reserveDraft == 25
        && _allocationDraft.dayLevels[0] == 3
        && _midLevelWorkdaysButton.enabled;
    reuseSourceContext.statePtr->allocation = savedCodexAlloc;
    _allocationDraft = beforeSingleDayBoundary;
    _workdayDraftMask = beforeSingleDayMask;
    _reserveDraft = beforeSingleDayReserve;
    [self updatePlanControls];
    for (NSInteger index = 0; index < 7; index++) {
        if (index != buttonDay)
            levelButtonPassed = levelButtonPassed
                && _allocationDraft.dayLevels[index] == beforeButtons.dayLevels[index];
    }
    [self cancelPlanningDraft:nil];
    [_workdayDecreaseButtons[(NSUInteger)buttonDay] performClick:nil];
    [_workdayDecreaseButtons[(NSUInteger)buttonDay] performClick:nil];
    BOOL buttonsPassed = levelButtonPassed && _hasPlanningDraft
        && _allocationDraft.dayLevels[buttonDay] == 0 && _allocationDraft.dayQuotas[buttonDay] == 0
        && CLBAllocationsEqual(_allocation, beforeButtons);
    [_cancelPlanningButton performClick:nil];
    buttonsPassed = buttonsPassed && !_hasPlanningDraft && CLBAllocationsEqual(_allocation, beforeButtons);
    [self beginPlanningDraftIfNeeded];
    _allocationDraft = CLBSetDayLevelInAllocation(_allocationDraft, buttonDay, nextLevel);
    [self updatePlanControls];
    CLBAllocation customDraft = _allocationDraft;
    [_confirmPlanningButton performClick:nil];
    BOOL reset = NO;
    CLBPlanState loadedButtons = CLBLoadPlanStateForCycle(self.planPreferences, _cachedCycleIdentity,
        _segmentCount, _reservePreference, _workdayMask, &reset);
    buttonsPassed = buttonsPassed && !_hasPlanningDraft && !reset
        && CLBAllocationsEqual(loadedButtons.active, customDraft);
    [self beginPlanningDraftIfNeeded];
    _allocationDraft = CLBEvenlyDistributeAllocation(_allocationDraft);
    [self updatePlanControls];
    CLBAllocation evenDraft = _allocationDraft;
    buttonsPassed = buttonsPassed && _hasPlanningDraft && CLBAllocationsEqual(_allocationDraft, evenDraft);
    [_confirmPlanningButton performClick:nil];
    loadedButtons = CLBLoadPlanStateForCycle(self.planPreferences, _cachedCycleIdentity,
        _segmentCount, _reservePreference, _workdayMask, &reset);
    buttonsPassed = buttonsPassed && !_hasPlanningDraft && !reset
        && CLBAllocationsEqual(loadedButtons.active, _allocation);
    fprintf(buttonsPassed ? stdout : stderr, "planning buttons self-test: %s\n",
            buttonsPassed ? "PASS" : "FAIL");
    fflush(stdout);
    CLBTestStatusItem *testStatusItem = [CLBTestStatusItem new];
    testStatusItem.button = [[NSButton alloc] initWithFrame:NSMakeRect(0, 0, _statusContent.requiredWidth, 24)];
    testStatusItem.button.title = @"";
    testStatusItem.length = _statusContent.requiredWidth;
    _statusItem = (NSStatusItem *)(id)testStatusItem;
    _statusContent.frame = testStatusItem.button.bounds;
    _statusContent.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [testStatusItem.button addSubview:_statusContent];
    [self updateProviderStatus];
    _visibleProviderMask = CLBVisibleProviderCodex;
    [testDefaults setInteger:_visibleProviderMask forKey:CLBVisibleProvidersMaskDefaultsKey];
    [self updateProviderMenu];
    [NSApp sendAction:_showGeminiItem.action to:_showGeminiItem.target from:_showGeminiItem];
    [NSApp sendAction:_showClaudeItem.action to:_showClaudeItem.target from:_showClaudeItem];
    [NSApp sendAction:_dualSplitItem.action to:_dualSplitItem.target from:_dualSplitItem];
    if (![testDefaults boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]) {
        [NSApp sendAction:_trackThirdPartyItem.action to:_trackThirdPartyItem.target from:_trackThirdPartyItem];
    }
    _visibleProviderMask = CLBAllVisibleProviders;
    [testDefaults setInteger:_visibleProviderMask forKey:CLBVisibleProvidersMaskDefaultsKey];
    [self applyVisibleProviderSelection];
    [self selectStatusQuota:fiveHourModeSender];
    [self selectGeminiStatusQuota:fiveHourModeSender];
    [self selectClaudeStatusQuota:fiveHourModeSender];
    BOOL threeSlotPassed = _statusContent.visibleProviderMask == CLBAllVisibleProviders
        && CLBLoadVisibleProvidersMask(testDefaults) == CLBAllVisibleProviders
        && _statusContent.providerMode == CLBStatusProviderSplitRing
        && _showCodexItem.state == NSControlStateValueOn && _showGeminiItem.state == NSControlStateValueOn
        && _showClaudeItem.state == NSControlStateValueOn && _trackThirdPartyItem.state == NSControlStateValueOn
        && _statusContent.claudeWeeklyFill == 70 && _statusContent.claudeSecondaryFill == 100
        && _statusContent.claudeFiveHourFill == 55
        && [_statusContent.claudeWeeklyText isEqual:@"70%"] && [_statusContent.claudeFiveHourText isEqual:@"55%"]
        && _statusContent.claudeHasFiveHour && _statusContent.claudeFiveHourReset == claudeFixture.fiveHourResetAt
        && _statusContent.geminiThirdPartyWeeklyFill == 27 && _statusContent.geminiThirdPartySecondaryFill == 68
        && _statusContent.geminiThirdPartyFiveHourFill == 38
        && [_statusItem.button.toolTip containsString:@"Claude：周70%"]
        && [_statusItem.button.toolTip containsString:@"Claude (3P)：周27%"];
    if (!threeSlotPassed) fprintf(stderr, "three-slot initial mask=%lu persisted=%lu mode=%ld items=%ld/%ld/%ld/%ld fills=%.0f/%.0f third=%.0f/%.0f tooltip=%s\n",
        (unsigned long)_statusContent.visibleProviderMask,
        (unsigned long)CLBLoadVisibleProvidersMask(testDefaults), (long)_statusContent.providerMode,
        (long)_showCodexItem.state, (long)_showGeminiItem.state,
        (long)_showClaudeItem.state, (long)_trackThirdPartyItem.state,
        _statusContent.claudeWeeklyFill, _statusContent.claudeSecondaryFill,
        _statusContent.geminiThirdPartyWeeklyFill, _statusContent.geminiThirdPartySecondaryFill,
        _statusItem.button.toolTip.UTF8String);
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.showsGemini && _statusContent.plan.remaining == 51;
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.showsClaude && _statusContent.plan.remaining == 70
        && _statusContent.fiveHourRemainingPercent == 55;
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && !_statusContent.showsGemini && !_statusContent.showsClaude
        && !_statusContent.showsClaudeThirdParty;
    NSString *evidenceDir = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_THREE_SLOT_DIR"];
    if (evidenceDir.length) {
        [self selectAgentColor:[_codexColorMenu itemWithTag:0]];
        [self selectAgentColor:[_geminiColorMenu itemWithTag:2]];
        [self selectAgentColor:[_claudeColorMenu itemWithTag:5]];
        [NSApp sendAction:_ringDisplayItem.action to:_ringDisplayItem.target from:_ringDisplayItem];
        BOOL ringWritten = _statusContent.displayMode == CLBStatusDisplayModeRing
            && CLBCaptureStatusView(_statusContent, [evidenceDir stringByAppendingPathComponent:@"three-slot-ring.png"]);
        [NSApp sendAction:_batteryDisplayItem.action to:_batteryDisplayItem.target from:_batteryDisplayItem];
        BOOL batteryWritten = _statusContent.displayMode == CLBStatusDisplayModeBattery
            && CLBCaptureStatusView(_statusContent, [evidenceDir stringByAppendingPathComponent:@"three-slot-battery.png"]);
        threeSlotPassed = threeSlotPassed && ringWritten && batteryWritten;
    }
    [self selectDualLayout:_dualRotateItem];
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.providerMode == CLBStatusProviderRotate
        && _statusContent.showsGemini && _statusContent.plan.remaining == 51;
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.showsClaude && _statusContent.plan.remaining == 70;
    NSString *claudeScreenshot = NSProcessInfo.processInfo.environment[@"HUAZHOU_SELFTEST_CLAUDE_SCREENSHOT"];
    if (claudeScreenshot.length) {
        threeSlotPassed = threeSlotPassed && CLBCaptureStatusView(_statusContent, claudeScreenshot);
    }
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && !_statusContent.showsGemini && !_statusContent.showsClaude
        && !_statusContent.showsClaudeThirdParty;
    [self toggleVisibleProvider:_showGeminiItem];
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.showsClaude
        && ![_statusItem.button.toolTip containsString:@"Gemini"];
    [self toggleVisibleProvider:_showGeminiItem];
    [self toggleVisibleProvider:_showCodexItem];
    [self advanceStatusTextProvider];
    threeSlotPassed = threeSlotPassed && _statusContent.showsGemini;
    [self toggleVisibleProvider:_showGeminiItem];
    if (_visibleProviderMask & CLBVisibleProviderClaudeThirdParty) {
        [self toggleVisibleProvider:_showClaudeThirdPartyItem];
    }
    threeSlotPassed = threeSlotPassed && _statusContent.visibleProviderMask == CLBVisibleProviderClaude
        && _statusContent.providerMode == CLBStatusProviderClaude && !_showClaudeItem.enabled
        && !_dualSplitItem.enabled && !_dualRotateItem.enabled;
    [self toggleThirdParty:nil];
    [self selectClaudeStatusQuota:dailyModeSender];
    [self selectGeminiStatusQuota:dailyModeSender];
    [self selectStatusQuota:dailyModeSender];
    fprintf(threeSlotPassed ? stdout : stderr, "three-slot status self-test: %s\n", threeSlotPassed ? "PASS" : "FAIL");
    if (!threeSlotPassed) fprintf(stderr, "three-slot detail mode=%ld mask=%lu claude=%.0f/%.0f text=%s/%s tooltip=%s\n",
        (long)_statusContent.providerMode, (unsigned long)_statusContent.visibleProviderMask,
        _statusContent.claudeWeeklyFill, _statusContent.claudeSecondaryFill,
        _statusContent.claudeWeeklyText.UTF8String, _statusContent.claudeSecondaryText.UTF8String,
        _statusItem.button.toolTip.UTF8String);
    NSInteger claudeControlSegment = [self panelSegmentForProviderID:CLBProviderIDClaude];
    BOOL claudeSelected = CLBStatusProviderCodex == 0 && CLBStatusProviderRotate == 1
        && CLBStatusProviderSplitRing == 2 && CLBStatusProviderGemini == 3 && CLBStatusProviderClaude == 4
        && CLBProviderModeIsSingle(CLBStatusProviderClaude)
        && _statusContent.providerMode == CLBStatusProviderClaude && _statusContent.showsClaude
        && !_statusContent.showsGemini && _statusContent.hasQuota
        && _statusContent.plan.remaining == 70 && _statusContent.hasFiveHourQuota
        && _statusContent.fiveHourRemainingPercent == 55
        && _statusContent.fiveHourResetAt == claudeFixture.fiveHourResetAt
        && _statusContent.quotaMode == CLBStatusQuotaModeDaily
        && [testDefaults integerForKey:CLBStatusProviderModeDefaultsKey] == CLBStatusProviderClaude
        && _showClaudeItem.state == NSControlStateValueOn
        && _showCodexItem.state == NSControlStateValueOff && _showGeminiItem.state == NSControlStateValueOff
        && [_statusItem.button.toolTip hasPrefix:@"Claude：周70%，日"]
        && [_statusItem.button.accessibilityLabel isEqual:_statusItem.button.toolTip]
        && claudeControlSegment != NSNotFound && _providerControl.segmentCount == 1
        && _providerControl.selectedSegment == claudeControlSegment
        && [[_providerControl labelForSegment:claudeControlSegment] isEqual:@"Claude"]
        && [_weeklyValue.stringValue isEqual:@"70%"]
        && _thirdPartyQuotaValue.hidden;
    [self selectClaudeStatusQuota:fiveHourModeSender];
    CGFloat claudeBatteryWidth = _statusContent.requiredWidth;
    BOOL claudeBatteryPassed = _statusContent.quotaMode == CLBStatusQuotaModeFiveHour
        && [[_statusContent percentStringForValue:5] isEqual:@"5%"]
        && CLBStatusHasClaudeTint(_statusContent);
    [self selectStatusDisplayMode:_ringDisplayItem];
    BOOL claudeRingPassed = claudeBatteryWidth - _statusContent.requiredWidth == 12
        && CLBStatusHasClaudeTint(_statusContent);
    [self toggleMonochrome:nil];
    BOOL claudeMonochromePassed = !CLBStatusHasClaudeTint(_statusContent);
    [self toggleMonochrome:nil];
    _reserveSlider.doubleValue = 35;
    [self changeReserveDraft:_reserveSlider];
    [self confirmPlanningDraft:nil];
    BOOL claudePlanningPassed = _reservePreference == 35
        && [testDefaults integerForKey:CLBReservePercentDefaultsKey] == codexReserveStored;
    [self toggleVisibleProvider:_showCodexItem];
    [self toggleVisibleProvider:_showGeminiItem];
    [self toggleThirdParty:nil];
    _providerControl.selectedSegment = [self panelSegmentForProviderID:CLBProviderIDGemini];
    [self selectPanelProvider:_providerControl];
    BOOL claudePanelPassed = [_weeklyValue.stringValue isEqual:@"51%"]
        && !_thirdPartyQuotaValue.hidden && [_thirdPartyQuotaValue.stringValue containsString:@"27%"]
        && _statusContent.plan.remaining == 70;
    _providerControl.selectedSegment = [self panelSegmentForProviderID:CLBProviderIDClaude];
    [self selectPanelProvider:_providerControl];
    claudePanelPassed = claudePanelPassed && [_weeklyValue.stringValue isEqual:@"70%"]
        && _reservePreference == 35 && _thirdPartyQuotaValue.hidden;
    [self toggleVisibleProvider:_showCodexItem];
    [self toggleVisibleProvider:_showGeminiItem];
    BOOL claudePassed = claudeSelected && claudeBatteryPassed && claudeRingPassed
        && claudeMonochromePassed && claudePlanningPassed && claudePanelPassed;
    if (!claudePassed) fprintf(stderr, "claude detail selected=%d battery=%d ring=%d mono=%d planning=%d panel=%d mode=%ld fill=%.0f text=%s tooltip=%s\n",
        claudeSelected, claudeBatteryPassed, claudeRingPassed, claudeMonochromePassed,
        claudePlanningPassed, claudePanelPassed, (long)_statusContent.quotaMode,
        _statusContent.claudeWeeklyFill, _statusContent.claudeWeeklyText.UTF8String,
        _statusItem.button.toolTip.UTF8String);
    NSInteger savedCodexColor = [testDefaults integerForKey:CLBCodexColorDefaultsKey];
    NSMenuItem *savedColorItem = [_codexColorMenu itemWithTag:savedCodexColor]
        ?: [_codexColorMenu itemWithTag:0];
    _settingsMenuOpen = YES;
    [self selectAgentColor:savedColorItem];

    [self syncSettingsPopover];
    NSView *settingsContentView = _settingsPopover.contentViewController.view;
    NSArray<NSString *> *settingsSectionTitles = @[@"显示模型", @"状态栏窗口", @"外观与配色"];
    NSInteger settingsSectionCount = 0;
    NSInteger settingsSeparatorCount = 0;
    BOOL settingsGeometryPassed = settingsContentView != nil;
    if (settingsContentView) {
        for (NSView *view in settingsContentView.subviews) {
            if (!view.hidden) {
                settingsGeometryPassed = settingsGeometryPassed
                    && NSContainsRect(settingsContentView.bounds, view.frame);
            }
            if ([view isKindOfClass:NSTextField.class]) {
                NSTextField *label = (NSTextField *)view;
                if ([settingsSectionTitles containsObject:label.stringValue]
                    && fabs(label.font.pointSize - 11.0) < 0.001
                    && [label.textColor isEqual:NSColor.secondaryLabelColor]) {
                    settingsSectionCount += 1;
                }
            }
            if ([view isKindOfClass:NSBox.class] && ((NSBox *)view).boxType == NSBoxSeparator) {
                settingsSeparatorCount += 1;
            }
        }
    }
    NSArray<NSArray<NSButton *> *> *settingsColorRows = @[
        _popoverCodexColorButtons ?: @[], _popoverGeminiColorButtons ?: @[],
        _popoverClaudeColorButtons ?: @[],
    ];
    for (NSArray<NSButton *> *dots in settingsColorRows) {
        for (NSInteger index = 1; index < (NSInteger)dots.count; index++) {
            settingsGeometryPassed = settingsGeometryPassed
                && NSMaxX(dots[(NSUInteger)index - 1].frame) <= NSMinX(dots[(NSUInteger)index].frame);
        }
    }
    NSInteger (^selectedDotTag)(NSArray<NSButton *> *) = ^NSInteger(NSArray<NSButton *> *dots) {
        for (NSButton *dot in dots) {
            if (dot.state == NSControlStateValueOn) return dot.tag;
        }
        return -1;
    };
    BOOL settingsPopoverStructurePassed = _settingsPopover != nil
        && _settingsPopover.behavior == NSPopoverBehaviorTransient
        && _settingsPopover.delegate == (id)self
        && settingsContentView != nil
        && NSEqualSizes(settingsContentView.frame.size, NSMakeSize(256.0, 434.0))
        && settingsSectionCount == 3
        && settingsSeparatorCount == 3
        && settingsGeometryPassed
        && _popoverCodexCheckbox != nil && _popoverGeminiCheckbox != nil
        && _popoverClaudeCheckbox != nil && _popoverTrackThirdPartyCheckbox != nil
        && _popoverLayoutControl != nil && _popoverRotateIntervalPopUp != nil
        && _popoverStatusWindowCheckboxes.count == 3
        && _popoverStyleControl != nil && _popoverColorModeControl != nil
        && _popoverLanguageControl != nil
        && _popoverCodexColorButtons.count == 8
        && _popoverGeminiColorButtons.count == 8
        && _popoverClaudeColorButtons.count == 8;
    BOOL settingsPopoverStatePassed = _popoverCodexCheckbox.state == NSControlStateValueOff
        && _popoverGeminiCheckbox.state == NSControlStateValueOff
        && _popoverClaudeCheckbox.state == NSControlStateValueOn
        && !_popoverClaudeCheckbox.enabled
        && _popoverCodexCheckbox.enabled && _popoverGeminiCheckbox.enabled
        && !_popoverLayoutControl.enabled
        && _popoverLayoutControl.selectedSegment == 0
        && _popoverRotateIntervalPopUp.selectedItem.tag == 5
        && _statusWindowsMask == (CLBStatusWindowsDay | CLBStatusWindowsFiveHour)
        && _popoverStatusWindowCheckboxes[0].state == NSControlStateValueOn
        && _popoverStatusWindowCheckboxes[1].state == NSControlStateValueOn
        && _popoverStatusWindowCheckboxes[2].state == NSControlStateValueOff
        && _popoverStyleControl.selectedSegment == 1
        && _popoverColorModeControl.selectedSegment == 0
        && _popoverTrackThirdPartyCheckbox.state == NSControlStateValueOn
        && selectedDotTag(_popoverCodexColorButtons) == savedCodexColor
        && selectedDotTag(_popoverGeminiColorButtons) == [self agentColorForProvider:1]
        && selectedDotTag(_popoverClaudeColorButtons) == [self agentColorForProvider:2];
    if (!settingsPopoverStatePassed) fprintf(stderr,
        "popover state boxes=%ld/%ld/%ld enabled=%d/%d/%d layout=%d/%ld interval=%ld windows=%lu style=%ld colorMode=%ld track=%ld dots=%ld/%ld/%ld saved=%ld\n",
        (long)_popoverCodexCheckbox.state, (long)_popoverGeminiCheckbox.state,
        (long)_popoverClaudeCheckbox.state, _popoverCodexCheckbox.enabled,
        _popoverGeminiCheckbox.enabled, _popoverClaudeCheckbox.enabled,
        _popoverLayoutControl.enabled, (long)_popoverLayoutControl.selectedSegment,
        (long)_popoverRotateIntervalPopUp.selectedItem.tag,
        (unsigned long)_statusWindowsMask,
        (long)_popoverStyleControl.selectedSegment,
        (long)_popoverColorModeControl.selectedSegment,
        (long)_popoverTrackThirdPartyCheckbox.state,
        (long)selectedDotTag(_popoverCodexColorButtons),
        (long)selectedDotTag(_popoverGeminiColorButtons),
        (long)selectedDotTag(_popoverClaudeColorButtons), (long)savedCodexColor);

    _settingsMenuOpen = YES;
    _popoverCodexCheckbox.state = NSControlStateValueOn;
    [self toggleVisibleProvider:_popoverCodexCheckbox];
    BOOL settingsPopoverModelPassed =
        _visibleProviderMask == (CLBVisibleProviderCodex | CLBVisibleProviderClaude)
        && [testDefaults integerForKey:CLBVisibleProvidersMaskDefaultsKey] == (NSInteger)_visibleProviderMask
        && _showCodexItem.state == NSControlStateValueOn
        && _showClaudeItem.state == NSControlStateValueOn
        && _popoverCodexCheckbox.state == NSControlStateValueOn
        && _popoverClaudeCheckbox.state == NSControlStateValueOn
        && _popoverCodexCheckbox.enabled && _popoverClaudeCheckbox.enabled
        && _popoverLayoutControl.enabled
        && _settingsMenuOpen;
    _popoverCodexCheckbox.state = NSControlStateValueOff;
    [self toggleVisibleProvider:_popoverCodexCheckbox];
    settingsPopoverModelPassed = settingsPopoverModelPassed
        && _visibleProviderMask == CLBVisibleProviderClaude
        && [testDefaults integerForKey:CLBVisibleProvidersMaskDefaultsKey] == CLBVisibleProviderClaude
        && _showCodexItem.state == NSControlStateValueOff
        && _popoverCodexCheckbox.state == NSControlStateValueOff
        && !_popoverClaudeCheckbox.enabled
        && !_popoverLayoutControl.enabled
        && _settingsMenuOpen;

    _settingsMenuOpen = YES;
    [_popoverRotateIntervalPopUp selectItemWithTag:15];
    [self selectRotateInterval:_popoverRotateIntervalPopUp];
    NSMenuItem *fifteenSecondItem = [_rotateIntervalItem.submenu itemWithTag:15];
    BOOL settingsPopoverRotatePassed = fabs(_providerRotateInterval - 15.0) < 0.001
        && [testDefaults integerForKey:CLBRotateIntervalSecondsDefaultsKey] == 15
        && [_rotateIntervalItem.title isEqual:@"轮换间隔（15 秒）"]
        && [_dualRotateItem.title isEqual:@"多模型：定时轮转（每 15 秒）"]
        && fifteenSecondItem.state == NSControlStateValueOn
        && _popoverRotateIntervalPopUp.selectedItem.tag == 15
        && _providerTimer != nil
        && fabs(_providerTimer.timeInterval - 15.0) < 0.001
        && _settingsMenuOpen;

    _settingsMenuOpen = YES;
    _popoverStyleControl.selectedSegment = 0;
    [self selectStatusDisplayMode:_popoverStyleControl];
    BOOL settingsPopoverStylePassed = _statusDisplayMode == CLBStatusDisplayModeBattery
        && _batteryDisplayItem.state == NSControlStateValueOn
        && _ringDisplayItem.state == NSControlStateValueOff
        && _popoverStyleControl.selectedSegment == 0
        && _settingsMenuOpen;

    _settingsMenuOpen = YES;
    _popoverColorModeControl.selectedSegment = 1;
    [self selectMonochromeMode:_popoverColorModeControl];
    BOOL settingsPopoverColorModePassed = [testDefaults boolForKey:CLBStatusMonochromeDefaultsKey]
        && _monochromeItem.state == NSControlStateValueOn
        && _colorModeItem.state == NSControlStateValueOff
        && _popoverColorModeControl.selectedSegment == 1
        && _settingsMenuOpen;

    NSInteger currentClaudeColor = [self agentColorForProvider:2];
    NSButton *nextClaudeDot = nil;
    for (NSButton *button in _popoverClaudeColorButtons) {
        if (button.tag != currentClaudeColor) {
            nextClaudeDot = button;
            break;
        }
    }
    _settingsMenuOpen = YES;
    nextClaudeDot.state = NSControlStateValueOn;
    [self selectPopoverAgentColor:nextClaudeDot];
    BOOL settingsPopoverColorPassed = nextClaudeDot != nil
        && [testDefaults integerForKey:CLBClaudeColorDefaultsKey] == nextClaudeDot.tag
        && ![testDefaults boolForKey:CLBStatusMonochromeDefaultsKey]
        && _monochromeItem.state == NSControlStateValueOff
        && _colorModeItem.state == NSControlStateValueOn
        && _popoverColorModeControl.selectedSegment == 0
        && nextClaudeDot.state == NSControlStateValueOn
        && [[_claudeColorMenu itemWithTag:nextClaudeDot.tag] state] == NSControlStateValueOn
        && _settingsMenuOpen;
    for (NSButton *button in _popoverClaudeColorButtons) {
        if (button != nextClaudeDot) {
            settingsPopoverColorPassed = settingsPopoverColorPassed
                && button.state == NSControlStateValueOff;
        }
    }

    _settingsMenuOpen = YES;
    NSNotification *settingsPopoverClose = [NSNotification notificationWithName:NSPopoverDidCloseNotification
                                                                        object:_settingsPopover];
    [self popoverDidClose:settingsPopoverClose];
    BOOL settingsPopoverClosePassed = !_settingsMenuOpen;

    _todayHelpButton.accessibilityExpanded = YES;
    NSPopover *helpPopoverProbe = [NSPopover new];
    _helpPopover = helpPopoverProbe;
    _settingsMenuOpen = YES;
    NSNotification *helpPopoverClose = [NSNotification notificationWithName:NSPopoverDidCloseNotification
                                                                     object:helpPopoverProbe];
    [self popoverDidClose:helpPopoverClose];
    BOOL helpPopoverClosePassed = !_todayHelpButton.accessibilityExpanded && _settingsMenuOpen;
    _helpPopover = nil;

    _visibleProviderMask = CLBAllVisibleProviders;
    [testDefaults setInteger:_visibleProviderMask forKey:CLBVisibleProvidersMaskDefaultsKey];
    [self switchToProviderID:CLBProviderIDClaude];
    [self syncProviderControl];
    BOOL providerVisibilityPassed = _providerControl.segmentCount == 3
        && [self panelSegmentForProviderID:CLBProviderIDClaude] == 2
        && [[_providerControl labelForSegment:2] isEqual:@"Claude"];
    [self toggleVisibleProvider:_showClaudeItem];
    providerVisibilityPassed = providerVisibilityPassed
        && !(_visibleProviderMask & CLBVisibleProviderClaude)
        && _providerControl.segmentCount == 2
        && [self panelSegmentForProviderID:CLBProviderIDClaude] == NSNotFound
        && [[_providerControl labelForSegment:0] isEqual:@"Codex"]
        && [[_providerControl labelForSegment:1] isEqual:@"Gemini"]
        && [_contextProviderID isEqualToString:CLBProviderIDCodex]
        && _providerControl.selectedSegment == 0
        && fabs(NSMidX(_providerControl.frame) - CLBPanelWidth / 2.0) <= 1.0
        && NSMaxX(_providerControl.frame) <= NSMinX(_refreshButton.frame) - 8.0;
    if (![testDefaults boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]) {
        [self toggleThirdParty:nil];
    }
    _geminiThirdPartySnapshot = CLBThirdPartyFixture();
    _providerControl.selectedSegment = [self panelSegmentForProviderID:CLBProviderIDGemini];
    [self selectPanelProvider:_providerControl];
    providerVisibilityPassed = providerVisibilityPassed
        && !(_visibleProviderMask & CLBVisibleProviderClaude)
        && [_contextProviderID isEqualToString:CLBProviderIDGemini]
        && !_thirdPartyQuotaValue.hidden
        && [_thirdPartyQuotaValue.stringValue containsString:@"27%"]
        && [_thirdPartyQuotaValue.stringValue containsString:@"38%"]
        && ![_thirdPartyQuotaValue.stringValue containsString:@"倒计时"]
        && NSMinY(_thirdPartyQuotaValue.frame) >= 127.0
        && NSMaxY(_thirdPartyQuotaValue.frame) + 1 <= NSMinY(_workdayCalendar.frame)
        && NSMaxY(_workdayCalendar.frame) + 8 <= NSMinY(_chartView.frame);
    NSString *noClaudeScreenshot = NSProcessInfo.processInfo.environment[
        @"HUAZHOU_SELFTEST_NO_CLAUDE_SCREENSHOT"
    ];
    if (noClaudeScreenshot.length) {
        providerVisibilityPassed = providerVisibilityPassed
            && CLBWriteViewPNG(_panel.contentView, noClaudeScreenshot);
    }
    [self toggleVisibleProvider:_showClaudeItem];
    providerVisibilityPassed = providerVisibilityPassed
        && (_visibleProviderMask & CLBVisibleProviderClaude)
        && _providerControl.segmentCount == 3
        && [self panelSegmentForProviderID:CLBProviderIDClaude] == 2
        && [[_providerControl labelForSegment:2] isEqual:@"Claude"]
        && [_contextProviderID isEqualToString:CLBProviderIDGemini]
        && !_thirdPartyQuotaValue.hidden;
    NSString *restoredClaudeScreenshot = NSProcessInfo.processInfo.environment[
        @"HUAZHOU_SELFTEST_CLAUDE_RESTORED_SCREENSHOT"
    ];
    if (restoredClaudeScreenshot.length) {
        providerVisibilityPassed = providerVisibilityPassed
            && CLBWriteViewPNG(_panel.contentView, restoredClaudeScreenshot);
    }
    [self toggleVisibleProvider:_showCodexItem];
    [self toggleVisibleProvider:_showGeminiItem];
    providerVisibilityPassed = providerVisibilityPassed
        && _visibleProviderMask == CLBVisibleProviderClaude
        && _providerControl.segmentCount == 1
        && [[_providerControl labelForSegment:0] isEqual:@"Claude"]
        && [_contextProviderID isEqualToString:CLBProviderIDClaude];
    fprintf(providerVisibilityPassed ? stdout : stderr,
            "provider visibility self-test: %s (segments=%ld mask=%lu context=%s)\n",
            providerVisibilityPassed ? "PASS" : "FAIL",
            (long)_providerControl.segmentCount,
            (unsigned long)_visibleProviderMask,
            _contextProviderID.UTF8String ?: "nil");
    fflush(stdout);

    _settingsMenuOpen = YES;
    [self closePanel];
    BOOL settingsPanelClosePassed = !_settingsMenuOpen;

    BOOL settingsPopoverPassed = settingsPopoverStructurePassed && settingsPopoverStatePassed
        && settingsPopoverModelPassed && settingsPopoverRotatePassed
        && settingsPopoverStylePassed && settingsPopoverColorModePassed
        && settingsPopoverColorPassed && settingsPopoverClosePassed
        && helpPopoverClosePassed && settingsPanelClosePassed;
    if (!settingsPopoverPassed) fprintf(stderr,
        "settings popover structure=%d state=%d model=%d rotate=%d style=%d colorMode=%d color=%d close=%d help=%d panelClose=%d sections=%ld separators=%ld\n",
        settingsPopoverStructurePassed, settingsPopoverStatePassed, settingsPopoverModelPassed,
        settingsPopoverRotatePassed, settingsPopoverStylePassed, settingsPopoverColorModePassed,
        settingsPopoverColorPassed, settingsPopoverClosePassed, helpPopoverClosePassed,
        settingsPanelClosePassed, (long)settingsSectionCount, (long)settingsSeparatorCount);
    fprintf(settingsPopoverPassed ? stdout : stderr, "settings popover self-test: %s\n",
            settingsPopoverPassed ? "PASS" : "FAIL");
    fflush(stdout);

    _settingsMenuOpen = YES;
    NSMenuItem *tenSecondItem = [_rotateIntervalItem.submenu itemWithTag:10];
    [self selectRotateInterval:tenSecondItem];
    BOOL rotateSettingsMenuStayedOpen = _settingsMenuOpen;
    _settingsMenuOpen = NO;
    BOOL rotateSettingsPassed = rotateSettingsMenuStayedOpen
        && fabs(_providerRotateInterval - 10.0) < 0.001
        && [testDefaults integerForKey:CLBRotateIntervalSecondsDefaultsKey] == 10
        && [_rotateIntervalItem.title isEqual:@"轮换间隔（10 秒）"]
        && [_dualRotateItem.title isEqual:@"多模型：定时轮转（每 10 秒）"]
        && tenSecondItem.state == NSControlStateValueOn
        && [[_rotateIntervalItem.submenu itemWithTag:5] state] == NSControlStateValueOff
        && _popoverRotateIntervalPopUp.selectedItem.tag == 10
        && _providerTimer != nil
        && fabs(_providerTimer.timeInterval - 10.0) < 0.001;
    if (!rotateSettingsPassed) fprintf(stderr,
        "rotate settings stayedOpen=%d interval=%.1f stored=%ld title=%s dual=%s checked=%ld popup=%ld timer=%.1f\n",
        rotateSettingsMenuStayedOpen, _providerRotateInterval,
        (long)[testDefaults integerForKey:CLBRotateIntervalSecondsDefaultsKey],
        _rotateIntervalItem.title.UTF8String, _dualRotateItem.title.UTF8String,
        (long)tenSecondItem.state, (long)_popoverRotateIntervalPopUp.selectedItem.tag,
        _providerTimer.timeInterval);
    [_providerTimer invalidate];
    fprintf((rotateIntervalPassed && rotateSettingsPassed) ? stdout : stderr,
            "rotate interval self-test: %s\n",
            (rotateIntervalPassed && rotateSettingsPassed) ? "PASS" : "FAIL");
    fflush(stdout);
    BOOL passed = providersPassed && buttonGeometry && activeUI && fiveHourHeroPassed
        && languageModesPassed
        && fiveHourEmptyPassed && primaryGeometryPassed && cycleGeometryPassed
        && previewPassed && previewColorsPassed
        && refreshButtonPassed && refreshSuccessPassed && refreshFailurePassed
        && refreshQuietPassed
        && settingsButtonPassed && settingsPopoverPassed
        && rotateIntervalPassed && rotateSettingsPassed
        && cancelKeyboardPassed
        && cancelPassed && nonWorkingPreviewPassed && commitPassed
        && fitPassed && undoUIPassed && statusQuotaModePassed && statusDisplayModePassed && finalDayUI
        && providerPassed && indicatorPassed && claudePassed && buttonsPassed && threeSlotPassed
        && providerVisibilityPassed;
    if (!buttonsPassed) fprintf(stderr, "planning buttons self-test failed\n");
    if (!claudePassed) fprintf(stderr, "Claude self-test mode=%d battery=%d ring=%d monochrome=%d planning=%d panel=%d\n",
        claudeSelected, claudeBatteryPassed, claudeRingPassed, claudeMonochromePassed, claudePlanningPassed, claudePanelPassed);
    if (!indicatorPassed) fprintf(stderr, "status indicator self-test failed\n");
    if (!providerPassed) fprintf(stderr, "dual provider self-test failed\n");
    if (!passed) {
        fprintf(stderr, "ui geometry=%d buttons=%d primaryGeom=%d cycleGeom=%d active=%d hero=%d empty=%d primary=%d refresh=%d success=%d failure=%d quiet=%d settings=%d popover=%d rotate=%d rotateSettings=%d preview=%d colors=%d keyboard=%d cancel=%d nonwork=%d commit=%d fit=%d undo=%d quotaMode=%d displayMode=%d final=%d provider=%d indicator=%d claude=%d planning=%d slots=%d registry=%d panel=%.0f today=%s alloc=%s tier=%s period=%ld reserve=%.0f day7=%.0f five=%s label=%s todayFont=%.1f allocFont=%.1f\n",
                buttonGeometry && primaryGeometryPassed && cycleGeometryPassed, buttonGeometry,
                primaryGeometryPassed, cycleGeometryPassed, activeUI, fiveHourHeroPassed, fiveHourEmptyPassed,
                primaryGeometryPassed, refreshButtonPassed, refreshSuccessPassed,
                refreshFailurePassed, refreshQuietPassed, settingsButtonPassed,
                settingsPopoverPassed,
                rotateIntervalPassed, rotateSettingsPassed,
                previewPassed, previewColorsPassed,
                cancelKeyboardPassed, cancelPassed,
                nonWorkingPreviewPassed, commitPassed, fitPassed, undoUIPassed,
                statusQuotaModePassed, statusDisplayModePassed, finalDayUI, providerPassed,
                indicatorPassed, claudePassed, buttonsPassed, threeSlotPassed, providersPassed,
                NSHeight(_panel.frame),
                _todayValue.stringValue.UTF8String, _allocationValue.stringValue.UTF8String,
                _tierValue.stringValue.UTF8String, (long)_cachedCurrentPeriod,
                _chartView.plan.allocation.reserve, _chartView.plan.allocation.dayQuotas[6],
                _fiveHourValue.stringValue.UTF8String, _fiveHourValue.accessibilityLabel.UTF8String,
                _todayValue.font.pointSize, _allocationValue.font.pointSize);
    }
    [_panel close];
    [testDefaults removePersistentDomainForName:suite];
    return passed;
}

@end

int CLBRunSelfTest(void) {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    CLBAllocation defaults = CLBDefaultAllocation();
    CLBAllocation five = CLBDefaultAllocationForMask(5, 30, 31);
    CLBAllocation fiveZero = CLBDefaultAllocationForMask(5, 0, 31);
    CLBAllocation mask61 = CLBDefaultAllocationForMask(5, 30, 61);
    CLBAllocation adjusted = CLBAdjustDayQuotaInAllocation(five, 1, 7);
    CLBAllocation zeroed = CLBZeroDayInAllocation(adjusted, 1);
    CLBAllocation evened = CLBEvenlyDistributeAllocation(adjusted);
    CLBAllocation single = CLBDefaultAllocationForMask(1, 30, 2);
    CLBAllocation levelBase = CLBDefaultAllocation();
    CLBAllocation levelHigh = CLBSetDayLevelInAllocation(levelBase, 0, 3);
    CLBAllocation levelOff = CLBSetDayLevelInAllocation(levelHigh, 1, 0);
    BOOL levelsPassed = CLBAllocationIsValid(levelHigh) && CLBAllocationIsValid(levelOff)
        && levelHigh.dayLevels[0] == 3 && levelHigh.dayQuotas[0] == 14
        && levelHigh.dayQuotas[1] == 10 && levelHigh.dayLevels[1] == 2
        && levelOff.dayLevels[0] == 3 && levelOff.dayLevels[1] == 0
        && levelOff.dayQuotas[1] == 0 && levelOff.dayLevels[2] == 2
        && CLBSumDays(levelOff, 7) == 70;
    for (NSInteger index = 1; index < 7; index++)
        levelsPassed = levelsPassed && levelHigh.dayLevels[index] == 2;
    for (NSInteger index = 2; index < 7; index++)
        levelsPassed = levelsPassed && levelOff.dayLevels[index] == 2;
    CLBAllocation evenedLevels = CLBEvenlyDistributeAllocation(levelHigh);
    for (NSInteger index = 0; index < 7; index++)
        levelsPassed = levelsPassed && evenedLevels.dayLevels[index] == 2;
    levelsPassed = levelsPassed && CLBAllocationIsValid(evenedLevels)
        && CLBSumDays(evenedLevels, 7) == 70;
    CLBPlanState levelState = {.initial = levelBase, .active = levelHigh};
    NSDictionary *storedLevelState = CLBPlanStateDictionary(levelState);
    CLBPlanState restoredLevelState;
    levelsPassed = levelsPassed
        && CLBPlanStateFromDictionary(storedLevelState, 7, 127, &restoredLevelState)
        && CLBAllocationsEqual(restoredLevelState.active, levelHigh);
    fprintf(levelsPassed ? stdout : stderr, "daily quota levels self-test: %s\n",
            levelsPassed ? "PASS" : "FAIL");
    fflush(stdout);
    BOOL sharedPoolPassed = adjusted.reserve == 30 && adjusted.dayQuotas[1] == 7
        && adjusted.dayQuotas[0] == 16 && adjusted.dayQuotas[2] == 16
        && adjusted.dayQuotas[3] == 16 && adjusted.dayQuotas[4] == 15
        && CLBSumDays(adjusted, 7) == 70 && CLBAllocationIsValid(adjusted)
        && zeroed.dayQuotas[1] == 0 && zeroed.reserve == 30
        && CLBSumDays(zeroed, 7) == 70 && CLBAllocationIsValid(zeroed)
        && CLBAllocationsEqual(evened, five)
        && CLBAllocationsEqual(CLBZeroDayInAllocation(single, 1), single)
        && CLBAllocationsEqual(CLBAdjustDayQuotaInAllocation(single, 1, 0), single);
    fprintf(sharedPoolPassed ? stdout : stderr, "shared pool self-test: %s\n",
            sharedPoolPassed ? "PASS" : "FAIL");
    fflush(stdout);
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
        && migrated.initial.dayLevels[0] == 2 && migrated.initial.dayLevels[4] == 2
        && migrated.initial.dayLevels[5] == 0
        && CLBAllocationIsValid(CLBSetDayLevelInAllocation(migrated.active, 2, 3))
        && CLBSetDayLevelInAllocation(migrated.active, 2, 3).dayLevels[0] == 2
        && CLBSetDayLevelInAllocation(migrated.active, 2, 3).dayQuotas[0] > 0
        && CLBSumDays(CLBSetDayLevelInAllocation(migrated.active, 2, 3), 7) == 70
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

    BOOL passed = sharedPoolPassed && levelsPassed && defaultsPassed && periodsPassed && refreshOrderingPassed && localTodayPassed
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

static CLBBatteryStatusView *CLBShotStatus(BOOL mono, BOOL gemini, BOOL split, BOOL clock) {
    CLBBatteryStatusView *view = [[CLBBatteryStatusView alloc] initWithFrame:NSMakeRect(0, 0, 200, 24)];
    view.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    view.hasQuota = YES;
    view.plan = CLBMakePlan(35.0, 3, CLBDefaultAllocation());
    view.segmentCount = 7;
    view.providerMode = split ? CLBStatusProviderSplitRing : (clock ? CLBStatusProviderCodex : CLBStatusProviderRotate);
    view.visibleProviderMask = CLBVisibleProviderCodex | CLBVisibleProviderGemini;
    view.showsGemini = gemini;
    view.monochrome = mono;
    view.codexColor = mono ? NSColor.whiteColor : NSColor.systemTealColor;
    view.geminiColor = mono ? NSColor.whiteColor : NSColor.systemBlueColor;
    view.codexWeeklyFill = 65; view.geminiWeeklyFill = 42;
    view.codexSecondaryFill = 72; view.geminiSecondaryFill = 56;
    view.codexWeeklyText = @"65%"; view.geminiWeeklyText = @"42%";
    view.codexSecondaryText = @"72%"; view.geminiSecondaryText = @"56%";
    view.hasFiveHourQuota = YES;
    view.fiveHourRemainingPercent = 65;
    view.countdownNow = 1786000000;
    view.fiveHourResetAt = view.countdownNow + 7200;
    view.codexHasFiveHour = YES; view.geminiHasFiveHour = YES;
    view.codexFiveHourReset = view.fiveHourResetAt;
    view.geminiFiveHourReset = view.fiveHourResetAt + 1200;
    if (clock) view.quotaMode = CLBStatusQuotaModeFiveHour;
    view.frame = NSMakeRect(0, 0, view.requiredWidth, 24);
    return view;
}

static BOOL CLBWriteRetinaShotPNG(NSView *view, NSString *path) {
    NSRect bounds = view.bounds;
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL pixelsWide:(NSInteger)ceil(NSWidth(bounds) * 2)
        pixelsHigh:(NSInteger)ceil(NSHeight(bounds) * 2) bitsPerSample:8 samplesPerPixel:4
        hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    bitmap.size = bounds.size;
    [view displayIfNeeded];
    [view cacheDisplayInRect:bounds toBitmapImageRep:bitmap];
    NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES];
}

static BOOL CLBWriteStatusShot(NSString *path, BOOL mono, BOOL split, BOOL clock) {
    CLBBatteryStatusView *first = CLBShotStatus(mono, NO, split, clock);
    CLBBatteryStatusView *second = (!split && !clock) ? CLBShotStatus(mono, YES, NO, NO) : nil;
    CGFloat width = NSWidth(first.frame) + (second ? NSWidth(second.frame) + 16 : 0) + 24;
    CLBShotBackground *background = [[CLBShotBackground alloc] initWithFrame:NSMakeRect(0, 0, width, 40)];
    background.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    first.frameOrigin = NSMakePoint(12, 8);
    [background addSubview:first];
    if (second) {
        second.frameOrigin = NSMakePoint(12 + NSWidth(first.frame) + 16, 8);
        [background addSubview:second];
    }
    return CLBWriteRetinaShotPNG(background, path);
}

static BOOL CLBWriteThirdPartyShot(NSString *path, BOOL ring) {
    CLBBatteryStatusView *view = CLBShotStatus(NO, NO, YES, NO);
    view.trackGeminiThirdParty = YES; view.claudeColor = CLBAgentColor(5);
    view.geminiThirdPartyWeeklyFill = 72; view.geminiThirdPartySecondaryFill = 38;
    view.displayMode = ring ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery;
    CLBShotBackground *background = [[CLBShotBackground alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(view.frame) + 24, 40)];
    background.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    view.frameOrigin = NSMakePoint(12, 8); [background addSubview:view];
    return CLBWriteRetinaShotPNG(background, path);
}

int CLBRenderRefactorShots(NSString *outputDir) {
    NSString *home = NSProcessInfo.processInfo.environment[@"CFFIXED_USER_HOME"];
    NSString *resolvedHome = home.stringByResolvingSymlinksInPath;
    NSString *temporaryRoot = NSTemporaryDirectory().stringByResolvingSymlinksInPath;
    NSString *privateTmp = [@"/private/tmp" stringByResolvingSymlinksInPath];
    BOOL temporaryHome = [resolvedHome hasPrefix:[privateTmp stringByAppendingString:@"/"]]
        || [resolvedHome hasPrefix:[temporaryRoot stringByAppendingString:@"/"]];
    if (!home.isAbsolutePath || !temporaryHome || ![NSFileManager.defaultManager fileExistsAtPath:home] || outputDir.length == 0) {
        fprintf(stderr, "render-shots requires an existing isolated CFFIXED_USER_HOME and output directory (home=%s resolved=%s absolute=%d temporary=%d exists=%d)\n", home.UTF8String ?: "unset", resolvedHome.UTF8String ?: "unset", home.isAbsolutePath, temporaryHome, [NSFileManager.defaultManager fileExistsAtPath:home]);
        return 2;
    }
    NSError *error = nil;
    if (![NSFileManager.defaultManager createDirectoryAtPath:outputDir withIntermediateDirectories:YES attributes:nil error:&error]) {
        fprintf(stderr, "cannot create screenshot directory: %s\n", error.localizedDescription.UTF8String);
        return 3;
    }
    [NSApplication sharedApplication];
    NSString *suite = [NSString stringWithFormat:@"huazhou.refactor-shots.%d", NSProcessInfo.processInfo.processIdentifier];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    [defaults removePersistentDomainForName:suite];
    [defaults setInteger:(NSInteger)(CLBStatusWindowsDay | CLBStatusWindowsFiveHour)
                  forKey:CLBStatusWindowsMaskDefaultsKey];
    CLBWebMenuDelegate *delegate = [CLBWebMenuDelegate new];
    delegate->_preferences = defaults;
    delegate->_statusWindowsMask = CLBStatusWindowsMask(defaults);
    delegate->_statusContent = [[CLBBatteryStatusView alloc] initWithFrame:NSMakeRect(0, 0, 200, 24)];
    delegate->_segmentCount = 7;
    delegate->_reservePreference = 30;
    delegate->_workdayMask = 127;
    delegate->_initialAllocation = CLBDefaultAllocation();
    delegate->_allocation = delegate->_initialAllocation;
    delegate->_cachedUsedPercent = 35;
    delegate->_cachedWindowMinutes = 10080;
    NSTimeInterval now = 1786000000;
    delegate->_cachedCycleStart = now - 2 * 86400;
    delegate->_cachedSnapshotTimestamp = now;
    delegate->_cachedResetAt = delegate->_cachedCycleStart + 7 * 86400;
    delegate->_cachedCycleIdentity = CLBQuotaCycleIdentity(delegate->_cachedResetAt, 10080);
    delegate->_hasCachedFiveHourQuota = YES;
    delegate->_cachedFiveHourRemainingPercent = 65;
    delegate->_cachedFiveHourResetAt = now + 7200;
    [delegate buildContextMenu];
    [delegate buildPanel];
    delegate->_hasCachedQuota = YES;
    [delegate updateStatusAtNow:now];
    BOOL ok = CLBWriteRetinaShotPNG(delegate->_panel.contentView, [outputDir stringByAppendingPathComponent:@"panel-codex.png"]);
    [delegate switchProviderContext:YES];
    delegate->_segmentCount = 7;
    delegate->_reservePreference = 25;
    delegate->_workdayMask = 127;
    delegate->_initialAllocation = CLBDefaultAllocationForMask(7, 25, 127);
    delegate->_allocation = delegate->_initialAllocation;
    delegate->_hasCachedQuota = YES;
    delegate->_cachedUsedPercent = 43;
    delegate->_cachedWindowMinutes = 10080;
    delegate->_cachedCycleStart = now - 2 * 86400;
    delegate->_cachedSnapshotTimestamp = now;
    delegate->_cachedResetAt = delegate->_cachedCycleStart + 7 * 86400;
    delegate->_cachedCycleIdentity = CLBQuotaCycleIdentity(delegate->_cachedResetAt, 10080);
    delegate->_hasCachedFiveHourQuota = YES;
    delegate->_cachedFiveHourRemainingPercent = 48;
    delegate->_cachedFiveHourResetAt = now + 5400;
    delegate->_providerControl.selectedSegment = 1;
    [delegate updateStatusAtNow:now];
    ok = CLBWriteRetinaShotPNG(delegate->_panel.contentView, [outputDir stringByAppendingPathComponent:@"panel-gemini.png"]) && ok;
    [delegate beginPlanningDraftIfNeeded];
    NSInteger levels[7] = {3, 2, 1, 0, 3, 2, 1};
    for (NSInteger day = 0; day < 7; day++)
        delegate->_allocationDraft = CLBSetDayLevelInAllocation(delegate->_allocationDraft, day, levels[day]);
    delegate->_workdayDraftMask = delegate->_allocationDraft.workdayMask;
    [delegate updatePlanControls];
    ok = CLBWriteRetinaShotPNG(delegate->_panel.contentView, [outputDir stringByAppendingPathComponent:@"panel-planning.png"]) && ok;
    [defaults setInteger:CLBLanguageModeEnglish forKey:CLBLanguageModeDefaultsKey];
    [delegate syncSettingsPopover];
    NSMenuItem *englishMode = [NSMenuItem new];
    englishMode.tag = CLBLanguageModeEnglish;
    [delegate selectLanguageMode:englishMode];
    [delegate updatePlanControls];
    BOOL englishPanelPassed = [delegate->_weeklyTitle.stringValue isEqual:@"Weekly"]
        && [delegate->_fiveHourTitle.stringValue isEqual:@"5h Left"]
        && [delegate->_allocationTitle.stringValue isEqual:@"Daily Cap"]
        && [delegate->_calendarTitle.stringValue isEqual:@"Daily"]
        && [delegate->_clearWorkdaysButton.title isEqual:@"Clear"]
        && [delegate->_midLevelWorkdaysButton.title isEqual:@"Med"]
        && [delegate->_reuseWorkdaysButton.title isEqual:@"Copy ▾"]
        && [delegate->_cancelPlanningButton.title isEqual:@"Cancel"]
        && [delegate->_confirmPlanningButton.title isEqual:@"Apply"]
        && [delegate->_chartLegend.stringValue containsString:@"Day"]
        && [delegate->_chartLegend.stringValue containsString:@"Sum"]
        && NSWidth(delegate->_chartLegend.frame) >= 120.0
        && [delegate->_clockDirectionControl labelForSegment:0] != nil;
    englishPanelPassed = englishPanelPassed
        && [[delegate->_clockDirectionControl labelForSegment:0] isEqual:@"Remaining"]
        && [[delegate->_clockDirectionControl labelForSegment:1] isEqual:@"Elapsed"]
        && delegate->_popoverStatusWindowCheckboxes[0].state == NSControlStateValueOn
        && delegate->_popoverStatusWindowCheckboxes[1].state == NSControlStateValueOn;
    if (!englishPanelPassed) fprintf(stderr, "English panel coverage: FAIL\n");
    ok = englishPanelPassed && ok;
    ok = CLBWriteRetinaShotPNG(delegate->_panel.contentView,
        [outputDir stringByAppendingPathComponent:@"panel-planning-en.png"]) && ok;
    ok = CLBWriteRetinaShotPNG(delegate->_settingsPopover.contentViewController.view,
        [outputDir stringByAppendingPathComponent:@"settings-popover-en.png"]) && ok;
    [defaults setInteger:CLBLanguageModeChinese forKey:CLBLanguageModeDefaultsKey];
    [delegate updatePlanControls];
    delegate->_geminiThirdPartySnapshot = CLBThirdPartyFixture();
    [delegate toggleThirdParty:nil];
    [delegate updateStatusAtNow:now];
    ok = CLBWriteRetinaShotPNG(delegate->_panel.contentView, [outputDir stringByAppendingPathComponent:@"panel-gemini-3p.png"]) && ok;
    ok = CLBWriteThirdPartyShot([outputDir stringByAppendingPathComponent:@"status-split-3p-battery.png"], NO) && ok;
    ok = CLBWriteThirdPartyShot([outputDir stringByAppendingPathComponent:@"status-split-3p-ring.png"], YES) && ok;
    ok = CLBWriteStatusShot([outputDir stringByAppendingPathComponent:@"status-split-color.png"], NO, YES, NO) && ok;
    ok = CLBWriteStatusShot([outputDir stringByAppendingPathComponent:@"status-split-mono.png"], YES, YES, NO) && ok;
    ok = CLBWriteStatusShot([outputDir stringByAppendingPathComponent:@"status-logo-color.png"], NO, NO, NO) && ok;
    ok = CLBWriteStatusShot([outputDir stringByAppendingPathComponent:@"status-logo-mono.png"], YES, NO, NO) && ok;
    ok = CLBWriteStatusShot([outputDir stringByAppendingPathComponent:@"status-5h-clock.png"], NO, NO, YES) && ok;
    delegate->_visibleProviderMask = CLBVisibleProviderCodex | CLBVisibleProviderGemini;
    delegate->_statusProviderMode = CLBStatusProviderSplitRing;
    delegate->_dualLayoutMode = CLBStatusProviderSplitRing;
    delegate->_geminiStatusQuotaMode = CLBStatusQuotaModeFiveHour;
    delegate->_statusDisplayMode = CLBStatusDisplayModeRing;
    [delegate syncSettingsPopover];
    delegate->_settingsPopover.contentViewController.view.appearance =
        [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    ok = CLBWriteRetinaShotPNG(delegate->_settingsPopover.contentViewController.view,
        [outputDir stringByAppendingPathComponent:@"settings-popover.png"]) && ok;
    [delegate->_panel close];
    [defaults removePersistentDomainForName:suite];
    fprintf(ok ? stdout : stderr, "render-shots: %s\n", ok ? "PASS" : "FAIL");
    return ok ? 0 : 3;
}
