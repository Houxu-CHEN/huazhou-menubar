#import "QuotaReader.h"

#include <math.h>
#include <stdio.h>
#include <string.h>
#include <signal.h>

static NSString *const CLBQuotaErrorDomain = @"io.github.Houxu-CHEN.Huazhou.QuotaReader";
static NSError *CLBAccountError(NSString *description);

@interface CLBQuotaSnapshot ()

@property(nonatomic, readwrite) double usedPercent;
@property(nonatomic, readwrite) double remainingPercent;
@property(nonatomic, readwrite) NSTimeInterval resetAt;
@property(nonatomic, readwrite) NSInteger windowMinutes;
@property(nonatomic, readwrite) NSTimeInterval cycleStart;
@property(nonatomic, copy, readwrite) NSString *cycleIdentity;
@property(nonatomic, readwrite) NSTimeInterval snapshotTimestamp;
@property(nonatomic, readwrite) NSInteger currentPeriod;
@property(nonatomic, readwrite) double fiveHourUsedPercent;
@property(nonatomic, readwrite) double fiveHourRemainingPercent;
@property(nonatomic, readwrite) NSTimeInterval fiveHourResetAt;
@property(nonatomic, readwrite) NSInteger fiveHourWindowMinutes;
@property(nonatomic, readwrite) BOOL hasFiveHourWindow;
@property(nonatomic, readwrite, getter=isExpired) BOOL expired;
@property(nonatomic, readwrite) BOOL fromAccountAPI;

@end

@implementation CLBQuotaSnapshot
@end

static BOOL CLBReadNumber(id value, double *result) {
    if (![value isKindOfClass:NSNumber.class]) return NO;
    if (CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return NO;
    double number = [value doubleValue];
    if (!isfinite(number)) return NO;
    *result = number;
    return YES;
}

static BOOL CLBTimestamp(id value, NSTimeInterval *result) {
    if (![value isKindOfClass:NSString.class]) return NO;

    static NSISO8601DateFormatter *fractional;
    static NSISO8601DateFormatter *plain;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fractional = [NSISO8601DateFormatter new];
        fractional.formatOptions = NSISO8601DateFormatWithInternetDateTime
            | NSISO8601DateFormatWithFractionalSeconds;
        plain = [NSISO8601DateFormatter new];
        plain.formatOptions = NSISO8601DateFormatWithInternetDateTime;
    });

    NSDate *date = nil;
    @synchronized (fractional) {
        date = [fractional dateFromString:value] ?: [plain dateFromString:value];
    }
    if (!date) return NO;
    *result = date.timeIntervalSince1970;
    return YES;
}

static BOOL CLBWindowValues(id value,
                            double *used,
                            NSInteger *minutes,
                            NSTimeInterval *resetAt) {
    if (![value isKindOfClass:NSDictionary.class]) return NO;
    NSDictionary *window = value;
    double usedValue = 0;
    double minutesValue = 0;
    double resetValue = 0;
    if (!CLBReadNumber(window[@"used_percent"], &usedValue)
        || !CLBReadNumber(window[@"window_minutes"], &minutesValue)
        || !CLBReadNumber(window[@"resets_at"], &resetValue)) return NO;
    if (usedValue < 0 || usedValue > 100
        || minutesValue < 1 || floor(minutesValue) != minutesValue
        || minutesValue >= (double)NSIntegerMax || resetValue <= 0) return NO;
    *used = usedValue;
    *minutes = (NSInteger)minutesValue;
    *resetAt = resetValue;
    return YES;
}

static NSDictionary *CLBWeeklyWindow(NSDictionary *limits) {
    NSDictionary *best = nil;
    NSInteger bestMinutes = 0;
    for (NSString *key in @[@"primary", @"secondary"]) {
        id value = limits[key];
        double used = 0;
        NSInteger minutes = 0;
        NSTimeInterval resetAt = 0;
        if (!CLBWindowValues(value, &used, &minutes, &resetAt)) continue;
        (void)used;
        (void)resetAt;
        if (minutes >= 24 * 60 && minutes > bestMinutes) {
            best = value;
            bestMinutes = minutes;
        }
    }
    return best;
}

static NSDictionary *CLBWindowForMinutes(NSDictionary *limits, NSInteger targetMinutes) {
    for (NSString *key in @[@"primary", @"secondary"]) {
        id value = limits[key];
        double used = 0;
        NSInteger minutes = 0;
        NSTimeInterval resetAt = 0;
        if (CLBWindowValues(value, &used, &minutes, &resetAt) && minutes == targetMinutes) {
            return value;
        }
    }
    return nil;
}

static CLBQuotaSnapshot *CLBSnapshotFromWindows(NSDictionary *window,
                                               NSDictionary *fiveHourWindow,
                                               NSTimeInterval timestamp,
                                               NSTimeInterval now) {
    double used = 0;
    NSInteger minutes = 0;
    NSTimeInterval resetAt = 0;
    if (!CLBWindowValues(window, &used, &minutes, &resetAt)) return nil;

    CLBQuotaSnapshot *snapshot = [CLBQuotaSnapshot new];
    snapshot.usedPercent = used;
    snapshot.remainingPercent = 100.0 - used;
    snapshot.resetAt = resetAt;
    snapshot.windowMinutes = minutes;
    snapshot.cycleStart = resetAt - minutes * 60.0;
    snapshot.cycleIdentity = CLBQuotaCycleIdentity(resetAt, minutes);
    snapshot.snapshotTimestamp = timestamp;
    snapshot.currentPeriod = CLBCurrentPeriodForCycle(now, resetAt, minutes);
    double fiveHourUsed = 0;
    NSInteger fiveHourMinutes = 0;
    NSTimeInterval fiveHourResetAt = 0;
    if (CLBWindowValues(fiveHourWindow, &fiveHourUsed,
                        &fiveHourMinutes, &fiveHourResetAt)) {
        snapshot.fiveHourUsedPercent = fiveHourUsed;
        snapshot.fiveHourRemainingPercent = 100.0 - fiveHourUsed;
        snapshot.fiveHourResetAt = fiveHourResetAt;
        snapshot.fiveHourWindowMinutes = fiveHourMinutes;
        snapshot.hasFiveHourWindow = YES;
    }
    snapshot.expired = now >= resetAt;
    return snapshot;
}

static CLBQuotaSnapshot *CLBSnapshotFromLimits(NSDictionary *limits,
                                             NSTimeInterval timestamp,
                                             NSTimeInterval now) {
    return CLBSnapshotFromWindows(CLBWeeklyWindow(limits), CLBWindowForMinutes(limits, 5 * 60),
                                  timestamp, now);
}

static NSDictionary *CLBNormalizedClaudeWindow(id value, NSInteger defaultMinutes) {
    if (![value isKindOfClass:NSDictionary.class]) return nil;
    NSDictionary *window = value;
    double used = 0;
    if (window[@"used_percent"]) {
        if (!CLBReadNumber(window[@"used_percent"], &used) || used < 0 || used > 100) return nil;
    } else if (window[@"remaining_percent"]) {
        double remaining = 0;
        if (!CLBReadNumber(window[@"remaining_percent"], &remaining) || remaining < 0 || remaining > 100)
            return nil;
        used = 100.0 - remaining;
    } else {
        double fraction = 0;
        if (!CLBReadNumber(window[@"remaining_fraction"], &fraction) || fraction < 0 || fraction > 1)
            return nil;
        used = 100.0 * (1.0 - fraction);
    }
    NSTimeInterval reset = 0;
    if (!CLBReadNumber(window[@"resets_at"], &reset) && !CLBTimestamp(window[@"resets_at"], &reset))
        return nil;
    return @{@"used_percent": @(used), @"resets_at": @(reset),
        @"window_minutes": window[@"window_minutes"] ?: @(defaultMinutes)};
}

NSURL *CLBDefaultClaudeQuotaFileURL(void) {
    NSString *path = NSProcessInfo.processInfo.environment[@"HUAZHOU_CLAUDE_QUOTA_FILE"];
    if (path.length == 0) {
        path = [NSHomeDirectory() stringByAppendingPathComponent:
            @"Library/Application Support/io.github.Houxu-CHEN.Huazhou/claude-quota.json"];
    }
    return [NSURL fileURLWithPath:path.stringByExpandingTildeInPath];
}

CLBQuotaSnapshot *CLBQuotaSnapshotFromClaudeUsage(NSDictionary *payload, NSTimeInterval now) {
    if (![payload isKindOfClass:NSDictionary.class] || !isfinite(now) || now <= 0) return nil;
    NSTimeInterval timestamp = now;
    id updated = payload[@"updated_at"];
    if (updated && ((!CLBReadNumber(updated, &timestamp) && !CLBTimestamp(updated, &timestamp))
        || timestamp <= 0)) return nil;
    NSDictionary *weekly = CLBNormalizedClaudeWindow(payload[@"weekly"] ?: payload[@"secondary"], 10080);
    NSDictionary *fiveHour = CLBNormalizedClaudeWindow(payload[@"five_hour"] ?: payload[@"primary"], 300);
    return CLBSnapshotFromWindows(weekly, fiveHour, timestamp, now);
}

CLBQuotaSnapshot *CLBReadLatestClaudeQuota(NSURL *overrideURL, NSError **error) {
    if (error) *error = nil;
    NSURL *url = overrideURL ?: CLBDefaultClaudeQuotaFileURL();
    if (!url.isFileURL) {
        if (error) *error = CLBAccountError(@"Claude 额度接口需要本地文件 URL");
        return nil;
    }
    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:&readError];
    if (!data) {
        BOOL missing = [readError.domain isEqualToString:NSCocoaErrorDomain]
            && (readError.code == NSFileReadNoSuchFileError || readError.code == NSFileNoSuchFileError);
        NSString *description = missing
            ? [NSString stringWithFormat:@"未检测到 Claude 额度接口文件：%@", url.path]
            : [NSString stringWithFormat:@"无法读取 Claude 额度接口文件 %@：%@", url.path, readError.localizedDescription];
        if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:readError.code userInfo:
            @{NSLocalizedDescriptionKey: description, NSUnderlyingErrorKey: readError}];
        return nil;
    }
    NSError *jsonError = nil;
    id payload = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
    CLBQuotaSnapshot *snapshot = CLBQuotaSnapshotFromClaudeUsage(payload, NSDate.date.timeIntervalSince1970);
    if (!snapshot && error) {
        NSString *reason = jsonError ? @"JSON 无法解析" : @"需要有效的周额度窗口与更新时间（可省略）";
        *error = CLBAccountError([NSString stringWithFormat:@"Claude 额度接口文件 %@ 格式错误：%@", url.path, reason]);
    }
    return snapshot;
}

static CLBQuotaSnapshot *CLBSnapshotFromRecord(NSDictionary *record,
                                              NSTimeInterval now,
                                              BOOL *isExplicitAccount) {
    if (isExplicitAccount) *isExplicitAccount = NO;
    if (![record[@"type"] isEqual:@"event_msg"]) return nil;
    NSDictionary *payload = [record[@"payload"] isKindOfClass:NSDictionary.class]
        ? record[@"payload"] : nil;
    if (![payload[@"type"] isEqual:@"token_count"]) return nil;
    NSDictionary *limits = [payload[@"rate_limits"] isKindOfClass:NSDictionary.class]
        ? payload[@"rate_limits"] : nil;
    if (!limits) return nil;
    id limitID = limits[@"limit_id"];
    BOOL explicitAccount = [limitID isKindOfClass:NSString.class]
        && [limitID isEqual:@"codex"];
    if (!explicitAccount && limitID != nil) return nil;
    NSTimeInterval timestamp = 0;
    if (!CLBTimestamp(record[@"timestamp"], &timestamp)) return nil;
    if (isExplicitAccount) *isExplicitAccount = explicitAccount;
    return CLBSnapshotFromLimits(limits, timestamp, now);
}

CLBQuotaSnapshot *CLBQuotaSnapshotFromAccountUsage(NSDictionary *usage, NSTimeInterval now) {
    if (![usage isKindOfClass:NSDictionary.class] || !isfinite(now) || now <= 0) return nil;
    id rateLimit = usage[@"rate_limit"];
    if (![rateLimit isKindOfClass:NSDictionary.class]) return nil;
    NSMutableDictionary *limits = [NSMutableDictionary dictionary];
    for (NSString *key in @[@"primary", @"secondary"]) {
        id window = rateLimit[[key stringByAppendingString:@"_window"]];
        if (![window isKindOfClass:NSDictionary.class]) continue;
        double seconds = 0;
        if (!CLBReadNumber(window[@"limit_window_seconds"], &seconds)
            || seconds <= 0 || fmod(seconds, 60.0) != 0) continue;
        limits[key] = @{
            @"used_percent": window[@"used_percent"] ?: NSNull.null,
            @"window_minutes": @(seconds / 60.0),
            @"resets_at": window[@"reset_at"] ?: NSNull.null,
        };
    }
    CLBQuotaSnapshot *snapshot = CLBSnapshotFromLimits(limits, now, now);
    snapshot.fromAccountAPI = YES;
    return snapshot;
}

static CLBQuotaSnapshot *CLBQuotaSnapshotFromAgyGroup(NSDictionary *payload, NSTimeInterval now, BOOL claude) {
    if (![payload isKindOfClass:NSDictionary.class] || !isfinite(now) || now <= 0
        || ![payload[@"status"] isEqual:@"SUCCESS"]) return nil;
    id command = payload[@"command"];
    id data = [command isKindOfClass:NSDictionary.class] ? command[@"data"] : nil;
    id groups = [data isKindOfClass:NSDictionary.class] ? data[@"groups"] : nil;
    if (![groups isKindOfClass:NSArray.class]) return nil;
    NSMutableDictionary *limits = [NSMutableDictionary dictionary];
    NSNumber *fiveHourWithoutReset = nil;
    for (id group in groups) {
        if (![group isKindOfClass:NSDictionary.class]) continue;
        id buckets = group[@"buckets"];
        if (![buckets isKindOfClass:NSArray.class]) continue;
        BOOL matchingGroup = [group[@"name"] isEqual:(claude ? @"Claude and GPT models" : @"Gemini Models")];
        for (id bucket in buckets) {
            if (![bucket isKindOfClass:NSDictionary.class]) continue;
            id identifier = bucket[@"id"];
            id window = bucket[@"window"];
            BOOL weekly = [identifier isEqual:(claude ? @"3p-weekly" : @"gemini-weekly")]
                || (matchingGroup && [window isEqual:@"weekly"]);
            BOOL fiveHour = [identifier isEqual:(claude ? @"3p-5h" : @"gemini-5h")]
                || (matchingGroup && [window isEqual:@"5h"]);
            double remaining = 0;
            NSTimeInterval reset = 0;
            if ((!weekly && !fiveHour) || !CLBReadNumber(bucket[@"remaining_fraction"], &remaining)) continue;
            remaining = fmin(100.0, fmax(0.0, remaining * 100.0));
            if (!CLBTimestamp(bucket[@"reset_time"], &reset) || reset <= 0) {
                if (claude && fiveHour && (!bucket[@"reset_time"] || bucket[@"reset_time"] == NSNull.null))
                    fiveHourWithoutReset = @(remaining);
                continue;
            }
            limits[weekly ? @"secondary" : @"primary"] = @{
                @"used_percent": @(100.0 - remaining),
                @"window_minutes": @(weekly ? 10080 : 300),
                @"resets_at": @(reset),
            };
        }
    }
    CLBQuotaSnapshot *snapshot = CLBSnapshotFromLimits(limits, now, now);
    if (snapshot && fiveHourWithoutReset && !snapshot.hasFiveHourWindow) {
        snapshot.hasFiveHourWindow = YES;
        snapshot.fiveHourRemainingPercent = fiveHourWithoutReset.doubleValue;
        snapshot.fiveHourUsedPercent = 100.0 - snapshot.fiveHourRemainingPercent;
        snapshot.fiveHourWindowMinutes = 300;
        snapshot.fiveHourResetAt = 0;
    }
    return snapshot;
}

CLBQuotaSnapshot *CLBQuotaSnapshotFromAgyUsage(NSDictionary *payload, NSTimeInterval now) {
    return CLBQuotaSnapshotFromAgyGroup(payload, now, NO);
}
CLBQuotaSnapshot *CLBQuotaSnapshotFromAgyClaudeUsage(NSDictionary *payload, NSTimeInterval now) {
    return CLBQuotaSnapshotFromAgyGroup(payload, now, YES);
}

void CLBReadLatestAgyQuotas(CLBQuotaSnapshot **geminiSnapshot, CLBQuotaSnapshot **claudeSnapshot, NSError **error) {
    if (geminiSnapshot) *geminiSnapshot = nil;
    if (claudeSnapshot) *claudeSnapshot = nil;
    if (error) *error = nil;
    NSFileManager *files = NSFileManager.defaultManager;
    NSString *executable = @"/opt/homebrew/bin/agy";
    if (![files isExecutableFileAtPath:executable]) {
        executable = nil;
        for (NSString *directory in [NSProcessInfo.processInfo.environment[@"PATH"] componentsSeparatedByString:@":"]) {
            NSString *candidate = [(directory.length ? directory : @".") stringByAppendingPathComponent:@"agy"];
            if ([files isExecutableFileAtPath:candidate]) { executable = candidate; break; }
        }
    }
    if (!executable) {
        if (error) *error = CLBAccountError(@"未找到 agy 命令");
        return;
    }
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:executable];
    task.arguments = @[@"usage", @"--json"];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    NSError *launchError = nil;
    if (![task launchAndReturnError:&launchError]) {
        if (error) *error = launchError;
        return;
    }
    dispatch_semaphore_t outputDone = dispatch_semaphore_create(0);
    __block NSData *output = nil;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        output = [pipe.fileHandleForReading readDataToEndOfFile];
        dispatch_semaphore_signal(outputDone);
    });
    dispatch_semaphore_t exited = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        [task waitUntilExit];
        dispatch_semaphore_signal(exited);
    });
    dispatch_time_t deadline = dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC);
    BOOL timeout = dispatch_semaphore_wait(exited, deadline) != 0;
    if (timeout) {
        kill(task.processIdentifier, SIGKILL);
        if (error) *error = CLBAccountError(@"Gemini 额度查询超时");
        return;
    }
    if (dispatch_semaphore_wait(outputDone, deadline) != 0 || task.terminationStatus != 0) {
        if (error) *error = CLBAccountError(@"Gemini 额度查询失败");
        return;
    }
    id payload = [NSJSONSerialization JSONObjectWithData:output options:0 error:nil];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    CLBQuotaSnapshot *gemini = CLBQuotaSnapshotFromAgyUsage(payload, now);
    CLBQuotaSnapshot *claude = CLBQuotaSnapshotFromAgyClaudeUsage(payload, now);
    if (geminiSnapshot) *geminiSnapshot = gemini;
    if (claudeSnapshot) *claudeSnapshot = claude;
    if (!gemini && !claude && error) *error = CLBAccountError(@"agy 没有返回可用的周额度");
}

CLBQuotaSnapshot *CLBReadLatestGeminiQuota(NSError **error) {
    CLBQuotaSnapshot *snapshot = nil;
    CLBReadLatestAgyQuotas(&snapshot, NULL, error);
    if (!snapshot && error && !*error) *error = CLBAccountError(@"Gemini 没有返回可用的周额度");
    return snapshot;
}

// Credentials go only to this fixed account endpoint; never follow a redirect.
@interface CLBUsageSessionDelegate : NSObject <NSURLSessionTaskDelegate>
@end
@implementation CLBUsageSessionDelegate
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response
    newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler {
    (void)session; (void)task; (void)response; (void)request;
    completionHandler(nil);
}
@end

static NSError *CLBAccountError(NSString *description) {
    return [NSError errorWithDomain:CLBQuotaErrorDomain code:2
        userInfo:@{NSLocalizedDescriptionKey: description}];
}

static NSString *CLBCodexHome(void) {
    NSString *configured = NSProcessInfo.processInfo.environment[@"CODEX_HOME"];
    return configured.length ? configured : [NSHomeDirectory() stringByAppendingPathComponent:@".codex"];
}

static CLBQuotaSnapshot *CLBReadAccountQuota(NSError **error) {
    NSData *authData = [NSData dataWithContentsOfFile:
        [CLBCodexHome() stringByAppendingPathComponent:@"auth.json"]];
    id auth = authData ? [NSJSONSerialization JSONObjectWithData:authData options:0 error:nil] : nil;
    id tokens = [auth isKindOfClass:NSDictionary.class] ? auth[@"tokens"] : nil;
    id accessToken = [tokens isKindOfClass:NSDictionary.class] ? tokens[@"access_token"] : nil;
    id accountID = [tokens isKindOfClass:NSDictionary.class] ? tokens[@"account_id"] : nil;
    if (![accessToken isKindOfClass:NSString.class] || ![accessToken length]
        || ![accountID isKindOfClass:NSString.class] || ![accountID length]) {
        if (error) *error = CLBAccountError(@"请先在 Codex 中登录账户");
        return nil;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:
        [NSURL URLWithString:@"https://chatgpt.com/backend-api/wham/usage"]];
    request.timeoutInterval = 8;
    request.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    [request setValue:[@"Bearer " stringByAppendingString:accessToken] forHTTPHeaderField:@"Authorization"];
    [request setValue:accountID forHTTPHeaderField:@"ChatGPT-Account-Id"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    [request setValue:@"codex_cli_rs" forHTTPHeaderField:@"originator"];
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.timeoutIntervalForResource = 8;
    configuration.HTTPCookieStorage = nil;
    configuration.URLCache = nil;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration
        delegate:[CLBUsageSessionDelegate new] delegateQueue:nil];
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block NSData *body;
    __block NSHTTPURLResponse *response;
    __block NSError *networkError;
    NSURLSessionDataTask *task = [session dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *urlResponse, NSError *failure) {
            body = data;
            if ([urlResponse isKindOfClass:NSHTTPURLResponse.class]) response = (id)urlResponse;
            networkError = failure;
            dispatch_semaphore_signal(done);
        }];
    [task resume];
    BOOL timedOut = dispatch_semaphore_wait(done,
        dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC)) != 0;
    [session invalidateAndCancel];
    if (timedOut) {
        if (error) *error = CLBAccountError(@"额度查询超时");
        return nil;
    }
    if (networkError || response.statusCode != 200) {
        NSString *message = response.statusCode == 401
            ? @"Codex 登录已失效，请在 Codex 中重新登录"
            : @"无法连接账户额度服务";
        if (error) *error = CLBAccountError(message);
        return nil;
    }
    id usage = body ? [NSJSONSerialization JSONObjectWithData:body options:0 error:nil] : nil;
    if ([usage isKindOfClass:NSDictionary.class]) {
        id responseAccount = usage[@"account_id"];
        if ([responseAccount isKindOfClass:NSString.class] && [responseAccount length]
            && ![responseAccount isEqual:accountID]) {
            if (error) *error = CLBAccountError(@"额度服务返回的账户与 Codex 登录账户不一致");
            return nil;
        }
    }
    CLBQuotaSnapshot *snapshot = CLBQuotaSnapshotFromAccountUsage(usage,
        NSDate.date.timeIntervalSince1970);
    if (!snapshot && error) *error = CLBAccountError(@"账户服务没有返回可用的周额度");
    return snapshot;
}

NSInteger CLBCurrentPeriodForCycle(NSTimeInterval now,
                                   NSTimeInterval resetAt,
                                   NSInteger windowMinutes) {
    NSTimeInterval cycleStart = resetAt - windowMinutes * 60.0;
    double period = floor((now - cycleStart) / 86400.0) + 1;
    return (NSInteger)fmin(7.0, fmax(1.0, period));
}

NSString *CLBQuotaCycleIdentity(NSTimeInterval resetAt, NSInteger windowMinutes) {
    return [NSString stringWithFormat:@"%.3f:%ld", resetAt, (long)windowMinutes];
}

static CLBQuotaSnapshot *CLBNewerSnapshot(CLBQuotaSnapshot *current,
                                          CLBQuotaSnapshot *candidate) {
    if (!candidate) return current;
    if (!current || candidate.snapshotTimestamp >= current.snapshotTimestamp) return candidate;
    return current;
}

static void CLBScanFile(NSURL *url,
                        NSTimeInterval now,
                        CLBQuotaSnapshot * __strong *latestExplicit,
                        CLBQuotaSnapshot * __strong *latestLegacy) {
    FILE *file = fopen(url.fileSystemRepresentation, "r");
    if (!file) return;

    char *line = NULL;
    size_t capacity = 0;
    ssize_t length = 0;
    while ((length = getline(&line, &capacity, file)) >= 0) {
        if (!strstr(line, "\"event_msg\"")
            || !strstr(line, "\"token_count\"")
            || !strstr(line, "\"rate_limits\"")) continue;

        @autoreleasepool {
            NSData *data = [NSData dataWithBytes:line length:(NSUInteger)length];
            id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (![object isKindOfClass:NSDictionary.class]) continue;
            BOOL explicitAccount = NO;
            CLBQuotaSnapshot *candidate = CLBSnapshotFromRecord(object, now, &explicitAccount);
            if (!candidate) continue;
            if (explicitAccount) {
                *latestExplicit = CLBNewerSnapshot(*latestExplicit, candidate);
            } else {
                *latestLegacy = CLBNewerSnapshot(*latestLegacy, candidate);
            }
        }
    }
    free(line);
    fclose(file);
}

CLBQuotaSnapshot *CLBReadLatestWeeklyQuota(NSURL *sessionsRoot, NSError **error) {
    if (error) *error = nil;
    NSError *accountError = nil;
    if (!sessionsRoot) {
        CLBQuotaSnapshot *live = CLBReadAccountQuota(&accountError);
        if (live) return live;
        NSString *path = [CLBCodexHome() stringByAppendingPathComponent:@"sessions"];
        sessionsRoot = [NSURL fileURLWithPath:path isDirectory:YES];
    }

    NSArray<NSURLResourceKey> *keys = @[
        NSURLIsRegularFileKey,
        NSURLContentModificationDateKey,
    ];
    NSDirectoryEnumerator<NSURL *> *enumerator = [NSFileManager.defaultManager
        enumeratorAtURL:sessionsRoot
        includingPropertiesForKeys:keys
        options:NSDirectoryEnumerationSkipsHiddenFiles
        errorHandler:^BOOL(NSURL *url, NSError *enumerationError) {
            (void)url;
            (void)enumerationError;
            return YES;
        }];

    NSMutableArray<NSDictionary *> *files = [NSMutableArray array];
    for (NSURL *url in enumerator) {
        if (![url.pathExtension.lowercaseString isEqual:@"jsonl"]) continue;
        NSDictionary *values = [url resourceValuesForKeys:keys error:nil];
        if (![values[NSURLIsRegularFileKey] boolValue]) continue;
        NSDate *modified = values[NSURLContentModificationDateKey] ?: NSDate.distantPast;
        [files addObject:@{@"url": url, @"modified": modified}];
    }
    [files sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        NSComparisonResult order = [right[@"modified"] compare:left[@"modified"]];
        if (order != NSOrderedSame) return order;
        return [[left[@"url"] path] compare:[right[@"url"] path]];
    }];

    CLBQuotaSnapshot *latestExplicit = nil;
    CLBQuotaSnapshot *latestLegacy = nil;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    for (NSDictionary *file in files) {
        NSDate *modified = file[@"modified"];
        if (latestExplicit && modified.timeIntervalSince1970 <= latestExplicit.snapshotTimestamp) {
            break;
        }

        CLBScanFile(file[@"url"], now, &latestExplicit, &latestLegacy);
    }

    CLBQuotaSnapshot *result = latestExplicit ?: latestLegacy;
    if (error && accountError) *error = accountError;
    if (!result && error) {
        *error = accountError ?: [NSError errorWithDomain:CLBQuotaErrorDomain
                                     code:1
                                 userInfo:@{NSLocalizedDescriptionKey:
                                     @"没有找到可用的 Codex 周额度快照"}];
    }
    return result;
}
