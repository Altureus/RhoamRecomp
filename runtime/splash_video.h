// The player's own start screen video (runtime/splash_video.c): Configuration's Home banner plays it instead of the
// drawn art or picture (runtime/ui/splash.mm). Decoded with FFmpeg on a thread of its own, silent, looping, as RGBA
// frames at the video's own frame times.
#pragma once
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct SplashVideo SplashVideo;

// Opens the video and starts decoding it, at most max_w pixels wide (smaller videos keep their size). NULL: it can't
// be played (the log says why).
SplashVideo *svid_open(const char *path, int max_w);
void svid_size(const SplashVideo *v, int *w, int *h);  // the frames' size
// The newest frame when it is newer than *serial (then *serial is its number): w x h RGBA, held until svid_frame_end.
// NULL: nothing newer. Each call also says the video is still being shown: not asked for a moment (another page of
// Configuration), it stops decoding until it is again.
const uint8_t *svid_frame_begin(SplashVideo *v, uint64_t *serial);
void svid_frame_end(SplashVideo *v);
void svid_close(SplashVideo *v);  // stops the thread and frees it (NULL: nothing)

#ifdef __cplusplus
}
#endif
