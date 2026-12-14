#import "CLBPlanningModel.h"

@interface CLBFiveHourDialView : NSView
@property(nonatomic) BOOL hasReset;
@property(nonatomic) NSTimeInterval resetAt;
@property(nonatomic) NSTimeInterval now;
@property(nonatomic) CLBFiveHourClockDirection direction;
@end

@interface CLBQuotaChartView : NSView
@property(nonatomic) BOOL hasQuota;
@property(nonatomic) CLBQuotaPlan plan;
@property(nonatomic) CLBAllocation displayedAllocation;
@property(nonatomic, strong) NSColor *accentColor;
@property(nonatomic) BOOL english;
@end

@interface CLBDailyQuotaChartView : NSView
@property(nonatomic) CLBAllocation displayedAllocation;
@property(nonatomic) NSInteger currentDayIndex;
@property(nonatomic, strong) NSColor *accentColor;
@property(nonatomic) BOOL english;
@end

@interface CLBKeyPanel : NSPanel
@end

@interface CLBPanelCard : NSView
@end

@interface CLBConfirmButton : NSButton
@property(nonatomic) BOOL secondary;
@property(nonatomic) CGFloat customCornerRadius;
@end

@interface CLBStepButton : NSButton
@property(nonatomic, copy) NSString *symbolName;
@end

@interface CLBWorkdayButton : NSButton
@property(nonatomic, copy) NSString *weekdayText;
@property(nonatomic, copy) NSString *dateText;
@property(nonatomic) BOOL currentDay;
@property(nonatomic) NSInteger quotaLevel;
@property(nonatomic) double quotaPercent;
@property(nonatomic, strong) NSButton *increaseButton;
@property(nonatomic, strong) NSButton *decreaseButton;
@property(nonatomic) NSInteger workingDayCount;
@property(nonatomic, strong) NSColor *accentColor;
@property(nonatomic) BOOL english;
@end

FOUNDATION_EXPORT BOOL CLBWriteViewPNG(NSView *view, NSString *path);
FOUNDATION_EXPORT int CLBRenderBarSample(double used, NSString *path);
