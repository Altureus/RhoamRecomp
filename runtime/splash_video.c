// The player's own start screen video (splash_video.h): splash.mp4 (or .webm / .mkv / .mov) in the data folder
// (rt_user_splash_video), shown in Configuration's Home banner (runtime/ui/splash.mm). One thread decodes it with
// FFmpeg (the video stream only: its sound is never read), converts each frame to RGBA at the size asked for and hands
// over the newest at its own time, from the video's start again at its end. While the banner isn't drawn (another
// page) the thread waits, its clock held, so the video goes on where it was.
#include "splash_video.h"

#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libswscale/swscale.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "platform.h"

#define MS (1000000ull)
#define HIDDEN_NS (300 * MS)  // not asked for a frame this long: not shown

struct SplashVideo {
    AVFormatContext *fmt;
    AVCodecContext *dec;
    AVPacket *pkt;
    AVFrame *frame;
    struct SwsContext *sws;
    int sws_colours;          // (the frame's colour space and range sws was set for; -1 none yet)
    int vs;                   // the video stream
    double tb;                // its time base, seconds
    int64_t start_pts;
    double frame_dur, last_sec, loop_len;
    bool draining;
    int empty_loops;          // (ends reached without a frame between: a video with none it can decode)
    int w, h;
    uint8_t *conv;            // the thread's: the frame being made
    pthread_mutex_t lock;
    uint8_t *shared;          // (lock) the newest finished frame
    uint64_t serial;          // (lock) its number; 0: none yet
    bool lock_made, started;
    pthread_t thread;
    atomic_bool stop;
    _Atomic uint64_t shown_at;  // plat_now_ns of the last svid_frame_begin
    char path[512];
};

static void free_video(SplashVideo *v) {
    if (v->sws) sws_freeContext(v->sws);
    if (v->frame) av_frame_free(&v->frame);
    if (v->pkt) av_packet_free(&v->pkt);
    if (v->dec) avcodec_free_context(&v->dec);
    if (v->fmt) avformat_close_input(&v->fmt);
    if (v->lock_made) pthread_mutex_destroy(&v->lock);
    free(v->conv);
    free(v->shared);
    free(v);
}

// The next frame into v->frame, its time in seconds from the video's start; at the end, the start again (*looped).
// false: it can't be decoded any further.
static bool next_frame(SplashVideo *v, double *sec, bool *looped) {
    for (;;) {
        int r = avcodec_receive_frame(v->dec, v->frame);
        if (r == 0) {
            int64_t pts = v->frame->best_effort_timestamp;
            if (pts == AV_NOPTS_VALUE) pts = v->frame->pts;
            double s = pts == AV_NOPTS_VALUE ? v->last_sec + v->frame_dur : (double)(pts - v->start_pts) * v->tb;
            *sec = v->last_sec = s < 0 ? 0 : s;
            v->empty_loops = 0;
            return true;
        }
        if (r == AVERROR_EOF) {  // all of it shown: from the start again
            if (++v->empty_loops > 2) return false;
            v->loop_len = v->last_sec + v->frame_dur;
            v->last_sec = -v->frame_dur;
            if (av_seek_frame(v->fmt, v->vs, v->start_pts, AVSEEK_FLAG_BACKWARD) < 0) return false;
            avcodec_flush_buffers(v->dec);
            v->draining = false;
            *looped = true;
            continue;
        }
        if (r != AVERROR(EAGAIN) || v->draining) return false;
        if (av_read_frame(v->fmt, v->pkt) < 0) {  // the file's end: what the decoder still holds, then AVERROR_EOF
            avcodec_send_packet(v->dec, NULL);
            v->draining = true;
            continue;
        }
        if (v->pkt->stream_index == v->vs) avcodec_send_packet(v->dec, v->pkt);  // (a damaged packet is skipped)
        av_packet_unref(v->pkt);
    }
}

// v->frame to RGBA in v->conv. Colours: the video's own matrix and range; one that doesn't say, BT.709 when it is HD
// (as players take it: screen recordings rarely say), else BT.601.
static bool convert(SplashVideo *v) {
    AVFrame *f = v->frame;
    struct SwsContext *s = sws_getCachedContext(v->sws, f->width, f->height, (enum AVPixelFormat)f->format, v->w, v->h,
                                                AV_PIX_FMT_RGBA, SWS_BILINEAR, NULL, NULL, NULL);
    if (!s) return false;
    int colours = (int)f->colorspace << 8 | (int)f->color_range;
    if (s != v->sws || colours != v->sws_colours) {
        bool hd = f->width >= 1280 || f->height > 576;
        int cs = f->colorspace == AVCOL_SPC_BT709 || (f->colorspace == AVCOL_SPC_UNSPECIFIED && hd) ? SWS_CS_ITU709
                 : f->colorspace == AVCOL_SPC_BT2020_NCL || f->colorspace == AVCOL_SPC_BT2020_CL ? SWS_CS_BT2020
                                                                                                 : SWS_CS_ITU601;
        sws_setColorspaceDetails(s, sws_getCoefficients(cs), f->color_range == AVCOL_RANGE_JPEG,
                                 sws_getCoefficients(SWS_CS_DEFAULT), 1, 0, 1 << 16, 1 << 16);
        v->sws = s, v->sws_colours = colours;
    }
    uint8_t *dst[4] = {v->conv, NULL, NULL, NULL};
    int stride[4] = {v->w * 4, 0, 0, 0};
    return sws_scale(s, (const uint8_t *const *)f->data, f->linesize, 0, f->height, dst, stride) > 0;
}

static bool hidden(SplashVideo *v) { return (int64_t)(plat_now_ns() - atomic_load(&v->shown_at)) > (int64_t)HIDDEN_NS; }

// (in short steps, so that svid_close never waits long)
static void wait_until(SplashVideo *v, uint64_t t) {
    for (uint64_t now = plat_now_ns(); now < t && !atomic_load(&v->stop); now = plat_now_ns())
        plat_wait_until_ns(t - now > 20 * MS ? now + 20 * MS : t);
}

static void *thread_main(void *arg) {
    SplashVideo *v = arg;
    uint64_t t0 = plat_now_ns();  // when the current loop's second 0 is shown
    while (!atomic_load(&v->stop)) {
        double sec;
        bool looped = false;
        if (!next_frame(v, &sec, &looped)) {
            fprintf(stderr, "[splash] video %s: can't be decoded any further: it stops there\n", v->path);
            break;
        }
        if (looped) t0 += (uint64_t)(v->loop_len * 1e9);
        if (hidden(v)) {  // not shown: wait, the clock held
            uint64_t from = plat_now_ns();
            while (hidden(v) && !atomic_load(&v->stop)) plat_wait_until_ns(plat_now_ns() + 20 * MS);
            t0 += plat_now_ns() - from;
        }
        if (!convert(v)) continue;
        uint64_t due = t0 + (uint64_t)(sec * 1e9), now = plat_now_ns();
        if (now > due + 500 * MS) t0 = now - (uint64_t)(sec * 1e9), due = now;  // (far behind - a busy PC: in step again)
        wait_until(v, due);
        if (atomic_load(&v->stop)) break;
        pthread_mutex_lock(&v->lock);
        memcpy(v->shared, v->conv, (size_t)v->w * v->h * 4);
        v->serial++;
        pthread_mutex_unlock(&v->lock);
    }
    return NULL;
}

SplashVideo *svid_open(const char *path, int max_w) {
    SplashVideo *v = calloc(1, sizeof *v);
    if (!v) return NULL;
    snprintf(v->path, sizeof v->path, "%s", path);
    v->sws_colours = -1;
    const char *why = NULL;
    const AVCodec *codec = NULL;
    AVStream *st = NULL;
    if (avformat_open_input(&v->fmt, path, NULL, NULL) < 0 || avformat_find_stream_info(v->fmt, NULL) < 0) {
        why = "not a video FFmpeg can read";
        goto fail;
    }
    v->vs = av_find_best_stream(v->fmt, AVMEDIA_TYPE_VIDEO, -1, -1, &codec, 0);
    if (v->vs < 0 || !codec) { why = "no video in it that can be decoded"; goto fail; }
    for (unsigned i = 0; i < v->fmt->nb_streams; i++)  // (its sound and anything else: never read)
        if ((int)i != v->vs) v->fmt->streams[i]->discard = AVDISCARD_ALL;
    st = v->fmt->streams[v->vs];
    if (!(v->dec = avcodec_alloc_context3(codec)) || avcodec_parameters_to_context(v->dec, st->codecpar) < 0) {
        why = "no decoder";
        goto fail;
    }
    v->dec->thread_count = 2;
    if (avcodec_open2(v->dec, codec, NULL) < 0) { why = "its decoder won't open"; goto fail; }
    int sw = st->codecpar->width, sh = st->codecpar->height;
    if (sw <= 0 || sh <= 0 || sw > 16384 || sh > 16384) { why = "no picture size"; goto fail; }
    v->w = max_w > 0 && sw > max_w ? max_w : sw;
    v->h = (int)((int64_t)sh * v->w / sw);
    if (v->h < 1) v->h = 1;
    v->tb = av_q2d(st->time_base);
    v->start_pts = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
    AVRational fr = st->avg_frame_rate.num > 0 && st->avg_frame_rate.den > 0 ? st->avg_frame_rate : st->r_frame_rate;
    v->frame_dur = fr.num > 0 && fr.den > 0 ? (double)fr.den / fr.num : 1.0 / 30;
    if (!(v->frame_dur > 0.002 && v->frame_dur < 1)) v->frame_dur = 1.0 / 30;
    v->last_sec = -v->frame_dur;
    v->pkt = av_packet_alloc();
    v->frame = av_frame_alloc();
    v->conv = malloc((size_t)v->w * v->h * 4);
    v->shared = malloc((size_t)v->w * v->h * 4);
    if (!v->pkt || !v->frame || !v->conv || !v->shared) { why = "no memory"; goto fail; }
    pthread_mutex_init(&v->lock, NULL);
    v->lock_made = true;
    atomic_store(&v->shown_at, plat_now_ns());  // (the first frame is made right away)
    if (pthread_create(&v->thread, NULL, thread_main, v)) { why = "no thread for it"; goto fail; }
    v->started = true;
    fprintf(stderr, "[splash] video %s: %dx%d (%s %dx%d, %.2f fps), silent, looping\n", path, v->w, v->h, codec->name, sw, sh,
            1 / v->frame_dur);
    return v;
fail:
    fprintf(stderr, "[splash] video %s: %s\n", path, why);
    free_video(v);
    return NULL;
}

void svid_size(const SplashVideo *v, int *w, int *h) { *w = v->w, *h = v->h; }

const uint8_t *svid_frame_begin(SplashVideo *v, uint64_t *serial) {
    atomic_store(&v->shown_at, plat_now_ns());
    pthread_mutex_lock(&v->lock);
    if (!v->serial || v->serial == *serial) {
        pthread_mutex_unlock(&v->lock);
        return NULL;
    }
    *serial = v->serial;
    return v->shared;
}

void svid_frame_end(SplashVideo *v) { pthread_mutex_unlock(&v->lock); }

void svid_close(SplashVideo *v) {
    if (!v) return;
    atomic_store(&v->stop, true);
    if (v->started) pthread_join(v->thread, NULL);
    free_video(v);
}
