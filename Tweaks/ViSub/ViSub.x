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
static const void *kViSubUtteranceTokenKey = &kViSubUtteranceTokenKey;

static volatile float gViSubClipVolumeScale = 1.0f;
static __thread BOOL gViSubInternalVolumeSet = NO;

typedef NS_ENUM(NSInteger, ViSubVoiceMode) {
    ViSubVoiceModeGoogle = 0, // Giọng Google TTS tích hợp sẵn
    ViSubVoiceModeLinh = 1,   // Chỉ giọng Linh (Nâng cao) mặc định của iOS
};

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
static NSString *const kPrefVoiceMode = @"ViSub_VoiceMode";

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
        kPrefVoiceMode: @(ViSubVoiceModeGoogle),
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

static ViSubVoiceMode ViSubCurrentVoiceMode(void) {
    NSInteger raw = ViSubInt(kPrefVoiceMode);
    return (raw == ViSubVoiceModeLinh) ? ViSubVoiceModeLinh : ViSubVoiceModeGoogle;
}

static void ViSubSetVoiceMode(ViSubVoiceMode mode) {
    ViSubSetInt((NSInteger)mode, kPrefVoiceMode);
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

#pragma mark - iOS Linh (Enhanced / Nâng cao) Voice Helpers

static BOOL ViSubIsEnhancedLinhVoice(AVSpeechSynthesisVoice *voice) {
    if (!voice) return NO;
    NSString *lang = [voice.language lowercaseString] ?: @"";
    NSString *name = [voice.name lowercaseString] ?: @"";
    NSString *ident = [voice.identifier lowercaseString] ?: @"";

    if (![lang hasPrefix:@"vi"]) return NO;
    if (![name containsString:@"linh"] && ![ident containsString:@"linh"]) return NO;

    // Loại bỏ tuyệt đối bản thường (compact / 1,8 MB)
    if ([ident containsString:@"compact"]) return NO;

    BOOL isEnhanced = (voice.quality == AVSpeechSynthesisVoiceQualityEnhanced) || [ident containsString:@"enhanced"];
    return isEnhanced;
}

static AVSpeechSynthesisVoice * _Nullable ViSubFindLinhEnhancedVoice(void) {
    @try {
        // Ưu tiên định danh chính xác trên iOS 16.6.1
        AVSpeechSynthesisVoice *direct = [AVSpeechSynthesisVoice voiceWithIdentifier:@"com.apple.voice.enhanced.vi-VN.Linh"];
        if (ViSubIsEnhancedLinhVoice(direct)) {
            return direct;
        }

        // Dự phòng quét danh sách giọng đã cài trên máy (vẫn chỉ nhận bản Enhanced)
        for (AVSpeechSynthesisVoice *voice in [AVSpeechSynthesisVoice speechVoices]) {
            if (ViSubIsEnhancedLinhVoice(voice)) {
                return voice;
            }
        }
    } @catch (NSException *e) {
    }
    return nil;
}

static BOOL ViSubIsLinhEnhancedAvailable(void) {
    return (ViSubFindLinhEnhancedVoice() != nil);
}

static double ViSubEstimateVietnameseDuration(NSString *text) {
    if (!text.length) return 0.5;
    NSArray<NSString *> *parts = [text componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSUInteger wordCount = 0;
    NSUInteger charCount = 0;
    for (NSString *w in parts) {
        if (w.length > 0) {
            wordCount += 1;
            charCount += w.length;
        }
    }
    if (wordCount == 0) return 0.5;

    // Giọng Việt tự nhiên (Linh Nâng cao) ở tốc độ chuẩn: ~3.7 từ/giây, ~15 ký tự/giây
    double byWords = (double)wordCount / 3.7;
    double byChars = (double)charCount / 15.0;
    return MAX(0.35, 0.6 * byWords + 0.4 * byChars);
}

static float ViSubMapAdaptiveRateToAVSpeechRate(double adaptiveRate) {
    // AVSpeechUtteranceDefaultSpeechRate (~0.5) ~ 1.0x
    double defaultRate = (double)AVSpeechUtteranceDefaultSpeechRate;
    double mapped;
    if (adaptiveRate <= 1.0) {
        mapped = defaultRate * (0.72 + 0.28 * adaptiveRate);
    } else {
        mapped = defaultRate + (adaptiveRate - 1.0) * 0.20;
    }
    double minR = (double)AVSpeechUtteranceMinimumSpeechRate;
    double maxR = (double)AVSpeechUtteranceMaximumSpeechRate;
    return (float)MAX(minR, MIN(maxR, mapped));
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
    NSString *urlStr = [NSString stringWithFormat:@"https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=en&tl=vi&q=%@", encoded];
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

    NSString *urlStr = [NSString stringWithFormat:@"https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=vi&dt=t&q=%@", encoded];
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
@property (nonatomic, strong) UISlider *volumeSlider;
@property (nonatomic, strong) UILabel *volumePercentLabel;
@property (nonatomic, strong) UIButton *voiceGoogleBtn;
@property (nonatomic, strong) UIButton *voiceLinhBtn;
@property (nonatomic, assign) NSUInteger volumePopupToken;
@property (nonatomic, strong) NSLayoutConstraint *bottomConstraint;
@property (nonatomic, strong) NSLayoutConstraint *centerXConstraint;
@property (nonatomic, assign) CGFloat customBottomOffset;
@property (nonatomic, assign) CGFloat customCenterXOffset;
@property (nonatomic, assign) NSUInteger statusToken;
@property (nonatomic, copy) void (^onToggleSub)(void);
@property (nonatomic, copy) void (^onToggleDub)(void);
@property (nonatomic, copy) void (^onVolumeChanged)(void);
@property (nonatomic, copy) void (^onSelectVoiceMode)(ViSubVoiceMode mode);
- (void)updateWithVi:(NSString *)viText en:(NSString *)enText;
- (void)showTemporaryStatus:(NSString *)msg duration:(NSTimeInterval)seconds;
- (void)refreshAppearance;
@end

static __weak ViSubOverlayView *gActiveViSubOverlay = nil;

@implementation ViSubOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.userInteractionEnabled = YES;
        _customBottomOffset = -34.0;
        _customCenterXOffset = 0.0;

        _pillBox = [[UIView alloc] init];
        _pillBox.translatesAutoresizingMaskIntoConstraints = NO;
        _pillBox.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.74];
        _pillBox.layer.cornerRadius = 8.0;
        _pillBox.clipsToBounds = YES;
        _pillBox.hidden = YES;

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [_pillBox addGestureRecognizer:pan];

        _viLabel = [[UILabel alloc] init];
        _viLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _viLabel.textColor = [UIColor whiteColor];
        _viLabel.textAlignment = NSTextAlignmentCenter;
        _viLabel.numberOfLines = 0;

        _enLabel = [[UILabel alloc] init];
        _enLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _enLabel.textColor = [UIColor colorWithWhite:0.86 alpha:0.95];
        _enLabel.textAlignment = NSTextAlignmentCenter;
        _enLabel.numberOfLines = 0;

        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_viLabel, _enLabel]];
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        stack.axis = UILayoutConstraintAxisVertical;
        stack.spacing = 3.0;
        stack.alignment = UIStackViewAlignmentCenter;

        [_pillBox addSubview:stack];
        [self addSubview:_pillBox];

        _quickToolbar = [[UIView alloc] init];
        _quickToolbar.translatesAutoresizingMaskIntoConstraints = NO;
        _quickToolbar.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.76];
        _quickToolbar.layer.cornerRadius = 14.0;
        _quickToolbar.alpha = 1.0;

        _subToggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        _subToggleBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_subToggleBtn setTitle:@"VI" forState:UIControlStateNormal];
        _subToggleBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0];
        _subToggleBtn.layer.cornerRadius = 10.0;
        [_subToggleBtn addTarget:self action:@selector(didTapSub) forControlEvents:UIControlEventTouchUpInside];

        _dubToggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        _dubToggleBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_dubToggleBtn setTitle:@"🔊" forState:UIControlStateNormal];
        _dubToggleBtn.titleLabel.font = [UIFont systemFontOfSize:12.0];
        _dubToggleBtn.layer.cornerRadius = 10.0;
        [_dubToggleBtn addTarget:self action:@selector(didTapDub) forControlEvents:UIControlEventTouchUpInside];

        UILongPressGestureRecognizer *dubLongPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleDubLongPress:)];
        dubLongPress.minimumPressDuration = 0.35;
        [_dubToggleBtn addGestureRecognizer:dubLongPress];

        UIStackView *btnStack = [[UIStackView alloc] initWithArrangedSubviews:@[_subToggleBtn, _dubToggleBtn]];
        btnStack.translatesAutoresizingMaskIntoConstraints = NO;
        btnStack.axis = UILayoutConstraintAxisHorizontal;
        btnStack.spacing = 6.0;
        btnStack.distribution = UIStackViewDistributionFillEqually;

        [_quickToolbar addSubview:btnStack];
        [self addSubview:_quickToolbar];

        // Popup nhấn giữ nút 🔊 (5 giây tự ẩn): chỉnh âm lượng gốc + chuyển giọng Google / Linh (Nâng cao)
        _volumePopup = [[UIView alloc] init];
        _volumePopup.translatesAutoresizingMaskIntoConstraints = NO;
        _volumePopup.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.92];
        _volumePopup.layer.cornerRadius = 12.0;
        _volumePopup.layer.borderWidth = 0.5;
        _volumePopup.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.15].CGColor;
        _volumePopup.hidden = YES;

        UILabel *iconLbl = [[UILabel alloc] init];
        iconLbl.translatesAutoresizingMaskIntoConstraints = NO;
        iconLbl.text = @"🔉";
        iconLbl.font = [UIFont systemFontOfSize:13.0];

        _volumeSlider = [[UISlider alloc] init];
        _volumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
        _volumeSlider.minimumValue = 0.0f;
        _volumeSlider.maximumValue = 100.0f;
        _volumeSlider.continuous = YES;
        _volumeSlider.minimumTrackTintColor = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:1.0];
        _volumeSlider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.25];
        [_volumeSlider addTarget:self action:@selector(volumeSliderChanged:) forControlEvents:UIControlEventValueChanged];

        _volumePercentLabel = [[UILabel alloc] init];
        _volumePercentLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _volumePercentLabel.textColor = [UIColor whiteColor];
        _volumePercentLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightBold];
        _volumePercentLabel.textAlignment = NSTextAlignmentRight;

        UIView *divider = [[UIView alloc] init];
        divider.translatesAutoresizingMaskIntoConstraints = NO;
        divider.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.16];

        UILabel *voiceTitleLbl = [[UILabel alloc] init];
        voiceTitleLbl.translatesAutoresizingMaskIntoConstraints = NO;
        voiceTitleLbl.text = @"Giọng:";
        voiceTitleLbl.textColor = [UIColor colorWithWhite:0.9 alpha:0.9];
        voiceTitleLbl.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];

        _voiceGoogleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        _voiceGoogleBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_voiceGoogleBtn setTitle:@"Google" forState:UIControlStateNormal];
        _voiceGoogleBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.5];
        _voiceGoogleBtn.layer.cornerRadius = 8.0;
        [_voiceGoogleBtn addTarget:self action:@selector(didTapVoiceGoogle) forControlEvents:UIControlEventTouchUpInside];

        _voiceLinhBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        _voiceLinhBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_voiceLinhBtn setTitle:@"Linh (NC)" forState:UIControlStateNormal];
        _voiceLinhBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.5];
        _voiceLinhBtn.layer.cornerRadius = 8.0;
        [_voiceLinhBtn addTarget:self action:@selector(didTapVoiceLinh) forControlEvents:UIControlEventTouchUpInside];

        UIStackView *voiceStack = [[UIStackView alloc] initWithArrangedSubviews:@[_voiceGoogleBtn, _voiceLinhBtn]];
        voiceStack.translatesAutoresizingMaskIntoConstraints = NO;
        voiceStack.axis = UILayoutConstraintAxisHorizontal;
        voiceStack.spacing = 6.0;
        voiceStack.distribution = UIStackViewDistributionFillEqually;

        [_volumePopup addSubview:iconLbl];
        [_volumePopup addSubview:_volumeSlider];
        [_volumePopup addSubview:_volumePercentLabel];
        [_volumePopup addSubview:divider];
        [_volumePopup addSubview:voiceTitleLbl];
        [_volumePopup addSubview:voiceStack];
        [self addSubview:_volumePopup];

        _bottomConstraint = [_pillBox.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:_customBottomOffset];
        _centerXConstraint = [_pillBox.centerXAnchor constraintEqualToAnchor:self.centerXAnchor constant:_customCenterXOffset];

        [NSLayoutConstraint activateConstraints:@[
            [stack.topAnchor constraintEqualToAnchor:_pillBox.topAnchor constant:6.0],
            [stack.bottomAnchor constraintEqualToAnchor:_pillBox.bottomAnchor constant:-6.0],
            [stack.leadingAnchor constraintEqualToAnchor:_pillBox.leadingAnchor constant:12.0],
            [stack.trailingAnchor constraintEqualToAnchor:_pillBox.trailingAnchor constant:-12.0],

            _bottomConstraint,
            _centerXConstraint,
            [_pillBox.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor multiplier:0.88],

            [_quickToolbar.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:50.0],
            [_quickToolbar.trailingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.trailingAnchor constant:-12.0],
            [_quickToolbar.heightAnchor constraintEqualToConstant:28.0],

            [btnStack.topAnchor constraintEqualToAnchor:_quickToolbar.topAnchor constant:3.0],
            [btnStack.bottomAnchor constraintEqualToAnchor:_quickToolbar.bottomAnchor constant:-3.0],
            [btnStack.leadingAnchor constraintEqualToAnchor:_quickToolbar.leadingAnchor constant:5.0],
            [btnStack.trailingAnchor constraintEqualToAnchor:_quickToolbar.trailingAnchor constant:-5.0],
            [_subToggleBtn.widthAnchor constraintEqualToConstant:36.0],
            [_dubToggleBtn.widthAnchor constraintEqualToConstant:36.0],

            [_volumePopup.topAnchor constraintEqualToAnchor:_quickToolbar.bottomAnchor constant:8.0],
            [_volumePopup.trailingAnchor constraintEqualToAnchor:_quickToolbar.trailingAnchor],
            [_volumePopup.widthAnchor constraintEqualToConstant:248.0],
            [_volumePopup.heightAnchor constraintEqualToConstant:84.0],

            [iconLbl.leadingAnchor constraintEqualToAnchor:_volumePopup.leadingAnchor constant:10.0],
            [iconLbl.topAnchor constraintEqualToAnchor:_volumePopup.topAnchor constant:10.0],
            [iconLbl.widthAnchor constraintEqualToConstant:20.0],
            [iconLbl.heightAnchor constraintEqualToConstant:22.0],

            [_volumeSlider.leadingAnchor constraintEqualToAnchor:iconLbl.trailingAnchor constant:6.0],
            [_volumeSlider.centerYAnchor constraintEqualToAnchor:iconLbl.centerYAnchor],

            [_volumePercentLabel.leadingAnchor constraintEqualToAnchor:_volumeSlider.trailingAnchor constant:6.0],
            [_volumePercentLabel.trailingAnchor constraintEqualToAnchor:_volumePopup.trailingAnchor constant:-10.0],
            [_volumePercentLabel.centerYAnchor constraintEqualToAnchor:iconLbl.centerYAnchor],
            [_volumePercentLabel.widthAnchor constraintEqualToConstant:38.0],

            [divider.topAnchor constraintEqualToAnchor:iconLbl.bottomAnchor constant:8.0],
            [divider.leadingAnchor constraintEqualToAnchor:_volumePopup.leadingAnchor constant:10.0],
            [divider.trailingAnchor constraintEqualToAnchor:_volumePopup.trailingAnchor constant:-10.0],
            [divider.heightAnchor constraintEqualToConstant:0.5],

            [voiceTitleLbl.leadingAnchor constraintEqualToAnchor:_volumePopup.leadingAnchor constant:10.0],
            [voiceTitleLbl.topAnchor constraintEqualToAnchor:divider.bottomAnchor constant:8.0],
            [voiceTitleLbl.widthAnchor constraintEqualToConstant:42.0],
            [voiceTitleLbl.heightAnchor constraintEqualToConstant:28.0],

            [voiceStack.leadingAnchor constraintEqualToAnchor:voiceTitleLbl.trailingAnchor constant:6.0],
            [voiceStack.trailingAnchor constraintEqualToAnchor:_volumePopup.trailingAnchor constant:-10.0],
            [voiceStack.centerYAnchor constraintEqualToAnchor:voiceTitleLbl.centerYAnchor],
            [voiceStack.heightAnchor constraintEqualToConstant:28.0],
        ]];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onControlsVisibility:) name:kViSubControlsNotification object:nil];
        [self refreshAppearance];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.bounds.size.height > 80.0 && self.bounds.size.width > 80.0) {
        CGFloat minBottom = -(self.bounds.size.height - 80.0);
        CGFloat clampedBottom = MIN(-10.0, MAX(minBottom, self.customBottomOffset));
        CGFloat maxCenterX = self.bounds.size.width * 0.35;
        CGFloat clampedCenterX = MIN(maxCenterX, MAX(-maxCenterX, self.customCenterXOffset));
        if (fabs(self.bottomConstraint.constant - clampedBottom) > 0.5) {
            self.bottomConstraint.constant = clampedBottom;
        }
        if (fabs(self.centerXConstraint.constant - clampedCenterX) > 0.5) {
            self.centerXConstraint.constant = clampedCenterX;
        }
    }
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01) return nil;
    if (!self.volumePopup.hidden && self.volumePopup.alpha > 0.05) {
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
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!visible && (self.volumeSlider.isTracking || !self.volumePopup.hidden)) return;
        [UIView animateWithDuration:0.2 animations:^{
            self.quickToolbar.alpha = visible ? 1.0 : 0.0;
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
    self.centerXConstraint.constant = self.customCenterXOffset;
    self.bottomConstraint.constant = self.customBottomOffset;
}

- (void)didTapSub {
    if (self.onToggleSub) self.onToggleSub();
}

- (void)didTapDub {
    if (self.onToggleDub) self.onToggleDub();
}

- (void)didTapVoiceGoogle {
    if (self.onSelectVoiceMode) self.onSelectVoiceMode(ViSubVoiceModeGoogle);
    [self refreshAppearance];
    [self scheduleHideVolumePopup];
}

- (void)didTapVoiceLinh {
    if (self.onSelectVoiceMode) self.onSelectVoiceMode(ViSubVoiceModeLinh);
    [self refreshAppearance];
    [self scheduleHideVolumePopup];
}

- (void)scheduleHideVolumePopup {
    self.volumePopupToken += 1;
    NSUInteger token = self.volumePopupToken;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || token != strongSelf.volumePopupToken) return;
        if (strongSelf.volumeSlider.isTracking) {
            [strongSelf scheduleHideVolumePopup];
            return;
        }
        [UIView animateWithDuration:0.22 animations:^{
            strongSelf.volumePopup.alpha = 0.0;
        } completion:^(BOOL finished) {
            (void)finished;
            if (token == strongSelf.volumePopupToken) {
                strongSelf.volumePopup.hidden = YES;
                strongSelf.volumePopup.alpha = 1.0;
            }
        }];
    });
}

- (void)handleDubLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        BOOL shouldShow = self.volumePopup.hidden || self.volumePopup.alpha < 0.05;
        if (shouldShow) {
            [self refreshAppearance];
            self.volumePopup.hidden = NO;
            self.volumePopup.alpha = 1.0;
            self.quickToolbar.alpha = 1.0;
            [self scheduleHideVolumePopup];
        } else {
            self.volumePopupToken += 1;
            self.volumePopup.hidden = YES;
            self.volumePopup.alpha = 1.0;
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
    ViSubVoiceMode mode = ViSubCurrentVoiceMode();

    UIColor *activeBlue = [UIColor colorWithRed:0.05 green:0.65 blue:0.91 alpha:0.95];
    UIColor *inactiveBg = [UIColor colorWithWhite:1.0 alpha:0.15];

    self.viLabel.font = [UIFont boldSystemFontOfSize:(CGFloat)fontSize];
    self.enLabel.font = [UIFont systemFontOfSize:MAX(11.0, (CGFloat)fontSize * 0.78)];
    self.enLabel.hidden = !ViSubBool(kPrefBilingual);

    self.subToggleBtn.backgroundColor = subOn ? [UIColor colorWithRed:1.0 green:0.0 blue:0.2 alpha:0.95] : [UIColor colorWithWhite:1.0 alpha:0.16];
    [self.subToggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    self.dubToggleBtn.backgroundColor = dubOn ? activeBlue : [UIColor colorWithWhite:1.0 alpha:0.16];
    [self.dubToggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    self.voiceGoogleBtn.backgroundColor = (mode == ViSubVoiceModeGoogle) ? activeBlue : inactiveBg;
    [self.voiceGoogleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    self.voiceLinhBtn.backgroundColor = (mode == ViSubVoiceModeLinh) ? activeBlue : inactiveBg;
    [self.voiceLinhBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    if (!self.volumeSlider.isTracking) {
        self.volumeSlider.value = (float)pct;
    }
    self.volumePercentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)pct];

    if (!subOn && !dubOn) {
        self.pillBox.hidden = YES;
    }
}

- (void)showTemporaryStatus:(NSString *)msg duration:(NSTimeInterval)seconds {
    self.statusToken += 1;
    NSUInteger token = self.statusToken;
    self.viLabel.text = msg;
    self.enLabel.text = @"";
    self.enLabel.hidden = YES;
    self.pillBox.hidden = NO;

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
    if (!ViSubBool(kPrefSubEnabled) || (!viText.length && !enText.length)) {
        self.pillBox.hidden = YES;
        return;
    }
    self.statusToken += 1;
    self.viLabel.text = viText ?: @"";
    self.enLabel.text = enText ?: @"";
    self.enLabel.hidden = !ViSubBool(kPrefBilingual) || !enText.length;
    self.pillBox.hidden = NO;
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
#pragma mark - ViSub Core Manager (Subtitles + Google TTS / Linh Enhanced Dubbing)

@interface ViSubManager : NSObject <AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate>
@property (nonatomic, strong) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong) AVSpeechSynthesizer *speechSynthesizer;
@property (nonatomic, strong) AVSpeechUtterance *activeUtterance;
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
@property (nonatomic, assign) BOOL didWarnMissingLinh;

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
- (void)selectVoiceMode:(ViSubVoiceMode)mode;
- (void)onVideoTimeChanged:(NSTimeInterval)timeSec;
- (void)onSeek;
- (void)stopDubbing;
- (void)onMiniplayerClosedIfPlayerView:(YTPlayerView *)playerView;
- (void)onMiniplayerClosed;
- (void)handleLiveCaptionView:(UIView *)captionView;
- (void)speakText:(NSString *)text hardDeadline:(NSTimeInterval)hardDeadline fallbackDuration:(NSTimeInterval)fallbackDuration;
- (void)playNextGoogleTtsChunkWithToken:(NSUInteger)token retryCount:(NSInteger)retryCount;
- (void)playNextLinhChunkWithToken:(NSUInteger)token;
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
        _speechSynthesizer = [[AVSpeechSynthesizer alloc] init];
        _speechSynthesizer.delegate = self;
        @try {
            _speechSynthesizer.usesApplicationAudioSession = YES;
        } @catch (NSException *e) {
        }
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
        _didWarnMissingLinh = NO;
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

- (void)selectVoiceMode:(ViSubVoiceMode)mode {
    if (mode == ViSubVoiceModeLinh) {
        if (!ViSubFindLinhEnhancedVoice()) {
            ViSubSetVoiceMode(ViSubVoiceModeGoogle);
            [self.overlayView refreshAppearance];
            [self.overlayView showTemporaryStatus:@"ViSub: Chưa tải giọng Linh (Nâng cao) trong Cài đặt iOS" duration:3.0];
            return;
        }
    }

    ViSubSetVoiceMode(mode);
    self.didWarnMissingLinh = NO;
    [self stopDubbing];
    [self.overlayView refreshAppearance];

    NSString *voiceName = (mode == ViSubVoiceModeLinh) ? @"Linh (Nâng cao)" : @"Google TTS";
    [self.overlayView showTemporaryStatus:[NSString stringWithFormat:@"ViSub: Đã chọn giọng %@", voiceName] duration:2.0];

    if (ViSubBool(kPrefDubEnabled) && !self.isVideoPaused) {
        self.lastSpokenCueIdx = -1;
        self.needsResyncAfterSkip = YES;
        if (self.currentCues.count > 0) {
            [self onVideoTimeChanged:MAX(0.0, self.lastVideoTime)];
        } else if (self.nativeCaptionView) {
            self.lastLiveEnText = @"";
            [self handleLiveCaptionView:self.nativeCaptionView];
        }
    }
}

- (void)ensureOverlayOnPlayerVC:(YTPlayerViewController *)playerVC {
    if (![self isMainWatchPlayerVC:playerVC]) return;
    UIView *target = playerVC.view;

    ViSubOverlayView *existing = (ViSubOverlayView *)[target viewWithTag:ViSubOverlayTag];
    if (!existing) {
        existing = [[ViSubOverlayView alloc] initWithFrame:CGRectZero];
        existing.tag = ViSubOverlayTag;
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
                weakSelf.didWarnMissingLinh = NO;
                NSString *voiceLabel = (ViSubCurrentVoiceMode() == ViSubVoiceModeLinh) ? @"Linh NC" : @"Google";
                NSString *msg = [NSString stringWithFormat:@"ViSub: Bật %@ (gốc %ld%% • giữ 🔊 chỉnh)", voiceLabel, (long)ViSubClipVolumePercent()];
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
        existing.onSelectVoiceMode = ^(ViSubVoiceMode mode) {
            [weakSelf selectVoiceMode:mode];
        };
        [target addSubview:existing];
        [NSLayoutConstraint activateConstraints:@[
            [existing.topAnchor constraintEqualToAnchor:target.topAnchor],
            [existing.bottomAnchor constraintEqualToAnchor:target.bottomAnchor],
            [existing.leadingAnchor constraintEqualToAnchor:target.leadingAnchor],
            [existing.trailingAnchor constraintEqualToAnchor:target.trailingAnchor],
        ]];
        [existing refreshAppearance];
    } else if (target.subviews.lastObject != existing) {
        [target bringSubviewToFront:existing];
    }
    self.overlayView = existing;
    gActiveViSubOverlay = existing;
}

- (void)applyNativeCaptionVisibility {
    if (!self.nativeCaptionView) return;
    BOOL hide = (ViSubBool(kPrefSubEnabled) || ViSubBool(kPrefDubEnabled)) && ViSubBool(kPrefHideNative);
    self.nativeCaptionView.alpha = hide ? 0.01 : 1.0;
}

- (void)attachToPlayerVC:(YTPlayerViewController *)playerVC {
    if (![self isMainWatchPlayerVC:playerVC]) return;

    NSString *vid = playerVC.contentVideoID;
    BOOL samePlayerAndVideo = (self.activePlayerVC == playerVC && vid.length && [vid isEqualToString:self.currentVideoID]);
    self.activePlayerVC = playerVC;
    [self ensureOverlayOnPlayerVC:playerVC];
    [self applyNativeCaptionVisibility];

    if (!vid.length || samePlayerAndVideo) return;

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
        self.didWarnMissingLinh = NO;
        self.detectedSpeakerPace = 1.0;
        self.smoothedDubRate = MAX(0.85, MIN(1.65, ViSubDouble(kPrefDubRate)));
        self.needsResyncAfterSkip = NO;
        [self stopDubbing];
        [self.overlayView updateWithVi:@"" en:@""];

        ViSubSetBool(NO, kPrefDubEnabled);
    }

    [self updateClipAudioVolumeState];
    [self.overlayView refreshAppearance];

    if (ViSubBool(kPrefSubEnabled) || ViSubBool(kPrefDubEnabled)) {
        [self loadSubtitlesForPlayerVC:playerVC];
    }
}

- (void)onMiniplayerClosedIfPlayerView:(YTPlayerView *)playerView {
    if (playerView && playerView.window) return;
    if (self.activePlayerVC && self.activePlayerVC.isViewLoaded && self.activePlayerVC.view.window) return;
    [self onMiniplayerClosed];
}

- (void)onMiniplayerClosed {
    self.generationToken += 1;
    self.isVideoPaused = NO;
    self.playingAdvanceCount = 0;
    self.didShowMissingTrackToast = NO;
    self.didWarnMissingLinh = NO;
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

static void ViSubCollectLabelsText(UIView *view, NSMutableArray<NSString *> *outArr) {
    if (!view || view.hidden) return;
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text;
        if (t.length) [outArr addObject:t];
    } else if ([view isKindOfClass:[UITextView class]]) {
        NSString *t = ((UITextView *)view).text;
        if (t.length) [outArr addObject:t];
    }
    NSArray<UIView *> *snapshot = [view.subviews copy];
    for (UIView *sub in snapshot) {
        ViSubCollectLabelsText(sub, outArr);
    }
}

static UIView * _Nullable ViSubFindCaptionViewRecursive(UIView *root) {
    if (!root) return nil;
    NSString *cls = NSStringFromClass([root class]);
    if ([cls containsString:@"CaptionView"] && ![cls isEqualToString:@"ViSubOverlayView"]) {
        return root;
    }
    NSArray<UIView *> *snapshot = [root.subviews copy];
    for (UIView *sub in snapshot) {
        UIView *found = ViSubFindCaptionViewRecursive(sub);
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
    if (!captionView) return;
    if (!self.activePlayerVC || !self.activePlayerVC.isViewLoaded || ![captionView isDescendantOfView:self.activePlayerVC.view]) return;
    self.nativeCaptionView = captionView;
    [self applyNativeCaptionVisibility];

    if (self.currentCues.count > 0) return;
    if (!ViSubBool(kPrefSubEnabled) && !ViSubBool(kPrefDubEnabled)) return;

    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    ViSubCollectLabelsText(captionView, lines);
    NSString *rawEn = ViSubDecodeEntities([lines componentsJoinedByString:@" "]);
    NSString *enText = ViSubStripArrowsAndMusicTags(rawEn);

    if (!enText.length || !ViSubHasAlphanumeric(enText)) {
        if (rawEn.length) {
            self.lastLiveEnText = @"";
            self.needsResyncAfterSkip = YES;
            [self.overlayView updateWithVi:@"" en:@""];
        }
        return;
    }

    if ([enText isEqualToString:self.lastLiveEnText]) return;

    NSTimeInterval nowWall = CACurrentMediaTime();
    if (self.lastLiveCaptionTime > 0 && self.lastLiveEnText.length) {
        NSTimeInterval elapsed = nowWall - self.lastLiveCaptionTime;
        if (elapsed >= 0.4 && elapsed <= 8.0) {
            double pace = ViSubEstimateCuePace(self.lastLiveEnText, elapsed * [self currentVideoPlaybackRate]);
            [self updateDetectedPaceWithCuePace:pace];
        }
    }
    self.lastLiveEnText = enText;
    self.lastLiveCaptionTime = nowWall;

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
#pragma mark - Time Sync & Adaptive Dubbing (Google TTS / Linh Enhanced)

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
        if (!self.nativeCaptionView && self.activePlayerVC.isViewLoaded) {
            self.nativeCaptionView = ViSubFindCaptionViewRecursive(self.activePlayerVC.view);
        }
        if (self.nativeCaptionView) {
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

    if (self.isSpeaking && self.activeSpokenCueIdx >= 0 && idx > self.activeSpokenCueIdx && self.activeCueHardDeadline > 0.0 && timeSec > self.activeCueHardDeadline + 0.08) {
        self.needsResyncAfterSkip = YES;
        [self stopDubbing];
    }

    if (ViSubBool(kPrefDubEnabled) && !self.isVideoPaused && !self.isSpeaking && idx != self.lastSpokenCueIdx && cue.viText.length > 0) {
        self.lastSpokenCueIdx = idx;
        NSString *dubText = ViSubSanitizeTextForDubbing(cue.viText, cue.enText);
        if (dubText.length > 0) {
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
    if (self.speechSynthesizer && (self.speechSynthesizer.isSpeaking || self.speechSynthesizer.isPaused || self.activeUtterance != nil)) {
        self.activeUtterance = nil;
        [self.speechSynthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    }
}

- (void)speakText:(NSString *)text hardDeadline:(NSTimeInterval)hardDeadline fallbackDuration:(NSTimeInterval)fallbackDuration {
    if (!text.length) return;
    self.speakToken += 1;
    NSUInteger token = self.speakToken;
    self.isSpeaking = YES;
    self.activeCueHardDeadline = hardDeadline;
    self.activeCueFallbackDuration = fallbackDuration;

    ViSubVoiceMode mode = ViSubCurrentVoiceMode();
    NSUInteger chunkLimit = (mode == ViSubVoiceModeLinh) ? 320 : 180;
    NSArray<NSString *> *chunks = ViSubSplitTextForTts(text, chunkLimit);
    [self.pendingAudioChunks removeAllObjects];
    [self.pendingAudioChunks addObjectsFromArray:chunks];

    if (mode == ViSubVoiceModeLinh) {
        [self playNextLinhChunkWithToken:token];
    } else {
        [self playNextGoogleTtsChunkWithToken:token retryCount:0];
    }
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

    double requiredRateToFit = MAX(0.20, audioDuration) / chunkWindow;
    double paceAdjustedBase = baseRate * (0.72 + 0.28 * self.detectedSpeakerPace) * videoRate;
    double targetRate = MAX(paceAdjustedBase, requiredRateToFit);

    double entryLag = (self.activeCueStartSec >= 0.0) ? MAX(0.0, nowSec - self.activeCueStartSec) : 0.0;
    BOOL resyncActive = (self.needsResyncAfterSkip || entryLag > 0.18);

    double nextRate;
    if (resyncActive) {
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

- (void)playNextLinhChunkWithToken:(NSUInteger)token {
    if (token != self.speakToken || self.isVideoPaused || !self.pendingAudioChunks.count) {
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    if (self.activeCueHardDeadline > 0.0 && self.lastVideoTime > self.activeCueHardDeadline + 0.12) {
        self.needsResyncAfterSkip = YES;
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    // Chỉ lấy đúng giọng Linh (Nâng cao), không dùng bản compact 1,8 MB
    AVSpeechSynthesisVoice *linhEnhanced = ViSubFindLinhEnhancedVoice();
    if (!linhEnhanced) {
        if (!self.didWarnMissingLinh) {
            self.didWarnMissingLinh = YES;
            [self.overlayView showTemporaryStatus:@"ViSub: Không tìm thấy Linh (Nâng cao) trên iOS" duration:3.0];
        }
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    NSString *chunk = self.pendingAudioChunks.firstObject;
    [self.pendingAudioChunks removeObjectAtIndex:0];

    double estDuration = ViSubEstimateVietnameseDuration(chunk);
    double adaptiveRate = [self computeAdaptiveRateForAudioDuration:estDuration chunkLength:chunk.length];

    AVSpeechUtterance *utterance = [AVSpeechUtterance speechUtteranceWithString:chunk];
    utterance.voice = linhEnhanced;
    utterance.rate = ViSubMapAdaptiveRateToAVSpeechRate(adaptiveRate);
    utterance.volume = 1.0f;
    utterance.pitchMultiplier = 1.0f;
    utterance.preUtteranceDelay = 0.0;
    utterance.postUtteranceDelay = 0.0;
    objc_setAssociatedObject(utterance, kViSubUtteranceTokenKey, @(token), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    [self ensureAudioSessionActive];
    self.activeUtterance = utterance;
    [self.speechSynthesizer speakUtterance:utterance];
}

- (void)playNextGoogleTtsChunkWithToken:(NSUInteger)token retryCount:(NSInteger)retryCount {
    if (token != self.speakToken || self.isVideoPaused || !self.pendingAudioChunks.count) {
        [self finishCurrentSpeechIfMatchingToken:token];
        return;
    }

    if (self.activeCueHardDeadline > 0.0 && self.lastVideoTime > self.activeCueHardDeadline + 0.12) {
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

#pragma mark - AVAudioPlayerDelegate (Google TTS)

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)player;
    (void)flag;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.audioPlayer = nil;
        if (!self.isSpeaking || ViSubCurrentVoiceMode() != ViSubVoiceModeGoogle) return;
        if (self.pendingAudioChunks.count > 0 && !self.isVideoPaused) {
            [self playNextGoogleTtsChunkWithToken:self.speakToken retryCount:0];
        } else {
            [self finishCurrentSpeechIfMatchingToken:self.speakToken];
        }
    });
}

#pragma mark - AVSpeechSynthesizerDelegate (Linh Enhanced iOS)

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer didFinishSpeechUtterance:(AVSpeechUtterance *)utterance {
    (void)synthesizer;
    NSNumber *tokObj = objc_getAssociatedObject(utterance, kViSubUtteranceTokenKey);
    NSUInteger uttToken = tokObj ? tokObj.unsignedIntegerValue : 0;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (uttToken != self.speakToken) return;
        self.activeUtterance = nil;
        if (!self.isSpeaking || ViSubCurrentVoiceMode() != ViSubVoiceModeLinh) return;
        if (self.pendingAudioChunks.count > 0 && !self.isVideoPaused) {
            [self playNextLinhChunkWithToken:self.speakToken];
        } else {
            [self finishCurrentSpeechIfMatchingToken:self.speakToken];
        }
    });
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer didCancelSpeechUtterance:(AVSpeechUtterance *)utterance {
    (void)synthesizer;
    NSNumber *tokObj = objc_getAssociatedObject(utterance, kViSubUtteranceTokenKey);
    NSUInteger uttToken = tokObj ? tokObj.unsignedIntegerValue : 0;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (uttToken != self.speakToken) return;
        self.activeUtterance = nil;
        [self finishCurrentSpeechIfMatchingToken:self.speakToken];
    });
}

@end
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
    if (gViSubInternalVolumeSet) {
        %orig(volume);
        return;
    }
    ViSubRegisterAudioTarget(self, volume);
    float actual = volume * gViSubClipVolumeScale;
    %orig(actual);
}

- (void)enqueueSampleBuffer:(CMSampleBufferRef)sampleBuffer {
    if (!objc_getAssociatedObject(self, kViSubRegisteredAudioKey)) {
        float curVol = 1.0f;
        @try { curVol = self.volume; } @catch (NSException *e) {}
        ViSubRegisterAudioTarget(self, curVol);
        float scale = gViSubClipVolumeScale;
        if (scale < 0.999f) {
            ViSubApplyClipVolumeToTarget(self, scale);
        }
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
    ViSubUpdateShortsHeaderTransform(self);
}

- (void)setFrame:(CGRect)frame {
    %orig;
    ViSubUpdateShortsHeaderTransform(self);
}

- (void)setCenter:(CGPoint)center {
    %orig;
    ViSubUpdateShortsHeaderTransform(self);
}

- (void)didMoveToWindow {
    %orig;
    ViSubUpdateShortsHeaderTransform(self);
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

%hook YTHUDMessageView

- (id)initWithMessage:(id)message dismissHandler:(id)handler {
    @try {
        NSString *text = @"";
        if ([message respondsToSelector:@selector(valueForKey:)]) {
            id t = nil;
            @try { t = [message valueForKey:@"text"]; } @catch (NSException *e) {}
            text = [NSString stringWithFormat:@"%@ %@", t ?: @"", [message description] ?: @""].lowercaseString;
        }
        if ([text containsString:@"đột ngột"] || [text containsString:@"unexpectedly"] || [text containsString:@"crashed"]) {
            return nil;
        }
    } @catch (NSException *e) {}
    return %orig;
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
    dispatch_async(dispatch_get_main_queue(), ^{
        ViSubManager *mgr = [ViSubManager shared];
        NSString *vid = self.contentVideoID;
        if (mgr.activePlayerVC != self || (vid.length && ![vid isEqualToString:mgr.currentVideoID])) {
            [mgr attachToPlayerVC:self];
        }
        [mgr onVideoTimeChanged:t];
    });
}

- (void)potentiallyMutatedSingleVideo:(YTSingleVideoController *)video currentVideoTimeDidChange:(YTSingleVideoTime *)time {
    %orig;
    if (!ViSubIsConfirmedWatchPlayer(self)) return;

    NSTimeInterval t = time ? time.time : 0.0;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViSubManager *mgr = [ViSubManager shared];
        NSString *vid = self.contentVideoID;
        if (mgr.activePlayerVC != self || (vid.length && ![vid isEqualToString:mgr.currentVideoID])) {
            [mgr attachToPlayerVC:self];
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
    if (!ViSubBool(kPrefSubEnabled) && !ViSubBool(kPrefDubEnabled)) return;
    YTPlayerViewController *activeVC = [ViSubManager shared].activePlayerVC;
    if (!activeVC || !activeVC.isViewLoaded || !activeVC.view.window) return;
    UIView *cv = [self respondsToSelector:@selector(captionView)] ? [self captionView] : self.view;
    if (!cv || ![cv isDescendantOfView:activeVC.view]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[ViSubManager shared] handleLiveCaptionView:cv];
    });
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

    [items addObject:makeSwitch(@"Lồng tiếng Tiếng Việt", @"Tự động đọc phụ đề Tiếng Việt bằng giọng Google TTS hoặc Linh (Nâng cao) của iOS", kPrefDubEnabled)];

    YTSettingsSectionItem *voiceItem = [ItemClass itemWithTitle:@"Giọng đọc lồng tiếng"
                                               titleDescription:@"Chuyển nhanh giữa Google TTS và Linh (Nâng cao). Cũng có thể nhấn giữ nút 🔊 trên video (popup 5 giây)."
                                        accessibilityIdentifier:@"ViSubSettingsItem"
                                                detailTextBlock:^NSString *{
        return (ViSubCurrentVoiceMode() == ViSubVoiceModeLinh) ? @"Linh (Nâng cao)" : @"Google TTS";
    }
                                                    selectBlock:^BOOL(YTSettingsCell *cell, NSUInteger idx) {
        (void)cell;
        (void)idx;
        BOOL linhReady = ViSubIsLinhEnhancedAvailable();
        NSString *linhTitle = linhReady ? @"Linh (Nâng cao - iOS 16)" : @"Linh (Nâng cao - Chưa tải)";
        NSString *linhDesc = linhReady
            ? @"Chỉ sử dụng bản Linh (Nâng cao) 133,5 MB, không dùng bản thường 1,8 MB."
            : @"Chưa tìm thấy bản Linh (Nâng cao). Vào Cài đặt → Trợ năng → Nội dung được đọc → Giọng nói → Tiếng Việt → Linh để tải.";

        YTSettingsSectionItem *googleRow = [ItemClass checkmarkItemWithTitle:@"Google TTS (Tích hợp sẵn)"
                                                            titleDescription:@"Giọng đọc trực tuyến mặc định của Google."
                                                                 selectBlock:^BOOL(YTSettingsCell *c, NSUInteger rIdx) {
            (void)c;
            (void)rIdx;
            [[ViSubManager shared] selectVoiceMode:ViSubVoiceModeGoogle];
            [settingsVC reloadData];
            return YES;
        }];

        YTSettingsSectionItem *linhRow = [ItemClass checkmarkItemWithTitle:linhTitle
                                                          titleDescription:linhDesc
                                                               selectBlock:^BOOL(YTSettingsCell *c, NSUInteger rIdx) {
            (void)c;
            (void)rIdx;
            if (!ViSubIsLinhEnhancedAvailable()) {
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Chưa có giọng Linh (Nâng cao)"
                                                                               message:@"ViSub chỉ lấy bản Linh (Nâng cao), không dùng bản thường 1,8 MB. Vui lòng tải bản Nâng cao trong Cài đặt iOS rồi chọn lại."
                                                                        preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:@"Đã hiểu" style:UIAlertActionStyleDefault handler:nil]];
                [settingsVC presentViewController:alert animated:YES completion:nil];
                return NO;
            }
            [[ViSubManager shared] selectVoiceMode:ViSubVoiceModeLinh];
            [settingsVC reloadData];
            return YES;
        }];

        NSUInteger selected = (ViSubCurrentVoiceMode() == ViSubVoiceModeLinh && linhReady) ? 1 : 0;
        UIViewController *picker = [[PickerClass alloc] initWithNavTitle:@"Chọn giọng đọc"
                                                      pickerSectionTitle:nil
                                                                    rows:@[googleRow, linhRow]
                                                       selectedItemIndex:selected
                                                         parentResponder:[self parentResponder]];
        [settingsVC pushViewController:picker];
        return YES;
    }];
    [items addObject:voiceItem];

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
