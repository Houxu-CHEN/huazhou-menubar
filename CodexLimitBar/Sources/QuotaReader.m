#import "QuotaReader.h"

#include <math.h>
#include <stdio.h>
#include <string.h>

static NSString *const CLBQuotaErrorDomain = @"io.github.Houxu-CHEN.Huazhou.QuotaReader";

@interface CLBQuotaSnapshot ()

@property(nonatomic, readwrite) double usedPercent;
@property(nonatomic, readwrite) double remainingPercent;
@property(nonatomic, readwrite) NSTimeInterval resetAt;
@property(nonatomic, readwrite) NSInteger windowMinutes;
@property(nonatomic, readwrite) NSTimeInterval cycleStart;
@property(nonatomic, copy, readwrite) NSString *cycleIdentity;
@property(nonatomic, readwrite) NSTimeInterval snapshotTimestamp;
@property(nonatomic, readwrite) NSInteger currentPeriod;
@property(nonatomic, readwrite, getter=isExpired) BOOL expired;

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
        || minutesValue > NSIntegerMax || resetValue <= 0) return NO;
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

static CLBQuotaSnapshot *CLBSnapshotFromRecord(
    NSDictionary *record,
    NSTimeInterval now,
    BOOL *isExplicitAccount
) {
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
    BOOL legacyAccount = limitID == nil;
    if (!explicitAccount && !legacyAccount) return nil;

    NSDictionary *window = CLBWeeklyWindow(limits);
    double used = 0;
    NSInteger minutes = 0;
    NSTimeInterval resetAt = 0;
    if (!CLBWindowValues(window, &used, &minutes, &resetAt)) return nil;

    NSTimeInterval timestamp = 0;
    if (!CLBTimestamp(record[@"timestamp"], &timestamp)) return nil;
    CLBQuotaSnapshot *snapshot = [CLBQuotaSnapshot new];
    snapshot.usedPercent = used;
    snapshot.remainingPercent = 100.0 - used;
    snapshot.resetAt = resetAt;
    snapshot.windowMinutes = minutes;
    snapshot.cycleStart = resetAt - minutes * 60.0;
    snapshot.cycleIdentity = CLBQuotaCycleIdentity(resetAt, minutes);
    snapshot.snapshotTimestamp = timestamp;
    snapshot.currentPeriod = CLBCurrentPeriodForCycle(now, resetAt, minutes);
    snapshot.expired = now >= resetAt;
    if (isExplicitAccount) *isExplicitAccount = explicitAccount;
    return snapshot;
}

NSInteger CLBCurrentPeriodForCycle(NSTimeInterval now,
                                   NSTimeInterval resetAt,
                                   NSInteger windowMinutes) {
    NSTimeInterval cycleStart = resetAt - windowMinutes * 60.0;
    NSInteger period = (NSInteger)floor((now - cycleStart) / 86400.0) + 1;
    return MIN(7, MAX(1, period));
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
    if (!sessionsRoot) {
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@".codex/sessions"];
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
    if (!result && error) {
        *error = [NSError errorWithDomain:CLBQuotaErrorDomain
                                     code:1
                                 userInfo:@{NSLocalizedDescriptionKey:
                                     @"没有找到可用的 Codex 周额度快照"}];
    }
    return result;
}
