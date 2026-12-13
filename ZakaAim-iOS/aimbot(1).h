#ifndef ZK_AIMBOT_H
#define ZK_AIMBOT_H

#import "ZakaAim.h"

#ifdef __cplusplus
extern "C" {
#endif

int  zk_game_resolve(void);          /* 1 = لقى الكلاسات والحقول */
void zk_game_tick(void);             /* بتتنادى كل فريم */
void zk_game_set_touch_active(int active);
void *zk_game_local_player(void);
int  zk_game_target_screen(CGPoint *out);   /* آخر هدف اتصوّب عليه (لرسم النقطة) */
NSString *zk_game_status(void);      /* سطر الحالة اللي بيظهر في القائمة */

#ifdef __cplusplus
}
#endif

#endif
