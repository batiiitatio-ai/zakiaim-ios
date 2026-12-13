#import "aimbot.h"
#import "gamenames.h"
#import "il2cpp_api.h"
#import "unity.h"
#import "touch.h"
#import "log.h"
#include <math.h>
#include <string.h>

typedef struct {
    int ready;
    Il2CppClass *manager;
    Il2CppClass *player;
    FieldInfo *localPlayer;
    FieldInfo *allPlayers;
    FieldInfo *team;
    FieldInfo *animator;
    FieldInfo *dead;
    void *(*fnLocalPlayer)(void);
    void *(*fnAllPlayers)(void);
} ZKGame;

static ZKGame g;
static int g_touchActive = 0;
static NSString *g_status = @"لسه محمّلش";
static CGPoint g_lastTarget = {-1000, -1000};
static int g_hasTarget = 0;

static const char *first_existing_class(const char **names) {
    for (int i = 0; names[i]; i++) {
        Il2CppClass *k = zk_class(names[i]);
        if (k) return names[i];
    }
    return NULL;
}

static FieldInfo *first_existing_field(Il2CppClass *k, const char **names) {
    if (!k) return NULL;
    for (int i = 0; names[i]; i++) {
        FieldInfo *f = zk_field(k, names[i]);
        if (f) return f;
    }
    return NULL;
}

int zk_game_resolve(void) {
    if (g.ready) return 1;
    if (!zk_can_call_il2cpp()) return 0;

    memset(&g, 0, sizeof(g));

    const char *managerName = first_existing_class(kManagerClasses);
    if (managerName) g.manager = zk_class(managerName);

    const char *playerName = first_existing_class(kPlayerClasses);
    if (playerName) g.player = zk_class(playerName);

    if (g.manager) {
        g.localPlayer = first_existing_field(g.manager, kLocalPlayerFields);
        g.allPlayers  = first_existing_field(g.manager, kAllPlayersFields);

        if (!g.localPlayer) *(void **)(&g.fnLocalPlayer) = zk_method_ptr(g.manager, "get_LocalPlayer", 0);
        if (!g.allPlayers)  *(void **)(&g.fnAllPlayers)  = zk_method_ptr(g.manager, "get_AllPlayers", 0);
    }

    if (g.player) {
        g.team     = first_existing_field(g.player, kTeamFields);
        g.animator = first_existing_field(g.player, kAnimatorFields);
        g.dead     = first_existing_field(g.player, kDeadFields);
    }

    BOOL ok = (g.localPlayer || g.fnLocalPlayer) && (g.allPlayers || g.fnAllPlayers) && g.player;

    zk_log(@"Game: manager=%s player=%s local=%s all=%s team=%s animator=%s -> %@",
           managerName ?: "?", playerName ?: "?",
           g.localPlayer ? "field" : (g.fnLocalPlayer ? "method" : "MISSING"),
           g.allPlayers ? "field" : (g.fnAllPlayers ? "method" : "MISSING"),
           g.team ? "ok" : "MISSING", g.animator ? "ok" : "MISSING",
           ok ? @"READY" : @"NOT READY");

    g_status = [NSString stringWithFormat:@"%@ / %@\nlocal:%@ all:%@",
                managerName ? [NSString stringWithUTF8String:managerName] : @"?",
                playerName ? [NSString stringWithUTF8String:playerName] : @"?",
                g.localPlayer ? @"✅" : (g.fnLocalPlayer ? @"✅" : @"❌"),
                g.allPlayers ? @"✅" : (g.fnAllPlayers ? @"✅" : @"❌")];

    g.ready = ok ? 1 : 0;
    return g.ready;
}

NSString *zk_game_status(void) { return g_status; }

void *zk_game_local_player(void) {
    if (g.fnLocalPlayer) return g.fnLocalPlayer();
    if (g.localPlayer) return zk_static_obj(g.localPlayer);
    return NULL;
}

static void *players_container(void) {
    if (g.fnAllPlayers) return g.fnAllPlayers();
    if (g.allPlayers) return zk_static_obj(g.allPlayers);
    return NULL;
}

static int players_count(void *container) {
    if (!container) return 0;
    int n = zk_list_count(container);
    if (n > 0) return n;
    if (zk_array_length) {
        int32_t len = zk_array_length((Il2CppObject *)container);
        return len > 0 ? len : 0;
    }
    return 0;
}

static void *players_item(void *container, int i) {
    if (!container) return NULL;
    void *obj = zk_list_item(container, i);
    if (obj) return obj;
    return zk_array_item(container, i);
}

static int player_bone_pos(void *player, int bone, ZKVec3 *out) {
    if (!player) return 0;

    if (g.animator) {
        void *animator = *(void **)((uint8_t *)player + zk_field_offset(g.animator));
        if (animator) {
            void *tr = zk_animator_bone(animator, bone);
            if (tr) {
                *out = zk_transform_pos(tr);
                return 1;
            }
        }
    }

    void *tr = zk_transform_of(player);
    if (!tr) return 0;
    ZKVec3 p = zk_transform_pos(tr);
    p.y += (bone == ZKBoneHead) ? 1.65f : 1.35f;
    *out = p;
    return 1;
}

static int player_team(void *player) {
    if (!g.team) return -1;
    return *(int32_t *)((uint8_t *)player + zk_field_offset(g.team));
}

static int player_dead(void *player) {
    if (!g.dead) return 0;
    uint8_t v = *(uint8_t *)((uint8_t *)player + zk_field_offset(g.dead));
    const char *n = NULL;
    /* مش هنعرف الاسم هنا، فبنعتبر أي قيمة 1 = ميّت (الافتراضي في معظم الألعاب) */
    (void)n;
    return v != 0;
}

static void aim_camera(void *cam, ZKVec3 target) {
    ZKConfig *conf = ZKConf();
    void *tr = zk_transform_of(cam);
    if (!tr) return;

    ZKVec3 cp = zk_transform_pos(tr);
    ZKVec3 dir = ZKVec3Make(target.x - cp.x, target.y - cp.y, target.z - cp.z);
    float len = sqrtf(dir.x * dir.x + dir.y * dir.y + dir.z * dir.z);
    if (len < 0.01f) return;

    ZKQuat want = zk_quat_look_rotation(dir, ZKVec3Make(0, 1, 0));
    ZKQuat cur = zk_transform_rot(tr);
    float t = 1.0f / fmaxf(1.0f, conf.smooth);
    if (t > 1.0f) t = 1.0f;
    ZKQuat next = zk_quat_slerp(cur, want, t);
    zk_transform_set_rot(tr, next);
}

static void aim_touch(CGPoint targetScreen) {
    CGSize size = [UIScreen mainScreen].bounds.size;
    CGPoint from = CGPointMake(size.width * 0.5f, size.height * 0.5f);
    CGPoint to = from;
    to.x += (targetScreen.x - from.x) * 0.9f;
    to.y += (targetScreen.y - from.y) * 0.9f;

    int steps = (int)fmaxf(3.0f, ZKConf().smooth);
    zk_touch_swipe(from, to, steps);
}

int zk_game_target_screen(CGPoint *out) {
    if (!g_hasTarget) return 0;
    if (out) *out = g_lastTarget;
    return 1;
}

void zk_game_set_touch_active(int active) {
    g_touchActive = active;
}

void zk_game_tick(void) {
    ZKConfig *conf = ZKConf();
    if (!conf.enabled) { g_hasTarget = 0; return; }
    if (!g.ready && !zk_game_resolve()) return;
    if (conf.aimOnTouch && !g_touchActive) { g_hasTarget = 0; return; }
    if (conf.aimMode == 1 && !g_touchActive) { g_hasTarget = 0; return; }

    void *cam = zk_camera();
    if (!cam) return;

    void *local = zk_game_local_player();
    void *container = players_container();
    int count = players_count(container);
    if (!local || count <= 0 || count > 512) { g_hasTarget = 0; return; }

    ZKVec3 localPos = ZKVec3Make(0, 0, 0);
    void *localTr = zk_transform_of(local);
    if (localTr) localPos = zk_transform_pos(localTr);

    int localTeam = player_team(local);
    CGSize size = [UIScreen mainScreen].bounds.size;
    CGPoint center = CGPointMake(size.width * 0.5f, size.height * 0.5f);

    float bestScore = 1e12f;
    ZKVec3 bestWorld = ZKVec3Make(0, 0, 0);
    CGPoint bestPoint = CGPointMake(0, 0);
    BOOL found = NO;

    for (int i = 0; i < count; i++) {
        void *p = players_item(container, i);
        if (!p || p == local) continue;
        if (player_dead(p)) continue;

        int t = player_team(p);
        if (localTeam >= 0 && t == localTeam) continue;

        ZKVec3 bone;
        if (!player_bone_pos(p, conf.bone, &bone)) continue;

        float dx = bone.x - localPos.x, dy = bone.y - localPos.y, dz = bone.z - localPos.z;
        float dist = sqrtf(dx * dx + dy * dy + dz * dz);
        if (dist > conf.maxDistance || dist < 0.5f) continue;

        ZKVec3 sp = zk_world_to_screen(cam, bone);
        if (sp.z <= 0.1f) continue;

        /* Unity: y من تحت لفوق، والشاشة من فوق لتحت */
        CGPoint pt = CGPointMake(sp.x, size.height - sp.y);
        float ddx = pt.x - center.x, ddy = pt.y - center.y;
        float screenDist = sqrtf(ddx * ddx + ddy * ddy);

        if (screenDist > conf.fov) continue;
        if (screenDist < bestScore) {
            bestScore = screenDist;
            bestWorld = bone;
            bestPoint = pt;
            found = YES;
        }
    }

    if (!found) { g_hasTarget = 0; return; }

    g_hasTarget = 1;
    g_lastTarget = bestPoint;

    if (conf.aimMode == 1) aim_touch(bestPoint);
    else aim_camera(cam, bestWorld);
}
