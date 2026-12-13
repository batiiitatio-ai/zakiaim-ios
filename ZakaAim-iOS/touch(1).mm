#import "touch.h"
#import "log.h"
#import <dlfcn.h>
#import <mach/mach_time.h>

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;

static IOHIDEventRef (*fn_create_finger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t,
                                          uint32_t, uint32_t, Boolean, Boolean, uint32_t) = NULL;
static IOHIDEventSystemClientRef (*fn_client_create)(CFAllocatorRef) = NULL;
static void (*fn_client_dispatch)(IOHIDEventSystemClientRef, IOHIDEventRef) = NULL;
static void (*fn_set_float)(IOHIDEventRef, uint32_t, double) = NULL;

static IOHIDEventSystemClientRef g_client = NULL;
static int g_state = 0;
static dispatch_queue_t g_touchQueue = NULL;

/* IOHIDEventTypes.h: IOHIDEventFieldBase(kIOHIDEventTypeDigitizer) = 0x000B0000 */
#define ZK_FIELD_DIGITIZER_X 0x000B0000u
#define ZK_FIELD_DIGITIZER_Y 0x000B0001u

static void *zk_iokit_sym(const char *name) {
    void *p = dlsym(RTLD_DEFAULT, name);
    if (p) return p;

    static void *iokit = NULL;
    if (!iokit) iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
    if (iokit) {
        p = dlsym(iokit, name);
        if (p) return p;
    }
    return NULL;
}

static uint64_t zk_now_ns(void) {
    static mach_timebase_info_data_t tb = {0, 0};
    if (tb.denom == 0) mach_timebase_info(&tb);
    return mach_absolute_time() * tb.numer / tb.denom;
}

int zk_touch_init(void) {
    if (g_state != 0) return g_state == 1;

    *(void **)(&fn_create_finger)   = zk_iokit_sym("IOHIDEventCreateDigitizerFingerEvent");
    *(void **)(&fn_client_create)   = zk_iokit_sym("IOHIDEventSystemClientCreate");
    *(void **)(&fn_client_dispatch) = zk_iokit_sym("IOHIDEventSystemClientDispatchEvent");
    *(void **)(&fn_set_float)       = zk_iokit_sym("IOHIDEventSetFloatValue");

    if (!fn_create_finger || !fn_client_create || !fn_client_dispatch || !fn_set_float) {
        zk_log(@"Touch: IOKit ناقص (finger=%d client=%d dispatch=%d setFloat=%d)",
               fn_create_finger != NULL, fn_client_create != NULL,
               fn_client_dispatch != NULL, fn_set_float != NULL);
        g_state = -1;
        return 0;
    }

    g_client = fn_client_create(kCFAllocatorDefault);
    if (!g_client) {
        zk_log(@"Touch: فشل إنشاء HID client");
        g_state = -1;
        return 0;
    }

    g_touchQueue = dispatch_queue_create("com.zaka.aim.touch", DISPATCH_QUEUE_SERIAL);
    g_state = 1;
    zk_log(@"Touch: ✅ جاهز");
    return 1;
}

static void zk_post(uint32_t mask, CGPoint p, Boolean touch) {
    if (!g_client) return;
    IOHIDEventRef ev = fn_create_finger(kCFAllocatorDefault, zk_now_ns(), 1, 0, mask,
                                        0, 0, true, touch, 0);
    if (!ev) return;
    fn_set_float(ev, ZK_FIELD_DIGITIZER_X, (double)p.x);
    fn_set_float(ev, ZK_FIELD_DIGITIZER_Y, (double)p.y);
    fn_client_dispatch(g_client, ev);
    CFRelease(ev);
}

void zk_touch_swipe(CGPoint from, CGPoint to, int steps) {
    if (g_state == 0 && !zk_touch_init()) return;
    if (steps < 2) steps = 2;
    if (steps > 40) steps = 40;

    const int total = steps;

    /* السحبة بتتنفّذ على طابور لوحده عشان منجمّدش الفريم */
    dispatch_async(g_touchQueue, ^{
        zk_post(0x01, from, true);                       /* down */
        usleep(2000);
        for (int i = 1; i <= total; i++) {
            float t = (float)i / (float)total;
            CGPoint p = CGPointMake(from.x + (to.x - from.x) * t,
                                    from.y + (to.y - from.y) * t);
            zk_post(0x02, p, true);                      /* move */
            usleep(6000);
        }
        zk_post(0x04, to, false);                        /* up */
    });
}

void zk_touch_tap(CGPoint p) {
    zk_touch_swipe(p, p, 3);
}
