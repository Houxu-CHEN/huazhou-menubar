#import "CLBStatusBarView.h"
#include <assert.h>
#include <math.h>

static void TestVisibleProviders(void) {
    NSString *suite = [NSString stringWithFormat:@"huazhou.status-presentation-test.%d",
        NSProcessInfo.processInfo.processIdentifier];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    CLBVisibleProvidersMask legacyMasks[] = {1, 3, 3, 2, 4, 2};
    for (NSInteger mode = CLBStatusProviderCodex; mode <= CLBStatusProviderClaudeThirdParty; mode++) {
        [defaults removeObjectForKey:CLBVisibleProvidersMaskDefaultsKey];
        [defaults setInteger:mode forKey:CLBStatusProviderModeDefaultsKey];
        assert(CLBLoadVisibleProvidersMask(defaults) == legacyMasks[mode]);
        assert([defaults integerForKey:CLBVisibleProvidersMaskDefaultsKey] == (NSInteger)legacyMasks[mode]);
        assert([defaults integerForKey:CLBStatusProviderModeDefaultsKey] == mode);
    }
    CLBStatusProviderMode singleOrSplit[] = {
        CLBStatusProviderCodex, CLBStatusProviderCodex, CLBStatusProviderGemini, CLBStatusProviderSplitRing,
        CLBStatusProviderClaude, CLBStatusProviderSplitRing, CLBStatusProviderSplitRing, CLBStatusProviderSplitRing,
        CLBStatusProviderClaudeThirdParty, CLBStatusProviderSplitRing, CLBStatusProviderSplitRing,
        CLBStatusProviderSplitRing, CLBStatusProviderSplitRing, CLBStatusProviderSplitRing,
        CLBStatusProviderSplitRing, CLBStatusProviderSplitRing,
    };
    CLBVisibleProvidersMask order[][4] = {
        {0}, {1, 1, 1, 1}, {2, 2, 2, 2}, {1, 2, 1, 2},
        {4, 4, 4, 4}, {1, 4, 1, 4}, {2, 4, 2, 4}, {1, 2, 4, 1},
        {8, 8, 8, 8}, {1, 8, 1, 8}, {2, 8, 2, 8}, {1, 2, 8, 1},
        {4, 8, 4, 8}, {1, 4, 8, 1}, {2, 4, 8, 2}, {1, 2, 4, 8},
    };
    for (NSUInteger mask = 1; mask <= CLBAllVisibleProviders; mask++) {
        [defaults setInteger:mask forKey:CLBVisibleProvidersMaskDefaultsKey];
        assert(CLBLoadVisibleProvidersMask(defaults) == mask);
        assert(CLBStatusProviderModeForMask(mask, CLBStatusProviderSplitRing) == singleOrSplit[mask]);
        CLBStatusProviderMode rotate = singleOrSplit[mask] == CLBStatusProviderSplitRing
            ? CLBStatusProviderRotate : singleOrSplit[mask];
        assert(CLBStatusProviderModeForMask(mask, CLBStatusProviderRotate) == rotate);
        CLBVisibleProvidersMask provider = 0;
        for (NSUInteger step = 0; step < 4; step++) {
            provider = CLBNextVisibleProvider(mask, provider);
            assert(provider == order[mask][step]);
        }
    }
    [defaults removePersistentDomainForName:suite];
}

static void TestRingGeometry(void) {
    for (NSUInteger count = 2; count <= 3; count++) {
        const CGFloat span = count == 2 ? 180 : 120;
        for (NSUInteger index = 0; index < count; index++) {
            CLBRingArc track = CLBStatusSlotRingArc(100, index, count, NO, NO);
            CLBRingArc half = CLBStatusSlotRingArc(50, index, count, NO, NO);
            CLBRingArc empty = CLBStatusSlotRingArc(0, index, count, NO, NO);
            if (count == 3) {
                const CGFloat starts[] = {90.0, -30.0, -150.0};
                assert(track.clockwise && half.clockwise && empty.clockwise);
                assert(track.start == starts[index] && track.end == starts[index] - 108.0);
                assert(half.start == track.start && half.end == (track.start + track.end) / 2);
                assert(empty.start == track.start && empty.end == track.start);
                continue;
            }
            assert(!track.clockwise && !half.clockwise && !empty.clockwise);
            assert(track.end == 84 - span * index && track.end - track.start == span - 12);
            assert(half.start == track.start && half.end == (track.start + track.end) / 2);
            assert(empty.start == track.start && empty.end == track.start);

            CLBRingArc aligned = CLBStatusSlotRingArc(100, index, count, YES, NO);
            assert(aligned.end == 90 - span * index && aligned.end - aligned.start == span - 12);
        }
        if (count == 3) {
            CLBRingArc gift = CLBStatusSlotRingArc(100, 1, count, YES, YES);
            assert(gift.start == -30 && gift.end == -150 && gift.clockwise);
            continue;
        }
        CLBRingArc claude = CLBStatusSlotRingArc(100, count - 1, count, YES, NO);
        CLBRingArc gift = CLBStatusSlotRingArc(100, count - 2, count, YES, YES);
        CLBRingArc giftHalf = CLBStatusSlotRingArc(50, count - 2, count, YES, YES);
        assert(gift.start == (count == 2 ? -90 : -150) && gift.start == claude.end);
        assert(gift.end == (count == 2 ? 90 : -30));
        assert(!giftHalf.clockwise && giftHalf.start == gift.start && giftHalf.end == gift.start + span / 2);
    }
    CLBRingArc codexGeminiGift = CLBStatusSlotRingArc(100, 1, 2, NO, YES);
    assert(codexGeminiGift.start == -270 && codexGeminiGift.end == -90 && !codexGeminiGift.clockwise);
    for (NSUInteger index = 0; index < 4; index++) {
        CLBRingArc track = CLBStatusSlotRingArc(100, index, 4, NO, NO);
        CLBRingArc half = CLBStatusSlotRingArc(50, index, 4, NO, NO);
        assert(track.clockwise && track.start - track.end == 82.0);
        assert(half.start == track.start && half.end == (track.start + track.end) / 2.0);
    }
}

static void TestBatteryGeometry(void) {
    NSRect inner = NSMakeRect(3, 4, 15, 8);
    NSRect top = CLBStatusBatterySlot(inner, 0, 3);
    NSRect middle = CLBStatusBatterySlot(inner, 1, 3);
    NSRect bottom = CLBStatusBatterySlot(inner, 2, 3);
    assert(NSEqualRects(top, NSMakeRect(3, 10, 15, 2)));
    assert(NSEqualRects(middle, NSMakeRect(3, 7, 15, 2)));
    assert(NSEqualRects(bottom, NSMakeRect(3, 4, 15, 2)));
    for (NSUInteger count = 2; count <= 4; count++) {
        for (NSUInteger index = 0; index < count; index++) {
            NSRect row = CLBStatusBatterySlot(inner, index, count);
            CLBGeminiBatterySegments segments = CLBGeminiBatterySlotSegments(row);
            assert(NSEqualRects(segments.main, NSMakeRect(3, NSMinY(row), 10.5, NSHeight(row))));
            assert(NSEqualRects(segments.thirdParty, NSMakeRect(14.5, NSMinY(row), 3.5, NSHeight(row))));
            NSRect half = CLBStatusBatteryFill(segments.thirdParty, 50);
            assert(NSEqualRects(half, NSMakeRect(14.5, NSMinY(row), 1.75, NSHeight(row))));
            assert(NSWidth(CLBStatusBatteryFill(row, -5)) == 0);
            assert(NSWidth(CLBStatusBatteryFill(row, NAN)) == 0);
            assert(NSEqualRects(CLBStatusBatteryFill(row, 125), row));
        }
    }
}

int main(void) {
    @autoreleasepool {
        TestVisibleProviders();
        TestRingGeometry();
        TestBatteryGeometry();
        puts("StatusPresentationTests: PASS");
    }
}
