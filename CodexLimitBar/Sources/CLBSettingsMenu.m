#import "CLBSettingsMenu.h"
#import "CLBWebMenuDelegateInternal.h"

static const CGFloat CLBSettingsPopoverWidth = 256.0;
static const CGFloat CLBSettingsPopoverHeight = 448.0;
static const CGFloat CLBSettingsPopoverPadding = 12.0;
static const CGFloat CLBSettingsPopoverContentWidth = CLBSettingsPopoverWidth - 2.0 * CLBSettingsPopoverPadding;
static const CGFloat CLBSettingsPopoverRight = CLBSettingsPopoverWidth - CLBSettingsPopoverPadding;

NSColor *CLBAgentColor(NSInteger index) {
    NSColor *base;
    switch (index) {
        case 0: base = [NSColor colorWithSRGBRed:0x10/255.0 green:0xA3/255.0 blue:0x7F/255.0 alpha:1]; break;
        case 1: base = NSColor.systemGreenColor; break;
        case 2: base = [NSColor colorWithSRGBRed:0x42/255.0 green:0x85/255.0 blue:0xF4/255.0 alpha:1]; break;
        case 3: base = NSColor.systemIndigoColor; break;
        case 4: base = NSColor.systemPurpleColor; break;
        case 5: base = [NSColor colorWithSRGBRed:0xD9/255.0 green:0x77/255.0 blue:0x57/255.0 alpha:1]; break;
        case 6: base = NSColor.systemPinkColor; break;
        case 7: return NSColor.labelColor;
        default: return CLBAgentColor(0);
    }
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        __block NSColor *color;
        [appearance performAsCurrentDrawingAppearance:^{
            color = (index == 0 || index == 2 || index == 5) ? base :
                [[base colorUsingColorSpace:NSColorSpace.sRGBColorSpace] blendedColorWithFraction:0.18
                ofColor:[NSColor.labelColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]];
        }];
        return color;
    }];
}

NSImage *CLBAgentColorSwatchImage(NSInteger index) {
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

static NSArray<NSString *> *CLBAgentColorNames(void) {
    return @[@"青绿", @"翠绿", @"天蓝", @"靛蓝", @"紫色", @"橙色", @"粉红", @"跟随系统"];
}

static NSString *CLBAgentColorName(NSInteger index) {
    NSArray<NSString *> *names = CLBAgentColorNames();
    if (index < 0 || index > 7) return names.lastObject;
    return names[(NSUInteger)index];
}

static NSArray<NSNumber *> *CLBAgentColorOrderForProvider(NSInteger provider) {
    NSArray<NSArray<NSNumber *> *> *orders = @[
        @[@0, @1, @2, @3, @4, @5, @6, @7],
        @[@2, @3, @4, @0, @1, @5, @6, @7],
        @[@5, @0, @1, @2, @3, @4, @6, @7],
    ];
    if (provider < 0 || provider > 2) return orders.firstObject;
    return orders[(NSUInteger)provider];
}

static NSInteger CLBSettingsSenderTag(id sender) {
    if ([sender isKindOfClass:NSMenuItem.class]) return ((NSMenuItem *)sender).tag;
    if ([sender isKindOfClass:NSControl.class]) return ((NSControl *)sender).tag;
    return 0;
}

static CLBStatusQuotaMode CLBSettingsQuotaModeFromSender(id sender) {
    if ([sender isKindOfClass:NSSegmentedControl.class]) {
        return ((NSSegmentedControl *)sender).selectedSegment == 1
            ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
    }
    return CLBSettingsSenderTag(sender) == CLBStatusQuotaModeFiveHour
        ? CLBStatusQuotaModeFiveHour : CLBStatusQuotaModeDaily;
}

static NSRect CLBTakeSettingsRow(NSRect *cursor, CGFloat x, CGFloat width, CGFloat height) {
    cursor->origin.y -= height;
    return NSMakeRect(x, cursor->origin.y, width, height);
}

@interface CLBSettingsPopoverContentView : NSView
@end

@implementation CLBSettingsPopoverContentView
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    [NSColor.windowBackgroundColor setFill];
    NSRectFill(self.bounds);
}
@end

@interface CLBColorDotButton : NSButton
@end

@implementation CLBColorDotButton
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSImage *swatch = self.image;
    if (swatch) {
        NSRect imageRect = NSMakeRect(NSMidX(self.bounds) - 6.0, NSMidY(self.bounds) - 6.0, 12.0, 12.0);
        [swatch drawInRect:imageRect
                  fromRect:NSZeroRect
                 operation:NSCompositingOperationSourceOver
                  fraction:1.0
            respectFlipped:YES
                     hints:nil];
    }
    if (self.state == NSControlStateValueOn) {
        NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:
            NSInsetRect(self.bounds, 0.75, 0.75)];
        [NSColor.controlAccentColor setStroke];
        ring.lineWidth = 1.5;
        [ring stroke];
    }
}
@end

@implementation CLBWebMenuDelegate (SettingsMenu)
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
    _settingsMenu.autoenablesItems = NO;
    if (_providerRotateInterval <= 0.0) {
        _providerRotateInterval = CLBLoadProviderRotateInterval(self.preferences);
    }

    // 1. 显示模型
    [_settingsMenu addItem:[self sectionHeaderItemWithTitle:@"显示模型"]];
    _showCodexItem = [[NSMenuItem alloc] initWithTitle:@"显示 Codex"
                                                action:@selector(toggleVisibleProvider:)
                                         keyEquivalent:@""];
    _showCodexItem.target = self;
    _showCodexItem.tag = CLBVisibleProviderCodex;
    [_settingsMenu addItem:_showCodexItem];

    _showGeminiItem = [[NSMenuItem alloc] initWithTitle:@"显示 Gemini"
                                                 action:@selector(toggleVisibleProvider:)
                                          keyEquivalent:@""];
    _showGeminiItem.target = self;
    _showGeminiItem.tag = CLBVisibleProviderGemini;
    [_settingsMenu addItem:_showGeminiItem];

    _showClaudeItem = [[NSMenuItem alloc] initWithTitle:@"显示 Claude"
        action:@selector(toggleVisibleProvider:) keyEquivalent:@""];
    _showClaudeItem.target = self;
    _showClaudeItem.tag = CLBVisibleProviderClaude;
    [_settingsMenu addItem:_showClaudeItem];

    _showClaudeThirdPartyItem = [[NSMenuItem alloc] initWithTitle:@"显示第三方 Claude"
        action:@selector(toggleVisibleProvider:) keyEquivalent:@""];
    _showClaudeThirdPartyItem.target = self;
    _showClaudeThirdPartyItem.tag = CLBVisibleProviderClaudeThirdParty;

    _trackThirdPartyItem = [[NSMenuItem alloc] initWithTitle:@"追踪 Gemini 中的第三方 Claude" action:@selector(toggleThirdParty:) keyEquivalent:@""];
    _trackThirdPartyItem.target = self;
    [_settingsMenu addItem:_trackThirdPartyItem];

    _dualSplitItem = [[NSMenuItem alloc] initWithTitle:@"多模型：同屏"
                                                action:@selector(selectDualLayout:)
                                         keyEquivalent:@""];
    _dualSplitItem.target = self;
    _dualSplitItem.tag = CLBStatusProviderSplitRing;
    [_settingsMenu addItem:_dualSplitItem];

    _dualRotateItem = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:
                                                         @"多模型：定时轮转（每 %.0f 秒）",
                                                         _providerRotateInterval]
                                                 action:@selector(selectDualLayout:)
                                          keyEquivalent:@""];
    _dualRotateItem.target = self;
    _dualRotateItem.tag = CLBStatusProviderRotate;
    [_settingsMenu addItem:_dualRotateItem];

    _rotateIntervalItem = [[NSMenuItem alloc] initWithTitle:@""
                                                     action:nil
                                              keyEquivalent:@""];
    NSMenu *rotateIntervalMenu = [NSMenu new];
    rotateIntervalMenu.autoenablesItems = NO;
    for (NSNumber *seconds in CLBProviderRotateIntervalChoices()) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"%.0f 秒",
                                                              seconds.doubleValue]
            action:@selector(selectRotateInterval:) keyEquivalent:@""];
        item.target = self;
        item.tag = seconds.integerValue;
        [rotateIntervalMenu addItem:item];
    }
    _rotateIntervalItem.submenu = rotateIntervalMenu;
    [_settingsMenu addItem:_rotateIntervalItem];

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
    NSMenuItem *claudeParent = [[NSMenuItem alloc] initWithTitle:@"Claude 显示（含第三方）" action:nil keyEquivalent:@""];
    NSMenu *claudeQuotaMenu = [NSMenu new];
    _claudeDailyStatusItem = [[NSMenuItem alloc] initWithTitle:@"日额度" action:@selector(selectClaudeStatusQuota:) keyEquivalent:@""];
    _claudeFiveHourStatusItem = [[NSMenuItem alloc] initWithTitle:@"5h 额度" action:@selector(selectClaudeStatusQuota:) keyEquivalent:@""];
    _claudeDailyStatusItem.target = self; _claudeDailyStatusItem.tag = CLBStatusQuotaModeDaily;
    _claudeFiveHourStatusItem.target = self; _claudeFiveHourStatusItem.tag = CLBStatusQuotaModeFiveHour;
    [claudeQuotaMenu addItem:_claudeDailyStatusItem]; [claudeQuotaMenu addItem:_claudeFiveHourStatusItem];
    claudeParent.submenu = claudeQuotaMenu; [_settingsMenu addItem:claudeParent];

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

    NSArray *names = CLBAgentColorNames();
    NSArray *orders = @[@[@0, @1, @2, @3, @4, @5, @6, @7], @[@2, @3, @4, @0, @1, @5, @6, @7], @[@5, @0, @1, @2, @3, @4, @6, @7]];
    NSArray *keys = @[CLBCodexColorDefaultsKey, CLBGeminiColorDefaultsKey, CLBClaudeColorDefaultsKey];
    NSArray *titles = @[@"Codex 色调", @"Gemini 色调", @"Claude (3P) 色调"];
    for (NSInteger provider = 0; provider < 3; provider++) {
        NSMenuItem *parent = [[NSMenuItem alloc] initWithTitle:titles[provider]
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
        if (provider == 0) _codexColorMenu = submenu; else if (provider == 1) _geminiColorMenu = submenu; else _claudeColorMenu = submenu;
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
    [self updateRotateIntervalMenu];
    [self updateProviderMenu];
    [self updateAgentColorMenus];
    [self buildSettingsPopover];
    [self syncSettingsPopover];
}

- (void)buildSettingsPopover {
    if (_settingsPopover) return;
    NSViewController *controller = [NSViewController new];
    CLBSettingsPopoverContentView *content = [[CLBSettingsPopoverContentView alloc]
        initWithFrame:NSMakeRect(0.0, 0.0, CLBSettingsPopoverWidth, CLBSettingsPopoverHeight)];
    controller.view = content;
    controller.preferredContentSize = content.frame.size;

    NSTextField * (^sectionLabel)(NSString *, NSRect) = ^NSTextField *(NSString *title, NSRect frame) {
        NSTextField *label = [NSTextField labelWithString:title];
        label.frame = frame;
        label.font = [NSFont systemFontOfSize:11.0 weight:NSFontWeightSemibold];
        label.textColor = NSColor.secondaryLabelColor;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        [content addSubview:label];
        return label;
    };
    NSTextField * (^rowLabel)(NSString *, NSRect) = ^NSTextField *(NSString *title, NSRect frame) {
        NSTextField *label = [NSTextField labelWithString:title];
        label.frame = frame;
        label.font = [NSFont systemFontOfSize:12.0 weight:NSFontWeightRegular];
        label.textColor = NSColor.labelColor;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        [content addSubview:label];
        return label;
    };

    NSRect cursor = NSMakeRect(0.0, CLBSettingsPopoverHeight, 0.0, 0.0);
    cursor.origin.y -= CLBSettingsPopoverPadding;

    // 分区 1：显示模型
    sectionLabel(@"显示模型", CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 14.0));
    cursor.origin.y -= 6.0;

    NSArray<NSString *> *providerTitles = @[@"Codex", @"Gemini", @"Claude"];
    NSRect providerRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 20.0);
    for (NSInteger index = 0; index < 3; index++) {
        NSButton *checkbox = [NSButton checkboxWithTitle:providerTitles[index]
                                                  target:self
                                                  action:@selector(toggleVisibleProvider:)];
        checkbox.frame = NSMakeRect(CLBSettingsPopoverPadding + (CGFloat)index * 79.0,
            providerRow.origin.y, 74.0, 20.0);
        checkbox.tag = (NSInteger)(1 << index);
        checkbox.font = [NSFont systemFontOfSize:12.0];
        checkbox.accessibilityLabel = [NSString stringWithFormat:@"显示 %@", providerTitles[index]];
        checkbox.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.settings.provider.%ld",
                                            (long)index];
        [content addSubview:checkbox];
        if (index == 0) _popoverCodexCheckbox = checkbox;
        else if (index == 1) _popoverGeminiCheckbox = checkbox;
        else _popoverClaudeCheckbox = checkbox;
    }
    cursor.origin.y -= 6.0;

    NSRect trackRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 20.0);
    _popoverTrackThirdPartyCheckbox = [NSButton checkboxWithTitle:@"追踪 Gemini 中的第三方 Claude"
                                                           target:self
                                                           action:@selector(toggleThirdParty:)];
    _popoverTrackThirdPartyCheckbox.frame = NSMakeRect(CLBSettingsPopoverPadding,
        trackRow.origin.y, CLBSettingsPopoverContentWidth, 20.0);
    _popoverTrackThirdPartyCheckbox.font = [NSFont systemFontOfSize:12.0];
    _popoverTrackThirdPartyCheckbox.accessibilityLabel = @"追踪 Gemini 中的第三方 Claude";
    _popoverTrackThirdPartyCheckbox.accessibilityIdentifier = @"Huazhou.settings.trackThirdParty";
    [content addSubview:_popoverTrackThirdPartyCheckbox];
    cursor.origin.y -= 8.0;

    NSRect layoutRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 24.0);
    rowLabel(@"多模型", NSMakeRect(CLBSettingsPopoverPadding, layoutRow.origin.y + 3.0, 84.0, 18.0));
    _popoverLayoutControl = [[NSSegmentedControl alloc] initWithFrame:
        NSMakeRect(CLBSettingsPopoverRight - 140.0, layoutRow.origin.y, 140.0, 24.0)];
    _popoverLayoutControl.segmentCount = 2;
    [_popoverLayoutControl setLabel:@"同屏" forSegment:0];
    [_popoverLayoutControl setLabel:@"定时轮转" forSegment:1];
    [_popoverLayoutControl setWidth:70.0 forSegment:0];
    [_popoverLayoutControl setWidth:70.0 forSegment:1];
    _popoverLayoutControl.segmentStyle = NSSegmentStyleTexturedRounded;
    _popoverLayoutControl.trackingMode = NSSegmentSwitchTrackingSelectOne;
    _popoverLayoutControl.target = self;
    _popoverLayoutControl.action = @selector(selectDualLayout:);
    _popoverLayoutControl.accessibilityLabel = @"多模型布局";
    _popoverLayoutControl.toolTip = @"开启多个模型后可切换";
    _popoverLayoutControl.accessibilityIdentifier = @"Huazhou.settings.layout";
    [content addSubview:_popoverLayoutControl];
    cursor.origin.y -= 6.0;

    NSRect intervalRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 24.0);
    rowLabel(@"轮换间隔", NSMakeRect(CLBSettingsPopoverPadding, intervalRow.origin.y + 3.0, 84.0, 18.0));
    _popoverRotateIntervalPopUp = [[NSPopUpButton alloc] initWithFrame:
        NSMakeRect(CLBSettingsPopoverRight - 100.0, intervalRow.origin.y, 100.0, 24.0)
        pullsDown:NO];
    _popoverRotateIntervalPopUp.font = [NSFont systemFontOfSize:12.0];
    for (NSNumber *seconds in CLBProviderRotateIntervalChoices()) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"%.0f 秒",
                                                              seconds.doubleValue]
                                                      action:nil keyEquivalent:@""];
        item.tag = seconds.integerValue;
        [_popoverRotateIntervalPopUp.menu addItem:item];
    }
    _popoverRotateIntervalPopUp.target = self;
    _popoverRotateIntervalPopUp.action = @selector(selectRotateInterval:);
    _popoverRotateIntervalPopUp.accessibilityLabel = @"轮换间隔";
    _popoverRotateIntervalPopUp.accessibilityIdentifier = @"Huazhou.settings.rotateInterval";
    [content addSubview:_popoverRotateIntervalPopUp];
    cursor.origin.y -= 10.0;

    NSBox *firstSeparator = [[NSBox alloc] initWithFrame:CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 1.0)];
    firstSeparator.boxType = NSBoxSeparator;
    [content addSubview:firstSeparator];
    cursor.origin.y -= 10.0;

    // 分区 2：额度口径
    sectionLabel(@"额度口径", CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 14.0));
    cursor.origin.y -= 6.0;

    NSArray<NSString *> *quotaTitles = @[@"Codex", @"Gemini", @"Claude"];
    SEL quotaActions[] = {@selector(selectStatusQuota:), @selector(selectGeminiStatusQuota:),
        @selector(selectClaudeStatusQuota:)};
    for (NSInteger index = 0; index < 3; index++) {
        NSRect row = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
            CLBSettingsPopoverContentWidth, 24.0);
        rowLabel(quotaTitles[index], NSMakeRect(CLBSettingsPopoverPadding, row.origin.y + 3.0, 84.0, 18.0));
        NSSegmentedControl *control = [[NSSegmentedControl alloc] initWithFrame:
            NSMakeRect(CLBSettingsPopoverRight - 140.0, row.origin.y, 140.0, 24.0)];
        control.segmentCount = 2;
        [control setLabel:@"日额度" forSegment:0];
        [control setLabel:@"5h" forSegment:1];
        [control setWidth:70.0 forSegment:0];
        [control setWidth:70.0 forSegment:1];
        control.segmentStyle = NSSegmentStyleTexturedRounded;
        control.trackingMode = NSSegmentSwitchTrackingSelectOne;
        control.target = self;
        control.action = quotaActions[index];
        control.accessibilityLabel = [NSString stringWithFormat:@"%@ 额度口径", quotaTitles[index]];
        control.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.settings.quota.%ld",
                                           (long)index];
        [content addSubview:control];
        if (index == 0) _popoverCodexQuotaControl = control;
        else if (index == 1) _popoverGeminiQuotaControl = control;
        else _popoverClaudeQuotaControl = control;
        if (index < 2) cursor.origin.y -= 6.0;
    }
    cursor.origin.y -= 10.0;

    NSBox *secondSeparator = [[NSBox alloc] initWithFrame:CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 1.0)];
    secondSeparator.boxType = NSBoxSeparator;
    [content addSubview:secondSeparator];
    cursor.origin.y -= 10.0;

    // 分区 3：外观与配色
    sectionLabel(@"外观与配色", CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 14.0));
    cursor.origin.y -= 6.0;

    NSRect styleRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 24.0);
    rowLabel(@"样式", NSMakeRect(CLBSettingsPopoverPadding, styleRow.origin.y + 3.0, 84.0, 18.0));
    _popoverStyleControl = [[NSSegmentedControl alloc] initWithFrame:
        NSMakeRect(CLBSettingsPopoverRight - 140.0, styleRow.origin.y, 140.0, 24.0)];
    _popoverStyleControl.segmentCount = 2;
    [_popoverStyleControl setLabel:@"电池" forSegment:0];
    [_popoverStyleControl setLabel:@"环形" forSegment:1];
    [_popoverStyleControl setWidth:70.0 forSegment:0];
    [_popoverStyleControl setWidth:70.0 forSegment:1];
    _popoverStyleControl.segmentStyle = NSSegmentStyleTexturedRounded;
    _popoverStyleControl.trackingMode = NSSegmentSwitchTrackingSelectOne;
    _popoverStyleControl.target = self;
    _popoverStyleControl.action = @selector(selectStatusDisplayMode:);
    _popoverStyleControl.accessibilityLabel = @"状态栏样式";
    _popoverStyleControl.accessibilityIdentifier = @"Huazhou.settings.style";
    [content addSubview:_popoverStyleControl];
    cursor.origin.y -= 6.0;

    NSRect colorModeRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 24.0);
    rowLabel(@"色彩", NSMakeRect(CLBSettingsPopoverPadding, colorModeRow.origin.y + 3.0, 84.0, 18.0));
    _popoverColorModeControl = [[NSSegmentedControl alloc] initWithFrame:
        NSMakeRect(CLBSettingsPopoverRight - 140.0, colorModeRow.origin.y, 140.0, 24.0)];
    _popoverColorModeControl.segmentCount = 2;
    [_popoverColorModeControl setLabel:@"彩色" forSegment:0];
    [_popoverColorModeControl setLabel:@"纯白" forSegment:1];
    [_popoverColorModeControl setWidth:70.0 forSegment:0];
    [_popoverColorModeControl setWidth:70.0 forSegment:1];
    _popoverColorModeControl.segmentStyle = NSSegmentStyleTexturedRounded;
    _popoverColorModeControl.trackingMode = NSSegmentSwitchTrackingSelectOne;
    _popoverColorModeControl.target = self;
    _popoverColorModeControl.action = @selector(selectMonochromeMode:);
    _popoverColorModeControl.accessibilityLabel = @"状态栏色彩";
    _popoverColorModeControl.accessibilityIdentifier = @"Huazhou.settings.colorMode";
    [content addSubview:_popoverColorModeControl];
    cursor.origin.y -= 8.0;

    NSArray<NSString *> *colorTitles = @[@"Codex", @"Gemini", @"Claude (3P)"];
    for (NSInteger provider = 0; provider < 3; provider++) {
        NSRect row = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
            CLBSettingsPopoverContentWidth, 20.0);
        rowLabel(colorTitles[provider], NSMakeRect(CLBSettingsPopoverPadding,
            row.origin.y + 1.0, 78.0, 18.0));
        NSMutableArray<NSButton *> *buttons = [NSMutableArray arrayWithCapacity:8];
        NSArray<NSNumber *> *order = CLBAgentColorOrderForProvider(provider);
        for (NSInteger position = 0; position < 8; position++) {
            NSInteger colorIndex = order[(NSUInteger)position].integerValue;
            CLBColorDotButton *dot = [[CLBColorDotButton alloc] initWithFrame:
                NSMakeRect(CLBSettingsPopoverPadding + 80.0 + (CGFloat)position * 19.0,
                           row.origin.y + 1.5, 17.0, 17.0)];
            [dot setButtonType:NSButtonTypeToggle];
            dot.bordered = NO;
            dot.title = @"";
            dot.image = CLBAgentColorSwatchImage(colorIndex);
            dot.tag = colorIndex;
            dot.target = self;
            dot.action = @selector(selectPopoverAgentColor:);
            dot.toolTip = [NSString stringWithFormat:@"%@：%@", colorTitles[provider],
                           CLBAgentColorName(colorIndex)];
            dot.accessibilityLabel = [NSString stringWithFormat:@"%@ 色调：%@",
                                      colorTitles[provider], CLBAgentColorName(colorIndex)];
            dot.accessibilityIdentifier = [NSString stringWithFormat:
                @"Huazhou.settings.color.%ld.%ld", (long)provider, (long)colorIndex];
            [content addSubview:dot];
            [buttons addObject:dot];
        }
        if (provider == 0) _popoverCodexColorButtons = buttons;
        else if (provider == 1) _popoverGeminiColorButtons = buttons;
        else _popoverClaudeColorButtons = buttons;
        if (provider < 2) cursor.origin.y -= 4.0;
    }

    _settingsPopover = [NSPopover new];
    _settingsPopover.behavior = NSPopoverBehaviorTransient;
    _settingsPopover.delegate = self;
    _settingsPopover.contentViewController = controller;
    _settingsPopover.animates = YES;
}

- (void)syncSettingsPopover {
    if (!_settingsPopover) return;
    [self updateProviderMenu];
    [self updateRotateIntervalMenu];
    [self updateStatusMenu];
    [self updateStatusDisplayMenu];
    [self updateAgentColorMenus];

    BOOL codex = (_visibleProviderMask & CLBVisibleProviderCodex) != 0;
    BOOL gemini = (_visibleProviderMask & CLBVisibleProviderGemini) != 0;
    BOOL claude = (_visibleProviderMask & CLBVisibleProviderClaude) != 0;
    NSInteger checkedCount = (codex ? 1 : 0) + (gemini ? 1 : 0) + (claude ? 1 : 0);
    _popoverCodexCheckbox.state = codex ? NSControlStateValueOn : NSControlStateValueOff;
    _popoverGeminiCheckbox.state = gemini ? NSControlStateValueOn : NSControlStateValueOff;
    _popoverClaudeCheckbox.state = claude ? NSControlStateValueOn : NSControlStateValueOff;
    _popoverCodexCheckbox.enabled = checkedCount > 1 || !codex;
    _popoverGeminiCheckbox.enabled = checkedCount > 1 || !gemini;
    _popoverClaudeCheckbox.enabled = checkedCount > 1 || !claude;
    _popoverTrackThirdPartyCheckbox.state =
        [self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]
        ? NSControlStateValueOn : NSControlStateValueOff;

    BOOL multi = !CLBProviderModeIsSingle(_statusProviderMode);
    _popoverLayoutControl.enabled = multi;
    _popoverLayoutControl.selectedSegment = _statusProviderMode == CLBStatusProviderRotate ? 1 : 0;
    _popoverRotateIntervalPopUp.enabled = YES;
    for (NSMenuItem *item in _popoverRotateIntervalPopUp.itemArray) {
        if (item.tag == (NSInteger)_providerRotateInterval) {
            [_popoverRotateIntervalPopUp selectItem:item];
            break;
        }
    }

    _popoverCodexQuotaControl.selectedSegment = _statusQuotaMode == CLBStatusQuotaModeFiveHour ? 1 : 0;
    _popoverGeminiQuotaControl.selectedSegment =
        _geminiStatusQuotaMode == CLBStatusQuotaModeFiveHour ? 1 : 0;
    _popoverClaudeQuotaControl.selectedSegment =
        _claudeStatusQuotaMode == CLBStatusQuotaModeFiveHour ? 1 : 0;
    _popoverStyleControl.selectedSegment = _statusDisplayMode == CLBStatusDisplayModeRing ? 1 : 0;
    _popoverColorModeControl.selectedSegment =
        [self.preferences boolForKey:CLBStatusMonochromeDefaultsKey] ? 1 : 0;

    NSArray<NSArray<NSButton *> *> *colorRows = @[
        _popoverCodexColorButtons, _popoverGeminiColorButtons, _popoverClaudeColorButtons,
    ];
    NSArray<NSString *> *colorTitles = @[@"Codex", @"Gemini", @"Claude (3P)"];
    for (NSInteger provider = 0; provider < 3; provider++) {
        NSInteger selected = [self agentColorForProvider:provider];
        for (NSButton *button in colorRows[(NSUInteger)provider]) {
            BOOL isSelected = button.tag == selected;
            button.state = isSelected ? NSControlStateValueOn : NSControlStateValueOff;
            button.accessibilityLabel = [NSString stringWithFormat:@"%@ 色调：%@%@",
                colorTitles[(NSUInteger)provider], CLBAgentColorName(button.tag),
                isSelected ? @"，已选中" : @""];
            [button setNeedsDisplay:YES];
        }
    }
}

- (NSInteger)agentColorForProvider:(NSInteger)provider {
    NSArray<NSString *> *keys = @[CLBCodexColorDefaultsKey, CLBGeminiColorDefaultsKey,
        CLBClaudeColorDefaultsKey];
    if (provider < 0 || provider > 2) return 0;
    NSString *key = keys[(NSUInteger)provider];
    if ([self.preferences objectForKey:key]) {
        NSInteger selected = [self.preferences integerForKey:key];
        if (selected >= 0 && selected <= 7) return selected;
    }
    return provider == 0 ? 0 : provider == 1 ? 2 : 5;
}

- (void)applyAgentColor:(NSInteger)color forKey:(NSString *)key {
    if ((![key isEqualToString:CLBCodexColorDefaultsKey]
         && ![key isEqualToString:CLBGeminiColorDefaultsKey]
         && ![key isEqualToString:CLBClaudeColorDefaultsKey])
        || color < 0 || color > 7) return;
    [self.preferences setInteger:color forKey:key];
    [self.preferences setBool:NO forKey:CLBStatusMonochromeDefaultsKey];
    [self updateAgentColorMenus];
    [self updateProviderStatus];
    [self updateWorkdayCalendar];
    [self syncSettingsPopover];
}

- (void)selectPopoverAgentColor:(NSButton *)sender {
    NSInteger provider = -1;
    if ([_popoverCodexColorButtons containsObject:sender]) provider = 0;
    else if ([_popoverGeminiColorButtons containsObject:sender]) provider = 1;
    else if ([_popoverClaudeColorButtons containsObject:sender]) provider = 2;
    if (provider < 0) return;
    NSArray<NSString *> *keys = @[CLBCodexColorDefaultsKey, CLBGeminiColorDefaultsKey,
        CLBClaudeColorDefaultsKey];
    [self applyAgentColor:sender.tag forKey:keys[(NSUInteger)provider]];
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
    [self syncSettingsPopover];
}

- (void)selectMonochromeMode:(id)sender {
    BOOL enabled = [sender isKindOfClass:NSSegmentedControl.class]
        ? ((NSSegmentedControl *)sender).selectedSegment == 1
        : CLBSettingsSenderTag(sender) == 1;
    [self.preferences setBool:enabled forKey:CLBStatusMonochromeDefaultsKey];
    [self updateMonochromeMenu];
    [self updateProviderStatus];
    [self syncSettingsPopover];
}

- (void)updateAgentColorMenus {
    [self updateMonochromeMenu];
    NSArray *menus = @[_codexColorMenu, _geminiColorMenu, _claudeColorMenu];
    NSArray *titles = @[@"Codex 色调", @"Gemini 色调", @"Claude (3P) 色调"];
    for (NSInteger provider = 0; provider < 3; provider++) {
        NSInteger selected = [self agentColorForProvider:provider];
        for (NSMenuItem *item in [menus[(NSUInteger)provider] itemArray]) {
            item.state = item.tag == selected ? NSControlStateValueOn : NSControlStateValueOff;
            item.image = CLBAgentColorSwatchImage(item.tag);
        }
        NSMenuItem *parentItem = [_settingsMenu itemWithTitle:titles[(NSUInteger)provider]];
        parentItem.image = CLBAgentColorSwatchImage(selected);
    }
}

- (void)selectAgentColor:(NSMenuItem *)sender {
    [self applyAgentColor:sender.tag forKey:sender.representedObject];
}

- (void)updateProviderMenu {
    BOOL multi = !CLBProviderModeIsSingle(_statusProviderMode);
    for (NSMenuItem *item in @[_showCodexItem, _showGeminiItem, _showClaudeItem, _showClaudeThirdPartyItem]) {
        BOOL checked = (_visibleProviderMask & item.tag) != 0;
        item.state = checked ? NSControlStateValueOn : NSControlStateValueOff;
        item.enabled = multi || !checked;
    }
    _trackThirdPartyItem.state = [self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey] ? NSControlStateValueOn : NSControlStateValueOff;
    _dualSplitItem.enabled = multi;
    _dualRotateItem.enabled = multi;
    _rotateIntervalItem.enabled = YES;
    _dualSplitItem.state = _statusProviderMode == CLBStatusProviderSplitRing
        ? NSControlStateValueOn : NSControlStateValueOff;
    _dualRotateItem.state = _statusProviderMode == CLBStatusProviderRotate
        ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)updateRotateIntervalMenu {
    _providerRotateInterval = CLBSanitizeProviderRotateInterval(_providerRotateInterval);
    _dualRotateItem.title = [NSString stringWithFormat:@"多模型：定时轮转（每 %.0f 秒）",
                             _providerRotateInterval];
    _rotateIntervalItem.title = [NSString stringWithFormat:@"轮换间隔（%.0f 秒）",
                                 _providerRotateInterval];
    _rotateIntervalItem.enabled = YES;
    for (NSMenuItem *item in _rotateIntervalItem.submenu.itemArray) {
        item.state = item.tag == (NSInteger)_providerRotateInterval
            ? NSControlStateValueOn : NSControlStateValueOff;
    }
}

- (void)applyRotateInterval:(NSTimeInterval)interval {
    _providerRotateInterval = CLBSanitizeProviderRotateInterval(interval);
    [self.preferences setInteger:(NSInteger)_providerRotateInterval
                          forKey:CLBRotateIntervalSecondsDefaultsKey];
    [self.preferences synchronize];
    [self updateRotateIntervalMenu];
    [self restartProviderTimer];
    [self syncSettingsPopover];
}

- (void)selectRotateInterval:(id)sender {
    NSTimeInterval interval = [sender isKindOfClass:NSPopUpButton.class]
        ? (NSTimeInterval)((NSPopUpButton *)sender).selectedItem.tag
        : (NSTimeInterval)CLBSettingsSenderTag(sender);
    if (interval != CLBSanitizeProviderRotateInterval(interval)) return;
    [self applyRotateInterval:interval];
}

- (void)applyVisibleProviderSelection {
    _statusProviderMode = CLBStatusProviderModeForMask(_visibleProviderMask, _dualLayoutMode);
    if (!(_visibleProviderMask & _statusTextProvider)) {
        _statusTextProvider = CLBNextVisibleProvider(_visibleProviderMask, 0);
    }
    [self.preferences setInteger:_statusProviderMode forKey:CLBStatusProviderModeDefaultsKey];
    [self switchAwayFromHiddenPanelProvider];
    [self syncProviderControl];
    [self updateProviderMenu];
    if (_statusProviderMode == CLBStatusProviderClaude) {
        NSInteger claudeSegment = [self panelSegmentForProviderID:CLBProviderIDClaude];
        if (_providerControl && claudeSegment != NSNotFound) {
            _providerControl.selectedSegment = claudeSegment;
            [self selectPanelProvider:_providerControl];
        }
        [self updateProviderStatus];
        return;
    }
    if (_statusProviderMode == CLBStatusProviderClaudeThirdParty) {
        if (![self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]) {
            [self.preferences setBool:YES forKey:CLBTrackGeminiThirdPartyDefaultsKey];
            [self updateProviderMenu];
        }
        [self refreshGeminiQuota];
    }
    if (_hasCachedQuota) [self updateStatus];
    else [self showUnavailableStatus];
}

- (void)toggleVisibleProvider:(id)sender {
    NSInteger tag = CLBSettingsSenderTag(sender);
    if (tag <= 0) return;
    CLBVisibleProvidersMask mask = _visibleProviderMask ^ (CLBVisibleProvidersMask)tag;
    if (!mask) {
        [self syncSettingsPopover];
        return;
    }
    _visibleProviderMask = mask;
    [self.preferences setInteger:mask forKey:CLBVisibleProvidersMaskDefaultsKey];
    [self applyVisibleProviderSelection];
    if (tag == CLBVisibleProviderClaude && (mask & CLBVisibleProviderClaude)) {
        CLBProviderState *claude = [self.providerRegistry contextForID:CLBProviderIDClaude].statePtr;
        if (!claude->hasCachedQuota) [self refreshClaudeQuota];
    }
    if (tag == CLBVisibleProviderClaudeThirdParty && (mask & CLBVisibleProviderClaudeThirdParty)) {
        if (![self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey]) {
            [self.preferences setBool:YES forKey:CLBTrackGeminiThirdPartyDefaultsKey];
            [self updateProviderMenu];
        }
        [self refreshGeminiQuota];
    }
    [self syncSettingsPopover];
}

- (void)selectDualLayout:(id)sender {
    NSInteger tag = [sender isKindOfClass:NSSegmentedControl.class]
        ? (((NSSegmentedControl *)sender).selectedSegment == 1
            ? CLBStatusProviderRotate : CLBStatusProviderSplitRing)
        : CLBSettingsSenderTag(sender);
    if (CLBProviderModeIsSingle(_statusProviderMode)) return;
    _dualLayoutMode = tag == CLBStatusProviderRotate
        ? CLBStatusProviderRotate : CLBStatusProviderSplitRing;
    [self.preferences setInteger:_dualLayoutMode forKey:CLBDualLayoutModeDefaultsKey];
    [self applyVisibleProviderSelection];
    [self syncSettingsPopover];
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
    _claudeDailyStatusItem.state = _claudeStatusQuotaMode == CLBStatusQuotaModeDaily ? NSControlStateValueOn : NSControlStateValueOff;
    _claudeFiveHourStatusItem.state = _claudeStatusQuotaMode == CLBStatusQuotaModeFiveHour ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)applyTrackThirdParty:(BOOL)enabled {
    [self.preferences setBool:enabled forKey:CLBTrackGeminiThirdPartyDefaultsKey];
    [self updateProviderMenu];
    if (_hasCachedQuota) [self updateStatus]; else [self showUnavailableStatus];
    [self syncSettingsPopover];
}

- (void)toggleThirdParty:(id)sender {
    BOOL enabled = [sender isKindOfClass:NSButton.class]
        ? ((NSButton *)sender).state == NSControlStateValueOn
        : ![self.preferences boolForKey:CLBTrackGeminiThirdPartyDefaultsKey];
    [self applyTrackThirdParty:enabled];
}

- (void)selectClaudeStatusQuota:(id)sender {
    _claudeStatusQuotaMode = CLBSettingsQuotaModeFromSender(sender);
    [self.preferences setInteger:_claudeStatusQuotaMode forKey:CLBClaudeStatusQuotaModeDefaultsKey];
    [self updateStatusMenu];
    [self updateProviderStatus];
    [self syncSettingsPopover];
}

- (void)selectGeminiStatusQuota:(id)sender {
    _geminiStatusQuotaMode = CLBSettingsQuotaModeFromSender(sender);
    [self.preferences setInteger:_geminiStatusQuotaMode forKey:CLBGeminiStatusQuotaModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusMenu];
    if (_hasCachedQuota) {
        [self updateStatus];
    } else {
        [self showUnavailableStatus];
    }
    [self syncSettingsPopover];
}

- (void)selectStatusQuota:(id)sender {
    _statusQuotaMode = CLBSettingsQuotaModeFromSender(sender);
    [self.preferences setInteger:_statusQuotaMode forKey:CLBStatusQuotaModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusMenu];
    if (_hasCachedQuota) {
        [self updateStatus];
    } else {
        [self showUnavailableStatus];
    }
    [self syncSettingsPopover];
}

- (void)updateStatusDisplayMenu {
    _batteryDisplayItem.state = _statusDisplayMode == CLBStatusDisplayModeBattery
        ? NSControlStateValueOn : NSControlStateValueOff;
    _ringDisplayItem.state = _statusDisplayMode == CLBStatusDisplayModeRing
        ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)selectStatusDisplayMode:(id)sender {
    _statusDisplayMode = [sender isKindOfClass:NSSegmentedControl.class]
        ? (((NSSegmentedControl *)sender).selectedSegment == 1
            ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery)
        : (CLBSettingsSenderTag(sender) == CLBStatusDisplayModeRing
            ? CLBStatusDisplayModeRing : CLBStatusDisplayModeBattery);
    [self.preferences setInteger:_statusDisplayMode forKey:CLBStatusDisplayModeDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusDisplayMenu];
    _statusContent.displayMode = _statusDisplayMode;
    _statusItem.length = _statusContent.requiredWidth;
    [_statusContent setNeedsDisplay:YES];
    if (_hasCachedQuota) [self updateAccessibility];
    [self updateProviderStatus];
    [self syncSettingsPopover];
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

- (void)showSettingsMenu:(id)sender {
    if (![sender isKindOfClass:NSButton.class]) return;
    if (!_settingsPopover) [self buildSettingsPopover];
    if (!_settingsPopover) return;
    NSButton *button = (NSButton *)sender;
    NSTimeInterval now = NSDate.date.timeIntervalSinceReferenceDate;
    BOOL recentlyClosed = _settingsPopoverClosedAt > 0.0
        && now - _settingsPopoverClosedAt >= 0.0
        && now - _settingsPopoverClosedAt < 0.25;
    if (_settingsPopover.shown || recentlyClosed) {
        if (_settingsPopover.shown) [_settingsPopover close];
        return;
    }
    [self syncSettingsPopover];
    _settingsMenuOpen = YES;
    [_settingsPopover showRelativeToRect:button.bounds
                                  ofView:button
                           preferredEdge:NSRectEdgeMaxY];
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


@end
