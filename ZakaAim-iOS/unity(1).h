#ifndef ZK_UNITY_H
#define ZK_UNITY_H

#import "ZakaAim.h"

#ifdef __cplusplus
extern "C" {
#endif

int zk_unity_init(void);

void *zk_camera(void);                       /* Camera.main */
void *zk_transform_of(void *component);      /* Component.transform */
ZKVec3 zk_transform_pos(void *transform);
void zk_transform_set_pos(void *transform, ZKVec3 v);
ZKQuat zk_transform_rot(void *transform);
void zk_transform_set_rot(void *transform, ZKQuat q);
ZKQuat zk_quat_look_rotation(ZKVec3 forward, ZKVec3 up);
ZKQuat zk_quat_slerp(ZKQuat a, ZKQuat b, float t);
ZKVec3 zk_world_to_screen(void *camera, ZKVec3 world);
void *zk_animator_bone(void *animator, int bone);   /* Animator.GetBoneTransform */

#ifdef __cplusplus
}
#endif

#endif
