// main.mm — StandLeo ESP, часть 1: каркас
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include "offsets.h"

// il2cpp API — берём из UnityFramework в рантайме
typedef void* (*il2cpp_domain_get_t)(void);
typedef void** (*il2cpp_domain_get_assemblies_t)(void*, size_t*);
typedef void* (*il2cpp_assembly_get_image_t)(void*);
typedef void* (*il2cpp_class_from_name_t)(void*, const char*, const char*);
typedef void* (*il2cpp_class_get_method_from_name_t)(void*, const char*, int);
typedef void* (*il2cpp_resolve_icall_t)(const char*);
typedef void* (*il2cpp_class_get_field_from_name_t)(void*, const char*);
typedef void* (*il2cpp_field_get_offset_t)(void*);
typedef void* (*il2cpp_object_new_t)(void*);
typedef void* (*il2cpp_runtime_invoke_t)(void*, void*, void**, void**);

static il2cpp_domain_get_t          p_domain_get;
static il2cpp_domain_get_assemblies_t p_domain_get_assemblies;
static il2cpp_assembly_get_image_t  p_assembly_get_image;
static il2cpp_class_from_name_t     p_class_from_name;
static il2cpp_class_get_method_from_name_t p_method_from_name;
static il2cpp_resolve_icall_t       p_resolve_icall;
static il2cpp_class_get_field_from_name_t p_field_from_name;
static il2cpp_field_get_offset_t    p_field_get_offset;
static il2cpp_runtime_invoke_t      p_runtime_invoke;

static void* g_image = NULL; // UnityFramework image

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
}

static void* find_image(const char* name) {
    if (!p_domain_get) return NULL;
    void* domain = p_domain_get();
    size_t count = 0;
    void** assemblies = p_domain_get_assemblies(domain, &count);
    for (size_t i = 0; i < count; i++) {
        void* img = p_assembly_get_image(assemblies[i]);
        // имя образа проверяем через il2cpp_image_get_name, если нужно
        // для простоты берём первый
        if (img) return img;
    }
    return NULL;
}

// Вызов метода с возвратом Vector3 (через icall проще)
static void* resolve_transform_get_position(void) {
    return p_resolve_icall ? p_resolve_icall("UnityEngine.Transform::get_position") : NULL;
}

static void* resolve_world_to_screen(void) {
    return p_resolve_icall ? p_resolve_icall("UnityEngine.Camera::WorldToScreenPoint_Injected") : NULL;
}

__attribute__((constructor))
static void init(void) {
    // ждём, пока UnityFramework загрузится
    for (int i = 0; i < 200; i++) {
        if (dlopen("/usr/lib/libil2cpp.dylib", RTLD_NOW) || dlsym(RTLD_DEFAULT, "il2cpp_domain_get")) break;
        usleep(50000);
    }
    resolve_il2cpp();
    g_image = find_image("Assembly-CSharp.dll");
    // запускаем цикл ESP в фоне
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        while (1) {
            // тут будет вызов tick() — добавим в части 2
            usleep(16000); // ~60 fps
        }
    });
}
