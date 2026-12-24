#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>

static const NSInteger ViSubSection = 8742;
static const NSInteger ViSubOverlayTag = 87421;
static NSString *const kViSubControlsNotification = @"ViSubControlsVisibilityChangedNotification";
static const void *kViSubIsWatchKey = &kViSubIsWatchKey;
static const void *kViSubRegisteredAudioKey = &kViSubRegisteredAudioKey;
static const void *kViSubOrigVolumeKey = &kViSubOrigVolumeKey;

// Hằng số cho tính năng nút bấm xổ mô tả đầy đủ (tự đổi màu theo từng clip)
static const NSInteger kViSubDescButtonTag = 87429;
static const NSInteger kViSubDescDropdownTag = 87430;
static const void *kViSubDescScanPendingKey = &kViSubDescScanPendingKey;
static const void *kViSubDescScanTimerKey = &kViSubDescScanTimerKey;
static const void *kViSubDescDropdownOpenKey = &kViSubDescDropdownOpenKey;
static const void *kViSubDescLastVideoIDKey = &kViSubDescLastVideoIDKey;
static const void *kViSubDescCurrentPaletteKey = &kViSubDescCurrentPaletteKey;
static const void *kViSubDescSampledColorKey = &kViSubDescSampledColorKey;
static const void *kViSubDescScanAttemptsKey = &kViSubDescScanAttemptsKey;
static const void *kViSubDescLastWidthKey = &kViSubDescLastWidthKey;
static const void *kViSubCaptionPollPendingKey = &kViSubCaptionPollPendingKey;
static const void *kViSubLastTickWallKey = &kViSubLastTickWallKey;
static const void *kViSubLastTickVideoTimeKey = &kViSubLastTickVideoTimeKey;
static const void *kViSubShortsGuardKey = &kViSubShortsGuardKey;

static volatile float gViSubClipVolumeScale = 1.0f;
static __thread BOOL gViSubInternalVolumeSet = NO;

#pragma mark - Forward Declarations (Khớp YouTube iOS runtime)

@interface YTSingleVideoTime : NSObject
@property (nonatomic, readonly) CGFloat time;
@end

@interface YTSingleVideoController : NSObject
@property (nonatomic, readonly) float playbackRate;
- (void)setMuted:(BOOL)muted;
@end

@interface YTPlayerView : UIView
@property (nonatomic, readonly) UIView *overlayView;
@end

@interface YTReelWatchHeaderView : UIView
@end

@interface YTHUDMessageView : UIView
@end

@interface YTPlayerViewController : UIViewController
@property (nonatomic, readonly) NSString *contentVideoID;
@property (nonatomic, readonly) id playerResponse;
@property (nonatomic, readonly) YTSingleVideoController *activeVideo;
- (void)setActiveCaptionTrack:(id)track;
- (void)loadWithPlayerTransition:(id)arg1 playbackConfig:(id)arg2;
- (void)singleVideo:(YTSingleVideoController *)video currentVideoTimeDidChange:(YTSingleVideoTime *)time;
- (void)potentiallyMutatedSingleVideo:(YTSingleVideoController *)video currentVideoTimeDidChange:(YTSingleVideoTime *)time;
- (void)play;
- (void)pause;
@end

@interface YTMainAppVideoPlayerOverlayViewController : UIViewController
- (void)didPressPause:(id)arg1;
- (void)didPressPlay:(id)arg1;
@end

@interface YTMainAppControlsOverlayView : UIView
- (void)setOverlayVisible:(BOOL)visible;
@end

@interface YTCaptionViewController : UIViewController
- (UIView *)captionView;
@end

@interface YTEngagementPanelIdentifier : NSObject
@property (nonatomic, copy, readonly) NSString *identifierString;
@end

@interface YTEngagementPanelView : UIView
@property (nonatomic, weak, readonly) id resizeDelegate;
@property (nonatomic, copy, readonly) YTEngagementPanelIdentifier *panelIdentifier;
@property (nonatomic, assign, readonly) UIView *headerView;
@end

@interface YTEngagementPanelView (ViSubDesc)
- (BOOL)visub_desc_isDescriptionPanel;
- (void)visub_desc_scheduleScan;
- (void)visub_desc_startScanTimer;
- (void)visub_desc_stopScanTimer;
- (void)visub_desc_scanAndReplaceCard;
- (void)visub_desc_toggleDropdown;
- (void)visub_desc_showDropdown;
- (void)visub_desc_hideDropdownAnimated:(BOOL)animated;
@end

@interface YTSettingsCell : UITableViewCell
- (void)setSwitchOn:(BOOL)on animated:(BOOL)animated;
@end

@interface YTSettingsSectionItem : NSObject
+ (instancetype)switchItemWithTitle:(NSString *)title
                   titleDescription:(NSString *)titleDescription
            accessibilityIdentifier:(NSString *)accessibilityIdentifier
                           switchOn:(BOOL)switchOn
                        switchBlock:(BOOL (^)(YTSettingsCell *cell, BOOL enabled))switchBlock
                      settingItemId:(int)settingItemId;
+ (instancetype)itemWithTitle:(NSString *)title
             titleDescription:(NSString *)titleDescription
      accessibilityIdentifier:(NSString *)accessibilityIdentifier
              detailTextBlock:(NSString * (^)(void))detailTextBlock
                  selectBlock:(BOOL (^)(YTSettingsCell *cell, NSUInteger arg1))selectBlock;
+ (instancetype)checkmarkItemWithTitle:(NSString *)title
                      titleDescription:(NSString *)titleDescription
                           selectBlock:(BOOL (^)(YTSettingsCell *cell, NSUInteger arg1))selectBlock;
@end

@interface YTSettingsPickerViewController : UIViewController
- (instancetype)initWithNavTitle:(NSString *)navTitle
              pickerSectionTitle:(NSString *)pickerSectionTitle
                            rows:(NSArray *)rows
               selectedItemIndex:(NSUInteger)selectedItemIndex
                 parentResponder:(id)parentResponder;
@end

@interface YTSettingsViewController : UIViewController
- (void)pushViewController:(UIViewController *)viewController;
- (void)reloadData;
- (void)setSectionItems:(NSArray *)items
            forCategory:(NSInteger)category
                  title:(NSString *)title
                   icon:(id)icon
       titleDescription:(NSString *)titleDescription
           headerHidden:(BOOL)headerHidden;
- (void)setSectionItems:(NSArray *)items
            forCategory:(NSInteger)category
                  title:(NSString *)title
       titleDescription:(NSString *)titleDescription
           headerHidden:(BOOL)headerHidden;
@end

@interface YTSettingsSectionItemManager : NSObject
- (id)parentResponder;
- (void)updateSectionForCategory:(NSUInteger)category withEntry:(id)entry;
@end

@interface YTSettingsGroupData : NSObject
@property (nonatomic, readonly) NSInteger type;
+ (NSMutableArray<NSNumber *> *)tweaks;
- (NSArray<NSNumber *> *)orderedCategories;
@end

@interface YTAppSettingsPresentationData : NSObject
+ (NSArray<NSNumber *> *)settingsCategoryOrder;
@end

@interface YTPlayerResponseObject : NSObject
- (id)playerData;
@end

#pragma mark - Clip Audio Volume Helpers (Thanh trượt 0% - 100%)

static NSHashTable *ViSubAudioTargets(void) {
    static NSHashTable *table = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static id ViSubAudioLock(void) {
    static NSObject *lock = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        lock = [[NSObject alloc] init];
    });
    return lock;
}

static void ViSubRegisterAudioTarget(id target, float origVolume) {
    if (!target) return;
    if (!isfinite(origVolume)) origVolume = 1.0f;
    objc_setAssociatedObject(target, kViSubOrigVolumeKey, @(origVolume), OBJC_ASSOCIATION_RETAIN);
    if (!objc_getAssociatedObject(target, kViSubRegisteredAudioKey)) {
        objc_setAssociatedObject(target, kViSubRegisteredAudioKey, @YES, OBJC_ASSOCIATION_RETAIN);
        @synchronized (ViSubAudioLock()) {
            [ViSubAudioTargets() addObject:target];
        }
    }
}

static void ViSubApplyClipVolumeToTarget(id target, float scale) {
    if (!target) return;
    NSNumber *origNum = objc_getAssociatedObject(target, kViSubOrigVolumeKey);
    float origVol = origNum ? origNum.floatValue : 1.0f;
    float clampedScale = MAX(0.0f, MIN(1.0f, scale));
    float targetVol = origVol * clampedScale;
    gViSubInternalVolumeSet = YES;
    @try {
        if ([target isKindOfClass:[AVSampleBufferAudioRenderer class]]) {
            ((AVSampleBufferAudioRenderer *)target).volume = targetVol;
        } else if ([target isKindOfClass:[AVPlayer class]]) {
            ((AVPlayer *)target).volume = targetVol;
        }
    } @catch (NSException *e) {
    } @finally {
        gViSubInternalVolumeSet = NO;
    }
}

static void ViSubUpdateAllClipVolumes(float scale) {
    float clampedScale = MAX(0.0f, MIN(1.0f, scale));
    gViSubClipVolumeScale = clampedScale;
    NSArray *snapshot = nil;
    @synchronized (ViSubAudioLock()) {
        snapshot = [ViSubAudioTargets() allObjects];
    }
    for (id target in snapshot) {
        ViSubApplyClipVolumeToTarget(target, clampedScale);
    }
}

#pragma mark - Settings Helpers

static NSString *const kPrefSubEnabled = @"ViSub_Enabled";
static NSString *const kPrefBilingual = @"ViSub_Bilingual";
static NSString *const kPrefHideNative = @"ViSub_HideNative";
static NSString *const kPrefFontSize = @"ViSub_FontSize";
static NSString *const kPrefDubEnabled = @"ViSub_DubEnabled";
static NSString *const kPrefDubRate = @"ViSub_DubRate";
static NSString *const kPrefOriginalVolume = @"ViSub_OriginalVolume";

static void ViSubInitDefaults(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud registerDefaults:@{
        kPrefSubEnabled: @YES,
        kPrefBilingual: @YES,
        kPrefHideNative: @YES,
        kPrefFontSize: @(18),
        kPrefDubEnabled: @NO,
        kPrefDubRate: @(1.15),
        kPrefOriginalVolume: @(80),
    }];
}

static void ViSubClearCorruptCommentReplyBlobStore(void) {
    @try {
        NSString *appSupport = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
        if (!appSupport.length) return;
        NSString *blobDir = [appSupport stringByAppendingPathComponent:@"com.youtube.AppScoped.BlobStore"];
        NSFileManager *fm = [NSFileManager defaultManager];
        for (NSString *fname in @[@"[coldConfigGroup]data", @"[coldConfigGroup]hash"]) {
            NSString *fullPath = [blobDir stringByAppendingPathComponent:fname];
            if ([fm fileExistsAtPath:fullPath]) {
                [fm removeItemAtPath:fullPath error:nil];
            }
        }
    } @catch (NSException *e) {
        // Bỏ qua nếu không truy cập được
    }
}

static BOOL ViSubBool(NSString *key) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:key];
}

static void ViSubSetBool(BOOL val, NSString *key) {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:key];
}

static NSInteger ViSubInt(NSString *key) {
    return [[NSUserDefaults standardUserDefaults] integerForKey:key];
}

static void ViSubSetInt(NSInteger val, NSString *key) {
    [[NSUserDefaults standardUserDefaults] setInteger:val forKey:key];
}

static double ViSubDouble(NSString *key) {
    return [[NSUserDefaults standardUserDefaults] doubleForKey:key];
}

static void ViSubSetDouble(double val, NSString *key) {
    [[NSUserDefaults standardUserDefaults] setDouble:val forKey:key];
}

static NSInteger ViSubClipVolumePercent(void) {
    NSNumber *val = [[NSUserDefaults standardUserDefaults] objectForKey:kPrefOriginalVolume];
    if (!val) return 80;
    return MAX((NSInteger)0, MIN((NSInteger)100, val.integerValue));
}

static NSString *ViSubPercentEncode(NSString *input) {
    if (!input.length) return @"";
    static NSCharacterSet *unreserved = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        unreserved = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    });
    return [input stringByAddingPercentEncodingWithAllowedCharacters:unreserved] ?: @"";
}

static NSURLRequest *ViSubCleanRequest(NSURL *url) {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12.0];
    [req setValue:@"Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1" forHTTPHeaderField:@"User-Agent"];
    return req;
}

#pragma mark - Subtitle Cue Model

@interface ViSubCue : NSObject
@property (nonatomic, assign) NSTimeInterval startSec;
@property (nonatomic, assign) NSTimeInterval endSec;
@property (nonatomic, copy) NSString *enText;
@property (nonatomic, copy) NSString *viText;
@property (nonatomic, assign) double speakerPace;
@end

@implementation ViSubCue
@end

#pragma mark - Text, Speech Pace & Translation Utilities

static BOOL ViSubHasAlphanumeric(NSString *input) {
    if (!input.length) return NO;
    return [input rangeOfCharacterFromSet:[NSCharacterSet alphanumericCharacterSet]].location != NSNotFound;
}

static BOOL ViSubLooksVietnamese(NSString *input) {
    if (!input.length) return NO;
    static NSCharacterSet *viChars = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        viChars = [NSCharacterSet characterSetWithCharactersInString:
                   @"ăâđêôơưĂÂĐÊÔƠƯáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵÁÀẢÃẠẤẦẨẪẬẮẰẲẴẶÉÈẺẼẸẾỀỂỄỆÍÌỈĨỊÓÒỎÕỌỐỒỔỖỘỚỜỞỠỢÚÙỦŨỤỨỪỬỮỰÝỲỶỸỴ"];
    });
    return [input rangeOfCharacterFromSet:viChars].location != NSNotFound;
}

static NSString *ViSubDecodeEntities(NSString *input) {
    if (!input.length) return @"";
    NSString *s = input;
    NSDictionary<NSString *, NSString *> *map = @{
        @"&amp;": @"&",
        @"&lt;": @"<",
        @"&gt;": @">",
        @"&quot;": @"\"",
        @"&#39;": @"'",
        @"&#x27;": @"'",
        @"&apos;": @"'",
        @"&nbsp;": @" ",
        @"\n": @" ",
        @"\r": @" ",
    };
    for (NSString *k in map) {
        s = [s stringByReplacingOccurrencesOfString:k withString:map[k]];
    }
    while ([s containsString:@"  "]) {
        s = [s stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *ViSubStripArrowsAndMusicTags(NSString *input) {
    if (!input.length) return @"";
    static NSRegularExpression *musicTagRegex = nil;
    static NSRegularExpression *arrowRegex = nil;
    static NSRegularExpression *leadSingleArrowRegex = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        musicTagRegex = [NSRegularExpression regularExpressionWithPattern:@"(\\[[^\\]]*(?:music|song|singing|instrumental|âm\\s*nhạc|nhạc|tiếng\\s*nhạc|nhạc\\s*nền|ca\\s*nhạc)[^\\]]*\\]|\\([^\\)]*(?:music|song|singing|instrumental|âm\\s*nhạc|nhạc|tiếng\\s*nhạc|nhạc\\s*nền|ca\\s*nhạc)[^\\)]*\\)|[♪♫🎵🎶])"
                                                                 options:NSRegularExpressionCaseInsensitive
                                                                   error:nil];
        arrowRegex = [NSRegularExpression regularExpressionWithPattern:@"(>{2,}|<{2,}|[»«]|(?:^|\\s)[><]+(?=\\s|$))"
                                                              options:0
                                                                error:nil];
        leadSingleArrowRegex = [NSRegularExpression regularExpressionWithPattern:@"^\\s*[><]+\\s*"
                                                                        options:0
                                                                          error:nil];
    });

    NSString *s = [musicTagRegex stringByReplacingMatchesInString:input options:0 range:NSMakeRange(0, input.length) withTemplate:@" "];
    s = [arrowRegex stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@" "];
    s = [leadSingleArrowRegex stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@" "];
    while ([s containsString:@"  "]) {
        s = [s stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *ViSubSanitizeTextForDubbing(NSString *viText, NSString * _Nullable enText) {
    if (!viText.length) return @"";

    if (enText.length) {
        NSString *enStripped = ViSubStripArrowsAndMusicTags(enText);
        if (!ViSubHasAlphanumeric(enStripped)) {
            return @"";
        }
    }

    NSString *cleaned = ViSubStripArrowsAndMusicTags(viText);
    if (!cleaned.length || !ViSubHasAlphanumeric(cleaned)) return @"";

    NSCharacterSet *edgeTrim = [NSCharacterSet characterSetWithCharactersInString:@" .,:;!?[]()\"'-><»«"];
    NSString *bare = [[cleaned stringByTrimmingCharactersInSet:edgeTrim] lowercaseString];
    if ([bare isEqualToString:@"âm nhạc"] ||
        [bare isEqualToString:@"nhạc"] ||
        [bare isEqualToString:@"tiếng nhạc"] ||
        [bare isEqualToString:@"nhạc nền"] ||
        [bare isEqualToString:@"ca nhạc"] ||
        [bare isEqualToString:@"music"] ||
        [bare isEqualToString:@"dấu lớn"] ||
        [bare isEqualToString:@"dấu lớn dấu lớn"]) {
        return @"";
    }

    return cleaned;
}

static double ViSubEstimateCuePace(NSString *enText, NSTimeInterval durationSec) {
    if (!enText.length || durationSec <= 0.15) return 1.0;

    static NSRegularExpression *noiseRegex = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        noiseRegex = [NSRegularExpression regularExpressionWithPattern:@"(\\[.*?\\]|\\(.*?\\)|>{2,}|<{2,}|[♪♫🎵🎶»«])"
                                                               options:0
                                                                 error:nil];
    });
    NSString *clean = [noiseRegex stringByReplacingMatchesInString:enText
                                                           options:0
                                                             range:NSMakeRange(0, enText.length)
                                                      withTemplate:@" "];
    clean = [clean stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!clean.length) return 1.0;

    NSArray<NSString *> *parts = [clean componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSUInteger wordCount = 0;
    NSUInteger charCount = 0;
    for (NSString *w in parts) {
        if (w.length > 0) {
            wordCount += 1;
            charCount += w.length;
        }
    }
    if (wordCount == 0) return 1.0;

    // Tốc độ nói tiếng Anh tự nhiên trung bình: ~2.45 từ/giây, ~13.2 ký tự/giây
    double wpsRatio = ((double)wordCount / durationSec) / 2.45;
    double cpsRatio = ((double)charCount / durationSec) / 13.2;
    double combined = 0.6 * wpsRatio + 0.4 * cpsRatio;
    return MAX(0.80, MIN(1.55, combined));
}

static NSArray<ViSubCue *> *ViSubParseAndMergeJson3(NSData *data) {
    if (!data.length) return @[];
    NSError *err = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if (err || ![json isKindOfClass:[NSDictionary class]]) return @[];

    NSArray *events = json[@"events"];
    if (![events isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<ViSubCue *> *raw = [NSMutableArray array];
    for (id evObj in events) {
        if (![evObj isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *ev = (NSDictionary *)evObj;
        NSNumber *tStartMs = ev[@"tStartMs"];
        NSArray *segs = ev[@"segs"];
        if (![tStartMs isKindOfClass:[NSNumber class]] || ![segs isKindOfClass:[NSArray class]]) continue;

        NSMutableString *buf = [NSMutableString string];
        for (id seg in segs) {
            if ([seg isKindOfClass:[NSDictionary class]] && [seg[@"utf8"] isKindOfClass:[NSString class]]) {
                [buf appendString:seg[@"utf8"]];
            }
        }
        NSString *cleaned = ViSubStripArrowsAndMusicTags(ViSubDecodeEntities(buf));
        if (!cleaned.length || !ViSubHasAlphanumeric(cleaned)) continue;

        double startSec = MAX(0.0, tStartMs.doubleValue / 1000.0);
        NSNumber *dDurMs = ev[@"dDurationMs"];
        double durSec = ([dDurMs isKindOfClass:[NSNumber class]] && dDurMs.doubleValue > 0) ? (dDurMs.doubleValue / 1000.0) : 3.0;

        ViSubCue *prev = raw.lastObject;
        if (prev && [prev.enText isEqualToString:cleaned] && (startSec - prev.startSec) < 1.5) {
            prev.endSec = MAX(prev.endSec, startSec + durSec);
            continue;
        }
        if (prev && prev.endSec > startSec) {
            prev.endSec = MAX(prev.startSec + 0.25, startSec);
        }

        ViSubCue *cue = [[ViSubCue alloc] init];
        cue.startSec = startSec;
        cue.endSec = startSec + durSec;
        cue.enText = cleaned;
        cue.viText = @"";
        cue.speakerPace = 1.0;
        [raw addObject:cue];
    }

    NSMutableArray<ViSubCue *> *merged = [NSMutableArray array];
    NSMutableString *accText = [NSMutableString string];
    double accStart = 0;
    double accEnd = 0;

    for (NSUInteger i = 0; i < raw.count; i++) {
        ViSubCue *c = raw[i];
        if (accText.length == 0) {
            accStart = c.startSec;
            accEnd = c.endSec;
            [accText appendString:c.enText];
        } else {
            [accText appendFormat:@" %@", c.enText];
            accEnd = MAX(accEnd, c.endSec);
        }

        ViSubCue *next = (i + 1 < raw.count) ? raw[i + 1] : nil;
        double gap = next ? (next.startSec - accEnd) : 999.0;
        double totalDur = accEnd - accStart;
        BOOL endsSentence = [accText hasSuffix:@"."] || [accText hasSuffix:@"!"] || [accText hasSuffix:@"?"];
        BOOL shouldFlush = !next || endsSentence || gap > 0.7 || accText.length >= 90 || totalDur >= 5.5;

        if (shouldFlush) {
            if (next && accEnd > next.startSec) {
                accEnd = MAX(accStart + 0.4, next.startSec);
            }
            ViSubCue *mc = [[ViSubCue alloc] init];
            mc.startSec = accStart;
            mc.endSec = MAX(accStart + 0.5, accEnd);
            mc.enText = [accText copy];
            mc.viText = @"";
            mc.speakerPace = ViSubEstimateCuePace(mc.enText, mc.endSec - mc.startSec);
            [merged addObject:mc];
            [accText setString:@""];
        }
    }

    return merged;
}

static NSInteger ViSubFindCueIndex(NSArray<ViSubCue *> *cues, NSTimeInterval timeSec) {
    if (!cues.count || timeSec < 0) return -1;
    NSInteger low = 0;
    NSInteger high = (NSInteger)cues.count - 1;
    while (low <= high) {
        NSInteger mid = (low + high) >> 1;
        ViSubCue *cue = cues[mid];
        if (timeSec < cue.startSec) {
            high = mid - 1;
        } else if (timeSec >= cue.endSec) {
            low = mid + 1;
        } else {
            return mid;
        }
    }
    return -1;
}

static NSArray<NSString *> *ViSubSplitTextForTts(NSString *text, NSUInteger maxLen) {
    NSString *cleaned = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!cleaned.length) return @[];
    if (cleaned.length <= maxLen) return @[cleaned];

    NSMutableArray<NSString *> *chunks = [NSMutableArray array];
    NSString *rem = cleaned;
    while (rem.length > maxLen) {
        NSString *slice = [rem substringToIndex:maxLen];
        NSInteger splitAt = -1;
        for (NSString *sep in @[@". ", @"! ", @"? ", @"; ", @", ", @" "]) {
            NSRange r = [slice rangeOfString:sep options:NSBackwardsSearch];
            if (r.location != NSNotFound && r.location > (NSUInteger)(maxLen * 0.35)) {
                splitAt = (NSInteger)(r.location + ([sep isEqualToString:@" "] ? 0 : 1));
                break;
            }
        }
        if (splitAt <= 0) splitAt = (NSInteger)maxLen;
        NSString *piece = [[rem substringToIndex:(NSUInteger)splitAt] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (piece.length) [chunks addObject:piece];
        rem = [[rem substringFromIndex:(NSUInteger)splitAt] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    if (rem.length) [chunks addObject:rem];
    return chunks;
}

static void ViSubTranslateSingleFallback(NSString *line, void (^completion)(NSString * _Nullable translated)) {
    NSString *encoded = ViSubPercentEncode(line);
    NSString *urlStr = [NSString stringWithFormat:@"https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=auto&tl=vi&q=%@", encoded];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        if (completion) completion(nil);
        return;
    }

    [[[NSURLSession sharedSession] dataTaskWithRequest:ViSubCleanRequest(url) completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        (void)response;
        if (error || !data.length) {
            if (completion) completion(nil);
            return;
        }
        id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([json isKindOfClass:[NSArray class]] && ((NSArray *)json).count > 0) {
            id first = json[0];
            if ([first isKindOfClass:[NSString class]]) {
                if (completion) completion([(NSString *)first stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]);
                return;
            }
            if ([first isKindOfClass:[NSArray class]] && ((NSArray *)first).count > 0 && [first[0] isKindOfClass:[NSString class]]) {
                if (completion) completion([first[0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]);
                return;
            }
        }
        if (completion) completion(nil);
    }] resume];
}

static void ViSubTranslateBatch(NSArray<NSString *> *texts, void (^completion)(NSArray<NSString *> * _Nullable translated)) {
    if (!texts.count) {
        if (completion) completion(@[]);
        return;
    }

    NSMutableArray<NSString *> *cleanLines = [NSMutableArray arrayWithCapacity:texts.count];
    for (NSString *t in texts) {
        NSString *oneLine = [[t stringByReplacingOccurrencesOfString:@"\n" withString:@" "] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [cleanLines addObject:oneLine];
    }

    NSString *joined = [cleanLines componentsJoinedByString:@"\n"];
    NSString *encoded = ViSubPercentEncode(joined);

    if (encoded.length > 1300 && cleanLines.count > 1) {
        NSUInteger mid = cleanLines.count / 2;
        NSArray *left = [cleanLines subarrayWithRange:NSMakeRange(0, mid)];
        NSArray *right = [cleanLines subarrayWithRange:NSMakeRange(mid, cleanLines.count - mid)];
        ViSubTranslateBatch(left, ^(NSArray<NSString *> * _Nullable lRes) {
            ViSubTranslateBatch(right, ^(NSArray<NSString *> * _Nullable rRes) {
                if (!lRes || !rRes) {
                    if (completion) completion(nil);
                    return;
                }
                NSMutableArray *combined = [NSMutableArray arrayWithArray:lRes];
                [combined addObjectsFromArray:rRes];
                if (completion) completion(combined);
            });
        });
        return;
    }

    NSString *urlStr = [NSString stringWithFormat:@"https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=vi&dt=t&q=%@", encoded];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        if (completion) completion(nil);
        return;
    }

    [[[NSURLSession sharedSession] dataTaskWithRequest:ViSubCleanRequest(url) completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger statusCode = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id json = (!error && statusCode == 200 && data.length) ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;

        if (![json isKindOfClass:[NSArray class]] || ((NSArray *)json).count == 0 || ![json[0] isKindOfClass:[NSArray class]]) {
            dispatch_group_t grp = dispatch_group_create();
            NSMutableArray<NSString *> *results = [NSMutableArray arrayWithCapacity:cleanLines.count];
            for (NSUInteger i = 0; i < cleanLines.count; i++) {
                [results addObject:@""];
            }
            for (NSUInteger i = 0; i < cleanLines.count; i++) {
                dispatch_group_enter(grp);
                ViSubTranslateSingleFallback(cleanLines[i], ^(NSString * _Nullable res) {
                    if (res.length) {
                        @synchronized (results) {
                            results[i] = res;
                        }
                    }
                    dispatch_group_leave(grp);
                });
            }
            dispatch_group_notify(grp, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                BOOL anyOk = NO;
                for (NSString *s in results) {
                    if (s.length) { anyOk = YES; break; }
                }
                if (completion) completion(anyOk ? results : nil);
            });
            return;
        }

        NSMutableString *full = [NSMutableString string];
        for (id part in (NSArray *)json[0]) {
            if ([part isKindOfClass:[NSArray class]] && ((NSArray *)part).count > 0 && [part[0] isKindOfClass:[NSString class]]) {
                [full appendString:part[0]];
            }
        }

        if (cleanLines.count == 1) {
            NSString *trimmed = [full stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (completion) completion(@[trimmed ?: @""]);
            return;
        }

        NSArray<NSString *> *parts = [full componentsSeparatedByString:@"\n"];
        if (parts.count != cleanLines.count) {
            NSUInteger mid = cleanLines.count / 2;
            NSArray *left = [cleanLines subarrayWithRange:NSMakeRange(0, mid)];
            NSArray *right = [cleanLines subarrayWithRange:NSMakeRange(mid, cleanLines.count - mid)];
            ViSubTranslateBatch(left, ^(NSArray<NSString *> * _Nullable lRes) {
                ViSubTranslateBatch(right, ^(NSArray<NSString *> * _Nullable rRes) {
                    if (!lRes || !rRes) {
                        if (completion) completion(nil);
                        return;
                    }
                    NSMutableArray *combined = [NSMutableArray arrayWithArray:lRes];
                    [combined addObjectsFromArray:rRes];
                    if (completion) completion(combined);
                });
            });
            return;
        }

        NSMutableArray<NSString *> *outArr = [NSMutableArray arrayWithCapacity:parts.count];
        for (NSString *p in parts) {
            [outArr addObject:[p stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]];
        }
        if (completion) completion(outArr);
    }] resume];
}
#pragma mark - Settings Volume Slider Modal ViewController

@interface ViSubVolumeViewController : UIViewController
@property (nonatomic, strong) UILabel *percentLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, copy) void (^onVolumeChanged)(void);
@end

@implementation ViSubVolumeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];

    UITapGestureRecognizer *bgTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissModal)];
    bgTap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:bgTap];

    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor secondarySystemBackgroundColor];
    card.layer.cornerRadius = 16.0;
    card.clipsToBounds = YES;
    [self.view addSubview:card];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    titleLbl.text = @"Âm lượng tiếng gốc khi lồng tiếng";
    titleLbl.font = [UIFont boldSystemFontOfSize:17.0];
    titleLbl.textColor = [UIColor labelColor];
    titleLbl.textAlignment = NSTextAlignmentCenter;

    UILabel *descLbl = [[UILabel alloc] init];
    descLbl.translatesAutoresizingMaskIntoConstraints = NO;
    descLbl.text = @"Kéo từ 0% đến 100% tùy sở thích (cũng có thể nhấn giữ nút 🔊 trên video để chỉnh nhanh).";
    descLbl.font = [UIFont systemFontOfSize:12.5];
    descLbl.textColor = [UIColor secondaryLabelColor];
    descLbl.textAlignment = NSTextAlignmentCenter;
    descLbl.numberOfLines = 0;

    NSInteger curPct = ViSubClipVolumePercent();
    _percentLabel = [[UILabel alloc] init];
    _percentLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _percentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)curPct];
    _percentLabel.font = [UIFont monospacedDigitSystemFontOfSize:32.0 weight:UIFontWeightBold];
    _percentLabel.textColor = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:1.0];
    _percentLabel.textAlignment = NSTextAlignmentCenter;

    _slider = [[UISlider alloc] init];
    _slider.translatesAutoresizingMaskIntoConstraints = NO;
    _slider.minimumValue = 0.0f;
    _slider.maximumValue = 100.0f;
    _slider.value = (float)curPct;
    _slider.continuous = YES;
    _slider.minimumTrackTintColor = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:1.0];
    [_slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];

    UIStackView *presetStack = [[UIStackView alloc] init];
    presetStack.translatesAutoresizingMaskIntoConstraints = NO;
    presetStack.axis = UILayoutConstraintAxisHorizontal;
    presetStack.spacing = 6.0;
    presetStack.distribution = UIStackViewDistributionFillEqually;

    NSArray<NSNumber *> *presets = @[@0, @25, @50, @80, @100];
    for (NSNumber *p in presets) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = p.integerValue;
        [btn setTitle:[NSString stringWithFormat:@"%ld%%", (long)p.integerValue] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
        btn.backgroundColor = [UIColor tertiarySystemFillColor];
        btn.layer.cornerRadius = 8.0;
        [btn addTarget:self action:@selector(presetTapped:) forControlEvents:UIControlEventTouchUpInside];
        [presetStack addArrangedSubview:btn];
    }

    UIButton *doneBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    doneBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [doneBtn setTitle:@"Xong" forState:UIControlStateNormal];
    doneBtn.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    [doneBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    doneBtn.backgroundColor = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:1.0];
    doneBtn.layer.cornerRadius = 10.0;
    [doneBtn addTarget:self action:@selector(dismissModal) forControlEvents:UIControlEventTouchUpInside];

    [card addSubview:titleLbl];
    [card addSubview:descLbl];
    [card addSubview:_percentLabel];
    [card addSubview:_slider];
    [card addSubview:presetStack];
    [card addSubview:doneBtn];

    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [card.widthAnchor constraintLessThanOrEqualToConstant:340.0],
        [card.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [card.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-24.0],

        [titleLbl.topAnchor constraintEqualToAnchor:card.topAnchor constant:20.0],
        [titleLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [titleLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],

        [descLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:6.0],
        [descLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [descLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],

        [_percentLabel.topAnchor constraintEqualToAnchor:descLbl.bottomAnchor constant:14.0],
        [_percentLabel.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],

        [_slider.topAnchor constraintEqualToAnchor:_percentLabel.bottomAnchor constant:10.0],
        [_slider.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20.0],
        [_slider.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20.0],

        [presetStack.topAnchor constraintEqualToAnchor:_slider.bottomAnchor constant:14.0],
        [presetStack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [presetStack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],
        [presetStack.heightAnchor constraintEqualToConstant:32.0],

        [doneBtn.topAnchor constraintEqualToAnchor:presetStack.bottomAnchor constant:18.0],
        [doneBtn.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [doneBtn.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],
        [doneBtn.heightAnchor constraintEqualToConstant:42.0],
        [doneBtn.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-18.0],
    ]];
}

- (void)applyVolumePercent:(NSInteger)pct {
    NSInteger clamped = MAX((NSInteger)0, MIN((NSInteger)100, pct));
    ViSubSetInt(clamped, kPrefOriginalVolume);
    self.percentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)clamped];
    if (self.onVolumeChanged) self.onVolumeChanged();
}

- (void)sliderChanged:(UISlider *)sender {
    [self applyVolumePercent:(NSInteger)lroundf(sender.value)];
}

- (void)presetTapped:(UIButton *)sender {
    self.slider.value = (float)sender.tag;
    [self applyVolumePercent:sender.tag];
}

- (void)dismissModal {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

#pragma mark - Overlay UI View

@interface ViSubOverlayView : UIView
@property (nonatomic, strong) UIView *pillBox;
@property (nonatomic, strong) UILabel *viLabel;
@property (nonatomic, strong) UILabel *enLabel;
@property (nonatomic, strong) UIView *quickToolbar;
@property (nonatomic, strong) UIButton *subToggleBtn;
@property (nonatomic, strong) UIButton *dubToggleBtn;
@property (nonatomic, strong) UIView *volumePopup;
@property (nonatomic, strong) UILabel *volumeIconLabel;
@property (nonatomic, strong) UISlider *volumeSlider;
@property (nonatomic, strong) UILabel *volumePercentLabel;
@property (nonatomic, assign) NSUInteger volumePopupToken;
@property (nonatomic, assign) CGFloat customBottomOffset;
@property (nonatomic, assign) CGFloat customCenterXOffset;
@property (nonatomic, assign) NSUInteger statusToken;
@property (nonatomic, copy) void (^onToggleSub)(void);
@property (nonatomic, copy) void (^onToggleDub)(void);
@property (nonatomic, copy) void (^onVolumeChanged)(void);
- (void)updateWithVi:(NSString *)viText en:(NSString *)enText;
- (void)showTemporaryStatus:(NSString *)msg duration:(NSTimeInterval)seconds;
- (void)refreshAppearance;
- (void)layoutPillBoxFrame;
@end

static __weak ViSubOverlayView *gActiveViSubOverlay = nil;

@implementation ViSubOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.userInteractionEnabled = YES;
        _customBottomOffset = -34.0;
        _customCenterXOffset = 0.0;

        _pillBox = [[UIView alloc] initWithFrame:CGRectZero];
        _pillBox.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.74];
        _pillBox.layer.cornerRadius = 8.0;
        _pillBox.clipsToBounds = YES;
        _pillBox.hidden = YES;

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [_pillBox addGestureRecognizer:pan];

        _viLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _viLabel.textColor = [UIColor whiteColor];
        _viLabel.textAlignment = NSTextAlignmentCenter;
        _viLabel.numberOfLines = 0;

        _enLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _enLabel.textColor = [UIColor colorWithWhite:0.86 alpha:0.95];
        _enLabel.textAlignment = NSTextAlignmentCenter;
        _enLabel.numberOfLines = 0;

        [_pillBox addSubview:_viLabel];
        [_pillBox addSubview:_enLabel];
        [self addSubview:_pillBox];

        _quickToolbar = [[UIView alloc] initWithFrame:CGRectZero];
        _quickToolbar.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.76];
        _quickToolbar.layer.cornerRadius = 14.0;
        _quickToolbar.alpha = 1.0;

        _subToggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [_subToggleBtn setTitle:@"VI" forState:UIControlStateNormal];
        _subToggleBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        _subToggleBtn.layer.cornerRadius = 10.0;
        [_subToggleBtn addTarget:self action:@selector(didTapSub) forControlEvents:UIControlEventTouchUpInside];

        _dubToggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [_dubToggleBtn setTitle:@"🔊" forState:UIControlStateNormal];
        _dubToggleBtn.titleLabel.font = [UIFont systemFontOfSize:12.0];
        _dubToggleBtn.layer.cornerRadius = 10.0;
        [_dubToggleBtn addTarget:self action:@selector(didTapDub) forControlEvents:UIControlEventTouchUpInside];

        UILongPressGestureRecognizer *dubLongPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleDubLongPress:)];
        dubLongPress.minimumPressDuration = 0.35;
        [_dubToggleBtn addGestureRecognizer:dubLongPress];

        [_quickToolbar addSubview:_subToggleBtn];
        [_quickToolbar addSubview:_dubToggleBtn];
        [self addSubview:_quickToolbar];

        // Thanh trượt mini chỉnh âm lượng tiếng gốc (0% - 100%) ngay trên trình phát khi nhấn giữ nút 🔊
        _volumePopup = [[UIView alloc] initWithFrame:CGRectZero];
        _volumePopup.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.90];
        _volumePopup.layer.cornerRadius = 12.0;
        _volumePopup.hidden = YES;

        _volumeIconLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _volumeIconLabel.text = @"🔉";
        _volumeIconLabel.font = [UIFont systemFontOfSize:13.0];

        _volumeSlider = [[UISlider alloc] initWithFrame:CGRectZero];
        _volumeSlider.minimumValue = 0.0f;
        _volumeSlider.maximumValue = 100.0f;
        _volumeSlider.continuous = YES;
        _volumeSlider.minimumTrackTintColor = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:1.0];
        _volumeSlider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.25];
        [_volumeSlider addTarget:self action:@selector(volumeSliderChanged:) forControlEvents:UIControlEventValueChanged];

        _volumePercentLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _volumePercentLabel.textColor = [UIColor whiteColor];
        _volumePercentLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightBold];
        _volumePercentLabel.textAlignment = NSTextAlignmentRight;

        [_volumePopup addSubview:_volumeIconLabel];
        [_volumePopup addSubview:_volumeSlider];
        [_volumePopup addSubview:_volumePercentLabel];
        [self addSubview:_volumePopup];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onControlsVisibility:) name:kViSubControlsNotification object:nil];
        [self refreshAppearance];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)layoutPillBoxFrame {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w <= 80.0 || h <= 80.0 || self.pillBox.hidden) return;

    CGFloat maxPillW = floor(w * 0.88);
    CGFloat maxTextW = MAX(80.0, maxPillW - 24.0);

    CGSize viSize = CGSizeZero;
    if (self.viLabel.text.length > 0) {
        viSize = [self.viLabel sizeThatFits:CGSizeMake(maxTextW, CGFLOAT_MAX)];
        viSize.width = MIN(maxTextW, ceil(viSize.width));
        viSize.height = ceil(viSize.height);
    }

    CGSize enSize = CGSizeZero;
    if (!self.enLabel.hidden && self.enLabel.text.length > 0) {
        enSize = [self.enLabel sizeThatFits:CGSizeMake(maxTextW, CGFLOAT_MAX)];
        enSize.width = MIN(maxTextW, ceil(enSize.width));
        enSize.height = ceil(enSize.height);
    }

    CGFloat contentW = MAX(viSize.width, enSize.width);
    CGFloat pillW = MIN(maxPillW, MAX(40.0, contentW + 24.0));
    CGFloat gap = (viSize.height > 0.0 && enSize.height > 0.0) ? 3.0 : 0.0;
    CGFloat pillH = 6.0 + viSize.height + gap + enSize.height + 6.0;

    CGFloat minBottom = -(h - pillH - 16.0);
    if (minBottom > -10.0) minBottom = -10.0;
    CGFloat clampedBottom = MIN(-10.0, MAX(minBottom, self.customBottomOffset));
    CGFloat maxCenterX = w * 0.35;
    CGFloat clampedCenterX = MIN(maxCenterX, MAX(-maxCenterX, self.customCenterXOffset));

    CGFloat pillX = floor((w - pillW) * 0.5 + clampedCenterX);
    pillX = MAX(8.0, MIN(w - pillW - 8.0, pillX));
    CGFloat pillY = floor(h + clampedBottom - pillH);
    pillY = MAX(8.0, MIN(h - pillH - 8.0, pillY));

    CGRect pillFrame = CGRectMake(pillX, pillY, pillW, pillH);
    if (!CGRectEqualToRect(self.pillBox.frame, pillFrame)) {
        self.pillBox.frame = pillFrame;
    }

    CGFloat curY = 6.0;
    if (viSize.height > 0.0) {
        CGRect vf = CGRectMake(12.0, curY, pillW - 24.0, viSize.height);
        if (!CGRectEqualToRect(self.viLabel.frame, vf)) {
            self.viLabel.frame = vf;
        }
        curY += viSize.height + gap;
    } else if (!CGRectIsEmpty(self.viLabel.frame)) {
        self.viLabel.frame = CGRectZero;
    }

    if (enSize.height > 0.0) {
        CGRect ef = CGRectMake(12.0, curY, pillW - 24.0, enSize.height);
        if (!CGRectEqualToRect(self.enLabel.frame, ef)) {
            self.enLabel.frame = ef;
        }
    } else if (!CGRectIsEmpty(self.enLabel.frame)) {
        self.enLabel.frame = CGRectZero;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w <= 80.0 || h <= 80.0) return;

    UIEdgeInsets safe = self.safeAreaInsets;
    CGFloat toolbarW = 88.0; // 5 + 36 + 6 + 36 + 5
    CGFloat toolbarH = 28.0;
    CGFloat toolbarX = floor(w - safe.right - 12.0 - toolbarW);
    CGFloat toolbarY = floor(safe.top + 50.0);
    CGRect tbFrame = CGRectMake(toolbarX, toolbarY, toolbarW, toolbarH);
    if (!CGRectEqualToRect(self.quickToolbar.frame, tbFrame)) {
        self.quickToolbar.frame = tbFrame;
    }
    CGRect subFrame = CGRectMake(5.0, 3.0, 36.0, 22.0);
    CGRect dubFrame = CGRectMake(47.0, 3.0, 36.0, 22.0);
    if (!CGRectEqualToRect(self.subToggleBtn.frame, subFrame)) self.subToggleBtn.frame = subFrame;
    if (!CGRectEqualToRect(self.dubToggleBtn.frame, dubFrame)) self.dubToggleBtn.frame = dubFrame;

    CGFloat popW = 220.0;
    CGFloat popH = 40.0;
    CGRect popFrame = CGRectMake(CGRectGetMaxX(tbFrame) - popW, CGRectGetMaxY(tbFrame) + 8.0, popW, popH);
    if (!CGRectEqualToRect(self.volumePopup.frame, popFrame)) {
        self.volumePopup.frame = popFrame;
    }
    self.volumeIconLabel.frame = CGRectMake(10.0, 10.0, 20.0, 20.0);
    self.volumePercentLabel.frame = CGRectMake(popW - 48.0, 10.0, 38.0, 20.0);
    self.volumeSlider.frame = CGRectMake(36.0, 5.0, popW - 36.0 - 54.0, 30.0);

    [self layoutPillBoxFrame];
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01) return nil;
    if (!self.volumePopup.hidden && self.volumePopup.alpha > 0.1) {
        CGPoint ptPopup = [self convertPoint:point toView:self.volumePopup];
        if (CGRectContainsPoint(self.volumePopup.bounds, ptPopup)) {
            return [self.volumePopup hitTest:ptPopup withEvent:event] ?: self.volumePopup;
        }
    }
    CGPoint ptSub = [self convertPoint:point toView:self.subToggleBtn];
    if (self.quickToolbar.alpha > 0.1 && CGRectContainsPoint(self.subToggleBtn.bounds, ptSub)) {
        return self.subToggleBtn;
    }
    CGPoint ptDub = [self convertPoint:point toView:self.dubToggleBtn];
    if (self.quickToolbar.alpha > 0.1 && CGRectContainsPoint(self.dubToggleBtn.bounds, ptDub)) {
        return self.dubToggleBtn;
    }
    if (!self.pillBox.hidden) {
        CGPoint ptPill = [self convertPoint:point toView:self.pillBox];
        if (CGRectContainsPoint(self.pillBox.bounds, ptPill)) {
            return self.pillBox;
        }
    }
    return nil;
}

- (void)onControlsVisibility:(NSNotification *)note {
    if (!self.window) return;
    BOOL visible = [note.object boolValue];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (!s || !s.window) return;
        if (!visible && s.volumeSlider.isTracking) return;
        [UIView animateWithDuration:0.2 animations:^{
            s.quickToolbar.alpha = visible ? 1.0 : 0.0;
            if (!visible) {
                s.volumePopup.hidden = YES;
            }
        }];
    });
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    CGPoint delta = [pan translationInView:self];
    [pan setTranslation:CGPointZero inView:self];
    CGFloat maxCenterX = MAX(60.0, self.bounds.size.width * 0.35);
    CGFloat minBottom = (self.bounds.size.height > 100.0) ? -(self.bounds.size.height - 80.0) : -220.0;
    self.customCenterXOffset = MIN(maxCenterX, MAX(-maxCenterX, self.customCenterXOffset + delta.x));
    self.customBottomOffset = MIN(-10.0, MAX(MAX(-220.0, minBottom), self.customBottomOffset + delta.y));
    [self layoutPillBoxFrame];
}

- (void)didTapSub {
    if (self.onToggleSub) self.onToggleSub();
}

- (void)didTapDub {
    if (self.onToggleDub) self.onToggleDub();
}

- (void)scheduleHideVolumePopup {
    self.volumePopupToken += 1;
    NSUInteger token = self.volumePopupToken;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || token != strongSelf.volumePopupToken) return;
        if (strongSelf.volumeSlider.isTracking) {
            [strongSelf scheduleHideVolumePopup];
            return;
        }
        strongSelf.volumePopup.hidden = YES;
    });
}

- (void)handleDubLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        BOOL nextHidden = !self.volumePopup.hidden;
        if (!nextHidden) {
            [self refreshAppearance];
            self.volumePopup.hidden = NO;
            [self scheduleHideVolumePopup];
        } else {
            self.volumePopup.hidden = YES;
        }
    }
}

- (void)volumeSliderChanged:(UISlider *)sender {
    NSInteger pct = MAX((NSInteger)0, MIN((NSInteger)100, (NSInteger)lroundf(sender.value)));
    ViSubSetInt(pct, kPrefOriginalVolume);
    self.volumePercentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)pct];
    if (self.onVolumeChanged) self.onVolumeChanged();
    [self scheduleHideVolumePopup];
}

- (void)refreshAppearance {
    BOOL subOn = ViSubBool(kPrefSubEnabled);
    BOOL dubOn = ViSubBool(kPrefDubEnabled);
    NSInteger fontSize = MAX((NSInteger)13, ViSubInt(kPrefFontSize));
    NSInteger pct = ViSubClipVolumePercent();

    self.viLabel.font = [UIFont boldSystemFontOfSize:(CGFloat)fontSize];
    self.enLabel.font = [UIFont systemFontOfSize:MAX(11.0, (CGFloat)fontSize * 0.78)];
    self.enLabel.hidden = !ViSubBool(kPrefBilingual);

    self.subToggleBtn.backgroundColor = subOn ? [UIColor colorWithRed:1.0 green:0.0 blue:0.2 alpha:0.95] : [UIColor colorWithWhite:1.0 alpha:0.16];
    [self.subToggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    self.dubToggleBtn.backgroundColor = dubOn ? [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:0.95] : [UIColor colorWithWhite:1.0 alpha:0.16];
    [self.dubToggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    if (!self.volumeSlider.isTracking) {
        self.volumeSlider.value = (float)pct;
    }
    self.volumePercentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)pct];

    if (!subOn && !dubOn) {
        self.pillBox.hidden = YES;
    } else {
        [self layoutPillBoxFrame];
    }
}

- (void)showTemporaryStatus:(NSString *)msg duration:(NSTimeInterval)seconds {
    self.statusToken += 1;
    NSUInteger token = self.statusToken;
    self.viLabel.text = msg;
    self.enLabel.text = @"";
    self.enLabel.hidden = YES;
    self.pillBox.hidden = NO;
    [self layoutPillBoxFrame];

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || token != strongSelf.statusToken) return;
        if ([strongSelf.viLabel.text isEqualToString:msg]) {
            strongSelf.pillBox.hidden = YES;
        }
    });
}

- (void)updateWithVi:(NSString *)viText en:(NSString *)enText {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self updateWithVi:viText en:enText];
        });
        return;
    }
    if (!ViSubBool(kPrefSubEnabled) || (!viText.length && !enText.length)) {
        if (!self.pillBox.hidden) {
            self.pillBox.hidden = YES;
        }
        return;
    }
    self.statusToken += 1;
    NSString *nextVi = viText ?: @"";
    NSString *nextEn = enText ?: @"";
    BOOL changed = NO;
    if (![self.viLabel.text isEqualToString:nextVi]) {
        self.viLabel.text = nextVi;
        changed = YES;
    }
    if (![self.enLabel.text isEqualToString:nextEn]) {
        self.enLabel.text = nextEn;
        changed = YES;
    }
    BOOL hideEn = !ViSubBool(kPrefBilingual) || !nextEn.length;
    if (self.enLabel.hidden != hideEn) {
        self.enLabel.hidden = hideEn;
        changed = YES;
    }
    if (self.pillBox.hidden) {
        self.pillBox.hidden = NO;
        changed = YES;
    }
    if (changed) {
        [self layoutPillBoxFrame];
    }
}

@end
#pragma mark - Fast Watch vs Shorts Check

static BOOL ViSubIsConfirmedWatchPlayer(YTPlayerViewController *vc) {
    if (!vc) return NO;
    NSNumber *cached = objc_getAssociatedObject(vc, kViSubIsWatchKey);
    if (cached != nil) return cached.boolValue;

    UIViewController *parent = vc.parentViewController;
    if (parent) {
        NSString *pName = NSStringFromClass([parent class]);
        if ([pName containsString:@"Reel"] || [pName containsString:@"Shorts"]) {
            objc_setAssociatedObject(vc, kViSubIsWatchKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return NO;
        }
    }

    if (!vc.isViewLoaded || !vc.view) return NO;
    if (![vc.view respondsToSelector:@selector(overlayView)]) {
        objc_setAssociatedObject(vc, kViSubIsWatchKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return NO;
    }
    UIView *ov = [(YTPlayerView *)vc.view overlayView];
    if (!ov) return NO;

    Class watchOverlayClass = %c(YTMainAppVideoPlayerOverlayView);
    BOOL isWatch = (watchOverlayClass && [ov isKindOfClass:watchOverlayClass]);
    objc_setAssociatedObject(vc, kViSubIsWatchKey, @(isWatch), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return isWatch;
}

#pragma mark - ViSub Core Manager (Subtitles + Google TTS Dubbing)

@interface ViSubManager : NSObject <AVAudioPlayerDelegate>
@property (nonatomic, strong) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong) NSURLSessionDataTask *activeTtsTask;
@property (nonatomic, strong) NSCache<NSString *, NSArray<ViSubCue *> *> *videoCueCache;
@property (nonatomic, strong) NSCache<NSString *, NSString *> *livePhraseCache;
@property (nonatomic, copy) NSString *currentVideoID;
@property (nonatomic, copy) NSString *lastObservedVideoID;
@property (nonatomic, strong) NSArray<ViSubCue *> *currentCues;
@property (nonatomic, assign) NSUInteger generationToken;
@property (nonatomic, assign) NSTimeInterval lastVideoTime;
@property (nonatomic, copy) NSString *lastLiveEnText;
@property (nonatomic, assign) NSTimeInterval lastLiveCaptionTime;
@property (nonatomic, assign) NSTimeInterval lastCaptionSearchWallTime;
@property (nonatomic, assign) NSTimeInterval lastLivePollWallTime;
@property (nonatomic, assign) NSTimeInterval lastHandledCaptionWallTime;

@property (nonatomic, assign) BOOL isFetchingTrack;
@property (nonatomic, assign) NSInteger trackFetchAttempts;
@property (nonatomic, assign) NSTimeInterval lastRetryTime;

@property (nonatomic, assign) BOOL isSpeaking;
@property (nonatomic, assign) NSInteger lastSpokenCueIdx;
@property (nonatomic, assign) NSInteger activeSpokenCueIdx;
@property (nonatomic, assign) NSUInteger speakToken;
@property (nonatomic, strong) NSMutableArray<NSString *> *pendingAudioChunks;
@property (nonatomic, assign) BOOL isVideoPaused;
@property (nonatomic, assign) NSInteger playingAdvanceCount;
@property (nonatomic, assign) BOOL didShowMissingTrackToast;

// Bộ nhận diện tốc độ nói nhân vật & tái đồng bộ tự động khi bỏ qua / trễ nhịp
@property (nonatomic, assign) double detectedSpeakerPace;
@property (nonatomic, assign) double smoothedDubRate;
@property (nonatomic, assign) NSTimeInterval activeCueStartSec;
@property (nonatomic, assign) NSTimeInterval activeCueHardDeadline;
@property (nonatomic, assign) NSTimeInterval activeCueFallbackDuration;
@property (nonatomic, assign) BOOL needsResyncAfterSkip;

@property (nonatomic, weak) YTPlayerViewController *activePlayerVC;
@property (nonatomic, weak) ViSubOverlayView *overlayView;
@property (nonatomic, weak) UIView *nativeCaptionView;

+ (instancetype)shared;
- (BOOL)isMainWatchPlayerVC:(YTPlayerViewController *)playerVC;
- (void)attachToPlayerVC:(YTPlayerViewController *)playerVC;
- (void)loadSubtitlesForPlayerVC:(YTPlayerViewController *)playerVC;
- (void)applyNativeCaptionVisibility;
- (void)updateClipAudioVolumeState;
- (void)ensureAudioSessionActive;
- (void)onVideoTimeChanged:(NSTimeInterval)timeSec;
- (void)onSeek;
- (void)stopDubbing;
- (void)onMiniplayerClosedIfPlayerView:(YTPlayerView *)playerView;
- (void)onMiniplayerClosed;
- (void)handleLiveCaptionView:(UIView *)captionView;
- (void)speakText:(NSString *)text hardDeadline:(NSTimeInterval)hardDeadline fallbackDuration:(NSTimeInterval)fallbackDuration;
- (void)playNextGoogleTtsChunkWithToken:(NSUInteger)token retryCount:(NSInteger)retryCount;
- (void)finishCurrentSpeechIfMatchingToken:(NSUInteger)token;
- (double)currentVideoPlaybackRate;
@end

@implementation ViSubManager

+ (instancetype)shared {
    static ViSubManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[ViSubManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _videoCueCache = [[NSCache alloc] init];
        _videoCueCache.countLimit = 20;
        _livePhraseCache = [[NSCache alloc] init];
        _livePhraseCache.countLimit = 300;
        _pendingAudioChunks = [NSMutableArray array];
        _lastSpokenCueIdx = -1;
        _activeSpokenCueIdx = -1;
        _activeCueStartSec = -1.0;
        _lastVideoTime = -1;
        _lastLiveCaptionTime = -1;
        _lastRetryTime = -10;
        _detectedSpeakerPace = 1.0;
        _smoothedDubRate = MAX(0.85, MIN(1.65, ViSubDouble(kPrefDubRate)));
        _needsResyncAfterSkip = NO;
        _playingAdvanceCount = 0;
        _didShowMissingTrackToast = NO;
    }
    return self;
}

- (BOOL)isMainWatchPlayerVC:(YTPlayerViewController *)playerVC {
    return ViSubIsConfirmedWatchPlayer(playerVC);
}

- (double)currentVideoPlaybackRate {
    YTSingleVideoController *video = self.activePlayerVC.activeVideo;
    if (video && [video respondsToSelector:@selector(playbackRate)]) {
        @try {
            float rate = video.playbackRate;
            if (rate >= 0.25f && rate <= 3.0f) {
                return (double)rate;
            }
        } @catch (NSException *e) {}
    }
    return 1.0;
}

- (void)ensureAudioSessionActive {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    @try {
        if (![session.category isEqualToString:AVAudioSessionCategoryPlayback]) {
            [session setCategory:AVAudioSessionCategoryPlayback
                     withOptions:session.categoryOptions
                           error:nil];
        }
        NSError *actErr = nil;
        [session setActive:YES error:&actErr];
        if (actErr) {
            [self.overlayView showTemporaryStatus:[NSString stringWithFormat:@"ViSub lỗi audio: %ld", (long)actErr.code] duration:2.5];
        }
    } @catch (NSException *e) {}
}

- (void)updateClipAudioVolumeState {
    BOOL hasActiveWatch = (self.activePlayerVC != nil && self.currentVideoID.length > 0);
    float scale = (hasActiveWatch && ViSubBool(kPrefDubEnabled)) ? ((float)ViSubClipVolumePercent() / 100.0f) : 1.0f;
    ViSubUpdateAllClipVolumes(scale);
}

- (void)ensureOverlayOnPlayerVC:(YTPlayerViewController *)playerVC {
    if (![self isMainWatchPlayerVC:playerVC]) return;
    UIView *target = playerVC.view;

    ViSubOverlayView *existing = (ViSubOverlayView *)[target viewWithTag:ViSubOverlayTag];
    if (!existing) {
        existing = [[ViSubOverlayView alloc] initWithFrame:target.bounds];
        existing.tag = ViSubOverlayTag;
        existing.translatesAutoresizingMaskIntoConstraints = YES;
        existing.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        __weak typeof(self) weakSelf = self;
        existing.onToggleSub = ^{
            BOOL next = !ViSubBool(kPrefSubEnabled);
            ViSubSetBool(next, kPrefSubEnabled);
            [weakSelf.overlayView refreshAppearance];
            [weakSelf applyNativeCaptionVisibility];
            if (next) {
                if (!weakSelf.currentCues.count) {
                    [weakSelf.overlayView showTemporaryStatus:@"ViSub: Đã bật phụ đề Tiếng Việt" duration:2.0];
                    if (weakSelf.activePlayerVC) {
                        weakSelf.trackFetchAttempts = 0;
                        weakSelf.didShowMissingTrackToast = NO;
                        [weakSelf loadSubtitlesForPlayerVC:weakSelf.activePlayerVC];
                    }
                } else {
                    [weakSelf onVideoTimeChanged:MAX(0.0, weakSelf.lastVideoTime)];
                }
            }
        };
        existing.onToggleDub = ^{
            BOOL next = !ViSubBool(kPrefDubEnabled);
            ViSubSetBool(next, kPrefDubEnabled);
            [weakSelf.overlayView refreshAppearance];
            [weakSelf updateClipAudioVolumeState];
            if (!next) {
                [weakSelf stopDubbing];
                [weakSelf.overlayView showTemporaryStatus:@"ViSub: Đã tắt lồng tiếng" duration:1.8];
            } else {
                weakSelf.lastSpokenCueIdx = -1;
                weakSelf.needsResyncAfterSkip = YES;
                weakSelf.didShowMissingTrackToast = NO;
                NSString *msg = [NSString stringWithFormat:@"ViSub: Bật lồng tiếng (tiếng gốc %ld%% • giữ 🔊 chỉnh)", (long)ViSubClipVolumePercent()];
                [weakSelf.overlayView showTemporaryStatus:msg duration:2.5];
                if (!weakSelf.currentCues.count && weakSelf.activePlayerVC) {
                    weakSelf.trackFetchAttempts = 0;
                    [weakSelf loadSubtitlesForPlayerVC:weakSelf.activePlayerVC];
                } else if (weakSelf.currentCues.count > 0) {
                    [weakSelf onVideoTimeChanged:MAX(0.0, weakSelf.lastVideoTime)];
                }
            }
        };
        existing.onVolumeChanged = ^{
            [weakSelf updateClipAudioVolumeState];
        };
        [target addSubview:existing];
        [existing refreshAppearance];
    } else {
        if (!CGRectEqualToRect(existing.frame, target.bounds)) {
            existing.frame = target.bounds;
        }
        if (target.subviews.lastObject != existing) {
            [target bringSubviewToFront:existing];
        }
    }
    self.overlayView = existing;
    gActiveViSubOverlay = existing;
}

- (void)applyNativeCaptionVisibility {
    if (!self.nativeCaptionView) return;
    BOOL hide = (ViSubBool(kPrefSubEnabled) || ViSubBool(kPrefDubEnabled)) && ViSubBool(kPrefHideNative);
    CGFloat targetAlpha = hide ? 0.001 : 1.0;
    if (fabs(self.nativeCaptionView.alpha - targetAlpha) > 0.002) {
        self.nativeCaptionView.alpha = targetAlpha;
    }
}

- (void)attachToPlayerVC:(YTPlayerViewController *)playerVC {
    if (![self isMainWatchPlayerVC:playerVC]) return;

    NSString *vid = playerVC.contentVideoID;
    BOOL samePlayerAndVideo = (self.activePlayerVC == playerVC && vid.length && [vid isEqualToString:self.currentVideoID]);
    self.activePlayerVC = playerVC;
    [self ensureOverlayOnPlayerVC:playerVC];
    [self applyNativeCaptionVisibility];

    if (!vid.length || samePlayerAndVideo) return;

    // Nếu trùng với video đang xem trước khi xoay ngang/dọc hoặc chuyển container, giữ nguyên trạng thái bật ViSub
    BOOL isSameObservedVideo = (self.lastObservedVideoID.length && [vid isEqualToString:self.lastObservedVideoID]);

    self.currentVideoID = vid;
    self.lastObservedVideoID = vid;
    self.generationToken += 1;
    self.isFetchingTrack = NO;
    self.trackFetchAttempts = 0;
    self.lastRetryTime = -10;

    if (!isSameObservedVideo) {
        self.currentCues = nil;
        self.lastSpokenCueIdx = -1;
        self.activeSpokenCueIdx = -1;
        self.activeCueStartSec = -1.0;
        self.lastVideoTime = -1;
        self.lastLiveEnText = nil;
        self.lastLiveCaptionTime = -1;
        self.isVideoPaused = NO;
        self.playingAdvanceCount = 0;
        self.didShowMissingTrackToast = NO;
        self.detectedSpeakerPace = 1.0;
        self.smoothedDubRate = MAX(0.85, MIN(1.65, ViSubDouble(kPrefDubRate)));
        self.needsResyncAfterSkip = NO;
        [self stopDubbing];
        [self.overlayView updateWithVi:@"" en:@""];

        // Chỉ tắt lồng tiếng khi mở một clip mới hoàn toàn (không tắt khi xoay màn hình ngang/dọc)
        ViSubSetBool(NO, kPrefDubEnabled);
    }

    [self updateClipAudioVolumeState];
    [self.overlayView refreshAppearance];

    if (ViSubBool(kPrefSubEnabled) || ViSubBool(kPrefDubEnabled)) {
        [self loadSubtitlesForPlayerVC:playerVC];
    }
}

- (void)onMiniplayerClosedIfPlayerView:(YTPlayerView *)playerView {
    // Chỉ đóng thật sự khi view của player hiện tại không còn nằm trong window nào (tránh nhầm khi xoay ngang/dọc)
    if (playerView && playerView.window) return;
    if (self.activePlayerVC && self.activePlayerVC.isViewLoaded && self.activePlayerVC.view.window) return;
    [self onMiniplayerClosed];
}

- (void)onMiniplayerClosed {
    self.generationToken += 1;
    self.isVideoPaused = NO;
    self.playingAdvanceCount = 0;
    self.didShowMissingTrackToast = NO;
    self.currentVideoID = nil;
    self.lastObservedVideoID = nil;
    self.currentCues = nil;
    self.activePlayerVC = nil;
    self.needsResyncAfterSkip = NO;
    ViSubSetBool(NO, kPrefDubEnabled);
    [self updateClipAudioVolumeState];
    [self stopDubbing];
    [self.overlayView refreshAppearance];
}

- (nullable NSString *)extractEnglishBaseUrlFromPlayerVC:(YTPlayerViewController *)playerVC {
    @try {
        id resp = playerVC.playerResponse;
        if (!resp) return nil;
        id playerData = [resp respondsToSelector:@selector(playerData)] ? [resp playerData] : resp;
        if (!playerData) return nil;

        id captions = [playerData valueForKey:@"captions"];
        id renderer = [captions valueForKey:@"playerCaptionsTracklistRenderer"];
        NSArray *tracks = nil;
        @try {
            tracks = [renderer valueForKey:@"captionTracksArray"];
        } @catch (NSException *e) {
            tracks = [renderer valueForKey:@"captionTracks"];
        }
        if (![tracks isKindOfClass:[NSArray class]] || !tracks.count) return nil;

        id bestTrack = nil;
        for (id track in tracks) {
            NSString *lang = [[track valueForKey:@"languageCode"] description];
            if (![[lang lowercaseString] hasPrefix:@"en"]) continue;
            NSString *kind = nil;
            @try { kind = [track valueForKey:@"kind"]; } @catch (NSException *e) {}
            if (![kind isEqualToString:@"asr"]) {
                bestTrack = track;
                break;
            }
            if (!bestTrack) bestTrack = track;
        }
        if (!bestTrack) return nil;

        NSString *baseUrl = nil;
        @try { baseUrl = [bestTrack valueForKey:@"baseURL"]; } @catch (NSException *e) {}
        if (!baseUrl.length) {
            @try { baseUrl = [bestTrack valueForKey:@"baseUrl"]; } @catch (NSException *e) {}
        }
        return baseUrl;
    } @catch (NSException *e) {
        return nil;
    }
}

- (void)loadSubtitlesForPlayerVC:(YTPlayerViewController *)playerVC {
    NSString *vid = playerVC.contentVideoID;
    if (!vid.length || self.isFetchingTrack || self.currentCues.count > 0) return;

    NSArray<ViSubCue *> *cached = [self.videoCueCache objectForKey:vid];
    if (cached.count > 0) {
        self.currentCues = cached;
        [self onVideoTimeChanged:MAX(0.0, self.lastVideoTime)];
        return;
    }

    NSString *baseUrl = [self extractEnglishBaseUrlFromPlayerVC:playerVC];
    if (!baseUrl.length) {
        self.trackFetchAttempts += 1;
        if (ViSubBool(kPrefDubEnabled) && self.trackFetchAttempts >= 2 && !self.nativeCaptionView && !self.didShowMissingTrackToast) {
            self.didShowMissingTrackToast = YES;
            [self.overlayView showTemporaryStatus:@"ViSub: Không có phụ đề EN (bật nút [CC] nếu có)" duration:2.8];
        }
        return;
    }

    self.isFetchingTrack = YES;
    self.trackFetchAttempts += 1;

    NSString *json3UrlStr = [baseUrl containsString:@"fmt="] ? baseUrl : [baseUrl stringByAppendingString:@"&fmt=json3"];
    NSURL *url = [NSURL URLWithString:json3UrlStr];
    if (!url) {
        self.isFetchingTrack = NO;
        return;
    }

    NSUInteger token = self.generationToken;
    __weak typeof(self) weakSelf = self;

    [[[NSURLSession sharedSession] dataTaskWithRequest:ViSubCleanRequest(url) completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        (void)response;
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || token != strongSelf.generationToken || ![vid isEqualToString:strongSelf.currentVideoID]) return;
            strongSelf.isFetchingTrack = NO;

            if (error || !data.length) {
                if (strongSelf.trackFetchAttempts >= 2 && !strongSelf.nativeCaptionView) {
                    [strongSelf.overlayView showTemporaryStatus:@"ViSub: Bấm bật nút [CC] để dịch phụ đề" duration:3.5];
                }
                return;
            }

            NSArray<ViSubCue *> *cues = ViSubParseAndMergeJson3(data);
            if (!cues.count) {
                if (strongSelf.trackFetchAttempts >= 2 && !strongSelf.nativeCaptionView) {
                    [strongSelf.overlayView showTemporaryStatus:@"ViSub: Bấm bật nút [CC] để dịch phụ đề" duration:3.5];
                }
                return;
            }

            strongSelf.currentCues = cues;
            [strongSelf translateCuesProgressively:cues videoID:vid token:token];
        });
    }] resume];
}

- (void)translateCuesProgressively:(NSArray<ViSubCue *> *)cues videoID:(NSString *)vid token:(NSUInteger)token {
    const NSUInteger batchSize = 6;
    NSMutableSet<NSNumber *> *doneOffsets = [NSMutableSet set];
    [self translateNextDynamicBatchForCues:cues videoID:vid token:token batchSize:batchSize doneOffsets:doneOffsets];
}

- (void)translateNextDynamicBatchForCues:(NSArray<ViSubCue *> *)cues
                                 videoID:(NSString *)vid
                                   token:(NSUInteger)token
                               batchSize:(NSUInteger)batchSize
                             doneOffsets:(NSMutableSet<NSNumber *> *)doneOffsets {
    if (token != self.generationToken || ![vid isEqualToString:self.currentVideoID]) return;

    NSInteger activeIdx = MAX((NSInteger)0, ViSubFindCueIndex(cues, MAX(0.0, self.lastVideoTime)));
    NSUInteger activeBatchOffset = ((NSUInteger)activeIdx / batchSize) * batchSize;

    NSNumber *chosenOffset = nil;
    for (NSUInteger off = activeBatchOffset; off < cues.count; off += batchSize) {
        if (![doneOffsets containsObject:@(off)]) {
            chosenOffset = @(off);
            break;
        }
    }
    if (!chosenOffset) {
        for (NSUInteger off = 0; off < activeBatchOffset; off += batchSize) {
            if (![doneOffsets containsObject:@(off)]) {
                chosenOffset = @(off);
                break;
            }
        }
    }

    if (!chosenOffset) {
        [self.videoCueCache setObject:cues forKey:vid];
        return;
    }

    [doneOffsets addObject:chosenOffset];
    NSUInteger offset = chosenOffset.unsignedIntegerValue;
    NSUInteger len = MIN(batchSize, cues.count - offset);
    NSMutableArray<NSString *> *batchTexts = [NSMutableArray arrayWithCapacity:len];
    for (NSUInteger i = 0; i < len; i++) {
        [batchTexts addObject:cues[offset + i].enText];
    }

    __weak typeof(self) weakSelf = self;
    ViSubTranslateBatch(batchTexts, ^(NSArray<NSString *> * _Nullable translated) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || token != strongSelf.generationToken || ![vid isEqualToString:strongSelf.currentVideoID]) return;
            if (translated.count == len) {
                for (NSUInteger i = 0; i < len; i++) {
                    if (translated[i].length) {
                        cues[offset + i].viText = translated[i];
                    }
                }
                [strongSelf onVideoTimeChanged:MAX(0.0, strongSelf.lastVideoTime)];
            }
            [strongSelf translateNextDynamicBatchForCues:cues videoID:vid token:token batchSize:batchSize doneOffsets:doneOffsets];
        });
    });
}

#pragma mark - Live Caption Fallback (Khi video dùng pot token)

static void ViSubCollectLabelsText(UIView *view, NSMutableArray<NSString *> *outArr, NSInteger depth, NSInteger *visitBudget) {
    if (!view || view.hidden || depth > 8 || !visitBudget || *visitBudget <= 0) return;
    (*visitBudget)--;
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text;
        if (t.length) [outArr addObject:t];
    } else if ([view isKindOfClass:[UITextView class]]) {
        NSString *t = ((UITextView *)view).text;
        if (t.length) [outArr addObject:t];
    }
    NSArray<UIView *> *subviews = view.subviews;
    if (!subviews.count) return;
    NSArray<UIView *> *snapshot = [subviews copy];
    for (UIView *sub in snapshot) {
        if (*visitBudget <= 0) break;
        ViSubCollectLabelsText(sub, outArr, depth + 1, visitBudget);
    }
}

static UIView * _Nullable ViSubFindCaptionViewRecursive(UIView *root, NSInteger depth, NSInteger *visitBudget) {
    if (!root || depth > 12 || !visitBudget || *visitBudget <= 0) return nil;
    (*visitBudget)--;
    NSString *cls = NSStringFromClass([root class]);
    if ([cls containsString:@"CaptionView"] && ![cls isEqualToString:@"ViSubOverlayView"]) {
        return root;
    }
    NSArray<UIView *> *subviews = root.subviews;
    if (!subviews.count) return nil;
    NSArray<UIView *> *snapshot = [subviews copy];
    for (UIView *sub in snapshot) {
        if (*visitBudget <= 0) break;
        UIView *found = ViSubFindCaptionViewRecursive(sub, depth + 1, visitBudget);
        if (found) return found;
    }
    return nil;
}

- (void)updateDetectedPaceWithCuePace:(double)cuePace {
    double clamped = MAX(0.80, MIN(1.55, cuePace));
    if (fabs(self.detectedSpeakerPace - 1.0) < 0.001) {
        self.detectedSpeakerPace = 0.50 * 1.0 + 0.50 * clamped;
    } else {
        self.detectedSpeakerPace = 0.60 * self.detectedSpeakerPace + 0.40 * clamped;
    }
}

- (void)handleLiveCaptionView:(UIView *)captionView {
    if (![NSThread isMainThread]) {
        __weak UIView *weakCap = captionView;
        dispatch_async(dispatch_get_main_queue(), ^{
            [self handleLiveCaptionView:weakCap];
        });
        return;
    }
    if (!captionView || ![captionView isKindOfClass:[UIView class]] || !captionView.window) return;
    if (!self.activePlayerVC || !self.activePlayerVC.isViewLoaded || ![captionView isDescendantOfView:self.activePlayerVC.view]) return;
    self.nativeCaptionView = captionView;
    [self applyNativeCaptionVisibility];

    if (self.currentCues.count > 0) return;
    if (!ViSubBool(kPrefSubEnabled) && !ViSubBool(kPrefDubEnabled)) return;

    NSTimeInterval nowWall = CACurrentMediaTime();
    if (self.lastHandledCaptionWallTime > 0 && (nowWall - self.lastHandledCaptionWallTime) < 0.05) {
        return;
    }
    self.lastHandledCaptionWallTime = nowWall;

    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    NSInteger budget = 80;
    ViSubCollectLabelsText(captionView, lines, 0, &budget);
    NSString *rawEn = ViSubDecodeEntities([lines componentsJoinedByString:@" "]);
    NSString *enText = ViSubStripArrowsAndMusicTags(rawEn);

    // Bỏ qua và im lặng hoàn toàn khi gặp >> hoặc [Music]
    if (!enText.length || !ViSubHasAlphanumeric(enText)) {
        if (rawEn.length) {
            self.lastLiveEnText = @"";
            self.needsResyncAfterSkip = YES;
            [self.overlayView updateWithVi:@"" en:@""];
        }
        return;
    }

    if ([enText isEqualToString:self.lastLiveEnText]) return;

    if (self.lastLiveCaptionTime > 0 && self.lastLiveEnText.length) {
        NSTimeInterval elapsed = nowWall - self.lastLiveCaptionTime;
        if (elapsed >= 0.4 && elapsed <= 8.0) {
            double pace = ViSubEstimateCuePace(self.lastLiveEnText, elapsed * [self currentVideoPlaybackRate]);
            [self updateDetectedPaceWithCuePace:pace];
        }
    }
    self.lastLiveEnText = enText;
    self.lastLiveCaptionTime = nowWall;

    // Nếu phụ đề live của clip đã là Tiếng Việt sẵn -> hiển thị trực tiếp, không gửi dịch vòng vèo
    if (ViSubLooksVietnamese(enText)) {
        [self.overlayView updateWithVi:enText en:@""];
        return;
    }

    NSString *cachedVi = [self.livePhraseCache objectForKey:enText];
    if (cachedVi.length) {
        [self.overlayView updateWithVi:cachedVi en:enText];
        if (ViSubBool(kPrefDubEnabled) && !self.isVideoPaused && !self.isSpeaking) {
            NSString *dubText = ViSubSanitizeTextForDubbing(cachedVi, enText);
            if (dubText.length > 0) {
                self.activeCueStartSec = MAX(0.0, self.lastVideoTime);
                [self speakText:dubText hardDeadline:0.0 fallbackDuration:2.8];
            } else {
                self.needsResyncAfterSkip = YES;
            }
        }
        return;
    }

    NSUInteger token = self.generationToken;
    __weak typeof(self) weakSelf = self;
    ViSubTranslateBatch(@[enText], ^(NSArray<NSString *> * _Nullable translated) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || token != strongSelf.generationToken || strongSelf.currentCues.count > 0) return;
            NSString *vi = translated.firstObject;
            if (!vi.length) return;
            [strongSelf.livePhraseCache setObject:vi forKey:enText];
            if ([strongSelf.lastLiveEnText isEqualToString:enText]) {
                [strongSelf.overlayView updateWithVi:vi en:enText];
                if (ViSubBool(kPrefDubEnabled) && !strongSelf.isVideoPaused && !strongSelf.isSpeaking) {
                    NSString *dubText = ViSubSanitizeTextForDubbing(vi, enText);
                    if (dubText.length > 0) {
                        strongSelf.activeCueStartSec = MAX(0.0, strongSelf.lastVideoTime);
                        [strongSelf speakText:dubText hardDeadline:0.0 fallbackDuration:2.8];
                    } else {
                        strongSelf.needsResyncAfterSkip = YES;
                    }
                }
            }
        });
    });
}

#pragma mark - Time Sync & Adaptive Google TTS Dubbing

- (NSTimeInterval)computeHardDeadlineForCueAtIndex:(NSInteger)idx {
    ViSubCue *cue = self.currentCues[idx];
    ViSubCue *nextSpeechCue = nil;
    for (NSInteger j = idx + 1; j < (NSInteger)self.currentCues.count; j++) {
        ViSubCue *candidate = self.currentCues[j];
        NSString *check = ViSubSanitizeTextForDubbing(candidate.viText.length ? candidate.viText : candidate.enText, candidate.enText);
        if (check.length > 0) {
            nextSpeechCue = candidate;
            break;
        }
    }

    if (nextSpeechCue) {
        // Chừa 0.10s trước khi câu kế tiếp bắt đầu và không mượn quá 0.45s khoảng lặng sau câu hiện tại
        NSTimeInterval gapSafeLimit = MAX(cue.startSec + 0.35, nextSpeechCue.startSec - 0.10);
        return MIN(gapSafeLimit, cue.endSec + 0.45);
    }
    return cue.endSec + 0.25;
}

- (void)onVideoTimeChanged:(NSTimeInterval)timeSec {
    if (self.lastVideoTime >= 0 && fabs(timeSec - self.lastVideoTime) > 1.5) {
        [self onSeek];
    } else if (self.lastVideoTime >= 0) {
        NSTimeInterval delta = timeSec - self.lastVideoTime;
        if (delta > 0.03 && delta < 1.0) {
            self.playingAdvanceCount += 1;
            if (self.isVideoPaused && self.playingAdvanceCount >= 2) {
                self.isVideoPaused = NO;
            }
        } else if (fabs(delta) <= 0.001) {
            self.playingAdvanceCount = 0;
        }
    }
    self.lastVideoTime = timeSec;

    if (!self.currentCues.count && (ViSubBool(kPrefSubEnabled) || ViSubBool(kPrefDubEnabled))) {
        if (!self.isFetchingTrack && self.trackFetchAttempts < 6 && (timeSec - self.lastRetryTime) >= 1.0) {
            self.lastRetryTime = timeSec;
            if (self.activePlayerVC) {
                [self loadSubtitlesForPlayerVC:self.activePlayerVC];
            }
        }
        NSTimeInterval nowWall = CACurrentMediaTime();
        if (!self.nativeCaptionView && self.activePlayerVC.isViewLoaded && (nowWall - self.lastCaptionSearchWallTime) >= 0.45) {
            self.lastCaptionSearchWallTime = nowWall;
            NSInteger findBudget = 160;
            self.nativeCaptionView = ViSubFindCaptionViewRecursive(self.activePlayerVC.view, 0, &findBudget);
        }
        if (self.nativeCaptionView && (nowWall - self.lastLivePollWallTime) >= 0.12) {
            self.lastLivePollWallTime = nowWall;
            [self handleLiveCaptionView:self.nativeCaptionView];
        }
        return;
    }

    if (!self.currentCues.count) return;

    NSInteger idx = ViSubFindCueIndex(self.currentCues, timeSec);
    if (idx < 0) {
        [self.overlayView updateWithVi:@"" en:@""];
        self.needsResyncAfterSkip = YES;
        return;
    }

    ViSubCue *cue = self.currentCues[idx];
    [self.overlayView updateWithVi:(cue.viText.length ? cue.viText : @"Đang dịch...") en:cue.enText];

    // Nếu câu cũ bị đọc trễ lấn sang câu mới của nhân vật chính, ngắt phần trễ và kích hoạt tái đồng bộ tốc độ ngay
    if (self.isSpeaking && self.activeSpokenCueIdx >= 0 && idx > self.activeSpokenCueIdx && self.activeCueHardDeadline > 0.0 && timeSec > self.activeCueHardDeadline + 0.08) {
        self.needsResyncAfterSkip = YES;
        [self stopDubbing];
    }

    if (ViSubBool(kPrefDubEnabled) && !self.isVideoPaused && !self.isSpeaking && idx != self.lastSpokenCueIdx && cue.viText.length > 0) {
        self.lastSpokenCueIdx = idx;
        NSString *dubText = ViSubSanitizeTextForDubbing(cue.viText, cue.enText);
        if (dubText.length > 0) {
            // Cập nhật nhận diện tốc độ nói của nhân vật từ cue hiện tại & cue kế cận
            double localPace = cue.speakerPace;
            if (idx + 1 < (NSInteger)self.currentCues.count) {
                localPace = 0.7 * localPace + 0.3 * self.currentCues[idx + 1].speakerPace;
            }
            [self updateDetectedPaceWithCuePace:localPace];

            self.activeSpokenCueIdx = idx;
            self.activeCueStartSec = cue.startSec;
            NSTimeInterval hardDeadline = [self computeHardDeadlineForCueAtIndex:idx];
            [self speakText:dubText hardDeadline:hardDeadline fallbackDuration:MAX(0.5, cue.endSec - cue.startSec)];
        } else {
            // Im lặng và bỏ qua khi gặp >> hoặc [Music], đồng thời kích hoạt tái đồng bộ cho câu nói kế tiếp
            self.needsResyncAfterSkip = YES;
        }
    }
}

- (void)onSeek {
    [self stopDubbing];
    self.lastSpokenCueIdx = -1;
    self.playingAdvanceCount = 0;
    self.needsResyncAfterSkip = YES;
}

- (void)stopDubbing {
    self.speakToken += 1;
    self.isSpeaking = NO;
    self.activeSpokenCueIdx = -1;
    self.activeCueStartSec = -1.0;
    [self.pendingAudioChunks removeAllObjects];

    if (self.activeTtsTask) {
        [self.activeTtsTask cancel];
        self.activeTtsTask = nil;
    }
    if (self.audioPlayer) {
        [self.audioPlayer stop];
        self.audioPlayer = nil;
    }
}

- (void)speakText:(NSString *)text hardDeadline:(NSTimeInterval)hardDeadline fallbackDuration:(NSTimeInterval)fallbackDuration {
    if (!text.length) return;
    self.speakToken += 1;
    NSUInteger token = self.speakToken;
    self.isSpeaking = YES;
    self.activeCueHardDeadline = hardDeadline;
    self.activeCueFallbackDuration = fallbackDuration;

    NSArray<NSString *> *chunks = ViSubSplitTextForTts(text, 180);
    [self.pendingAudioChunks removeAllObjects];
    [self.pendingAudioChunks addObjectsFromArray:chunks];

    // Luôn sử dụng cố định giọng đọc Google TTS tích hợp
    [self playNextGoogleTtsChunkWithToken:token retryCount:0];
}

- (double)computeAdaptiveRateForAudioDuration:(NSTimeInterval)audioDuration chunkLength:(NSUInteger)chunkLength {
    double baseRate = MAX(0.85, MIN(1.65, ViSubDouble(kPrefDubRate)));
    double videoRate = [self currentVideoPlaybackRate];
    double nowSec = MAX(0.0, self.lastVideoTime);

    double remainingWallWindow;
    if (self.activeCueHardDeadline > 0.0) {
        remainingWallWindow = MAX(0.28, (self.activeCueHardDeadline - nowSec) / videoRate);
    } else {
        remainingWallWindow = MAX(0.45, self.activeCueFallbackDuration / videoRate);
    }

    NSUInteger remainingChars = chunkLength;
    for (NSString *pending in self.pendingAudioChunks) {
        remainingChars += pending.length;
    }
    double chunkShare = (double)chunkLength / (double)MAX((NSUInteger)1, remainingChars);
    double chunkWindow = MAX(0.28, remainingWallWindow * chunkShare);

    // Tính tốc độ chính xác theo thời lượng thực của file âm thanh Google TTS để không trễ sang câu sau
    double requiredRateToFit = MAX(0.20, audioDuration) / chunkWindow;
    double paceAdjustedBase = baseRate * (0.72 + 0.28 * self.detectedSpeakerPace) * videoRate;
    double targetRate = MAX(paceAdjustedBase, requiredRateToFit);

    double entryLag = (self.activeCueStartSec >= 0.0) ? MAX(0.0, nowSec - self.activeCueStartSec) : 0.0;
    BOOL resyncActive = (self.needsResyncAfterSkip || entryLag > 0.18);

    double nextRate;
    if (resyncActive) {
        // Tự động canh chỉnh nhanh lại tốc độ đọc trùng lớp với nhân vật chính sau khi bỏ qua hoặc bị trễ
        nextRate = targetRate;
        self.needsResyncAfterSkip = NO;
    } else if (requiredRateToFit > self.smoothedDubRate) {
        nextRate = MAX(requiredRateToFit, 0.75 * targetRate + 0.25 * self.smoothedDubRate);
    } else if (targetRate > self.smoothedDubRate) {
        nextRate = 0.65 * targetRate + 0.35 * self.smoothedDubRate;
    } else {
        nextRate = 0.45 * targetRate + 0.55 * self.smoothedDubRate;
    }

    double maxCap = (resyncActive && requiredRateToFit > 1.85) ? 2.05 : 1.85;
    double finalRate = MAX(0.85, MIN(maxCap, nextRate));
    self.smoothedDubRate = finalRate;
    return finalRate;
}

- (void)playNextGoogleTtsChunkWithToken:(NSUInteger)token retryCount:(NSInteger)retryCount {
    if (token != self.speakToken || self.isVideoPaused || !self.pendingAudioChunks.count) {
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    if (self.activeCueHardDeadline > 0.0 && self.lastVideoTime > self.activeCueHardDeadline + 0.12) {
        // Câu hiện tại đã quá hạn (do mạng phản hồi chậm), bỏ qua và kích hoạt tái đồng bộ cho câu sau
        self.needsResyncAfterSkip = YES;
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    NSString *chunk = self.pendingAudioChunks.firstObject;
    [self.pendingAudioChunks removeObjectAtIndex:0];

    NSString *encoded = ViSubPercentEncode(chunk);
    NSString *urlStr = [NSString stringWithFormat:@"https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=vi&q=%@", encoded];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        [self playNextGoogleTtsChunkWithToken:token retryCount:0];
        return;
    }

    if (self.activeTtsTask) {
        [self.activeTtsTask cancel];
        self.activeTtsTask = nil;
    }

    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:ViSubCleanRequest(url) completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger statusCode = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || token != strongSelf.speakToken || strongSelf.isVideoPaused) return;
            strongSelf.activeTtsTask = nil;

            if (error || statusCode != 200 || data.length < 100) {
                if (retryCount < 1 && (!error || error.code != NSURLErrorCancelled)) {
                    [strongSelf.pendingAudioChunks insertObject:chunk atIndex:0];
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        __strong typeof(weakSelf) s2 = weakSelf;
                        if (s2 && token == s2.speakToken && !s2.isVideoPaused) {
                            [s2 playNextGoogleTtsChunkWithToken:token retryCount:(retryCount + 1)];
                        }
                    });
                } else {
                    if (statusCode == 429) {
                        [strongSelf.overlayView showTemporaryStatus:@"ViSub: Google TTS tạm giới hạn (429)" duration:2.5];
                    }
                    [strongSelf playNextGoogleTtsChunkWithToken:token retryCount:0];
                }
                return;
            }

            if (strongSelf.activeCueHardDeadline > 0.0 && strongSelf.lastVideoTime > strongSelf.activeCueHardDeadline + 0.12) {
                strongSelf.needsResyncAfterSkip = YES;
                [strongSelf finishCurrentSpeechIfMatchingToken:token];
                return;
            }

            NSError *audioErr = nil;
            AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithData:data error:&audioErr];
            if (audioErr || !player) {
                [strongSelf playNextGoogleTtsChunkWithToken:token retryCount:0];
                return;
            }

            double adaptiveRate = [strongSelf computeAdaptiveRateForAudioDuration:player.duration chunkLength:chunk.length];

            [strongSelf ensureAudioSessionActive];
            player.delegate = strongSelf;
            player.enableRate = YES;
            player.rate = (float)adaptiveRate;
            player.volume = 1.0f;
            strongSelf.audioPlayer = player;
            [player prepareToPlay];
            [player play];
        });
    }];
    self.activeTtsTask = task;
    [task resume];
}

- (void)finishCurrentSpeechIfMatchingToken:(NSUInteger)token {
    if (token != self.speakToken) return;
    self.isSpeaking = NO;
    self.activeSpokenCueIdx = -1;
    self.activeCueStartSec = -1.0;
    [self.pendingAudioChunks removeAllObjects];
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)player;
    (void)flag;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.audioPlayer = nil;
        if (!self.isSpeaking) return;
        if (self.pendingAudioChunks.count > 0 && !self.isVideoPaused) {
            [self playNextGoogleTtsChunkWithToken:self.speakToken retryCount:0];
        } else {
            [self finishCurrentSpeechIfMatchingToken:self.speakToken];
        }
    });
}

@end
#pragma mark - Description Box Button & Full Dropdown (Tự đổi màu theo từng clip)

static id ViSubDescSafeValue(id obj, NSString *selectorName) {
    if (!obj || !selectorName.length) return nil;
    if (![NSThread isMainThread]) return nil;
    @try {
        SEL sel = NSSelectorFromString(selectorName);
        if ([obj respondsToSelector:sel]) {
            NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
            const char *retType = sig ? [sig methodReturnType] : NULL;
            if (sig && sig.numberOfArguments == 2 && retType && (retType[0] == '@' || retType[0] == '#')) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                return [obj performSelector:sel];
#pragma clang diagnostic pop
            }
            return nil;
        }
        return nil;
    } @catch (NSException *e) {
        return nil;
    }
}

static NSString *ViSubDescSafeString(id obj, NSString *selectorName) {
    id val = ViSubDescSafeValue(obj, selectorName);
    return [val isKindOfClass:[NSString class]] ? (NSString *)val : @"";
}

static NSString *ViSubDescFormatViews(NSString *rawCount) {
    if (!rawCount.length) return @"";
    NSScanner *scanner = [NSScanner scannerWithString:rawCount];
    long long num = 0;
    if ([scanner scanLongLong:&num] && scanner.isAtEnd && num >= 0) {
        NSNumberFormatter *fmt = [[NSNumberFormatter alloc] init];
        fmt.numberStyle = NSNumberFormatterDecimalStyle;
        fmt.groupingSeparator = @".";
        NSString *formatted = [fmt stringFromNumber:@(num)];
        if (formatted.length) {
            return [NSString stringWithFormat:@"%@ lượt xem", formatted];
        }
    }
    return rawCount;
}

static NSString *ViSubDescNormalizeText(NSString *input) {
    if (!input.length) return @"";
    NSString *s = [[input lowercaseString] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    s = [s stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    s = [s stringByReplacingOccurrencesOfString:@"\t" withString:@" "];
    while ([s containsString:@"  "]) {
        s = [s stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *ViSubDescExtractNodeText(UIView *view) {
    if (!view || view.hidden || view.alpha < 0.01) return @"";
    if (view.tag == kViSubDescButtonTag || view.tag == kViSubDescDropdownTag) return @"";

    NSMutableString *buf = [NSMutableString string];
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text;
        if (t.length) [buf appendString:t];
    } else if ([view isKindOfClass:[UITextView class]]) {
        NSString *t = ((UITextView *)view).text;
        if (t.length) [buf appendString:t];
    }

    if (buf.length == 0 && view.accessibilityLabel.length) {
        [buf appendString:view.accessibilityLabel];
    }

    if (buf.length == 0) {
        id node = ViSubDescSafeValue(view, @"keepalive_node");
        if (node) {
            id attr = ViSubDescSafeValue(node, @"attributedText") ?: ViSubDescSafeValue(node, @"attributedString");
            if (!attr) {
                id curNode = ViSubDescSafeValue(node, @"currentTextNode");
                if (curNode) {
                    attr = ViSubDescSafeValue(curNode, @"attributedText") ?: ViSubDescSafeValue(curNode, @"attributedString");
                }
            }
            if ([attr isKindOfClass:[NSAttributedString class]]) {
                NSString *s = ((NSAttributedString *)attr).string;
                if (s.length) [buf appendString:s];
            } else {
                NSString *nodeA11y = ViSubDescSafeString(node, @"accessibilityLabel");
                if (nodeA11y.length) [buf appendString:nodeA11y];
            }
        }
    }
    return buf;
}

static YTPlayerViewController *ViSubDescResolvePlayerVC(YTEngagementPanelView *panel) {
    // 1) Lấy trực tiếp từ ViSubManager đang quản lý video hiện tại
    YTPlayerViewController *activeVC = [ViSubManager shared].activePlayerVC;
    if (activeVC && ViSubDescSafeValue(activeVC, @"playerResponse")) {
        return activeVC;
    }

    // 2) Fallback: duyệt ngược chuỗi parentViewController từ resizeDelegate
    id cur = ViSubDescSafeValue(panel, @"resizeDelegate");
    for (int i = 0; i < 6 && cur; i++) {
        id pvc = ViSubDescSafeValue(cur, @"playerViewController");
        if (pvc) return (YTPlayerViewController *)pvc;
        if ([NSStringFromClass([cur class]) isEqualToString:@"YTPlayerViewController"]) {
            return (YTPlayerViewController *)cur;
        }
        cur = ViSubDescSafeValue(cur, @"parentViewController");
    }
    return activeVC;
}

static NSDictionary<NSString *, NSString *> *ViSubDescFetchClipInfo(YTEngagementPanelView *panel) {
    YTPlayerViewController *playerVC = ViSubDescResolvePlayerVC(panel);
    NSString *videoID = ViSubDescSafeString(playerVC, @"contentVideoID");
    id resp = ViSubDescSafeValue(playerVC, @"playerResponse");
    id playerData = ViSubDescSafeValue(resp, @"playerData") ?: resp;
    id videoDetails = ViSubDescSafeValue(playerData, @"videoDetails");

    NSString *title = ViSubDescSafeString(videoDetails, @"title");
    NSString *author = ViSubDescSafeString(videoDetails, @"author");
    NSString *viewCountRaw = ViSubDescSafeString(videoDetails, @"viewCount");
    NSString *shortDesc = ViSubDescSafeString(videoDetails, @"shortDescription");

    return @{
        @"videoID": videoID ?: @"",
        @"title": title ?: @"",
        @"author": author ?: @"",
        @"views": ViSubDescFormatViews(viewCountRaw) ?: @"",
        @"description": shortDesc ?: @"",
    };
}

#pragma mark - Tự động lấy màu theo từng clip (Ambient Color Engine)

static BOOL ViSubDescGetHSBA(UIColor *color, CGFloat *h, CGFloat *s, CGFloat *b, CGFloat *a) {
    if (!color) return NO;
    if ([color getHue:h saturation:s brightness:b alpha:a]) {
        return YES;
    }
    CGFloat w = 0.0, alpha = 0.0;
    if ([color getWhite:&w alpha:&alpha]) {
        if (h) *h = 0.0;
        if (s) *s = 0.0;
        if (b) *b = w;
        if (a) *a = alpha;
        return YES;
    }
    return NO;
}

static BOOL ViSubDescGetRGBA(UIColor *color, CGFloat *r, CGFloat *g, CGFloat *b, CGFloat *a) {
    if (!color) return NO;
    if ([color getRed:r green:g blue:b alpha:a]) {
        return YES;
    }
    CGFloat w = 0.0, alpha = 0.0;
    if ([color getWhite:&w alpha:&alpha]) {
        if (r) *r = w;
        if (g) *g = w;
        if (b) *b = w;
        if (a) *a = alpha;
        return YES;
    }
    return NO;
}

static CGFloat ViSubDescColorDistance(UIColor *c1, UIColor *c2) {
    if (!c1 || !c2) return 999.0;
    CGFloat r1 = 0, g1 = 0, b1 = 0, a1 = 0;
    CGFloat r2 = 0, g2 = 0, b2 = 0, a2 = 0;
    if (!ViSubDescGetRGBA(c1, &r1, &g1, &b1, &a1)) return 999.0;
    if (!ViSubDescGetRGBA(c2, &r2, &g2, &b2, &a2)) return 999.0;
    return fabs(r1 - r2) + fabs(g1 - g2) + fabs(b1 - b2);
}

static BOOL ViSubDescIsGoodAmbientColor(UIColor *color, BOOL isDark) {
    CGFloat h = 0, s = 0, b = 0, a = 0;
    if (!ViSubDescGetHSBA(color, &h, &s, &b, &a)) return NO;
    if (a < 0.35) return NO;
    if (isDark) {
        return (b >= 0.07 && b <= 0.60);
    }
    return (b >= 0.55 && b <= 0.97);
}

static UIColor *ViSubDescResolvedViewColor(UIView *view) {
    if (!view) return nil;
    UIColor *raw = view.backgroundColor;
    if (!raw && view.layer.backgroundColor) {
        raw = [UIColor colorWithCGColor:view.layer.backgroundColor];
    }
    if (!raw) return nil;
    return [raw resolvedColorWithTraitCollection:view.traitCollection];
}

// Đọc màu trực tiếp từ thuộc tính view/CGImage (tuyệt đối KHÔNG gọi renderInContext: trên Texture CALayer để tránh crash CoreAnimation)
static UIColor *ViSubDescSamplePointColor(UIView *view, CGPoint point) {
    if (!view || !view.layer || view.bounds.size.width < 16.0 || view.bounds.size.height < 16.0) return nil;
    UIColor *direct = ViSubDescResolvedViewColor(view);
    if (direct) return direct;

    id contents = view.layer.contents;
    if (!contents) return nil;
    CFTypeRef rawRef = (__bridge CFTypeRef)contents;
    if (CFGetTypeID(rawRef) != CGImageGetTypeID()) return nil;
    CGImageRef img = (CGImageRef)rawRef;
    size_t imgW = CGImageGetWidth(img);
    size_t imgH = CGImageGetHeight(img);
    if (imgW < 2 || imgH < 2) return nil;

    CGFloat nx = MAX(0.0, MIN(0.999, point.x / MAX(1.0, view.bounds.size.width)));
    CGFloat ny = MAX(0.0, MIN(0.999, point.y / MAX(1.0, view.bounds.size.height)));
    size_t pxX = MIN(imgW - 1, (size_t)(nx * (CGFloat)imgW));
    size_t pxY = MIN(imgH - 1, (size_t)(ny * (CGFloat)imgH));

    CGImageRef cropped = CGImageCreateWithImageInRect(img, CGRectMake((CGFloat)pxX, (CGFloat)pxY, 1.0, 1.0));
    if (!cropped) return nil;

    unsigned char pixel[4] = {0, 0, 0, 0};
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    if (!cs) {
        CGImageRelease(cropped);
        return nil;
    }

    CGContextRef ctx = CGBitmapContextCreate(pixel,
                                             1,
                                             1,
                                             8,
                                             4,
                                             cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) {
        CGImageRelease(cropped);
        return nil;
    }

    CGContextDrawImage(ctx, CGRectMake(0.0, 0.0, 1.0, 1.0), cropped);
    CGContextRelease(ctx);
    CGImageRelease(cropped);

    CGFloat a = (CGFloat)pixel[3] / 255.0;
    if (a < 0.35) return nil;
    CGFloat r = MIN(1.0, ((CGFloat)pixel[0] / 255.0) / a);
    CGFloat g = MIN(1.0, ((CGFloat)pixel[1] / 255.0) / a);
    CGFloat b = MIN(1.0, ((CGFloat)pixel[2] / 255.0) / a);
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0];
}

static void ViSubDescConsiderCandidateColor(UIColor *candidate,
                                            BOOL isDark,
                                            UIColor **bestColor,
                                            CGFloat *bestSat) {
    if (!candidate || !ViSubDescIsGoodAmbientColor(candidate, isDark)) return;
    CGFloat h = 0, s = 0, b = 0, a = 0;
    if (!ViSubDescGetHSBA(candidate, &h, &s, &b, &a)) return;
    if (!(*bestColor) || s > *bestSat + 0.01) {
        *bestColor = candidate;
        *bestSat = s;
    }
}

static void ViSubDescCollectDirectColorsInSubtree(UIView *root,
                                                  BOOL isDark,
                                                  UIColor **bestColor,
                                                  CGFloat *bestSat,
                                                  NSInteger depth,
                                                  NSInteger *visitBudget) {
    if (!root || root.hidden || root.alpha < 0.05 || depth > 5 || !visitBudget || *visitBudget <= 0) return;
    if (root.tag == kViSubDescButtonTag || root.tag == kViSubDescDropdownTag) return;
    (*visitBudget)--;

    UIColor *col = ViSubDescResolvedViewColor(root);
    ViSubDescConsiderCandidateColor(col, isDark, bestColor, bestSat);

    NSArray<UIView *> *subviews = root.subviews;
    if (!subviews.count) return;
    for (UIView *sub in [subviews copy]) {
        if (*visitBudget <= 0) break;
        ViSubDescCollectDirectColorsInSubtree(sub, isDark, bestColor, bestSat, depth + 1, visitBudget);
    }
}

// Tìm 3 ô thống kê (Lượt thích / Lượt xem / Ngày đăng) để lấy đúng màu ambient và đo vị trí cân đối
static void ViSubDescCollectStatsPills(UIView *root,
                                       UIView *headerView,
                                       CGFloat panelW,
                                       NSMutableArray<UIView *> *pills,
                                       NSInteger depth,
                                       NSInteger *visitBudget) {
    if (!root || root == headerView || root.hidden || root.alpha < 0.05 || depth > 14 || !visitBudget || *visitBudget <= 0) return;
    if (root.tag == kViSubDescButtonTag || root.tag == kViSubDescDropdownTag) return;
    (*visitBudget)--;

    NSString *norm = ViSubDescNormalizeText(ViSubDescExtractNodeText(root));
    BOOL isStatLabel = ([norm containsString:@"lượt thích"] ||
                        [norm containsString:@"lượt xem"] ||
                        [norm isEqualToString:@"likes"] ||
                        [norm isEqualToString:@"views"]);
    if (isStatLabel) {
        UIView *cur = root;
        UIView *bestPill = nil;
        while (cur && cur != headerView && ![cur isKindOfClass:[UIScrollView class]]) {
            CGFloat w = cur.bounds.size.width;
            CGFloat h = cur.bounds.size.height;
            if (w >= 64.0 && w <= panelW * 0.55 && h >= 32.0 && h <= 120.0) {
                bestPill = cur;
                if (cur.layer.cornerRadius >= 4.0) break;
            } else if (w > panelW * 0.55) {
                break;
            }
            cur = cur.superview;
        }
        if (bestPill && ![pills containsObject:bestPill]) {
            [pills addObject:bestPill];
        }
    }

    NSArray<UIView *> *subviews = root.subviews;
    if (!subviews.count) return;
    for (UIView *sub in [subviews copy]) {
        if (*visitBudget <= 0) break;
        ViSubDescCollectStatsPills(sub, headerView, panelW, pills, depth + 1, visitBudget);
    }
}

// Đo chính xác mép trái/phải, chiều cao và bo góc của cụm 3 ô thống kê để căn cân đối
static NSDictionary *ViSubDescMeasureStatsBounds(YTEngagementPanelView *panel) {
    CGFloat panelW = panel.bounds.size.width;
    CGFloat defaultLeft = 16.0;
    CGFloat defaultRight = MAX(defaultLeft + 120.0, panelW - 16.0);
    CGFloat defaultHeight = 68.0;
    CGFloat defaultRadius = 12.0;

    if (panelW < 120.0) {
        return @{
            @"found": @NO,
            @"leftX": @(defaultLeft),
            @"rightX": @(defaultRight),
            @"height": @(defaultHeight),
            @"cornerRadius": @(defaultRadius),
            @"bottomY": @(0.0),
        };
    }

    NSMutableArray<UIView *> *pills = [NSMutableArray array];
    NSInteger statsBudget = 320;
    ViSubDescCollectStatsPills(panel, panel.headerView, panelW, pills, 0, &statsBudget);

    CGFloat minX = CGFLOAT_MAX;
    CGFloat maxX = -CGFLOAT_MAX;
    CGFloat maxY = -CGFLOAT_MAX;
    CGFloat totalH = 0.0;
    NSInteger countH = 0;
    CGFloat radius = 0.0;

    for (UIView *pill in pills) {
        if (!pill.superview || pill.hidden || pill.alpha < 0.05) continue;
        CGRect r = [pill.superview convertRect:pill.frame toView:panel];
        if (r.size.width < 50.0 || r.size.height < 32.0) continue;
        minX = MIN(minX, CGRectGetMinX(r));
        maxX = MAX(maxX, CGRectGetMaxX(r));
        maxY = MAX(maxY, CGRectGetMaxY(r));
        totalH += r.size.height;
        countH += 1;
        if (radius < 4.0 && pill.layer.cornerRadius >= 6.0 && pill.layer.cornerRadius <= 20.0) {
            radius = pill.layer.cornerRadius;
        }
    }

    BOOL validHorizontal = (countH > 0 &&
                            (maxX - minX) >= panelW * 0.72 &&
                            minX >= 8.0 && minX <= 32.0 &&
                            (panelW - maxX) >= 8.0 && (panelW - maxX) <= 32.0);

    CGFloat finalLeft = validHorizontal ? minX : defaultLeft;
    CGFloat finalRight = validHorizontal ? maxX : defaultRight;
    CGFloat avgH = (countH > 0) ? (totalH / countH) : defaultHeight;
    CGFloat finalH = MAX(62.0, MIN(78.0, avgH));
    CGFloat finalRadius = (radius >= 6.0) ? radius : defaultRadius;

    return @{
        @"found": @(validHorizontal),
        @"leftX": @(finalLeft),
        @"rightX": @(finalRight),
        @"height": @(finalH),
        @"cornerRadius": @(finalRadius),
        @"bottomY": @(validHorizontal ? maxY : 0.0),
    };
}

static UIColor *ViSubDescSampleClipAmbientColor(YTEngagementPanelView *panel,
                                                UIView *hostView,
                                                BOOL btnAlreadyAdded) {
    BOOL isDark = (panel.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    UIColor *bestColor = nil;
    CGFloat bestSat = -1.0;

    // 1) Ưu tiên lấy màu trực tiếp từ 3 ô thống kê (Lượt thích / Lượt xem / Ngày đăng) để đồng màu hoàn toàn
    NSMutableArray<UIView *> *pills = [NSMutableArray array];
    NSInteger statsBudget = 320;
    ViSubDescCollectStatsPills(panel, panel.headerView, panel.bounds.size.width, pills, 0, &statsBudget);
    for (UIView *pill in pills) {
        NSInteger colorBudget = 80;
        ViSubDescCollectDirectColorsInSubtree(pill, isDark, &bestColor, &bestSat, 0, &colorBudget);
        if (bestSat < 0.02) {
            CGFloat pw = pill.bounds.size.width;
            CGFloat ph = pill.bounds.size.height;
            CGPoint pts[] = {
                CGPointMake(pw * 0.14, ph * 0.22),
                CGPointMake(pw * 0.86, ph * 0.22),
                CGPointMake(pw * 0.50, ph * 0.12),
            };
            for (int i = 0; i < 3; i++) {
                UIColor *px = ViSubDescSamplePointColor(pill, pts[i]);
                ViSubDescConsiderCandidateColor(px, isDark, &bestColor, &bestSat);
            }
        }
    }
    if (bestColor) {
        return bestColor;
    }

    // 2) Fallback: lấy từ hostView nếu không tìm thấy 3 ô thống kê
    if (hostView) {
        NSInteger hostBudget = 100;
        ViSubDescCollectDirectColorsInSubtree(hostView, isDark, &bestColor, &bestSat, 0, &hostBudget);
        if (bestColor && bestSat >= 0.02) {
            return bestColor;
        }
        if (!btnAlreadyAdded && hostView.bounds.size.width > 60.0 && hostView.bounds.size.height > 40.0) {
            CGPoint pts[] = {
                CGPointMake(18.0, 14.0),
                CGPointMake(hostView.bounds.size.width - 18.0, 14.0),
                CGPointMake(18.0, hostView.bounds.size.height - 14.0),
            };
            for (int i = 0; i < 3; i++) {
                UIColor *px = ViSubDescSamplePointColor(hostView, pts[i]);
                ViSubDescConsiderCandidateColor(px, isDark, &bestColor, &bestSat);
            }
        }
    }

    return bestColor;
}

static NSDictionary<NSString *, UIColor *> *ViSubDescBuildPaletteFromColor(UIColor *baseColor, BOOL isDark) {
    CGFloat h = 0.0, s = 0.0, b = 0.0, a = 1.0;
    BOOL valid = ViSubDescGetHSBA(baseColor, &h, &s, &b, &a);

    if (isDark) {
        if (!valid) {
            h = 0.0; s = 0.0; b = 0.16;
        }
        CGFloat bgS = (s < 0.04) ? 0.0 : MIN(0.62, s * 1.05);
        CGFloat bgB = MAX(0.14, MIN(0.30, b));

        UIColor *cardBg = [UIColor colorWithHue:h saturation:bgS brightness:bgB alpha:1.0];
        UIColor *cardHighlight = [UIColor colorWithHue:h saturation:bgS brightness:MIN(0.44, bgB + 0.08) alpha:1.0];
        UIColor *border = [UIColor colorWithHue:h saturation:bgS * 0.45 brightness:1.0 alpha:0.06];
        UIColor *accent = (bgS >= 0.06)
            ? [UIColor colorWithHue:h saturation:MIN(0.62, MAX(0.32, bgS * 0.95)) brightness:0.92 alpha:1.0]
            : [UIColor colorWithRed:0.24 green:0.65 blue:1.0 alpha:1.0];
        UIColor *iconBg = [accent colorWithAlphaComponent:0.20];
        UIColor *topBarBg = [UIColor colorWithHue:h saturation:bgS brightness:MAX(0.11, bgB - 0.02) alpha:1.0];
        UIColor *dropdownBg = [UIColor colorWithHue:h saturation:bgS * 0.65 brightness:0.08 alpha:1.0];

        return @{
            @"cardBg": cardBg,
            @"cardHighlight": cardHighlight,
            @"border": border,
            @"accent": accent,
            @"iconBg": iconBg,
            @"topBarBg": topBarBg,
            @"dropdownBg": dropdownBg,
        };
    } else {
        if (!valid) {
            h = 0.0; s = 0.0; b = 0.93;
        }
        CGFloat bgS = (s < 0.04) ? 0.0 : MIN(0.18, s);
        CGFloat bgB = MAX(0.86, MIN(0.95, b));

        UIColor *cardBg = [UIColor colorWithHue:h saturation:bgS brightness:bgB alpha:1.0];
        UIColor *cardHighlight = [UIColor colorWithHue:h saturation:bgS brightness:MAX(0.78, bgB - 0.07) alpha:1.0];
        UIColor *border = [UIColor colorWithHue:h saturation:bgS brightness:0.25 alpha:0.08];
        UIColor *accent = (bgS >= 0.04)
            ? [UIColor colorWithHue:h saturation:MIN(0.75, MAX(0.45, s)) brightness:0.62 alpha:1.0]
            : [UIColor colorWithRed:0.06 green:0.45 blue:0.85 alpha:1.0];
        UIColor *iconBg = [accent colorWithAlphaComponent:0.16];
        UIColor *topBarBg = [UIColor colorWithHue:h saturation:bgS * 0.80 brightness:0.93 alpha:1.0];
        UIColor *dropdownBg = [UIColor systemBackgroundColor];

        return @{
            @"cardBg": cardBg,
            @"cardHighlight": cardHighlight,
            @"border": border,
            @"accent": accent,
            @"iconBg": iconBg,
            @"topBarBg": topBarBg,
            @"dropdownBg": dropdownBg,
        };
    }
}

static NSDictionary<NSString *, UIColor *> *ViSubDescDefaultPalette(BOOL isDark) {
    UIColor *fallbackBase = isDark
        ? [UIColor colorWithWhite:0.16 alpha:1.0]
        : [UIColor colorWithWhite:0.93 alpha:1.0];
    return ViSubDescBuildPaletteFromColor(fallbackBase, isDark);
}

#pragma mark - Nút bấm tự đổi màu theo từng clip (UIView + UITapGestureRecognizer ưu tiên)

@interface ViSubDescButtonCard : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIView *iconBox;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *chevronView;
@property (nonatomic, strong) NSDictionary<NSString *, UIColor *> *palette;
@property (nonatomic, copy) void (^onTap)(void);
- (void)applyPalette:(NSDictionary<NSString *, UIColor *> *)palette animated:(BOOL)animated;
- (void)applyCornerRadius:(CGFloat)radius;
- (void)updateStateWithExpanded:(BOOL)expanded;
@end

@implementation ViSubDescButtonCard

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.userInteractionEnabled = YES;
        self.layer.cornerRadius = 12.0;
        self.layer.borderWidth = 0.0; // Bỏ viền dày để đồng bộ kiểu phẳng với 3 ô thống kê
        self.clipsToBounds = YES;
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        self.accessibilityLabel = @"Xem đầy đủ mô tả clip";

        _iconBox = [[UIView alloc] init];
        _iconBox.translatesAutoresizingMaskIntoConstraints = NO;
        _iconBox.layer.cornerRadius = 10.0;
        _iconBox.userInteractionEnabled = NO;

        _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"doc.text.fill"]];
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.userInteractionEnabled = NO;
        [_iconBox addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _titleLabel.text = @"Xem đầy đủ mô tả clip";
        _titleLabel.font = [UIFont boldSystemFontOfSize:15.5];
        _titleLabel.textColor = [UIColor labelColor];
        _titleLabel.numberOfLines = 1;
        _titleLabel.userInteractionEnabled = NO;

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _subtitleLabel.text = @"Nhấn để xổ toàn bộ thông tin miêu tả";
        _subtitleLabel.font = [UIFont systemFontOfSize:12.5];
        _subtitleLabel.textColor = [UIColor secondaryLabelColor];
        _subtitleLabel.numberOfLines = 1;
        _subtitleLabel.adjustsFontSizeToFitWidth = YES;
        _subtitleLabel.minimumScaleFactor = 0.85;
        _subtitleLabel.userInteractionEnabled = NO;

        UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel]];
        textStack.translatesAutoresizingMaskIntoConstraints = NO;
        textStack.axis = UILayoutConstraintAxisVertical;
        textStack.spacing = 2.0;
        textStack.userInteractionEnabled = NO;

        _chevronView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.down.circle.fill"]];
        _chevronView.translatesAutoresizingMaskIntoConstraints = NO;
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        _chevronView.userInteractionEnabled = NO;

        [self addSubview:_iconBox];
        [self addSubview:textStack];
        [self addSubview:_chevronView];

        [NSLayoutConstraint activateConstraints:@[
            [_iconBox.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14.0],
            [_iconBox.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_iconBox.widthAnchor constraintEqualToConstant:42.0],
            [_iconBox.heightAnchor constraintEqualToConstant:42.0],

            [_iconView.centerXAnchor constraintEqualToAnchor:_iconBox.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconBox.centerYAnchor],
            [_iconView.widthAnchor constraintEqualToConstant:22.0],
            [_iconView.heightAnchor constraintEqualToConstant:22.0],

            [textStack.leadingAnchor constraintEqualToAnchor:_iconBox.trailingAnchor constant:12.0],
            [textStack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_chevronView.leadingAnchor constant:-10.0],

            [_chevronView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14.0],
            [_chevronView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_chevronView.widthAnchor constraintEqualToConstant:26.0],
            [_chevronView.heightAnchor constraintEqualToConstant:26.0],
        ]];

        BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
        [self applyPalette:ViSubDescDefaultPalette(isDark) animated:NO];

        // Dùng UITapGestureRecognizer để thắng các tap gesture của YouTube nhưng vẫn cho phép cuộn dọc bình thường
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTapGesture:)];
        tap.cancelsTouchesInView = YES;
        tap.delaysTouchesBegan = NO;
        tap.delaysTouchesEnded = NO;
        tap.delegate = self;
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (void)applyPalette:(NSDictionary<NSString *, UIColor *> *)palette animated:(BOOL)animated {
    if (!palette) return;
    _palette = palette;

    void (^applyBlock)(void) = ^{
        self.backgroundColor = palette[@"cardBg"];
        self.layer.borderColor = palette[@"border"].CGColor;
        self.iconBox.backgroundColor = palette[@"iconBg"];
        self.iconView.tintColor = palette[@"accent"];
        self.chevronView.tintColor = palette[@"accent"];
    };

    if (animated) {
        [UIView animateWithDuration:0.25 animations:applyBlock];
    } else {
        applyBlock();
    }
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (self.palette) {
        self.layer.borderColor = self.palette[@"border"].CGColor;
    }
}

- (void)setCardHighlighted:(BOOL)highlighted {
    UIColor *target = highlighted ? self.palette[@"cardHighlight"] : self.palette[@"cardBg"];
    [UIView animateWithDuration:0.12 animations:^{
        if (target) self.backgroundColor = target;
        self.transform = highlighted ? CGAffineTransformMakeScale(0.985, 0.985) : CGAffineTransformIdentity;
    }];
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    [self setCardHighlighted:YES];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesEnded:touches withEvent:event];
    [self setCardHighlighted:NO];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesCancelled:touches withEvent:event];
    [self setCardHighlighted:NO];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    (void)gestureRecognizer;
    (void)otherGestureRecognizer;
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    (void)gestureRecognizer;
    // Cho phép cuộn dọc bình thường, chỉ chặn các tap gesture bên dưới của YouTube
    if ([otherGestureRecognizer isKindOfClass:[UIPanGestureRecognizer class]]) {
        return NO;
    }
    return YES;
}

- (void)handleTapGesture:(UITapGestureRecognizer *)gesture {
    [self setCardHighlighted:NO];
    if (gesture.state == UIGestureRecognizerStateEnded && self.onTap) {
        self.onTap();
    }
}

- (void)applyCornerRadius:(CGFloat)radius {
    self.layer.cornerRadius = (radius >= 6.0) ? radius : 12.0;
}

- (void)updateStateWithExpanded:(BOOL)expanded {
    if (expanded) {
        self.titleLabel.text = @"Đang mở mô tả đầy đủ";
        self.subtitleLabel.text = @"Nhấn để thu gọn";
        self.chevronView.image = [UIImage systemImageNamed:@"chevron.up.circle.fill"];
    } else {
        self.titleLabel.text = @"Xem đầy đủ mô tả clip";
        self.subtitleLabel.text = @"Nhấn để xổ toàn bộ thông tin miêu tả";
        self.chevronView.image = [UIImage systemImageNamed:@"chevron.down.circle.fill"];
    }
}

@end

#pragma mark - Khung xổ toàn bộ nội dung mô tả (Đồng bộ màu theo clip)

@interface ViSubDescDropdownView : UIView
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIButton *btnCopy;
@property (nonatomic, strong) UIButton *collapseBtn;
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) NSLayoutConstraint *heightConstraint;
@property (nonatomic, copy) NSString *rawDescription;
@property (nonatomic, copy) void (^onCollapse)(void);
- (void)applyPalette:(NSDictionary<NSString *, UIColor *> *)palette animated:(BOOL)animated;
- (void)populateWithClipInfo:(NSDictionary<NSString *, NSString *> *)info;
@end

@implementation ViSubDescDropdownView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.clipsToBounds = YES;
        self.userInteractionEnabled = YES;

        _topBar = [[UIView alloc] init];
        _topBar.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *headerTitle = [[UILabel alloc] init];
        headerTitle.translatesAutoresizingMaskIntoConstraints = NO;
        headerTitle.text = @"Mô tả đầy đủ";
        headerTitle.font = [UIFont boldSystemFontOfSize:15.5];
        headerTitle.textColor = [UIColor labelColor];

        UIButtonConfiguration *copyCfg = [UIButtonConfiguration filledButtonConfiguration];
        copyCfg.title = @"Sao chép";
        copyCfg.image = [UIImage systemImageNamed:@"doc.on.doc"];
        copyCfg.imagePadding = 5.0;
        copyCfg.cornerStyle = UIButtonConfigurationCornerStyleFixed;
        copyCfg.background.cornerRadius = 8.0;
        copyCfg.contentInsets = NSDirectionalEdgeInsetsMake(6.0, 10.0, 6.0, 10.0);
        copyCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary *m = [incoming mutableCopy];
            m[NSFontAttributeName] = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
            return m;
        };
        _btnCopy = [UIButton buttonWithConfiguration:copyCfg primaryAction:nil];
        _btnCopy.translatesAutoresizingMaskIntoConstraints = NO;
        [_btnCopy addTarget:self action:@selector(handleCopy) forControlEvents:UIControlEventTouchUpInside];

        UIButtonConfiguration *collapseCfg = [UIButtonConfiguration filledButtonConfiguration];
        collapseCfg.title = @"Thu gọn";
        collapseCfg.image = [UIImage systemImageNamed:@"chevron.up"];
        collapseCfg.imagePadding = 5.0;
        collapseCfg.cornerStyle = UIButtonConfigurationCornerStyleFixed;
        collapseCfg.background.cornerRadius = 8.0;
        collapseCfg.contentInsets = NSDirectionalEdgeInsetsMake(6.0, 10.0, 6.0, 10.0);
        collapseCfg.baseForegroundColor = [UIColor labelColor];
        collapseCfg.baseBackgroundColor = [UIColor tertiarySystemFillColor];
        collapseCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary *m = [incoming mutableCopy];
            m[NSFontAttributeName] = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
            return m;
        };
        _collapseBtn = [UIButton buttonWithConfiguration:collapseCfg primaryAction:nil];
        _collapseBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_collapseBtn addTarget:self action:@selector(handleCollapse) forControlEvents:UIControlEventTouchUpInside];

        UIView *divider = [[UIView alloc] init];
        divider.translatesAutoresizingMaskIntoConstraints = NO;
        divider.backgroundColor = [UIColor separatorColor];

        _textView = [[UITextView alloc] init];
        _textView.translatesAutoresizingMaskIntoConstraints = NO;
        _textView.backgroundColor = [UIColor clearColor];
        _textView.editable = NO;
        _textView.selectable = YES;
        _textView.alwaysBounceVertical = YES;
        _textView.dataDetectorTypes = UIDataDetectorTypeLink;
        _textView.linkTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor colorWithRed:0.24 green:0.65 blue:1.0 alpha:1.0],
            NSUnderlineStyleAttributeName: @(NSUnderlineStyleNone),
        };
        _textView.textContainerInset = UIEdgeInsetsMake(14.0, 16.0, 42.0, 16.0);

        [_topBar addSubview:headerTitle];
        [_topBar addSubview:_btnCopy];
        [_topBar addSubview:_collapseBtn];
        [_topBar addSubview:divider];

        [self addSubview:_topBar];
        [self addSubview:_textView];

        [NSLayoutConstraint activateConstraints:@[
            [_topBar.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_topBar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_topBar.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_topBar.heightAnchor constraintEqualToConstant:52.0],

            [headerTitle.leadingAnchor constraintEqualToAnchor:_topBar.leadingAnchor constant:16.0],
            [headerTitle.centerYAnchor constraintEqualToAnchor:_topBar.centerYAnchor],

            [_collapseBtn.trailingAnchor constraintEqualToAnchor:_topBar.trailingAnchor constant:-12.0],
            [_collapseBtn.centerYAnchor constraintEqualToAnchor:_topBar.centerYAnchor],

            [_btnCopy.trailingAnchor constraintEqualToAnchor:_collapseBtn.leadingAnchor constant:-8.0],
            [_btnCopy.centerYAnchor constraintEqualToAnchor:_topBar.centerYAnchor],

            [headerTitle.trailingAnchor constraintLessThanOrEqualToAnchor:_btnCopy.leadingAnchor constant:-8.0],

            [divider.leadingAnchor constraintEqualToAnchor:_topBar.leadingAnchor],
            [divider.trailingAnchor constraintEqualToAnchor:_topBar.trailingAnchor],
            [divider.bottomAnchor constraintEqualToAnchor:_topBar.bottomAnchor],
            [divider.heightAnchor constraintEqualToConstant:(1.0 / [UIScreen mainScreen].scale)],

            [_textView.topAnchor constraintEqualToAnchor:_topBar.bottomAnchor],
            [_textView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_textView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_textView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        ]];

        BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
        [self applyPalette:ViSubDescDefaultPalette(isDark) animated:NO];
    }
    return self;
}

- (void)applyPalette:(NSDictionary<NSString *, UIColor *> *)palette animated:(BOOL)animated {
    if (!palette) return;
    void (^applyBlock)(void) = ^{
        self.backgroundColor = palette[@"dropdownBg"];
        self.topBar.backgroundColor = palette[@"topBarBg"];
        UIButtonConfiguration *cfg = [self.btnCopy.configuration copy];
        if (cfg) {
            cfg.baseForegroundColor = palette[@"accent"];
            cfg.baseBackgroundColor = palette[@"iconBg"];
            self.btnCopy.configuration = cfg;
        }
    };
    if (animated) {
        [UIView animateWithDuration:0.25 animations:applyBlock];
    } else {
        applyBlock();
    }
}

- (void)populateWithClipInfo:(NSDictionary<NSString *, NSString *> *)info {
    NSString *title = info[@"title"] ?: @"";
    NSString *author = info[@"author"] ?: @"";
    NSString *views = info[@"views"] ?: @"";
    NSString *desc = info[@"description"] ?: @"";
    self.rawDescription = desc;

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];

    if (title.length) {
        NSMutableParagraphStyle *titleStyle = [[NSMutableParagraphStyle alloc] init];
        titleStyle.lineSpacing = 3.0;
        titleStyle.paragraphSpacing = 6.0;
        [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[title stringByAppendingString:@"\n"]
                                                                     attributes:@{
            NSFontAttributeName: [UIFont boldSystemFontOfSize:17.0],
            NSForegroundColorAttributeName: [UIColor labelColor],
            NSParagraphStyleAttributeName: titleStyle,
        }]];
    }

    NSMutableArray<NSString *> *metaParts = [NSMutableArray array];
    if (author.length) [metaParts addObject:author];
    if (views.length) [metaParts addObject:views];
    if (metaParts.count) {
        NSMutableParagraphStyle *metaStyle = [[NSMutableParagraphStyle alloc] init];
        metaStyle.paragraphSpacing = 14.0;
        NSString *metaLine = [[metaParts componentsJoinedByString:@"  •  "] stringByAppendingString:@"\n"];
        [attr appendAttributedString:[[NSAttributedString alloc] initWithString:metaLine
                                                                     attributes:@{
            NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: [UIColor secondaryLabelColor],
            NSParagraphStyleAttributeName: metaStyle,
        }]];
    }

    NSMutableParagraphStyle *bodyStyle = [[NSMutableParagraphStyle alloc] init];
    bodyStyle.lineSpacing = 4.5;
    NSString *bodyText = desc.length ? desc : @"(Clip này không có nội dung miêu tả)";
    [attr appendAttributedString:[[NSAttributedString alloc] initWithString:bodyText
                                                                 attributes:@{
        NSFontAttributeName: [UIFont systemFontOfSize:15.0],
        NSForegroundColorAttributeName: desc.length ? [UIColor labelColor] : [UIColor secondaryLabelColor],
        NSParagraphStyleAttributeName: bodyStyle,
    }]];

    self.textView.attributedText = attr;
    self.textView.contentOffset = CGPointZero;
}

- (void)handleCopy {
    if (!self.rawDescription.length) return;
    [UIPasteboard generalPasteboard].string = self.rawDescription;
    UIButtonConfiguration *copiedCfg = [self.btnCopy.configuration copy];
    if (copiedCfg) {
        copiedCfg.title = @"Đã chép";
        copiedCfg.image = [UIImage systemImageNamed:@"checkmark"];
        self.btnCopy.configuration = copiedCfg;
    }
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (!s) return;
        UIButtonConfiguration *resetCfg = [s.btnCopy.configuration copy];
        if (resetCfg) {
            resetCfg.title = @"Sao chép";
            resetCfg.image = [UIImage systemImageNamed:@"doc.on.doc"];
            s.btnCopy.configuration = resetCfg;
        }
    });
}

- (void)handleCollapse {
    if (self.onCollapse) self.onCollapse();
}

@end

#pragma mark - Quét & Tìm trọn ô mô tả (Sản phẩm + Mô tả)

static BOOL ViSubDescSubtreeHasForbidden(UIView *root, NSInteger depth, NSInteger *visitBudget) {
    if (!root || root.hidden || root.alpha < 0.01 || depth > 12 || !visitBudget || *visitBudget <= 0) return NO;
    if (root.tag == kViSubDescButtonTag || root.tag == kViSubDescDropdownTag) return NO;
    (*visitBudget)--;

    NSString *norm = ViSubDescNormalizeText(ViSubDescExtractNodeText(root));
    if (norm.length) {
        NSArray<NSString *> *markers = @[
            @"lượt thích",
            @"lượt xem",
            @"đặt câu hỏi",
            @"tóm tắt video này",
            @"đề xuất nội dung có liên quan",
            @"ask about this video",
            @"summarize this video",
        ];
        for (NSString *m in markers) {
            if ([norm containsString:m]) return YES;
        }
        // Tránh nuốt thanh nút "Tóm tắt" bên dưới thẻ mô tả
        if ([norm isEqualToString:@"tóm tắt"] ||
            [norm isEqualToString:@"summarize"] ||
            (norm.length <= 14 && [norm hasPrefix:@"tóm tắt "])) {
            return YES;
        }
    }

    NSArray<UIView *> *subviews = root.subviews;
    if (!subviews.count) return NO;
    for (UIView *sub in [subviews copy]) {
        if (*visitBudget <= 0) break;
        if (ViSubDescSubtreeHasForbidden(sub, depth + 1, visitBudget)) return YES;
    }
    return NO;
}

static BOOL ViSubDescIsShoppingText(NSString *normText) {
    if (!normText.length) return NO;
    return ([normText containsString:@"sản phẩm do"] ||
            [normText containsString:@"kiếm phí hoa hồng"] ||
            [normText containsString:@"creator earns commission"] ||
            [normText containsString:@"products by"]);
}

static BOOL ViSubDescIsDescText(NSString *normText,
                                NSString *descPrefix1,
                                NSString *descPrefix2) {
    if (!normText.length) return NO;
    if (descPrefix1.length >= 12 && [normText containsString:descPrefix1]) return YES;
    if (descPrefix2.length >= 12 && [normText containsString:descPrefix2]) return YES;
    if (normText.length >= 20 &&
        ([normText containsString:@"...thêm"] ||
         [normText containsString:@"…thêm"] ||
         [normText containsString:@"...more"] ||
         [normText containsString:@"…more"])) {
        return YES;
    }
    return NO;
}

static void ViSubDescCollectLeafGroups(UIView *root,
                                       UIView *headerView,
                                       NSString *descPrefix1,
                                       NSString *descPrefix2,
                                       NSMutableArray<UIView *> *shoppingLeaves,
                                       NSMutableArray<UIView *> *descLeaves,
                                       NSInteger depth,
                                       NSInteger *visitBudget) {
    if (!root || root == headerView || root.hidden || root.alpha < 0.01 || depth > 14 || !visitBudget || *visitBudget <= 0) return;
    if (root.tag == kViSubDescButtonTag || root.tag == kViSubDescDropdownTag) return;
    (*visitBudget)--;

    NSString *norm = ViSubDescNormalizeText(ViSubDescExtractNodeText(root));
    if (ViSubDescIsShoppingText(norm)) {
        [shoppingLeaves addObject:root];
    }
    if (ViSubDescIsDescText(norm, descPrefix1, descPrefix2)) {
        [descLeaves addObject:root];
    }

    NSArray<UIView *> *subviews = root.subviews;
    if (!subviews.count) return;
    for (UIView *sub in [subviews copy]) {
        if (*visitBudget <= 0) break;
        ViSubDescCollectLeafGroups(sub, headerView, descPrefix1, descPrefix2, shoppingLeaves, descLeaves, depth + 1, visitBudget);
    }
}

static BOOL ViSubDescHasVisibleBackground(UIView *v) {
    if (!v || !v.backgroundColor) return NO;
    CGFloat alpha = 0.0;
    if ([v.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&alpha]) {
        return alpha > 0.08;
    }
    return NO;
}

static UIView *ViSubDescFindHighestCard(UIView *leaf, YTEngagementPanelView *panel) {
    CGFloat panelW = panel.bounds.size.width;
    CGFloat panelH = panel.bounds.size.height;
    if (panelW < 100.0 || panelH < 100.0) return nil;

    UIView *highestValid = nil;
    UIView *cur = leaf;
    while (cur && cur != panel) {
        if ([cur isKindOfClass:[UIScrollView class]]) break;
        if (cur == panel.headerView) return nil;

        CGFloat w = cur.bounds.size.width;
        CGFloat h = cur.bounds.size.height;
        if (h > panelH * 0.85) break;
        NSInteger fbBudget = 180;
        if (ViSubDescSubtreeHasForbidden(cur, 0, &fbBudget)) break;

        if (w >= panelW * 0.65 && h >= 44.0) {
            highestValid = cur;
        }
        cur = cur.superview;
    }
    return highestValid;
}

static UIView *ViSubDescTightenToRoundedCard(UIView *container, CGFloat panelW) {
    if (!container || container.bounds.size.width < panelW * 0.96) return container;

    CGFloat targetH = container.bounds.size.height;
    UIView *cur = container;
    for (int step = 0; step < 3; step++) {
        UIView *better = nil;
        for (UIView *sub in cur.subviews) {
            if (sub.hidden || sub.alpha < 0.01) continue;
            if (sub.tag == kViSubDescButtonTag || sub.tag == kViSubDescDropdownTag) continue;
            CGFloat sw = sub.bounds.size.width;
            CGFloat sh = sub.bounds.size.height;
            if (sw >= panelW * 0.80 && sw < panelW * 0.985 && sh >= targetH - 28.0) {
                if (sub.layer.cornerRadius >= 4.0 || ViSubDescHasVisibleBackground(sub)) {
                    return sub;
                }
                better = sub;
            }
        }
        if (!better) break;
        cur = better;
    }
    return cur;
}

static UIScrollView *ViSubDescEnclosingScrollView(UIView *view) {
    UIView *cur = view.superview;
    while (cur) {
        if ([cur isKindOfClass:[UIScrollView class]]) return (UIScrollView *)cur;
        cur = cur.superview;
    }
    return nil;
}

static UIView *ViSubDescFindCommonValidAncestor(UIView *a, UIView *b, YTEngagementPanelView *panel) {
    if (!a || !b) return nil;
    NSMutableSet<UIView *> *ancestorsA = [NSMutableSet set];
    UIView *cur = a;
    while (cur && cur != panel) {
        if ([cur isKindOfClass:[UIScrollView class]]) break;
        [ancestorsA addObject:cur];
        cur = cur.superview;
    }
    cur = b;
    while (cur && cur != panel) {
        if ([cur isKindOfClass:[UIScrollView class]]) break;
        if ([ancestorsA containsObject:cur]) {
            NSInteger fbBudget = 180;
            if (cur.bounds.size.height <= panel.bounds.size.height * 0.85 &&
                !ViSubDescSubtreeHasForbidden(cur, 0, &fbBudget)) {
                return cur;
            }
            return nil;
        }
        cur = cur.superview;
    }
    return nil;
}

static NSDictionary *ViSubDescLocateTargetPlacement(YTEngagementPanelView *panel,
                                                    NSDictionary<NSString *, NSString *> *clipInfo) {
    NSString *normDesc = ViSubDescNormalizeText(clipInfo[@"description"] ?: @"");
    NSString *prefix1 = (normDesc.length >= 28) ? [normDesc substringToIndex:28] : normDesc;

    NSString *rawDesc = clipInfo[@"description"] ?: @"";
    NSArray<NSString *> *lines = [rawDesc componentsSeparatedByString:@"\n"];
    NSString *prefix2 = @"";
    for (NSString *line in lines) {
        NSString *nl = ViSubDescNormalizeText(line);
        if (nl.length >= 16 && ![nl isEqualToString:prefix1]) {
            prefix2 = (nl.length >= 28) ? [nl substringToIndex:28] : nl;
            break;
        }
    }

    NSMutableArray<UIView *> *shoppingLeaves = [NSMutableArray array];
    NSMutableArray<UIView *> *descLeaves = [NSMutableArray array];
    NSInteger collectBudget = 360;
    ViSubDescCollectLeafGroups(panel, panel.headerView, prefix1, prefix2, shoppingLeaves, descLeaves, 0, &collectBudget);

    UIView *bestShopCard = nil;
    CGFloat bestShopArea = 0.0;
    for (UIView *leaf in shoppingLeaves) {
        UIView *c = ViSubDescFindHighestCard(leaf, panel);
        if (!c) continue;
        CGFloat area = c.bounds.size.width * c.bounds.size.height;
        if (!bestShopCard || area > bestShopArea) {
            bestShopCard = c;
            bestShopArea = area;
        }
    }

    UIView *bestDescCard = nil;
    CGFloat bestDescArea = 0.0;
    for (UIView *leaf in descLeaves) {
        UIView *c = ViSubDescFindHighestCard(leaf, panel);
        if (!c) continue;
        CGFloat area = c.bounds.size.width * c.bounds.size.height;
        if (!bestDescCard || area > bestDescArea) {
            bestDescCard = c;
            bestDescArea = area;
        }
    }

    CGFloat panelW = panel.bounds.size.width;
    CGFloat panelH = panel.bounds.size.height;

    if (bestShopCard && bestDescCard) {
        UIView *tightShop = ViSubDescTightenToRoundedCard(bestShopCard, panelW);
        UIView *tightDesc = ViSubDescTightenToRoundedCard(bestDescCard, panelW);

        // Trường hợp 1: Cả 2 cùng nằm trong 1 thẻ cha lớn
        UIView *common = ViSubDescFindCommonValidAncestor(tightShop, tightDesc, panel);
        if (common) {
            UIView *tightCommon = ViSubDescTightenToRoundedCard(common, panelW);
            return @{ @"host": tightCommon, @"isUnion": @NO };
        }

        // Trường hợp 2: YouTube tách thành 2 cell riêng trong cùng UIScrollView -> gộp khít khung union đè trọn cả 2
        UIScrollView *svA = ViSubDescEnclosingScrollView(tightShop);
        UIScrollView *svB = ViSubDescEnclosingScrollView(tightDesc);
        if (svA && svA == svB) {
            CGRect rA = [tightShop.superview convertRect:tightShop.frame toView:svA];
            CGRect rB = [tightDesc.superview convertRect:tightDesc.frame toView:svA];
            CGRect unionRect = CGRectUnion(rA, rB);
            if (unionRect.size.height >= 48.0 && unionRect.size.height <= panelH * 0.85) {
                return @{
                    @"host": svA,
                    @"isUnion": @YES,
                    @"frame": [NSValue valueWithCGRect:unionRect],
                };
            }
        }
    }

    UIView *single = bestDescCard ?: bestShopCard;
    if (!single) return nil;
    UIView *tightSingle = ViSubDescTightenToRoundedCard(single, panelW);
    return @{ @"host": tightSingle, @"isUnion": @NO };
}

static void ViSubDescCleanupStaleButtons(UIView *root, UIView *activeHost) {
    if (!root) return;
    for (UIView *sub in [root.subviews copy]) {
        if (sub.tag == kViSubDescButtonTag) {
            if (root != activeHost) {
                [sub removeFromSuperview];
            }
            continue;
        }
        if (sub.tag == kViSubDescDropdownTag) continue;
        ViSubDescCleanupStaleButtons(sub, activeHost);
    }
}

static const void *kViSubDescHiddenCardsKey = &kViSubDescHiddenCardsKey;

static NSHashTable<UIView *> *ViSubDescHiddenCardsTable(YTEngagementPanelView *panel) {
    NSHashTable<UIView *> *table = objc_getAssociatedObject(panel, kViSubDescHiddenCardsKey);
    if (!table) {
        table = [NSHashTable weakObjectsHashTable];
        objc_setAssociatedObject(panel, kViSubDescHiddenCardsKey, table, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return table;
}

static void ViSubDescRestoreHiddenCards(YTEngagementPanelView *panel) {
    NSHashTable<UIView *> *table = objc_getAssociatedObject(panel, kViSubDescHiddenCardsKey);
    if (!table) return;
    for (UIView *v in [table allObjects]) {
        v.hidden = NO;
        v.alpha = 1.0;
    }
    [table removeAllObjects];
}

// Tìm đúng khung thẻ mô tả gốc lớn nhất phía sau (không chạm tới 3 ô thống kê, "Đặt câu hỏi", "Bản chép lời"...)
static UIView *ViSubDescFindOriginalOuterCard(UIView *hostView,
                                              YTEngagementPanelView *panel,
                                              UIScrollView *sv) {
    UIView *best = hostView;
    UIView *cur = hostView;
    while (cur && cur != panel && cur != sv) {
        if ([cur isKindOfClass:[UICollectionViewCell class]]) break;
        if ([NSStringFromClass([cur class]) containsString:@"ContentView"]) break;
        if (cur.bounds.size.height > panel.bounds.size.height * 0.45) break;
        NSInteger fbBudget = 160;
        if (cur != hostView && ViSubDescSubtreeHasForbidden(cur, 0, &fbBudget)) break;

        if (cur.bounds.size.width >= panel.bounds.size.width * 0.72 &&
            cur.bounds.size.height >= 44.0) {
            best = cur;
        }
        cur = cur.superview;
    }
    return best;
}

static void ViSubDescHideOriginalCard(UIView *cardToHide,
                                      YTEngagementPanelView *panel,
                                      UIView *btnView) {
    if (!cardToHide || cardToHide == panel || [cardToHide isKindOfClass:[UIScrollView class]]) return;
    // Không bao giờ ẩn nhầm nếu nút đang nằm bên trong view đó
    if (btnView && [btnView isDescendantOfView:cardToHide]) return;

    NSHashTable<UIView *> *table = ViSubDescHiddenCardsTable(panel);
    [table addObject:cardToHide];
    cardToHide.alpha = 0.0;
    cardToHide.hidden = YES;
}
#pragma mark - Clip Audio Volume Hooks (0% - 100% khi bật ViSub dubbing)

%hook AVSampleBufferAudioRenderer

- (instancetype)init {
    self = %orig;
    if (self) {
        ViSubRegisterAudioTarget(self, 1.0f);
        float scale = gViSubClipVolumeScale;
        if (scale < 0.999f) {
            ViSubApplyClipVolumeToTarget(self, scale);
        }
    }
    return self;
}

- (void)setVolume:(float)volume {
    if (!isfinite(volume)) volume = 1.0f;
    if (gViSubInternalVolumeSet) {
        %orig(volume);
        return;
    }
    ViSubRegisterAudioTarget(self, volume);
    float actual = volume * gViSubClipVolumeScale;
    %orig(actual);
}

- (void)enqueueSampleBuffer:(CMSampleBufferRef)sampleBuffer {
    float scale = gViSubClipVolumeScale;
    if (scale >= 0.999f) {
        %orig;
        return;
    }
    if (!objc_getAssociatedObject(self, kViSubRegisteredAudioKey)) {
        __weak AVSampleBufferAudioRenderer *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong AVSampleBufferAudioRenderer *s = weakSelf;
            if (!s) return;
            float curVol = 1.0f;
            @try { curVol = s.volume; } @catch (NSException *e) {}
            ViSubRegisterAudioTarget(s, curVol);
            float curScale = gViSubClipVolumeScale;
            if (curScale < 0.999f) {
                ViSubApplyClipVolumeToTarget(s, curScale);
            }
        });
    }
    %orig;
}

%end

%hook AVPlayer

- (instancetype)init {
    self = %orig;
    if (self) {
        ViSubRegisterAudioTarget(self, 1.0f);
        float scale = gViSubClipVolumeScale;
        if (scale < 0.999f) {
            ViSubApplyClipVolumeToTarget(self, scale);
        }
    }
    return self;
}

- (instancetype)initWithPlayerItem:(AVPlayerItem *)item {
    self = %orig;
    if (self) {
        ViSubRegisterAudioTarget(self, 1.0f);
        float scale = gViSubClipVolumeScale;
        if (scale < 0.999f) {
            ViSubApplyClipVolumeToTarget(self, scale);
        }
    }
    return self;
}

- (void)replaceCurrentItemWithPlayerItem:(AVPlayerItem *)item {
    %orig;
    if (!objc_getAssociatedObject(self, kViSubRegisteredAudioKey)) {
        float curVol = 1.0f;
        @try { curVol = self.volume; } @catch (NSException *e) {}
        ViSubRegisterAudioTarget(self, curVol);
    }
    float scale = gViSubClipVolumeScale;
    if (scale < 0.999f) {
        ViSubApplyClipVolumeToTarget(self, scale);
    }
}

- (void)setVolume:(float)volume {
    if (gViSubInternalVolumeSet) {
        %orig(volume);
        return;
    }
    ViSubRegisterAudioTarget(self, volume);
    float actual = volume * gViSubClipVolumeScale;
    %orig(actual);
}

%end

#pragma mark - YouTube Hooks

%hook YTPlayerView

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    ViSubOverlayView *viSub = gActiveViSubOverlay;
    if (viSub && viSub.superview == self && !viSub.hidden && viSub.alpha > 0.01) {
        CGPoint subPoint = [viSub convertPoint:point fromView:self];
        UIView *hit = [viSub hitTest:subPoint withEvent:event];
        if (hit) return hit;
    }
    return %orig;
}

- (void)willMoveToWindow:(UIWindow *)newWindow {
    %orig;
    if (!newWindow) {
        ViSubOverlayView *viSub = gActiveViSubOverlay;
        if (viSub && viSub.superview == self) {
            __weak YTPlayerView *weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                __strong YTPlayerView *strongSelf = weakSelf;
                [[ViSubManager shared] onMiniplayerClosedIfPlayerView:strongSelf];
            });
        }
    }
}

%end

// Khôi phục phần tên tác giả + tiêu đề Shorts ngay từ khung hình đầu tiên
static void ViSubUpdateShortsHeaderTransform(YTReelWatchHeaderView *header) {
    if (!header || !header.window || !header.superview || header.bounds.size.height <= 0) return;

    CGRect rawFrame = CGRectMake(
        header.center.x - header.bounds.size.width * 0.5,
        header.center.y - header.bounds.size.height * 0.5,
        header.bounds.size.width,
        header.bounds.size.height
    );
    CGRect inWin = [header.superview convertRect:rawFrame toView:header.window];
    CGFloat safeLimitY = header.window.bounds.size.height - header.window.safeAreaInsets.bottom - 58.0;
    CGFloat overflow = CGRectGetMaxY(inWin) - safeLimitY;

    CGFloat targetTy = (overflow > 2.0) ? -MIN(96.0, overflow) : 0.0;
    if (fabs(header.transform.ty - targetTy) > 0.5) {
        header.transform = (targetTy == 0.0)
            ? CGAffineTransformIdentity
            : CGAffineTransformMakeTranslation(0, targetTy);
    }
}

%hook YTReelWatchHeaderView

- (void)layoutSubviews {
    %orig;
    if ([objc_getAssociatedObject(self, kViSubShortsGuardKey) boolValue]) return;
    objc_setAssociatedObject(self, kViSubShortsGuardKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
        ViSubUpdateShortsHeaderTransform(self);
    } @finally {
        objc_setAssociatedObject(self, kViSubShortsGuardKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        __weak YTReelWatchHeaderView *weakHeader = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViSubUpdateShortsHeaderTransform(weakHeader);
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ViSubUpdateShortsHeaderTransform(weakHeader);
        });
    }
}

%end

// Ẩn thông báo "Rất tiếc vì YouTube đã thoát đột ngột vào lần trước" (không return nil từ init để tránh crash caller)
%hook YTHUDMessageView

- (id)initWithMessage:(id)message dismissHandler:(id)handler {
    self = %orig;
    if (!self) return nil;
    @try {
        NSString *text = @"";
        if ([message respondsToSelector:@selector(valueForKey:)]) {
            id t = nil;
            @try { t = [message valueForKey:@"text"]; } @catch (NSException *e) {}
            text = [NSString stringWithFormat:@"%@ %@", t ?: @"", [message description] ?: @""].lowercaseString;
        }
        if ([text containsString:@"đột ngột"] || [text containsString:@"unexpectedly"] || [text containsString:@"crashed"]) {
            UIView *hudView = (UIView *)self;
            hudView.hidden = YES;
            hudView.alpha = 0.0;
            hudView.userInteractionEnabled = NO;
        }
    } @catch (NSException *e) {}
    return self;
}

%end

%hook YTPlayerViewController

- (void)loadWithPlayerTransition:(id)arg1 playbackConfig:(id)arg2 {
    %orig;
    if (!ViSubIsConfirmedWatchPlayer(self)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[ViSubManager shared] attachToPlayerVC:self];
    });
}

- (void)singleVideo:(YTSingleVideoController *)video currentVideoTimeDidChange:(YTSingleVideoTime *)time {
    %orig;
    if (!ViSubIsConfirmedWatchPlayer(self)) return;

    NSTimeInterval t = time ? time.time : 0.0;
    NSTimeInterval nowWall = CACurrentMediaTime();
    NSNumber *lastWallNum = objc_getAssociatedObject(self, kViSubLastTickWallKey);
    NSNumber *lastTimeNum = objc_getAssociatedObject(self, kViSubLastTickVideoTimeKey);
    if (lastWallNum && lastTimeNum && (nowWall - lastWallNum.doubleValue) < 0.08 && fabs(t - lastTimeNum.doubleValue) < 1.0) {
        return;
    }
    objc_setAssociatedObject(self, kViSubLastTickWallKey, @(nowWall), OBJC_ASSOCIATION_RETAIN);
    objc_setAssociatedObject(self, kViSubLastTickVideoTimeKey, @(t), OBJC_ASSOCIATION_RETAIN);

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (!s) return;
        ViSubManager *mgr = [ViSubManager shared];
        NSString *vid = s.contentVideoID;
        if (mgr.activePlayerVC != s || (vid.length && ![vid isEqualToString:mgr.currentVideoID])) {
            [mgr attachToPlayerVC:s];
        }
        [mgr onVideoTimeChanged:t];
    });
}

- (void)potentiallyMutatedSingleVideo:(YTSingleVideoController *)video currentVideoTimeDidChange:(YTSingleVideoTime *)time {
    %orig;
    if (!ViSubIsConfirmedWatchPlayer(self)) return;

    NSTimeInterval t = time ? time.time : 0.0;
    NSTimeInterval nowWall = CACurrentMediaTime();
    NSNumber *lastWallNum = objc_getAssociatedObject(self, kViSubLastTickWallKey);
    NSNumber *lastTimeNum = objc_getAssociatedObject(self, kViSubLastTickVideoTimeKey);
    if (lastWallNum && lastTimeNum && (nowWall - lastWallNum.doubleValue) < 0.08 && fabs(t - lastTimeNum.doubleValue) < 1.0) {
        return;
    }
    objc_setAssociatedObject(self, kViSubLastTickWallKey, @(nowWall), OBJC_ASSOCIATION_RETAIN);
    objc_setAssociatedObject(self, kViSubLastTickVideoTimeKey, @(t), OBJC_ASSOCIATION_RETAIN);

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (!s) return;
        ViSubManager *mgr = [ViSubManager shared];
        NSString *vid = s.contentVideoID;
        if (mgr.activePlayerVC != s || (vid.length && ![vid isEqualToString:mgr.currentVideoID])) {
            [mgr attachToPlayerVC:s];
        }
        [mgr onVideoTimeChanged:t];
    });
}

- (void)pause {
    %orig;
    NSNumber *isWatch = objc_getAssociatedObject(self, kViSubIsWatchKey);
    if (!isWatch || !isWatch.boolValue) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViSubManager *mgr = [ViSubManager shared];
        if (mgr.activePlayerVC == self) {
            mgr.isVideoPaused = YES;
            mgr.playingAdvanceCount = 0;
            if (mgr.isSpeaking) {
                mgr.lastSpokenCueIdx = -1;
                mgr.needsResyncAfterSkip = YES;
            }
            [mgr stopDubbing];
        }
    });
}

- (void)play {
    %orig;
    NSNumber *isWatch = objc_getAssociatedObject(self, kViSubIsWatchKey);
    if (!isWatch || !isWatch.boolValue) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViSubManager *mgr = [ViSubManager shared];
        if (mgr.activePlayerVC == self) {
            // Không tự bật lồng tiếng khi bấm Play; chỉ cập nhật trạng thái không còn tạm dừng
            mgr.isVideoPaused = NO;
        }
    });
}

%end

%hook YTMainAppVideoPlayerOverlayViewController

- (void)didPressPause:(id)arg1 {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViSubManager *mgr = [ViSubManager shared];
        mgr.isVideoPaused = YES;
        mgr.playingAdvanceCount = 0;
        if (mgr.isSpeaking) {
            mgr.lastSpokenCueIdx = -1;
            mgr.needsResyncAfterSkip = YES;
        }
        [mgr stopDubbing];
    });
}

- (void)didPressPlay:(id)arg1 {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        // Vô hiệu hóa tính năng tự bật lồng tiếng khi bấm vào nút Play
        [ViSubManager shared].isVideoPaused = NO;
    });
}

%end

%hook YTMainAppControlsOverlayView

- (void)setOverlayVisible:(BOOL)visible {
    %orig;
    if (!gActiveViSubOverlay || !gActiveViSubOverlay.window) return;
    [[NSNotificationCenter defaultCenter] postNotificationName:kViSubControlsNotification object:@(visible)];
}

%end

%hook YTCaptionViewController

- (void)viewDidLayoutSubviews {
    %orig;
    BOOL subOn = ViSubBool(kPrefSubEnabled);
    BOOL dubOn = ViSubBool(kPrefDubEnabled);
    if (!subOn && !dubOn) return;
    YTPlayerViewController *activeVC = [ViSubManager shared].activePlayerVC;
    if (!activeVC || !activeVC.isViewLoaded || !activeVC.view.window) return;
    UIView *cv = [self respondsToSelector:@selector(captionView)] ? [self captionView] : self.view;
    if (!cv || !cv.window || ![cv isDescendantOfView:activeVC.view]) return;

    // Ẩn ngay phụ đề gốc của YouTube nếu được bật (tránh nhấp nháy hoặc bị YouTube đặt lại alpha = 1.0)
    if (ViSubBool(kPrefHideNative)) {
        if (fabs(cv.alpha - 0.001) > 0.002) {
            cv.alpha = 0.001;
        }
    }

    if ([objc_getAssociatedObject(self, kViSubCaptionPollPendingKey) boolValue]) return;
    objc_setAssociatedObject(self, kViSubCaptionPollPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    __weak typeof(self) weakSelf = self;
    __weak UIView *weakCV = cv;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (s) {
            objc_setAssociatedObject(s, kViSubCaptionPollPendingKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        __strong UIView *strongCV = weakCV;
        if (!strongCV || !strongCV.window) return;
        [[ViSubManager shared] handleLiveCaptionView:strongCV];
    });
}

%end

#pragma mark - Hook YTEngagementPanelView (Nút bấm tự đổi màu theo từng clip)

static const void *kViSubDescDropdownTopConstraintKey = &kViSubDescDropdownTopConstraintKey;
static const void *kViSubDescLastToggleTimeKey = &kViSubDescLastToggleTimeKey;

static CGFloat ViSubDescHeaderBottomY(YTEngagementPanelView *panel) {
    UIView *hdr = panel.headerView;
    if (hdr && [hdr isDescendantOfView:panel] && hdr.superview) {
        CGRect hdrInPanel = [hdr.superview convertRect:hdr.frame toView:panel];
        CGFloat y = CGRectGetMaxY(hdrInPanel);
        if (y >= 30.0 && y <= panel.bounds.size.height - 120.0) {
            return y;
        }
    }
    return 56.0;
}

%hook YTEngagementPanelView

// Ưu tiên nhận cảm ứng trực tiếp cho nút mô tả & khung xổ xuống (không để YouTube nuốt cảm ứng)
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.hidden && self.alpha > 0.01 && [self visub_desc_isDescriptionPanel]) {
        // 1) Khi khung mô tả đầy đủ đang mở -> ưu tiên dropdown
        UIView *dropView = [self viewWithTag:kViSubDescDropdownTag];
        if ([dropView isKindOfClass:[ViSubDescDropdownView class]] && !dropView.hidden && dropView.alpha > 0.05) {
            CGPoint ptDrop = [self convertPoint:point toView:dropView];
            if (CGRectContainsPoint(dropView.bounds, ptDrop)) {
                UIView *hitDrop = [dropView hitTest:ptDrop withEvent:event];
                return hitDrop ?: dropView;
            }
        }

        // 2) Khi chạm vào vùng nút mô tả (bên dưới thanh tiêu đề "Nội dung mô tả") -> trả thẳng về nút
        UIView *btnView = [self viewWithTag:kViSubDescButtonTag];
        if ([btnView isKindOfClass:[ViSubDescButtonCard class]] && btnView.window && !btnView.hidden && btnView.alpha > 0.05) {
            CGFloat minTouchY = ViSubDescHeaderBottomY(self);
            if (point.y >= minTouchY && point.y <= self.bounds.size.height) {
                CGPoint ptBtn = [self convertPoint:point toView:btnView];
                if (CGRectContainsPoint(btnView.bounds, ptBtn)) {
                    return btnView;
                }
            }
        }
    }
    return %orig;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    %orig;
    if (previousTraitCollection &&
        previousTraitCollection.userInterfaceStyle != self.traitCollection.userInterfaceStyle &&
        [self visub_desc_isDescriptionPanel]) {
        objc_setAssociatedObject(self, kViSubDescSampledColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, kViSubDescCurrentPaletteKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self visub_desc_scheduleScan];
    }
}

- (void)didMoveToWindow {
    %orig;
    if (![self visub_desc_isDescriptionPanel]) return;

    if (self.window) {
        objc_setAssociatedObject(self, kViSubDescScanAttemptsKey, @(0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self visub_desc_startScanTimer];
        [self visub_desc_scheduleScan];
    } else {
        [self visub_desc_stopScanTimer];
        [self visub_desc_hideDropdownAnimated:NO];
        ViSubDescRestoreHiddenCards(self);
    }
}

- (void)layoutSubviews {
    %orig;
    if (![self visub_desc_isDescriptionPanel]) return;

    CGFloat curW = self.bounds.size.width;
    NSNumber *lastWNum = objc_getAssociatedObject(self, kViSubDescLastWidthKey);
    BOOL widthChanged = (!lastWNum || fabs(lastWNum.doubleValue - curW) > 2.0);
    if (widthChanged) {
        objc_setAssociatedObject(self, kViSubDescLastWidthKey, @(curW), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, kViSubDescScanAttemptsKey, @(0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    NSInteger attempts = [objc_getAssociatedObject(self, kViSubDescScanAttemptsKey) integerValue];
    UIView *existingBtn = [self viewWithTag:kViSubDescButtonTag];
    NSDictionary *cachedPalette = objc_getAssociatedObject(self, kViSubDescCurrentPaletteKey);
    if (widthChanged || (!existingBtn && attempts < 8) || (existingBtn && !cachedPalette && attempts < 8)) {
        [self visub_desc_scheduleScan];
    }

    // Cập nhật vị trí & chiều cao khung dropdown nếu xoay màn hình hoặc kéo panel
    ViSubDescDropdownView *dropdown = (ViSubDescDropdownView *)[self viewWithTag:kViSubDescDropdownTag];
    BOOL isOpen = [objc_getAssociatedObject(self, kViSubDescDropdownOpenKey) boolValue];
    if ([dropdown isKindOfClass:[ViSubDescDropdownView class]] && isOpen && dropdown.heightConstraint) {
        CGFloat topY = ViSubDescHeaderBottomY(self);
        NSLayoutConstraint *topConstraint = objc_getAssociatedObject(self, kViSubDescDropdownTopConstraintKey);
        if (topConstraint && fabs(topConstraint.constant - topY) > 0.5) {
            topConstraint.constant = topY;
        }
        CGFloat targetDropH = MAX(180.0, self.bounds.size.height - topY);
        if (fabs(dropdown.heightConstraint.constant - targetDropH) > 0.5) {
            dropdown.heightConstraint.constant = targetDropH;
        }
    }
}

%new
- (BOOL)visub_desc_isDescriptionPanel {
    NSString *pid = ViSubDescSafeString(self.panelIdentifier, @"identifierString");
    if (!pid.length) return NO;
    NSString *low = [pid lowercaseString];
    if ([low isEqualToString:@"video-description-ep-identifier"]) return YES;
    if ([low containsString:@"description"] && ![low containsString:@"comment"] && ![low containsString:@"transcript"]) {
        return YES;
    }
    return NO;
}

%new
- (void)visub_desc_startScanTimer {
    [self visub_desc_stopScanTimer];
    __weak typeof(self) weakSelf = self;
    NSTimer *timer = [NSTimer scheduledTimerWithTimeInterval:0.90 repeats:YES block:^(NSTimer * _Nonnull t) {
        __strong typeof(weakSelf) s = weakSelf;
        if (!s || !s.window || ![s visub_desc_isDescriptionPanel]) {
            [t invalidate];
            return;
        }
        NSInteger attempts = [objc_getAssociatedObject(s, kViSubDescScanAttemptsKey) integerValue];
        UIView *existingBtn = [s viewWithTag:kViSubDescButtonTag];
        NSDictionary *cachedPalette = objc_getAssociatedObject(s, kViSubDescCurrentPaletteKey);
        if ((existingBtn && existingBtn.window == s.window && cachedPalette) || attempts >= 8) {
            [t invalidate];
            objc_setAssociatedObject(s, kViSubDescScanTimerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        [s visub_desc_scanAndReplaceCard];
    }];
    objc_setAssociatedObject(self, kViSubDescScanTimerKey, timer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%new
- (void)visub_desc_stopScanTimer {
    NSTimer *timer = objc_getAssociatedObject(self, kViSubDescScanTimerKey);
    if (timer) {
        [timer invalidate];
        objc_setAssociatedObject(self, kViSubDescScanTimerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%new
- (void)visub_desc_scheduleScan {
    if ([objc_getAssociatedObject(self, kViSubDescScanPendingKey) boolValue]) return;
    objc_setAssociatedObject(self, kViSubDescScanPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) s = weakSelf;
        if (!s) return;
        objc_setAssociatedObject(s, kViSubDescScanPendingKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [s visub_desc_scanAndReplaceCard];
    });
}

%new
- (void)visub_desc_scanAndReplaceCard {
    @autoreleasepool {
    if (!self.window || ![self visub_desc_isDescriptionPanel]) return;

    NSDictionary<NSString *, NSString *> *info = ViSubDescFetchClipInfo(self);
    NSString *vid = info[@"videoID"] ?: @"";
    NSString *prevVid = objc_getAssociatedObject(self, kViSubDescLastVideoIDKey);
    BOOL videoChanged = (prevVid.length && vid.length && ![prevVid isEqualToString:vid]);
    if (videoChanged) {
        [self visub_desc_hideDropdownAnimated:NO];
        ViSubDescRestoreHiddenCards(self);
        // Đổi sang clip mới -> reset màu và bộ đếm để quét đúng clip mới
        objc_setAssociatedObject(self, kViSubDescSampledColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, kViSubDescCurrentPaletteKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, kViSubDescScanAttemptsKey, @(0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self visub_desc_startScanTimer];
    }
    if (vid.length) {
        objc_setAssociatedObject(self, kViSubDescLastVideoIDKey, vid, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }

    // Nếu nút bấm & màu đã ổn định cho video hiện tại, bỏ qua quét nặng lặp lại
    UIView *existingBtn = [self viewWithTag:kViSubDescButtonTag];
    NSDictionary<NSString *, UIColor *> *cachedPalette = objc_getAssociatedObject(self, kViSubDescCurrentPaletteKey);
    if (!videoChanged && [existingBtn isKindOfClass:[ViSubDescButtonCard class]] && existingBtn.window == self.window && cachedPalette) {
        [self visub_desc_stopScanTimer];
        return;
    }

    NSInteger attempts = [objc_getAssociatedObject(self, kViSubDescScanAttemptsKey) integerValue];
    if (attempts >= 8) {
        [self visub_desc_stopScanTimer];
        return;
    }
    objc_setAssociatedObject(self, kViSubDescScanAttemptsKey, @(attempts + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    NSDictionary *placement = ViSubDescLocateTargetPlacement(self, info);
    UIView *hostView = nil;
    BOOL isUnion = NO;
    UIView *savedHiddenCard = nil;

    if (placement) {
        hostView = placement[@"host"];
        isUnion = [placement[@"isUnion"] boolValue];
    } else {
        // Khi thẻ gốc đã được ẩn ở lần quét trước, dùng lại đúng thẻ đó để giữ vị trí nút
        NSHashTable<UIView *> *table = objc_getAssociatedObject(self, kViSubDescHiddenCardsKey);
        for (UIView *v in [table allObjects]) {
            if (v.window == self.window && [v isDescendantOfView:self] && v.superview && v.bounds.size.height >= 44.0) {
                savedHiddenCard = v;
                hostView = v;
                isUnion = NO;
                break;
            }
        }
    }
    if (!hostView) return;

    UIScrollView *sv = isUnion ? (UIScrollView *)hostView : ViSubDescEnclosingScrollView(hostView);
    BOOL useFrameLayout = (sv != nil);
    UIView *activeHost = useFrameLayout ? sv : hostView;

    ViSubDescCleanupStaleButtons(self, activeHost);

    // Đảm bảo activeHost và toàn bộ view cha tới panel đều cho phép nhận cảm ứng
    UIView *cur = activeHost;
    while (cur && cur != self) {
        cur.userInteractionEnabled = YES;
        cur = cur.superview;
    }

    NSDictionary *statsBounds = ViSubDescMeasureStatsBounds(self);
    CGFloat statsLeftInPanel = [statsBounds[@"leftX"] doubleValue];
    CGFloat statsRightInPanel = [statsBounds[@"rightX"] doubleValue];
    CGFloat statsH = [statsBounds[@"height"] doubleValue];
    CGFloat statsCornerRadius = [statsBounds[@"cornerRadius"] doubleValue];
    CGFloat statsBottomInPanel = [statsBounds[@"bottomY"] doubleValue];

    BOOL isOpen = [objc_getAssociatedObject(self, kViSubDescDropdownOpenKey) boolValue];
    ViSubDescButtonCard *btn = (ViSubDescButtonCard *)[activeHost viewWithTag:kViSubDescButtonTag];

    if (btn && (![btn isKindOfClass:[ViSubDescButtonCard class]] || btn.translatesAutoresizingMaskIntoConstraints != useFrameLayout)) {
        [btn removeFromSuperview];
        btn = nil;
    }

    BOOL btnAlreadyExists = (btn != nil);

    // Tự động lấy màu đồng bộ theo 3 ô thống kê của từng clip
    UIColor *sampledColor = ViSubDescSampleClipAmbientColor(self, hostView, btnAlreadyExists);
    BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    NSDictionary<NSString *, UIColor *> *palette = objc_getAssociatedObject(self, kViSubDescCurrentPaletteKey);
    UIColor *lastSampled = objc_getAssociatedObject(self, kViSubDescSampledColorKey);

    BOOL paletteChanged = NO;
    if (sampledColor) {
        if (!lastSampled || ViSubDescColorDistance(sampledColor, lastSampled) > 0.04) {
            palette = ViSubDescBuildPaletteFromColor(sampledColor, isDark);
            objc_setAssociatedObject(self, kViSubDescSampledColorKey, sampledColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(self, kViSubDescCurrentPaletteKey, palette, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            paletteChanged = YES;
        }
    } else if (!palette) {
        palette = ViSubDescDefaultPalette(isDark);
        objc_setAssociatedObject(self, kViSubDescCurrentPaletteKey, palette, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        paletteChanged = YES;
    }

    BOOL isNewlyCreated = NO;
    if (!btn) {
        isNewlyCreated = YES;
        btn = [[ViSubDescButtonCard alloc] initWithFrame:CGRectZero];
        btn.tag = kViSubDescButtonTag;
        btn.layer.zPosition = 999.0;
        __weak typeof(self) weakSelf = self;
        btn.onTap = ^{
            [weakSelf visub_desc_toggleDropdown];
        };
        [activeHost addSubview:btn];

        if (useFrameLayout) {
            btn.translatesAutoresizingMaskIntoConstraints = YES;
            btn.autoresizingMask = UIViewAutoresizingNone;
        } else {
            btn.translatesAutoresizingMaskIntoConstraints = NO;
            [NSLayoutConstraint activateConstraints:@[
                [btn.topAnchor constraintEqualToAnchor:activeHost.topAnchor],
                [btn.bottomAnchor constraintEqualToAnchor:activeHost.bottomAnchor],
                [btn.leadingAnchor constraintEqualToAnchor:activeHost.leadingAnchor],
                [btn.trailingAnchor constraintEqualToAnchor:activeHost.trailingAnchor],
            ]];
        }
    } else if (activeHost.subviews.lastObject != btn) {
        [activeHost bringSubviewToFront:btn];
    }

    if (palette && (isNewlyCreated || paletteChanged)) {
        [btn applyPalette:palette animated:!isNewlyCreated];
    }
    if (paletteChanged && palette) {
        UIView *dropView = [self viewWithTag:kViSubDescDropdownTag];
        if ([dropView isKindOfClass:[ViSubDescDropdownView class]]) {
            [(ViSubDescDropdownView *)dropView applyPalette:palette animated:YES];
        }
    }

    if (useFrameLayout) {
        CGRect baseRectInSV = isUnion
            ? [placement[@"frame"] CGRectValue]
            : (hostView.superview ? [hostView.superview convertRect:hostView.frame toView:sv] : CGRectZero);

        if (!CGRectIsEmpty(baseRectInSV)) {
            CGRect statsSpanInPanel = CGRectMake(statsLeftInPanel, 0.0, MAX(120.0, statsRightInPanel - statsLeftInPanel), 1.0);
            CGRect statsSpanInSV = [self convertRect:statsSpanInPanel toView:sv];

            CGFloat targetX = CGRectGetMinX(statsSpanInSV);
            CGFloat targetW = CGRectGetWidth(statsSpanInSV);
            CGFloat targetY = CGRectGetMinY(baseRectInSV);
            CGFloat targetH = CGRectGetHeight(baseRectInSV);

            // Giữ chiều cao cân đối với 3 ô thống kê xung quanh nếu thẻ gốc quá cao do padding thừa
            if (targetH > 110.0 && targetH < 180.0) {
                CGFloat balancedH = MAX(statsH, 74.0);
                targetY = CGRectGetMidY(baseRectInSV) - balancedH * 0.5;
                targetH = balancedH;
            } else if (targetH < statsH) {
                targetY = CGRectGetMidY(baseRectInSV) - statsH * 0.5;
                targetH = statsH;
            }

            if (statsBottomInPanel > 0.0) {
                CGPoint minAllowedPt = [self convertPoint:CGPointMake(0.0, statsBottomInPanel + 8.0) toView:sv];
                if (targetY < minAllowedPt.y && CGRectGetMaxY(baseRectInSV) > minAllowedPt.y + 44.0) {
                    CGFloat delta = minAllowedPt.y - targetY;
                    targetY += delta;
                    targetH = MAX(62.0, targetH - delta);
                }
            }

            CGRect targetFrame = CGRectMake(targetX, targetY, targetW, targetH);
            if (!CGRectEqualToRect(btn.frame, targetFrame)) {
                btn.frame = targetFrame;
            }
        }
    }

    // Ẩn hoàn toàn ô mô tả lớn phía sau sau khi đã đặt nút xong lên UIScrollView
    if (useFrameLayout && !isUnion) {
        UIView *outerCard = savedHiddenCard ?: ViSubDescFindOriginalOuterCard(hostView, self, sv);
        ViSubDescHideOriginalCard(outerCard, self, btn);
    }

    [btn applyCornerRadius:statsCornerRadius];
    [btn updateStateWithExpanded:isOpen];
    }
}

%new
- (void)visub_desc_toggleDropdown {
    // Chống double-tap ngoài ý muốn trong 0.25s
    NSTimeInterval now = CACurrentMediaTime();
    NSNumber *lastNum = objc_getAssociatedObject(self, kViSubDescLastToggleTimeKey);
    if (lastNum && (now - lastNum.doubleValue) < 0.25) return;
    objc_setAssociatedObject(self, kViSubDescLastToggleTimeKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    BOOL isOpen = [objc_getAssociatedObject(self, kViSubDescDropdownOpenKey) boolValue];
    if (isOpen) {
        [self visub_desc_hideDropdownAnimated:YES];
    } else {
        [self visub_desc_showDropdown];
    }
}

%new
- (void)visub_desc_showDropdown {
    NSDictionary<NSString *, NSString *> *info = ViSubDescFetchClipInfo(self);
    CGFloat topY = ViSubDescHeaderBottomY(self);
    CGFloat targetH = MAX(180.0, self.bounds.size.height - topY);

    ViSubDescDropdownView *dropdown = (ViSubDescDropdownView *)[self viewWithTag:kViSubDescDropdownTag];
    if (!dropdown) {
        dropdown = [[ViSubDescDropdownView alloc] initWithFrame:CGRectZero];
        dropdown.tag = kViSubDescDropdownTag;
        dropdown.layer.zPosition = 2000.0;
        __weak typeof(self) weakSelf = self;
        dropdown.onCollapse = ^{
            [weakSelf visub_desc_hideDropdownAnimated:YES];
        };
        [self addSubview:dropdown];

        NSLayoutConstraint *topConstraint = [dropdown.topAnchor constraintEqualToAnchor:self.topAnchor constant:topY];
        dropdown.heightConstraint = [dropdown.heightAnchor constraintEqualToConstant:0.0];
        objc_setAssociatedObject(self, kViSubDescDropdownTopConstraintKey, topConstraint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        [NSLayoutConstraint activateConstraints:@[
            topConstraint,
            [dropdown.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [dropdown.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            dropdown.heightConstraint,
        ]];
        [self layoutIfNeeded];
    } else {
        NSLayoutConstraint *topConstraint = objc_getAssociatedObject(self, kViSubDescDropdownTopConstraintKey);
        if (topConstraint) topConstraint.constant = topY;
    }

    NSDictionary<NSString *, UIColor *> *palette = objc_getAssociatedObject(self, kViSubDescCurrentPaletteKey);
    if (!palette) {
        BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
        UIColor *sampledColor = ViSubDescSampleClipAmbientColor(self, nil, YES);
        palette = sampledColor ? ViSubDescBuildPaletteFromColor(sampledColor, isDark) : ViSubDescDefaultPalette(isDark);
        objc_setAssociatedObject(self, kViSubDescCurrentPaletteKey, palette, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [dropdown applyPalette:palette animated:NO];

    dropdown.hidden = NO;
    [dropdown populateWithClipInfo:info];
    [self bringSubviewToFront:dropdown];
    objc_setAssociatedObject(self, kViSubDescDropdownOpenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *btnView = [self viewWithTag:kViSubDescButtonTag];
    if ([btnView isKindOfClass:[ViSubDescButtonCard class]]) {
        [(ViSubDescButtonCard *)btnView updateStateWithExpanded:YES];
    }

    dropdown.alpha = 0.6;
    [UIView animateWithDuration:0.28
                          delay:0.0
         usingSpringWithDamping:0.90
          initialSpringVelocity:0.3
                        options:UIViewAnimationOptionCurveEaseOut
                     animations:^{
        dropdown.heightConstraint.constant = targetH;
        dropdown.alpha = 1.0;
        [self layoutIfNeeded];
    } completion:nil];
}

%new
- (void)visub_desc_hideDropdownAnimated:(BOOL)animated {
    objc_setAssociatedObject(self, kViSubDescDropdownOpenKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *btnView = [self viewWithTag:kViSubDescButtonTag];
    if ([btnView isKindOfClass:[ViSubDescButtonCard class]]) {
        [(ViSubDescButtonCard *)btnView updateStateWithExpanded:NO];
    }

    ViSubDescDropdownView *dropdown = (ViSubDescDropdownView *)[self viewWithTag:kViSubDescDropdownTag];
    if (!dropdown) return;

    if (!animated) {
        [dropdown removeFromSuperview];
        objc_setAssociatedObject(self, kViSubDescDropdownTopConstraintKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }

    [UIView animateWithDuration:0.22
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseIn
                     animations:^{
        dropdown.heightConstraint.constant = 0.0;
        dropdown.alpha = 0.0;
        [self layoutIfNeeded];
    } completion:^(BOOL finished) {
        (void)finished;
        BOOL stillOpen = [objc_getAssociatedObject(self, kViSubDescDropdownOpenKey) boolValue];
        if (!stillOpen) {
            [dropdown removeFromSuperview];
            objc_setAssociatedObject(self, kViSubDescDropdownTopConstraintKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }];
}

%end

#pragma mark - YouTube Settings Integration

%hook YTSettingsGroupData

+ (NSMutableArray<NSNumber *> *)tweaks {
    NSMutableArray<NSNumber *> *tweaks = %orig;
    if (![tweaks containsObject:@(ViSubSection)]) {
        [tweaks addObject:@(ViSubSection)];
    }
    return tweaks;
}

%end

%hook YTAppSettingsPresentationData

+ (NSArray<NSNumber *> *)settingsCategoryOrder {
    NSArray<NSNumber *> *order = %orig;
    if ([order containsObject:@(ViSubSection)]) return order;
    NSMutableArray<NSNumber *> *mutableOrder = [order mutableCopy];
    NSUInteger insertIndex = [order indexOfObject:@(1)];
    if (insertIndex != NSNotFound) {
        [mutableOrder insertObject:@(ViSubSection) atIndex:insertIndex + 1];
    } else {
        [mutableOrder addObject:@(ViSubSection)];
    }
    return mutableOrder;
}

%end

%hook YTSettingsSectionItemManager

- (void)updateSectionForCategory:(NSUInteger)category withEntry:(id)entry {
    if (category != ViSubSection) {
        %orig;
        return;
    }

    Class ItemClass = %c(YTSettingsSectionItem);
    Class PickerClass = %c(YTSettingsPickerViewController);
    YTSettingsViewController *settingsVC = [self valueForKey:@"_settingsViewControllerDelegate"];
    if (!ItemClass || !settingsVC) return;

    YTSettingsSectionItem *(^makeSwitch)(NSString *, NSString *, NSString *) = ^YTSettingsSectionItem *(NSString *title, NSString *desc, NSString *key) {
        return [ItemClass switchItemWithTitle:title
                             titleDescription:desc
                      accessibilityIdentifier:@"ViSubSettingsItem"
                                     switchOn:ViSubBool(key)
                                  switchBlock:^BOOL(YTSettingsCell *cell, BOOL enabled) {
            (void)cell;
            ViSubSetBool(enabled, key);
            [[ViSubManager shared].overlayView refreshAppearance];
            [[ViSubManager shared] applyNativeCaptionVisibility];
            [[ViSubManager shared] updateClipAudioVolumeState];
            if ([key isEqualToString:kPrefDubEnabled] && !enabled) {
                [[ViSubManager shared] stopDubbing];
            }
            return YES;
        }
                                settingItemId:0];
    };

    NSMutableArray<YTSettingsSectionItem *> *items = [NSMutableArray array];

    [items addObject:makeSwitch(@"Bật phụ đề Tiếng Việt", @"Hiển thị phụ đề Tiếng Việt ngay trên trình phát YouTube", kPrefSubEnabled)];
    [items addObject:makeSwitch(@"Chế độ song ngữ (Việt + Anh)", @"Hiển thị cả câu Tiếng Việt và câu Tiếng Anh bên dưới", kPrefBilingual)];
    [items addObject:makeSwitch(@"Ẩn phụ đề gốc của YouTube", @"Ẩn phụ đề tiếng Anh gốc để tránh bị chồng chữ", kPrefHideNative)];

    YTSettingsSectionItem *fontItem = [ItemClass itemWithTitle:@"Cỡ chữ phụ đề Tiếng Việt"
                                              titleDescription:nil
                                       accessibilityIdentifier:@"ViSubSettingsItem"
                                               detailTextBlock:^NSString *{
        return [NSString stringWithFormat:@"%ld pt", (long)ViSubInt(kPrefFontSize)];
    }
                                                   selectBlock:^BOOL(YTSettingsCell *cell, NSUInteger idx) {
        (void)cell;
        (void)idx;
        NSArray<NSNumber *> *sizes = @[@15, @18, @21, @25];
        NSArray<NSString *> *labels = @[@"Nhỏ (15 pt)", @"Vừa (18 pt)", @"Lớn (21 pt)", @"Rất lớn (25 pt)"];
        NSMutableArray *rows = [NSMutableArray array];
        NSUInteger selected = 1;
        for (NSUInteger i = 0; i < sizes.count; i++) {
            if (sizes[i].integerValue == ViSubInt(kPrefFontSize)) selected = i;
            [rows addObject:[ItemClass checkmarkItemWithTitle:labels[i] titleDescription:nil selectBlock:^BOOL(YTSettingsCell *c, NSUInteger rIdx) {
                (void)c;
                (void)rIdx;
                ViSubSetInt(sizes[i].integerValue, kPrefFontSize);
                [[ViSubManager shared].overlayView refreshAppearance];
                [settingsVC reloadData];
                return YES;
            }]];
        }
        UIViewController *picker = [[PickerClass alloc] initWithNavTitle:@"Cỡ chữ phụ đề" pickerSectionTitle:nil rows:rows selectedItemIndex:selected parentResponder:[self parentResponder]];
        [settingsVC pushViewController:picker];
        return YES;
    }];
    [items addObject:fontItem];

    [items addObject:makeSwitch(@"Lồng tiếng Tiếng Việt (Giọng Google)", @"Tự động đọc phụ đề Tiếng Việt bằng giọng Google tích hợp, tự khớp tốc độ nhân vật", kPrefDubEnabled)];

    YTSettingsSectionItem *origVolItem = [ItemClass itemWithTitle:@"Âm lượng tiếng gốc khi lồng tiếng"
                                                 titleDescription:@"Kéo thanh trượt từ 0% đến 100% (hoặc nhấn giữ nút 🔊 trên video để chỉnh nhanh)"
                                          accessibilityIdentifier:@"ViSubSettingsItem"
                                                  detailTextBlock:^NSString *{
        return [NSString stringWithFormat:@"%ld%%", (long)ViSubClipVolumePercent()];
    }
                                                      selectBlock:^BOOL(YTSettingsCell *cell, NSUInteger idx) {
        (void)cell;
        (void)idx;
        ViSubVolumeViewController *volVC = [[ViSubVolumeViewController alloc] init];
        volVC.modalPresentationStyle = UIModalPresentationOverFullScreen;
        volVC.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
        volVC.onVolumeChanged = ^{
            [[ViSubManager shared] updateClipAudioVolumeState];
            [[ViSubManager shared].overlayView refreshAppearance];
            [settingsVC reloadData];
        };
        [settingsVC presentViewController:volVC animated:YES completion:nil];
        return YES;
    }];
    [items addObject:origVolItem];

    YTSettingsSectionItem *rateItem = [ItemClass itemWithTitle:@"Tốc độ đọc cơ bản (tự thích ứng)"
                                              titleDescription:nil
                                       accessibilityIdentifier:@"ViSubSettingsItem"
                                               detailTextBlock:^NSString *{
        return [NSString stringWithFormat:@"%.2gx", ViSubDouble(kPrefDubRate)];
    }
                                                   selectBlock:^BOOL(YTSettingsCell *cell, NSUInteger idx) {
        (void)cell;
        (void)idx;
        NSArray<NSNumber *> *rates = @[@0.95, @1.0, @1.15, @1.3, @1.5];
        NSArray<NSString *> *labels = @[@"0.95×", @"1.0× (Chuẩn)", @"1.15× (Khuyên dùng)", @"1.3×", @"1.5×"];
        NSMutableArray *rows = [NSMutableArray array];
        NSUInteger selected = 2;
        for (NSUInteger i = 0; i < rates.count; i++) {
            if (fabs(rates[i].doubleValue - ViSubDouble(kPrefDubRate)) < 0.03) selected = i;
            [rows addObject:[ItemClass checkmarkItemWithTitle:labels[i] titleDescription:nil selectBlock:^BOOL(YTSettingsCell *c, NSUInteger rIdx) {
                (void)c;
                (void)rIdx;
                ViSubSetDouble(rates[i].doubleValue, kPrefDubRate);
                [settingsVC reloadData];
                return YES;
            }]];
        }
        UIViewController *picker = [[PickerClass alloc] initWithNavTitle:@"Tốc độ đọc" pickerSectionTitle:nil rows:rows selectedItemIndex:selected parentResponder:[self parentResponder]];
        [settingsVC pushViewController:picker];
        return YES;
    }];
    [items addObject:rateItem];

    BOOL isNew = [settingsVC respondsToSelector:@selector(setSectionItems:forCategory:title:icon:titleDescription:headerHidden:)];
    if (isNew) {
        [settingsVC setSectionItems:items forCategory:ViSubSection title:@"ViSub (Tiếng Việt)" icon:nil titleDescription:nil headerHidden:NO];
    } else {
        [settingsVC setSectionItems:items forCategory:ViSubSection title:@"ViSub (Tiếng Việt)" titleDescription:nil headerHidden:NO];
    }
}

%end

%ctor {
    ViSubClearCorruptCommentReplyBlobStore();
    ViSubInitDefaults();
}
