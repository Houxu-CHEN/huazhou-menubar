#import "CLBLocalization.h"

NSString *const CLBLanguageModeDefaultsKey = @"HuazhouLanguageModeV1";

CLBLanguageMode CLBCurrentLanguageMode(NSUserDefaults *defaults) {
    NSInteger mode = [defaults integerForKey:CLBLanguageModeDefaultsKey];
    return mode >= CLBLanguageModeSystem && mode <= CLBLanguageModeEnglish
        ? (CLBLanguageMode)mode : CLBLanguageModeSystem;
}

BOOL CLBIsEnglish(NSUserDefaults *defaults) {
    CLBLanguageMode mode = CLBCurrentLanguageMode(defaults);
    if (mode == CLBLanguageModeEnglish) return YES;
    if (mode == CLBLanguageModeChinese) return NO;
    NSString *preferred = NSLocale.preferredLanguages.firstObject.lowercaseString ?: @"";
    return ![preferred hasPrefix:@"zh"];
}

NSString *CLBLocalizedString(NSString *chinese, NSString *english) {
    return CLBLocalizedStringForDefaults(NSUserDefaults.standardUserDefaults, chinese, english);
}

NSString *CLBLocalizedStringForDefaults(NSUserDefaults *defaults, NSString *chinese, NSString *english) {
    return CLBIsEnglish(defaults) ? english : chinese;
}
