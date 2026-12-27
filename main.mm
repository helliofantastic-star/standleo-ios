// main.mm — StandLeo ESP, финальный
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
typedef void* (*il2cpp_class_get_type_t)(void*);
typedef void* (*il2cpp_type_get_object_t)(void*);
typedef void* (*il2cpp_field_get_value_t)(void*, void*, void*);
typedef int   (*il2cpp_array_length_t)(void*);
typedef void* (*il2cpp_value_box_t)(void*, void*);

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
static il2cpp_field_get_value_t     p_field_get_value;
static il2cpp_array_length_t        p_array_length;
static il2cpp_value_box_t           p_value_box;

static void* g_image = NULL;
static UIWindow *g_overlay = nil;
static void* g_class_pc = NULL;
static void* g_class_pm = NULL;
static void* g_class_cam = NULL;
static void* g_class_dict = NULL;
static void* g_class_transform = NULL;
static void* g_class_vector3 = NULL;
static void* g_method_get_pos = NULL;
static void* g_method_w2s = NULL;
static void* g_method_cam_main = NULL;
static bool g_ready = false;

static void resolve_il2cpp(void) {
    void* h = RTLD_DEFAULT;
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
    p_field_get_value    = (il2cpp_field_get_value_t)dlsym(h, "il2cpp_field_get_value");
    p_array_length       = (il2cpp_array_length_t)dlsym(h, "il2cpp_array_length");
    p_value_box          = (il2cpp_value_box_t)dlsym(h, "il2cpp_value_box");
}

static bool il2cpp_ready(void) {
    return p_domain_get && p_domain_get_assemblies &&
           p_assembly_get_image && p_class_from_name;
}

static void* find_image(void) {
    if (!il2cpp_ready()) return NULL;
    void* domain = p_domain_get();
    if (!domain) return NULL;
    size_t count = 0;
    void** assemblies = p_domain_get_assemblies(domain, &count);
    if (!assemblies) return NULL;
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

static void* get_field_value(void* obj, void* cls, const char* fieldName) {
    if (!p_field_from_name || !p_field_get_value || !obj || !cls) return NULL;
    void* f = p_field_from_name(cls, fieldName);
    if (!f) return NULL;
    void* val = NULL;
    p_field_get_value(obj, f, &val);
    return val;
}

static void* find_player_manager(void) {
    if (!g_class_pm || !p_type_get_object || !p_class_get_type || !g_class_cam) return NULL;
    void* type = p_type_get_object(p_class_get_type(g_class_pm));
    if (!type) return NULL;
    void* m = p_method_from_name(g_class_cam, "FindObjectOfType", 1);
    if (!m) return NULL;
    void* args[1] = { type };
    void* exc = NULL;
    void* res = p_runtime_invoke(m, NULL, args, &exc);
    if (exc) return NULL;
    return res;
}

// --- Получить позицию Transform ---
static Vector3 get_transform_pos(void* transform) {
    Vector3 v = {0, 0, 0};
    if (!transform || !g_method_get_pos || !p_runtime_invoke) return v;
    void* exc = NULL;
    void* boxed = p_runtime_invoke(g_method_get_pos, transform, NULL, &exc);
    if (exc || !boxed) return v;
    // boxed Vector3: заголовок Il2CppObject + 3 float
    float* f = (float*)((char*)boxed + 0x10);
    v.x = f[0]; v.y = f[1]; v.z = f[2];
    return v;
}

// --- WorldToScreenPoint ---
static Vector3 world_to_screen(void* camera, Vector3 worldPos) {
    Vector3 out = {0, 0, 0};
    if (!camera || !g_method_w2s || !p_runtime_invoke || !p_value_box || !g_class_vector3) return out;
    void* boxedIn = p_value_box(g_class_vector3, &worldPos);
    if (!boxedIn) return out;
    void* args[1] = { boxedIn };
    void* exc = NULL;
    void* boxedOut = p_runtime_invoke(g_method_w2s, camera, args, &exc);
    if (exc || !boxedOut) return out;
    float* f = (float*)((char*)boxedOut + 0x10);
    out.x = f[0]; out.y = f[1]; out.z = f[2];
    return out;
}

// --- Главная камера ---
static void* get_main_camera(void) {
    if (!g_method_cam_main || !p_runtime_invoke) return NULL;
    void* exc = NULL;
    void* cam = p_runtime_invoke(g_method_cam_main, NULL, NULL, &exc);
    if (exc) return NULL;
    return cam;
}

static void setup_overlay(void) {
    if (g_overlay) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_overlay) return;
        g_overlay = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        g_overlay.windowLevel = UIWindowLevelAlert + 1;
        g_overlay.backgroundColor = [UIColor clearColor];
        g_overlay.userInteractionEnabled = NO;
        [g_overlay makeKeyAndVisible];
    });
}

static void draw_box(CGRect rect, UIColor *color) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *v = [[UIView alloc] initWithFrame:rect];
        v.backgroundColor = [UIColor clearColor];
        v.layer.borderColor = color.CGColor;
        v.layer.borderWidth = 2.0;
        v.userInteractionEnabled = NO;
        [g_overlay addSubview:v];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [v removeFromSuperview]; });
    });
}

static void tick(void) {
    if (!g_ready) return;
    setup_overlay();
    void* cam = get_main_camera();
    if (!cam) return;
    void* pm = find_player_manager();
    if (!pm) return;
    void* dict = (void*)((char*)pm + OFF_PM_PLAYER_BY_ID);
    if (!dict) return;
    void* entries = get_field_value(dict, g_class_dict, "_entries");
    void* countObj = get_field_value(dict, g_class_dict, "_count");
    if (!entries || !countObj) return;
    int count = *(int*)countObj;
    if (count <= 0 || count > 256) return;
    char* data = (char*)entries + 0x20;
    for (int i = 0; i < count; i++) {
        char* entry = data + i * 0x18;
        void* pc = *(void**)(entry + 0x10);
        if (!pc) continue;
        bool isMine = *(bool*)((char*)pc + 0x48);
        if (isMine) continue;
        void* biped = *(void**)((char*)pc + 0x30);
        if (!biped) continue;
        void* headTransform = *(void**)((char*)biped + 0x18);
        if (!headTransform) continue;
        Vector3 headWorld = get_transform_pos(headTransform);
        if (headWorld.z == 0 && headWorld.x == 0) continue;
        Vector3 screen = world_to_screen(cam, headWorld);
        if (screen.z < 0) continue; // позади камеры
        if (screen.x < 0 || screen.x > 10000 || screen.y < 0 || screen.y > 10000) continue;
        CGRect box = CGRectMake(screen.x - 20, screen.y - 40, 40, 80);
        draw_box(box, [UIColor redColor]);
    }
}

static void start_worker(void) {
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        for (int i = 0; i < 600; i++) {
            if (dlsym(RTLD_DEFAULT, "il2cpp_domain_get")) break;
            usleep(50000);
        }
        resolve_il2cpp();
        if (!il2cpp_ready()) return;
        for (int i = 0; i < 600; i++) {
            g_image = find_image();
            if (g_image) break;
            usleep(100000);
        }
        if (!g_image) return;
        g_class_pc = get_class("Axlebolt.Standoff.Player", "PlayerController");
        g_class_pm = get_class("Axlebolt.Standoff.Player", "PlayerManager");
        g_class_cam = get_class("UnityEngine", "Camera");
        g_class_dict = get_class("System.Collections.Generic", "Dictionary`2");
        g_class_transform = get_class("UnityEngine", "Transform");
        g_class_vector3 = get_class("UnityEngine", "Vector3");

        g_method_get_pos = p_method_from_name(g_class_transform, "get_position", 0);
        g_method_w2s = p_method_from_name(g_class_cam, "WorldToScreenPoint", 1);
        g_method_cam_main = p_method_from_name(g_class_cam, "get_main", 0);

        sleep(5);
        g_ready = true;
        while (1) {
            tick();
            usleep(16000);
        }
    });
}

__attribute__((constructor))
static void init(void) {
    [[NSNotificationCenter defaultCenter]
        addObserverForName:UIApplicationDidFinishLaunchingNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            start_worker();
        });
    }];
}
