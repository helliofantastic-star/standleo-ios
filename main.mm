#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include <sys/sysctl.h>
#include "offsets.h"
#include "fishhook.h"

typedef struct { float x, y, z; } Vector3;
typedef void* (*dom_get_t)(void);
typedef void** (*dom_asm_t)(void*, size_t*);
typedef void* (*asm_img_t)(void*);
typedef void* (*cls_name_t)(void*, const char*, const char*);
typedef void* (*mth_name_t)(void*, const char*, int);
typedef void* (*r_inv_t)(void*, void*, void**, void**);
typedef void* (*cls_type_t)(void*);
typedef void* (*type_obj_t)(void*);
typedef void* (*fld_val_t)(void*, void*, void*);
typedef void* (*val_box_t)(void*, void*);

static dom_get_t p_dom; static dom_asm_t p_asm; static asm_img_t p_img;
static cls_name_t p_cls; static mth_name_t p_mth; static r_inv_t p_inv;
static cls_type_t p_ctype; static type_obj_t p_tobj; static fld_val_t p_fval;
static val_box_t p_vbox;

static void *g_img = NULL, *g_pc = NULL, *g_pm = NULL, *g_cam = NULL;
static void *g_dict = NULL, *g_tr = NULL, *g_v3 = NULL;
static void *g_mpos = NULL, *g_mw2s = NULL, *g_mmain = NULL;
static UIWindow *g_win = nil;
static bool g_ok = false;

static uint32_t (*orig_cnt)(void);
static const char* (*orig_name)(uint32_t);
static int (*orig_sysctl)(int*, u_int, void*, size_t*, void*, size_t);

static uint32_t hook_cnt(void) {
    uint32_t c = orig_cnt ? orig_cnt() : 0;
    return c > 0 ? c - 1 : 0;
}
static const char* hook_name(uint32_t i) {
    const char* n = orig_name ? orig_name(i) : NULL;
    if (n && strstr(n, "MobileGestalt")) return "/usr/lib/libsystem_info.dylib";
    return n;
}
static int hook_sysctl(int* name, u_int nl, void* oldp, size_t* oldl, void* newp, size_t newl) {
    int r = orig_sysctl ? orig_sysctl(name, nl, oldp, oldl, newp, newl) : -1;
    if (r == 0 && oldp && name && name[0] == CTL_KERN && nl > 1 && name[1] == KERN_PROC) {
        char* b = (char*)oldp; size_t l = oldl ? *oldl : 0;
        for (size_t i = 0; i + 14 < l; i++) {
            if (strstr(b + i, "MobileGestalt")) memcpy(b + i, "libsystem_info", 14);
        }
    }
    return r;
}
static void hooks_install(void) {
    struct rebinding r[] = {
        {"_dyld_image_count", (void*)hook_cnt, (void**)&orig_cnt},
        {"_dyld_get_image_name", (void*)hook_name, (void**)&orig_name},
        {"_sysctl", (void*)hook_sysctl, (void**)&orig_sysctl},
    };
    rebind_symbols(r, 3);
}

static void res_il2(void) {
    p_dom   = (dom_get_t)dlsym(RTLD_DEFAULT, "il2cpp_domain_get");
    p_asm   = (dom_asm_t)dlsym(RTLD_DEFAULT, "il2cpp_domain_get_assemblies");
    p_img   = (asm_img_t)dlsym(RTLD_DEFAULT, "il2cpp_assembly_get_image");
    p_cls   = (cls_name_t)dlsym(RTLD_DEFAULT, "il2cpp_class_from_name");
    p_mth   = (mth_name_t)dlsym(RTLD_DEFAULT, "il2cpp_class_get_method_from_name");
    p_inv   = (r_inv_t)dlsym(RTLD_DEFAULT, "il2cpp_runtime_invoke");
    p_ctype = (cls_type_t)dlsym(RTLD_DEFAULT, "il2cpp_class_get_type");
    p_tobj  = (type_obj_t)dlsym(RTLD_DEFAULT, "il2cpp_type_get_object");
    p_fval  = (fld_val_t)dlsym(RTLD_DEFAULT, "il2cpp_field_get_value");
    p_vbox  = (val_box_t)dlsym(RTLD_DEFAULT, "il2cpp_value_box");
}

static void* get_cls(const char* ns, const char* n) {
    return (p_cls && g_img) ? p_cls(g_img, ns, n) : NULL;
}
static void* get_fld(void* o, void* c, const char* n) {
    if (!p_fval || !o || !c) return NULL;
    void* f = dlsym(RTLD_DEFAULT, "il2cpp_class_get_field_from_name");
    if (!f) return NULL;
    void* v = NULL;
    p_fval(o, f, &v); return v;
}
static void* find_pm(void) {
    if (!g_pm || !p_tobj || !p_ctype || !g_cam) return NULL;
    void* t = p_tobj(p_ctype(g_pm));
    void* m = p_mth(g_cam, "FindObjectOfType", 1);
    if (!m || !t) return NULL;
    void* a[1] = { t };
    void* e = NULL;
    void* r = p_inv(m, NULL, a, &e);
    return e ? NULL : r;
}
static void* cam_main(void) {
    if (!g_mmain || !p_inv) return NULL;
    void* e = NULL;
    void* r = p_inv(g_mmain, NULL, NULL, &e);
    return e ? NULL : r;
}
static Vector3 tr_pos(void* tr) {
    Vector3 v = {0,0,0};
    if (!tr || !g_mpos || !p_inv) return v;
    void* e = NULL;
    void* b = p_inv(g_mpos, tr, NULL, &e);
    if (e || !b) return v;
    float* f = (float*)((char*)b + 0x10);
    v.x = f[0]; v.y = f[1]; v.z = f[2];
    return v;
}
static Vector3 w2s(void* cam, Vector3 p) {
    Vector3 o = {0,0,0};
    if (!cam || !g_mw2s || !p_inv || !p_vbox || !g_v3) return o;
    void* bi = p_vbox(g_v3, &p);
    if (!bi) return o;
    void* a[1] = { bi };
    void* e = NULL;
    void* bo = p_inv(g_mw2s, cam, a, &e);
    if (e || !bo) return o;
    float* f = (float*)((char*)bo + 0x10);
    o.x = f[0]; o.y = f[1]; o.z = f[2];
    return o;
}
static void box(CGRect r, UIColor* c) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView* v = [[UIView alloc] initWithFrame:r];
        v.backgroundColor = [UIColor clearColor];
        v.layer.borderColor = c.CGColor;
        v.layer.borderWidth = 1.5;
        v.userInteractionEnabled = NO;
        [g_win addSubview:v];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [v removeFromSuperview]; });
    });
}
static void tick(void) {
    if (!g_ok) return;
    if (!g_win) {
        dispatch_async(dispatch_get_main_queue(), ^{
            g_win = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
            g_win.windowLevel = UIWindowLevelAlert + 1;
            g_win.backgroundColor = [UIColor clearColor];
            g_win.userInteractionEnabled = NO;
            [g_win makeKeyAndVisible];
        });
    }
    void* cam = cam_main(); if (!cam) return;
    void* pm = find_pm(); if (!pm) return;
    void* dict = (void*)((char*)pm + OFF_PM_PLAYER_BY_ID);
    if (!dict) return;
    void* ent = get_fld(dict, g_dict, "_entries");
    void* cnt = get_fld(dict, g_dict, "_count");
    if (!ent || !cnt) return;
    int n = *(int*)cnt;
    if (n <= 0 || n > 256) return;
    char* d = (char*)ent + 0x20;
    for (int i = 0; i < n; i++) {
        char* e = d + i * 0x18;
        void* pc = *(void**)(e + 0x10);
        if (!pc) continue;
        if (*(bool*)((char*)pc + 0x48)) continue;
        void* bp = *(void**)((char*)pc + 0x30);
        if (!bp) continue;
        void* hd = *(void**)((char*)bp + 0x18);
        if (!hd) continue;
        Vector3 wp = tr_pos(hd);
        if (wp.x == 0 && wp.y == 0 && wp.z == 0) continue;
        Vector3 sp = w2s(cam, wp);
        if (sp.z < 0) continue;
        box(CGRectMake(sp.x - 25, sp.y - 50, 50, 100), [UIColor redColor]);
    }
}
static void worker(void) {
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        for (int i = 0; i < 600; i++) {
            if (dlsym(RTLD_DEFAULT, "il2cpp_domain_get")) break;
            usleep(50000);
        }
        res_il2();
        hooks_install();
        for (int i = 0; i < 600; i++) {
            void* dom = p_dom ? p_dom() : NULL;
            if (dom) {
                size_t c = 0;
                void** as = p_asm(dom, &c);
                if (as && c > 0) { g_img = p_img(as[0]); if (g_img) break; }
            }
            usleep(100000);
        }
        if (!g_img) return;
        g_pc = get_cls("Axlebolt.Standoff.Player", "PlayerController");
        g_pm = get_cls("Axlebolt.Standoff.Player", "PlayerManager");
        g_cam = get_cls("UnityEngine", "Camera");
        g_dict = get_cls("System.Collections.Generic", "Dictionary`2");
        g_tr = get_cls("UnityEngine", "Transform");
        g_v3 = get_cls("UnityEngine", "Vector3");
        g_mpos = p_mth(g_tr, "get_position", 0);
        g_mw2s = p_mth(g_cam, "WorldToScreenPoint", 1);
        g_mmain = p_mth(g_cam, "get_main", 0);
        sleep(5);
        g_ok = true;
        while (1) { tick(); usleep(16000); }
    });
}
__attribute__((constructor))
static void init(void) {
    [[NSNotificationCenter defaultCenter]
        addObserverForName:UIApplicationDidFinishLaunchingNotification
                    object:nil queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ worker(); });
    }];
}
