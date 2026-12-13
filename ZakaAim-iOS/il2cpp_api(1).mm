#import "il2cpp_api.h"
#import "log.h"
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach-o/nlist.h>
#include <string.h>
#include <stdio.h>

Il2CppDomain *(*zk_domain_get)(void) = NULL;
const Il2CppAssembly **(*zk_domain_get_assemblies)(Il2CppDomain *, size_t *) = NULL;
Il2CppImage *(*zk_assembly_get_image)(const Il2CppAssembly *) = NULL;
const char *(*zk_image_get_name)(Il2CppImage *) = NULL;
size_t (*zk_image_get_class_count)(const Il2CppImage *) = NULL;
Il2CppClass *(*zk_image_get_class)(const Il2CppImage *, size_t) = NULL;
const char *(*zk_class_get_name)(Il2CppClass *) = NULL;
const char *(*zk_class_get_namespace)(Il2CppClass *) = NULL;
Il2CppClass *(*zk_class_get_parent)(Il2CppClass *) = NULL;
FieldInfo *(*zk_class_get_field_from_name)(Il2CppClass *, const char *) = NULL;
size_t (*zk_field_get_offset)(FieldInfo *) = NULL;
Il2CppType *(*zk_field_get_type)(FieldInfo *) = NULL;
Il2CppClass *(*zk_class_from_type)(const Il2CppType *) = NULL;
MethodInfo *(*zk_class_get_method_from_name)(Il2CppClass *, const char *, int) = NULL;
Il2CppClass *(*zk_object_get_class)(Il2CppObject *) = NULL;
void (*zk_runtime_class_init)(Il2CppClass *) = NULL;
void (*zk_field_static_get_value)(FieldInfo *, void *) = NULL;
int32_t (*zk_array_length)(Il2CppObject *) = NULL;
void *(*zk_array_addr_with_size)(Il2CppArray *, int32_t, uint32_t) = NULL;
Il2CppObject *(*zk_string_new)(const char *) = NULL;
int (*zk_thread_attach)(Il2CppDomain *) = NULL;

#define ZK_ARRAY_DATA_OFFSET 0x20

/* ---------- symbol resolution ---------- */

static void *zk_sym_in_image(const struct mach_header_64 *hdr, const char *want) {
    if (!hdr || hdr->magic != MH_MAGIC_64) return NULL;

    const struct load_command *lc = (const struct load_command *)(hdr + 1);
    const struct symtab_command *symtab = NULL;

    for (uint32_t i = 0; i < hdr->ncmds; i++) {
        if (lc->cmd == LC_SYMTAB) {
            symtab = (const struct symtab_command *)lc;
            break;
        }
        lc = (const struct load_command *)((const uint8_t *)lc + lc->cmdsize);
    }
    if (!symtab) return NULL;

    const struct nlist_64 *syms = (const struct nlist_64 *)((const uint8_t *)hdr + symtab->symoff);
    const char *strs = (const char *)hdr + symtab->stroff;

    for (uint32_t i = 0; i < symtab->nsyms; i++) {
        uint32_t strx = syms[i].n_un.n_strx;
        if (strx == 0) continue;
        const char *nm = strs + strx;
        if (nm[0] == '_') nm++;
        if (strcmp(nm, want) == 0) {
            return (void *)((uint8_t *)hdr + syms[i].n_value);
        }
    }
    return NULL;
}

static void *zk_resolve(const char *name) {
    void *p = dlsym(RTLD_DEFAULT, name);
    if (p) return p;

    char underscored[256];
    snprintf(underscored, sizeof(underscored), "_%s", name);
    p = dlsym(RTLD_DEFAULT, underscored);
    if (p) return p;

    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const struct mach_header_64 *hdr = (const struct mach_header_64 *)_dyld_get_image_header(i);
        if (!hdr || hdr->magic != MH_MAGIC_64) continue;
        p = zk_sym_in_image(hdr, name);
        if (p) return p;
    }
    return NULL;
}

#define ZK_BIND(var, name) do { \
    *(void **)(&var) = zk_resolve(name); \
    if (!var) { zk_log(@"missing symbol: %s", name); return 0; } \
} while (0)

static int g_initState = 0;   /* 0 = لسه، 1 = جاهز، -1 = فشل */

int zk_il2cpp_init(void) {
    if (g_initState != 0) return g_initState == 1;

    ZK_BIND(zk_domain_get, "il2cpp_domain_get");
    ZK_BIND(zk_domain_get_assemblies, "il2cpp_domain_get_assemblies");
    ZK_BIND(zk_assembly_get_image, "il2cpp_assembly_get_image");
    ZK_BIND(zk_image_get_name, "il2cpp_image_get_name");
    ZK_BIND(zk_image_get_class_count, "il2cpp_image_get_class_count");
    ZK_BIND(zk_image_get_class, "il2cpp_image_get_class");
    ZK_BIND(zk_class_get_name, "il2cpp_class_get_name");
    ZK_BIND(zk_class_get_namespace, "il2cpp_class_get_namespace");
    ZK_BIND(zk_class_get_parent, "il2cpp_class_get_parent");
    ZK_BIND(zk_class_get_field_from_name, "il2cpp_class_get_field_from_name");
    ZK_BIND(zk_field_get_offset, "il2cpp_field_get_offset");
    ZK_BIND(zk_field_get_type, "il2cpp_field_get_type");
    ZK_BIND(zk_class_from_type, "il2cpp_class_from_type");
    ZK_BIND(zk_class_get_method_from_name, "il2cpp_class_get_method_from_name");
    ZK_BIND(zk_object_get_class, "il2cpp_object_get_class");
    ZK_BIND(zk_field_static_get_value, "il2cpp_field_static_get_value");
    ZK_BIND(zk_array_length, "il2cpp_array_length");
    ZK_BIND(zk_string_new, "il2cpp_string_new");

    *(void **)(&zk_runtime_class_init) = zk_resolve("il2cpp_runtime_class_init");
    *(void **)(&zk_array_addr_with_size) = zk_resolve("il2cpp_array_addr_with_size");
    *(void **)(&zk_thread_attach) = zk_resolve("il2cpp_thread_attach");

    if (!zk_domain_get()) {
        zk_log(@"il2cpp: domain فاضي (اللعبة لسه محمّلتش)");
        return 0;
    }

    g_initState = 1;
    zk_log(@"il2cpp: ✅ كل الدوال اتلقت");
    return 1;
}

int zk_can_call_il2cpp(void) { return g_initState == 1; }

/* ---------- class cache ---------- */

#define ZK_CACHE_MAX 128
typedef struct { char name[128]; Il2CppClass *klass; } ZKCacheEntry;
static ZKCacheEntry g_cache[ZK_CACHE_MAX];
static int g_cacheCount = 0;

Il2CppClass *zk_class_ns(const char *ns, const char *name) {
    if (!g_initState) return NULL;

    Il2CppDomain *domain = zk_domain_get();
    if (!domain) return NULL;

    size_t asmCount = 0;
    const Il2CppAssembly **asms = zk_domain_get_assemblies(domain, &asmCount);
    if (!asms) return NULL;

    for (size_t i = 0; i < asmCount; i++) {
        Il2CppImage *img = zk_assembly_get_image(asms[i]);
        if (!img) continue;

        if (ns && ns[0]) {
            const char *imgName = zk_image_get_name(img);
            if (!imgName) continue;
            /* اسم الصورة بييجي "Assembly-CSharp.dll" — فبنقارن بالبادئة */
            if (strncmp(imgName, ns, strlen(ns)) != 0) continue;
        }

        size_t classCount = zk_image_get_class_count(img);
        for (size_t c = 0; c < classCount; c++) {
            Il2CppClass *k = zk_image_get_class(img, c);
            if (!k) continue;
            const char *cn = zk_class_get_name(k);
            if (!cn) continue;
            if (strcmp(cn, name) == 0) return k;
        }
    }
    return NULL;
}

Il2CppClass *zk_class(const char *name) {
    if (!name || !name[0]) return NULL;

    for (int i = 0; i < g_cacheCount; i++) {
        if (strcmp(g_cache[i].name, name) == 0) return g_cache[i].klass;
    }

    Il2CppClass *k = zk_class_ns("Assembly-CSharp", name);
    if (!k) k = zk_class_ns(NULL, name);

    if (k && g_cacheCount < ZK_CACHE_MAX) {
        strncpy(g_cache[g_cacheCount].name, name, sizeof(g_cache[0].name) - 1);
        g_cache[g_cacheCount].klass = k;
        g_cacheCount++;
    }
    return k;
}

MethodInfo *zk_method(Il2CppClass *k, const char *name, int argc) {
    if (!k || !name) return NULL;
    return zk_class_get_method_from_name(k, name, argc);
}

void *zk_method_ptr(Il2CppClass *k, const char *name, int argc) {
    MethodInfo *m = zk_method(k, name, argc);
    if (!m) return NULL;
    /* أول حقل في MethodInfo هو methodPointer */
    return *(void **)m;
}

FieldInfo *zk_field(Il2CppClass *k, const char *name) {
    if (!k || !name) return NULL;
    for (Il2CppClass *c = k; c != NULL; c = zk_class_get_parent(c)) {
        FieldInfo *f = zk_class_get_field_from_name(c, name);
        if (f) return f;
    }
    return NULL;
}

size_t zk_field_offset(FieldInfo *f) {
    if (!f || !zk_field_get_offset) return 0;
    return zk_field_get_offset(f);
}

Il2CppClass *zk_field_class(FieldInfo *f) {
    if (!f) return NULL;
    Il2CppType *t = zk_field_get_type(f);
    if (!t) return NULL;
    return zk_class_from_type(t);
}

void *zk_static_obj(FieldInfo *f) {
    if (!f || !zk_field_static_get_value) return NULL;
    void *out = NULL;
    zk_field_static_get_value(f, &out);
    return out;
}

void *zk_array_item(void *array, int index) {
    if (!array) return NULL;
    if (index < 0) return NULL;
    if (zk_array_length && index >= zk_array_length((Il2CppObject *)array)) return NULL;
    void **data = (void **)((uint8_t *)array + ZK_ARRAY_DATA_OFFSET);
    return data[index];
}

int zk_list_count(void *list) {
    if (!list || !zk_object_get_class) return 0;
    Il2CppClass *k = zk_object_get_class((Il2CppObject *)list);
    FieldInfo *sizeField = zk_field(k, "_size");
    if (!sizeField) return 0;
    int32_t n = *(int32_t *)((uint8_t *)list + zk_field_offset(sizeField));
    return n < 0 ? 0 : n;
}

void *zk_list_item(void *list, int index) {
    if (!list) return NULL;
    Il2CppClass *k = zk_object_get_class((Il2CppObject *)list);
    FieldInfo *itemsField = zk_field(k, "_items");
    if (!itemsField) return NULL;
    void *arr = *(void **)((uint8_t *)list + zk_field_offset(itemsField));
    return zk_array_item(arr, index);
}
