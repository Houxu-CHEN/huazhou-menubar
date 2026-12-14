#import <Foundation/Foundation.h>
#import "QuotaReader.h"

#include <math.h>
#include <stdio.h>
#include <string.h>

static int checks = 0;

static void expect(BOOL condition, NSString *message) {
    checks += 1;
    if (condition) return;
    fprintf(stderr, "FAIL: %s\n", message.UTF8String);
    exit(1);
}

static NSString *timestamp(NSDate *date) {
    NSISO8601DateFormatter *formatter = [NSISO8601DateFormatter new];
    formatter.formatOptions = NSISO8601DateFormatWithInternetDateTime
        | NSISO8601DateFormatWithFractionalSeconds;
    return [formatter stringFromDate:date];
}

static NSDictionary *window(double used, NSInteger minutes, NSTimeInterval resetAt) {
    return @{
        @"used_percent": @(used),
        @"window_minutes": @(minutes),
        @"resets_at": @((NSInteger)resetAt),
    };
}

static NSDictionary *record(NSDate *date,
                            id limitID,
                            NSDictionary *primary,
                            id secondary) {
    NSMutableDictionary *limits = [@{
        @"primary": primary,
        @"secondary": secondary ?: NSNull.null,
    } mutableCopy];
    if (limitID) limits[@"limit_id"] = limitID;
    return @{
        @"timestamp": timestamp(date),
        @"type": @"event_msg",
        @"payload": @{
            @"type": @"token_count",
            @"rate_limits": limits,
        },
    };
}

static NSURL *temporaryRoot(NSString *name) {
    NSURL *root = [NSFileManager.defaultManager.temporaryDirectory
        URLByAppendingPathComponent:[NSString stringWithFormat:@"CLB-%@-%@", name, NSUUID.UUID.UUIDString]
        isDirectory:YES];
    expect([NSFileManager.defaultManager createDirectoryAtURL:root
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil], @"create fixture root");
    return root;
}

static void writeLines(NSURL *url, NSArray *lines) {
    expect([NSFileManager.defaultManager createDirectoryAtURL:url.URLByDeletingLastPathComponent
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil], @"create fixture directory");
    NSMutableData *data = [NSMutableData data];
    for (id line in lines) {
        NSData *encoded = [line isKindOfClass:NSString.class]
            ? [line dataUsingEncoding:NSUTF8StringEncoding]
            : [NSJSONSerialization dataWithJSONObject:line options:0 error:nil];
        expect(encoded != nil, @"encode fixture line");
        [data appendData:encoded];
        [data appendBytes:"\n" length:1];
    }
    expect([data writeToURL:url atomically:YES], @"write fixture file");
}

static void setModified(NSURL *url, NSDate *date) {
    expect([NSFileManager.defaultManager setAttributes:@{NSFileModificationDate: date}
                                           ofItemAtPath:url.path
                                                  error:nil], @"set fixture mtime");
}

static void removeRoot(NSURL *root) {
    expect([NSFileManager.defaultManager removeItemAtURL:root error:nil], @"remove fixture root");
}

static void runSyntheticTests(void) {
    NSDate *now = NSDate.date;
    NSTimeInterval weeklyReset = now.timeIntervalSince1970 + 4.5 * 86400.0;
    NSDictionary *liveWeek = @{@"used_percent": @73, @"limit_window_seconds": @604800,
        @"reset_at": @(floor(weeklyReset))};
    NSDictionary *liveFive = @{@"used_percent": @12, @"limit_window_seconds": @18000,
        @"reset_at": @(floor(now.timeIntervalSince1970 + 300))};
    CLBQuotaSnapshot *live = CLBQuotaSnapshotFromAccountUsage(@{
        @"rate_limit": @{@"primary_window": liveFive, @"secondary_window": liveWeek},
        @"additional_rate_limits": @[@{@"rate_limit": @{@"primary_window": @{
            @"used_percent": @99, @"limit_window_seconds": @604800, @"reset_at": @(weeklyReset)}}}],
        @"code_review_rate_limit": @{@"primary_window": liveWeek},
    }, now.timeIntervalSince1970);
    expect(live.fromAccountAPI && fabs(live.usedPercent - 73) < 0.001,
        @"read live core account quota and ignore model/review buckets");
    expect(live.hasFiveHourWindow && fabs(live.fiveHourRemainingPercent - 88) < 0.001,
        @"read live five-hour quota");
    expect(live.snapshotTimestamp == now.timeIntervalSince1970
        && [live.cycleIdentity isEqual:CLBQuotaCycleIdentity(floor(weeklyReset), 10080)],
        @"use query time and preserve official cycle identity");
    CLBQuotaSnapshot *weeklyOnly = CLBQuotaSnapshotFromAccountUsage(@{
        @"rate_limit": @{@"primary_window": liveWeek, @"secondary_window": NSNull.null},
    }, now.timeIntervalSince1970);
    expect(weeklyOnly && !weeklyOnly.hasFiveHourWindow && weeklyOnly.usedPercent == 73,
        @"weekly-only plan works without fabricating five-hour quota");
    expect(CLBQuotaSnapshotFromAccountUsage(@{@"rate_limit": @{
        @"primary_window": liveFive}}, now.timeIntervalSince1970) == nil,
        @"five-hour quota cannot stand in for a missing weekly quota");
    for (id invalid in @[@{}, @{@"rate_limit": NSNull.null}, @{@"rate_limit": @{
        @"primary_window": @{@"used_percent": @YES, @"limit_window_seconds": @604800,
            @"reset_at": @(weeklyReset)}}}, @{@"rate_limit": @{
        @"primary_window": @{@"used_percent": @101, @"limit_window_seconds": @604800,
            @"reset_at": @(weeklyReset)}}}, @{@"rate_limit": @{
        @"primary_window": @{@"used_percent": @12, @"limit_window_seconds": @604801,
            @"reset_at": @(weeklyReset)}}}]) {
        expect(CLBQuotaSnapshotFromAccountUsage(invalid, now.timeIntervalSince1970) == nil,
            @"reject malformed account data without substituting zero usage");
    }
    NSURL *root = temporaryRoot(@"explicit");
    NSURL *modelFile = [root URLByAppendingPathComponent:@"new/model.jsonl"];
    NSURL *accountFile = [root URLByAppendingPathComponent:@"account.jsonl"];
    NSURL *oldFile = [root URLByAppendingPathComponent:@"old/account.jsonl"];

    NSDictionary *irrelevant = @{
        @"timestamp": timestamp([now dateByAddingTimeInterval:-1]),
        @"type": @"response_item",
        @"payload": @{
            @"type": @"token_count",
            @"rate_limits": @{
                @"limit_id": @"codex",
                @"primary": window(98, 10080, weeklyReset),
            },
        },
    };
    NSDictionary *irrelevantPayload = @{
        @"timestamp": timestamp(now),
        @"type": @"event_msg",
        @"payload": @{
            @"type": @"web_search",
            @"rate_limits": @{
                @"limit_id": @"codex",
                @"primary": window(100, 10080, weeklyReset),
            },
        },
    };
    writeLines(modelFile, @[
        irrelevant,
        irrelevantPayload,
        record([now dateByAddingTimeInterval:-2], @"codex_bengalfox",
               window(99, 10080, weeklyReset), nil),
        record([now dateByAddingTimeInterval:-3], @"Spark",
               window(97, 10080, weeklyReset), nil),
    ]);
    writeLines(accountFile, @[
        record([now dateByAddingTimeInterval:-120], @"codex",
               window(4, 300, now.timeIntervalSince1970 + 300),
               window(21, 10080, weeklyReset)),
        @"{bad-json",
        record([now dateByAddingTimeInterval:-30], @"codex",
               window(42, 10080, weeklyReset),
               window(5, 300, now.timeIntervalSince1970 + 300)),
    ]);
    writeLines(oldFile, @[
        record([now dateByAddingTimeInterval:-240], @"codex",
               window(77, 10080, weeklyReset), nil),
    ]);
    setModified(modelFile, now);
    setModified(accountFile, [now dateByAddingTimeInterval:-10]);
    setModified(oldFile, [now dateByAddingTimeInterval:-60]);

    NSError *error = nil;
    CLBQuotaSnapshot *snapshot = CLBReadLatestWeeklyQuota(root, &error);
    expect(snapshot != nil && error == nil, @"read explicit account snapshot");
    expect(!snapshot.fromAccountAPI, @"local snapshots retain their original source");
    expect(fabs(snapshot.usedPercent - 42) < 0.001, @"exclude newer model quotas");
    expect(fabs(snapshot.remainingPercent - 58) < 0.001, @"calculate remaining percent");
    expect(snapshot.windowMinutes == 10080, @"select weekly primary window");
    expect(snapshot.hasFiveHourWindow
        && fabs(snapshot.fiveHourUsedPercent - 5) < 0.001
        && fabs(snapshot.fiveHourRemainingPercent - 95) < 0.001
        && fabs(snapshot.fiveHourResetAt - floor(now.timeIntervalSince1970 + 300)) < 0.001
        && snapshot.fiveHourWindowMinutes == 300,
        @"read five-hour window from the same account snapshot");
    expect(snapshot.currentPeriod == 3, @"derive official 24-hour period");
    expect(fabs(snapshot.resetAt - floor(weeklyReset)) < 0.001, @"return weekly reset");
    expect(fabs(snapshot.cycleStart - (floor(weeklyReset) - 10080 * 60.0)) < 0.001,
        @"return official cycle start");
    expect([snapshot.cycleIdentity isEqual:CLBQuotaCycleIdentity(snapshot.resetAt, 10080)],
        @"return stable cycle identity");
    expect(!snapshot.isExpired, @"active snapshot is not expired");

    NSTimeInterval nonMondayStart = 1785903420.0;
    NSTimeInterval nonMondayReset = nonMondayStart + 7 * 86400.0;
    expect(CLBCurrentPeriodForCycle(nonMondayStart, nonMondayReset, 10080) == 1,
        @"non-Monday cycle starts at period 1");
    expect(CLBCurrentPeriodForCycle(nonMondayStart + 86399, nonMondayReset, 10080) == 1,
        @"23:59 remains period 1");
    expect(CLBCurrentPeriodForCycle(nonMondayStart + 86400, nonMondayReset, 10080) == 2,
        @"24 hours starts period 2");
    expect(CLBCurrentPeriodForCycle(nonMondayStart + 6 * 86400, nonMondayReset, 10080) == 7,
        @"six days starts period 7");
    NSString *sameIdentity = CLBQuotaCycleIdentity(nonMondayReset, 10080);
    expect([sameIdentity isEqual:CLBQuotaCycleIdentity(nonMondayReset, 10080)],
        @"same reset and window keep identity");
    expect(![sameIdentity isEqual:CLBQuotaCycleIdentity(nonMondayReset + 60, 10080)],
        @"reset jump changes identity");
    expect(![sameIdentity isEqual:CLBQuotaCycleIdentity(nonMondayReset, 1440)],
        @"window change changes identity");
    removeRoot(root);

    NSURL *legacyRoot = temporaryRoot(@"legacy");
    NSURL *legacyFile = [legacyRoot URLByAppendingPathComponent:@"legacy.jsonl"];
    writeLines(legacyFile, @[
        record([now dateByAddingTimeInterval:-10], NSNull.null,
               window(96, 10080, weeklyReset), nil),
        record([now dateByAddingTimeInterval:-20], nil,
               window(3, 300, now.timeIntervalSince1970 + 300),
               window(31, 10080, weeklyReset)),
        record([now dateByAddingTimeInterval:-5], @"codex_bengalfox",
               window(95, 10080, weeklyReset), nil),
    ]);
    CLBQuotaSnapshot *legacy = CLBReadLatestWeeklyQuota(legacyRoot, &error);
    expect(legacy != nil && error == nil, @"read missing-limit-id fallback");
    expect(fabs(legacy.usedPercent - 31) < 0.001, @"reject null and model limit ids");
    expect(legacy.windowMinutes == 10080, @"select weekly secondary window");
    removeRoot(legacyRoot);

    NSURL *emptyRoot = temporaryRoot(@"empty");
    writeLines([emptyRoot URLByAppendingPathComponent:@"bad.jsonl"], @[
        @"not-json",
        record(now, @"codex", window(7, 300, now.timeIntervalSince1970 + 300), nil),
    ]);
    expect(CLBReadLatestWeeklyQuota(emptyRoot, &error) == nil, @"return nil without weekly quota");
    expect(error != nil, @"return generic unavailable error");
    removeRoot(emptyRoot);

    NSURL *expiredRoot = temporaryRoot(@"expired");
    NSTimeInterval expiredReset = now.timeIntervalSince1970 - 3600;
    writeLines([expiredRoot URLByAppendingPathComponent:@"expired.jsonl"], @[
        record([now dateByAddingTimeInterval:-30], @"codex",
               window(64, 10080, expiredReset), nil),
    ]);
    CLBQuotaSnapshot *expired = CLBReadLatestWeeklyQuota(expiredRoot, &error);
    expect(expired != nil && error == nil, @"return last real expired snapshot");
    expect(expired.isExpired, @"mark old snapshot expired");
    expect(fabs(expired.usedPercent - 64) < 0.001
        && fabs(expired.remainingPercent - 36) < 0.001,
        @"expired snapshot does not fabricate quota");
    expect(expired.currentPeriod == 7, @"expired snapshot clamps to period 7");
    removeRoot(expiredRoot);
}

static void testAgyUsage(void) {
    NSTimeInterval now = 1796980000;
    NSDictionary *weekly = @{@"id": @"gemini-weekly", @"window": @"weekly",
        @"remaining_fraction": @0.5149701833724976, @"reset_time": @"2026-12-16T08:58:41Z"};
    NSDictionary *five = @{@"id": @"gemini-5h", @"window": @"5h",
        @"remaining_fraction": @0.9572587609291077, @"reset_time": @"2026-12-11T12:49:30Z"};
    NSDictionary *(^payload)(NSArray *) = ^NSDictionary *(NSArray *buckets) {
        return @{@"status": @"SUCCESS", @"command": @{@"data": @{@"groups": @[
            @{@"name": @"Gemini Models", @"buckets": buckets}]}}};
    };
    CLBQuotaSnapshot *snapshot = CLBQuotaSnapshotFromAgyUsage(payload(@[weekly, five]), now);
    expect(snapshot != nil && snapshot.windowMinutes == 10080 && snapshot.hasFiveHourWindow
        && snapshot.fiveHourWindowMinutes == 300, @"agy reads both windows");
    expect(fabs(snapshot.remainingPercent - 51.49701833724976) < 0.0001
        && fabs(snapshot.fiveHourRemainingPercent - 95.72587609291077) < 0.0001,
        @"agy converts remaining fractions");
    expect(snapshot.resetAt == 1797411521 && snapshot.fiveHourResetAt == 1796993370,
        @"agy parses UTC reset times");
    snapshot = CLBQuotaSnapshotFromAgyUsage(payload(@[weekly]), now);
    expect(snapshot != nil && !snapshot.hasFiveHourWindow, @"agy allows missing five-hour bucket");
    snapshot = CLBQuotaSnapshotFromAgyUsage(payload(@[weekly,
        @{@"id": @"gemini-5h", @"remaining_fraction": @0.5}]), now);
    expect(snapshot != nil && !snapshot.hasFiveHourWindow, @"agy requires five-hour reset");
    expect(CLBQuotaSnapshotFromAgyUsage(@{}, now) == nil
        && CLBQuotaSnapshotFromAgyUsage(@{@"status": @"ERROR"}, now) == nil
        && CLBQuotaSnapshotFromAgyUsage(payload(@[]), now) == nil,
        @"agy rejects empty and error payloads");
    snapshot = CLBQuotaSnapshotFromAgyUsage(payload(@[@{@"id": @"gemini-weekly",
        @"remaining_fraction": @1.5, @"reset_time": @"2026-12-16T08:58:41Z"}]), now);
    expect(snapshot.remainingPercent == 100.0, @"agy clamps remaining percentage");
    NSDictionary *claudePayload = @{@"status": @"SUCCESS", @"command": @{@"data": @{@"groups": @[
        @{@"name": @"Claude and GPT models", @"buckets": @[
            @{@"id": @"3p-weekly", @"remaining_fraction": @0.6, @"reset_time": @"2026-12-16T08:58:41Z"},
            @{@"id": @"3p-5h", @"remaining_fraction": @0.35, @"reset_time": NSNull.null}
        ]}]}}};
    snapshot = CLBQuotaSnapshotFromAgyClaudeUsage(claudePayload, now);
    expect(snapshot && snapshot.hasFiveHourWindow && snapshot.fiveHourWindowMinutes == 300
        && snapshot.fiveHourResetAt == 0 && fabs(snapshot.fiveHourRemainingPercent - 35) < 0.001
        && fabs(snapshot.fiveHourUsedPercent - 65) < 0.001, @"agy Claude reads five-hour quota without reset");
}

static void testClaudeUsage(void) {
    NSTimeInterval now = 1797142000;
    CLBQuotaSnapshot *snapshot = CLBQuotaSnapshotFromClaudeUsage(@{
        @"source": @"mock", @"updated_at": @1797141000,
        @"weekly": @{@"used_percent": @28.0, @"window_minutes": @10080, @"resets_at": @1797600000},
        @"five_hour": @{@"used_percent": @35.0, @"window_minutes": @300, @"resets_at": @1797160000}
    }, now);
    expect(snapshot && snapshot.usedPercent == 28 && snapshot.remainingPercent == 72
        && snapshot.windowMinutes == 10080 && snapshot.resetAt == 1797600000
        && snapshot.snapshotTimestamp == 1797141000
        && [snapshot.cycleIdentity isEqualToString:@"1797600000.000:10080"],
        @"Claude standard weekly window and update time");
    expect(snapshot.hasFiveHourWindow && snapshot.fiveHourUsedPercent == 35
        && snapshot.fiveHourRemainingPercent == 65 && snapshot.fiveHourResetAt == 1797160000
        && snapshot.fiveHourWindowMinutes == 300, @"Claude standard five-hour window");
    snapshot = CLBQuotaSnapshotFromClaudeUsage(@{
        @"secondary": @{@"remaining_percent": @62.5, @"resets_at": @"2026-12-16T08:58:41Z"},
        @"primary": @{@"remaining_fraction": @0.25, @"resets_at": @"2026-12-11T12:49:30.500Z"}
    }, now);
    expect(snapshot && snapshot.usedPercent == 37.5 && snapshot.remainingPercent == 62.5
        && snapshot.windowMinutes == 10080 && snapshot.resetAt == 1797411521
        && snapshot.snapshotTimestamp == now, @"Claude secondary alias, ISO reset and defaults");
    expect(snapshot.hasFiveHourWindow && snapshot.fiveHourRemainingPercent == 25
        && snapshot.fiveHourWindowMinutes == 300 && snapshot.fiveHourResetAt == 1796993370.5,
        @"Claude primary alias and fractional ISO reset");
    NSDictionary *weekly = @{@"used_percent": @0, @"window_minutes": @1440, @"resets_at": @1797600000};
    snapshot = CLBQuotaSnapshotFromClaudeUsage(@{
        @"weekly": weekly,
        @"five_hour": @{@"remaining_percent": @101, @"resets_at": @1797160000}
    }, now);
    expect(snapshot && snapshot.windowMinutes == 1440 && !snapshot.hasFiveHourWindow,
        @"Claude accepts an explicit weekly length and ignores an unusable optional window");
    for (NSDictionary *window in @[
        @{@"remaining_fraction": @1.5, @"resets_at": @1797600000},
        @{@"used_percent": @YES, @"resets_at": @1797600000},
        @{@"used_percent": @28, @"resets_at": @"invalid"},
        @{@"used_percent": @28, @"window_minutes": @0, @"resets_at": @1797600000}
    ]) {
        expect(CLBQuotaSnapshotFromClaudeUsage(@{@"weekly": window}, now) == nil,
            @"Claude rejects an invalid required window");
    }
    expect(CLBQuotaSnapshotFromClaudeUsage(@{@"five_hour": weekly}, now) == nil,
        @"Claude requires a weekly window");
}

static void testClaudeFile(void) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSString *directory = [@"/private/tmp" stringByAppendingPathComponent:
        [@"huazhou-claude-reader-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    NSURL *url = [NSURL fileURLWithPath:[directory stringByAppendingPathComponent:@"claude-quota.json"]];
    expect([files createDirectoryAtPath:directory withIntermediateDirectories:NO attributes:nil error:nil],
        @"create isolated Claude fixture directory");
    @try {
        NSError *error = nil;
        expect(!CLBReadLatestClaudeQuota(url, &error) && [error.localizedDescription containsString:@"未检测到 Claude"],
            @"missing explicit Claude file returns a local read error");
        expect([@"{" writeToURL:url atomically:YES encoding:NSUTF8StringEncoding error:nil], @"write corrupt Claude fixture");
        expect(!CLBReadLatestClaudeQuota(url, &error) && [error.localizedDescription containsString:@"JSON 无法解析"],
            @"malformed Claude JSON returns a parsing error");
        expect([@"{}" writeToURL:url atomically:YES encoding:NSUTF8StringEncoding error:nil], @"write incomplete Claude fixture");
        expect(!CLBReadLatestClaudeQuota(url, &error) && [error.localizedDescription containsString:@"周额度窗口"],
            @"Claude JSON without a weekly window returns a schema error");
        expect([@"{\"weekly\":{\"used_percent\":30,\"resets_at\":1797600000}}"
            writeToURL:url atomically:YES encoding:NSUTF8StringEncoding error:nil], @"write valid Claude fixture");
        CLBQuotaSnapshot *snapshot = CLBReadLatestClaudeQuota(url, &error);
        expect(snapshot && snapshot.remainingPercent == 70 && !error, @"read a Claude file through its explicit URL");
    } @finally {
        [files removeItemAtPath:directory error:nil];
    }
}

static int printLiveSnapshot(void) {
    NSError *error = nil;
    CLBQuotaSnapshot *snapshot = CLBReadLatestWeeklyQuota(nil, &error);
    if (!snapshot) {
        fprintf(stderr, "LIVE_FAIL: quota unavailable\n");
        return 1;
    }
    if (error) fprintf(stderr, "Account query: %s\n", error.localizedDescription.UTF8String);
    printf("source=%s snapshotTimestamp=%.0f hasFiveHourWindow=%d usedPercent=%.1f remainingPercent=%.1f fiveHourUsedPercent=%.1f fiveHourRemainingPercent=%.1f currentPeriod=%ld windowMinutes=%ld resetAt=%.0f\n",
           snapshot.fromAccountAPI ? "account" : "local-cache",
           snapshot.snapshotTimestamp,
           snapshot.hasFiveHourWindow,
           snapshot.usedPercent,
           snapshot.remainingPercent,
           snapshot.fiveHourUsedPercent,
           snapshot.fiveHourRemainingPercent,
           (long)snapshot.currentPeriod,
           (long)snapshot.windowMinutes,
           snapshot.resetAt);
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--live") == 0) return printLiveSnapshot();
        if (argc == 3 && strcmp(argv[1], "--claude-fixture") == 0) {
            NSURL *url = [NSURL fileURLWithPath:@(argv[2])];
            NSError *error = nil;
            CLBQuotaSnapshot *snapshot = CLBReadLatestClaudeQuota(url, &error);
            if (!snapshot) {
                fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
                return 1;
            }
            printf("Claude fixture: weekly used %.2f%%, five-hour used %.2f%%\n",
                snapshot.usedPercent, snapshot.fiveHourUsedPercent);
            return 0;
        }
        runSyntheticTests();
        testAgyUsage();
        testClaudeUsage();
        testClaudeFile();
        printf("QuotaReaderTests: PASS (%d checks)\n", checks);
    }
    return 0;
}
