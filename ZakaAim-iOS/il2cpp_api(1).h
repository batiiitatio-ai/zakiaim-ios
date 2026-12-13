#ifndef ZK_IL2CPP_API_H
#define ZK_IL2CPP_API_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct Il2CppClass Il2CppClass;
typedef struct Il2CppImage Il2CppImage;
typedef struct Il2CppAssembly Il2CppAssembly;
typedef struct Il2CppDomain Il2CppDomain;
typedef struct MethodInfo MethodInfo;
typedef struct FieldInfo FieldInfo;
typedef struct Il2CppType Il2CppType;
typedef struct Il2CppObject Il2CppObject;
typedef struct Il2CppException Il2CppException;
typedef struct Il2CppString Il2CppString;
typedef struct Il2CppArray Il2CppArray;

/* ---- resolved il2cpp API ---- */
extern Il2CppDomain *(*zk_domain_get)(void);
extern const Il2CppAssembly **(*zk_domain_get_assemblies)(Il2CppDomain *, size_t *);
extern Il2CppImage *(*zk_assembly_get_image)(const Il2CppAssembly *);
extern const char *(*zk_image_get_name)(Il2CppImage *);
extern size_t (*zk_image_get_class_count)(const Il2CppImage *);
extern Il2CppClass *(*zk_image_get_class)(const Il2CppImage *, size_t);
extern const char *(*zk_class_get_name)(Il2CppClass *);
extern const char *(*zk_class_get_namespace)(Il2CppClass *);
extern Il2CppClass *(*zk_class_get_parent)(Il2CppClass *);
extern FieldInfo *(*zk_class_get_field_from_name)(Il2CppClass *, const char *);
extern size_t (*zk_field_get_offset)(FieldInfo *);
extern Il2CppType *(*zk_field_get_type)(FieldInfo *);
extern Il2CppClass *(*zk_class_from_type)(const Il2CppType *);
extern MethodInfo *(*zk_class_get_method_from_name)(Il2CppClass *, const char *, int);
extern Il2CppClass *(*zk_object_get_class)(Il2CppObject *);
extern void (*zk_runtime_class_init)(Il2CppClass *);
extern void (*zk_field_static_get_value)(FieldInfo *, void *);
extern int32_t (*zk_array_length)(Il2CppObject *);
extern void *(*zk_array_addr_with_size)(Il2CppArray *, int32_t, uint32_t);
extern Il2CppObject *(*zk_string_new)(const char *);
extern int (*zk_thread_attach)(Il2CppDomain *);

/* ---- helpers ---- */
int zk_il2cpp_init(void);                                  /* 1 = كل الدوال اتلقت */
Il2CppClass *zk_class(const char *name);                    /* بحث بالاسم في كل الأسماء */
Il2CppClass *zk_class_ns(const char *ns, const char *name);
MethodInfo *zk_method(Il2CppClass *k, const char *name, int argc);
void *zk_method_ptr(Il2CppClass *k, const char *name, int argc);
FieldInfo *zk_field(Il2CppClass *k, const char *name);     /* يدوّر في الأب */
size_t zk_field_offset(FieldInfo *f);
Il2CppClass *zk_field_class(FieldInfo *f);
void *zk_static_obj(FieldInfo *f);                          /* static reference field */
int zk_list_count(void *list);                              /* List<T> */
void *zk_list_item(void *list, int index);
void *zk_array_item(void *array, int index);
int zk_can_call_il2cpp(void);

#ifdef __cplusplus
}
#endif

#endif
