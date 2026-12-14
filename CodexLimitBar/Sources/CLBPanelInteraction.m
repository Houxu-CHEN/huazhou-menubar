#import "CLBPanelInteraction.h"

@implementation CLBWebMenuDelegate (PanelInteraction)
- (NSTextField *)labelWithString:(NSString *)string frame:(NSRect)frame font:(NSFont *)font {
    NSTextField *label = [NSTextField labelWithString:string];
    label.frame = frame;
    label.font = font;
    return label;
}

- (void)layoutCycleStart:(NSString *)startText end:(NSString *)endText {
    CGFloat calendarOffset = _calendarLayoutVisible ? CLBPlanningExpansion : 0.0;
    NSFont *dateFont = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    NSFont *arrowFont = [NSFont systemFontOfSize:12.0 weight:NSFontWeightRegular];
    CGFloat startWidth = ceil([startText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
    CGFloat endWidth = ceil([endText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
    CGFloat arrowWidth = ceil([@"→" sizeWithAttributes:@{NSFontAttributeName: arrowFont}].width);
    CGFloat totalWidth = startWidth + 6.0 + arrowWidth + 6.0 + endWidth;
    if (totalWidth > 272.0) {
        dateFont = [NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium];
        startWidth = ceil([startText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
        endWidth = ceil([endText sizeWithAttributes:@{NSFontAttributeName: dateFont}].width);
        totalWidth = startWidth + 6.0 + arrowWidth + 6.0 + endWidth;
    }
    CGFloat x = 14.0 + floor((272.0 - totalWidth) / 2.0);
    _cycleStartValue.font = dateFont;
    _cycleStartValue.stringValue = startText;
    _cycleStartValue.frame = NSMakeRect(x, 150 + calendarOffset, startWidth, 17);
    x += startWidth + 6.0;
    _cycleArrowValue.font = arrowFont;
    _cycleArrowValue.frame = NSMakeRect(x, 151 + calendarOffset, arrowWidth, 16);
    x += arrowWidth + 6.0;
    _cycleEndValue.font = dateFont;
    _cycleEndValue.stringValue = endText;
    _cycleEndValue.frame = NSMakeRect(x, 150 + calendarOffset, endWidth, 17);
    _cycleStartValue.textColor = NSColor.labelColor;
    _cycleEndValue.textColor = NSColor.labelColor;
    _cycleStartValue.accessibilityLabel = [NSString stringWithFormat:@"周期开始%@", startText];
    _cycleEndValue.accessibilityLabel = [NSString stringWithFormat:@"周期结束%@", endText];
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
    CLBPanelCard *primaryCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 181, 288, 151)];
    CLBPanelCard *cycleCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 127, 288, 274)];
    CLBPanelCard *controlCard = [[CLBPanelCard alloc] initWithFrame:NSMakeRect(6, 43, 288, 75)];
    [content addSubview:primaryCard];
    [content addSubview:cycleCard];
    [content addSubview:controlCard];
    _providerControl = [[NSSegmentedControl alloc] initWithFrame:NSMakeRect(48, 309, 202, 23)];
    _providerControl.segmentStyle = NSSegmentStyleRounded;
    _providerControl.target = self;
    _providerControl.action = @selector(selectPanelProvider:);
    _providerControl.accessibilityLabel = @"额度来源";
    [content addSubview:_providerControl];
    [self syncProviderControl];

    _weeklyTitle = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"本周剩余", @"Week left")
                                   frame:NSMakeRect(18, 287, 116, 16)
                                    font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _weeklyTitle.textColor = NSColor.secondaryLabelColor;
    [content addSubview:_weeklyTitle];
    _fiveHourTitle = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"5h 剩余", @"5h left")
                                     frame:NSMakeRect(158, 287, 92, 16)
                                      font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _fiveHourTitle.textColor = NSColor.secondaryLabelColor;
    [content addSubview:_fiveHourTitle];
    _todayTitle = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"今日剩余", @"Today left")
                                  frame:NSMakeRect(16, 212, 104, 16)
                                   font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    [content addSubview:_todayTitle];
    NSImage *helpImage = [NSImage imageWithSystemSymbolName:@"questionmark.circle"
                                  accessibilityDescription:@"解释今日剩余异常"];
    _todayHelpButton = [NSButton buttonWithImage:helpImage
                                           target:self
                                           action:@selector(toggleBalanceHelp:)];
    _todayHelpButton.frame = NSMakeRect(90, 429, 14, 14);
    _todayHelpButton.bordered = NO;
    _todayHelpButton.imageScaling = NSImageScaleProportionallyDown;
    _todayHelpButton.hidden = YES;
    _todayHelpButton.accessibilityLabel = @"解释今日剩余异常";
    _todayHelpButton.accessibilityExpanded = NO;
    [content addSubview:_todayHelpButton];
    _allocationTitle = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"今日设定额度", @"Today's plan")
                                       frame:NSMakeRect(126, 212, 100, 16)
                                        font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    [content addSubview:_allocationTitle];
    _tierValue = [self labelWithString:@"--"
                                 frame:NSMakeRect(232, 189, 54, 20)
                                 font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightSemibold]];
    _tierValue.alignment = NSTextAlignmentRight;
    _tierValue.alignment = NSTextAlignmentCenter;
    _tierValue.wantsLayer = YES;
    _tierValue.layer.cornerRadius = 9.0;
    _tierValue.layer.masksToBounds = YES;
    [content addSubview:_tierValue];
    _todayValue = [self labelWithString:@"--"
                                  frame:NSMakeRect(16, 188, 104, 20)
                                   font:[NSFont monospacedDigitSystemFontOfSize:15.0 weight:NSFontWeightSemibold]];
    _todayValue.lineBreakMode = NSLineBreakByClipping;
    _todayValue.maximumNumberOfLines = 1;
    [content addSubview:_todayValue];
    _allocationValue = [self labelWithString:@"--"
                                       frame:NSMakeRect(126, 188, 100, 20)
                                        font:[NSFont monospacedDigitSystemFontOfSize:13.0 weight:NSFontWeightSemibold]];
    [content addSubview:_allocationValue];
    _weeklyValue = [self labelWithString:@"—"
                                   frame:NSMakeRect(18, 252, 88, 34)
                                   font:[NSFont monospacedDigitSystemFontOfSize:27.0 weight:NSFontWeightSemibold]];
    [content addSubview:_weeklyValue];
    _fiveHourValue = [self labelWithString:@"—"
                                     frame:NSMakeRect(158, 252, 96, 34)
                                      font:[NSFont monospacedDigitSystemFontOfSize:27.0 weight:NSFontWeightSemibold]];
    _fiveHourValue.accessibilityLabel = @"5h剩余暂不可用";
    [content addSubview:_fiveHourValue];
    NSView *metricDivider = [[NSView alloc] initWithFrame:NSMakeRect(143.5, 255, 0.5, 38)];
    metricDivider.wantsLayer = YES;
    metricDivider.layer.backgroundColor = [NSColor.separatorColor colorWithAlphaComponent:0.35].CGColor;
    [content addSubview:metricDivider];
    NSView *summaryDivider = [[NSView alloc] initWithFrame:NSMakeRect(14, 231, 272, 0.5)];
    summaryDivider.wantsLayer = YES;
    summaryDivider.layer.backgroundColor = [NSColor.separatorColor colorWithAlphaComponent:0.30].CGColor;
    [content addSubview:summaryDivider];

    _periodValue = [self labelWithString:@"--"
                                   frame:NSMakeRect(14, 452, 130, 14)
                                   font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _periodValue.textColor = NSColor.secondaryLabelColor;
    [content addSubview:_periodValue];
    _fiveHourCountdownValue = [self labelWithString:@"—"
        frame:NSMakeRect(158, 236, 96, 14) font:[NSFont monospacedDigitSystemFontOfSize:9.0
                                                                       weight:NSFontWeightMedium]];
    _fiveHourCountdownValue.textColor = NSColor.secondaryLabelColor;
    _fiveHourCountdownValue.hidden = NO;
    [content addSubview:_fiveHourCountdownValue];
    NSImage *refreshImage = [NSImage imageWithSystemSymbolName:@"arrow.clockwise"
                                  accessibilityDescription:@"刷新额度和周期"];
    _refreshButton = [NSButton buttonWithImage:refreshImage
                                         target:self
                                         action:@selector(refreshFromMenu:)];
    _refreshButton.frame = NSMakeRect(260, 309, 26, 22);
    _refreshButton.bordered = NO;
    _refreshButton.imageScaling = NSImageScaleProportionallyDown;
    _refreshButton.contentTintColor = NSColor.secondaryLabelColor;
    _refreshButton.toolTip = @"刷新额度和周期";
    _refreshButton.accessibilityLabel = @"刷新额度和周期";
    [content addSubview:_refreshButton];
    _expiredValue = [self labelWithString:@"等待刷新"
                                    frame:NSMakeRect(14, 452, 130, 14)
                                     font:[NSFont systemFontOfSize:10.0 weight:NSFontWeightMedium]];
    _expiredValue.textColor = CLBReserveColor();
    _expiredValue.hidden = YES;
    _expiredValue.accessibilityLabel = @"快照已过期，等待刷新";
    [content addSubview:_expiredValue];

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

    _chartView = [[CLBQuotaChartView alloc] initWithFrame:NSMakeRect(14, 106, 272, 28)];
    _chartView.hasQuota = NO;
    _chartView.english = CLBIsEnglish(self.preferences);
    _chartView.accessibilityElement = YES;
    _chartView.accessibilityRole = NSAccessibilityImageRole;
    [content addSubview:_chartView];

    _thirdPartyQuotaValue = [self labelWithString:@"第三方 Claude：—"
        frame:NSMakeRect(14, -101, 272, 14) font:[NSFont systemFontOfSize:11.0 weight:NSFontWeightMedium]];
    _thirdPartyQuotaValue.hidden = YES;
    [content addSubview:_thirdPartyQuotaValue];

    _fiveHourDialView = [[CLBFiveHourDialView alloc] initWithFrame:NSMakeRect(258, 256, 26, 26)];
    _fiveHourDialView.hasReset = NO;
    _fiveHourDialView.direction = _fiveHourClockDirection;
    _fiveHourDialView.hidden = NO;
    [content addSubview:_fiveHourDialView];

    _calendarTitle = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"每日用量", @"Daily")
                                    frame:NSMakeRect(14, 308, 50, 16)
                                                  font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightSemibold]];
    [content addSubview:_calendarTitle];
    CLBConfirmButton *clearButton = [[CLBConfirmButton alloc] initWithFrame:NSMakeRect(68, 307, 34, 18)];
    clearButton.secondary = YES;
    clearButton.customCornerRadius = 5.5;
    clearButton.title = CLBLocalizedStringForDefaults(self.preferences, @"清零", @"Clear");
    clearButton.target = self;
    clearButton.action = @selector(clearAllWorkdaysDraft:);
    clearButton.bordered = NO;
    clearButton.focusRingType = NSFocusRingTypeNone;
    clearButton.font = [NSFont systemFontOfSize:10.0 weight:NSFontWeightMedium];
    clearButton.toolTip = @"清空本周每日配额";
    clearButton.accessibilityLabel = @"将每日用量草稿全部清零";
    clearButton.accessibilityIdentifier = @"Huazhou.workday.clearAll";
    _clearWorkdaysButton = clearButton;
    [content addSubview:_clearWorkdaysButton];

    CLBConfirmButton *midButton = [[CLBConfirmButton alloc] initWithFrame:NSMakeRect(106, 307, 44, 18)];
    midButton.secondary = YES;
    midButton.customCornerRadius = 5.5;
    midButton.title = CLBLocalizedStringForDefaults(self.preferences, @"中额度", @"Med");
    midButton.target = self;
    midButton.action = @selector(setAllWorkdaysMediumDraft:);
    midButton.bordered = NO;
    midButton.focusRingType = NSFocusRingTypeNone;
    midButton.font = [NSFont systemFontOfSize:10.0 weight:NSFontWeightMedium];
    midButton.toolTip = @"将本周 7 天一键设为中档";
    midButton.accessibilityLabel = @"将每日用量草稿一键设为中档";
    midButton.accessibilityIdentifier = @"Huazhou.workday.midLevel";
    _midLevelWorkdaysButton = midButton;
    [content addSubview:_midLevelWorkdaysButton];

    CLBConfirmButton *reuseButton = [[CLBConfirmButton alloc] initWithFrame:NSMakeRect(154, 307, 44, 18)];
    reuseButton.secondary = YES;
    reuseButton.customCornerRadius = 5.5;
    reuseButton.title = CLBLocalizedStringForDefaults(self.preferences, @"复用 ▾", @"Copy ▾");
    reuseButton.target = self;
    reuseButton.action = @selector(showReuseWorkdaysMenu:);
    reuseButton.bordered = NO;
    reuseButton.focusRingType = NSFocusRingTypeNone;
    reuseButton.font = [NSFont systemFontOfSize:10.0 weight:NSFontWeightMedium];
    reuseButton.toolTip = @"复用其他模型的每日配额设置";
    reuseButton.accessibilityLabel = @"复用其他模型的消耗设置";
    reuseButton.accessibilityIdentifier = @"Huazhou.workday.reuse";
    _reuseWorkdaysButton = reuseButton;
    [content addSubview:_reuseWorkdaysButton];

    _chartLegend = [self labelWithString:@""
                                   frame:NSMakeRect(166, 309, 120, 14)
                                    font:[NSFont systemFontOfSize:9.5 weight:NSFontWeightMedium]];
    _chartLegend.alignment = NSTextAlignmentRight;
    _chartLegend.accessibilityElement = NO;
    [self updateChartLegendWithColor:[self currentProviderAccentColor]];
    [content addSubview:_chartLegend];

    _dailyChartView = [[CLBDailyQuotaChartView alloc] initWithFrame:NSMakeRect(14, 248, 272, 54)];
    _dailyChartView.english = CLBIsEnglish(self.preferences);
    _dailyChartView.displayedAllocation = _allocation;
    _dailyChartView.currentDayIndex = -1;
    _dailyChartView.accessibilityElement = YES;
    _dailyChartView.accessibilityRole = NSAccessibilityImageRole;
    _dailyChartView.accessibilityLabel = @"每日用量柱状与累计曲线图";
    [content addSubview:_dailyChartView];

    _workdayCalendar = [[NSView alloc] initWithFrame:NSMakeRect(14, 142, 272, 100)];
    NSMutableArray<NSButton *> *workdayButtons = [NSMutableArray arrayWithCapacity:7];
    NSMutableArray<NSButton *> *increaseButtons = [NSMutableArray arrayWithCapacity:7];
    NSMutableArray<NSButton *> *decreaseButtons = [NSMutableArray arrayWithCapacity:7];
    CGFloat columnWidth = (272.0 - 18.0) / 7.0;
    for (NSInteger index = 0; index < 7; index++) {
        CGFloat left = (columnWidth + 3.0) * index;
        CLBWorkdayButton *button = [[CLBWorkdayButton alloc] initWithFrame:NSMakeRect(
            left, 0, columnWidth, 100
        )];
        button.english = CLBIsEnglish(self.preferences);
        [button setButtonType:NSButtonTypeMomentaryChange];
        button.bordered = NO;
        button.title = @"";
        button.tag = index + 1;
        button.accessibilityRole = NSAccessibilityGroupRole;
        CLBStepButton *incButton = [[CLBStepButton alloc] initWithFrame:NSMakeRect(4, 18, NSWidth(button.bounds) - 8, 16)];
        incButton.symbolName = @"plus";
        incButton.target = self;
        incButton.action = @selector(increaseWorkdayLevel:);
        CLBStepButton *decButton = [[CLBStepButton alloc] initWithFrame:NSMakeRect(4, 54, NSWidth(button.bounds) - 8, 16)];
        decButton.symbolName = @"minus";
        decButton.target = self;
        decButton.action = @selector(decreaseWorkdayLevel:);
        button.increaseButton = incButton;
        button.decreaseButton = decButton;
        for (NSButton *step in @[button.increaseButton, button.decreaseButton]) {
            step.bordered = NO;
            step.title = @"";
            step.focusRingType = NSFocusRingTypeNone;
            step.tag = index + 1;
            [button addSubview:step];
        }
        [_workdayCalendar addSubview:button];
        [workdayButtons addObject:button];
        [increaseButtons addObject:button.increaseButton];
        [decreaseButtons addObject:button.decreaseButton];
    }
    _workdayButtons = workdayButtons;
    _workdayIncreaseButtons = increaseButtons;
    _workdayDecreaseButtons = decreaseButtons;
    _workdayCalendar.accessibilityRole = NSAccessibilityGroupRole;
    [content addSubview:_workdayCalendar];

    _planningStatus = [self labelWithString:@""
                                      frame:NSMakeRect(0, 0, 1, 1)
                                       font:[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium]];
    _planningStatus.textColor = NSColor.clearColor;
    _planningStatus.accessibilityRole = NSAccessibilityStaticTextRole;
    [content addSubview:_planningStatus];

    NSTextField *reserveLabel = [self labelWithString:CLBLocalizedStringForDefaults(self.preferences, @"保留额度", @"Reserve")
                                                frame:NSMakeRect(14, 90, 72, 17)
                                                 font:[NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium]];
    [content addSubview:reserveLabel];
    _reserveSlider = [NSSlider sliderWithValue:_reservePreference
                                      minValue:0.0
                                      maxValue:100.0 - _segmentCount
                                        target:self
                                        action:@selector(changeReserveDraft:)];
    _reserveSlider.frame = NSMakeRect(91, 87, 146, 21);
    _reserveSlider.continuous = YES;
    _reserveSlider.altIncrementValue = 1.0;
    _reserveSlider.accessibilityLabel = @"保留额度百分比";
    [content addSubview:_reserveSlider];
    _reserveDraftValue = [self labelWithString:@"0%"
                                          frame:NSMakeRect(242, 90, 44, 17)
                                           font:[NSFont monospacedDigitSystemFontOfSize:13.0
                                                                                weight:NSFontWeightMedium]];
    _reserveDraftValue.alignment = NSTextAlignmentRight;
    [content addSubview:_reserveDraftValue];

    CLBConfirmButton *cancelButton = [[CLBConfirmButton alloc] initWithFrame:NSMakeRect(14, 51, 132, 28)];
    cancelButton.secondary = YES;
    cancelButton.title = CLBLocalizedStringForDefaults(self.preferences, @"取消", @"Cancel");
    cancelButton.target = self;
    cancelButton.action = @selector(cancelPlanningDraft:);
    cancelButton.bordered = NO;
    cancelButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    cancelButton.hidden = YES;
    cancelButton.enabled = NO;
    cancelButton.accessibilityLabel = @"取消工作日期与保留额度草稿";
    _cancelPlanningButton = cancelButton;
    [content addSubview:_cancelPlanningButton];

    _confirmPlanningButton = [[CLBConfirmButton alloc] initWithFrame:NSZeroRect];
    _confirmPlanningButton.title = CLBLocalizedStringForDefaults(self.preferences, @"确定", @"Apply");
    _confirmPlanningButton.target = self;
    _confirmPlanningButton.action = @selector(confirmPlanningDraft:);
    _confirmPlanningButton.frame = NSMakeRect(14, 51, 272, 28);
    _confirmPlanningButton.bezelStyle = NSBezelStyleRounded;
    _confirmPlanningButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightSemibold];
    _confirmPlanningButton.enabled = NO;
    _confirmPlanningButton.accessibilityLabel = @"确认工作日期与保留额度";
    [content addSubview:_confirmPlanningButton];
    CLBConfirmButton *undoButton = [[CLBConfirmButton alloc] initWithFrame:NSMakeRect(14, 51, 132, 28)];
    undoButton.secondary = YES;
    undoButton.title = @"撤销再次规划";
    undoButton.target = self;
    undoButton.action = @selector(undoReplan:);
    undoButton.bordered = NO;
    undoButton.font = [NSFont systemFontOfSize:13.0 weight:NSFontWeightMedium];
    undoButton.hidden = YES;
    _undoReplanButton = undoButton;
    NSImage *settingsImage = [NSImage imageWithSystemSymbolName:@"gearshape"
                                  accessibilityDescription:@"设置"];
    _settingsButton = [NSButton buttonWithImage:settingsImage
                                           target:self
                                           action:@selector(showSettingsMenu:)];
    _settingsButton.frame = NSMakeRect(205, 6, 28, 27);
    _settingsButton.bordered = NO;
    _settingsButton.wantsLayer = YES;
    _settingsButton.layer.cornerRadius = 8.0;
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
    _clockDirectionControl.toolTip = @"切换 5 小时倒计时 / 已用时长";
    [content addSubview:_clockDirectionControl];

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
        primaryCard, _chartView, _thirdPartyQuotaValue, _cycleStartValue, _cycleArrowValue, _cycleEndValue,
        _expiredValue, _periodValue, _fiveHourCountdownValue, _fiveHourDialView, _tierValue, _todayTitle, _todayHelpButton,
        _refreshButton,
        _allocationTitle, _weeklyTitle, _fiveHourTitle, _todayValue, _allocationValue, _weeklyValue,
        _fiveHourValue, _providerControl, metricDivider, summaryDivider,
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

- (NSArray<CLBProviderContext *> *)visiblePanelProviderContexts {
    CLBVisibleProvidersMask mask = _visibleProviderMask;
    if (!(mask & CLBAllVisibleProviders)) mask = CLBAllVisibleProviders;
    NSMutableArray<CLBProviderContext *> *contexts = [NSMutableArray arrayWithCapacity:3];
    for (CLBProviderContext *context in self.providerRegistry.contexts) {
        CLBProviderID providerID = context.provider.providerID;
        CLBVisibleProvidersMask providerMask = 0;
        if ([providerID isEqualToString:CLBProviderIDCodex]) providerMask = CLBVisibleProviderCodex;
        else if ([providerID isEqualToString:CLBProviderIDGemini]) providerMask = CLBVisibleProviderGemini;
        else if ([providerID isEqualToString:CLBProviderIDClaude]) providerMask = CLBVisibleProviderClaude;
        if (providerMask && (mask & providerMask)) [contexts addObject:context];
    }
    return contexts;
}

- (NSInteger)panelSegmentForProviderID:(CLBProviderID)providerID {
    if (!providerID) return NSNotFound;
    NSArray<CLBProviderContext *> *contexts = [self visiblePanelProviderContexts];
    for (NSUInteger index = 0; index < contexts.count; index++) {
        if ([contexts[index].provider.providerID isEqualToString:providerID]) return (NSInteger)index;
    }
    return NSNotFound;
}

- (BOOL)switchAwayFromHiddenPanelProvider {
    NSArray<CLBProviderContext *> *contexts = [self visiblePanelProviderContexts];
    if (contexts.count == 0) return NO;
    if (_contextProviderID && [self panelSegmentForProviderID:_contextProviderID] != NSNotFound) return NO;
    CLBProviderID fallback = contexts.firstObject.provider.providerID;
    if (!_contextProviderID && [fallback isEqualToString:CLBProviderIDCodex]) return NO;
    [self switchToProviderID:fallback];
    return YES;
}

- (void)syncProviderControl {
    if (!_providerControl) return;
    NSArray<CLBProviderContext *> *contexts = [self visiblePanelProviderContexts];
    if (contexts.count == 0) return;
    CLBProviderID selectedProviderID = _contextProviderID ?: CLBProviderIDCodex;
    NSInteger selected = [self panelSegmentForProviderID:selectedProviderID];
    if (selected == NSNotFound) {
        CLBProviderID fallback = contexts.firstObject.provider.providerID;
        if (![_contextProviderID isEqualToString:fallback]) [self switchToProviderID:fallback];
        selected = 0;
    }
    CGFloat segmentWidth = contexts.count >= 3 ? 67.0 : (contexts.count == 2 ? 84.0 : 120.0);
    if (_providerControl.segmentCount != (NSInteger)contexts.count) {
        _providerControl.segmentCount = (NSInteger)contexts.count;
    }
    for (NSUInteger index = 0; index < contexts.count; index++) {
        [_providerControl setLabel:contexts[index].provider.displayName forSegment:(NSInteger)index];
        [_providerControl setWidth:segmentWidth forSegment:(NSInteger)index];
    }
    CGFloat totalWidth = segmentWidth * (CGFloat)contexts.count;
    CGFloat x = floor((CLBPanelWidth - totalWidth) / 2.0);
    _providerControl.frame = NSMakeRect(x, NSMinY(_providerControl.frame), totalWidth, 23.0);
    _providerControl.selectedSegment = selected;
    _providerControl.accessibilityLabel = @"额度来源";
}

- (void)selectPanelProvider:(NSSegmentedControl *)sender {
    NSArray<CLBProviderContext *> *contexts = [self visiblePanelProviderContexts];
    NSInteger index = sender.selectedSegment;
    if (index < 0 || index >= (NSInteger)contexts.count) return;
    CLBProviderID providerID = contexts[(NSUInteger)index].provider.providerID;
    if (!providerID) return;
    [self switchToProviderID:providerID];
    [_helpPopover close];
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
    if (!_hasCachedQuota && [providerID isEqualToString:CLBProviderIDClaude]) [self refreshClaudeQuota];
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
    _manualRefreshProviderID = _contextProviderID ?: CLBProviderIDCodex;
    _refreshButton.enabled = NO;
    [self setRefreshButtonSymbol:@"arrow.clockwise"
                           label:@"正在刷新额度和周期"
                           color:NSColor.controlAccentColor];
}

- (void)completeManualRefresh:(BOOL)success requestID:(NSInteger)requestID {
    if (requestID == 0 || requestID != _manualRefreshRequestGeneration) return;
    _manualRefreshRequestGeneration = 0;
    _manualRefreshPending = NO;
    _manualRefreshProviderID = nil;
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

- (NSColor *)currentProviderAccentColor {
    CLBProviderID providerID = _contextProviderID ?: CLBProviderIDCodex;
    CLBProviderContext *context = [self.providerRegistry contextForID:providerID];
    if (!context) return CLBDailyColor();
    id stored = [self.preferences objectForKey:context.provider.colorDefaultsKey];
    NSInteger index = stored ? [stored integerValue] : context.provider.defaultColorIndex;
    if (index < 0 || index > 7) index = context.provider.defaultColorIndex;
    return CLBAgentColor(index);
}

- (void)updateChartLegendWithColor:(NSColor *)dailyColor {
    if (!_chartLegend) return;
    NSMutableParagraphStyle *legendStyle = [[NSMutableParagraphStyle alloc] init];
    legendStyle.alignment = NSTextAlignmentRight;
    NSMutableAttributedString *legendText = [[NSMutableAttributedString alloc] init];
    NSDictionary *dotDaily = @{NSFontAttributeName: [NSFont systemFontOfSize:8.5],
        NSForegroundColorAttributeName: dailyColor ?: CLBDailyColor(),
        NSParagraphStyleAttributeName: legendStyle};
    NSDictionary *dotCum = @{NSFontAttributeName: [NSFont systemFontOfSize:8.5],
        NSForegroundColorAttributeName: [NSColor.labelColor colorWithAlphaComponent:0.58],
        NSParagraphStyleAttributeName: legendStyle};
    NSDictionary *legendAttr = @{NSFontAttributeName: [NSFont systemFontOfSize:9.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.secondaryLabelColor,
        NSParagraphStyleAttributeName: legendStyle};
    [legendText appendAttributedString:[[NSAttributedString alloc] initWithString:@"● " attributes:dotDaily]];
    [legendText appendAttributedString:[[NSAttributedString alloc] initWithString:CLBLocalizedStringForDefaults(self.preferences, @"每日  ", @"Day  ") attributes:legendAttr]];
    [legendText appendAttributedString:[[NSAttributedString alloc] initWithString:@"● " attributes:dotCum]];
        [legendText appendAttributedString:[[NSAttributedString alloc] initWithString:CLBLocalizedStringForDefaults(self.preferences, @"累计", @"Sum") attributes:legendAttr]];
    _chartLegend.attributedStringValue = legendText;
}

- (void)updateWorkdayCalendar {
    [self layoutWorkdayCalendar];
    NSUInteger mask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    CLBAllocation shown = _hasPlanningDraft ? _allocationDraft : _allocation;
    NSColor *providerAccent = [self currentProviderAccentColor];
    [self updateChartLegendWithColor:providerAccent];
    _chartView.accentColor = providerAccent;
    [_chartView setNeedsDisplay:YES];
    _dailyChartView.accentColor = providerAccent;
    _dailyChartView.displayedAllocation = shown;
    _dailyChartView.currentDayIndex = (_hasCachedQuota && _cachedCycleStart > 0.0)
        ? (_cachedLocalTodayOrdinal - 1) : -1;
    [_dailyChartView setNeedsDisplay:YES];
    NSDateFormatter *weekdayFormatter = [NSDateFormatter new];
    weekdayFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:CLBIsEnglish(self.preferences) ? @"en_US" : @"zh_CN"];
    weekdayFormatter.timeZone = NSTimeZone.localTimeZone;
    weekdayFormatter.dateFormat = @"EEE";
    NSDateFormatter *dateFormatter = [NSDateFormatter new];
    dateFormatter.locale = weekdayFormatter.locale;
    dateFormatter.timeZone = weekdayFormatter.timeZone;
    dateFormatter.dateFormat = @"M/d";
    for (NSInteger index = 0; index < 7; index++) {
        CLBWorkdayButton *button = (CLBWorkdayButton *)_workdayButtons[index];
        NSInteger level = shown.dayLevels[index];
        NSArray<NSString *> *levelNames = @[@"无", @"低", @"中", @"高"];
        NSString *levelName = levelNames[(NSUInteger)CLBClamp(level, 0, 3)];
        button.quotaLevel = level;
        button.quotaPercent = shown.dayQuotas[index];
        button.accentColor = providerAccent;
        button.workingDayCount = CLBWorkdayCount(shown.workdayMask);
        button.increaseButton.enabled = level < 3;
        button.decreaseButton.enabled = level > 0 && !(level == 1 && button.workingDayCount <= 1);
        button.increaseButton.contentTintColor = button.increaseButton.enabled
            ? NSColor.secondaryLabelColor : NSColor.tertiaryLabelColor;
        button.decreaseButton.contentTintColor = button.decreaseButton.enabled
            ? NSColor.secondaryLabelColor : NSColor.tertiaryLabelColor;
        if (!_hasCachedQuota || _cachedCycleStart <= 0.0) {
            button.weekdayText = [NSString stringWithFormat:@"第%ld", (long)index + 1];
            button.dateText = @"—";
            button.state = CLBWorkdayIsSelected(mask, index)
                ? NSControlStateValueOn : NSControlStateValueOff;
            button.accessibilityLabel = [NSString stringWithFormat:
                @"周期第%ld天，日期等待额度快照，额度%@，%.0f%%",
                (long)index + 1,
                levelName, shown.dayQuotas[index]];
            button.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.workday.%ld", (long)index + 1];
            button.increaseButton.accessibilityLabel = [NSString stringWithFormat:@"调高周期第%ld天档位", (long)index + 1];
            button.decreaseButton.accessibilityLabel = [NSString stringWithFormat:@"调低周期第%ld天档位", (long)index + 1];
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
            ? (CLBIsEnglish(self.preferences)
                ? [NSString stringWithFormat:@", today, %@, %@", weekday, dateText]
                : [NSString stringWithFormat:@"，今天，%@，%@", weekday, dateText])
            : @"";
        NSString *officialText = officialCurrent ? @"，官方当前段" : @"";
        button.accessibilityLabel = [NSString stringWithFormat:
            @"周期第%ld天，%@，%@，%@档%@%@，额度%.0f%%",
            (long)index + 1, weekday, dateText,
            levelName,
            localTodayText, officialText, shown.dayQuotas[index]];
        button.accessibilityValue = levelName;
        button.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.workday.%ld",
                                           (long)index + 1];
        button.increaseButton.accessibilityLabel = [NSString stringWithFormat:@"调高周期第%ld天档位", (long)index + 1];
        button.increaseButton.accessibilityHelp = level == 3 ? @"已达到高档" : @"提高一天用量并自动归一化每日百分比";
        button.decreaseButton.accessibilityLabel = [NSString stringWithFormat:@"调低周期第%ld天档位", (long)index + 1];
        button.decreaseButton.accessibilityHelp = button.workingDayCount <= 1 && level == 1
            ? @"至少保留一个有额度的日期" : @"降低一天用量并自动归一化每日百分比";
        [button setNeedsDisplay:YES];
        [button.increaseButton setNeedsDisplay:YES];
        [button.decreaseButton setNeedsDisplay:YES];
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
    NSString *title = usesDailyTerms
        ? CLBLocalizedStringForDefaults(self.preferences, @"今日剩余", @"Today")
        : CLBLocalizedStringForDefaults(self.preferences, @"当前段剩余", @"Period");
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
    _todayHelpButton.frame = NSMakeRect(NSMinX(_todayTitle.frame) + titleWidth + 3.0,
                                       213 + (_calendarLayoutVisible ? CLBPlanningExpansion : 0.0),
                                       14, 14);
}

- (void)fitPrimaryMetricText {
    CGFloat pointSize = 16.0;
    CGFloat availableWidth = NSWidth(_todayValue.bounds);
    while (pointSize > 12.0) {
        NSFont *font = [NSFont monospacedDigitSystemFontOfSize:pointSize
                                                       weight:NSFontWeightSemibold];
        CGFloat width = ceil([_todayValue.stringValue sizeWithAttributes:@{NSFontAttributeName: font}].width);
        if (width <= availableWidth) break;
        pointSize -= 0.5;
    }
    _todayValue.font = [NSFont monospacedDigitSystemFontOfSize:pointSize
                                                       weight:NSFontWeightSemibold];
}

- (void)updatePlanControls {
    NSUInteger draftMask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    BOOL hasSelectedDay = CLBWorkdayCount(draftMask) > 0;
    NSInteger draftReserve = _hasPlanningDraft
        ? (hasSelectedDay ? CLBValidReservePercentForMask(_reserveDraft, draftMask)
                          : MIN(99, MAX(0, _reserveDraft)))
        : _reservePreference;
    BOOL dirty = _hasPlanningDraft && !CLBAllocationsEqual(_allocationDraft, _allocation);
    BOOL english = CLBIsEnglish(self.preferences);
    _planningStatus.stringValue = dirty
        ? (hasSelectedDay ? (english ? @"Plan not applied" : @"规划草稿尚未确认")
                          : (english ? @"Select at least one day" : @"已全部清零，请至少选择 1 天"))
        : @"";
    _planningStatus.accessibilityLabel = _planningStatus.stringValue;
    _cancelPlanningButton.hidden = !dirty;
    _cancelPlanningButton.enabled = dirty;
    CLBPlanState currentPlanState = {.initial = _initialAllocation, .active = _allocation};
    BOOL canUndo = _hasCachedQuota && CLBPlanStateHasUndo(currentPlanState);
    BOOL showUndo = !dirty && canUndo;
    _undoReplanButton.hidden = !showUndo;
    _undoReplanButton.enabled = showUndo && CLBCanUndoPlanState(currentPlanState, _cachedExpired);
    [_undoReplanButton setNeedsDisplay:YES];
    _confirmPlanningButton.enabled = dirty && hasSelectedDay;
    _clearWorkdaysButton.enabled = hasSelectedDay;
    [_clearWorkdaysButton setNeedsDisplay:YES];
    CLBAllocation shownForPresets = _hasPlanningDraft ? _allocationDraft : _allocation;
    BOOL allMedium = (CLBWorkdayCount(draftMask) == 7);
    for (NSInteger index = 0; index < 7 && allMedium; index++) {
        if (shownForPresets.dayLevels[index] != 2) allMedium = NO;
    }
    _midLevelWorkdaysButton.enabled = !allMedium;
    [_midLevelWorkdaysButton setNeedsDisplay:YES];
    _reuseWorkdaysButton.enabled = self.providerRegistry.contexts.count > 1;
    [_reuseWorkdaysButton setNeedsDisplay:YES];
    _confirmPlanningButton.frame = (dirty || showUndo)
        ? NSMakeRect(154, 51, 132, 28)
        : NSMakeRect(14, 51, 272, 28);
    NSInteger maximumReserve = hasSelectedDay ? CLBMaximumReservePercentForMask(draftMask) : 99;
    _reserveSlider.minValue = 0.0;
    _reserveSlider.maxValue = maximumReserve;
    _reserveSlider.integerValue = draftReserve;
    _reserveSlider.accessibilityHelp = [NSString stringWithFormat:
        @"可选择0到%ld的整数百分比", (long)maximumReserve];
    _reserveSlider.accessibilityValue = [NSString stringWithFormat:@"%ld%%", (long)draftReserve];
    _reserveDraftValue.stringValue = [NSString stringWithFormat:@"%ld%%", (long)draftReserve];
    _reserveDraftValue.accessibilityLabel = [NSString stringWithFormat:english ? @"Reserve draft %ld%%" : @"保留额度草稿%ld%%", (long)draftReserve];
    if (_hasCachedQuota) {
        CLBAllocation previewAllocation = (dirty && hasSelectedDay) ? _allocationDraft : _allocation;
        CLBQuotaPlan previewPlan = CLBMakePlan(
            _cachedUsedPercent, _cachedCurrentPeriod, previewAllocation
        );
        _chartView.plan = previewPlan;
        _chartView.displayedAllocation = previewAllocation;
        [_chartView setNeedsDisplay:YES];
        [self updateChartAccessibilityForPlan:previewPlan preview:(dirty && hasSelectedDay)];
        [self updatePrimaryMetricForPlan:previewPlan];
        _todayValue.textColor = CLBStatusTodayColor(previewPlan);
        _tierValue.stringValue = english
            ? (previewPlan.tier == CLBQuotaTierDanger ? @"Over" : previewPlan.tier == CLBQuotaTierReserve ? @"Reserve" : @"Normal")
            : CLBTierName(previewPlan.tier);
        NSColor *tierColor = CLBColorForTier(previewPlan.tier);
        _tierValue.textColor = tierColor;
        _tierValue.layer.backgroundColor = [tierColor colorWithAlphaComponent:0.14].CGColor;
    }
    [self updateWorkdayCalendar];
}

- (void)beginPlanningDraftIfNeeded {
    if (_hasPlanningDraft) return;
    _workdayDraftMask = _workdayMask;
    _reserveDraft = _reservePreference;
    _allocationDraft = _allocation;
    _planningDraftOfficialIdentity = _cachedCycleIdentity;
    _hasPlanningDraft = YES;
}

- (void)changeReserveDraft:(NSSlider *)sender {
    [self beginPlanningDraftIfNeeded];
    if (CLBWorkdayCount(_workdayDraftMask) == 0) {
        _reserveDraft = MIN(99, MAX(0, lround(sender.doubleValue)));
        _allocationDraft.reserve = _reserveDraft;
    } else {
        _reserveDraft = CLBValidReservePercentForMask(lround(sender.doubleValue), _workdayDraftMask);
        _allocationDraft = CLBScaleAllocationToReserve(_allocationDraft, _reserveDraft);
    }
    [self updatePlanControls];
    [_panel makeFirstResponder:sender.enabled ? sender : nil];
}

- (void)clearAllWorkdaysDraft:(id)sender {
    (void)sender;
    NSUInteger shownMask = _hasPlanningDraft ? _workdayDraftMask : _workdayMask;
    if (CLBWorkdayCount(shownMask) == 0) return;
    [self beginPlanningDraftIfNeeded];
    _workdayDraftMask = 0;
    _allocationDraft.workdayMask = 0;
    _allocationDraft.segmentCount = 0;
    for (NSInteger index = 0; index < 7; index++) {
        _allocationDraft.dayLevels[index] = 0;
        _allocationDraft.dayQuotas[index] = 0.0;
    }
    [self updatePlanControls];
    [_panel makeFirstResponder:nil];
}

- (void)setAllWorkdaysMediumDraft:(id)sender {
    (void)sender;
    [self beginPlanningDraftIfNeeded];
    NSInteger clampedReserve = CLBValidReservePercentForMask(_reserveDraft, CLBAllWorkdaysMask);
    _reserveDraft = clampedReserve;
    _workdayDraftMask = CLBAllWorkdaysMask;
    CLBAllocation medium = CLBDefaultAllocationForMask(7, clampedReserve, CLBAllWorkdaysMask);
    for (NSInteger index = 0; index < 7; index++) medium.dayLevels[index] = 2;
    _allocationDraft = medium;
    [self updatePlanControls];
    [_panel makeFirstResponder:nil];
}

- (void)showReuseWorkdaysMenu:(id)sender {
    (void)sender;
    if (!_reuseWorkdaysButton) return;
    BOOL english = CLBIsEnglish(self.preferences);
    NSMenu *menu = [[NSMenu alloc] initWithTitle:english ? @"Copy settings from another model" : @"复用其他模型设置"];
    menu.autoenablesItems = NO;
    CLBProviderID currentID = _contextProviderID ?: CLBProviderIDCodex;
    for (CLBProviderContext *context in self.providerRegistry.contexts) {
        if ([context.provider.providerID isEqualToString:currentID]) continue;
        [context initializePlanningIfNeeded];
        CLBAllocation source = context.statePtr->allocation;
        BOOL valid = CLBAllocationIsValid(source);
        NSString *title = valid
            ? [NSString stringWithFormat:english ? @"%@ · %ld days · Reserve %.0f%%" : @"%@ · %ld 天 · 保留 %.0f%%",
                context.provider.displayName, (long)CLBWorkdayCount(source.workdayMask), source.reserve]
            : [NSString stringWithFormat:english ? @"%@ · No settings to copy" : @"%@ · 暂无可复用设置", context.provider.displayName];
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title
                                                      action:@selector(applyReusedWorkdaysFromMenuItem:)
                                               keyEquivalent:@""];
        item.target = self;
        item.representedObject = context.provider.providerID;
        item.enabled = valid;
        [menu addItem:item];
    }
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *hint = [[NSMenuItem alloc] initWithTitle:english
        ? @"Copies workdays, reserve, and daily levels" : @"复制工作日、保留额度与每日档位"
                                                  action:nil
                                           keyEquivalent:@""];
    hint.enabled = NO;
    [menu addItem:hint];
    [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, -4) inView:_reuseWorkdaysButton];
}

- (void)applyReusedWorkdaysFromMenuItem:(NSMenuItem *)item {
    CLBProviderID providerID = item.representedObject;
    if (![providerID isKindOfClass:NSString.class]) return;
    [self applyReusedWorkdaysFromProviderID:providerID];
}

- (void)applyReusedWorkdaysFromProviderID:(CLBProviderID)providerID {
    if (providerID.length == 0 || [providerID isEqualToString:_contextProviderID]) return;
    CLBProviderContext *context = [self.providerRegistry contextForID:providerID];
    if (!context) return;
    [context initializePlanningIfNeeded];
    CLBAllocation source = context.statePtr->allocation;
    if (!CLBAllocationIsValid(source)) return;
    [self beginPlanningDraftIfNeeded];
    _allocationDraft = source;
    _workdayDraftMask = source.workdayMask;
    _reserveDraft = CLBValidReservePercentForMask((NSInteger)llround(source.reserve), source.workdayMask);
    [self updatePlanControls];
    [_panel makeFirstResponder:nil];
}

- (void)changeWorkday:(NSButton *)sender {
    [self setWorkdayLevelFromStep:sender direction:0];
}

- (void)increaseWorkdayLevel:(NSButton *)sender {
    [self setWorkdayLevelFromStep:sender direction:1];
}

- (void)decreaseWorkdayLevel:(NSButton *)sender {
    [self setWorkdayLevelFromStep:sender direction:-1];
}

- (void)setWorkdayLevelFromStep:(NSButton *)sender direction:(NSInteger)direction {
    NSInteger day = sender.tag - 1;
    CLBAllocation shown = _hasPlanningDraft ? _allocationDraft : _allocation;
    NSInteger nextLevel = direction == 0 ? shown.dayLevels[day] : shown.dayLevels[day] + direction;
    nextLevel = MIN(3, MAX(0, nextLevel));
    if (nextLevel == shown.dayLevels[day]) return;
    if (nextLevel == 0 && CLBWorkdayCount(shown.workdayMask) <= 1) {
        [_panel makeFirstResponder:sender];
        [self showPlanNotice:@"至少保留 1 个有额度的日期"];
        return;
    }
    [self beginPlanningDraftIfNeeded];
    _allocationDraft = CLBSetDayLevelInAllocation(_allocationDraft, day, nextLevel);
    _workdayDraftMask = _allocationDraft.workdayMask;
    NSInteger clampedReserve = CLBValidReservePercentForMask(_reserveDraft, _workdayDraftMask);
    if (clampedReserve != _reserveDraft) {
        _reserveDraft = clampedReserve;
        _allocationDraft = CLBScaleAllocationToReserve(_allocationDraft, _reserveDraft);
        [self showPlanNotice:[NSString stringWithFormat:
            @"有额度日期减少至 %ld 天，保留额度上限调整为 %ld%%",
            (long)_allocationDraft.segmentCount, (long)_reserveDraft]];
    }
    [self updatePlanControls];
    [_panel makeFirstResponder:sender.enabled ? sender : nil];
}

- (void)confirmPlanningDraft:(id)sender {
    (void)sender;
    if (!_hasPlanningDraft) return;
    if (CLBWorkdayCount(_workdayDraftMask) == 0) return;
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
    BOOL changed = !CLBAllocationsEqual(_allocationDraft, _allocation);
    _hasPlanningDraft = NO;
    _planningDraftOfficialIdentity = nil;
    if (changed) {
        _planNoticeGeneration += 1;
        _planNotice.hidden = YES;
        _planNotice.stringValue = @"";
        _planNotice.accessibilityLabel = @"";
        _workdayMask = nextMask;
        _segmentCount = CLBWorkdayCount(nextMask);
        _reservePreference = nextReserve;
        _allocation = _allocationDraft;
        _initialAllocation = CLBDefaultAllocationForMask(_segmentCount, nextReserve, nextMask);
        NSUserDefaults *defaults = self.planPreferences;
        CLBPersistSchedulePolicy(defaults, nextMask);
        [defaults setInteger:nextReserve forKey:CLBReservePercentDefaultsKey];
        if (_hasCachedQuota) {
            CLBPlanState state = { .initial = _initialAllocation, .active = _allocation };
            CLBPersistPlanState(defaults, state, _cachedCycleIdentity, nextReserve);
            [self updateStatus];
        }
        [self updatePlanControls];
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
    _allocationDraft = _allocation;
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
    [_settingsPopover close];
    _settingsMenuOpen = NO;
    [_settingsMenu cancelTracking];
    [self restoreRefreshButton];
    [_panel orderOut:nil];
    [self removePanelEventMonitors];
}

- (void)toggleBalanceHelp:(id)sender {
    (void)sender;
    if (_helpPopover.shown) {
        [_helpPopover close];
        return;
    }
    if (!_hasCachedQuota) return;
    NSString *description = CLBBalanceHelpTextLocalized(
        CLBMakePlan(_cachedUsedPercent, _cachedCurrentPeriod, _allocation), CLBIsEnglish(self.preferences)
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
        _helpCloseButton.toolTip = @"关闭";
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
    if (_settingsPopover && notification.object == _settingsPopover) {
        _settingsMenuOpen = NO;
        _settingsPopoverClosedAt = NSDate.date.timeIntervalSinceReferenceDate;
        return;
    }
    if (_helpPopover && notification.object == _helpPopover) {
        _todayHelpButton.accessibilityExpanded = NO;
    }
}

- (void)showPanel {
    BOOL switchedProvider = [self switchAwayFromHiddenPanelProvider];
    [self syncProviderControl];
    if (switchedProvider) {
        if (_hasCachedQuota) [self updateStatus];
        else [self showUnavailableStatus];
    }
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


@end
