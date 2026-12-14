#import <AppKit/AppKit.h>
#import "QuotaReader.h"
#import "CLBProvider.h"
#import "CLBSettingsMenu.h"
#import "CLBPlanningModel.h"
#import "CLBStatusBarView.h"
#import "CLBPanelViews.h"
#import "CLBLocalization.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// 多模型定时轮转的唯一时间源：状态栏轮换计时与设置菜单文案共用。
FOUNDATION_EXPORT const NSTimeInterval CLBProviderRotateIntervalSeconds;

@interface CLBWebMenuDelegate : NSObject <NSApplicationDelegate, NSPopoverDelegate> {
@package

    NSStatusItem *_statusItem;
    CLBBatteryStatusView *_statusContent;
    CLBFiveHourDialView *_fiveHourDialView;
    NSSegmentedControl *_clockDirectionControl;
    NSPanel *_panel;
    id _localClickMonitor;
    id _globalClickMonitor;
    NSTextField *_todayValue;
    NSTextField *_allocationValue;
    NSTextField *_weeklyValue;
    NSTextField *_fiveHourValue;
    NSTextField *_todayTitle;
    NSTextField *_allocationTitle;
    NSTextField *_weeklyTitle;
    NSTextField *_fiveHourTitle;
    NSTextField *_tierValue;
    NSButton *_refreshButton;
    NSTextField *_periodValue;
    NSTextField *_fiveHourCountdownValue;
    NSTextField *_thirdPartyQuotaValue;
    NSTextField *_expiredValue;
    NSTextField *_cycleStartValue;
    NSTextField *_cycleArrowValue;
    NSTextField *_cycleEndValue;
    NSButton *_todayHelpButton;
    NSPopover *_helpPopover;
    NSTextField *_helpText;
    NSButton *_helpCloseButton;
    CLBQuotaChartView *_chartView;
    CLBDailyQuotaChartView *_dailyChartView;
    NSTextField *_chartLegend;
    NSTextField *_calendarTitle;
    NSButton *_settingsButton;
    NSPopover *_settingsPopover;
    NSTimeInterval _settingsPopoverClosedAt;
    NSButton *_popoverCodexCheckbox;
    NSButton *_popoverGeminiCheckbox;
    NSButton *_popoverClaudeCheckbox;
    NSButton *_popoverTrackThirdPartyCheckbox;
    NSSegmentedControl *_popoverLayoutControl;
    NSPopUpButton *_popoverRotateIntervalPopUp;
    NSSegmentedControl *_popoverCodexQuotaControl;
    NSSegmentedControl *_popoverGeminiQuotaControl;
    NSSegmentedControl *_popoverClaudeQuotaControl;
    NSArray<NSButton *> *_popoverStatusWindowCheckboxes;
    NSArray<NSMenuItem *> *_statusWindowMenuItems;
    NSSegmentedControl *_popoverStyleControl;
    NSSegmentedControl *_popoverColorModeControl;
    NSPopUpButton *_popoverLanguageControl;
    NSArray<NSButton *> *_popoverCodexColorButtons;
    NSArray<NSButton *> *_popoverGeminiColorButtons;
    NSArray<NSButton *> *_popoverClaudeColorButtons;
    NSButton *_undoReplanButton;
    NSMenu *_contextMenu;
    NSMenu *_settingsMenu;
    NSMenuItem *_dailyStatusItem;
    NSMenuItem *_fiveHourStatusItem;
    NSMenuItem *_batteryDisplayItem;
    NSMenuItem *_ringDisplayItem;
    NSTextField *_planningStatus;
    NSButton *_cancelPlanningButton;
    NSButton *_confirmPlanningButton;
    NSButton *_clearWorkdaysButton;
    NSButton *_midLevelWorkdaysButton;
    NSButton *_reuseWorkdaysButton;
    NSSlider *_reserveSlider;
    NSTextField *_reserveDraftValue;
    NSView *_workdayCalendar;
    NSArray<NSButton *> *_workdayButtons;
    NSArray<NSButton *> *_workdayIncreaseButtons;
    NSArray<NSButton *> *_workdayDecreaseButtons;
    NSArray<NSView *> *_calendarShiftViews;
    BOOL _calendarLayoutVisible;
    NSTextField *_planNotice;
    NSInteger _planNoticeGeneration;
    NSTimer *_refreshTimer;
    CLBProviderRegistry *_providerRegistry;
    CLBQuotaSnapshot *_geminiThirdPartySnapshot;
    BOOL _claudeRefreshQueued;
    CLBStatusProviderMode _statusProviderMode;
    CLBStatusProviderMode _dualLayoutMode;
    CLBStatusQuotaMode _geminiStatusQuotaMode;
    CLBStatusQuotaMode _claudeStatusQuotaMode;
    CLBVisibleProvidersMask _visibleProviderMask;
    CLBVisibleProvidersMask _statusTextProvider;
    NSMenuItem *_showCodexItem;
    NSMenuItem *_showGeminiItem;
    NSMenuItem *_showClaudeItem;
    NSMenuItem *_showClaudeThirdPartyItem;
    NSMenuItem *_trackThirdPartyItem;
    NSMenuItem *_claudeDailyStatusItem;
    NSMenuItem *_claudeFiveHourStatusItem;
    NSMenu *_claudeColorMenu;
    NSMenuItem *_dualSplitItem;
    NSMenuItem *_dualRotateItem;
    NSMenuItem *_rotateIntervalItem;
    NSMenuItem *_geminiDailyStatusItem;
    NSMenuItem *_geminiFiveHourStatusItem;
    NSMenu *_codexColorMenu;
    NSMenu *_geminiColorMenu;
    NSMenuItem *_monochromeItem;
    NSMenuItem *_colorModeItem;
    NSTimer *_providerTimer;
    NSTimeInterval _providerRotateInterval;
    BOOL _contextGemini;
    CLBProviderID _contextProviderID;
    CLBScopedDefaults *_geminiPreferences;
    NSSegmentedControl *_providerControl;
    CLBAllocation _initialAllocation;
    CLBAllocation _allocation;
    CLBAllocation _allocationDraft;
    BOOL _hasCachedQuota;
    BOOL _cachedFromAccountAPI;
    NSString *_cachedReadError;
    BOOL _cachedExpired;
    double _cachedUsedPercent;
    double _cachedFiveHourRemainingPercent;
    NSTimeInterval _cachedFiveHourResetAt;
    BOOL _hasCachedFiveHourQuota;
    NSTimeInterval _cachedCycleStart;
    NSTimeInterval _cachedResetAt;
    NSTimeInterval _cachedRefreshNow;
    NSTimeInterval _cachedSnapshotTimestamp;
    NSInteger _refreshGeneration;
    NSInteger _refreshRequestGeneration;
    NSInteger _lastAppliedRefreshRequestID;
    NSInteger _manualRefreshRequestGeneration;
    NSInteger _refreshFeedbackGeneration;
    BOOL _manualRefreshPending;
    CLBProviderID _manualRefreshProviderID;
    BOOL _settingsMenuOpen;
    NSInteger _cachedWindowMinutes;
    NSString *_cachedCycleIdentity;
    NSInteger _cachedCurrentPeriod;
    NSInteger _cachedLocalTodayOrdinal;
    CLBStatusQuotaMode _statusQuotaMode;
    NSUInteger _statusWindowsMask;
    CLBStatusDisplayMode _statusDisplayMode;
    CLBFiveHourClockDirection _fiveHourClockDirection;
    NSInteger _segmentCount;
    NSInteger _reservePreference;
    NSUInteger _workdayMask;
    NSUInteger _workdayDraftMask;
    NSInteger _reserveDraft;
    NSString *_planningDraftOfficialIdentity;
    BOOL _hasPlanningDraft;
    NSUserDefaults *_preferences;
}
- (NSUserDefaults *)preferences;
- (CLBProviderRegistry *)providerRegistry;
- (NSUserDefaults *)planPreferences;
- (void)saveProviderState;
- (void)restartProviderTimer;
- (void)switchProviderContext:(BOOL)gemini;
- (void)switchToProviderID:(CLBProviderID)providerID;
- (void)initializeGeminiPlanning;
- (void)applicationDidFinishLaunching:(NSNotification *)notification;
- (void)applicationWillTerminate:(NSNotification *)notification;
- (void)buildStatusItem;
- (void)handleStatusItem:(id)sender;
- (void)refreshQuota;
- (void)refreshGeminiQuota;
- (void)refreshClaudeQuota;
- (void)observeClaudeQuotaChanges;
- (void)applyGeminiSnapshot:(CLBQuotaSnapshot *)snapshot error:(NSError *)error;
- (void)applyProviderSnapshot:(CLBQuotaSnapshot *)snapshot error:(NSError *)error providerID:(CLBProviderID)providerID;
- (void)showUnavailableStatus;
- (void)updateStatus;
- (void)updateStatusAtNow:(NSTimeInterval)now;
- (void)updateProviderStatus;
- (void)advanceStatusTextProvider;
- (void)updateAccessibility;
@end

@interface CLBWebMenuDelegate (PanelInteraction)
- (NSTextField *)labelWithString:(NSString *)string frame:(NSRect)frame font:(NSFont *)font;
- (void)layoutCycleStart:(NSString *)startText end:(NSString *)endText;
- (void)buildPanel;
- (NSArray<CLBProviderContext *> *)visiblePanelProviderContexts;
- (NSInteger)panelSegmentForProviderID:(CLBProviderID)providerID;
- (BOOL)switchAwayFromHiddenPanelProvider;
- (void)syncProviderControl;
- (void)selectPanelProvider:(NSSegmentedControl *)sender;
- (void)setRefreshButtonSymbol:(NSString *)symbol
                       label:(NSString *)label
                       color:(NSColor *)color;
- (void)restoreRefreshButton;
- (void)beginManualRefreshFeedback;
- (void)completeManualRefresh:(BOOL)success requestID:(NSInteger)requestID;
- (void)layoutWorkdayCalendar;
- (void)updateWorkdayCalendar;
- (void)updateChartAccessibilityForPlan:(CLBQuotaPlan)plan preview:(BOOL)preview;
- (void)updatePrimaryMetricForPlan:(CLBQuotaPlan)plan;
- (void)fitPrimaryMetricText;
- (void)updatePlanControls;
- (void)beginPlanningDraftIfNeeded;
- (void)changeReserveDraft:(NSSlider *)sender;
- (void)changeWorkday:(NSButton *)sender;
- (void)increaseWorkdayLevel:(NSButton *)sender;
- (void)decreaseWorkdayLevel:(NSButton *)sender;
- (void)clearAllWorkdaysDraft:(id)sender;
- (void)setAllWorkdaysMediumDraft:(id)sender;
- (void)showReuseWorkdaysMenu:(id)sender;
- (void)applyReusedWorkdaysFromProviderID:(CLBProviderID)providerID;
- (NSColor *)currentProviderAccentColor;
- (void)setWorkdayLevelFromStep:(NSButton *)sender direction:(NSInteger)direction;
- (void)confirmPlanningDraft:(id)sender;
- (void)cancelPlanningDraft:(id)sender;
- (void)requestPlanPreferencesForReserve:(NSInteger)requestedReserve
                              workdayMask:(NSUInteger)requestedMask;
- (void)showPlanNotice:(NSString *)notice;
- (void)removePanelEventMonitors;
- (void)closePanel;
- (void)toggleBalanceHelp:(id)sender;
- (void)closeBalanceHelp:(id)sender;
- (void)popoverDidClose:(NSNotification *)notification;
- (void)showPanel;
- (void)undoReplan:(id)sender;
@end

@interface CLBWebMenuDelegate (SettingsMenu)
- (NSMenuItem *)sectionHeaderItemWithTitle:(NSString *)title;
- (void)buildContextMenu;
- (void)selectLanguageMode:(NSMenuItem *)sender;
- (void)updateMonochromeMenu;
- (void)toggleMonochrome:(id)sender;
- (void)selectMonochromeMode:(id)sender;
- (void)updateAgentColorMenus;
- (void)selectAgentColor:(NSMenuItem *)sender;
- (NSInteger)agentColorForProvider:(NSInteger)provider;
- (void)applyAgentColor:(NSInteger)color forKey:(NSString *)key;
- (void)selectPopoverAgentColor:(NSButton *)sender;
- (void)updateProviderMenu;
- (void)updateRotateIntervalMenu;
- (void)applyRotateInterval:(NSTimeInterval)interval;
- (void)selectRotateInterval:(id)sender;
- (void)toggleVisibleProvider:(id)sender;
- (void)applyVisibleProviderSelection;
- (void)selectDualLayout:(id)sender;
- (void)updateStatusMenu;
- (void)selectGeminiStatusQuota:(id)sender;
- (void)selectClaudeStatusQuota:(id)sender;
- (void)toggleThirdParty:(id)sender;
- (void)applyTrackThirdParty:(BOOL)enabled;
- (void)selectStatusQuota:(id)sender;
- (void)toggleStatusWindow:(id)sender;
- (void)updateStatusDisplayMenu;
- (void)selectStatusDisplayMode:(id)sender;
- (void)selectFiveHourClockDirection:(NSSegmentedControl *)sender;
- (void)buildSettingsPopover;
- (void)syncSettingsPopover;
- (void)showSettingsMenu:(id)sender;
- (void)refreshFromMenu:(id)sender;
- (void)quit:(id)sender;
@end

@interface CLBWebMenuDelegate (SelfTest)
- (BOOL)runWorkdayUITest;
@end
