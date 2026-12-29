// SPDX-License-Identifier: GPL-2.0-or-later
#include <stdlib.h>
#include "boot.h"
#include <signal.h>
#include <pthread.h>
extern int startGPU(void *, unsigned, unsigned);
extern unsigned gpuFrames(_Bool);
extern _Bool gpuReady(void);
extern void saveFrame(const char *);
#include <time.h>
static uint64_t ticks(void) {
    return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
}
static void shot(const char *name) {
    saveFrame(name);
    for (int i = 0; i < 100 && access(name, F_OK); i++)
        usleep(20000);
    if (access(name, F_OK))
        _exit(89);
}
// Tap the native OpenHarmony buttons in their default positions.
static void tapButton(int x) {
    sendTouch(x,32100,1);
    usleep(80000);
    sendTouch(x,32100,0);
    sleep(4);
}
static void *measure(void *arg) {
    uint64_t start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
    sleep(16);
    while (!gpuReady())
        usleep(250000);
    fprintf(stderr, "Visible %.2fs\n",
            (clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start) * 1e-9);
    sleep(7);

    for (int y = 28000; y >= 4000; y -= 1200) {
        sendTouch(16000, y, 1);
        usleep(16000);
    }
    sendTouch(16000, 4000, 0);
    sleep(8);
#if IH_CAM_TEST
    sendTouch(24700,28600,1);
    usleep(90000);
    sendTouch(24700,28600,0);
    sleep(12);
    shot(".deps/camera.png");
    sleep(1);
    _exit(0);
#endif
    sendTouch(4600, 4100, 1);
    usleep(85000);
    sendTouch(4600, 4100, 0);
    sleep(10);
    shot(".deps/settings.png");
    for (int j = 0; j < 4; j++) {
        unsigned n = gpuFrames(0), last = n;
        uint64_t t = ticks(), gap = 0, change = t;
        for (int i = 0; i < 120; i++) {
            int y = 24500 - 260 * (i < 60 ? i : 120 - i);
            if (!sendTouch(16000, y, 1))
                _exit(90);
            // Keep a 60 Hz input clock while sampling the Metal counters
            // more frequently to distinguish short stalls from input jitter.
            uint64_t deadline = t + (i + 1) * 1000000000ULL / 60;
            do {
                usleep(1000);
                unsigned now = gpuFrames(0);
                uint64_t stamp = ticks();
                if (stamp - change > gap)
                    gap = stamp - change;
                if (now != last) {
                    last = now;
                    change = stamp;
                }
            } while (ticks() < deadline);
            if (i == 59)
                fprintf(stderr, "First half %.2f fps\n",
                        (last - n) / ((ticks() - t) * 1e-9));
        }
        sendTouch(16000, 24500, 0);
        double dt = (clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - t) * 1e-9;
        fprintf(stderr, "Scroll %.3fs %.2f fps, longest sampled gap %.1f ms\n",
                dt, (gpuFrames(0) - n) / dt, gap * 1e-6);
    }
    sleep(2);
    shot(".deps/scroll.png");

    tapButton(22700);
    shot(".deps/recents.png");
    tapButton(16384);
    shot(".deps/home.png");
    _exit(0);
}
int main(int argc, char **argv) {
    if (argc != 2)
        return 64;
    signal(SIGPIPE, SIG_IGN);
    int fd = startGPU(NULL, WIDTH, HEIGHT);
    if (fd < 0)
        return 88;
    pthread_t tid;
    pthread_create(&tid, NULL, measure, NULL);
    return boot(argv[1], argv[1], "vendor.img", 4, 1, fd, 1, 0, 1);
}
