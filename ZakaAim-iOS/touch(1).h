#ifndef ZK_TOUCH_H
#define ZK_TOUCH_H

#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

int  zk_touch_init(void);                                  /* 1 = الـ IOKit شغال */
void zk_touch_swipe(CGPoint from, CGPoint to, int steps);  /* سحبة لمس حقيقية */
void zk_touch_tap(CGPoint p);

#ifdef __cplusplus
}
#endif

#endif
