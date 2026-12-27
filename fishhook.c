#include "fishhook.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/nlist.h>
#include <mach-o/loader.h>
#include <string.h>
#include <stdlib.h>
#include <stdint.h>

struct rebindings_entry {
    struct rebinding *rebindings;
    size_t n;
    struct rebindings_entry *next;
};
static struct rebindings_entry *g_entries = NULL;

static int prepend(struct rebindings_entry **head, struct rebinding *r, size_t n) {
    struct rebindings_entry *e = (struct rebindings_entry *)malloc(sizeof(*e));
    if (!e) return -1;
    e->rebindings = r; e->n = n; e->next = *head; *head = e; return 0;
}

static void perform(void *hdr, struct rebindings_entry *ent, intptr_t slide) {
    const struct mach_header *mh = (const struct mach_header *)hdr;
    if (mh->magic != MH_MAGIC_64) return;
    const struct mach_header_64 *mh64 = (const struct mach_header_64 *)hdr;
    const struct load_command *lc = (const struct load_command *)(mh64 + 1);
    const struct symtab_command *sym = NULL;
    const struct segment_command_64 *linked = NULL;
    for (uint32_t i = 0; i < mh64->ncmds; i++) {
        if (lc->cmd == LC_SYMTAB) sym = (const struct symtab_command *)lc;
        else if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *sc = (const struct segment_command_64 *)lc;
            if (strcmp(sc->segname, "__LINKEDIT") == 0) linked = sc;
        }
        lc = (const struct load_command *)((char *)lc + lc->cmdsize);
    }
    if (!sym || !linked) return;
    char *base = (char *)(linked->vmaddr - linked->fileoff + slide);
    struct nlist_64 *nl = (struct nlist_64 *)(base + sym->symoff);
    char *strs = base + sym->stroff;
    for (uint32_t i = 0; i < sym->nsyms; i++) {
        if (nl[i].n_un.n_strx == 0) continue;
        const char *name = strs + nl[i].n_un.n_strx;
        for (struct rebindings_entry *e = ent; e; e = e->next) {
            for (size_t j = 0; j < e->n; j++) {
                if (strcmp(name, e->rebindings[j].name) == 0) {
                    void **loc = (void **)(base + nl[i].n_value);
                    if (e->rebindings[j].replaced != loc) {
                        e->rebindings[j].replaced = loc;
                    }
                    *loc = e->rebindings[j].replacement;
                }
            }
        }
    }
}

int rebind_symbols(struct rebinding r[], size_t n) {
    if (prepend(&g_entries, r, n) < 0) return -1;
    uint32_t c = _dyld_image_count();
    for (uint32_t i = 0; i < c; i++) {
        const struct mach_header *h = _dyld_get_image_header(i);
        intptr_t slide = _dyld_get_image_vmaddr_slide(i);
        perform((void *)h, g_entries, slide);
    }
    return 0;
}
