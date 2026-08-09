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
    expect(fabs(snapshot.usedPercent - 42) < 0.001, @"exclude newer model quotas");
    expect(fabs(snapshot.remainingPercent - 58) < 0.001, @"calculate remaining percent");
    expect(snapshot.windowMinutes == 10080, @"select weekly primary window");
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

static int printLiveSnapshot(void) {
    NSError *error = nil;
    CLBQuotaSnapshot *snapshot = CLBReadLatestWeeklyQuota(nil, &error);
    if (!snapshot) {
        fprintf(stderr, "LIVE_FAIL: quota unavailable\n");
        return 1;
    }
    printf("usedPercent=%.1f remainingPercent=%.1f currentPeriod=%ld windowMinutes=%ld resetAt=%.0f\n",
           snapshot.usedPercent,
           snapshot.remainingPercent,
           (long)snapshot.currentPeriod,
           (long)snapshot.windowMinutes,
           snapshot.resetAt);
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--live") == 0) return printLiveSnapshot();
        runSyntheticTests();
        printf("QuotaReaderTests: PASS (%d checks)\n", checks);
    }
    return 0;
}
