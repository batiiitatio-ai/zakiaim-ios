#import "log.h"
#import <UIKit/UIKit.h>

static NSString *gLogPath = nil;
static dispatch_queue_t gLogQueue = nil;

NSString *zk_log_path(void) {
    if (!gLogPath) {
        NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
        if (!docs) docs = NSTemporaryDirectory();
        gLogPath = [docs stringByAppendingPathComponent:@"zk_log.txt"];
    }
    return gLogPath;
}

static void zk_log_ensure_queue(void) {
    if (!gLogQueue) {
        gLogQueue = dispatch_queue_create("com.zaka.aim.log", DISPATCH_QUEUE_SERIAL);
    }
}

void zk_log(NSString *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);

    NSLog(@"[ZakaAim] %@", msg);

    zk_log_ensure_queue();
    NSString *path = zk_log_path();
    dispatch_async(gLogQueue, ^{
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        df.dateFormat = @"HH:mm:ss.SSS";
        NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [df stringFromDate:[NSDate date]], msg];

        NSFileManager *fm = [NSFileManager defaultManager];
        if (![fm fileExistsAtPath:path]) {
            [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            return;
        }
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) return;
        @try {
            [fh seekToEndOfFile];
            [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
            unsigned long long size = [fh offsetInFile];
            [fh closeFile];
            if (size > 512 * 1024) {
                // rotate: keep it small so Filza opens fast
                NSString *all = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
                if (all.length > 200000) {
                    NSString *cut = [all substringFromIndex:all.length - 150000];
                    [cut writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
                }
            }
        } @catch (__unused NSException *e) {
        }
    });
}

void zk_log_clear(void) {
    zk_log_ensure_queue();
    dispatch_async(gLogQueue, ^{
        [[NSData data] writeToFile:zk_log_path() atomically:YES];
    });
}

NSString *zk_log_tail(NSUInteger maxLines) {
    NSString *all = [NSString stringWithContentsOfFile:zk_log_path() encoding:NSUTF8StringEncoding error:nil];
    if (!all.length) return @"";
    NSArray<NSString *> *lines = [all componentsSeparatedByString:@"\n"];
    if (lines.count <= maxLines) return all;
    NSArray *sub = [lines subarrayWithRange:NSMakeRange(lines.count - maxLines, maxLines)];
    return [sub componentsJoinedByString:@"\n"];
}
