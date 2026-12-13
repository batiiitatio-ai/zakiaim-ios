#ifndef ZAKA_AIM_H
#define ZAKA_AIM_H

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef struct { float x, y, z; } ZKVec3;
typedef struct { float x, y, z, w; } ZKQuat;

static inline ZKVec3 ZKVec3Make(float x, float y, float z) {
    ZKVec3 v; v.x = x; v.y = y; v.z = z; return v;
}

@interface ZKConfig : NSObject
@property (nonatomic, assign) BOOL enabled;        // الماستر
@property (nonatomic, assign) BOOL aimOnTouch;     // يصوّب بس لما تدوس على الشاشة
@property (nonatomic, assign) BOOL drawFOV;        // يرسم دايرة الـ FOV
@property (nonatomic, assign) BOOL drawTarget;     // يرسم مربع على الهدف
@property (nonatomic, assign) float fov;           // نصف قطر الدايرة (نقطة)
@property (nonatomic, assign) float smooth;        // 1 = فوري، 20 = ناعم
@property (nonatomic, assign) int bone;            // 8=Chest 9=Neck 10=Head
@property (nonatomic, assign) float maxDistance;   // أقصى مسافة بالأمتار
@property (nonatomic, assign) int aimMode;         // 0 = كاميرا، 1 = لمس
+ (nonnull instancetype)shared;
- (void)load;
- (void)save;
@end

ZKConfig *_Nonnull ZKConf(void);

#endif
