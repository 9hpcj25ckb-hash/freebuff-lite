// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - grid support types and helpers (date headers, search, sections).
// Listing, filtering and grouping run off the main thread (Finder pattern from
// MacStatusBar&Dock; see NOTICE).

#import "OPGridSupport.h"
#import "OPUtil.h"

#pragma mark - Display section

@implementation OPDisplaySection
@end

#pragma mark - Date header

@implementation OPDateHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor blackColor];
    _label = [[UILabel alloc] init];
    _label.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightBold];
    _label.textColor = [UIColor whiteColor];
    _label.adjustsFontSizeToFitWidth = YES;
    _label.minimumScaleFactor = 0.7;
    [self addSubview:_label];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.label.frame = CGRectMake(12.0, self.bounds.size.height - 32.0, self.bounds.size.width - 24.0, 28.0);
}

- (void)prepareForReuse {
    [super prepareForReuse];
    self.label.text = nil;
}

@end

#pragma mark - Search filter (background thread)

static BOOL OPKeywordMatches(PHAsset *asset, NSString *token) {
    PHAssetMediaSubtype subtypes = asset.mediaSubtypes;
    if ([token isEqualToString:@"video"] || [token isEqualToString:@"videos"] ||
        [token isEqualToString:@"movie"] || [token isEqualToString:@"movies"] ||
        [token isEqualToString:@"clip"] || [token isEqualToString:@"clips"]) {
        return asset.mediaType == PHAssetMediaTypeVideo;
    }
    if ([token isEqualToString:@"photo"] || [token isEqualToString:@"photos"] ||
        [token isEqualToString:@"picture"] || [token isEqualToString:@"pictures"] ||
        [token isEqualToString:@"pic"] || [token isEqualToString:@"pics"] ||
        [token isEqualToString:@"image"] || [token isEqualToString:@"images"]) {
        return asset.mediaType == PHAssetMediaTypeImage;
    }
    if ([token isEqualToString:@"favorite"] || [token isEqualToString:@"favorites"] ||
        [token isEqualToString:@"favourite"] || [token isEqualToString:@"favourites"] ||
        [token isEqualToString:@"fav"] || [token isEqualToString:@"favs"]) {
        return asset.isFavorite;
    }
    if ([token isEqualToString:@"live"]) {
        return (subtypes & PHAssetMediaSubtypePhotoLive) != 0;
    }
    if ([token isEqualToString:@"screenshot"] || [token isEqualToString:@"screenshots"]) {
        return (subtypes & PHAssetMediaSubtypePhotoScreenshot) != 0;
    }
    if ([token isEqualToString:@"panorama"] || [token isEqualToString:@"panoramas"] ||
        [token isEqualToString:@"pano"]) {
        return (subtypes & PHAssetMediaSubtypePhotoPanorama) != 0;
    }
    if ([token isEqualToString:@"hdr"]) {
        return (subtypes & PHAssetMediaSubtypePhotoHDR) != 0;
    }
    if ([token isEqualToString:@"slomo"] || [token isEqualToString:@"slowmo"] ||
        [token isEqualToString:@"slow"]) {
        return (subtypes & PHAssetMediaSubtypeVideoHighFrameRate) != 0;
    }
    if ([token isEqualToString:@"timelapse"] || [token isEqualToString:@"lapse"] ||
        [token isEqualToString:@"timelapses"]) {
        return (subtypes & PHAssetMediaSubtypeVideoTimelapse) != 0;
    }
    return NO;
}

static BOOL OPMonthTokenMatches(NSString *token, NSInteger month) {
    if (month < 1 || month > 12) return NO;
    static NSArray<NSString *> *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @[@"january", @"february", @"march", @"april", @"may", @"june",
                  @"july", @"august", @"september", @"october", @"november", @"december",
                  @"jan", @"feb", @"mar", @"apr", @"may", @"jun",
                  @"jul", @"aug", @"sep", @"oct", @"nov", @"dec"];
    });
    NSString *full = names[(NSUInteger)(month - 1)];
    NSString *shortName = names[12 + (NSUInteger)(month - 1)];
    return [full hasPrefix:token] || [shortName hasPrefix:token];
}

// Cheap text search: dates (year, month name/number, day, today, yesterday)
// and common kinds (video, photo, favorite, live, screenshot, panorama, hdr,
// slomo, timelapse). It does not read image contents.
NSArray<PHAsset *> *OPFilterAssets(NSArray<PHAsset *> *assets, NSString *query) {
    NSMutableArray<NSString *> *tokens = [NSMutableArray array];
    NSLocale *locale = [NSLocale currentLocale];
    for (NSString *raw in [query componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]) {
        if (raw.length) [tokens addObject:[raw lowercaseStringWithLocale:locale]];
    }
    if (tokens.count == 0 || assets.count == 0) return assets;

    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *now = [NSDate date];
    NSDateComponents *todayParts = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay)
                                               fromDate:now];
    NSInteger todayKey = todayParts.year * 10000 + todayParts.month * 100 + todayParts.day;
    NSDate *yesterday = [calendar dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:now options:0];
    NSDateComponents *yesterdayParts = yesterday
        ? [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:yesterday]
        : nil;
    NSInteger yesterdayKey = yesterdayParts
        ? (yesterdayParts.year * 10000 + yesterdayParts.month * 100 + yesterdayParts.day)
        : NSNotFound;

    NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
    NSCharacterSet *nonDigits = [digits invertedSet];
    NSMutableArray<PHAsset *> *result = [NSMutableArray array];

    for (PHAsset *asset in assets) {
        @autoreleasepool {
            NSDate *date = asset.creationDate;
            NSDateComponents *parts = nil;
            NSInteger dayKey = NSIntegerMin;
            if (date) {
                parts = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:date];
                dayKey = parts.year * 10000 + parts.month * 100 + parts.day;
            }
            BOOL matchesAll = YES;
            for (NSString *token in tokens) {
                BOOL ok = NO;
                BOOL numeric = ([token rangeOfCharacterFromSet:nonDigits].location == NSNotFound);
                if (numeric) {
                    NSInteger number = token.integerValue;
                    if (parts) {
                        if (token.length == 4) {
                            ok = (number == parts.year);
                        } else if (token.length <= 2) {
                            ok = (number == parts.month || number == parts.day || number == parts.year);
                        } else {
                            ok = (number == parts.year);
                        }
                    }
                } else if ([token isEqualToString:@"today"]) {
                    ok = (dayKey == todayKey);
                } else if ([token isEqualToString:@"yesterday"]) {
                    ok = (yesterdayKey != NSNotFound && dayKey == yesterdayKey);
                } else if (OPKeywordMatches(asset, token)) {
                    ok = YES;
                } else if (parts && OPMonthTokenMatches(token, parts.month)) {
                    ok = YES;
                }
                if (!ok) {
                    matchesAll = NO;
                    break;
                }
            }
            if (matchesAll) [result addObject:asset];
        }
    }
    return result;
}

#pragma mark - Date sections

static NSDateFormatter *OPFixedDateFormatter(NSString *format) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.dateFormat = format;
    return formatter;
}

// "2026", "December 2026" or "30 Dec 2026", as in the Photos app.
static NSString *OPGroupTitle(NSDate *date, OPGroupingMode mode, NSDateFormatter *dayFormatter,
                              NSDateFormatter *monthFormatter, NSDateFormatter *yearFormatter) {
    if (!date) return @"Unknown Date";
    if (mode == OPGroupingModeYears) return [yearFormatter stringFromDate:date];
    if (mode == OPGroupingModeMonths) return [monthFormatter stringFromDate:date];
    return [dayFormatter stringFromDate:date];
}

static NSInteger OPGroupKey(NSDate *date, OPGroupingMode mode, NSCalendar *calendar) {
    if (!date) return NSIntegerMin;
    NSDateComponents *parts = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay)
                                           fromDate:date];
    if (mode == OPGroupingModeYears) return parts.year;
    if (mode == OPGroupingModeMonths) return parts.year * 100 + parts.month;
    return parts.year * 10000 + parts.month * 100 + parts.day;
}

NSArray<OPDisplaySection *> *OPBuildDisplaySections(NSArray<PHAsset *> *flat, OPGroupingMode mode) {
    NSMutableArray<OPDisplaySection *> *sections = [NSMutableArray array];
    if (flat.count == 0) return sections;
    if (mode == OPGroupingModeAll) {
        OPDisplaySection *section = [OPDisplaySection new];
        section.range = NSMakeRange(0, flat.count);
        section.title = @"All Photos";
        section.showsHeader = NO;
        [sections addObject:section];
        return sections;
    }

    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDateFormatter *dayFormatter = OPFixedDateFormatter(@"d MMM yyyy");
    NSDateFormatter *monthFormatter = OPFixedDateFormatter(@"MMMM yyyy");
    NSDateFormatter *yearFormatter = OPFixedDateFormatter(@"yyyy");
    NSUInteger start = 0;
    NSInteger lastKey = NSIntegerMin;
    BOOL haveKey = NO;
    NSString *title = @"";

    for (NSUInteger i = 0; i < flat.count; i++) {
        NSDate *date = flat[i].creationDate;
        NSInteger key = OPGroupKey(date, mode, calendar);
        if (!haveKey) {
            haveKey = YES;
            lastKey = key;
            start = 0;
            title = OPGroupTitle(date, mode, dayFormatter, monthFormatter, yearFormatter);
        } else if (key != lastKey) {
            OPDisplaySection *section = [OPDisplaySection new];
            section.range = NSMakeRange(start, i - start);
            section.title = title ?: @"";
            section.showsHeader = YES;
            [sections addObject:section];
            start = i;
            lastKey = key;
            title = OPGroupTitle(date, mode, dayFormatter, monthFormatter, yearFormatter);
        }
    }
    OPDisplaySection *last = [OPDisplaySection new];
    last.range = NSMakeRange(start, flat.count - start);
    last.title = title ?: @"";
    last.showsHeader = YES;
    [sections addObject:last];
    return sections;
}
