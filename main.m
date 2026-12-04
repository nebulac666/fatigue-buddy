// Copyright 2026 nebulac666
// SPDX-License-Identifier: Apache-2.0

#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>
#import <QuartzCore/QuartzCore.h>
#import <sqlite3.h>

static double clamp(double value) { return fmin(1, fmax(0, value)); }

@interface Mascot : NSView
@property (nonatomic) double level;
- (void)followYaw:(double)yaw pitch:(double)pitch roll:(double)roll elapsed:(double)elapsed;
- (void)resetPose;
@end

@implementation Mascot {
    NSImage *_sheet;
    double _level, _displayLevel, _lastAnimationTime;
    NSTimer *_expressionTimer;
    double _yaw, _pitch, _roll;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.wantsLayer = YES;
        NSURL *url = [NSBundle.mainBundle URLForResource:@"MascotSheet" withExtension:@"png"];
        _sheet = url ? [[NSImage alloc] initWithContentsOfURL:url] : nil;
        NSBitmapImageRep *pixels = url ? [[NSBitmapImageRep alloc] initWithData:[NSData dataWithContentsOfURL:url]] : nil;
        if (pixels) _sheet.size = NSMakeSize(pixels.pixelsWide, pixels.pixelsHigh);
    }
    return self;
}

- (void)applyPose {
    CATransform3D transform = CATransform3DIdentity;
    transform.m34 = -1.0 / 650;
    transform = CATransform3DRotate(transform, _yaw, 0, 1, 0);
    transform = CATransform3DRotate(transform, _pitch, 1, 0, 0);
    transform = CATransform3DRotate(transform, _roll, 0, 0, 1);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.layer.transform = transform;
    [CATransaction commit];
}

- (void)followYaw:(double)yaw pitch:(double)pitch roll:(double)roll elapsed:(double)elapsed {
    double response = 1 - exp(-fmin(elapsed, 0.25) / 0.20);
    _yaw += (fmax(-0.58, fmin(0.58, yaw)) - _yaw) * response;
    _pitch += (fmax(-0.42, fmin(0.42, pitch)) - _pitch) * response;
    _roll += (fmax(-0.25, fmin(0.25, roll)) - _roll) * response;
    [self applyPose];
}

- (void)resetPose {
    _yaw = _pitch = _roll = 0;
    [self applyPose];
}

@synthesize level = _level;

- (void)setLevel:(double)value {
    _level = clamp(value);
    if (_expressionTimer || fabs(_level - _displayLevel) < 0.001) return;
    _lastAnimationTime = NSProcessInfo.processInfo.systemUptime;
    _expressionTimer = [NSTimer timerWithTimeInterval:1.0/30 target:self
        selector:@selector(advanceExpression:) userInfo:nil repeats:YES];
    [NSRunLoop.mainRunLoop addTimer:_expressionTimer forMode:NSRunLoopCommonModes];
}

- (void)advanceExpression:(NSTimer *)timer {
    double now = NSProcessInfo.processInfo.systemUptime;
    double step = fmin(0.1, now - _lastAnimationTime);
    _lastAnimationTime = now;
    double difference = _level - _displayLevel;
    _displayLevel += fmax(-step, fmin(step, difference));
    if (fabs(_level - _displayLevel) < 0.001) {
        _displayLevel = _level;
        [_expressionTimer invalidate];
        _expressionTimer = nil;
    }
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    if (!_sheet) return;
    NSSize cell = NSMakeSize(_sheet.size.width / 3, _sheet.size.height / 2);
    double position = clamp(_displayLevel) * 5;
    NSUInteger first = (NSUInteger)floor(position);
    NSUInteger second = MIN(first + 1, 5);
    CGFloat blend = position - first;
    NSImage *expression = [[NSImage alloc] initWithSize:cell];
    [expression lockFocus];
    for (NSUInteger i = 0; i < 2; i++) {
        NSUInteger frame = i ? second : first;
        NSRect source = NSMakeRect((frame % 3) * cell.width,
            (1 - frame / 3) * cell.height, cell.width, cell.height);
        [_sheet drawInRect:NSMakeRect(0, 0, cell.width, cell.height) fromRect:source
                 operation:i ? NSCompositingOperationPlusLighter : NSCompositingOperationSourceOver
                  fraction:i ? blend : 1 - blend];
    }
    [expression unlockFocus];
    CGFloat scale = fmin(NSWidth(self.bounds) / cell.width, NSHeight(self.bounds) / cell.height);
    NSSize fitted = NSMakeSize(cell.width * scale, cell.height * scale);
    NSRect rect = NSMakeRect(NSMidX(self.bounds) - fitted.width / 2,
        NSMidY(self.bounds) - fitted.height / 2, fitted.width, fitted.height);
    [expression drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
}
@end

static const double historyDuration = 300;

@interface HistoryChart : NSView
- (void)addValue:(double)value atTime:(double)now;
@end

@implementation HistoryChart {
    NSMutableArray<NSValue *> *_samples;
    double _now;
}

- (void)addValue:(double)value atTime:(double)now {
    if (!_samples) _samples = [NSMutableArray array];
    _now = now;
    if (isfinite(value)) [_samples addObject:[NSValue valueWithPoint:NSMakePoint(now, value)]];
    while (_samples.count && now - _samples.firstObject.pointValue.x > historyDuration) {
        [_samples removeObjectAtIndex:0];
    }
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    NSRect plot = NSMakeRect(42, 28, NSWidth(self.bounds) - 48, NSHeight(self.bounds) - 62);
    [[NSColor.windowBackgroundColor colorWithAlphaComponent:0.92] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:13 yRadius:13] fill];
    NSDictionary *labels = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular],
        NSForegroundColorAttributeName: NSColor.secondaryLabelColor
    };
    [NSColor.separatorColor setStroke];
    for (NSInteger i = 0; i <= 2; i++) {
        CGFloat y = NSMinY(plot) + NSHeight(plot) * i / 2;
        [[NSString stringWithFormat:@"%ld%%", (long)(50*i)]
            drawAtPoint:NSMakePoint(4, y - 7) withAttributes:labels];
        [NSBezierPath strokeLineFromPoint:NSMakePoint(NSMinX(plot), y)
                                 toPoint:NSMakePoint(NSMaxX(plot), y)];
    }
    [@"5 分钟前" drawAtPoint:NSMakePoint(NSMinX(plot), 7) withAttributes:labels];
    [@"现在" drawAtPoint:NSMakePoint(NSMaxX(plot) - 22, 7) withAttributes:labels];

    if (!_samples.count) {
        [@"开启摄像头后记录" drawAtPoint:NSMakePoint(NSMidX(plot) - 44, NSMidY(plot) + 8)
                           withAttributes:labels];
        return;
    }
    NSBezierPath *line = [NSBezierPath bezierPath];
    line.lineWidth = 2;
    [NSColor.controlAccentColor setStroke];
    [NSColor.controlAccentColor setFill];
    double previous = -INFINITY;
    for (NSValue *sample in _samples) {
        NSPoint reading = sample.pointValue;
        CGFloat x = NSMaxX(plot) - (_now - reading.x) * NSWidth(plot) / historyDuration;
        CGFloat y = NSMinY(plot) + reading.y * NSHeight(plot);
        if (reading.x - previous > 7) {
            [line moveToPoint:NSMakePoint(x, y)];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x-1.5, y-1.5, 3, 3)] fill];
        } else {
            [line lineToPoint:NSMakePoint(x, y)];
        }
        previous = reading.x;
    }
    [line stroke];
}
@end

static double ratio(VNFaceLandmarkRegion2D *region, CGRect box, double aspect, double roll) {
    if (region.pointCount < 2 || box.size.width <= 0) return NAN;
    const CGPoint *points = region.normalizedPoints;
    double cosine = cos(roll), sine = sin(roll);
    double x0 = INFINITY, x1 = -INFINITY, y0 = INFINITY, y1 = -INFINITY;
    for (NSUInteger i = 0; i < region.pointCount; i++) {
        double x = points[i].x * box.size.width;
        double y = points[i].y * box.size.height * aspect;
        double horizontal = x * cosine + y * sine;
        double vertical = y * cosine - x * sine;
        x0 = fmin(x0, horizontal);
        x1 = fmax(x1, horizontal);
        y0 = fmin(y0, vertical);
        y1 = fmax(y1, vertical);
    }
    return x1 > x0 ? (y1 - y0) / (x1 - x0) : NAN;
}

static BOOL poseOutsideScoringRange(double yaw, double pitch, double roll,
                                    double neutralPitch, BOOL alreadyPaused) {
    const double radians = M_PI / 180;
    const double margin = alreadyPaused ? 5 * radians : 0;
    return fabs(yaw) > 40 * radians - margin
        || fabs(pitch - neutralPitch) > 35 * radians - margin
        || fabs(pitch) > 47 * radians - margin
        || fabs(roll) > 40 * radians - margin;
}

static double angleCorrection(double yaw, double pitch, double neutralPitch) {
    return cos(yaw) * cos(neutralPitch) / cos(pitch);
}

typedef struct {
    double valid, closed, scoreSeconds, longestClosure, blinkSeconds;
    unsigned slowBlinks, yawns, nods, blinks, prolonged;
} MinuteBucket;

typedef struct {
    MinuteBucket buckets[60];
    long second;
    double closeStart, mouthStart, nodStart;
    BOOL closureCredited, prolongedCounted;
    double neutralPitch;
    BOOL hasNeutralPitch, yawnCounted, nodCounted, continuous;
} FatigueHistory;

typedef struct {
    double closure, closedFraction, evidence, validInterval;
    double longestClosure, blinkSeconds;
    unsigned slowBlinks, yawns, nods, blinks, prolonged;
    BOOL poseAvailable;
} FatigueSignals;

static FatigueSignals observe(FatigueHistory *history, double now, double elapsed,
                             double eyes, double mouth, double pitch) {
    long second = (long)now;
    if (second - history->second >= 60) {
        memset(history->buckets, 0, sizeof(history->buckets));
    } else {
        for (long tick = history->second + 1; tick <= second; tick++) {
            history->buckets[tick % 60] = (MinuteBucket){0};
        }
    }
    history->second = second;
    MinuteBucket *current = &history->buckets[second % 60];
    FatigueSignals result = { .poseAvailable = isfinite(pitch) };
    if (elapsed > 0.4 || !isfinite(eyes)) {
        history->continuous = NO;
        history->closeStart = history->mouthStart = history->nodStart = 0;
        history->yawnCounted = history->nodCounted = NO;
        history->closureCredited = history->prolongedCounted = NO;
    }
    if (!isfinite(eyes)) return result;
    double interval = history->continuous ? elapsed : 0;
    history->continuous = YES;
    current->valid += interval;
    result.validInterval = interval;

    if (eyes >= (history->closeStart > 0 ? 0.65 : 0.8)) {
        if (!history->closeStart) history->closeStart = now;
        result.closure = now - history->closeStart;
        if (result.closure >= 0.4) {
            double begin = history->closureCredited ? now - interval : history->closeStart;
            for (long tick = (long)begin; tick <= second; tick++) {
                history->buckets[tick % 60].closed += fmax(0, fmin(now, tick + 1.0) - fmax(begin, tick));
            }
            history->closureCredited = YES;
            current->longestClosure = fmax(current->longestClosure, result.closure);
            if (result.closure >= 1.5 && !history->prolongedCounted) {
                current->prolonged++;
                history->prolongedCounted = YES;
            }
        }
    } else if (history->closeStart) {
        double duration = now - history->closeStart;
        if (duration >= 0.15 && duration < 1.5) {
            current->blinks++;
            current->blinkSeconds += duration;
            if (duration >= 0.4) current->slowBlinks++;
        }
        history->closeStart = 0;
        history->closureCredited = history->prolongedCounted = NO;
    }

    if (isfinite(mouth) && mouth >= 0.45) {
        if (!history->mouthStart) history->mouthStart = now;
        if (!history->yawnCounted && now - history->mouthStart >= 1.2) {
            current->yawns++;
            history->yawnCounted = YES;
        }
    } else {
        history->mouthStart = 0;
        history->yawnCounted = NO;
    }

    if (!history->hasNeutralPitch && isfinite(pitch) && eyes < 0.25) {
        history->neutralPitch = pitch;
        history->hasNeutralPitch = YES;
    }
    if (history->hasNeutralPitch && isfinite(pitch) && pitch - history->neutralPitch > 0.24) {
        if (!history->nodStart) history->nodStart = now;
        if (!history->nodCounted && now - history->nodStart >= 0.6 && eyes >= 0.4) {
            current->nods++;
            history->nodCounted = YES;
        }
    } else {
        history->nodStart = 0;
        history->nodCounted = NO;
    }

    double valid = 0, closed = 0;
    for (NSUInteger i = 0; i < 60; i++) {
        MinuteBucket bucket = history->buckets[i];
        valid += bucket.valid;
        closed += bucket.closed;
        result.slowBlinks += bucket.slowBlinks;
        result.yawns += bucket.yawns;
        result.nods += bucket.nods;
        result.blinks += bucket.blinks;
        result.blinkSeconds += bucket.blinkSeconds;
        result.prolonged += bucket.prolonged;
        result.longestClosure = fmax(result.longestClosure, bucket.longestClosure);
    }
    result.closedFraction = valid > 0 ? clamp(closed / valid) : 0;
    double closureEvidence = fmax(clamp(closed / fmax(10, valid) / 0.25),
                                  clamp(result.prolonged / 3.0));
    result.evidence = 0.40 * closureEvidence
        + 0.15 * clamp(result.slowBlinks / 8.0)
        + 0.10 * clamp(result.yawns / 3.0)
        + 0.05 * clamp(result.nods / 3.0);
    return result;
}

static double recentFatigue(const FatigueHistory *history, double *coverage) {
    double valid = 0, total = 0;
    for (long offset = 0; offset < 30 && offset <= history->second; offset++) {
        MinuteBucket bucket = history->buckets[(history->second - offset) % 60];
        valid += bucket.valid;
        total += bucket.scoreSeconds;
    }
    *coverage = fmin(30, valid);
    return valid >= 12 ? clamp(total / valid) : NAN;
}

typedef struct {
    double seconds, lastSeen, recoveredThisBreak;
    BOOL wasPresent;
} DeskSession;

static void trackDeskSession(DeskSession *desk, BOOL present, double now, double elapsed) {
    if (!present && desk->lastSeen > 0) {
        const double gracePeriod = 3 * 60;
        double recovery = fmax(0, now - desk->lastSeen - gracePeriod);
        double newlyRecovered = fmax(0, recovery - desk->recoveredThisBreak);
        desk->seconds = fmax(0, desk->seconds - newlyRecovered);
        desk->recoveredThisBreak = recovery;
    }
    if (present) {
        if (desk->wasPresent && elapsed <= 0.4) desk->seconds += elapsed;
        desk->lastSeen = now;
        desk->recoveredThisBreak = 0;
    }
    desk->wasPresent = present;
}

static double deskAdjustment(double fatigue, double deskSeconds) {
    const double weight = 0.15 * clamp((deskSeconds - 30 * 60) / (60 * 60));
    return (1 - fatigue) * weight;
}

typedef struct {
    NSUInteger count;
    BOOL ready;
    double center, offset, slopeAdjustment;
} PersonalCalibration;

static PersonalCalibration fitPersonalCalibration(NSArray<NSDictionary *> *records) {
    PersonalCalibration model = {0};
    double sumX = 0, sumY = 0, sumXX = 0, sumXY = 0;
    double low = 1, high = 0;
    unsigned ratings = 0;
    NSDate *lastAccepted = nil;
    for (NSDictionary *row in records.reverseObjectEnumerator) {
        if (model.count == 60) break;
        NSNumber *camera = row[@"camera"];
        NSDate *date = row[@"date"];
        NSInteger kss = [row[@"kss"] integerValue];
        if (!camera || !date || kss < 1 || kss > 9 || [row[@"coverage"] doubleValue] < 18) continue;
        if (lastAccepted && [lastAccepted timeIntervalSinceDate:date] < 5 * 60) continue;
        lastAccepted = date;
        double x = clamp(camera.doubleValue / 100);
        double y = (kss - 1) / 8.0 - x;
        sumX += x;
        sumY += y;
        sumXX += x*x;
        sumXY += x*y;
        low = fmin(low, x);
        high = fmax(high, x);
        ratings |= 1u << (unsigned)(kss - 1);
        model.count++;
    }

    if (model.count < 8 || high - low < 0.12 || __builtin_popcount(ratings) < 3) return model;
    double n = model.count;
    model.ready = YES;
    model.center = sumX / n;
    model.offset = sumY / (n + 8);
    double covariance = sumXY - sumX * sumY / n;
    double variance = sumXX - sumX * sumX / n;
    model.slopeAdjustment = fmax(-0.5, fmin(0.5, covariance / (variance + 0.25)));
    return model;
}

static double calibrateCameraScore(double raw, PersonalCalibration model) {
    if (!isfinite(raw) || !model.ready) return raw;
    double delta = model.offset + model.slopeAdjustment * (raw - model.center);
    return clamp(raw + fmax(-0.20, fmin(0.20, delta)));
}

static const char *monitorColumns =
    "timestamp_unix,raw_camera_pct,personal_camera_pct,combined_pct,desk_points,"
    "desk_seconds,valid_seconds_30s,closed_fraction_60s,longest_closure_s,"
    "long_closures,slow_blinks,average_blink_ms,yawns,nods,current_frame_valid";

static sqlite3 *openMonitoringHistory(NSURL *url) {
    if (!url) return NULL;
    sqlite3 *db = NULL;
    if (sqlite3_open_v2(url.fileSystemRepresentation, &db,
                       SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, NULL) == SQLITE_OK) {
        sqlite3_busy_timeout(db, 250);
        const char *schema =
            "PRAGMA journal_mode=WAL;"
            "CREATE TABLE IF NOT EXISTS monitoring (id INTEGER PRIMARY KEY,"
            "timestamp_unix REAL NOT NULL, raw_camera_pct REAL, personal_camera_pct REAL,"
            "combined_pct REAL, desk_points REAL, desk_seconds REAL, valid_seconds_30s REAL,"
            "closed_fraction_60s REAL, longest_closure_s REAL, long_closures INTEGER,"
            "slow_blinks INTEGER, average_blink_ms REAL, yawns INTEGER,nods INTEGER,"
            "current_frame_valid INTEGER);"
            "CREATE INDEX IF NOT EXISTS monitoring_time ON monitoring(timestamp_unix);";
        if (sqlite3_exec(db, schema, NULL, NULL, NULL) == SQLITE_OK) return db;
    }
    if (db) sqlite3_close(db);
    return NULL;
}

static sqlite3_int64 saveMonitoringSummary(sqlite3 *db, const double values[15]) {
    if (!db) return 0;
    sqlite3_stmt *statement = NULL;
    if (sqlite3_prepare_v2(db, "INSERT INTO monitoring VALUES "
            "(NULL,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", -1, &statement, NULL) != SQLITE_OK) return 0;
    for (int i = 0; i < 15; i++) {
        if (isfinite(values[i])) sqlite3_bind_double(statement, i + 1, values[i]);
        else sqlite3_bind_null(statement, i + 1);
    }
    sqlite3_int64 row = sqlite3_step(statement) == SQLITE_DONE ? sqlite3_last_insert_rowid(db) : 0;
    sqlite3_finalize(statement);
    return row;
}

static NSDateFormatter *historyTimeFormatter(void) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.timeZone = [NSTimeZone timeZoneWithName:@"Asia/Shanghai"];
    formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    return formatter;
}

static NSString *sleepinessDescription(NSInteger rating) {
    NSArray *labels = @[@"未填写", @"极其清醒", @"非常清醒", @"清醒", @"比较清醒",
        @"既不清醒也不困", @"有些困意", @"困但能自然保持清醒",
        @"困且需要努力保持清醒", @"很困且努力抵抗睡意"];
    return rating >= 1 && rating <= 9 ? labels[rating] : labels[0];
}

static BOOL exportMonitoringHistory(NSURL *source, NSURL *destination) {
    if (!source || !destination || [source.URLByResolvingSymlinksInPath isEqual:destination.URLByResolvingSymlinksInPath]) return NO;
    NSURL *temporary = [destination.URLByDeletingLastPathComponent URLByAppendingPathComponent:
        [NSString stringWithFormat:@".fatigue-export-%@", NSUUID.UUID.UUIDString]];
    sqlite3 *db = NULL;
    sqlite3_stmt *statement = NULL;
    FILE *file = NULL;
    BOOL success = NO;
    if (sqlite3_open_v2(source.fileSystemRepresentation, &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK) {
        sqlite3_busy_timeout(db, 1000);
        NSString *query = [NSString stringWithFormat:@"SELECT id,%s FROM monitoring ORDER BY id", monitorColumns];
        if (sqlite3_prepare_v2(db, query.UTF8String, -1, &statement, NULL) == SQLITE_OK) {
            file = fopen(temporary.fileSystemRepresentation, "wx");
            if (file) {
                // UTF-8 BOM lets Excel identify Chinese text reliably.
                fputs("\xEF\xBB\xBF", file);
                fputs("监测记录编号,记录时间（北京时间UTC+8）,原始摄像头评分（0至100分）,个人校准评分（0至100分）,综合疲惫评分（0至100分）,桌前负荷加分（分）,扣除休息后的桌前负荷（分钟）,近30秒有效画面（秒）,近60秒明显闭眼时间占比（%）,近60秒最长闭眼（秒）,近60秒长闭眼次数（持续至少1.5秒）,近60秒慢眨眼次数（0.4至1.5秒）,近60秒平均眨眼时长（毫秒）,近60秒疑似哈欠次数,近60秒疑似点头次数,当前眼部测量状态\n", file);
                NSDateFormatter *formatter = historyTimeFormatter();
                int status;
                while ((status = sqlite3_step(statement)) == SQLITE_ROW) {
                    for (int column = 0; column < sqlite3_column_count(statement); column++) {
                        NSString *value;
                        if (sqlite3_column_type(statement, column) == SQLITE_NULL) {
                            value = @"未获取";
                        } else if (column == 1) {
                            value = [formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:
                                sqlite3_column_double(statement, column)]];
                        } else if (column == 15) {
                            value = sqlite3_column_int(statement, column)
                                ? @"眼部可测" : @"眼部不可测（参考近期记录）";
                        } else if (column == 0 || column == 10 || column == 11 || column == 13 || column == 14) {
                            value = [NSString stringWithFormat:@"%lld", sqlite3_column_int64(statement, column)];
                        } else {
                            double number = sqlite3_column_double(statement, column);
                            if (column == 6) number /= 60;
                            if (column == 8) number *= 100;
                            value = [NSString stringWithFormat:@"%.2f", number];
                        }
                        fprintf(file, "%s%s", column ? "," : "", value.UTF8String);
                    }
                    fputc('\n', file);
                    if (ferror(file)) break;
                }
                success = status == SQLITE_DONE && !ferror(file);
                if (fclose(file) != 0) success = NO;
            }
        }
    }
    sqlite3_finalize(statement);
    if (db) sqlite3_close(db);
    if (success) success = rename(temporary.fileSystemRepresentation, destination.fileSystemRepresentation) == 0;
    if (!success) [NSFileManager.defaultManager removeItemAtURL:temporary error:nil];
    return success;
}

@interface WidgetWindow : NSWindow
@end

@implementation WidgetWindow
- (BOOL)canBecomeKeyWindow { return YES; }
@end

@interface Dashboard : NSObject <NSApplicationDelegate, NSWindowDelegate, AVCaptureVideoDataOutputSampleBufferDelegate>
@end

@implementation Dashboard {
    NSWindow *_window;
    NSPanel *_settings;
    Mascot *_mascot;
    HistoryChart *_chart;
    double _chartValue;
    NSURL *_monitorURL;
    sqlite3 *_monitorDB;
    sqlite3_int64 _monitorRow, _comparisonMonitorRow;
    NSButton *_exportMonitorButton;
    double _chartFrameTime;
    NSTextField *_reading;
    NSTextField *_widgetReading;
    NSTextField *_signalsLabel;
    NSTextField *_deskLabel;
    NSTextField *_comparisonLabel;
    NSTextField *_personalLabel;
    PersonalCalibration _personalCalibration;
    NSPopUpButton *_sleepinessChoice;
    double _comparisonCoverage, _comparisonDeskPoints, _comparisonRaw;
    NSTextField *_ocularLabel;
    DeskSession _desk;
    double _deskPoints;
    FatigueHistory _history;
    NSTextField *_status;
    NSSlider *_slider;
    NSButton *_button;
    NSButton *_calibrateButton;
    NSButton *_closedButton;
    BOOL _calibrating;
    BOOL _calibratingClosed;
    dispatch_queue_t _queue;
    AVCaptureSession *_session;
    NSUInteger _generation;
    NSUInteger _captureGeneration;
    BOOL _active;
    double _lastTime;
    double _average;
    double _recentScore, _lastSummary, _coverage, _rawSummary;
    double _eyeRecovery;
    double _poseBaseline;
    BOOL _posePaused;
    double _lastBodyCheck;
    BOOL _bodyPresent;
    BOOL _comparisonEstimated;
    struct { double time; double score; } _recent[16];
    NSUInteger _sampleCount;
    double _openBaseline;
    double _closedBaseline;
    double _calibrationStarted;
    NSMutableArray<NSNumber *> *_calibrationSamples;
}

- (NSTextField *)label:(NSString *)title y:(CGFloat)y size:(CGFloat)size {
    NSTextField *label = [NSTextField labelWithString:title];
    label.frame = NSMakeRect(20, y, 330, 28);
    label.alignment = NSTextAlignmentCenter;
    label.font = [NSFont systemFontOfSize:size];
    [_settings.contentView addSubview:label];
    return label;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSURL *iconURL = [NSBundle.mainBundle URLForResource:@"AppIcon" withExtension:@"icns"];
    NSImage *icon = iconURL ? [[NSImage alloc] initWithContentsOfURL:iconURL] : nil;
    if (icon.isValid) NSApp.applicationIconImage = icon;
    _queue = dispatch_queue_create("local.fatiguebuddy.camera", DISPATCH_QUEUE_SERIAL);
    _window = [[WidgetWindow alloc] initWithContentRect:NSMakeRect(0, 0, 246, 302)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    _window.title = @"困困搭档";
    _window.opaque = NO;
    _window.backgroundColor = NSColor.clearColor;
    _window.hasShadow = NO;
    _window.movableByWindowBackground = YES;
    _window.level = NSFloatingWindowLevel;
    _window.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace;

    _mascot = [[Mascot alloc] initWithFrame:NSMakeRect(20, 131, 206, 166)];
    [_window.contentView addSubview:_mascot];
    NSButton *settingsButton = [NSButton buttonWithImage:
        [NSImage imageWithSystemSymbolName:@"gearshape.fill" accessibilityDescription:@"设置"]
        target:self action:@selector(openSettings)];
    settingsButton.bordered = NO;
    settingsButton.contentTintColor = NSColor.systemGrayColor;
    settingsButton.toolTip = @"设置";
    settingsButton.frame = NSMakeRect(192, 272, 25, 25);
    [_window.contentView addSubview:settingsButton];
    NSButton *closeButton = [NSButton buttonWithImage:
        [NSImage imageWithSystemSymbolName:@"xmark.circle.fill" accessibilityDescription:@"关闭困困搭档"]
        target:NSApp action:@selector(terminate:)];
    closeButton.bordered = NO;
    closeButton.contentTintColor = NSColor.systemGrayColor;
    closeButton.toolTip = @"关闭困困搭档";
    closeButton.frame = NSMakeRect(217, 272, 25, 25);
    [_window.contentView addSubview:closeButton];

    _widgetReading = [NSTextField labelWithString:@"综合疲惫度 —"];
    _widgetReading.frame = NSMakeRect(4, 104, 238, 27);
    _widgetReading.alignment = NSTextAlignmentCenter;
    _widgetReading.font = [NSFont monospacedDigitSystemFontOfSize:17 weight:NSFontWeightSemibold];
    _widgetReading.textColor = NSColor.labelColor;
    _chart = [[HistoryChart alloc] initWithFrame:NSMakeRect(4, 4, 238, 127)];
    [_window.contentView addSubview:_chart];
    [_window.contentView addSubview:_widgetReading];

    _settings = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 370, 364)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
        backing:NSBackingStoreBuffered defer:NO];
    _settings.title = @"困困搭档设置";
    _settings.releasedWhenClosed = NO;
    _reading = [self label:@"表情预览 0%" y:323 size:18];
    _slider = [NSSlider sliderWithValue:0 minValue:0 maxValue:1 target:self action:@selector(preview)];
    _slider.frame = NSMakeRect(76, 297, 218, 20);
    _slider.accessibilityLabel = @"表情预览";
    [_settings.contentView addSubview:_slider];
    _status = [self label:@"摄像头已关闭" y:268 size:12];
    _button = [NSButton buttonWithTitle:@"开启摄像头" target:self action:@selector(toggle)];
    _button.frame = NSMakeRect(22, 241, 108, 26);
    [_settings.contentView addSubview:_button];
    _calibrateButton = [NSButton buttonWithTitle:@"校准睁眼" target:self action:@selector(calibrate)];
    _calibrateButton.frame = NSMakeRect(132, 241, 106, 26);
    _calibrateButton.enabled = NO;
    [_settings.contentView addSubview:_calibrateButton];
    _closedButton = [NSButton buttonWithTitle:@"校准闭眼" target:self action:@selector(calibrateClosed)];
    _closedButton.frame = NSMakeRect(240, 241, 108, 26);
    _closedButton.enabled = NO;
    [_settings.contentView addSubview:_closedButton];
    _signalsLabel = [self label:@"开启摄像头后查看检测指标" y:209 size:11];
    _signalsLabel.textColor = NSColor.secondaryLabelColor;
    _ocularLabel = [self label:@"眼部统计与有效画面 —" y:185 size:11];
    _ocularLabel.textColor = NSColor.secondaryLabelColor;
    _deskLabel = [self label:@"桌前负荷 —" y:159 size:12];
    _deskLabel.textColor = NSColor.secondaryLabelColor;
    _personalLabel = [self label:@"" y:133 size:11];
    _personalLabel.textColor = NSColor.secondaryLabelColor;
    [self updatePersonalCalibration:[self sleepinessRecords]];
    _comparisonLabel = [self label:@"KSS 困倦自评（可选）" y:72 size:11];
    _comparisonLabel.textColor = NSColor.secondaryLabelColor;
    _sleepinessChoice = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(20, 101, 192, 27) pullsDown:NO];
    [_sleepinessChoice addItemsWithTitles:@[@"KSS 困倦自评…", @"1 · 极其清醒", @"2 · 非常清醒",
        @"3 · 清醒", @"4 · 比较清醒", @"5 · 既不清醒也不困", @"6 · 有些困意",
        @"7 · 困，但能自然保持清醒", @"8 · 困，需要努力保持清醒", @"9 · 很困，努力抵抗睡意"]];
    _sleepinessChoice.toolTip = @"卡罗林斯卡困倦量表。请选择你此刻的感受。";
    [_settings.contentView addSubview:_sleepinessChoice];
    NSButton *record = [NSButton buttonWithTitle:@"记录" target:self action:@selector(recordSleepiness)];
    record.frame = NSMakeRect(220, 101, 58, 27);
    [_settings.contentView addSubview:record];
    NSButton *export = [NSButton buttonWithTitle:@"导出 CSV" target:self action:@selector(exportSleepiness)];
    export.frame = NSMakeRect(280, 101, 72, 27);
    [_settings.contentView addSubview:export];
    _exportMonitorButton = [NSButton buttonWithTitle:@"导出自动监测历史 CSV"
        target:self action:@selector(exportMonitor)];
    _exportMonitorButton.frame = NSMakeRect(91, 39, 188, 26);
    _exportMonitorButton.enabled = NO;
    [_settings.contentView addSubview:_exportMonitorButton];
    [self label:@"摄像头画面仅在本机处理" y:9 size:11].textColor = NSColor.secondaryLabelColor;

    NSMenu *menu = [NSMenu new];
    NSMenuItem *appItem = [NSMenuItem new];
    [menu addItem:appItem];
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"困困搭档"];
    NSMenuItem *settingsItem = [appMenu addItemWithTitle:@"设置…" action:@selector(openSettings) keyEquivalent:@","];
    settingsItem.target = self;
    [appMenu addItemWithTitle:@"退出困困搭档" action:@selector(terminate:) keyEquivalent:@"q"];
    appItem.submenu = appMenu;
    NSApp.mainMenu = menu;
    _chartValue = NAN;
    [self loadMonitoringHistory];
    NSTimer *chartTimer = [NSTimer timerWithTimeInterval:1 target:self
        selector:@selector(sampleHistory:) userInfo:nil repeats:YES];
    [NSRunLoop.mainRunLoop addTimer:chartTimer forMode:NSRunLoopCommonModes];
    if ([_window setFrameUsingName:@"FatigueWidget"]) {
        [_window setContentSize:NSMakeSize(246, 302)];
    } else {
        [_window center];
    }
    [_window setFrameAutosaveName:@"FatigueWidget"];
    [_window orderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)loadMonitoringHistory {
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *support = [files URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask
                             appropriateForURL:nil create:YES error:nil];
    NSURL *folder = [support URLByAppendingPathComponent:@"FatigueBuddy" isDirectory:YES];
    if (folder && [files createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil]) {
        _monitorURL = [folder URLByAppendingPathComponent:@"monitoring.sqlite"];
    }
    NSURL *url = _monitorURL;
    dispatch_async(_queue, ^{
        self->_monitorDB = openMonitoringHistory(url);
        if (!self->_monitorDB) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_exportMonitorButton.title = @"监测历史存储不可用";
            });
            return;
        }
        double wall = NSDate.date.timeIntervalSince1970;
        NSMutableArray<NSValue *> *recent = [NSMutableArray array];
        sqlite3_stmt *query = NULL;
        if (sqlite3_prepare_v2(self->_monitorDB, "SELECT timestamp_unix,combined_pct FROM monitoring "
                "WHERE timestamp_unix BETWEEN ? AND ? AND combined_pct IS NOT NULL "
                "ORDER BY timestamp_unix,id", -1, &query, NULL) == SQLITE_OK) {
            sqlite3_bind_double(query, 1, wall - historyDuration);
            sqlite3_bind_double(query, 2, wall);
            while (sqlite3_step(query) == SQLITE_ROW) {
                [recent addObject:[NSValue valueWithPoint:
                    NSMakePoint(sqlite3_column_double(query, 0), sqlite3_column_double(query, 1) / 100)]];
            }
        }
        sqlite3_finalize(query);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_exportMonitorButton.enabled = YES;
            double uptime = NSProcessInfo.processInfo.systemUptime;
            double offset = NSDate.date.timeIntervalSince1970 - uptime;
            for (NSValue *value in recent) {
                NSPoint sample = value.pointValue;
                [self->_chart addValue:sample.y atTime:sample.x - offset];
            }
            [self->_chart addValue:NAN atTime:uptime];
        });
    });
}

- (void)exportMonitor {
    NSSavePanel *panel = [NSSavePanel savePanel];
    panel.nameFieldStringValue = @"FatigueBuddy-监测历史.csv";
    [panel beginSheetModalForWindow:_settings completionHandler:^(NSModalResponse result) {
        if (result != NSModalResponseOK) return;
        NSURL *source = self->_monitorURL;
        NSURL *destination = panel.URL;
        self->_exportMonitorButton.enabled = NO;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            BOOL saved = exportMonitoringHistory(source, destination);
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_exportMonitorButton.enabled = YES;
                self->_comparisonLabel.stringValue = saved ? @"监测历史已导出" : @"监测历史导出失败";
            });
        });
    }];
}

- (NSArray<NSDictionary *> *)sleepinessRecords {
    return [NSUserDefaults.standardUserDefaults arrayForKey:@"SleepinessComparisons"] ?: @[];
}

- (void)updatePersonalCalibration:(NSArray<NSDictionary *> *)records {
    PersonalCalibration model = fitPersonalCalibration(records);
    dispatch_async(_queue, ^{ self->_personalCalibration = model; });
    _personalLabel.stringValue = model.ready
        ? [NSString stringWithFormat:@"个人校准已启用 · %lu 条有效配对", (unsigned long)model.count]
        : [NSString stringWithFormat:@"个人校准待积累 · %lu/8 条有效配对", (unsigned long)MIN(model.count, 8)];
    if (!model.ready && model.count >= 8) {
        _personalLabel.stringValue = @"个人校准待积累 · 需要不同困倦程度的记录";
    }
}

- (void)recordSleepiness {
    NSInteger rating = _sleepinessChoice.indexOfSelectedItem;
    if (rating < 1 || rating > 9) {
        _comparisonLabel.stringValue = @"请先选择 1–9 级困倦程度";
        return;
    }
    NSMutableDictionary *row = [@{
        @"date": NSDate.date,
        @"kss": @(rating)
    } mutableCopy];
    double age = NSProcessInfo.processInfo.systemUptime - _chartFrameTime;
    if (_active && !_calibrating && !_comparisonEstimated && age < 1 && isfinite(_chartValue) && isfinite(_comparisonRaw)) {
        row[@"camera"] = @(100 * _comparisonRaw);
        row[@"personalCamera"] = @(100 * clamp(_chartValue - _comparisonDeskPoints));
        row[@"combined"] = @(100 * _chartValue);
        row[@"deskPoints"] = @(100 * _comparisonDeskPoints);
        row[@"coverage"] = @(_comparisonCoverage);
        if (_comparisonMonitorRow > 0) row[@"monitorID"] = @(_comparisonMonitorRow);
    }
    NSMutableArray *records = [[self sleepinessRecords] mutableCopy];
    [records addObject:row];
    [NSUserDefaults.standardUserDefaults setObject:records forKey:@"SleepinessComparisons"];
    [self updatePersonalCalibration:records];
    _comparisonLabel.stringValue = row[@"camera"]
        ? [NSString stringWithFormat:@"已记录 KSS %ld · 原始分 %.0f%% · 共 %lu 条",
            (long)rating, [row[@"camera"] doubleValue], (unsigned long)records.count]
        : [NSString stringWithFormat:@"已记录 KSS %ld · 暂无可配对的摄像头读数", (long)rating];
}

- (void)exportSleepiness {
    NSArray<NSDictionary *> *records = [self sleepinessRecords];
    if (!records.count) {
        _comparisonLabel.stringValue = @"暂无自评记录可导出";
        return;
    }
    NSSavePanel *panel = [NSSavePanel savePanel];
    panel.nameFieldStringValue = @"FatigueBuddy-自评对照.csv";
    [panel beginSheetModalForWindow:_settings completionHandler:^(NSModalResponse result) {
        if (result != NSModalResponseOK) return;
        NSDateFormatter *formatter = historyTimeFormatter();
        NSMutableString *csv = [NSMutableString stringWithString:
            @"\uFEFF自评时间（北京时间UTC+8）,自评困倦等级（KSS1至9）,自评等级含义,关联监测记录编号,原始摄像头评分（0至100分）,个人校准评分（0至100分）,综合疲惫评分（0至100分）,桌前负荷加分（分）,近30秒有效画面（秒）\n"];
        for (NSDictionary *row in records) {
            [csv appendFormat:@"%@,%@,%@", [formatter stringFromDate:row[@"date"]], row[@"kss"],
                sleepinessDescription([row[@"kss"] integerValue])];
            for (NSString *key in @[@"monitorID", @"camera", @"personalCamera", @"combined", @"deskPoints", @"coverage"]) {
                NSNumber *value = row[key];
                if (value && [key isEqualToString:@"monitorID"]) [csv appendFormat:@",%@", value];
                else if (value) [csv appendFormat:@",%.2f", value.doubleValue];
                else [csv appendString:@",未获取"];
            }
            [csv appendString:@"\n"];
        }
        NSError *error = nil;
        BOOL saved = [csv writeToURL:panel.URL atomically:YES encoding:NSUTF8StringEncoding error:&error];
        self->_comparisonLabel.stringValue = saved ? @"自评和摄像头对照已导出" : @"导出失败";
    }];
}

- (void)openSettings {
    if (!_settings.visible) [_settings center];
    [NSApp activateIgnoringOtherApps:YES];
    [_settings makeKeyAndOrderFront:nil];
}

- (void)showLevel:(double)value {
    _mascot.level = isfinite(value) ? value : 0;
    _mascot.alphaValue = isfinite(value) ? 1 : 0.35;
    _mascot.needsDisplay = YES;
    _reading.stringValue = isfinite(value)
        ? [NSString stringWithFormat:@"%@ %.0f%%", _active ? @"综合疲惫度" : @"表情预览", 100*value]
        : @"等待检测";
    _widgetReading.stringValue = _active && isfinite(value) ? _reading.stringValue : @"综合疲惫度 —";
}

- (void)sampleHistory:(NSTimer *)timer {
    double now = NSProcessInfo.processInfo.systemUptime;
    BOOL live = _active && !_calibrating && now - _chartFrameTime < 0.5;
    [_chart addValue:live ? _chartValue : NAN atTime:now];
}

- (void)preview { [self showLevel:_slider.doubleValue]; }

- (void)endCapture:(NSString *)status {
    _generation++;
    _active = NO;
    _chartValue = NAN;
    [_mascot resetPose];
    _signalsLabel.stringValue = @"摄像头已关闭";
    _deskLabel.stringValue = @"桌前负荷 —";
    _ocularLabel.stringValue = @"眼部统计与有效画面 —";
    _calibrating = NO;
    _calibrateButton.enabled = NO;
    _closedButton.enabled = NO;
    dispatch_async(_queue, ^{
        [self->_session stopRunning];
        self->_session = nil;
        self->_calibrationSamples = nil;
    });
    _slider.hidden = NO;
    _button.title = @"开启摄像头";
    _status.stringValue = status;
    [self preview];
}

- (void)toggle {
    if (_active) {
        [self endCapture:@"摄像头已关闭"];
        return;
    }
    _active = YES;
    NSUInteger token = ++_generation;
    _slider.hidden = YES;
    _button.title = @"关闭摄像头";
    _status.stringValue = @"正在开启摄像头…";
    [self showLevel:NAN];
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL allowed) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self->_generation != token) return;
            if (allowed) {
                dispatch_async(self->_queue, ^{ [self startCapture:token]; });
            } else {
                [self endCapture:@"请在「隐私与安全性 → 摄像头」中授权"];
            }
        });
    }];
}

- (void)calibrate { [self beginCalibration:NO]; }
- (void)calibrateClosed { [self beginCalibration:YES]; }

- (void)beginCalibration:(BOOL)closed {
    if (!_active || _calibrating) return;
    _calibrating = YES;
    _chartValue = NAN;
    _calibrateButton.enabled = NO;
    _closedButton.enabled = NO;
    _status.stringValue = closed ? @"请闭眼直到听见提示音" : @"请保持平时坐姿，自然睁眼约 2 秒";
    [self showLevel:NAN];
    dispatch_async(_queue, ^{
        self->_calibratingClosed = closed;
        self->_calibrationStarted = NSProcessInfo.processInfo.systemUptime + 0.4;
        self->_calibrationSamples = [NSMutableArray array];
    });
}

- (void)collectCalibration:(double)eyeRatio atTime:(double)now {
    if (now < _calibrationStarted) return;
    if (isfinite(eyeRatio) && eyeRatio > 0) {
        [_calibrationSamples addObject:@(eyeRatio)];
    }
    if (now - _calibrationStarted < 2) return;

    BOOL closed = _calibratingClosed;
    BOOL success = _calibrationSamples.count >= 8;
    if (success) {
        NSArray<NSNumber *> *sorted = [_calibrationSamples sortedArrayUsingSelector:@selector(compare:)];
        double baseline = sorted[sorted.count / 2].doubleValue;
        if (closed) {
            success = _openBaseline > 0 && baseline <= _openBaseline * 0.93;
            if (success) {
                _closedBaseline = baseline;
                [NSUserDefaults.standardUserDefaults setDouble:baseline forKey:@"ClosedEyeBaseline"];
            }
        } else {
            _openBaseline = baseline;
            [NSUserDefaults.standardUserDefaults setDouble:baseline forKey:@"OpenEyeBaseline"];
            if (_closedBaseline > baseline * 0.93) {
                _closedBaseline = 0;
                [NSUserDefaults.standardUserDefaults removeObjectForKey:@"ClosedEyeBaseline"];
            }
        }
    }
    if (success) {
        _average = 0;
        _sampleCount = 0;
        _history = (FatigueHistory){0};
        _monitorRow = 0;
        _recentScore = NAN;
        _deskPoints = 0;
        _lastSummary = 0;
        _coverage = 0;
        _eyeRecovery = 0;
    }
    BOOL hasOpen = _openBaseline > 0;
    _calibrationSamples = nil;
    NSUInteger token = _captureGeneration;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_generation != token) return;
        self->_calibrating = NO;
        self->_calibrateButton.enabled = YES;
        self->_closedButton.enabled = hasOpen;
        [self showLevel:NAN];
        if (closed) NSBeep();
        if (success) {
            self->_status.stringValue = closed ? @"校准完成：闭眼端点已保存" : @"校准完成：下一步可校准闭眼";
        } else {
            self->_status.stringValue = closed ? @"校准失败，请正对镜头，闭眼直到提示音" : @"校准失败，请正对摄像头重试";
        }
    });
}

- (void)startCapture:(NSUInteger)token {
    AVCaptureSession *session = [AVCaptureSession new];
    AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    AVCaptureDeviceInput *input = device ? [AVCaptureDeviceInput deviceInputWithDevice:device error:nil] : nil;
    AVCaptureVideoDataOutput *output = [AVCaptureVideoDataOutput new];
    if (input && [session canAddInput:input]) {
        [session addInput:input];
        if ([session canSetSessionPreset:AVCaptureSessionPresetMedium]) {
            session.sessionPreset = AVCaptureSessionPresetMedium;
        }
        if ([session canAddOutput:output]) {
            output.alwaysDiscardsLateVideoFrames = YES;
            [output setSampleBufferDelegate:self queue:_queue];
            [session addOutput:output];
            _captureGeneration = token;
            _lastTime = 0;
            _history = (FatigueHistory){0};
            _desk = (DeskSession){0};
            _deskPoints = 0;
            _monitorRow = 0;
            _recentScore = NAN;
            _lastSummary = 0;
            _coverage = 0;
            _poseBaseline = NAN;
            _posePaused = NO;
            _lastBodyCheck = 0;
            _bodyPresent = NO;
            _eyeRecovery = 0;
            _openBaseline = [NSUserDefaults.standardUserDefaults doubleForKey:@"OpenEyeBaseline"];
            _closedBaseline = [NSUserDefaults.standardUserDefaults doubleForKey:@"ClosedEyeBaseline"];
            _average = NAN;
            _sampleCount = 0;
            _session = session;
            [session startRunning];
            if (session.isRunning) return;
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_generation == token) [self endCapture:@"无法启动摄像头"];
    });
}

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)buffer
       fromConnection:(AVCaptureConnection *)connection {
    if (!_session.isRunning) return;
    double now = NSProcessInfo.processInfo.systemUptime;
    double elapsed = now - _lastTime;
    if (elapsed < 0.1) return;
    _lastTime = now;
    CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(buffer);
    if (!pixels) return;
    VNDetectFaceRectanglesRequest *rectangles = [VNDetectFaceRectanglesRequest new];
    rectangles.revision = VNDetectFaceRectanglesRequestRevision3;
    VNDetectFaceLandmarksRequest *request = [VNDetectFaceLandmarksRequest new];
    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pixels options:@{}];
    VNFaceObservation *face = nil;
    double largest = 0;
    if ([handler performRequests:@[rectangles] error:nil]) {
        for (VNFaceObservation *candidate in rectangles.results) {
            CGRect box = candidate.boundingBox;
            double area = box.size.width * box.size.height;
            if (area <= largest) continue;
            face = candidate;
            largest = area;
        }
    }
    BOOL hasFace = face != nil;
    if (!hasFace && now - _lastBodyCheck >= 0.5) {
        VNDetectHumanRectanglesRequest *people = [VNDetectHumanRectanglesRequest new];
        people.upperBodyOnly = YES;
        _bodyPresent = NO;
        if ([handler performRequests:@[people] error:nil]) {
            for (VNHumanObservation *person in people.results) {
                if (person.confidence >= 0.5) {
                    _bodyPresent = YES;
                    break;
                }
            }
        }
        _lastBodyCheck = now;
    }
    if (hasFace) {
        _bodyPresent = YES;
        _lastBodyCheck = now;
    }
    BOOL personPresent = hasFace || (_bodyPresent && now - _lastBodyCheck < 0.7);
    trackDeskSession(&_desk, personPresent, now, elapsed);
    NSNumber *headPitch = face.pitch;
    double yaw = face.yaw.doubleValue;
    double roll = face.roll.doubleValue;
    double pitch = headPitch.doubleValue;
    if (headPitch && fabs(yaw) < 0.20 && fabs(pitch) < 0.35 && !isfinite(_poseBaseline)) {
        _poseBaseline = pitch;
    }
    double neutralPitch = isfinite(_poseBaseline) ? _poseBaseline : 0;
    double relativePitch = headPitch ? pitch - neutralPitch : 0;
    _posePaused = hasFace && poseOutsideScoringRange(yaw, pitch, roll, neutralPitch, _posePaused);
    BOOL poseRejected = _posePaused;
    double correction = poseRejected ? NAN : angleCorrection(yaw, pitch, neutralPitch);
    if (face) {
        request.inputFaceObservations = @[face];
        face = [handler performRequests:@[request] error:nil] ? request.results.firstObject : nil;
    }
    double aspect = (double)CVPixelBufferGetHeight(pixels) / CVPixelBufferGetWidth(pixels);
    double left = ratio(face.landmarks.leftEye, face.boundingBox, aspect, roll);
    double right = ratio(face.landmarks.rightEye, face.boundingBox, aspect, roll);
    double eyeRatio = poseRejected ? NAN : (left + right) * correction / 2;
    if (_calibrationSamples) {
        [self collectCalibration:fabs(yaw) > 0.20 || fabs(relativePitch) > 0.20 ? NAN : eyeRatio atTime:now];
        return;
    }
    FatigueSignals signals;
    if (isfinite(eyeRatio)) {
        double mouth = ratio(face.landmarks.innerLips, face.boundingBox, aspect, roll) * correction;
        double openRatio = _openBaseline > 0 ? _openBaseline * 0.95 : 0.32;
        double closedRatio = _openBaseline > 0 ? _openBaseline * 0.68 : 0.17;
        if (_openBaseline > 0 && _closedBaseline > 0) {
            double span = _openBaseline - _closedBaseline;
            openRatio = _openBaseline - 0.1 * span;
            closedRatio = _closedBaseline + 0.32 * span;
        }
        double eyes = clamp((openRatio - eyeRatio) / (openRatio - closedRatio));
        signals = observe(&_history, now, elapsed, eyes, mouth, headPitch ? pitch : NAN);

        const double confirmationTime = 0.7;
        if (elapsed > 0.4) _sampleCount = 0;
        while (_sampleCount > 1 && now - _recent[1].time >= confirmationTime) {
            _sampleCount--;
            memmove(_recent, _recent + 1, _sampleCount * sizeof(*_recent));
        }
        _recent[_sampleCount].time = now;
        _recent[_sampleCount].score = eyes;
        _sampleCount++;

        // A higher score must persist across the entire confirmation window.
        if (!isfinite(_average)) _average = 0;
        double confirmed = 0;
        if (now - _recent[0].time >= confirmationTime) {
            confirmed = eyes;
            for (NSUInteger i = 0; i < _sampleCount; i++) {
                confirmed = fmin(confirmed, _recent[i].score);
            }
        }
        double duration = clamp((signals.closure - confirmationTime) / (3.0 - confirmationTime));
        double immediate = 0.50 * confirmed + 0.50 * duration;
        double frameTime = elapsed <= 0.4 ? fmin(elapsed, 0.2) : 0;
        // Brief blinks cannot undo recovery because reopening evidence is
        // withdrawn only when the narrower eye state passes confirmation.
        if (eyes < 0.25) {
            _eyeRecovery = fmin(3, _eyeRecovery + frameTime);
        } else if (confirmed >= 0.25) {
            _eyeRecovery = fmax(0, _eyeRecovery - frameTime);
        }
        double historyWeight = 1 - _eyeRecovery / 3;
        double target = immediate + (1 - immediate) * signals.evidence * historyWeight;
        double maxStep = 1.5 * frameTime;
        _average += fmax(-maxStep, fmin(maxStep, target - _average));
        _history.buckets[_history.second % 60].scoreSeconds += _average * signals.validInterval;
    } else {
        if (!poseRejected) _average = NAN;
        _sampleCount = 0;
        signals = observe(&_history, now, elapsed, NAN, NAN, NAN);
    }
    if (now - _lastSummary >= 5) {
        double next = recentFatigue(&_history, &_coverage);
        // Publish the first estimate as soon as enough observations are available.
        if (isfinite(next) || _lastSummary > 0) {
            // Unobservable eyes cannot establish recovery. Continue the
            // desk contribution using the most recent measured baseline.
            if (personPresent && !isfinite(eyeRatio) && isfinite(_rawSummary)) {
                next = _rawSummary;
            }
            _rawSummary = next;
            double personal = calibrateCameraScore(next, _personalCalibration);
            _deskPoints = isfinite(personal) ? deskAdjustment(personal, _desk.seconds) : 0;
            _recentScore = personal + _deskPoints;
            _lastSummary = now;
            double values[] = { NSDate.date.timeIntervalSince1970, 100 * next, 100 * personal,
                100 * _recentScore, isfinite(personal) ? 100 * _deskPoints : NAN,
                _desk.seconds, _coverage,
                isfinite(eyeRatio) ? signals.closedFraction : NAN,
                isfinite(eyeRatio) ? signals.longestClosure : NAN,
                isfinite(eyeRatio) ? signals.prolonged : NAN,
                isfinite(eyeRatio) ? signals.slowBlinks : NAN,
                signals.blinks >= 3 ? 1000 * signals.blinkSeconds / signals.blinks : NAN,
                isfinite(eyeRatio) ? signals.yawns : NAN,
                isfinite(eyeRatio) && signals.poseAvailable ? signals.nods : NAN,
                isfinite(eyeRatio) ? 1 : 0 };
            _monitorRow = saveMonitoringSummary(_monitorDB, values);
        }
    }
    BOOL estimated = personPresent && !isfinite(eyeRatio);
    double value = _recentScore;
    double coverage = _coverage;
    double rawScore = _rawSummary;
    sqlite3_int64 monitorRow = _monitorRow;
    long deskMinutes = (long)(_desk.seconds / 60);
    double deskPoints = _deskPoints;
    BOOL hasOpen = _openBaseline > 0;
    NSUInteger token = _captureGeneration;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_generation != token || self->_calibrating) return;
        self->_calibrateButton.enabled = YES;
        self->_closedButton.enabled = hasOpen;
        self->_chartValue = value;
        self->_chartFrameTime = now;
        self->_comparisonCoverage = coverage;
        self->_comparisonRaw = rawScore;
        self->_comparisonEstimated = estimated;
        self->_comparisonMonitorRow = monitorRow;
        self->_comparisonDeskPoints = deskPoints;
        self->_deskLabel.stringValue = isfinite(value)
            ? [NSString stringWithFormat:@"原始 %.0f%% · 校准后 %.0f%% · 桌前 %ld 分钟 +%.1f 分",
                100 * rawScore, 100 * clamp(value - deskPoints), deskMinutes, deskPoints * 100]
            : [NSString stringWithFormat:@"摄像头 — · 桌前负荷 %ld 分钟", deskMinutes];
        [self->_mascot followYaw:hasFace ? -yaw : 0
                          pitch:hasFace ? relativePitch : 0
                           roll:hasFace ? -roll : 0
                        elapsed:elapsed];
        NSString *blink = signals.blinks >= 3
            ? [NSString stringWithFormat:@"%.0fms", 1000 * signals.blinkSeconds / signals.blinks] : @"—";
        self->_ocularLabel.stringValue = isfinite(eyeRatio)
            ? [NSString stringWithFormat:@"最长闭眼 %.1fs · 长闭眼 %u · 平均眨眼 %@ · 有效 %.0f/30s",
                signals.longestClosure, signals.prolonged, blink, coverage]
            : [NSString stringWithFormat:@"近 30 秒有效画面 %.0f/30s", coverage];
        if (estimated) {
            [self showLevel:value];
            if (isfinite(value)) self->_widgetReading.stringValue =
                [NSString stringWithFormat:@"疲惫度 %.0f%% · 估算", 100 * value];
            self->_status.stringValue = @"仍在桌前 · 沿用近期状态并累计桌前负荷";
            self->_signalsLabel.stringValue = @"眼部暂不可测，等待重新获取有效信号";
            return;
        }
        [self showLevel:value];
        NSString *nods = signals.poseAvailable ? [NSString stringWithFormat:@"%u", signals.nods] : @"—";
        self->_signalsLabel.stringValue = isfinite(value)
            ? [NSString stringWithFormat:@"闭眼 %.1fs · 近 1 分钟 %.0f%% · 慢眨 %u · 哈欠 %u · 点头 %@",
                signals.closure, 100 * signals.closedFraction, signals.slowBlinks, signals.yawns, nods]
            : @"等待有效人脸信号";
        if (!hasFace) {
            self->_status.stringValue = @"暂未看到人脸 · 正在跳过当前画面";
        } else if (!isfinite(value)) {
            self->_status.stringValue = @"正在收集有效画面，至少需要 12 秒";
        } else if (![self->_status.stringValue hasPrefix:@"校准"]) {
            self->_status.stringValue = @"最近 30 秒状态与桌前负荷 · 每 5 秒更新";
        }
    });
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        Dashboard *delegate = [Dashboard new];
        app.delegate = delegate;
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        [app run];
    }
    return 0;
}
