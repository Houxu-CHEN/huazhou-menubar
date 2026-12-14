#import "CLBPlanningModel.h"

typedef struct { CGFloat start, end; BOOL clockwise; } CLBRingArc;
typedef struct { NSRect main, thirdParty; } CLBGeminiBatterySegments;
FOUNDATION_EXPORT CLBRingArc CLBStatusSlotRingArc(double value, NSUInteger index, NSUInteger count,
                                                BOOL alignsClaude, BOOL inner);
FOUNDATION_EXPORT NSRect CLBStatusBatterySlot(NSRect inner, NSUInteger index, NSUInteger count);
FOUNDATION_EXPORT CLBGeminiBatterySegments CLBGeminiBatterySlotSegments(NSRect row);
FOUNDATION_EXPORT NSRect CLBStatusBatteryFill(NSRect slot, double value);

@interface CLBBatteryStatusView : NSView
@property(nonatomic) BOOL hasQuota;
@property(nonatomic) CLBQuotaPlan plan;
@property(nonatomic) NSInteger segmentCount;
@property(nonatomic) CLBStatusQuotaMode quotaMode;
@property(nonatomic) NSUInteger statusWindowsMask;
@property(nonatomic) BOOL english;
@property(nonatomic) CLBStatusDisplayMode displayMode;
@property(nonatomic) CLBFiveHourClockDirection fiveHourClockDirection;
@property(nonatomic) BOOL hasFiveHourQuota;
@property(nonatomic) double fiveHourRemainingPercent;
@property(nonatomic) NSTimeInterval fiveHourResetAt;
@property(nonatomic) NSTimeInterval countdownNow;
@property(nonatomic) CLBStatusProviderMode providerMode;
@property(nonatomic) NSUInteger visibleProviderMask;
@property(nonatomic) BOOL showsGemini;
@property(nonatomic) BOOL showsClaude;
@property(nonatomic) BOOL showsClaudeThirdParty;
@property(nonatomic) BOOL trackGeminiThirdParty;
@property(nonatomic) double claudeWeeklyFill;
@property(nonatomic) double claudeSecondaryFill;
@property(nonatomic) double geminiThirdPartyWeeklyFill;
@property(nonatomic) double geminiThirdPartySecondaryFill;
@property(nonatomic) double claudeThirdPartyWeeklyFill;
@property(nonatomic) double claudeThirdPartySecondaryFill;
@property(nonatomic, strong) NSColor *claudeColor;
@property(nonatomic) BOOL monochrome;
@property(nonatomic) double codexWeeklyFill;
@property(nonatomic) double geminiWeeklyFill;
@property(nonatomic) double codexSecondaryFill;
@property(nonatomic) double geminiSecondaryFill;
@property(nonatomic, strong) NSColor *codexColor;
@property(nonatomic, strong) NSColor *geminiColor;
@property(nonatomic, copy) NSString *codexWeeklyText;
@property(nonatomic, copy) NSString *geminiWeeklyText;
@property(nonatomic, copy) NSString *codexSecondaryText;
@property(nonatomic, copy) NSString *geminiSecondaryText;
@property(nonatomic, copy) NSString *claudeWeeklyText;
@property(nonatomic, copy) NSString *claudeSecondaryText;
@property(nonatomic, copy) NSString *claudeThirdPartyWeeklyText;
@property(nonatomic, copy) NSString *claudeThirdPartySecondaryText;
@property(nonatomic) BOOL codexHasFiveHour;
@property(nonatomic) BOOL geminiHasFiveHour;
@property(nonatomic) BOOL claudeHasFiveHour;
@property(nonatomic) NSTimeInterval codexFiveHourReset;
@property(nonatomic) NSTimeInterval geminiFiveHourReset;
@property(nonatomic) NSTimeInterval claudeFiveHourReset;
- (CGFloat)requiredWidth;
- (CGFloat)requiredWidthForWeeklyText:(NSString *)weeklyText todayText:(NSString *)todayText;
- (NSDictionary<NSAttributedStringKey, id> *)numberAttributesWithColor:(NSColor *)color;
- (NSDictionary<NSAttributedStringKey, id> *)labelAttributes;
- (NSString *)percentStringForValue:(double)value;
- (CGFloat)numberSlotWidthForText:(NSString *)number otherText:(NSString *)other color:(NSColor *)color;
@end
