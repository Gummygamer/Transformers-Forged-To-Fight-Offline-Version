#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <switch.h>

typedef struct {
    uint32_t objects, roots, scripts, active, executed, activations, fields, registrations;
    char log[512];
} Stats;
extern bool ub_load(const void *, size_t, Stats *);
extern bool ub_draw(void *, size_t, size_t, const void *, size_t,
                    unsigned, unsigned, unsigned, unsigned);

size_t __nx_main_thread_stack_size = 1024 * 1024;

typedef struct { void *bytes; size_t size; } Asset;

static Asset read_asset(const char *path) {
    Asset a = {0};
    FILE *file = fopen(path, "rb");
    if (!file) return a;
    long size = fseek(file, 0, SEEK_END) ? -1 : ftell(file);
    if (size > 0 && size <= 16 * 1024 * 1024) {
        rewind(file);
        a.bytes = malloc(size);
        if (a.bytes && fread(a.bytes, 1, size, file) == (size_t)size) {
            a.size = size;
        } else {
            free(a.bytes);
            a.bytes = NULL;
        }
    }
    fclose(file);
    return a;
}

bool ub_wad_read(uint32_t size, uint32_t offset, void *buffer, size_t length) {
    if (offset > size || length > size - offset) return false;
    FILE *file = fopen("sdmc:/switch/tftf/toc.wad", "rb");
    if (!file) return false;
    bool ok = !fseek(file, 0, SEEK_END) && ftell(file) == (long)size &&
              !fseek(file, offset, SEEK_SET) && fread(buffer, 1, length, file) == length;
    fclose(file);
    return ok;
}

static bool title(PadState *pad, bool test) {
    Asset bg = read_asset("sdmc:/switch/tftf/background.rgba");
    Asset logo = read_asset("sdmc:/switch/tftf/logo.rgba");
    const unsigned width = 1280, height = 720, pitch = width * 4;
    size_t size = height * pitch;
    unsigned char *image = calloc(1, size);
    bool ok = ub_draw(image, size, pitch, bg.bytes, bg.size, 0, 0, width, height)
           && ub_draw(image, size, pitch, logo.bytes, logo.size, 0, 40, width, 640);
    free(bg.bytes);
    free(logo.bytes);
    if (test && ok) {
        FILE *frame = fopen("sdmc:/switch/tftf/guest.rgba", "wb");
        if (frame) { fwrite(image, 1, size, frame); fclose(frame); }
    }
    Framebuffer fb;
    Result create = ok ? framebufferCreate(&fb, nwindowGetDefault(), width, height,
                                           PIXEL_FORMAT_RGBA_8888, 2) : UINT32_MAX;
    Result linear = R_SUCCEEDED(create) ? framebufferMakeLinear(&fb) : UINT32_MAX;
    if (test) {
        FILE *trace = fopen("sdmc:/switch/tftf/draw.log", "w");
        if (trace) {
            fprintf(trace, "background=%zu logo=%zu image=%d draw=%d create=%x linear=%x\n",
                    bg.size, logo.size, image != NULL, ok, create, linear);
            fclose(trace);
        }
    }
    if (R_SUCCEEDED(create)) {
        if (R_SUCCEEDED(linear)) {
            while (appletMainLoop()) {
                padUpdate(pad);
                if (!test && (padGetButtonsDown(pad) & (HidNpadButton_Plus | HidNpadButton_B))) break;
                u32 stride;
                unsigned char *dst = framebufferBegin(&fb, &stride);
                for (unsigned y = 0; y < height; ++y)
                    memcpy(dst + y * stride, image + y * pitch, pitch);
                framebufferEnd(&fb);
                if (test) {
                    FILE *done = fopen("sdmc:/switch/tftf/render.ok", "w");
                    if (done) { fputs("submitted\n", done); fclose(done); }
                    break;
                }
            }
        } else ok = false;
        framebufferClose(&fb);
    } else ok = false;
    free(image);
    return ok;
}

int main(void) {
    PadState pad;
    padConfigureInput(1, HidNpadStyleSet_NpadStandard);
    padInitializeDefault(&pad);
    Stats stats = {0};
    Asset scene = read_asset("sdmc:/switch/tftf/level0.scene");
    bool ok = ub_load(scene.bytes, scene.size, &stats);
    free(scene.bytes);
    FILE *report = fopen("sdmc:/switch/tftf/startup.log", "w");
    if (report) {
        fprintf(report, "scene=%d objects=%u scripts=%u callbacks=%u cues=%u\n%s",
                ok, stats.objects, stats.scripts, stats.executed, stats.registrations, stats.log);
        fclose(report);
    }
    FILE *test = fopen("sdmc:/switch/tftf/emulator-test", "r");
    if (test) {
        fclose(test);
        bool rendered = ok && title(&pad, true);
        FILE *result = fopen("sdmc:/switch/tftf/result.txt", "w");
        if (result) { fprintf(result, "title=%d\n", rendered); fclose(result); }
        return rendered ? 0 : 1;
    }
    consoleInit(NULL);
    printf("\n  TFTF   /   Unity boot scene diagnostics\n\n");
    if (ok) {
        printf("  %u GameObjects   %u roots   %u active   %u scripts\n",
               stats.objects, stats.roots, stats.active, stats.scripts);
        printf("  %u callbacks, %u SetActive calls, %u fields\n\n",
               stats.executed, stats.activations, stats.fields);
        printf("  %u registered audio cues\n", stats.registrations);
        printf("%s\n  Partial startup. Login has not run.\n", stats.log);
        printf("  A  Test title textures (B exits)\n");
    } else {
        printf("  Scene or callback failure. Check /switch/tftf/level0.scene\n");
    }
    printf("  +  Exit\n");
    bool render = false;
    while (appletMainLoop()) {
        padUpdate(&pad);
        u64 down = padGetButtonsDown(&pad);
        if (down & HidNpadButton_Plus) break;
        if (ok && (down & HidNpadButton_A)) { render = true; break; }
        consoleUpdate(NULL);
    }
    consoleExit(NULL);
    if (render) ok = title(&pad, false);
    return ok ? 0 : 1;
}
