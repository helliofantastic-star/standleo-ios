// main.mm — StandLeo ESP, полный файл
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include "offsets.h"

typedef struct { float x, y, z; } Vector3;

typedef void* (*il2cpp_domain_get_t)(void);
typedef void** (*il2cpp_domain_get_assemblies_t)(void*, size_t*);
typedef void* (*il2cpp_assembly_get_image_t)(void*);
typedef void* (*il2cpp_class_from_name_t)(void*, const char*, const char*);
typedef void* (*il2cpp_class_get_method_from_name_t)(void*, const char*, int);
typedef void* (*il2cpp_resolve_icall_t)(const char*);
typedef void* (*il2cpp_class_get_field_from_name_t)(void*, const char*);
typedef void* (*il2cpp_field_get_offset_t)(void*);
typedef void* (*il2cpp_runtime_invoke_t)(void*, void*, void**, void**);
typedef void* (*il2cpp_object_new_t)(void*);
typedef void* (*il2cpp_class_get_type_t)(void*);
typedef void* (*il2cpp_type_get_object_t)(void*);

static il2cpp_domain_get_t          p_domain_get;
static il2cpp_domain_get_assemblies_t p_domain_get_assemblies;
static il2cpp_assembly_get_image_t  p_assembly_get_image;
static il2cpp_class_from_name_t     p_class_from_name;
static il2cpp_class_get_method_from_name_t p_method_from_name;
static il2cpp_resolve_icall_t       p_resolve_icall;
static il2cpp_class_get_field_from_name_t p_field_from_name;
static il2cpp_field_get_offset_t    p_field_get_offset;
static il2cpp_runtime_invoke_t      p_runtime_invoke;
static il2cpp_class_get_type_t      p_class_get_type;
static il2cpp_type_get_object_t     p_type_get_object;

static void* g_image = NULL;
static UIWindow *g_overlay = nil;
static void* g_class_pc = NULL;
static void* g_class_pm = NULL;
static void* g_class_cam = NULL;
static void* g_method_get_pos = NULL;
static void* g_method_w2s = NULL;
static void* g_method_find_objects = NULL;
static void* g_method_cam_main = NULL;

static void resolve_il2cpp(void) {
    void* h = dlopen("/usr/lib/libil2cpp.dylib", RTLD_NOW);
    if (!h) h = RTLD_DEFAULT;
    p_domain_get         = (il2cpp_domain_get_t)dlsym(h, "il2cpp_domain_get");
    p_domain_get_assemblies = (il2cpp_domain_get_assemblies_t)dlsym(h, "il2cpp_domain_get_assemblies");
    p_assembly_get_image = (il2cpp_assembly_get_image_t)dlsym(h, "il2cpp_assembly_get_image");
    p_class_from_name    = (il2cpp_class_from_name_t)dlsym(h, "il2cpp_class_from_name");
    p_method_from_name   = (il2cpp_class_get_method_from_name_t)dlsym(h, "il2cpp_class_get_method_from_name");
    p_resolve_icall      = (il2cpp_resolve_icall_t)dlsym(h, "il2cpp_resolve_icall");
    p_field_from_name    = (il2cpp_class_get_field_from_name_t)dlsym(h, "il2cpp_class_get_field_from_name");
    p_field_get_offset   = (il2cpp_field_get_offset_t)dlsym(h, "il2cpp_field_get_offset");
    p_runtime_invoke     = (il2cpp_runtime_invoke_t)dlsym(h, "il2cpp_runtime_invoke");
    p_class_get_type     = (il2cpp_class_get_type_t)dlsym(h, "il2cpp_class_get_type");
    p_type_get_object    = (il2cpp_type_get_object_t)dlsym(h, "il2cpp_type_get_object");
}

static void* find_image(void) {
    void* domain = p_domain_get();
    size_t count = 0;
    void** assemblies = p_domain_get_assemblies(domain, &count);
    for (size_t i = 0; i < count; i++) {
        void* img = p_assembly_get_image(assemblies[i]);
        if (img) return img;
    }
    return NULL;
}

static void* get_class(const char* ns, const char* name) {
    if (!p_class_from_name || !g_image) return NULL;
    return p_class_from_name(g_image, ns, name);
}

static void* get_method(void* cls, const char* name, int argc) {
    if (!p_method_from_name) return NULL;
    return p_method_from_name(cls, name, argc);
}

// --- Найти PlayerManager через FindObjectOfType ---
static void* find_player_manager(void) {
    if (!g_class_pm || !p_method_from_name) return NULL;
    // UnityEngine.Object.FindObjectOfType(Type) — ищем через icall
    void* m = p_resolve_icall ? p_resolve_icall("UnityEngine.Object::FindObjectOfType") : NULL;
    if (!m) return NULL;
    // Это упрощённо; если не сработает — будем искать через PlayerManager статику
    return NULL;
}

// --- Отрисовка ---
static void draw_box(CGRect rect, UIColor *color) {
    UIView *v = [[UIView alloc] initWithFrame:rect];
    v.backgroundColor = [UIColor clearColor];
    v.layer.borderColor = color.CGColor;
    v.layer.borderWidth = 2.0;
    v.userInteractionEnabled = NO;
    [g_overlay addSubview:v];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [v removeFromSuperview]; });
}

// --- Точка входа ---
__attribute__((constructor))
static void init(void) {
    for (int i = 0; i < 200; i++) {
        if (dlsym(RTLD_DEFAULT, "il2cpp_domain_get")) break;
        usleep(50000);
    }
    resolve_il2cpp();
    g_image = find_image();
    g_class_pc = get_class("Axlebolt.Standoff.Player", "PlayerController");
    g_class_pm = get_class("Axlebolt.Standoff.Player", "PlayerManager");
    g_class_cam = get_class("UnityEngine", "Camera");

    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        while (1) {
            usleep(16000);
        }
    });
}
