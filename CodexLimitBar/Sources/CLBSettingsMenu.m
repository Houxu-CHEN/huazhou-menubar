#import "CLBSettingsMenu.h"
#import "CLBWebMenuDelegateInternal.h"
#import "CLBLocalization.h"

static const CGFloat CLBSettingsPopoverWidth = 256.0;
static const CGFloat CLBSettingsPopoverHeight = 434.0;
static const CGFloat CLBSettingsPopoverPadding = 12.0;
static const CGFloat CLBSettingsPopoverContentWidth = CLBSettingsPopoverWidth - 2.0 * CLBSettingsPopoverPadding;
static const CGFloat CLBSettingsPopoverRight = CLBSettingsPopoverWidth - CLBSettingsPopoverPadding;

static NSDictionary<NSString *, NSString *> *CLBSettingsEnglishStrings(void) {
    return @{@"立即刷新": @"Refresh Now", @"显示模型": @"Models", @"显示 Codex": @"Show Codex",
        @"显示 Gemini": @"Show Gemini", @"显示 Claude": @"Show Claude", @"追踪 Gemini 中的第三方 Claude": @"Track third-party Claude in Gemini",
        @"多模型：同屏": @"Multiple models: Split", @"额度口径": @"Status Windows", @"日额度": @"Daily",
        @"设置": @"Settings", @"退出划粥": @"Quit Huazhou", @"多模型": @"Layout",
        @"同屏": @"Split", @"定时轮转": @"Rotate", @"轮换间隔": @"Rotation",
        @"外观与配色": @"Appearance", @"样式": @"Style", @"电池": @"Battery", @"环形": @"Ring",
        @"色彩": @"Color", @"彩色": @"Color", @"纯白": @"Mono", @"显示": @"Show",
        @"Codex 显示": @"Codex", @"Gemini 显示": @"Gemini", @"Claude 显示（含第三方）": @"Claude (including third-party)",
        @"Claude (3P)": @"3P Claude", @"青绿": @"Teal", @"翠绿": @"Green", @"天蓝": @"Sky Blue",
        @"靛蓝": @"Indigo", @"紫色": @"Purple", @"橙色": @"Orange", @"粉红": @"Pink", @"跟随系统": @"System",
        @"开启多个模型后可切换": @"Available when multiple models are enabled", @"秒": @"sec",
        @"5h 额度": @"5h quota", @"电池样式": @"Battery style", @"环形样式": @"Ring style",
        @"本周剩余": @"Weekly", @"5h 剩余": @"5h Left", @"今日剩余": @"Today",
        @"当前段剩余": @"Period", @"今日设定额度": @"Daily Cap", @"当前段设定额度": @"Period Cap",
        @"每日用量": @"Daily", @"清零": @"Clear", @"中额度": @"Med", @"复用 ▾": @"Copy ▾",
        @"保留额度": @"Reserve", @"取消": @"Cancel", @"确定": @"Apply", @"撤销再次规划": @"Undo",
        @"退出": @"Quit", @"保留 %.0f%%": @"Reserve %.0f%%", @"每日池 %.0f%%": @"Daily Pool %.0f%%",
        @"状态栏窗口": @"Status Windows", @"日": @"Day", @"周": @"Week",
        @"深色": @"dark",
        @"色调": @"tone", @"已选中": @"selected", @"周期": @"Cycle", @"第": @"Day ",
        @"每天": @"daily", @"当前段": @"current period", @"工作日": @"workday",
        @"保留区": @"reserve", @"危险超出": @"over plan", @"官方当前段": @"official current period",
        @"今天": @"today", @"额度": @"quota", @"剩余": @"left", @"设定": @"cap",
        @"档位": @"level", @"百分比": @"percent", @"刷新": @"refresh",
        @"显示第三方 Claude": @"Show third-party Claude", @"每": @"every ",
        @"复制": @"Copy", @"天": @"days", @"暂无可复用设置": @"No settings to copy",
        @"解释今日剩余异常": @"Explain an unusual daily balance",
        @"解释当前段剩余异常": @"Explain an unusual period balance",
        @"将每日用量草稿全部清零": @"Clear all daily quota values",
        @"将每日用量草稿一键设为中档": @"Set all daily quotas to medium",
        @"语言 / Language": @"Language", @"跟随系统 / System": @"System",
        @"倒计时": @"Remaining", @"正计时": @"Elapsed", @"倒计时 — · —": @"Remaining — · —",
        @"刷新额度和周期": @"Refresh quota data", @"清空本周每日配额": @"Clear daily quotas for this week",
        @"将本周 7 天一键设为中档": @"Set all seven days to medium",
        @"复用其他模型的每日配额设置": @"Copy daily quotas from another model",
        @"切换 5 小时倒计时 / 已用时长": @"Switch between time remaining and time elapsed",
        @"关闭": @"Close", @"正在刷新额度和周期": @"Refreshing quota data",
        @"刷新完成": @"Refresh complete", @"刷新失败，额度数据暂不可用": @"Refresh failed; quota data is unavailable",
        @"纯白模式": @"Monochrome mode", @"彩色模式": @"Color mode"};
}

static NSString *CLBSettingsTranslatedText(NSString *text, BOOL english) {
    NSDictionary<NSString *, NSString *> *translations = CLBSettingsEnglishStrings();
    if (english && [text hasSuffix:@" 秒"])
        return [text stringByReplacingOccurrencesOfString:@" 秒" withString:@" sec"];
    if (!english && [text hasSuffix:@" sec"])
        return [text stringByReplacingOccurrencesOfString:@" sec" withString:@" 秒"];
    if (english) {
        NSString *exact = translations[text];
        if (exact) return exact;
        NSMutableString *result = [text mutableCopy];
        NSArray<NSString *> *sources = [translations.allKeys sortedArrayUsingComparator:
            ^NSComparisonResult(NSString *left, NSString *right) {
                return left.length > right.length ? NSOrderedAscending
                    : left.length < right.length ? NSOrderedDescending : [left compare:right];
            }];
        for (NSString *source in sources) {
            NSString *translated = translations[source];
            if ([result containsString:source] && ![source containsString:@"%"])
                [result replaceOccurrencesOfString:source withString:translated
                                           options:0 range:NSMakeRange(0, result.length)];
        }
        return result;
    }
    for (NSString *source in translations) if ([translations[source] isEqualToString:text]) return source;
    return text;
}

static void CLBTranslateMenu(NSMenu *menu, BOOL english) {
    for (NSMenuItem *item in menu.itemArray) {
        item.title = CLBSettingsTranslatedText(item.title, english);
        item.toolTip = CLBSettingsTranslatedText(item.toolTip, english);
        if (item.submenu) CLBTranslateMenu(item.submenu, english);
    }
}

static void CLBTranslateSettingsView(NSView *view, BOOL english) {
    for (NSView *child in view.subviews) {
        if ([child isKindOfClass:NSPopUpButton.class]) {
            CLBTranslateMenu(((NSPopUpButton *)child).menu, english);
        }
        if ([child isKindOfClass:NSTextField.class]) {
            NSTextField *field = (NSTextField *)child;
            field.stringValue = CLBSettingsTranslatedText(field.stringValue, english);
            field.toolTip = CLBSettingsTranslatedText(field.toolTip, english);
        } else if ([child isKindOfClass:NSButton.class]) {
            NSButton *button = (NSButton *)child;
            if (button.imagePosition != NSImageOnly && button.title.length > 0) {
                button.title = CLBSettingsTranslatedText(button.title, english);
            }
            button.toolTip = CLBSettingsTranslatedText(button.toolTip, english);
            button.accessibilityLabel = CLBSettingsTranslatedText(button.accessibilityLabel, english);
        } else if ([child isKindOfClass:NSSegmentedControl.class]) {
            NSSegmentedControl *control = (NSSegmentedControl *)child;
            for (NSInteger i = 0; i < control.segmentCount; i++)
                [control setLabel:CLBSettingsTranslatedText([control labelForSegment:i], english) forSegment:i];
        }
        CLBTranslateSettingsView(child, english);
    }
}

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

@interface CLBStatusWindowCheckbox : NSButton
@property(nonatomic, copy) NSString *checkboxTitle;
@end

@implementation CLBStatusWindowCheckbox
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect box = NSMakeRect(0.0, floor((NSHeight(self.bounds) - 13.0) / 2.0), 13.0, 13.0);
    NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:box xRadius:3.0 yRadius:3.0];
    if (self.state == NSControlStateValueOn) {
        [NSColor.controlAccentColor setFill];
        [outline fill];
        NSBezierPath *tick = [NSBezierPath bezierPath];
        [tick moveToPoint:NSMakePoint(3.0, NSMinY(box) + 6.2)];
        [tick lineToPoint:NSMakePoint(5.5, NSMinY(box) + 3.7)];
        [tick lineToPoint:NSMakePoint(10.2, NSMinY(box) + 9.0)];
        tick.lineWidth = 1.6;
        tick.lineCapStyle = NSLineCapStyleRound;
        tick.lineJoinStyle = NSLineJoinStyleRound;
        [NSColor.whiteColor setStroke];
        [tick stroke];
    } else {
        [NSColor.controlBackgroundColor setFill];
        [outline fill];
        [NSColor.separatorColor setStroke];
        outline.lineWidth = 1.0;
        [outline stroke];
    }
    NSDictionary<NSAttributedStringKey, id> *attributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:12.0],
        NSForegroundColorAttributeName: self.enabled ? NSColor.labelColor : NSColor.disabledControlTextColor,
    };
    [self.checkboxTitle drawAtPoint:NSMakePoint(19.0, floor((NSHeight(self.bounds) - 14.0) / 2.0))
                     withAttributes:attributes];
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

    NSMenuItem *languageParent = [[NSMenuItem alloc] initWithTitle:@"语言 / Language" action:nil keyEquivalent:@""];
    NSMenu *languageMenu = [NSMenu new];
    NSArray<NSString *> *languageTitles = @[@"跟随系统 / System", @"中文 / 简体中文", @"English"];
    for (NSInteger mode = 0; mode <= 2; mode++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:languageTitles[(NSUInteger)mode]
            action:@selector(selectLanguageMode:) keyEquivalent:@""];
        item.target = self;
        item.tag = mode;
        [languageMenu addItem:item];
    }
    languageParent.submenu = languageMenu;
    [_settingsMenu addItem:languageParent];
    [_settingsMenu addItem:NSMenuItem.separatorItem];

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

    // 2. 全局状态栏窗口多选
    [_settingsMenu addItem:NSMenuItem.separatorItem];
    [_settingsMenu addItem:[self sectionHeaderItemWithTitle:@"状态栏窗口"]];
    NSMutableArray<NSMenuItem *> *windowItems = [NSMutableArray arrayWithCapacity:3];
    NSArray<NSString *> *windowNames = @[@"日", @"5h", @"周"];
    NSUInteger windowBits[] = {CLBStatusWindowsDay, CLBStatusWindowsFiveHour, CLBStatusWindowsWeek};
    for (NSUInteger index = 0; index < 3; index++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:windowNames[index]
            action:@selector(toggleStatusWindow:) keyEquivalent:@""];
        item.target = self;
        item.tag = (NSInteger)windowBits[index];
        [_settingsMenu addItem:item];
        [windowItems addObject:item];
    }
    _statusWindowMenuItems = windowItems;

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

    // 全局状态栏窗口是一组复选框，不再按模型拆分。
    sectionLabel(CLBLocalizedStringForDefaults(self.preferences, @"状态栏窗口", @"Status Windows"),
        CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 14.0));
    cursor.origin.y -= 6.0;
    NSRect windowsRow = CLBTakeSettingsRow(&cursor, CLBSettingsPopoverPadding,
        CLBSettingsPopoverContentWidth, 22.0);
    NSMutableArray<NSButton *> *windowChecks = [NSMutableArray arrayWithCapacity:3];
    NSArray<NSString *> *windowTitles = @[@"日", @"5h", @"周"];
    NSUInteger windowTags[] = {CLBStatusWindowsDay, CLBStatusWindowsFiveHour, CLBStatusWindowsWeek};
    for (NSInteger index = 0; index < 3; index++) {
        CLBStatusWindowCheckbox *check = [CLBStatusWindowCheckbox new];
        [check setButtonType:NSButtonTypeToggle];
        check.bordered = NO;
        check.title = @"";
        check.checkboxTitle = windowTitles[(NSUInteger)index];
        check.target = self;
        check.action = @selector(toggleStatusWindow:);
        check.frame = NSMakeRect(CLBSettingsPopoverPadding + index * 76.0,
            windowsRow.origin.y + 1.0, 72.0, 20.0);
        check.tag = (NSInteger)windowTags[index];
        check.font = [NSFont systemFontOfSize:12.0];
        check.accessibilityRole = NSAccessibilityCheckBoxRole;
        check.accessibilityLabel = windowTitles[(NSUInteger)index];
        check.accessibilityIdentifier = [NSString stringWithFormat:@"Huazhou.settings.window.%ld", (long)index];
        [content addSubview:check];
        [windowChecks addObject:check];
    }
    _popoverStatusWindowCheckboxes = windowChecks;
    cursor.origin.y -= 8.0;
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

    NSArray<NSString *> *colorTitles = @[@"Codex", @"Gemini", CLBIsEnglish(self.preferences) ? @"3P Claude" : @"Claude (3P)"];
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

    cursor.origin.y -= 10.0;
    NSBox *thirdSeparator = [[NSBox alloc] initWithFrame:CLBTakeSettingsRow(&cursor,
        CLBSettingsPopoverPadding, CLBSettingsPopoverContentWidth, 1.0)];
    thirdSeparator.boxType = NSBoxSeparator;
    [content addSubview:thirdSeparator];

    NSTextField *languageLabel = [NSTextField labelWithString:@"语言 / Language"];
    languageLabel.frame = NSMakeRect(CLBSettingsPopoverPadding, 12.0, 102.0, 20.0);
    languageLabel.font = [NSFont systemFontOfSize:12.0];
    [content addSubview:languageLabel];
    _popoverLanguageControl = [[NSPopUpButton alloc] initWithFrame:
        NSMakeRect(CLBSettingsPopoverRight - 134.0, 10.0, 134.0, 24.0) pullsDown:NO];
    for (NSString *title in @[@"跟随系统 / System", @"中文", @"English"])
        [_popoverLanguageControl addItemWithTitle:title];
    _popoverLanguageControl.target = self;
    _popoverLanguageControl.action = @selector(selectPopoverLanguageMode:);
    _popoverLanguageControl.accessibilityIdentifier = @"Huazhou.settings.language";
    [content addSubview:_popoverLanguageControl];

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

    NSInteger selectedWindows = __builtin_popcount((unsigned int)_statusWindowsMask);
    BOOL english = CLBIsEnglish(self.preferences);
    NSArray<NSString *> *windowTitles = english ? @[@"Day", @"5h", @"Week"] : @[@"日", @"5h", @"周"];
    for (NSUInteger index = 0; index < _popoverStatusWindowCheckboxes.count; index++) {
        CLBStatusWindowCheckbox *check = (CLBStatusWindowCheckbox *)_popoverStatusWindowCheckboxes[index];
        BOOL selected = (_statusWindowsMask & (NSUInteger)check.tag) != 0;
        check.state = selected ? NSControlStateValueOn : NSControlStateValueOff;
        check.enabled = !selected || selectedWindows > 1;
        check.checkboxTitle = windowTitles[index];
        check.accessibilityLabel = windowTitles[index];
        [check setNeedsDisplay:YES];
    }
    _popoverStyleControl.selectedSegment = _statusDisplayMode == CLBStatusDisplayModeRing ? 1 : 0;
    _popoverColorModeControl.selectedSegment =
        [self.preferences boolForKey:CLBStatusMonochromeDefaultsKey] ? 1 : 0;
    [_popoverLanguageControl selectItemAtIndex:CLBCurrentLanguageMode(self.preferences)];

    NSArray<NSArray<NSButton *> *> *colorRows = @[
        _popoverCodexColorButtons, _popoverGeminiColorButtons, _popoverClaudeColorButtons,
    ];
    NSArray<NSString *> *colorTitles = @[@"Codex", @"Gemini", CLBIsEnglish(self.preferences) ? @"3P Claude" : @"Claude (3P)"];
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

- (void)selectLanguageMode:(NSMenuItem *)sender {
    [self.preferences setInteger:sender.tag forKey:CLBLanguageModeDefaultsKey];
    BOOL english = CLBIsEnglish(self.preferences);
    _weeklyTitle.stringValue = english ? @"Weekly" : @"本周剩余";
    _fiveHourTitle.stringValue = english ? @"5h Left" : @"5h 剩余";
    _calendarTitle.stringValue = english ? @"Daily" : @"每日用量";
    for (NSView *view in _panel.contentView.subviews) {
        if ([view isKindOfClass:NSTextField.class]
            && [((NSTextField *)view).stringValue isEqualToString:english ? @"每日用量" : @"Daily usage"])
            ((NSTextField *)view).stringValue = english ? @"Daily usage" : @"每日用量";
    }
    [self refreshQuota];
    [self updatePlanControls];
    if (_hasCachedQuota) [self updateStatus];
    _chartView.english = english;
    _dailyChartView.english = english;
    for (CLBWorkdayButton *button in _workdayButtons) button.english = english;
    [_chartView setNeedsDisplay:YES];
    [_dailyChartView setNeedsDisplay:YES];
    for (CLBWorkdayButton *button in _workdayButtons) [button setNeedsDisplay:YES];
    CLBTranslateSettingsView(_panel.contentView, english);
    [self updateStatusMenu];
    [self updateStatusDisplayMenu];
    [self updateProviderMenu];
    [self syncSettingsPopover];
    CLBTranslateMenu(_contextMenu, english);
    CLBTranslateMenu(_settingsMenu, english);
    CLBTranslateSettingsView(_settingsPopover.contentViewController.view, english);
    _chartView.english = english;
    _dailyChartView.english = english;
    for (CLBWorkdayButton *button in _workdayButtons) button.english = english;
}

- (void)selectPopoverLanguageMode:(NSPopUpButton *)sender {
    [self.preferences setInteger:sender.indexOfSelectedItem forKey:CLBLanguageModeDefaultsKey];
    [self refreshQuota];
    [self updatePlanControls];
    if (_hasCachedQuota) [self updateStatus];
    BOOL english = CLBIsEnglish(self.preferences);
    _weeklyTitle.stringValue = english ? @"Weekly" : @"本周剩余";
    _fiveHourTitle.stringValue = english ? @"5h Left" : @"5h 剩余";
    _calendarTitle.stringValue = english ? @"Daily" : @"每日用量";
    _chartView.english = english;
    _dailyChartView.english = english;
    for (CLBWorkdayButton *button in _workdayButtons) button.english = english;
    [_chartView setNeedsDisplay:YES];
    [_dailyChartView setNeedsDisplay:YES];
    for (CLBWorkdayButton *button in _workdayButtons) [button setNeedsDisplay:YES];
    CLBTranslateSettingsView(_panel.contentView, english);
    [self updateStatusMenu];
    [self updateStatusDisplayMenu];
    [self updateProviderMenu];
    [self syncSettingsPopover];
    english = CLBIsEnglish(self.preferences);
    CLBTranslateMenu(_contextMenu, english);
    CLBTranslateMenu(_settingsMenu, english);
    CLBTranslateSettingsView(_settingsPopover.contentViewController.view, english);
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
    NSArray *titles = @[@"Codex 色调", @"Gemini 色调",
        CLBIsEnglish(self.preferences) ? @"3P Claude tone" : @"Claude (3P) 色调"];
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
    for (NSMenuItem *item in _statusWindowMenuItems) {
        BOOL selected = (_statusWindowsMask & (NSUInteger)item.tag) != 0;
        item.state = selected ? NSControlStateValueOn : NSControlStateValueOff;
        item.enabled = !selected || __builtin_popcount((unsigned int)_statusWindowsMask) > 1;
    }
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

- (void)toggleStatusWindow:(id)sender {
    NSInteger bit = CLBSettingsSenderTag(sender);
    if (bit <= 0) return;
    NSUInteger next = _statusWindowsMask ^ (NSUInteger)bit;
    if (next == 0) return;
    _statusWindowsMask = next;
    [self.preferences setInteger:(NSInteger)next forKey:CLBStatusWindowsMaskDefaultsKey];
    [self.preferences synchronize];
    [self updateStatusMenu];
    if (_hasCachedQuota) [self updateStatus]; else [self showUnavailableStatus];
    [self syncSettingsPopover];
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
