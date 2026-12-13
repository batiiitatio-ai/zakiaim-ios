#ifndef ZK_LOG_H
#define ZK_LOG_H

#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

void zk_log(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
void zk_log_clear(void);
NSString *zk_log_path(void);
NSString *zk_log_tail(NSUInteger maxLines);

#ifdef __cplusplus
}
#endif

#endif
