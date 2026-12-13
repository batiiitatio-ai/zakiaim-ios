#import "unity.h"
#import "il2cpp_api.h"
#import "log.h"
#include <math.h>

static Il2CppClass *cCamera = NULL;
static Il2CppClass *cTransform = NULL;
static Il2CppClass *cComponent = NULL;
static Il2CppClass *cQuaternion = NULL;
static Il2CppClass *cAnimator = NULL;

static void *(*f_camera_main)(void) = NULL;
static ZKVec3 (*f_world_to_screen)(void *, ZKVec3) = NULL;
static ZKVec3 (*f_tr_get_pos)(void *) = NULL;
static void (*f_tr_set_pos)(void *, ZKVec3) = NULL;
static ZKQuat (*f_tr_get_rot)(void *) = NULL;
static void (*f_tr_set_rot)(void *, ZKQuat) = NULL;
static void *(*f_comp_get_tr)(void *) = NULL;
static ZKQuat (*f_q_look_rotation)(ZKVec3, ZKVec3) = NULL;
static ZKQuat (*f_q_slerp)(ZKQuat, ZKQuat, float) = NULL;
static void *(*f_anim_bone)(void *, int) = NULL;

int zk_unity_init(void) {
    if (!zk_can_call_il2cpp()) return 0;
    if (cCamera) return 1;

    cCamera     = zk_class("Camera");
    cTransform  = zk_class("Transform");
    cComponent  = zk_class("Component");
    cQuaternion = zk_class("Quaternion");
    cAnimator   = zk_class("Animator");

    if (!cCamera || !cTransform || !cQuaternion) {
        zk_log(@"Unity: كلاسات ناقصة (Camera=%d Transform=%d Quaternion=%d)",
               cCamera != NULL, cTransform != NULL, cQuaternion != NULL);
        cCamera = cTransform = cQuaternion = NULL;
        return 0;
    }

    *(void **)(&f_camera_main)     = zk_method_ptr(cCamera, "get_main", 0);
    *(void **)(&f_world_to_screen) = zk_method_ptr(cCamera, "WorldToScreenPoint", 1);

    *(void **)(&f_tr_get_pos) = zk_method_ptr(cTransform, "get_position", 0);
    *(void **)(&f_tr_set_pos) = zk_method_ptr(cTransform, "set_position", 1);
    *(void **)(&f_tr_get_rot) = zk_method_ptr(cTransform, "get_rotation", 0);
    *(void **)(&f_tr_set_rot) = zk_method_ptr(cTransform, "set_rotation", 1);

    if (cComponent) *(void **)(&f_comp_get_tr) = zk_method_ptr(cComponent, "get_transform", 0);

    *(void **)(&f_q_look_rotation) = zk_method_ptr(cQuaternion, "LookRotation", 1);
    if (!f_q_look_rotation) *(void **)(&f_q_look_rotation) = zk_method_ptr(cQuaternion, "LookRotation", 2);
    *(void **)(&f_q_slerp) = zk_method_ptr(cQuaternion, "Slerp", 3);

    if (cAnimator) {
        *(void **)(&f_anim_bone) = zk_method_ptr(cAnimator, "GetBoneTransform", 1);
    }

    zk_log(@"Unity: main=%d w2s=%d pos=%d rot=%d slerp=%d bone=%d",
           f_camera_main != NULL, f_world_to_screen != NULL,
           f_tr_get_pos != NULL, f_tr_set_rot != NULL,
           f_q_slerp != NULL, f_anim_bone != NULL);

    return f_camera_main && f_world_to_screen && f_tr_get_pos;
}

void *zk_camera(void) {
    if (!f_camera_main) return NULL;
    return f_camera_main();
}

void *zk_transform_of(void *component) {
    if (!component || !f_comp_get_tr) return NULL;
    return f_comp_get_tr(component);
}

ZKVec3 zk_transform_pos(void *transform) {
    if (!transform || !f_tr_get_pos) return ZKVec3Make(0, 0, 0);
    return f_tr_get_pos(transform);
}

void zk_transform_set_pos(void *transform, ZKVec3 v) {
    if (transform && f_tr_set_pos) f_tr_set_pos(transform, v);
}

ZKQuat zk_transform_rot(void *transform) {
    if (!transform || !f_tr_get_rot) { ZKQuat q = {0, 0, 0, 1}; return q; }
    return f_tr_get_rot(transform);
}

void zk_transform_set_rot(void *transform, ZKQuat q) {
    if (transform && f_tr_set_rot) f_tr_set_rot(transform, q);
}

ZKQuat zk_quat_look_rotation(ZKVec3 forward, ZKVec3 up) {
    ZKQuat out = {0, 0, 0, 1};
    if (f_q_look_rotation) return f_q_look_rotation(forward, up);

    /* fallback: حساب يدوي لو الدالة مش موجودة */
    float len = sqrtf(forward.x * forward.x + forward.y * forward.y + forward.z * forward.z);
    if (len < 0.0001f) return out;
    float fx = forward.x / len, fy = forward.y / len, fz = forward.z / len;
    ZKVec3 right = { up.y * fz - up.z * fy, up.z * fx - up.x * fz, up.x * fy - up.y * fx };
    float rl = sqrtf(right.x * right.x + right.y * right.y + right.z * right.z);
    if (rl < 0.0001f) return out;
    right.x /= rl; right.y /= rl; right.z /= rl;
    ZKVec3 u2 = { fy * right.z - fz * right.y, fz * right.x - fx * right.z, fx * right.y - fy * right.x };
    float m00 = right.x, m01 = u2.x, m02 = fx;
    float m10 = right.y, m11 = u2.y, m12 = fy;
    float m20 = right.z, m21 = u2.z, m22 = fz;
    float trace = m00 + m11 + m22;
    if (trace > 0) {
        float s = sqrtf(trace + 1.0f) * 2.0f;
        out.w = 0.25f * s;
        out.x = (m21 - m12) / s;
        out.y = (m02 - m20) / s;
        out.z = (m10 - m01) / s;
    } else if (m00 > m11 && m00 > m22) {
        float s = sqrtf(1.0f + m00 - m11 - m22) * 2.0f;
        out.w = (m21 - m12) / s;
        out.x = 0.25f * s;
        out.y = (m01 + m10) / s;
        out.z = (m02 + m20) / s;
    } else if (m11 > m22) {
        float s = sqrtf(1.0f + m11 - m00 - m22) * 2.0f;
        out.w = (m02 - m20) / s;
        out.x = (m01 + m10) / s;
        out.y = 0.25f * s;
        out.z = (m12 + m21) / s;
    } else {
        float s = sqrtf(1.0f + m22 - m00 - m11) * 2.0f;
        out.w = (m10 - m01) / s;
        out.x = (m02 + m20) / s;
        out.y = (m12 + m21) / s;
        out.z = 0.25f * s;
    }
    return out;
}

ZKQuat zk_quat_slerp(ZKQuat a, ZKQuat b, float t) {
    if (f_q_slerp) return f_q_slerp(a, b, t);

    float dot = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
    if (dot < 0) { b.x = -b.x; b.y = -b.y; b.z = -b.z; b.w = -b.w; dot = -dot; }
    if (dot > 0.9995f) {
        ZKQuat r = { a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t,
                     a.z + (b.z - a.z) * t, a.w + (b.w - a.w) * t };
        float l = sqrtf(r.x * r.x + r.y * r.y + r.z * r.z + r.w * r.w);
        if (l > 0.00001f) { r.x /= l; r.y /= l; r.z /= l; r.w /= l; }
        return r;
    }
    float theta = acosf(dot);
    float sinTheta = sinf(theta);
    float wa = sinf((1 - t) * theta) / sinTheta;
    float wb = sinf(t * theta) / sinTheta;
    ZKQuat r = { a.x * wa + b.x * wb, a.y * wa + b.y * wb, a.z * wa + b.z * wb, a.w * wa + b.w * wb };
    return r;
}

ZKVec3 zk_world_to_screen(void *camera, ZKVec3 world) {
    if (!camera || !f_world_to_screen) return ZKVec3Make(0, 0, 0);
    return f_world_to_screen(camera, world);
}

void *zk_animator_bone(void *animator, int bone) {
    if (!animator || !f_anim_bone) return NULL;
    return f_anim_bone(animator, bone);
}
