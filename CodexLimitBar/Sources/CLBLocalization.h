#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, CLBLanguageMode) {
    CLBLanguageModeSystem = 0,
    CLBLanguageModeChinese = 1,
    CLBLanguageModeEnglish = 2,
};

FOUNDATION_EXPORT NSString *const CLBLanguageModeDefaultsKey;
FOUNDATION_EXPORT CLBLanguageMode CLBCurrentLanguageMode(NSUserDefaults *defaults);
FOUNDATION_EXPORT BOOL CLBIsEnglish(NSUserDefaults *defaults);
FOUNDATION_EXPORT NSString *CLBLocalizedString(NSString *chinese, NSString *english);
FOUNDATION_EXPORT NSString *CLBLocalizedStringForDefaults(NSUserDefaults *defaults, NSString *chinese, NSString *english);
