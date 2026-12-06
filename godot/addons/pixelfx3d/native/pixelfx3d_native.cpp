#include "../../pixelfx/native/gdextension_interface.h"

#include <algorithm>
#include <climits>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>
#if !defined(__EMSCRIPTEN__) || defined(__EMSCRIPTEN_PTHREADS__)
#define PFX3D_USE_THREADS 1
#include <atomic>
#include <condition_variable>
#include <mutex>
#include <thread>
#else
#define PFX3D_USE_THREADS 0
#endif

namespace {

constexpr float PI_F = 3.14159265358979323846f;
constexpr float TAU_F = 6.28318530717958647692f;
constexpr float HALF_PI_F = 1.57079632679489661923f;

constexpr int HEADER_FLOATS = 8;
constexpr int PALETTE_FLOATS = 16;
constexpr int LAYER_STRIDE = 48;
constexpr int INSTANCE_STRIDE = 20;
constexpr int MAX_LIGHTS = 8;
constexpr int LIGHT_STRIDE = 8;
constexpr int BATCH_COUNT = 7;
constexpr int COLLIDER_STRIDE = 8;
constexpr int MAX_SCENE_COLLIDERS = 32;
constexpr int INTEL_STRIDE = 24;

constexpr int KIND_RIBBON = 0;
constexpr int KIND_SHELL = 1;
constexpr int KIND_SOLID = 2;
constexpr int KIND_BEAM = 3;
constexpr int KIND_DECAL = 4;
constexpr int KIND_BURST = 5;
constexpr int KIND_STREAM = 6;
constexpr int KIND_BOLTS = 7;
constexpr int KIND_LIGHT = 8;

constexpr int BATCH_PARTICLE_ADD = 0;
constexpr int BATCH_PARTICLE_ALPHA = 1;
constexpr int BATCH_SLASH_RIBBON = 2;
constexpr int BATCH_SHELL_ADD = 3;
constexpr int BATCH_SHELL_SOLID = 4;
constexpr int BATCH_BEAM_CYL = 5;
constexpr int BATCH_GROUND_DECAL = 6;

constexpr int MODE_ALPHA = 1;

constexpr int EASE_LINEAR = 0;
constexpr int EASE_OUT_QUAD = 1;
constexpr int EASE_OUT_CUBIC = 2;
constexpr int EASE_IN_QUAD = 3;
constexpr int EASE_IN_OUT = 4;
constexpr int EASE_PULSE = 5;
constexpr int EASE_POP = 6;

constexpr int EMIT_SPHERE = 0;
constexpr int EMIT_CONE = 1;
constexpr int EMIT_RING = 2;
constexpr int EMIT_CYLINDER = 3;
constexpr int EMIT_HELIX = 4;
constexpr int EMIT_BOX_RAIN = 5;
constexpr int EMIT_LINE = 6;
constexpr int EMIT_ORBIT = 7;
constexpr int EMIT_IMPLODE = 8;

[[maybe_unused]] constexpr int PARTICLE_ORB = 0;
constexpr int PARTICLE_STREAK = 1;
[[maybe_unused]] constexpr int PARTICLE_FLARE = 2;
[[maybe_unused]] constexpr int PARTICLE_RUNE = 3;
constexpr int PARTICLE_SMOKE = 4;
constexpr int PARTICLE_ASH = 5;
constexpr int PARTICLE_BLOOD = 6;
constexpr int PARTICLE_FROST = 7;

[[maybe_unused]] constexpr int SOLID_CRYSTAL = 0;
[[maybe_unused]] constexpr int SOLID_DARK_CORE = 1;
[[maybe_unused]] constexpr int SOLID_BLADE = 2;
constexpr int SOLID_ROCK = 3;
constexpr int SOLID_SHARD = 4;

constexpr int DECAL_GLOW = 0;
constexpr int BEAM_LIGHTNING = 3;

// =========================================================================
// Fast deterministic math & RNG utilities
// =========================================================================

static inline float finite_or(float v, float fallback = 0.0f) {
    return std::isfinite(v) ? v : fallback;
}

static inline float clampf_fast(float v, float lo, float hi) {
    if (!std::isfinite(v)) return lo;
    return v < lo ? lo : (v > hi ? hi : v);
}

static inline float clamp01(float v) {
    if (!std::isfinite(v)) return 0.0f;
    return v < 0.0f ? 0.0f : (v > 1.0f ? 1.0f : v);
}

static inline int safe_lround_int(float v, int lo, int hi, int fallback = 0) {
    if (!std::isfinite(v)) return fallback;
    double r = std::round((double)v);
    if (r <= (double)lo) return lo;
    if (r >= (double)hi) return hi;
    return (int)r;
}

static inline uint32_t safe_lround_u32(float v, uint32_t fallback = 0u) {
    if (!std::isfinite(v)) return fallback;
    double r = std::round((double)v);
    if (r <= 0.0) return 0u;
    if (r >= 4294967295.0) return 4294967295u;
    return (uint32_t)r;
}

static inline float lerpf_fast(float a, float b, float t) {
    return a + (b - a) * t;
}

static inline float fast_sinf(float x) {
    if (!std::isfinite(x)) return 0.0f;
    if (std::fabs(x) > 1e5f) {
        x = std::fmod(x, TAU_F);
    }
    constexpr float INV_TAU = 1.0f / TAU_F;
    x -= std::floor((x + PI_F) * INV_TAU) * TAU_F;
    float y = 1.27323954f * x - 0.405284735f * x * std::fabs(x);
    float r = 0.225f * (y * std::fabs(y) - y) + y;
    return r < -1.0f ? -1.0f : (r > 1.0f ? 1.0f : r);
}

[[maybe_unused]] static inline float fast_cosf(float x) {
    return fast_sinf(x + HALF_PI_F);
}

static inline void fast_sincosf(float x, float &s, float &c) {
    if (!std::isfinite(x)) {
        s = 0.0f;
        c = 1.0f;
        return;
    }
    if (std::fabs(x) > 1e5f) {
        x = std::fmod(x, TAU_F);
    }
    constexpr float INV_TAU = 1.0f / TAU_F;
    x -= std::floor((x + PI_F) * INV_TAU) * TAU_F;
    float ys = 1.27323954f * x - 0.405284735f * x * std::fabs(x);
    float rs = 0.225f * (ys * std::fabs(ys) - ys) + ys;
    s = rs < -1.0f ? -1.0f : (rs > 1.0f ? 1.0f : rs);

    float xc = x + HALF_PI_F;
    if (xc > PI_F) xc -= TAU_F;
    float yc = 1.27323954f * xc - 0.405284735f * xc * std::fabs(xc);
    float rc = 0.225f * (yc * std::fabs(yc) - yc) + yc;
    c = rc < -1.0f ? -1.0f : (rc > 1.0f ? 1.0f : rc);
}

static inline float fast_exp_neg(float x) {
    if (!std::isfinite(x)) return (x > 0.0f) ? 0.0f : 1.0f;
    if (x <= 0.0f) return 1.0f;
    if (x >= 16.0f) return 0.0f;
    float h = x * 0.0625f;
    float d = 1.0f + h * (1.0f + h * (0.5f + h * (0.16666667f + h * 0.04166667f)));
    float q = 1.0f / d;
    float q2 = q * q;
    float q4 = q2 * q2;
    float q8 = q4 * q4;
    return q8 * q8;
}

[[maybe_unused]] static inline void cpu_relax() {
#if defined(__aarch64__) || defined(__arm64__)
    __asm__ __volatile__("yield" ::: "memory");
#elif defined(__x86_64__) || defined(_M_X64)
    __asm__ __volatile__("pause" ::: "memory");
#elif PFX3D_USE_THREADS
    std::this_thread::yield();
#endif
}

static inline uint32_t hash32(uint32_t x) {
    x ^= x >> 16;
    x *= 0x7feb352du;
    x ^= x >> 15;
    x *= 0x846ca68bu;
    x ^= x >> 16;
    return x;
}

static inline float hash01(uint32_t h) {
    return (float)(h & 0x00FFFFFFu) * (1.0f / 16777216.0f);
}

static inline float apply_ease(float u, int ease) {
    float t = clamp01(u);
    switch (ease) {
        case EASE_LINEAR:
            return t;
        case EASE_OUT_QUAD: {
            float inv = 1.0f - t;
            return 1.0f - inv * inv;
        }
        case EASE_OUT_CUBIC: {
            float inv = 1.0f - t;
            return 1.0f - inv * inv * inv;
        }
        case EASE_IN_QUAD:
            return t * t;
        case EASE_IN_OUT:
            return t * t * (3.0f - 2.0f * t);
        case EASE_PULSE:
            return std::sin(t * PI_F);
        case EASE_POP: {
            float m = t - 1.0f;
            float v = 1.0f + 2.70158f * m * m * m + 1.70158f * m * m;
            return v < 0.0f ? 0.0f : v;
        }
        default:
            return t;
    }
}

static inline float alpha_env(float u, float a_in, float a_out) {
    if (u <= 0.0f || u >= 1.0f) return 0.0f;
    float fi = (a_in > 1e-4f) ? clamp01(u / a_in) : 1.0f;
    float fo = (a_out > 1e-4f) ? clamp01((1.0f - u) / a_out) : 1.0f;
    fi = fi * fi * (3.0f - 2.0f * fi);
    fo = fo * fo * (3.0f - 2.0f * fo);
    return fi * fo;
}

struct Vec3 {
    float x, y, z;
};

static inline Vec3 v3_add(Vec3 a, Vec3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline Vec3 v3_sub(Vec3 a, Vec3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline Vec3 v3_mul(Vec3 a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static inline float v3_dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline Vec3 v3_cross(Vec3 a, Vec3 b) {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}
static inline float v3_len(Vec3 a) { return std::sqrt(a.x * a.x + a.y * a.y + a.z * a.z); }
static inline Vec3 v3_norm(Vec3 a, Vec3 fallback) {
    float l2 = a.x * a.x + a.y * a.y + a.z * a.z;
    if (l2 < 1e-10f) return fallback;
    float inv = 1.0f / std::sqrt(l2);
    return {a.x * inv, a.y * inv, a.z * inv};
}
static inline Vec3 v3_lerp(Vec3 a, Vec3 b, float t) {
    return {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t};
}

// Build orthonormal tangent frame (tx, tz) perpendicular to unit axis uy
static inline void build_perp_frame(Vec3 uy, Vec3 &tx, Vec3 &tz) {
    Vec3 ref = (std::fabs(uy.y) < 0.92f) ? Vec3{0.0f, 1.0f, 0.0f} : Vec3{1.0f, 0.0f, 0.0f};
    tx = v3_norm(v3_cross(ref, uy), Vec3{1.0f, 0.0f, 0.0f});
    tz = v3_cross(tx, uy);
}

// =========================================================================
// Compiled Recipe & Layer Data (zero-overhead POD layout)
// =========================================================================

struct CompiledLayer {
    int kind;
    int batch_mode;
    int count;
    int style;
    int ease;
    int emit_mode;
    int c0;
    int c1;
    uint32_t seed_off;
    float t0;
    float t1;
    float inv_dt;
    Vec3 pos0;
    Vec3 pos1;
    Vec3 scale0;
    Vec3 scale1;
    Vec3 rot0;
    Vec3 rot1;
    float alpha_in;
    float alpha_out;
    float hdr;
    float spread;
    float speed;
    float gravity;
    float drag;
    float swirl;
    float turbulence;
    float arc_span;
    float stretch;
    float dark_core;
    float light_range;
    float life_min;
    float life_max;
    float explicit_rgba[4];
};

struct CompiledRecipe {
    bool valid = false;
    float duration = 1.0f;
    float inv_duration = 1.0f;
    bool loop = false;
    float base_scale = 1.0f;
    float origin_y = 0.0f;
    float hit_time = -1.0f;
    float shake = 0.0f;
    uint32_t flags = 0;
    float pal[4][4] = {};
    std::vector<CompiledLayer> layers;
};

struct LightEntry {
    float wx, wy, wz;
    float r, g, b;
    float energy;
    float range;
};

struct TopLights {
    LightEntry items[MAX_LIGHTS];
    int count = 0;

    inline void clear() { count = 0; }

    inline void push(const LightEntry &e) {
        if (!(std::isfinite(e.energy) && e.energy > 1e-4f)) return;
        if (!std::isfinite(e.wx) || !std::isfinite(e.wy) || !std::isfinite(e.wz) || !std::isfinite(e.range)) return;
        if (count < MAX_LIGHTS) {
            items[count++] = e;
            return;
        }
        int min_i = 0;
        float min_e = items[0].energy;
        for (int i = 1; i < MAX_LIGHTS; ++i) {
            if (items[i].energy < min_e) {
                min_e = items[i].energy;
                min_i = i;
            }
        }
        if (e.energy > min_e) {
            items[min_i] = e;
        }
    }

    inline void merge_from(const TopLights &other) {
        for (int i = 0; i < other.count; ++i) {
            push(other.items[i]);
        }
    }
};

// Batch sink supporting both direct write into Godot buffers and thread-local staging
struct BatchSink {
    float *direct_ptr[BATCH_COUNT] = {};
    uint32_t direct_cap[BATCH_COUNT] = {};
    uint32_t counts[BATCH_COUNT] = {};
    std::vector<float> *staging[BATCH_COUNT] = {};
    bool use_staging = false;

    inline void emit(
        int batch,
        float xx, float yx, float zx, float ox,
        float xy, float yy, float zy, float oy,
        float xz, float yz, float zz, float oz,
        float r, float g, float b, float a,
        float cx, float cy, float cz, float cw) {
        if (!(std::isfinite(a) && a > 1e-4f)) return;
        if (!std::isfinite(ox) || !std::isfinite(oy) || !std::isfinite(oz)) return;
        if (use_staging) {
            uint32_t idx = counts[batch];
            if (idx >= direct_cap[batch]) return;
            std::vector<float> &vec = *staging[batch];
            size_t base = (size_t)idx * INSTANCE_STRIDE;
            if (base + INSTANCE_STRIDE > vec.size()) {
                size_t new_sz = std::max(base + INSTANCE_STRIDE * 64u, vec.size() * 2u);
                vec.resize(new_sz);
            }
            float *o = vec.data() + base;
            o[0] = xx;  o[1] = yx;  o[2] = zx;  o[3] = ox;
            o[4] = xy;  o[5] = yy;  o[6] = zy;  o[7] = oy;
            o[8] = xz;  o[9] = yz;  o[10] = zz; o[11] = oz;
            o[12] = r;  o[13] = g;  o[14] = b;  o[15] = a;
            o[16] = cx; o[17] = cy; o[18] = cz; o[19] = cw;
            counts[batch] = idx + 1u;
        } else {
            uint32_t idx = counts[batch];
            if (idx >= direct_cap[batch]) return;
            float *o = direct_ptr[batch] + (size_t)idx * INSTANCE_STRIDE;
            o[0] = xx;  o[1] = yx;  o[2] = zx;  o[3] = ox;
            o[4] = xy;  o[5] = yy;  o[6] = zy;  o[7] = oy;
            o[8] = xz;  o[9] = yz;  o[10] = zz; o[11] = oz;
            o[12] = r;  o[13] = g;  o[14] = b;  o[15] = a;
            o[16] = cx; o[17] = cy; o[18] = cz; o[19] = cw;
            counts[batch] = idx + 1u;
        }
    }
};

// Helper: emit using Euler YXZ + scale at world position
static inline void emit_euler(
    BatchSink &sink, int batch,
    Vec3 wp, Vec3 rot_yxz, Vec3 scale_xyz,
    float r, float g, float b, float a,
    float cx, float cy, float cz, float cw) {
    float cyr = std::cos(rot_yxz.y), syr = std::sin(rot_yxz.y);
    float cxr = std::cos(rot_yxz.x), sxr = std::sin(rot_yxz.x);
    float czr = std::cos(rot_yxz.z), szr = std::sin(rot_yxz.z);

    float xx = (cyr * czr + syr * sxr * szr) * scale_xyz.x;
    float xy = (cxr * szr) * scale_xyz.x;
    float xz = (-syr * czr + cyr * sxr * szr) * scale_xyz.x;

    float yx = (-cyr * szr + syr * sxr * czr) * scale_xyz.y;
    float yy = (cxr * czr) * scale_xyz.y;
    float yz = (syr * szr + cyr * sxr * czr) * scale_xyz.y;

    float zx = (syr * cxr) * scale_xyz.z;
    float zy = (-sxr) * scale_xyz.z;
    float zz = (cyr * cxr) * scale_xyz.z;

    sink.emit(batch,
              xx, yx, zx, wp.x,
              xy, yy, zy, wp.y,
              xz, yz, zz, wp.z,
              r, g, b, a,
              cx, cy, cz, cw);
}

// Helper: emit beam cylinder stretching from world A to world B
static inline void emit_beam_segment(
    BatchSink &sink, int batch,
    Vec3 A, Vec3 B, float rad_x, float rad_z, float len_scale, float roll_y,
    float r, float g, float b, float a,
    float cx, float cy, float cz, float cw) {
    Vec3 d = v3_sub(B, A);
    float len = v3_len(d);
    if (len < 1e-5f) return;
    float inv_len = 1.0f / len;
    Vec3 uy = {d.x * inv_len, d.y * inv_len, d.z * inv_len};
    Vec3 ux, uz;
    build_perp_frame(uy, ux, uz);

    if (std::fabs(roll_y) > 1e-4f) {
        float sr, cr;
        fast_sincosf(roll_y, sr, cr);
        Vec3 nux = {ux.x * cr + uz.x * sr, ux.y * cr + uz.y * sr, ux.z * cr + uz.z * sr};
        Vec3 nuz = {-ux.x * sr + uz.x * cr, -ux.y * sr + uz.y * cr, -ux.z * sr + uz.z * cr};
        ux = nux;
        uz = nuz;
    }

    float slen = len * len_scale;
    sink.emit(batch,
              ux.x * rad_x, uy.x * slen, uz.x * rad_z, A.x,
              ux.y * rad_x, uy.y * slen, uz.y * rad_z, A.y,
              ux.z * rad_x, uy.z * slen, uz.z * rad_z, A.z,
              r, g, b, a,
              cx, cy, cz, cw);
}

// Helper: emit faceted solid aligned along unit dir_y with optional twist
static inline void emit_aligned_solid(
    BatchSink &sink,
    Vec3 wp, Vec3 dir_y, float roll_y, Vec3 scale_xyz,
    float r, float g, float b, float a,
    float cx, float cy, float cz, float cw) {
    Vec3 uy = v3_norm(dir_y, Vec3{0.0f, 1.0f, 0.0f});
    Vec3 ux, uz;
    build_perp_frame(uy, ux, uz);
    if (std::fabs(roll_y) > 1e-4f) {
        float sr, cr;
        fast_sincosf(roll_y, sr, cr);
        Vec3 nux = {ux.x * cr + uz.x * sr, ux.y * cr + uz.y * sr, ux.z * cr + uz.z * sr};
        Vec3 nuz = {-ux.x * sr + uz.x * cr, -ux.y * sr + uz.y * cr, -ux.z * sr + uz.z * cr};
        ux = nux;
        uz = nuz;
    }
    sink.emit(BATCH_SHELL_SOLID,
              ux.x * scale_xyz.x, uy.x * scale_xyz.y, uz.x * scale_xyz.z, wp.x,
              ux.y * scale_xyz.x, uy.y * scale_xyz.y, uz.y * scale_xyz.z, wp.y,
              ux.z * scale_xyz.x, uy.z * scale_xyz.y, uz.z * scale_xyz.z, wp.z,
              r, g, b, a,
              cx, cy, cz, cw);
}

static inline void get_layer_colors(
    const CompiledLayer &L, const float pal[4][4],
    float c0_out[4], float c1_out[4]) {
    if (L.c0 < 0) {
        for (int k = 0; k < 4; ++k) {
            c0_out[k] = L.explicit_rgba[k];
            c1_out[k] = L.explicit_rgba[k];
        }
    } else {
        int i0 = L.c0 < 0 ? 0 : (L.c0 > 3 ? 3 : L.c0);
        int i1 = L.c1 < 0 ? 0 : (L.c1 > 3 ? 3 : L.c1);
        for (int k = 0; k < 4; ++k) {
            c0_out[k] = pal[i0][k];
            c1_out[k] = pal[i1][k];
        }
    }
}

// =========================================================================
// Analytic 3D Emitter, Multi-Bounce Floor Physics & Solenoidal Curl Kernel
// (shared by Burst, Stream, Solid — exact 1:1 parity with sim_gd.gd)
// =========================================================================

static inline void step_ballistic(Vec3 &p, Vec3 &v, float dt, float g, float d) {
    if (dt <= 0.0f) return;
    if (d > 1e-4f) {
        float x = d * dt;
        float e, dint, grav_disp;
        if (x < 0.15f) {
            dint = dt * (1.0f - x * (0.5f - x * (1.0f / 6.0f - x * (1.0f / 24.0f - x * (1.0f / 120.0f)))));
            grav_disp = 0.5f * dt * dt * (1.0f - x * (1.0f / 3.0f - x * (1.0f / 12.0f - x * (1.0f / 60.0f - x * (1.0f / 360.0f)))));
            e = 1.0f - x * (1.0f - x * (0.5f - x * (1.0f / 6.0f - x * (1.0f / 24.0f - x * (1.0f / 120.0f)))));
        } else {
            float inv_d = 1.0f / d;
            e = fast_exp_neg(x);
            dint = (1.0f - e) * inv_d;
            grav_disp = (dt - dint) * inv_d;
        }
        p.x += v.x * dint;
        p.y += v.y * dint + g * grav_disp;
        p.z += v.z * dint;
        v.x *= e;
        v.y = v.y * e + g * dint;
        v.z *= e;
    } else {
        p.x += v.x * dt;
        p.y += v.y * dt + 0.5f * g * dt * dt;
        p.z += v.z * dt;
        v.y += g * dt;
    }
}

static inline void eval_y_drag(float h, float vy, float g, float d, float t, float &out_y, float &out_vy) {
    float x = d * t;
    float e, dint, grav_disp;
    if (x < 0.15f) {
        dint = t * (1.0f - x * (0.5f - x * (1.0f / 6.0f - x * (1.0f / 24.0f - x * (1.0f / 120.0f)))));
        grav_disp = 0.5f * t * t * (1.0f - x * (1.0f / 3.0f - x * (1.0f / 12.0f - x * (1.0f / 60.0f - x * (1.0f / 360.0f)))));
        e = 1.0f - x * (1.0f - x * (0.5f - x * (1.0f / 6.0f - x * (1.0f / 24.0f - x * (1.0f / 120.0f)))));
    } else {
        float inv_d = 1.0f / d;
        e = fast_exp_neg(x);
        dint = (1.0f - e) * inv_d;
        grav_disp = (t - dint) * inv_d;
    }
    out_y = h + vy * dint + g * grav_disp;
    out_vy = vy * e + g * dint;
}

static inline float solve_floor_hit_time(float h, float vy, float g, float d, float t_hi, float y_hi_hint) {
    if (t_hi <= 0.0f) return 0.0f;
    if (h <= 1e-5f && (vy <= -1e-4f || (vy <= 1e-4f && g < -1e-5f))) return 0.0f;
    if (h < 0.0f) h = 0.0f;

    if (d <= 1e-4f) {
        if (std::fabs(g) < 1e-5f) {
            return (vy < -1e-5f) ? clampf_fast(-h / vy, 0.0f, t_hi) : 0.0f;
        }
        float disc = vy * vy - 2.0f * g * h;
        if (disc < 0.0f) return t_hi;
        float sq = std::sqrt(disc);
        float t_hit;
        if (vy >= 0.0f && g < 0.0f) {
            t_hit = (vy + sq) / (-g);
        } else {
            float denom = -vy + sq;
            t_hit = (denom > 1e-6f) ? ((2.0f * h) / denom) : 0.0f;
        }
        return clampf_fast(t_hit, 0.0f, t_hi);
    }

    float lo = 0.0f;
    float hi = t_hi;
    float y_lo = h;
    float y_hi = y_hi_hint;
    if (vy > 0.0f && g < -1e-5f) {
        float arg = 1.0f + (d * vy) / (-g);
        if (std::isfinite(arg) && arg > 1.0f) {
            float t_peak = std::log(arg) / d;
            if (std::isfinite(t_peak) && t_peak > 0.0f && t_peak < hi) {
                lo = t_peak;
                float dummy_vy;
                eval_y_drag(h, vy, g, d, lo, y_lo, dummy_vy);
            }
        }
    }

    if (y_lo <= 0.0f) return lo;
    if (y_hi >= 0.0f) return hi;

    float span_y = y_lo - y_hi;
    float t = (span_y > 1e-6f) ? (lo + (hi - lo) * (y_lo / span_y)) : (0.5f * (lo + hi));
    t = clampf_fast(t, lo, hi);

    // 2 safeguarded Newton-Raphson iterations on monotonic decreasing [lo, hi]
    for (int iter = 0; iter < 2; ++iter) {
        float yt, vyt;
        eval_y_drag(h, vy, g, d, t, yt, vyt);
        if (std::fabs(yt) < 1e-4f) break;
        if (yt > 0.0f) {
            lo = t;
        } else {
            hi = t;
        }
        float t_next = (std::isfinite(vyt) && vyt < -1e-5f) ? (t - yt / vyt) : (0.5f * (lo + hi));
        if (!(std::isfinite(t_next) && t_next > lo && t_next < hi)) {
            t_next = 0.5f * (lo + hi);
        }
        t = t_next;
    }
    return clampf_fast(t, 0.0f, t_hi);
}

// Divergence-free 3D solenoidal curl velocity field v_curl = curl(psi(p, t))
// Two coupled trigonometric vector-potential octaves (base + 2nd harmonic via double-angle)
// Analytical divergence: dvx/dx + dvy/dy + dvz/dz == 0 identically
static inline Vec3 eval_curl_noise_3d(Vec3 p, float t) {
    float a1 =  1.35f * p.x + 0.85f * p.y - 0.65f * p.z + t * 2.1f;
    float b1 = -0.75f * p.x + 1.40f * p.y + 0.90f * p.z + t * 1.7f + 2.0943951f;
    float c1 =  0.95f * p.x - 0.70f * p.y + 1.30f * p.z + t * 2.5f + 4.1887902f;

    float sa1, ca1, sb1, cb1, sc1, cc1;
    fast_sincosf(a1, sa1, ca1);
    fast_sincosf(b1, sb1, cb1);
    fast_sincosf(c1, sc1, cc1);

    // psi_x = 0.70*sin(b1) + 0.50*cos(c1) + 0.18*sin(2*b1) - 0.14*cos(2*c1)
    // psi_y = 0.70*sin(c1) + 0.50*cos(a1) + 0.18*sin(2*c1) - 0.14*cos(2*a1)
    // psi_z = 0.70*sin(a1) + 0.50*cos(b1) + 0.18*sin(2*a1) - 0.14*cos(2*b1)
    float da_s = 0.70f * ca1 + 0.36f * (2.0f * ca1 * ca1 - 1.0f);
    float da_c = (-0.50f + 0.56f * ca1) * sa1;
    float db_s = 0.70f * cb1 + 0.36f * (2.0f * cb1 * cb1 - 1.0f);
    float db_c = (-0.50f + 0.56f * cb1) * sb1;
    float dc_s = 0.70f * cc1 + 0.36f * (2.0f * cc1 * cc1 - 1.0f);
    float dc_c = (-0.50f + 0.56f * cc1) * sc1;

    float vx = (0.85f * da_s + 1.40f * db_c) - (1.30f * dc_s - 0.65f * da_c);
    float vy = (0.90f * db_s + 1.30f * dc_c) - (1.35f * da_s - 0.75f * db_c);
    float vz = (0.95f * dc_s + 1.35f * da_c) - (1.40f * db_s - 0.70f * dc_c);
    return {vx, vy, vz};
}

static inline void eval_emitted_motion(
    const CompiledLayer &L, int i, int count,
    float pu, float age_s, float origin_y,
    Vec3 base_p, Vec3 dir_axis, float span_len,
    float r1, float r2, float r3, float r4,
    Vec3 &out_lp, Vec3 &out_lv,
    int &out_bounce_count, bool &out_grounded) {
    out_bounce_count = 0;
    out_grounded = false;
    if (!std::isfinite(age_s) || age_s < 0.0f) age_s = 0.0f;

    float spd = L.speed * (0.65f + 0.70f * r4);

    // Physical material properties for ground plane collision (shared across ALL emit modes)
    float floor_y = 0.03f;
    float restitution = 0.58f;
    float friction = 0.24f;
    float yaw_scatter = 0.18f;
    bool is_fluid = false;

    if (L.kind == KIND_SOLID) {
        float s_var = 0.70f + 0.60f * r4;
        float min_xz = std::min(std::fabs(L.scale0.x), std::fabs(L.scale0.z));
        floor_y = clampf_fast(std::max(0.08f, 0.22f * min_xz * s_var), 0.08f, 0.24f);
        restitution = 0.42f;
        friction = 0.50f;
        yaw_scatter = 0.14f;
    } else if (L.style == PARTICLE_BLOOD || L.style == PARTICLE_FROST) {
        floor_y = 0.03f;
        restitution = 0.22f;
        friction = 0.62f;
        yaw_scatter = 0.08f;
    } else if (L.style == PARTICLE_SMOKE || L.style == PARTICLE_ASH || L.batch_mode == MODE_ALPHA) {
        floor_y = 0.06f;
        is_fluid = true;
    }

    if (L.emit_mode == EMIT_ORBIT) {
        float rad = std::max(0.25f, L.spread) * (0.70f + 0.55f * r2);
        float omega = (std::fabs(L.swirl) > 1e-3f) ? L.swirl : std::max(1.5f, spd);
        float ang = r1 * TAU_F + age_s * omega;
        float incl = (r3 - 0.5f) * 0.75f;
        float sa, ca, sy, cy;
        fast_sincosf(ang, sa, ca);
        fast_sincosf(ang + r4 * TAU_F, sy, cy);
        float y_off = sy * rad * incl + (r3 - 0.5f) * std::max(0.2f, span_len) * 0.5f;
        out_lp = {base_p.x + ca * rad, base_p.y + y_off, base_p.z + sa * rad};
        out_lv = {-sa * rad * omega, cy * rad * incl * omega, ca * rad * omega};
        if (out_lp.y < floor_y) {
            out_lp.y = floor_y;
            if (out_lv.y < 0.0f) out_lv.y = 0.0f;
        }
        return;
    }

    auto make_u_dir = [&]() -> Vec3 {
        float z_sph = r1 * 2.0f - 1.0f;
        float phi_sph = r2 * TAU_F;
        float r_xy = std::sqrt(std::max(0.0f, 1.0f - z_sph * z_sph));
        float sp, cp;
        fast_sincosf(phi_sph, sp, cp);
        return {r_xy * cp, z_sph, r_xy * sp};
    };

    if (L.emit_mode == EMIT_IMPLODE) {
        Vec3 u_dir = make_u_dir();
        float rad = std::max(0.4f, L.spread) * (0.65f + 0.65f * r3);
        float rem = 1.0f - pu * pu;
        float ang_swirl = L.swirl * pu * 2.0f;
        float ss, cs;
        fast_sincosf(ang_swirl, ss, cs);
        Vec3 rd = {u_dir.x * cs - u_dir.z * ss, u_dir.y, u_dir.x * ss + u_dir.z * cs};
        out_lp = v3_add(base_p, v3_mul(rd, rad * rem));
        out_lv = v3_mul(rd, -rad * (0.6f + 2.0f * pu));
        if (out_lp.y < floor_y) {
            out_lp.y = floor_y;
            if (out_lv.y < 0.0f) out_lv.y = 0.0f;
        }
        return;
    }

    Vec3 p_init = base_p;
    Vec3 v_init = {0.0f, 0.0f, 0.0f};

    switch (L.emit_mode) {
        case EMIT_SPHERE: {
            Vec3 u_dir = make_u_dir();
            float r_rad = L.spread * std::sqrt(r3);
            p_init = v3_add(base_p, v3_mul(u_dir, r_rad));
            v_init = v3_mul(u_dir, spd);
            break;
        }
        case EMIT_CONE: {
            float cone_ang = std::max(0.12f, L.arc_span * 1.15f);
            Vec3 tx, tz;
            build_perp_frame(dir_axis, tx, tz);
            float theta = cone_ang * std::sqrt(r1);
            float phi = r2 * TAU_F;
            float st, ct, sp, cp;
            fast_sincosf(theta, st, ct);
            fast_sincosf(phi, sp, cp);
            Vec3 cdir = {
                dir_axis.x * ct + (tx.x * cp + tz.x * sp) * st,
                dir_axis.y * ct + (tx.y * cp + tz.y * sp) * st,
                dir_axis.z * ct + (tx.z * cp + tz.z * sp) * st
            };
            p_init = v3_add(base_p, v3_mul(cdir, L.spread * r3 * 0.35f));
            v_init = v3_mul(cdir, spd);
            break;
        }
        case EMIT_RING: {
            float span_ang = std::max(0.1f, L.arc_span) * TAU_F;
            float phi = (((float)i + r1 * 0.45f) / (float)std::max(1, count)) * span_ang;
            float rad = std::max(0.15f, L.spread) * (0.82f + 0.34f * r3);
            float sp, cp;
            fast_sincosf(phi, sp, cp);
            p_init = {base_p.x + cp * rad, base_p.y + (r2 - 0.5f) * L.spread * 0.14f, base_p.z + sp * rad};
            v_init = {cp * spd, (r3 - 0.25f) * spd * 0.35f, sp * spd};
            break;
        }
        case EMIT_CYLINDER: {
            float rad = std::max(0.1f, L.spread) * std::sqrt(r1);
            float phi = r2 * TAU_F;
            float sp, cp;
            fast_sincosf(phi, sp, cp);
            float h = r3 * std::max(0.2f, span_len);
            p_init = {base_p.x + cp * rad, base_p.y + h, base_p.z + sp * rad};
            v_init = {
                dir_axis.x * spd + cp * spd * 0.22f,
                dir_axis.y * spd,
                dir_axis.z * spd + sp * spd * 0.22f
            };
            break;
        }
        case EMIT_HELIX: {
            float phi = (float)i * 2.3999632f + r1 * 0.5f;
            float rad = std::max(0.15f, L.spread) * (0.72f + 0.50f * r2);
            float sp, cp;
            fast_sincosf(phi, sp, cp);
            p_init = {base_p.x + cp * rad, base_p.y + r3 * std::max(0.2f, span_len) * 0.35f, base_p.z + sp * rad};
            v_init = {-sp * spd * 0.35f, spd, cp * spd * 0.35f};
            break;
        }
        case EMIT_BOX_RAIN: {
            float hx = std::max(0.5f, L.spread);
            float y_lo = std::max(0.05f, std::min(L.pos0.y, L.pos1.y) + origin_y);
            float y_hi = std::max(y_lo + 0.5f, std::max(L.pos0.y, L.pos1.y) + origin_y);
            float y_span = y_hi - y_lo;
            p_init = {
                base_p.x + (r1 - 0.5f) * 2.0f * hx,
                y_lo + r2 * y_span,
                base_p.z + (r3 - 0.5f) * 2.0f * hx
            };
            v_init = v3_mul(dir_axis, spd);
            break;
        }
        case EMIT_LINE: {
            Vec3 u_dir = make_u_dir();
            Vec3 tx, tz;
            build_perp_frame(dir_axis, tx, tz);
            Vec3 base_line = v3_lerp(L.pos0, L.pos1, r1);
            base_line.y += origin_y;
            float jx = (r2 - 0.5f) * L.spread * 0.5f;
            float jz = (r3 - 0.5f) * L.spread * 0.5f;
            p_init = {
                base_line.x + tx.x * jx + tz.x * jz,
                base_line.y + tx.y * jx + tz.y * jz,
                base_line.z + tx.z * jx + tz.z * jz
            };
            v_init = v3_add(v3_mul(dir_axis, spd * 0.45f), v3_mul(u_dir, spd * 0.55f));
            break;
        }
        default: {
            Vec3 u_dir = make_u_dir();
            p_init = v3_add(base_p, v3_mul(u_dir, L.spread * r3));
            v_init = v3_mul(u_dir, spd);
            break;
        }
    }

    // First evaluate unconstrained closed-form drag + gravity integration (fast path for airborne particles)
    Vec3 lp = p_init;
    Vec3 cv = v_init;
    step_ballistic(lp, cv, age_s, L.gravity, L.drag);

    // Analytical Multi-Bounce Ground Plane Collision / Fluid Ground-Impingement Wall-Jet
    bool floor_active = false;
    if (L.emit_mode != EMIT_BOX_RAIN && (L.gravity < -0.05f || lp.y < floor_y)) {
        floor_active = true;
        bool dip_check = (L.gravity > 1e-5f && v_init.y < -1e-4f);
        bool needs_floor_solve = (p_init.y < floor_y) || (lp.y < floor_y) || dip_check;

        if (needs_floor_solve) {
            Vec3 p_cur = p_init;
            Vec3 v_cur = v_init;
            bool lifted_init = false;
            if (p_cur.y < floor_y) {
                p_cur.y = floor_y;
                lifted_init = true;
            }

            if (is_fluid) {
                // Fluid Ground-Impingement Wall-Jet Deflection with Kelvin-Helmholtz vortex roll-up
                Vec3 p_end = lp;
                Vec3 v_end = cv;
                if (lifted_init) {
                    p_end = p_cur;
                    v_end = v_cur;
                    step_ballistic(p_end, v_end, age_s, L.gravity, L.drag);
                }
                bool will_hit = (p_end.y < floor_y) || (p_cur.y <= floor_y + 1e-5f && v_cur.y < -0.02f);
                float search_hi = age_s;
                float y_hi_hint = p_end.y - floor_y;
                if (!will_hit && dip_check) {
                    float t_min = (L.drag > 1e-4f)
                        ? (std::log(1.0f + (L.drag * (-v_cur.y)) / L.gravity) / L.drag)
                        : (-v_cur.y / L.gravity);
                    if (std::isfinite(t_min) && t_min > 0.0f && t_min < age_s) {
                        Vec3 pm = p_cur, vm = v_cur;
                        step_ballistic(pm, vm, t_min, L.gravity, L.drag);
                        if (pm.y < floor_y) {
                            will_hit = true;
                            search_hi = t_min;
                            y_hi_hint = pm.y - floor_y;
                        }
                    }
                }

                if (will_hit) {
                    float t_hit = solve_floor_hit_time(p_cur.y - floor_y, v_cur.y, L.gravity, L.drag, search_hi, y_hi_hint);
                    if (t_hit > 0.0f) {
                        step_ballistic(p_cur, v_cur, t_hit, L.gravity, L.drag);
                    }
                    p_cur.y = floor_y;
                    float t_jet = std::max(0.0f, age_s - t_hit);
                    float v_down = std::max(0.0f, -v_cur.y);

                    // Outward radial unit vector from emitter base_p along floor
                    float dx = p_cur.x - base_p.x;
                    float dz = p_cur.z - base_p.z;
                    float r2_xz = dx * dx + dz * dz;
                    float rx, rz;
                    if (r2_xz > 1e-6f) {
                        float inv_r = 1.0f / std::sqrt(r2_xz);
                        rx = dx * inv_r;
                        rz = dz * inv_r;
                    } else {
                        fast_sincosf(r2 * TAU_F, rz, rx);
                    }

                    // Convert downward impact momentum into outward radial horizontal surge
                    float jet_boost = v_down * (0.68f + 0.24f * r3);
                    float vx0 = v_cur.x * 0.78f + rx * jet_boost;
                    float vz0 = v_cur.z * 0.78f + rz * jet_boost;

                    float d_jet = std::max(L.drag, 1.35f) + 0.65f;
                    float ej = fast_exp_neg(d_jet * t_jet);
                    float dint_j = (1.0f - ej) / d_jet;

                    p_cur.x += vx0 * dint_j;
                    p_cur.z += vz0 * dint_j;
                    v_cur.x = vx0 * ej;
                    v_cur.z = vz0 * ej;

                    // Gentle upward Kelvin-Helmholtz vortex roll-up along floor
                    float rollup_amp = std::min(0.85f, 0.14f + v_down * 0.12f) * (0.65f + 0.70f * r4);
                    float eroll = fast_exp_neg(t_jet * 2.2f);
                    float u_roll = 1.0f - eroll;
                    float kh_mod = 0.80f + 0.20f * fast_sinf(t_jet * 3.8f + r1 * TAU_F);
                    p_cur.y = floor_y + rollup_amp * u_roll * kh_mod;
                    v_cur.y = rollup_amp * 2.2f * eroll * 0.80f;

                    out_bounce_count = 1;
                    out_grounded = true;
                    lp = p_cur;
                    cv = v_cur;
                } else {
                    lp = p_end;
                    cv = v_end;
                }
            } else {
                // Analytical Multi-Bounce Solver (up to 3 bounces + Coulomb floor skidding to rest)
                constexpr int MAX_BOUNCES = 3;
                float rem = age_s;
                int bcount = 0;
                bool is_grounded = false;

                for (int b = 0; b <= MAX_BOUNCES && rem > 1e-5f; ++b) {
                    Vec3 p_end, v_end;
                    if (b == 0 && !lifted_init) {
                        p_end = lp;
                        v_end = cv;
                    } else {
                        p_end = p_cur;
                        v_end = v_cur;
                        step_ballistic(p_end, v_end, rem, L.gravity, L.drag);
                    }

                    bool will_hit = (p_end.y < floor_y) || (p_cur.y <= floor_y + 1e-5f && v_cur.y < -0.02f);
                    float search_hi = rem;
                    float y_hi_hint = p_end.y - floor_y;
                    if (!will_hit && L.gravity > 1e-5f && v_cur.y < -1e-4f) {
                        float t_min = (L.drag > 1e-4f)
                            ? (std::log(1.0f + (L.drag * (-v_cur.y)) / L.gravity) / L.drag)
                            : (-v_cur.y / L.gravity);
                        if (std::isfinite(t_min) && t_min > 0.0f && t_min < rem) {
                            Vec3 pm = p_cur, vm = v_cur;
                            step_ballistic(pm, vm, t_min, L.gravity, L.drag);
                            if (pm.y < floor_y) {
                                will_hit = true;
                                search_hi = t_min;
                                y_hi_hint = pm.y - floor_y;
                            }
                        }
                    }

                    if (!will_hit) {
                        p_cur = p_end;
                        v_cur = v_end;
                        rem = 0.0f;
                        break;
                    }

                    float t_hit = solve_floor_hit_time(p_cur.y - floor_y, v_cur.y, L.gravity, L.drag, search_hi, y_hi_hint);
                    if (t_hit > 0.0f) {
                        step_ballistic(p_cur, v_cur, t_hit, L.gravity, L.drag);
                    }
                    p_cur.y = floor_y;
                    rem = std::max(0.0f, rem - t_hit);
                    ++bcount;

                    float impact_vy = std::max(0.0f, -v_cur.y);
                    float new_vy = impact_vy * restitution;
                    float tang_keep = 1.0f - friction;
                    v_cur.x *= tang_keep;
                    v_cur.z *= tang_keep;

                    if (yaw_scatter > 1e-4f) {
                        float jb = (((b & 1) == 0) ? (r2 - 0.5f) : (r3 - 0.5f)) * 2.0f;
                        float ang_def = jb * yaw_scatter;
                        float sd, cd;
                        fast_sincosf(ang_def, sd, cd);
                        float nvx = v_cur.x * cd - v_cur.z * sd;
                        float nvz = v_cur.x * sd + v_cur.z * cd;
                        v_cur.x = nvx;
                        v_cur.z = nvz;
                    }

                    if (b == MAX_BOUNCES || new_vy < 0.35f) {
                        is_grounded = true;
                        v_cur.y = 0.0f;
                        break;
                    }
                    v_cur.y = new_vy;
                }

                // Smooth Coulomb floor skidding / rolling deceleration to rest
                if (is_grounded && rem > 1e-5f) {
                    float vh2 = v_cur.x * v_cur.x + v_cur.z * v_cur.z;
                    if (vh2 > 1e-8f) {
                        float vh = std::sqrt(vh2);
                        float g_mag = std::max(4.0f, -L.gravity);
                        float a_fric = (0.35f + friction * 1.40f) * g_mag;
                        float t_stop = vh / a_fric;
                        float ts = std::min(rem, t_stop);
                        float dist = vh * ts - 0.5f * a_fric * ts * ts;
                        float vh_end = std::max(0.0f, vh - a_fric * rem);
                        float inv_vh = 1.0f / vh;
                        p_cur.x += v_cur.x * inv_vh * dist;
                        p_cur.z += v_cur.z * inv_vh * dist;
                        v_cur.x *= (vh_end * inv_vh);
                        v_cur.z *= (vh_end * inv_vh);
                    } else {
                        v_cur.x = 0.0f;
                        v_cur.z = 0.0f;
                    }
                    p_cur.y = floor_y;
                    v_cur.y = 0.0f;
                }

                if (p_cur.y < floor_y) {
                    p_cur.y = floor_y;
                    if (v_cur.y < 0.0f) v_cur.y = 0.0f;
                }

                out_bounce_count = bcount;
                out_grounded = is_grounded;
                lp = p_cur;
                cv = v_cur;
            }
        }
    }

    // Orbital swirl around local Y axis through pos0
    if (std::fabs(L.swirl) > 1e-4f) {
        float ang = L.swirl * age_s;
        float sa, ca;
        fast_sincosf(ang, sa, ca);
        float rx = lp.x - L.pos0.x;
        float rz = lp.z - L.pos0.z;
        float nrx = rx * ca - rz * sa;
        float nrz = rx * sa + rz * ca;
        lp.x = L.pos0.x + nrx;
        lp.z = L.pos0.z + nrz;
        float vx = cv.x * ca - cv.z * sa - nrz * L.swirl;
        float vz = cv.x * sa + cv.z * ca + nrx * L.swirl;
        cv.x = vx;
        cv.z = vz;
    }

    // True Divergence-Free 3D Solenoidal Curl-Noise Turbulence (v_curl = curl(psi(lp, t)))
    if (std::fabs(L.turbulence) > 1e-4f) {
        Vec3 vc = eval_curl_noise_3d(lp, age_s);
        float amp = L.turbulence * (0.25f + 0.75f * pu);
        float ground_atten = out_grounded ? ((L.kind == KIND_SOLID) ? 0.08f : 0.45f) : 1.0f;
        float disp_s = amp * 0.72f * ground_atten;
        float vel_s = L.turbulence * (0.85f + 0.65f * pu) * ground_atten;

        lp.x += vc.x * disp_s;
        lp.y += vc.y * disp_s * (out_grounded ? 0.20f : 0.78f);
        lp.z += vc.z * disp_s;

        cv.x += vc.x * vel_s;
        cv.y += vc.y * vel_s * (out_grounded ? 0.15f : 0.78f);
        cv.z += vc.z * vel_s;

        if (L.emit_mode != EMIT_BOX_RAIN && lp.y < floor_y) {
            lp.y = floor_y;
            if (cv.y < 0.0f) cv.y = 0.0f;
        }
    }

    // Keep falling weather wrapped cleanly above ground
    if (L.emit_mode == EMIT_BOX_RAIN) {
        float y_lo = std::max(0.05f, std::min(L.pos0.y, L.pos1.y) + origin_y);
        float y_hi = std::max(y_lo + 0.5f, std::max(L.pos0.y, L.pos1.y) + origin_y);
        float y_span = y_hi - y_lo;
        float wrapped = std::fmod(std::fmod(lp.y - y_lo, y_span) + y_span, y_span);
        if (!std::isfinite(wrapped)) wrapped = 0.0f;
        lp.y = y_lo + wrapped;
    }

    if (!std::isfinite(lp.x) || !std::isfinite(lp.y) || !std::isfinite(lp.z)) {
        lp = base_p;
        if (floor_active && lp.y < floor_y) lp.y = floor_y;
    }
    if (!std::isfinite(cv.x) || !std::isfinite(cv.y) || !std::isfinite(cv.z)) {
        cv = {0.0f, 0.0f, 0.0f};
    }

    out_lp = lp;
    out_lv = cv;
}

// =========================================================================
// Analytical 3D Scene-Collider Deflection (exact 1:1 parity with sim_gd.gd)
// =========================================================================

struct SceneCollider {
    int type;      // 1 = capsule/cyl, 2 = shield disc, 3 = outer curb
    float a, b, c; // Type 1: cx, y_min, cz | Type 2: cx, cy, cz | Type 3: cx, floor_y, cz
    float d, e, f; // Type 1: y_max, radius, restitution | Type 2: nx, ny, nz | Type 3: max_height, inner_radius, restitution
    float g;       // Type 1: flags | Type 2: radius | Type 3: 0.0
};

static inline bool apply_scene_colliders(
    const SceneCollider *colliders,
    int collider_count,
    Vec3 launch_p,
    Vec3 &wp,
    Vec3 &wv,
    bool is_soft,
    float r1,
    float r2,
    float r3) {
    const Vec3 orig_wp = wp;
    const Vec3 orig_wv = wv;
    const float floor_clamp = std::min(orig_wp.y, 0.03f);
    Vec3 seg_start = launch_p;
    bool deflected = false;

    for (int ci = 0; ci < collider_count; ++ci) {
        const SceneCollider &col = colliders[ci];
        if (col.type == 2) {
            // Type 2: Oriented Shield Disc / Deflector Plane
            const Vec3 center = {col.a, col.b, col.c};
            const Vec3 n = {col.d, col.e, col.f};
            const float rad = col.g;
            const float rad2 = rad * rad;

            const float d0 = v3_dot(v3_sub(seg_start, center), n);
            const float d1 = v3_dot(v3_sub(wp, center), n);

            bool hit = false;
            Vec3 hit_p = wp;
            Vec3 rem = {0.0f, 0.0f, 0.0f};

            if (d0 >= -0.02f && d1 < 0.05f && (d0 - d1) > 1e-5f) {
                const float t_hit = clamp01(d0 / (d0 - d1));
                const Vec3 hp = v3_lerp(seg_start, wp, t_hit);
                const Vec3 off = v3_sub(hp, center);
                const float off_n = v3_dot(off, n);
                const Vec3 tang = v3_sub(off, v3_mul(n, off_n));
                if (v3_dot(tang, tang) <= rad2) {
                    hit = true;
                    hit_p = v3_add(center, tang);
                    rem = v3_sub(wp, hit_p);
                }
            }

            if (!hit) {
                const float vn_chk = v3_dot(wv, n);
                if (d1 >= -0.12f && d1 <= 0.12f && vn_chk < -1e-4f) {
                    const Vec3 off = v3_sub(wp, center);
                    const Vec3 tang = v3_sub(off, v3_mul(n, d1));
                    if (v3_dot(tang, tang) <= rad2) {
                        hit = true;
                        hit_p = v3_add(center, tang);
                        rem = v3_sub(wp, hit_p);
                    }
                }
            }

            if (hit) {
                deflected = true;
                Vec3 tx, tz;
                build_perp_frame(n, tx, tz);
                const Vec3 surf_p = v3_add(hit_p, v3_mul(n, 0.05f));
                const float vn = v3_dot(wv, n);
                const float rem_n = v3_dot(rem, n);
                const Vec3 rem_t = v3_sub(rem, v3_mul(n, rem_n));
                const float pen = (rem_n < 0.0f) ? (-rem_n) : 0.0f;

                if (is_soft) {
                    const Vec3 off_t = v3_sub(hit_p, center);
                    const float ot_len = v3_len(off_t);
                    const Vec3 rad_dir = (ot_len > 1e-5f) ? v3_mul(off_t, 1.0f / ot_len) : tx;
                    wp = v3_add(surf_p, v3_add(v3_mul(rem_t, 0.75f),
                                               v3_add(v3_mul(rad_dir, pen * 0.55f),
                                                      v3_mul(n, pen * 0.18f + 0.03f * r3))));
                    if (vn < 0.0f) {
                        wv = v3_add(v3_sub(wv, v3_mul(n, vn)),
                                    v3_add(v3_mul(rad_dir, (-vn) * 0.45f),
                                           v3_mul(n, (-vn) * 0.15f)));
                    }
                } else {
                    constexpr float E_SHIELD = 0.78f;
                    if (vn < 0.0f) {
                        const float imp = (1.0f + E_SHIELD) * vn;
                        wv = v3_sub(wv, v3_mul(n, imp));
                        const float scat = (-vn) * 0.24f;
                        wv = v3_add(wv, v3_add(v3_mul(tx, (r1 - 0.5f) * scat),
                                               v3_mul(tz, (r2 - 0.5f) * scat)));
                    }
                    if (pen > 1e-5f) {
                        Vec3 ref_disp = v3_add(v3_mul(rem_t, 0.88f), v3_mul(n, pen * E_SHIELD));
                        ref_disp = v3_add(ref_disp, v3_add(v3_mul(tx, (r1 - 0.5f) * pen * 0.22f),
                                                           v3_mul(tz, (r2 - 0.5f) * pen * 0.22f)));
                        wp = v3_add(surf_p, ref_disp);
                    } else {
                        const float pro_push = std::max(0.0f, 0.12f - d1) * E_SHIELD;
                        wp = v3_add(surf_p, v3_add(v3_mul(n, pro_push),
                                                   v3_add(v3_mul(tx, (r1 - 0.5f) * pro_push * 0.35f),
                                                          v3_mul(tz, (r2 - 0.5f) * pro_push * 0.35f))));
                    }
                    const float d_after = v3_dot(v3_sub(wp, center), n);
                    if (d_after < 0.05f) {
                        wp = v3_add(wp, v3_mul(n, 0.05f - d_after));
                    }
                }
                if (wp.y < floor_clamp) wp.y = floor_clamp;
                seg_start = surf_p;
            }
        } else if (col.type == 1) {
            // Type 1: Vertical Capsule/Cylinder
            const float cx = col.a;
            const float y_lo = col.b;
            const float cz = col.c;
            const float y_hi = col.d;
            const float rad = col.e;
            const float rest = col.f;
            const float surf_r = rad + 0.03f;

            bool hit = false;
            float hit_py = wp.y;
            float nx = 1.0f;
            float nz = 0.0f;
            float rem_x = 0.0f;
            float rem_y = 0.0f;
            float rem_z = 0.0f;

            const float sx = seg_start.x - cx;
            const float sz = seg_start.z - cz;
            const float c_val = sx * sx + sz * sz - rad * rad;

            if (c_val >= 0.0f) {
                const float seg_x = wp.x - seg_start.x;
                const float seg_y = wp.y - seg_start.y;
                const float seg_z = wp.z - seg_start.z;
                const float a_q = seg_x * seg_x + seg_z * seg_z;
                if (a_q > 1e-5f) {
                    const float b_q = 2.0f * (sx * seg_x + sz * seg_z);
                    const float disc = b_q * b_q - 4.0f * a_q * c_val;
                    if (disc >= 0.0f) {
                        const float t_hit = (-b_q - std::sqrt(disc)) / (2.0f * a_q);
                        if (t_hit >= 0.0f && t_hit <= 1.0f) {
                            const float hy = seg_start.y + seg_y * t_hit;
                            if (hy >= y_lo - 0.05f && hy <= y_hi + 0.05f) {
                                hit = true;
                                const float hit_px = seg_start.x + seg_x * t_hit;
                                const float hit_pz = seg_start.z + seg_z * t_hit;
                                hit_py = hy;
                                const float hx = hit_px - cx;
                                const float hz = hit_pz - cz;
                                const float hlen = std::sqrt(hx * hx + hz * hz);
                                if (hlen > 1e-5f) {
                                    nx = hx / hlen;
                                    nz = hz / hlen;
                                }
                                rem_x = wp.x - hit_px;
                                rem_y = wp.y - hit_py;
                                rem_z = wp.z - hit_pz;
                            }
                        }
                    }
                }
            }

            if (!hit && wp.y >= y_lo - 0.05f && wp.y <= y_hi + 0.05f) {
                const float dx = wp.x - cx;
                const float dz = wp.z - cz;
                const float d2 = dx * dx + dz * dz;
                if (d2 < rad * rad) {
                    hit = true;
                    float pen = surf_r;
                    if (d2 > 1e-10f) {
                        const float dlen = std::sqrt(d2);
                        nx = dx / dlen;
                        nz = dz / dlen;
                        pen = surf_r - dlen;
                    } else {
                        const float vh2 = wv.x * wv.x + wv.z * wv.z;
                        if (vh2 > 1e-6f) {
                            const float inv_vh = 1.0f / std::sqrt(vh2);
                            nx = -wv.x * inv_vh;
                            nz = -wv.z * inv_vh;
                        } else {
                            nx = (r1 >= 0.5f) ? 1.0f : -1.0f;
                            nz = 0.0f;
                        }
                    }
                    hit_py = wp.y;
                    rem_x = -nx * pen;
                    rem_y = 0.0f;
                    rem_z = -nz * pen;
                }
            }

            if (hit) {
                deflected = true;
                const float px_surf = cx + nx * surf_r;
                const float pz_surf = cz + nz * surf_r;
                const float tx = -nz;
                const float tz = nx;
                const float vn = wv.x * nx + wv.z * nz;

                if (is_soft) {
                    const float vt = wv.x * tx + wv.z * tz;
                    const float rem_t = rem_x * tx + rem_z * tz;
                    const float rem_in = -(rem_x * nx + rem_z * nz);
                    const float pen_in = (rem_in > 0.0f) ? rem_in : 0.0f;
                    float wrap_sign = (r1 >= 0.5f) ? 1.0f : -1.0f;
                    if (std::fabs(rem_t) > 1e-4f) {
                        wrap_sign = (rem_t >= 0.0f) ? 1.0f : -1.0f;
                    } else if (std::fabs(vt) > 1e-4f) {
                        wrap_sign = (vt >= 0.0f) ? 1.0f : -1.0f;
                    }
                    const float wrap_dist = std::min(surf_r * 1.4f, std::fabs(rem_t) * 0.85f + pen_in * 0.60f);
                    float wx = px_surf + tx * (wrap_sign * wrap_dist) + nx * (pen_in * 0.15f);
                    float wz = pz_surf + tz * (wrap_sign * wrap_dist) + nz * (pen_in * 0.15f);
                    const float ox = wx - cx;
                    const float oz = wz - cz;
                    const float olen = std::sqrt(ox * ox + oz * oz);
                    if (olen > 1e-5f && olen < surf_r) {
                        const float s_push = surf_r / olen;
                        wx = cx + ox * s_push;
                        wz = cz + oz * s_push;
                    }
                    wp.x = wx;
                    wp.y = hit_py + rem_y * 0.65f + pen_in * (0.28f + 0.18f * r3);
                    wp.z = wz;
                    if (vn < 0.0f) {
                        wv.x = wv.x - vn * nx + tx * (wrap_sign * (-vn) * 0.45f);
                        wv.z = wv.z - vn * nz + tz * (wrap_sign * (-vn) * 0.45f);
                        wv.y += (-vn) * 0.25f;
                    }
                } else {
                    if (vn < 0.0f) {
                        const float imp = (1.0f + rest) * vn;
                        wv.x -= imp * nx;
                        wv.z -= imp * nz;
                        const float scat = (r2 - 0.5f) * 0.22f * (-vn);
                        wv.x += tx * scat;
                        wv.z += tz * scat;
                        wv.y += (r3 - 0.35f) * 0.16f * (-vn);
                    }
                    const float rem_n = rem_x * nx + rem_z * nz;
                    float ref_x = 0.0f;
                    float ref_y = 0.0f;
                    float ref_z = 0.0f;
                    if (rem_n < 0.0f) {
                        const float pen_in = -rem_n;
                        ref_x = (rem_x - rem_n * nx) * 0.85f + (pen_in * rest) * nx + tx * ((r2 - 0.5f) * 0.18f * pen_in);
                        ref_z = (rem_z - rem_n * nz) * 0.85f + (pen_in * rest) * nz + tz * ((r2 - 0.5f) * 0.18f * pen_in);
                        ref_y = rem_y * 0.85f + pen_in * (r3 - 0.35f) * 0.14f;
                    }
                    wp.x = px_surf + ref_x;
                    wp.y = hit_py + ref_y;
                    wp.z = pz_surf + ref_z;
                    const float ox = wp.x - cx;
                    const float oz = wp.z - cz;
                    const float o2 = ox * ox + oz * oz;
                    if (o2 < surf_r * surf_r) {
                        if (o2 > 1e-10f) {
                            const float inv_o = surf_r / std::sqrt(o2);
                            wp.x = cx + ox * inv_o;
                            wp.z = cz + oz * inv_o;
                        } else {
                            wp.x = px_surf;
                            wp.z = pz_surf;
                        }
                    }
                }
                if (wp.y < floor_clamp) wp.y = floor_clamp;
                seg_start = {px_surf, hit_py, pz_surf};
            }
        } else if (col.type == 3) {
            // Type 3: Arena Outer Curb Inward Cylinder Containment
            const float cx = col.a;
            const float floor_y = col.b;
            const float cz = col.c;
            const float max_h = col.d;
            const float inner_r = col.e;
            const float rest = col.f;

            if (wp.y <= floor_y + max_h) {
                const float dx = wp.x - cx;
                const float dz = wp.z - cz;
                const float d2 = dx * dx + dz * dz;
                if (d2 > inner_r * inner_r) {
                    deflected = true;
                    const float dlen = std::sqrt(d2);
                    const float rx = dx / dlen;
                    const float rz = dz / dlen;
                    const float nx = -rx;
                    const float nz = -rz;
                    const float over = dlen - inner_r;
                    const float vn = wv.x * nx + wv.z * nz;

                    if (is_soft) {
                        const float clamp_r = std::max(0.0f, inner_r - 0.04f);
                        wp.x = cx + rx * clamp_r;
                        wp.z = cz + rz * clamp_r;
                        wp.y += over * 0.25f;
                        if (vn < 0.0f) {
                            wv.x -= vn * nx;
                            wv.z -= vn * nz;
                            wv.y += (-vn) * 0.20f;
                        }
                    } else {
                        if (vn < 0.0f) {
                            const float imp = (1.0f + rest) * vn;
                            wv.x -= imp * nx;
                            wv.z -= imp * nz;
                        }
                        const float inward = std::min(over * rest, inner_r * 0.5f);
                        const float new_r = std::max(0.0f, inner_r - 0.03f - inward);
                        wp.x = cx + rx * new_r;
                        wp.z = cz + rz * new_r;
                    }
                    if (wp.y < floor_clamp) wp.y = floor_clamp;
                }
            }
        }
    }

    // 2nd-pass strict post-deflection non-penetration (cylinders then shields, 1:1 with sim_gd.gd)
    if (deflected && collider_count > 1) {
        for (int ci = 0; ci < collider_count; ++ci) {
            const SceneCollider &col = colliders[ci];
            if (col.type != 1) continue;
            const float y_lo = col.b - 0.05f;
            const float y_hi = col.d + 0.05f;
            if (wp.y < y_lo || wp.y > y_hi) continue;
            const float surf_r = col.e + 0.03f;
            const float dx = wp.x - col.a;
            const float dz = wp.z - col.c;
            const float d2 = dx * dx + dz * dz;
            if (d2 < surf_r * surf_r) {
                if (d2 > 1e-10f) {
                    const float inv_d = surf_r / std::sqrt(d2);
                    wp.x = col.a + dx * inv_d;
                    wp.z = col.c + dz * inv_d;
                } else {
                    wp.x = col.a + surf_r;
                }
            }
        }
        for (int ci = 0; ci < collider_count; ++ci) {
            const SceneCollider &col = colliders[ci];
            if (col.type != 2) continue;
            const float d_sh = (wp.x - col.a) * col.d + (wp.y - col.b) * col.e + (wp.z - col.c) * col.f;
            if (d_sh >= -0.10f && d_sh < 0.05f) {
                const float tgx = (wp.x - col.a) - col.d * d_sh;
                const float tgy = (wp.y - col.b) - col.e * d_sh;
                const float tgz = (wp.z - col.c) - col.f * d_sh;
                if (tgx * tgx + tgy * tgy + tgz * tgz <= col.g * col.g) {
                    const float fix = 0.05f - d_sh;
                    wp.x += col.d * fix;
                    wp.y += col.e * fix;
                    wp.z += col.f * fix;
                }
            }
        }
        if (wp.y < floor_clamp) wp.y = floor_clamp;
    }

    if (!std::isfinite(wp.x) || !std::isfinite(wp.y) || !std::isfinite(wp.z)) {
        wp = orig_wp;
        deflected = false;
    }
    if (!std::isfinite(wv.x) || !std::isfinite(wv.y) || !std::isfinite(wv.z)) {
        wv = orig_wv;
    }
    return deflected;
}

// =========================================================================
// Analytical 3D Particle Intelligence Steering (exact 1:1 parity with sim_gd.gd)
// =========================================================================

struct IntelState {
    bool enabled = false;
    int profile_id = 0;
    Vec3 caster_pos = {0.0f, 0.0f, 0.0f};
    Vec3 enemy_pos = {0.0f, 0.0f, 0.0f};
    Vec3 enemy_vel = {0.0f, 0.0f, 0.0f};
    Vec3 blade_tip = {0.0f, 0.0f, 0.0f};
    Vec3 blade_vel = {0.0f, 0.0f, 0.0f};
    Vec3 shield_pos = {0.0f, 0.0f, 0.0f};
    bool shield_active = false;
    float intensity = 1.0f;
    float fx_phase = 0.0f;
    int flags = 15;
};

static inline bool apply_particle_intel(
    const IntelState *intel,
    const SceneCollider *colliders,
    int collider_count,
    Vec3 &wp,
    Vec3 &wv,
    float pu,
    float age_s,
    int idx,
    int count,
    float r1,
    float r2,
    float r3,
    float r4,
    bool is_soft,
    float layer_weight,
    float &out_energy_boost) {
    out_energy_boost = 1.0f;
    if (!intel || !intel->enabled) return false;

    const float w_eff = intel->intensity * layer_weight;
    if (w_eff <= 1e-4f) return false;

    const Vec3 orig_wp = wp;
    const Vec3 orig_wv = wv;
    const float floor_clamp = std::min(orig_wp.y, 0.03f);
    const float soft_mul = is_soft ? 0.65f : 1.0f;
    const float u = clamp01(pu);
    const float ramp = u * u * (3.0f - 2.0f * u);
    const float engage = clamp01(0.18f * u + 0.82f * ramp);

    const bool use_lead = (intel->flags & 1) != 0;
    const bool use_avoid = (intel->flags & 2) != 0;
    const bool use_wave = (intel->flags & 4) != 0;
    const bool use_hdr = (intel->flags & 8) != 0;

    Vec3 p_target = intel->enemy_pos;
    if (use_lead) {
        const float dist_e = v3_len(v3_sub(intel->enemy_pos, wp));
        const float speed_est = std::max(4.5f, v3_len(wv));
        const float t_lead = clampf_fast(dist_e / speed_est, 0.0f, 0.55f);
        p_target = v3_add(intel->enemy_pos, v3_mul(intel->enemy_vel, t_lead));
    }

    Vec3 disp = {0.0f, 0.0f, 0.0f};
    Vec3 vel_add = {0.0f, 0.0f, 0.0f};
    float activity = 0.0f;
    const int pid = intel->profile_id;
    const float frac = (float)idx / (float)std::max(1, count);

    if (pid == 0) {
        // 0 = passive: gentle target curiosity
        const Vec3 d_tgt = v3_sub(p_target, wp);
        const float len_t = v3_len(d_tgt);
        if (len_t > 0.08f) {
            const Vec3 dir_t = v3_mul(d_tgt, 1.0f / len_t);
            const float pull = std::min(0.55f, len_t * 0.16f) * engage * w_eff * soft_mul;
            disp = v3_add(disp, v3_mul(dir_t, pull));
            vel_add = v3_add(vel_add, v3_mul(dir_t, pull * 2.2f));
            activity = std::max(activity, clampf_fast(pull * 0.9f, 0.0f, 0.45f));
        }
    } else if (pid == 1) {
        // 1 = homing_intercept: analytical predictive lead-pursuit curve
        const Vec3 to_t = v3_sub(p_target, wp);
        const float dist_t = v3_len(to_t);
        if (dist_t > 0.05f) {
            const Vec3 dir_t = v3_mul(to_t, 1.0f / dist_t);
            Vec3 tx, tz;
            build_perp_frame(dir_t, tx, tz);
            const float arc_ang = r1 * TAU_F + (float)idx * 2.3999632f;
            const float ca = std::cos(arc_ang);
            const float sa = std::sin(arc_ang);
            const float arc_env = std::sin(u * PI_F) * (1.0f - 0.45f * u);
            const float arc_amp = std::min(1.35f, dist_t * 0.28f) * (0.45f + 0.55f * r2) * arc_env;
            const float homing_k = clampf_fast(0.12f + 0.72f * ramp, 0.0f, 0.88f) * clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
            const Vec3 lat_dir = v3_add(v3_mul(tx, ca), v3_mul(tz, sa));
            const float lat_s = arc_amp * clampf_fast(w_eff, 0.0f, 1.5f) * soft_mul;
            disp = v3_add(disp, v3_add(v3_mul(to_t, homing_k), v3_mul(lat_dir, lat_s)));
            const float chase_spd = (3.8f + 4.2f * ramp) * clampf_fast(w_eff, 0.0f, 1.6f) * soft_mul;
            vel_add = v3_add(vel_add, v3_add(v3_mul(dir_t, chase_spd), v3_mul(lat_dir, arc_amp * 2.1f)));
            activity = std::max(activity, clampf_fast(homing_k * 1.35f, 0.0f, 1.0f));
        }
    } else if (pid == 2) {
        // 2 = orbit_lock_swarm: golden-angle 3D helical orbital convergence
        Vec3 mid = v3_mul(v3_add(intel->caster_pos, p_target), 0.5f);
        if (mid.y < 0.9f) mid.y = 0.9f;
        const Vec3 axis = v3_norm(v3_sub(p_target, intel->caster_pos), Vec3{1.0f, 0.0f, 0.0f});
        Vec3 tx, tz;
        build_perp_frame(axis, tx, tz);
        const float phi = (float)idx * 2.3999632f + age_s * (3.8f + 1.6f * r3) + intel->fx_phase * TAU_F;
        const float cp = std::cos(phi);
        const float sp = std::sin(phi);
        const float rad = (0.55f + 1.15f * r2) * (1.15f - 0.55f * ramp);
        const float along = (r1 - 0.5f) * 1.6f * (1.0f - 0.5f * ramp);
        const Vec3 orbit_pt = v3_add(mid, v3_add(v3_mul(axis, along), v3_mul(v3_add(v3_mul(tx, cp), v3_mul(tz, sp)), rad)));
        const float blend = clampf_fast(0.18f + 0.62f * ramp, 0.0f, 0.82f) * clampf_fast(w_eff * 0.62f, 0.0f, 1.0f) * soft_mul;
        const Vec3 diff = v3_sub(orbit_pt, wp);
        disp = v3_add(disp, v3_mul(diff, blend));
        const Vec3 tang = v3_add(v3_mul(tx, -sp), v3_mul(tz, cp));
        vel_add = v3_add(vel_add, v3_add(v3_mul(tang, rad * 4.2f * blend), v3_mul(diff, 2.0f * blend)));
        activity = std::max(activity, clampf_fast(blend * 1.25f, 0.0f, 1.0f));
    } else if (pid == 3) {
        // 3 = blade_slipstream: entrainment toward blade_tip + swept blade_vel vortex wake
        const Vec3 to_blade = v3_sub(intel->blade_tip, wp);
        const float dist_b = v3_len(to_blade);
        const float bv_len = v3_len(intel->blade_vel);
        const Vec3 bv_dir = (bv_len > 0.15f)
            ? v3_mul(intel->blade_vel, 1.0f / bv_len)
            : v3_norm(v3_sub(p_target, intel->caster_pos), Vec3{1.0f, 0.0f, 0.0f});
        const float prox = 1.0f / (1.0f + dist_b * dist_b * 0.14f);
        const float entrain = clampf_fast((0.28f + 0.72f * prox) * engage * clampf_fast(w_eff * 0.70f, 0.0f, 1.1f) * soft_mul, 0.0f, 0.88f);
        Vec3 tx, tz;
        build_perp_frame(bv_dir, tx, tz);
        const float sw_ang = r1 * TAU_F + age_s * 7.5f + (float)idx * 1.618034f;
        const float cs = std::cos(sw_ang);
        const float ss = std::sin(sw_ang);
        const float sw_rad = (0.12f + 0.34f * r2) * (1.0f - 0.35f * u);
        const Vec3 wake_trail = v3_mul(bv_dir, -0.35f * u * (0.5f + 0.5f * r3) * clampf_fast(bv_len * 0.12f, 0.4f, 2.2f));
        const Vec3 swirl_off = v3_mul(v3_add(v3_mul(tx, cs), v3_mul(tz, ss)), sw_rad);
        const Vec3 target_pt = v3_add(intel->blade_tip, v3_add(wake_trail, swirl_off));
        disp = v3_add(disp, v3_add(
            v3_mul(v3_sub(target_pt, wp), entrain * 0.68f),
            v3_mul(intel->blade_vel, 0.045f * engage * clampf_fast(w_eff, 0.0f, 1.5f) * soft_mul)));
        const Vec3 sw_tang = v3_add(v3_mul(tx, -ss), v3_mul(tz, cs));
        vel_add = v3_add(vel_add, v3_add(v3_mul(intel->blade_vel, 0.48f * entrain), v3_mul(sw_tang, 3.2f * entrain)));
        activity = std::max(activity, clampf_fast(entrain * 1.2f + bv_len * 0.03f, 0.0f, 1.0f));
    } else if (pid == 4) {
        // 4 = vortex_converge: spiral capture well then outward slingshot
        Vec3 center = v3_add(v3_mul(intel->caster_pos, 0.35f), v3_mul(p_target, 0.65f));
        if (center.y < 0.85f) center.y = 0.85f;
        const float rx = wp.x - center.x;
        const float rz = wp.z - center.z;
        const float r_xz = std::sqrt(rx * rx + rz * rz);
        const float base_ang = (r_xz > 1e-4f) ? std::atan2(rz, rx) : (r1 * TAU_F);
        const float spin_ang = (2.6f + 3.4f * r2) * u * clampf_fast(w_eff, 0.0f, 1.5f);
        const float new_ang = base_ang + spin_ang;
        const float cn = std::cos(new_ang);
        const float sn = std::sin(new_ang);
        const float w_vor = clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
        if (u < 0.62f) {
            const float s_in = u / 0.62f;
            const float rad_scale = 1.0f - 0.72f * (s_in * s_in) * w_vor;
            const float target_r = std::max(0.12f, r_xz * rad_scale);
            const float target_y = lerpf_fast(wp.y, center.y + (r3 - 0.5f) * 0.45f, 0.55f * s_in * w_vor);
            const Vec3 new_p = {center.x + cn * target_r, target_y, center.z + sn * target_r};
            disp = v3_add(disp, v3_sub(new_p, wp));
            const float v_s = s_in * clampf_fast(w_eff * 0.6f, 0.0f, 1.0f) * soft_mul;
            vel_add.x += (-sn * 4.5f - cn * 2.4f) * v_s;
            vel_add.y += (center.y - wp.y) * 2.0f * v_s;
            vel_add.z += (cn * 4.5f - sn * 2.4f) * v_s;
            activity = std::max(activity, clampf_fast(s_in * 0.9f, 0.0f, 1.0f));
        } else {
            const float s_out = (u - 0.62f) / 0.38f;
            const float collapse_r = std::max(0.14f, r_xz * (1.0f - 0.72f * w_vor));
            const float sling_r = collapse_r + s_out * s_out * (1.8f + 1.4f * r4) * clampf_fast(w_eff * 0.75f, 0.0f, 1.4f) * soft_mul;
            const Vec3 new_p = {center.x + cn * sling_r, lerpf_fast(center.y + 0.15f, wp.y + 0.45f * s_out, s_out), center.z + sn * sling_r};
            disp = v3_add(disp, v3_sub(new_p, wp));
            const float v_s = clampf_fast(w_eff * 0.65f, 0.0f, 1.2f) * soft_mul;
            vel_add.x += (cn * 6.5f - sn * 3.5f) * v_s;
            vel_add.y += 1.4f * s_out * v_s;
            vel_add.z += (sn * 6.5f + cn * 3.5f) * v_s;
            activity = 1.0f;
        }
    } else if (pid == 5) {
        // 5 = shield_flow_avoid: amplified potential-field parting around shield_pos + pillars
        if (intel->shield_active) {
            const Vec3 to_s = v3_sub(wp, intel->shield_pos);
            const float d_s = v3_len(to_s);
            constexpr float AVOID_R = 2.15f;
            if (d_s < AVOID_R) {
                const float falloff = 1.0f - d_s / AVOID_R;
                const float falloff2 = falloff * falloff;
                const Vec3 n_out = (d_s > 1e-4f) ? v3_mul(to_s, 1.0f / d_s) : Vec3{0.0f, 1.0f, 0.0f};
                const float flank_sign = (r1 >= 0.5f) ? 1.0f : -1.0f;
                const Vec3 fwd_s = v3_norm(v3_sub(intel->enemy_pos, intel->caster_pos), Vec3{1.0f, 0.0f, 0.0f});
                const Vec3 side_s = v3_norm(Vec3{-fwd_s.z, 0.0f, fwd_s.x}, Vec3{0.0f, 0.0f, 1.0f});
                const float p_scale = falloff2 * 1.45f * clampf_fast(w_eff, 0.0f, 1.6f) * soft_mul;
                const Vec3 push = {
                    (n_out.x * 0.55f + side_s.x * flank_sign * 0.85f) * p_scale,
                    (n_out.y * 0.55f + 0.35f + 0.25f * r2) * p_scale,
                    (n_out.z * 0.55f + side_s.z * flank_sign * 0.85f) * p_scale
                };
                disp = v3_add(disp, push);
                vel_add = v3_add(vel_add, v3_mul(push, 4.5f));
                activity = std::max(activity, clampf_fast(falloff * 1.35f, 0.0f, 1.0f));
            }
        }
        const Vec3 to_t = v3_sub(p_target, wp);
        const float dist_t = v3_len(to_t);
        if (dist_t > 0.1f) {
            const Vec3 dir_t = v3_mul(to_t, 1.0f / dist_t);
            const float pull = std::min(0.85f, dist_t * 0.25f) * engage * clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
            disp = v3_add(disp, v3_mul(dir_t, pull));
            vel_add = v3_add(vel_add, v3_mul(dir_t, pull * 2.5f));
        }
    } else if (pid == 6) {
        // 6 = chain_arc_seek: multi-hop stepped magnetic arc caster/blade -> enemy -> nearest pillar
        Vec3 relay_pos = {p_target.x + 1.4f, std::max(1.1f, p_target.y + 0.4f), p_target.z + 1.8f};
        float best_d2 = 1e9f;
        for (int ci = 0; ci < collider_count; ++ci) {
            if (colliders[ci].type != 1) continue;
            const float ay = clampf_fast(0.5f * (colliders[ci].b + colliders[ci].d), 0.6f, 2.2f);
            const Vec3 anchor_c = {colliders[ci].a, ay, colliders[ci].c};
            const Vec3 d_a = v3_sub(anchor_c, p_target);
            const float d2 = v3_dot(d_a, d_a);
            if (d2 > 0.64f && d2 < best_d2) {
                best_d2 = d2;
                relay_pos = anchor_c;
            }
        }
        const Vec3 hop0 = intel->blade_tip;
        const Vec3 hop1 = p_target;
        const Vec3 hop2 = relay_pos;
        float s_leg;
        Vec3 p_arc, leg_dir;
        if (u < 0.58f) {
            s_leg = u / 0.58f;
            p_arc = v3_lerp(hop0, hop1, s_leg);
            leg_dir = v3_norm(v3_sub(hop1, hop0), Vec3{1.0f, 0.0f, 0.0f});
        } else {
            s_leg = (u - 0.58f) / 0.42f;
            p_arc = v3_lerp(hop1, hop2, s_leg);
            leg_dir = v3_norm(v3_sub(hop2, hop1), Vec3{0.0f, 0.0f, 1.0f});
        }
        Vec3 tx, tz;
        build_perp_frame(leg_dir, tx, tz);
        const float step_phase = std::floor(s_leg * 6.0f) + (float)(idx & 7);
        const float zig_ang = step_phase * 1.91f + r1 * TAU_F;
        const float cz_a = std::cos(zig_ang);
        const float sz_a = std::sin(zig_ang);
        const float zig_amp = std::sin(s_leg * PI_F) * (0.22f + 0.32f * r2);
        const Vec3 zig_dir = v3_add(v3_mul(tx, cz_a), v3_mul(tz, sz_a));
        p_arc = v3_add(p_arc, v3_mul(zig_dir, zig_amp));
        const float blend = clampf_fast(0.22f + 0.64f * ramp, 0.0f, 0.86f) * clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
        disp = v3_add(disp, v3_mul(v3_sub(p_arc, wp), blend));
        vel_add = v3_add(vel_add, v3_add(v3_mul(leg_dir, 5.2f * blend), v3_mul(zig_dir, 2.2f * blend)));
        activity = std::max(activity, clampf_fast(blend * 1.3f, 0.0f, 1.0f));
    } else if (pid == 7) {
        // 7 = flock_murmuration: analytical phase-coupled 3D coherent flocking wave
        const Vec3 to_t = v3_sub(p_target, wp);
        const float dist_t = v3_len(to_t);
        const Vec3 heading = (dist_t > 0.1f)
            ? v3_mul(to_t, 1.0f / dist_t)
            : v3_norm(v3_sub(p_target, intel->caster_pos), Vec3{1.0f, 0.0f, 0.0f});
        Vec3 tx, tz;
        build_perp_frame(heading, tx, tz);
        const float wave_p = intel->fx_phase * TAU_F + age_s * 3.1f - frac * 2.4f;
        const float sw_x = std::sin(wave_p) * 0.72f + 0.28f * std::cos(wave_p * 1.7f + r1 * 1.2f);
        const float sw_y = std::cos(wave_p * 0.85f) * 0.48f + 0.22f * std::sin(wave_p * 1.9f + r2 * 1.2f);
        const float sw_z = std::sin(wave_p * 1.15f + HALF_PI_F) * 0.72f;
        const float sep_ang = (float)idx * 2.3999632f + r3 * 0.6f;
        const float sep_r = 0.28f + 0.48f * std::sqrt(r4);
        const float coh_pull = std::min(1.8f, dist_t * 0.48f) * engage;
        const float w_flock = clampf_fast(w_eff * 0.68f, 0.0f, 1.2f) * soft_mul;
        const float lat_x = sw_x * 0.75f + std::cos(sep_ang) * sep_r * 0.45f;
        const float lat_z = sw_z * 0.75f + std::sin(sep_ang) * sep_r * 0.45f;
        disp.x += (heading.x * coh_pull + tx.x * lat_x + tz.x * lat_z) * w_flock;
        disp.y += (heading.y * coh_pull + tx.y * lat_x + tz.y * lat_z + sw_y * 0.55f) * w_flock;
        disp.z += (heading.z * coh_pull + tx.z * lat_x + tz.z * lat_z) * w_flock;
        const float cw1 = std::cos(wave_p) * 2.4f;
        const float cw2 = std::cos(wave_p * 1.15f + HALF_PI_F) * 2.4f;
        const float v_s = engage * w_flock;
        vel_add.x += (heading.x * 4.4f + tx.x * cw1 + tz.x * cw2) * v_s;
        vel_add.y += (heading.y * 4.4f + tx.y * cw1 + tz.y * cw2) * v_s;
        vel_add.z += (heading.z * 4.4f + tx.z * cw1 + tz.z * cw2) * v_s;
        activity = std::max(activity, clampf_fast(engage * w_flock * 1.15f, 0.0f, 1.0f));
    } else {
        // 8 = tactical_guard_aura: sentinel formation orbiting caster_pos, shifting density toward threat
        const Vec3 threat_h = {p_target.x - intel->caster_pos.x, 0.0f, p_target.z - intel->caster_pos.z};
        const Vec3 threat_dir = v3_norm(threat_h, Vec3{1.0f, 0.0f, 0.0f});
        const float threat_ang = std::atan2(threat_dir.z, threat_dir.x);
        const float base_a = frac * TAU_F + age_s * 2.1f + intel->fx_phase * TAU_F;
        const float biased_a = base_a - 0.58f * std::sin(base_a - threat_ang);
        const float cb = std::cos(biased_a);
        const float sb = std::sin(biased_a);
        const float guard_r = 0.85f + 0.55f * r2;
        const float guard_y = std::max(0.25f, intel->caster_pos.y + 0.45f + (r3 - 0.35f) * 1.15f + 0.18f * std::sin(biased_a * 2.0f + age_s * 3.0f));
        const Vec3 sentinel_pt = {
            intel->caster_pos.x + cb * guard_r + threat_dir.x * 0.38f,
            guard_y,
            intel->caster_pos.z + sb * guard_r + threat_dir.z * 0.38f
        };
        const float blend = clampf_fast(0.20f + 0.62f * ramp, 0.0f, 0.82f) * clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
        disp = v3_add(disp, v3_mul(v3_sub(sentinel_pt, wp), blend));
        vel_add.x += (-sb * 3.0f + threat_dir.x * 1.2f) * blend;
        vel_add.z += (cb * 3.0f + threat_dir.z * 1.2f) * blend;
        activity = std::max(activity, clampf_fast(blend * 1.15f, 0.0f, 1.0f));
    }

    // Bit 2: Coherent boids/swarm wave modulation across layer
    if (use_wave) {
        const float w_ang = intel->fx_phase * TAU_F + age_s * 3.6f + frac * 1.85f;
        const float w_scale = ((pid == 7) ? 0.10f : 0.20f) * engage * clampf_fast(w_eff * 0.65f, 0.0f, 1.0f) * soft_mul;
        const float sw = std::sin(w_ang);
        const float cw = std::cos(w_ang);
        disp.x += sw * w_scale;
        disp.y += std::sin(w_ang * 1.3f + r1 * 1.5f) * (w_scale * 0.55f);
        disp.z += cw * w_scale;
        vel_add.x += cw * 3.6f * w_scale;
        vel_add.z += -sw * 3.6f * w_scale;
    }

    wp = v3_add(wp, disp);
    wv = v3_add(wv, vel_add);

    // Bit 1: Proactive potential-field obstacle avoidance around loaded scene colliders
    if (use_avoid && collider_count > 0) {
        const float avoid_gain = (pid == 5) ? 1.85f : 1.0f;
        const float avoid_w = clampf_fast(w_eff * 0.75f, 0.0f, 1.4f) * soft_mul * avoid_gain;
        if (avoid_w > 1e-4f) {
            for (int ci = 0; ci < collider_count; ++ci) {
                const SceneCollider &col = colliders[ci];
                if (col.type == 2) {
                    const Vec3 center = {col.a, col.b, col.c};
                    const Vec3 n = {col.d, col.e, col.f};
                    const float infl_r = col.g + 0.75f;
                    const Vec3 off = v3_sub(wp, center);
                    const float dn = v3_dot(off, n);
                    const float adn = std::fabs(dn);
                    if (adn < 1.15f) {
                        const Vec3 tang = v3_sub(off, v3_mul(n, dn));
                        const float t2 = v3_dot(tang, tang);
                        if (t2 < infl_r * infl_r) {
                            const float t_len = std::sqrt(t2);
                            const float pot = (1.0f - adn / 1.15f) * (1.0f - t_len / infl_r);
                            const Vec3 t_dir = (t_len > 1e-4f) ? v3_mul(tang, 1.0f / t_len) : Vec3{0.0f, 1.0f, 0.0f};
                            const float n_sign = (dn >= 0.0f) ? 0.65f : -0.65f;
                            const Vec3 side_push = v3_mul(v3_add(v3_mul(t_dir, 0.75f), v3_mul(n, n_sign)), pot * 0.85f * avoid_w);
                            wp = v3_add(wp, side_push);
                            wv = v3_add(wv, v3_mul(side_push, 3.8f));
                            activity = std::max(activity, clampf_fast(pot * 1.4f, 0.0f, 1.0f));
                        }
                    }
                } else if (col.type == 1) {
                    const float cx = col.a;
                    const float y_lo = col.b;
                    const float cz = col.c;
                    const float y_hi = col.d;
                    const float rad = col.e;
                    if (pid == 1 || pid == 6) {
                        const float ex = cx - intel->enemy_pos.x;
                        const float ez = cz - intel->enemy_pos.z;
                        if (ex * ex + ez * ez < 0.36f) continue;
                    }
                    if (wp.y >= y_lo - 0.35f && wp.y <= y_hi + 0.35f) {
                        const float dx = wp.x - cx;
                        const float dz = wp.z - cz;
                        const float d2 = dx * dx + dz * dz;
                        const float infl_r = rad + 0.85f;
                        if (d2 < infl_r * infl_r) {
                            const float d_len = std::sqrt(d2);
                            float nx, nz;
                            if (d_len > 1e-4f) {
                                nx = dx / d_len;
                                nz = dz / d_len;
                            } else {
                                nx = (r1 >= 0.5f) ? 1.0f : -1.0f;
                                nz = 0.0f;
                            }
                            const float pot = 1.0f - d_len / infl_r;
                            const float pot2 = pot * pot;
                            const float tx = -nz;
                            const float tz = nx;
                            const float vt = wv.x * tx + wv.z * tz;
                            const float slip_sign = (std::fabs(vt) > 1e-4f)
                                ? ((vt >= 0.0f) ? 1.0f : -1.0f)
                                : ((r2 >= 0.5f) ? 1.0f : -1.0f);
                            const float push_r = pot2 * 0.72f * avoid_w;
                            const float push_t = pot * 0.42f * avoid_w * slip_sign;
                            const float px_add = nx * push_r + tx * push_t;
                            const float pz_add = nz * push_r + tz * push_t;
                            wp.x += px_add;
                            wp.z += pz_add;
                            wv.x += px_add * 3.5f;
                            wv.z += pz_add * 3.5f;
                            activity = std::max(activity, clampf_fast(pot * 1.25f, 0.0f, 1.0f));
                        }
                    }
                }
            }
        }
    }

    if (wp.y < floor_clamp) {
        wp.y = floor_clamp;
        if (wv.y < 0.0f) wv.y = 0.0f;
    }

    if (!std::isfinite(wp.x) || !std::isfinite(wp.y) || !std::isfinite(wp.z)) {
        wp = orig_wp;
        wv = orig_wv;
        out_energy_boost = 1.0f;
        return false;
    }
    if (!std::isfinite(wv.x) || !std::isfinite(wv.y) || !std::isfinite(wv.z)) {
        wv = orig_wv;
    }

    out_energy_boost = use_hdr ? clampf_fast(1.0f + 0.38f * activity, 1.0f, 1.38f) : 1.0f;
    return true;
}

// =========================================================================
// Per-Instance Evaluation Kernel (runs in parallel with ZERO locks)
// =========================================================================

struct EvalContext {
    const std::vector<CompiledRecipe> *recipes;
    Vec3 cam_pos;
    const SceneCollider *colliders;
    int collider_count;
    const IntelState *intel;
};

struct ActiveInstances {
    std::vector<int32_t> recipe_id;
    std::vector<float> px, py, pz;
    std::vector<float> yaw;
    std::vector<float> scale;
    std::vector<float> speed;
    std::vector<float> time;
    std::vector<uint32_t> seed;
    std::vector<uint8_t> playing;
    std::vector<uint8_t> has_pal_override;
    std::vector<float> pal_override; // 16 floats per instance
    std::vector<uint32_t> slot_id;

    inline size_t size() const { return recipe_id.size(); }

    void clear() {
        recipe_id.clear();
        px.clear(); py.clear(); pz.clear();
        yaw.clear(); scale.clear(); speed.clear(); time.clear();
        seed.clear(); playing.clear(); has_pal_override.clear();
        pal_override.clear(); slot_id.clear();
    }

    void swap_pop(size_t idx) {
        size_t last = recipe_id.size() - 1u;
        if (idx != last) {
            recipe_id[idx] = recipe_id[last];
            px[idx] = px[last]; py[idx] = py[last]; pz[idx] = pz[last];
            yaw[idx] = yaw[last]; scale[idx] = scale[last];
            speed[idx] = speed[last]; time[idx] = time[last];
            seed[idx] = seed[last]; playing[idx] = playing[last];
            has_pal_override[idx] = has_pal_override[last];
            std::memcpy(&pal_override[idx * 16u], &pal_override[last * 16u], 16u * sizeof(float));
            slot_id[idx] = slot_id[last];
        }
        recipe_id.pop_back();
        px.pop_back(); py.pop_back(); pz.pop_back();
        yaw.pop_back(); scale.pop_back(); speed.pop_back(); time.pop_back();
        seed.pop_back(); playing.pop_back(); has_pal_override.pop_back();
        pal_override.resize(recipe_id.size() * 16u);
        slot_id.pop_back();
    }
};

static void evaluate_range(
    const EvalContext &ctx,
    const ActiveInstances &insts,
    size_t begin_idx,
    size_t end_idx,
    BatchSink &sink,
    TopLights &lights,
    float &out_max_shake) {
    const auto &recipes = *ctx.recipes;
    const Vec3 cam_pos = ctx.cam_pos;
    float max_shake = 0.0f;

    for (size_t idx = begin_idx; idx < end_idx; ++idx) {
        int32_t rid = insts.recipe_id[idx];
        if (rid < 0 || (size_t)rid >= recipes.size()) continue;
        const CompiledRecipe &R = recipes[(size_t)rid];
        if (!R.valid) continue;

        float inst_t = insts.time[idx];
        if (!std::isfinite(inst_t) || inst_t < 0.0f) continue;
        float norm_t = clamp01(inst_t * R.inv_duration);

        // Camera shake contribution
        if (R.shake > 0.0f) {
            float sh = 0.0f;
            if (R.hit_time >= 0.0f) {
                float dth = inst_t - R.hit_time;
                if (dth >= 0.0f && dth < 0.45f) {
                    sh = R.shake * std::exp(-dth * 8.0f);
                }
            } else {
                sh = R.shake * alpha_env(norm_t, 0.08f, 0.65f);
            }
            if (std::isfinite(sh) && sh > max_shake) max_shake = sh;
        }

        const float ipx = insts.px[idx];
        const float ipy = insts.py[idx];
        const float ipz = insts.pz[idx];
        const float iyaw = insts.yaw[idx];
        const float sc = insts.scale[idx] * R.base_scale;
        const uint32_t iseed = insts.seed[idx];
        const float cyaw = std::cos(iyaw);
        const float syaw = std::sin(iyaw);

        const float (*pal_ptr)[4] = insts.has_pal_override[idx]
            ? reinterpret_cast<const float (*)[4]>(&insts.pal_override[idx * 16u])
            : R.pal;

        auto to_world = [&](Vec3 lp) -> Vec3 {
            return {
                ipx + (lp.x * cyaw + lp.z * syaw) * sc,
                ipy + lp.y * sc,
                ipz + (-lp.x * syaw + lp.z * cyaw) * sc
            };
        };

        auto dir_to_world = [&](Vec3 lv) -> Vec3 {
            return {
                lv.x * cyaw + lv.z * syaw,
                lv.y,
                -lv.x * syaw + lv.z * cyaw
            };
        };

        const size_t layer_count = R.layers.size();
        for (size_t li = 0; li < layer_count; ++li) {
            const CompiledLayer &L = R.layers[li];
            if (norm_t < L.t0 || norm_t > L.t1) continue;

            float u = (norm_t - L.t0) * L.inv_dt;
            float ue = apply_ease(u, L.ease);
            float c0[4], c1[4];
            get_layer_colors(L, pal_ptr, c0, c1);
            float col_r = lerpf_fast(c0[0], c1[0], ue);
            float col_g = lerpf_fast(c0[1], c1[1], ue);
            float col_b = lerpf_fast(c0[2], c1[2], ue);
            float col_a = lerpf_fast(c0[3], c1[3], ue);
            uint32_t lseed = hash32(iseed ^ (L.seed_off * 2654435761u) ^ (uint32_t)(li * 97u));

            switch (L.kind) {
                case KIND_RIBBON: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    Vec3 lp_base = v3_lerp(L.pos0, L.pos1, ue);
                    lp_base.y += R.origin_y;
                    Vec3 ls_base = v3_lerp(L.scale0, L.scale1, ue);
                    Vec3 lr_base = v3_lerp(L.rot0, L.rot1, ue);
                    float cw = (L.dark_core > 0.5f) ? -1.0f : L.turbulence;

                    const float rib_floor = ipy + 0.06f * sc;
                    if (L.count <= 1) {
                        Vec3 wp = to_world(lp_base);
                        if (wp.y < rib_floor) wp.y = rib_floor;
                        Vec3 ws = {ls_base.x * sc, ls_base.y * sc, ls_base.z * sc};
                        Vec3 wr = {lr_base.x, iyaw + lr_base.y, lr_base.z};
                        emit_euler(sink, BATCH_SLASH_RIBBON, wp, wr, ws,
                                   col_r, col_g, col_b, col_a * env,
                                   ue, L.stretch, L.hdr, cw);
                    } else {
                        float inv_nm1 = 1.0f / (float)(L.count - 1);
                        for (int i = 0; i < L.count; ++i) {
                            uint32_t h1 = hash32(lseed + (uint32_t)i * 37u);
                            uint32_t h2 = hash32(h1 + 17u);
                            uint32_t h3 = hash32(h2 + 53u);
                            float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                            float frac = (float)i * inv_nm1 - 0.5f;
                            float sp = std::max(0.25f, L.spread);
                            Vec3 lp = {
                                lp_base.x + (r1 - 0.5f) * sp * 0.35f,
                                lp_base.y + frac * sp * 0.45f + (r2 - 0.5f) * sp * 0.15f,
                                lp_base.z + (r3 - 0.5f) * sp * 0.35f
                            };
                            Vec3 wp = to_world(lp);
                            if (wp.y < rib_floor) wp.y = rib_floor;
                            float sc_mul = 0.84f + 0.32f * r3;
                            Vec3 ws = {ls_base.x * sc * sc_mul, ls_base.y * sc, ls_base.z * sc * sc_mul};
                            Vec3 wr = {
                                lr_base.x + frac * sp * 0.55f,
                                iyaw + lr_base.y + frac * sp * 1.4f + (r1 - 0.5f) * 0.3f,
                                lr_base.z + (r2 - 0.5f) * sp * 0.65f
                            };
                            emit_euler(sink, BATCH_SLASH_RIBBON, wp, wr, ws,
                                       col_r, col_g, col_b, col_a * env,
                                       ue, L.stretch, L.hdr, cw);
                        }
                    }
                    break;
                }

                case KIND_SHELL: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    Vec3 lp_base = v3_lerp(L.pos0, L.pos1, ue);
                    lp_base.y += R.origin_y;
                    Vec3 ls_base = v3_lerp(L.scale0, L.scale1, ue);
                    Vec3 lr_base = v3_lerp(L.rot0, L.rot1, ue);

                    const float sh_floor = ipy + 0.04f * sc;
                    if (L.count <= 1) {
                        Vec3 wp = to_world(lp_base);
                        if (wp.y < sh_floor) wp.y = sh_floor;
                        Vec3 ws = {ls_base.x * sc, ls_base.y * sc, ls_base.z * sc};
                        Vec3 wr = {lr_base.x, iyaw + lr_base.y, lr_base.z};
                        emit_euler(sink, BATCH_SHELL_ADD, wp, wr, ws,
                                   col_r, col_g, col_b, col_a * env,
                                   u, (float)L.style, L.hdr, L.turbulence);
                    } else {
                        for (int i = 0; i < L.count; ++i) {
                            uint32_t h1 = hash32(lseed + (uint32_t)i * 41u);
                            uint32_t h2 = hash32(h1 + 29u);
                            uint32_t h3 = hash32(h2 + 61u);
                            float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                            float phi = r1 * TAU_F;
                            float rad = L.spread * std::sqrt(r2);
                            Vec3 lp = {
                                lp_base.x + std::cos(phi) * rad,
                                lp_base.y + (r3 - 0.5f) * L.spread * 0.6f,
                                lp_base.z + std::sin(phi) * rad
                            };
                            Vec3 wp = to_world(lp);
                            if (wp.y < sh_floor) wp.y = sh_floor;
                            float sc_mul = 0.65f + 0.55f * ((float)(i + 1) / (float)L.count);
                            Vec3 ws = {ls_base.x * sc * sc_mul, ls_base.y * sc * sc_mul, ls_base.z * sc * sc_mul};
                            Vec3 wr = {lr_base.x + r2 * 0.6f, iyaw + lr_base.y + phi, lr_base.z + r3 * 0.6f};
                            emit_euler(sink, BATCH_SHELL_ADD, wp, wr, ws,
                                       col_r, col_g, col_b, col_a * env,
                                       u, (float)L.style, L.hdr, L.turbulence);
                        }
                    }
                    break;
                }

                case KIND_SOLID: {
                    if (L.count <= 1) {
                        float env = alpha_env(u, L.alpha_in, L.alpha_out);
                        if (env <= 1e-4f) break;
                        Vec3 lp = v3_lerp(L.pos0, L.pos1, ue);
                        lp.y += R.origin_y;
                        Vec3 wp = to_world(lp);
                        const float sol_floor = ipy + 0.05f * sc;
                        if (wp.y < sol_floor) wp.y = sol_floor;
                        Vec3 ls = v3_lerp(L.scale0, L.scale1, ue);
                        Vec3 lr = v3_lerp(L.rot0, L.rot1, ue);
                        Vec3 ws = {ls.x * sc, ls.y * sc, ls.z * sc};
                        Vec3 wr = {lr.x, iyaw + lr.y, lr.z};
                        emit_euler(sink, BATCH_SHELL_SOLID, wp, wr, ws,
                                   col_r, col_g, col_b, col_a * env,
                                   u, (float)L.style, L.hdr, L.dark_core);
                    } else {
                        float layer_dur_s = (L.t1 - L.t0) * R.duration;
                        Vec3 base_p = {L.pos0.x, L.pos0.y + R.origin_y, L.pos0.z};
                        Vec3 base_w = to_world(base_p);
                        bool use_intel = (ctx.intel != nullptr) && ctx.intel->enabled;
                        bool use_scene_col = (ctx.collider_count > 0);
                        Vec3 span = v3_sub(L.pos1, L.pos0);
                        float span_len = v3_len(span);
                        Vec3 dir_axis = (span_len > 1e-4f) ? v3_mul(span, 1.0f / span_len) : Vec3{0.0f, 1.0f, 0.0f};
                        bool has_motion = (std::fabs(L.speed) > 1e-3f) ||
                                          (std::fabs(L.gravity) > 1e-3f) ||
                                          (std::fabs(L.swirl) > 1e-3f) ||
                                          (L.emit_mode == EMIT_ORBIT) ||
                                          (L.emit_mode == EMIT_IMPLODE);
                        for (int i = 0; i < L.count; ++i) {
                            uint32_t h1 = hash32(lseed + (uint32_t)i * 73u + 13u);
                            uint32_t h2 = hash32(h1 + 31u);
                            uint32_t h3 = hash32(h2 + 59u);
                            uint32_t h4 = hash32(h3 + 83u);
                            uint32_t h5 = hash32(h4 + 101u);
                            uint32_t h6 = hash32(h5 + 127u);
                            float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                            float r4 = hash01(h4), r5 = hash01(h5), r6 = hash01(h6);

                            float sub_life = lerpf_fast(L.life_min, L.life_max, r6);
                            float delay = (1.0f - sub_life) * r5 * 0.55f;
                            float pu = (u - delay) / sub_life;
                            if (pu <= 0.0f || pu >= 1.0f) continue;

                            float env = alpha_env(pu, L.alpha_in, L.alpha_out);
                            if (env <= 1e-4f) continue;

                            float pue = apply_ease(pu, L.ease);
                            float age_s = pu * sub_life * layer_dur_s;
                            Vec3 lp, lv;
                            int bounce_count = 0;
                            bool grounded = false;
                            eval_emitted_motion(L, i, L.count, pu, age_s, R.origin_y, base_p, dir_axis, span_len, r1, r2, r3, r4, lp, lv, bounce_count, grounded);

                            Vec3 ls = v3_lerp(L.scale0, L.scale1, pue);
                            float s_var = 0.70f + 0.60f * r4;
                            Vec3 ws = {ls.x * sc * s_var, ls.y * sc * s_var, ls.z * sc * s_var};
                            float pr = lerpf_fast(c0[0], c1[0], pue);
                            float pg = lerpf_fast(c0[1], c1[1], pue);
                            float pb = lerpf_fast(c0[2], c1[2], pue);
                            float pa = lerpf_fast(c0[3], c1[3], pue) * env;

                            Vec3 wp = to_world(lp);
                            Vec3 wv_def = {0.0f, 0.0f, 0.0f};
                            bool has_wv = false;
                            bool steered = false;
                            bool deflected = false;
                            float hdr_eval = L.hdr;
                            if (use_intel) {
                                wv_def = dir_to_world(lv);
                                has_wv = true;
                                float solid_w = (L.style == SOLID_ROCK) ? 0.20f : 0.35f;
                                float eboost = 1.0f;
                                steered = apply_particle_intel(
                                    ctx.intel, ctx.colliders, ctx.collider_count,
                                    wp, wv_def, pu, age_s, i, L.count, r1, r2, r3, r4,
                                    false, solid_w, eboost);
                                if (steered) {
                                    hdr_eval = L.hdr * eboost;
                                    if (wv_def.y > 0.45f) grounded = false;
                                }
                            }
                            if (use_scene_col) {
                                if (!has_wv) {
                                    wv_def = dir_to_world(lv);
                                    has_wv = true;
                                }
                                Vec3 launch_w = (L.emit_mode == EMIT_BOX_RAIN) ? Vec3{wp.x, wp.y + 0.5f, wp.z} : base_w;
                                deflected = apply_scene_colliders(ctx.colliders, ctx.collider_count, launch_w, wp, wv_def, false, r1, r2, r3);
                                if (deflected) {
                                    bounce_count += 1;
                                    if (wv_def.y > 0.35f) grounded = false;
                                }
                            }
                            if (grounded) {
                                Vec3 wdir;
                                if (deflected || steered) {
                                    float vh2 = wv_def.x * wv_def.x + wv_def.z * wv_def.z;
                                    float ax, az;
                                    if (vh2 > 0.0064f) {
                                        float inv_vh = 1.0f / std::sqrt(vh2);
                                        ax = wv_def.x * inv_vh;
                                        az = wv_def.z * inv_vh;
                                    } else {
                                        fast_sincosf(r1 * TAU_F + (float)bounce_count * 1.15f, az, ax);
                                    }
                                    wdir = {ax, 0.16f + 0.18f * r3, az};
                                } else {
                                    float vh2 = lv.x * lv.x + lv.z * lv.z;
                                    float ax, az;
                                    if (vh2 > 0.0064f) {
                                        float inv_vh = 1.0f / std::sqrt(vh2);
                                        ax = lv.x * inv_vh;
                                        az = lv.z * inv_vh;
                                    } else {
                                        fast_sincosf(r1 * TAU_F + (float)bounce_count * 1.15f, az, ax);
                                    }
                                    Vec3 rest_dir = {ax, 0.16f + 0.18f * r3, az};
                                    wdir = dir_to_world(rest_dir);
                                }
                                float spin = lerpf_fast(L.rot0.y, L.rot1.y, pue) * 0.25f + r2 * TAU_F + (float)bounce_count * 1.37f;
                                emit_aligned_solid(sink, wp, wdir, spin, ws,
                                                   pr, pg, pb, pa,
                                                   pu, (float)L.style, hdr_eval, L.dark_core);
                            } else if ((L.gravity < -0.05f && (L.style == SOLID_ROCK || L.style == SOLID_SHARD)) || bounce_count > 0) {
                                float omega_t = (3.2f + 4.8f * r3) * ((r1 > 0.5f) ? 1.0f : -1.0f);
                                float kick_rate = omega_t * (1.0f + 0.35f * (float)bounce_count);
                                float tumble_ang = r1 * TAU_F + age_s * kick_rate + (float)bounce_count * (1.2f + 1.4f * r2);
                                float st, ct, sp2, cp2;
                                fast_sincosf(tumble_ang, st, ct);
                                fast_sincosf(r2 * TAU_F + (float)bounce_count * 1.7f, sp2, cp2);
                                Vec3 tumble_dir = {ct * cp2, st, ct * sp2};
                                Vec3 wdir = dir_to_world(tumble_dir);
                                float spin = lerpf_fast(L.rot0.y, L.rot1.y, pue) + r2 * TAU_F + age_s * (2.6f + 3.4f * r4) * (1.0f + 0.25f * (float)bounce_count);
                                emit_aligned_solid(sink, wp, wdir, spin, ws,
                                                   pr, pg, pb, pa,
                                                   pu, (float)L.style, hdr_eval, L.dark_core);
                            } else if (has_motion && (steered || v3_len(lv) > 0.05f)) {
                                Vec3 wv = (deflected || steered) ? wv_def : dir_to_world(lv);
                                float spin = lerpf_fast(L.rot0.y, L.rot1.y, pue) + r2 * TAU_F;
                                emit_aligned_solid(sink, wp, wv, spin, ws,
                                                   pr, pg, pb, pa,
                                                   pu, (float)L.style, hdr_eval, L.dark_core);
                            } else {
                                Vec3 radial = {lp.x - L.pos0.x, 0.7f + 0.5f * r3, lp.z - L.pos0.z};
                                Vec3 wdir = dir_to_world(radial);
                                float spin = lerpf_fast(L.rot0.y, L.rot1.y, pue) + r1 * TAU_F;
                                emit_aligned_solid(sink, wp, wdir, spin, ws,
                                                   pr, pg, pb, pa,
                                                   pu, (float)L.style, hdr_eval, L.dark_core);
                            }
                        }
                    }
                    break;
                }

                case KIND_BEAM: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    Vec3 ls = v3_lerp(L.scale0, L.scale1, ue);
                    Vec3 lr = v3_lerp(L.rot0, L.rot1, ue);

                    Vec3 a_local = {L.pos0.x, L.pos0.y + R.origin_y, L.pos0.z};
                    Vec3 b_local = {L.pos1.x, L.pos1.y + R.origin_y, L.pos1.z};
                    Vec3 diff = v3_sub(b_local, a_local);
                    if (v3_len(diff) < 1e-4f) {
                        diff = {0.0f, 3.0f, 0.0f};
                    }
                    // Apply optional X/Z tilt from rot0..rot1 (e.g. slanted god rays)
                    if (std::fabs(lr.x) > 1e-4f || std::fabs(lr.z) > 1e-4f) {
                        float cxr = std::cos(lr.x), sxr = std::sin(lr.x);
                        float czr = std::cos(lr.z), szr = std::sin(lr.z);
                        // R_x * R_z applied to diff
                        float x1 = diff.x * czr - diff.y * szr;
                        float y1 = diff.x * szr + diff.y * czr;
                        float z1 = diff.z;
                        diff.x = x1;
                        diff.y = y1 * cxr - z1 * sxr;
                        diff.z = y1 * sxr + z1 * cxr;
                    }
                    b_local = v3_add(a_local, diff);

                    const float beam_floor = ipy + 0.02f;
                    if (L.count <= 1) {
                        Vec3 wa = to_world(a_local);
                        Vec3 wb = to_world(b_local);
                        if (wa.y < beam_floor) wa.y = beam_floor;
                        if (wb.y < beam_floor) wb.y = beam_floor;
                        emit_beam_segment(sink, BATCH_BEAM_CYL, wa, wb,
                                          ls.x * sc, ls.z * sc, ls.y, lr.y,
                                          col_r, col_g, col_b, col_a * env,
                                          u, (float)L.style, L.hdr, L.swirl);
                    } else {
                        Vec3 axis = v3_norm(diff, Vec3{0.0f, 1.0f, 0.0f});
                        Vec3 tx, tz;
                        build_perp_frame(axis, tx, tz);
                        for (int i = 0; i < L.count; ++i) {
                            uint32_t h1 = hash32(lseed + (uint32_t)i * 47u);
                            uint32_t h2 = hash32(h1 + 23u);
                            uint32_t h3 = hash32(h2 + 67u);
                            float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                            float phi = ((float)i / (float)L.count) * TAU_F + r1 * 0.4f;
                            float rad = std::max(0.15f, L.spread) * (0.4f + 0.6f * r2);
                            float ox = std::cos(phi) * rad;
                            float oz = std::sin(phi) * rad;
                            Vec3 off = {tx.x * ox + tz.x * oz, tx.y * ox + tz.y * oz, tx.z * ox + tz.z * oz};
                            Vec3 wa = to_world(v3_add(a_local, off));
                            Vec3 wb = to_world(v3_add(b_local, v3_mul(off, 1.15f)));
                            if (wa.y < beam_floor) wa.y = beam_floor;
                            if (wb.y < beam_floor) wb.y = beam_floor;
                            float thick = 0.70f + 0.55f * r3;
                            emit_beam_segment(sink, BATCH_BEAM_CYL, wa, wb,
                                              ls.x * sc * thick, ls.z * sc * thick, ls.y, lr.y + phi,
                                              col_r, col_g, col_b, col_a * env,
                                              u, (float)L.style, L.hdr, L.swirl);
                        }
                    }
                    break;
                }

                case KIND_DECAL: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    // Ground decals stay anchored to floor (y = pos.y * sc), not lifted by origin_y
                    Vec3 lp_base = v3_lerp(L.pos0, L.pos1, ue);
                    Vec3 ls = v3_lerp(L.scale0, L.scale1, ue);
                    Vec3 lr = v3_lerp(L.rot0, L.rot1, ue);

                    const float decal_floor = ipy + 0.014f;
                    const float decal_bias = (float)(li & 15) * 0.0018f;
                    if (L.count <= 1) {
                        Vec3 wp = to_world(lp_base);
                        wp.y = std::max(wp.y, decal_floor) + decal_bias;
                        Vec3 ws = {ls.x * sc, ls.y * sc, ls.z * sc};
                        Vec3 wr = {lr.x, iyaw + lr.y, lr.z};
                        emit_euler(sink, BATCH_GROUND_DECAL, wp, wr, ws,
                                   col_r, col_g, col_b, col_a * env,
                                   u, (float)L.style, L.hdr, L.arc_span);
                    } else {
                        for (int i = 0; i < L.count; ++i) {
                            uint32_t h1 = hash32(lseed + (uint32_t)i * 59u);
                            uint32_t h2 = hash32(h1 + 19u);
                            uint32_t h3 = hash32(h2 + 43u);
                            float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                            float phi = r1 * TAU_F;
                            float rad = L.spread * std::sqrt(r2);
                            Vec3 lp = {
                                lp_base.x + std::cos(phi) * rad,
                                lp_base.y + (float)i * 0.002f,
                                lp_base.z + std::sin(phi) * rad
                            };
                            Vec3 wp = to_world(lp);
                            wp.y = std::max(wp.y, decal_floor + (float)i * 0.002f * sc) + decal_bias;
                            float sc_mul = 0.72f + 0.56f * r3;
                            Vec3 ws = {ls.x * sc * sc_mul, ls.y * sc, ls.z * sc * sc_mul};
                            Vec3 wr = {lr.x, iyaw + lr.y + phi, lr.z};
                            emit_euler(sink, BATCH_GROUND_DECAL, wp, wr, ws,
                                       col_r, col_g, col_b, col_a * env,
                                       u, (float)L.style, L.hdr, L.arc_span);
                        }
                    }
                    break;
                }

                case KIND_BURST:
                case KIND_STREAM: {
                    int target_batch = (L.batch_mode == MODE_ALPHA) ? BATCH_PARTICLE_ALPHA : BATCH_PARTICLE_ADD;
                    float layer_dur_s = (L.t1 - L.t0) * R.duration;
                    bool is_stream = (L.kind == KIND_STREAM);
                    bool seamless_loop = is_stream && R.loop && (L.t0 <= 0.001f) && (L.t1 >= 0.999f);
                    bool is_streak = (L.style == PARTICLE_STREAK) || (L.stretch > 1.05f);
                    float inv_count = 1.0f / (float)std::max(1, L.count);
                    Vec3 base_p = {L.pos0.x, L.pos0.y + R.origin_y, L.pos0.z};
                    Vec3 base_w = to_world(base_p);
                    bool use_intel = (ctx.intel != nullptr) && ctx.intel->enabled;
                    bool use_scene_col = (ctx.collider_count > 0);
                    bool is_soft = (target_batch == BATCH_PARTICLE_ALPHA);
                    Vec3 span = v3_sub(L.pos1, L.pos0);
                    float span_len = v3_len(span);
                    Vec3 dir_axis = (span_len > 1e-4f) ? v3_mul(span, 1.0f / span_len) : Vec3{0.0f, 1.0f, 0.0f};

                    // Precompute camera billboard basis once per effect layer for streaks
                    Vec3 cr_vec = {1.0f, 0.0f, 0.0f};
                    Vec3 cu_vec = {0.0f, 1.0f, 0.0f};
                    if (is_streak) {
                        Vec3 to_cam = v3_sub(cam_pos, base_w);
                        float clen = v3_len(to_cam);
                        if (clen > 1e-4f) {
                            Vec3 cf = v3_mul(to_cam, 1.0f / clen);
                            Vec3 ref_up = (std::fabs(cf.y) < 0.96f) ? Vec3{0.0f, 1.0f, 0.0f} : Vec3{1.0f, 0.0f, 0.0f};
                            cr_vec = v3_norm(v3_cross(ref_up, cf), Vec3{1.0f, 0.0f, 0.0f});
                            cu_vec = v3_cross(cf, cr_vec);
                        }
                    }

                    for (int i = 0; i < L.count; ++i) {
                        uint32_t h1 = hash32(lseed + (uint32_t)i * 97u + 11u);
                        uint32_t h2 = hash32(h1 + 37u);
                        uint32_t h3 = hash32(h2 + 71u);
                        uint32_t h4 = hash32(h3 + 109u);
                        uint32_t h5 = hash32(h4 + 149u);
                        uint32_t h6 = hash32(h5 + 193u);
                        float r1 = hash01(h1), r2 = hash01(h2), r3 = hash01(h3);
                        float r4 = hash01(h4), r5 = hash01(h5), r6 = hash01(h6);

                        float sub_life = lerpf_fast(L.life_min, L.life_max, r6);
                        float pu = 0.0f;
                        float age_s = 0.0f;

                        if (seamless_loop) {
                            float phase0 = (float)i * inv_count + r5 * inv_count * 0.5f;
                            float inv_sl = (std::isfinite(sub_life) && sub_life > 0.01f) ? (1.0f / sub_life) : 1.0f;
                            int cycles = (int)clampf_fast(std::floor(inv_sl + 0.5f), 1.0f, 100.0f);
                            float f = u * (float)cycles + phase0;
                            pu = f - std::floor(f);
                            age_s = pu * (layer_dur_s / (float)cycles);
                        } else if (is_stream) {
                            float phase0 = (float)i * inv_count + r5 * inv_count * 0.5f;
                            float spawn_u = phase0 * std::max(0.05f, 1.0f - sub_life * 0.35f);
                            pu = (u - spawn_u) / sub_life;
                            if (pu <= 0.0f || pu >= 1.0f) continue;
                            age_s = pu * sub_life * layer_dur_s;
                        } else {
                            float delay = r5 * 0.15f * (1.0f - sub_life * 0.5f);
                            pu = (u - delay) / sub_life;
                            if (pu <= 0.0f || pu >= 1.0f) continue;
                            age_s = pu * sub_life * layer_dur_s;
                        }

                        float env = alpha_env(pu, L.alpha_in, L.alpha_out);
                        if (env <= 1e-4f) continue;

                        float pue = apply_ease(pu, L.ease);
                        Vec3 lp, lv;
                        int bounce_count = 0;
                        bool grounded = false;
                        eval_emitted_motion(L, i, L.count, pu, age_s, R.origin_y, base_p, dir_axis, span_len, r1, r2, r3, r4, lp, lv, bounce_count, grounded);

                        Vec3 wp = to_world(lp);
                        Vec3 wv = {0.0f, 0.0f, 0.0f};
                        bool has_wv = false;
                        float hdr_eval = L.hdr;
                        if (use_intel) {
                            wv = dir_to_world(lv);
                            has_wv = true;
                            float eboost = 1.0f;
                            if (apply_particle_intel(
                                    ctx.intel, ctx.colliders, ctx.collider_count,
                                    wp, wv, pu, age_s, i, L.count, r1, r2, r3, r4,
                                    is_soft, 1.0f, eboost)) {
                                hdr_eval = L.hdr * eboost;
                            }
                        }
                        if (use_scene_col) {
                            if (!has_wv) {
                                wv = dir_to_world(lv);
                                has_wv = true;
                            }
                            Vec3 launch_w = (L.emit_mode == EMIT_BOX_RAIN) ? Vec3{wp.x, wp.y + 0.5f, wp.z} : base_w;
                            apply_scene_colliders(ctx.colliders, ctx.collider_count, launch_w, wp, wv, is_soft, r1, r2, r3);
                        }

                        Vec3 ls = v3_lerp(L.scale0, L.scale1, pue);
                        float size_jit = 0.72f + 0.56f * r4;
                        float sx = ls.x * sc * size_jit;
                        float sy = ls.y * sc * size_jit;
                        float sz = ls.z * sc * size_jit;

                        float cr = 1.0f, sr = 0.0f;
                        if (is_streak) {
                            if (!has_wv) wv = dir_to_world(lv);
                            float vmag2 = wv.x * wv.x + wv.y * wv.y + wv.z * wv.z;
                            float vmag = std::sqrt(vmag2);
                            float stretch_mul = std::max(1.0f, L.stretch * clampf_fast(vmag * 0.32f, 0.70f, 2.40f));
                            sy *= stretch_mul;
                            float vr = v3_dot(wv, cr_vec);
                            float vu = v3_dot(wv, cu_vec);
                            float v2 = vr * vr + vu * vu;
                            if (v2 > 1e-8f) {
                                float inv_v = 1.0f / std::sqrt(v2);
                                cr = vu * inv_v;
                                sr = -vr * inv_v;
                            } else {
                                fast_sincosf(r2 * TAU_F, sr, cr);
                            }
                        } else {
                            float base_spin = lerpf_fast(L.rot0.z, L.rot1.z, pue);
                            float roll = base_spin + r2 * TAU_F + (r3 - 0.5f) * 2.2f * age_s;
                            fast_sincosf(roll, sr, cr);
                        }

                        float pr = lerpf_fast(c0[0], c1[0], pue);
                        float pg = lerpf_fast(c0[1], c1[1], pue);
                        float pb = lerpf_fast(c0[2], c1[2], pue);
                        float pa = lerpf_fast(c0[3], c1[3], pue) * env;

                        sink.emit(target_batch,
                                  sx * cr, -sy * sr, 0.0f, wp.x,
                                  sx * sr,  sy * cr, 0.0f, wp.y,
                                  0.0f,     0.0f,    sz,   wp.z,
                                  pr, pg, pb, pa,
                                  pu, (float)L.style, hdr_eval, L.stretch);
                    }
                    break;
                }

                case KIND_BOLTS: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    int segs = L.count < 2 ? 6 : (L.count > 64 ? 64 : L.count);
                    double tick_d = std::floor((double)inst_t * (double)std::max(1.0f, L.speed));
                    uint32_t tick = 0u;
                    if (std::isfinite(tick_d)) {
                        double wrapped = std::fmod(tick_d, 4294967296.0);
                        if (wrapped < 0.0) wrapped += 4294967296.0;
                        tick = (uint32_t)wrapped;
                    }
                    uint32_t bseed = hash32(lseed ^ (tick * 0x9e3779b9u));

                    Vec3 a_local = {L.pos0.x, L.pos0.y + R.origin_y, L.pos0.z};
                    Vec3 b_local = {L.pos1.x, L.pos1.y + R.origin_y, L.pos1.z};
                    Vec3 span = v3_sub(b_local, a_local);
                    float span_len = v3_len(span);
                    if (span_len < 1e-4f) {
                        b_local.y += 3.0f;
                        span = {0.0f, 3.0f, 0.0f};
                        span_len = 3.0f;
                    }
                    Vec3 axis = v3_mul(span, 1.0f / span_len);
                    Vec3 tx, tz;
                    build_perp_frame(axis, tx, tz);

                    float amp = std::max(0.08f, L.spread) * std::max(0.25f, L.turbulence);
                    Vec3 ls = v3_lerp(L.scale0, L.scale1, ue);
                    float base_rad_x = ls.x * sc;
                    float base_rad_z = ls.z * sc;
                    float inv_segs = 1.0f / (float)segs;

                    const float bolt_floor = ipy + 0.02f;
                    Vec3 prev_w = to_world(a_local);
                    if (prev_w.y < bolt_floor) prev_w.y = bolt_floor;
                    Vec3 fork_pts[2];
                    int fork_count = 0;
                    int fork_k0 = segs / 3;
                    int fork_k1 = (segs * 2) / 3;

                    for (int k = 1; k <= segs; ++k) {
                        float frac = (float)k * inv_segs;
                        Vec3 p_local = v3_lerp(a_local, b_local, frac);
                        if (k < segs) {
                            uint32_t hk1 = hash32(bseed + (uint32_t)k * 61u);
                            uint32_t hk2 = hash32(hk1 + 37u);
                            float j1 = (hash01(hk1) - 0.5f) * 2.0f;
                            float j2 = (hash01(hk2) - 0.5f) * 2.0f;
                            float mid = std::sin(frac * PI_F);
                            float d1 = j1 * amp * mid;
                            float d2 = j2 * amp * mid;
                            p_local.x += tx.x * d1 + tz.x * d2;
                            p_local.y += tx.y * d1 + tz.y * d2;
                            p_local.z += tx.z * d1 + tz.z * d2;
                        }
                        Vec3 curr_w = to_world(p_local);
                        if (curr_w.y < bolt_floor) curr_w.y = bolt_floor;
                        float mid_w = 0.85f + 0.30f * std::sin(frac * PI_F);
                        emit_beam_segment(sink, BATCH_BEAM_CYL, prev_w, curr_w,
                                          base_rad_x * mid_w, base_rad_z * mid_w, 1.04f, 0.0f,
                                          col_r, col_g, col_b, col_a * env,
                                          u, (float)BEAM_LIGHTNING, L.hdr, L.swirl);
                        if (segs >= 4 && L.arc_span > 0.1f && fork_count < 2 && (k == fork_k0 || k == fork_k1)) {
                            fork_pts[fork_count++] = p_local;
                        }
                        prev_w = curr_w;
                    }

                    // Secondary jagged forks for dramatic Elden Ring lightning silhouettes
                    for (int fk = 0; fk < fork_count; ++fk) {
                        uint32_t hf = hash32(bseed + (uint32_t)(fk + 1) * 211u);
                        float ang = hash01(hf) * TAU_F;
                        float flen = span_len * (0.20f + 0.14f * hash01(hash32(hf + 19u)));
                        float ca = std::cos(ang), sa = std::sin(ang);
                        Vec3 fdir = {
                            axis.x * 0.65f + (tx.x * ca + tz.x * sa) * 0.76f,
                            axis.y * 0.65f + (tx.y * ca + tz.y * sa) * 0.76f,
                            axis.z * 0.65f + (tx.z * ca + tz.z * sa) * 0.76f
                        };
                        Vec3 fp0 = fork_pts[fk];
                        Vec3 fp1 = v3_add(fp0, v3_mul(fdir, flen * 0.55f));
                        float fj1 = (hash01(hash32(hf + 41u)) - 0.5f) * amp * 0.6f;
                        float fj2 = (hash01(hash32(hf + 53u)) - 0.5f) * amp * 0.6f;
                        fp1.x += tx.x * fj1 + tz.x * fj2;
                        fp1.y += tx.y * fj1 + tz.y * fj2;
                        fp1.z += tx.z * fj1 + tz.z * fj2;
                        Vec3 fp2 = v3_add(fp0, v3_mul(fdir, flen));
                        Vec3 w0 = to_world(fp0);
                        Vec3 w1 = to_world(fp1);
                        Vec3 w2 = to_world(fp2);
                        if (w0.y < bolt_floor) w0.y = bolt_floor;
                        if (w1.y < bolt_floor) w1.y = bolt_floor;
                        if (w2.y < bolt_floor) w2.y = bolt_floor;
                        emit_beam_segment(sink, BATCH_BEAM_CYL, w0, w1,
                                          base_rad_x * 0.58f, base_rad_z * 0.58f, 1.03f, 0.0f,
                                          col_r, col_g, col_b, col_a * env * 0.85f,
                                          u, (float)BEAM_LIGHTNING, L.hdr * 0.85f, L.swirl);
                        emit_beam_segment(sink, BATCH_BEAM_CYL, w1, w2,
                                          base_rad_x * 0.38f, base_rad_z * 0.38f, 1.03f, 0.0f,
                                          col_r, col_g, col_b, col_a * env * 0.65f,
                                          u, (float)BEAM_LIGHTNING, L.hdr * 0.75f, L.swirl);
                    }
                    break;
                }

                case KIND_LIGHT: {
                    float env = alpha_env(u, L.alpha_in, L.alpha_out);
                    if (env <= 1e-4f) break;
                    Vec3 lp = v3_lerp(L.pos0, L.pos1, ue);
                    lp.y += R.origin_y;
                    Vec3 wp = to_world(lp);
                    float flicker = 1.0f + L.turbulence * 0.25f * std::sin(inst_t * 27.0f + (float)(iseed & 255u));
                    if (flicker < 0.2f) flicker = 0.2f;
                    float energy = L.hdr * env * flicker;
                    if (!(std::isfinite(energy) && energy > 1e-4f)) break;
                    float range = L.light_range * sc * (0.75f + 0.25f * ue);
                    lights.push({wp.x, wp.y, wp.z, col_r, col_g, col_b, energy, range});

                    // Emit soft ground glow pool so EVERY active effect visibly lights the stone floor
                    float glow_rad = clampf_fast(L.light_range * 0.58f, 1.2f, 6.5f) * sc * (0.72f + 0.28f * ue);
                    float glow_hdr = std::min(L.hdr * 0.62f, 3.0f);
                    Vec3 gp = {wp.x, ipy + 0.024f + (float)(li & 15) * 0.0015f, wp.z};
                    sink.emit(BATCH_GROUND_DECAL,
                              glow_rad, 0.0f, 0.0f, gp.x,
                              0.0f,     1.0f, 0.0f, gp.y,
                              0.0f,     0.0f, glow_rad, gp.z,
                              col_r, col_g, col_b, clamp01(col_a * env * 0.55f),
                              u, (float)DECAL_GLOW, glow_hdr, 1.0f);
                    break;
                }

                default:
                    break;
            }
        }
    }

    out_max_shake = max_shake;
}

// =========================================================================
// Persistent Worker Thread Pool (zero per-frame spawn overhead, clean exit)
// =========================================================================

struct ThreadScratch {
    std::vector<float> buf[BATCH_COUNT];
    uint32_t counts[BATCH_COUNT] = {};
    TopLights lights;
    float max_shake = 0.0f;
};

#if PFX3D_USE_THREADS
class WorkerPool {
public:
    ~WorkerPool() { shutdown(); }

    void ensure_started() {
        std::lock_guard<std::mutex> lk(mu_);
        if (started_) return;
        unsigned hw = std::thread::hardware_concurrency();
#if defined(__APPLE__) && (defined(__aarch64__) || defined(__arm64__))
        // Stay strictly on Performance cores (avoid waking Efficiency cores on Apple Silicon)
        unsigned want = hw >= 8u ? 6u : (hw >= 4u ? hw - 1u : 2u);
#else
        unsigned want = hw > 8u ? 8u : (hw < 2u ? 2u : hw);
#endif
        num_threads_ = (int)want;
        scratches_.resize((size_t)num_threads_);
        for (auto &sc : scratches_) {
            sc.buf[0].reserve(4096u * INSTANCE_STRIDE);
            sc.buf[1].reserve(2048u * INSTANCE_STRIDE);
            sc.buf[4].reserve(1024u * INSTANCE_STRIDE);
            sc.buf[5].reserve(1024u * INSTANCE_STRIDE);
        }
        stop_.store(false, std::memory_order_release);
        job_gen_.store(0, std::memory_order_release);
        workers_.reserve((size_t)(num_threads_ - 1));
        for (int tid = 1; tid < num_threads_; ++tid) {
            workers_.emplace_back([this, tid]() { worker_loop(tid); });
        }
        started_ = true;
    }

    void shutdown() {
        std::lock_guard<std::mutex> dispatch_lk(dispatch_mu_);
        std::vector<std::thread> to_join;
        {
            std::lock_guard<std::mutex> lk(mu_);
            if (!started_) return;
            stop_.store(true, std::memory_order_seq_cst);
            job_gen_.fetch_add(1, std::memory_order_seq_cst);
            cv_work_.notify_all();
            to_join.swap(workers_);
            started_ = false;
        }
        for (auto &t : to_join) {
            if (t.joinable()) t.join();
        }
        scratches_.clear();
    }

    int thread_count() const { return num_threads_; }

    void run_parallel(
        const EvalContext &ctx,
        const ActiveInstances &insts,
        const uint32_t caps[BATCH_COUNT],
        float *const dst_ptrs[BATCH_COUNT],
        uint32_t out_counts[BATCH_COUNT],
        TopLights &out_lights,
        float &out_max_shake) {
        std::lock_guard<std::mutex> dispatch_lk(dispatch_mu_);
        ensure_started();

        const size_t total = insts.size();
        int active_t = num_threads_;
        int max_useful = (int)(total / 24u);
        if (max_useful < 1) max_useful = 1;
        if (active_t > max_useful) active_t = max_useful;

        // Publish job parameters; ALL (num_threads_ - 1) workers participate in the generation barrier
        // so zero idle workers can ever race with the next frame's parameters.
        cur_ctx_ = &ctx;
        cur_insts_ = &insts;
        for (int b = 0; b < BATCH_COUNT; ++b) cur_caps_[b] = caps[b];
        active_threads_ = active_t;
        if (num_threads_ > 1) {
            remaining_.store(num_threads_ - 1, std::memory_order_seq_cst);
            job_gen_.fetch_add(1, std::memory_order_seq_cst);
            if (sleeping_.load(std::memory_order_seq_cst) > 0) {
                std::lock_guard<std::mutex> lk(mu_);
                cv_work_.notify_all();
            }
        }

        run_slice(0);

        if (num_threads_ > 1) {
            for (int spin = 0; spin < 16384 && remaining_.load(std::memory_order_seq_cst) > 0; ++spin) {
                cpu_relax();
            }
            if (remaining_.load(std::memory_order_seq_cst) > 0) {
                std::unique_lock<std::mutex> lk(done_mu_);
                cv_done_.wait(lk, [&]() { return remaining_.load(std::memory_order_seq_cst) == 0; });
            }
        }

        // Merge staging buffers into Godot PackedFloat32Array buffers
        for (int b = 0; b < BATCH_COUNT; ++b) {
            uint32_t cursor = 0;
            uint32_t cap = caps[b];
            float *dst = dst_ptrs[b];
            for (int tid = 0; tid < active_t; ++tid) {
                uint32_t c = scratches_[(size_t)tid].counts[b];
                if (c == 0 || cursor >= cap) continue;
                uint32_t take = std::min(c, cap - cursor);
                std::memcpy(dst + (size_t)cursor * INSTANCE_STRIDE,
                            scratches_[(size_t)tid].buf[b].data(),
                            (size_t)take * INSTANCE_STRIDE * sizeof(float));
                cursor += take;
            }
            out_counts[b] = cursor;
        }

        out_lights.clear();
        float max_sh = 0.0f;
        for (int tid = 0; tid < active_t; ++tid) {
            out_lights.merge_from(scratches_[(size_t)tid].lights);
            if (scratches_[(size_t)tid].max_shake > max_sh) {
                max_sh = scratches_[(size_t)tid].max_shake;
            }
        }
        out_max_shake = max_sh;
    }

private:
    void run_slice(int tid) {
        const size_t total = cur_insts_->size();
        const int nt = active_threads_;
        size_t begin_i = (total * (size_t)tid) / (size_t)nt;
        size_t end_i = (total * (size_t)(tid + 1)) / (size_t)nt;

        ThreadScratch &sc = scratches_[(size_t)tid];
        sc.lights.clear();
        sc.max_shake = 0.0f;

        BatchSink sink;
        sink.use_staging = true;
        for (int b = 0; b < BATCH_COUNT; ++b) {
            sink.direct_cap[b] = cur_caps_[b];
            sink.counts[b] = 0;
            sink.staging[b] = &sc.buf[b];
        }

        evaluate_range(*cur_ctx_, *cur_insts_, begin_i, end_i, sink, sc.lights, sc.max_shake);
        for (int b = 0; b < BATCH_COUNT; ++b) {
            sc.counts[b] = sink.counts[b];
        }
    }

    void worker_loop(int tid) {
        uint64_t seen_gen = 0;
        for (;;) {
            uint64_t g = job_gen_.load(std::memory_order_seq_cst);
            if (g == seen_gen) {
                // Brief spin for back-to-back frame wakeups (~200ns wake vs ~200us condvar!)
                for (int s = 0; s < 8192; ++s) {
                    cpu_relax();
                    g = job_gen_.load(std::memory_order_seq_cst);
                    if (g != seen_gen) break;
                }
            }
            if (g == seen_gen) {
                sleeping_.fetch_add(1, std::memory_order_seq_cst);
                g = job_gen_.load(std::memory_order_seq_cst);
                if (g == seen_gen) {
                    std::unique_lock<std::mutex> lk(mu_);
                    cv_work_.wait(lk, [&]() { return job_gen_.load(std::memory_order_seq_cst) != seen_gen; });
                    g = job_gen_.load(std::memory_order_seq_cst);
                }
                sleeping_.fetch_sub(1, std::memory_order_seq_cst);
            }
            seen_gen = g;
            if (stop_.load(std::memory_order_seq_cst)) return;
            int my_active = active_threads_;
            if (tid < my_active) {
                run_slice(tid);
            }
            if (remaining_.fetch_sub(1, std::memory_order_seq_cst) == 1) {
                std::lock_guard<std::mutex> lk(done_mu_);
                cv_done_.notify_one();
            }
        }
    }

    std::mutex dispatch_mu_;
    std::mutex mu_;
    std::condition_variable cv_work_;
    std::mutex done_mu_;
    std::condition_variable cv_done_;
    std::vector<std::thread> workers_;
    std::vector<ThreadScratch> scratches_;
    bool started_ = false;
    std::atomic<bool> stop_{false};
    int num_threads_ = 1;
    int active_threads_ = 1;
    std::atomic<uint64_t> job_gen_{0};
    std::atomic<int> sleeping_{0};
    std::atomic<int> remaining_{0};

    const EvalContext *cur_ctx_ = nullptr;
    const ActiveInstances *cur_insts_ = nullptr;
    uint32_t cur_caps_[BATCH_COUNT] = {};
};
#else
class WorkerPool {
public:
    void ensure_started() {}
    void shutdown() {}
    int thread_count() const { return 1; }
    void run_parallel(
        const EvalContext &ctx,
        const ActiveInstances &insts,
        const uint32_t caps[BATCH_COUNT],
        float *const dst_ptrs[BATCH_COUNT],
        uint32_t out_counts[BATCH_COUNT],
        TopLights &out_lights,
        float &out_max_shake) {
        BatchSink sink;
        sink.use_staging = false;
        for (int b = 0; b < BATCH_COUNT; ++b) {
            sink.direct_ptr[b] = dst_ptrs[b];
            sink.direct_cap[b] = caps[b];
            sink.counts[b] = 0;
        }
        evaluate_range(ctx, insts, 0, insts.size(), sink, out_lights, out_max_shake);
        for (int b = 0; b < BATCH_COUNT; ++b) {
            out_counts[b] = sink.counts[b];
        }
    }
};
#endif

WorkerPool g_pool;

// =========================================================================
// GDExtension C API Bindings
// =========================================================================

struct StringNameBuf {
    uint64_t data[2] = {0, 0};
};

struct StringBuf {
    uint64_t data[2] = {0, 0};
};

struct VariantBuf {
    alignas(16) uint8_t data[64];
};

struct GodotApi {
    GDExtensionClassLibraryPtr library = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClass4 register_class4 = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method = nullptr;
    GDExtensionInterfaceClassdbConstructObject2 construct_object2 = nullptr;
    GDExtensionInterfaceObjectSetInstance object_set_instance = nullptr;
    GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new = nullptr;
    GDExtensionInterfaceStringNewWithLatin1Chars string_new = nullptr;
    GDExtensionInterfaceVariantGetType variant_get_type = nullptr;
    GDExtensionInterfaceVariantCall variant_call = nullptr;
    GDExtensionInterfaceVariantDestroy variant_destroy = nullptr;
    GDExtensionInterfaceGetVariantFromTypeConstructor variant_from_type = nullptr;
    GDExtensionInterfaceGetVariantToTypeConstructor variant_to_type = nullptr;
    GDExtensionInterfaceGetVariantGetInternalPtrFunc variant_internal_ptr = nullptr;
    GDExtensionInterfaceVariantGetPtrDestructor variant_destructor = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndex pf32_idx = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst pf32_cidx = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndex pi32_idx = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndexConst pi32_cidx = nullptr;

    GDExtensionVariantFromTypeConstructorFunc from_int = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_bool = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_int = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_float = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_bool = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pf32 = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pi32 = nullptr;
    GDExtensionPtrDestructor destroy_string_name = nullptr;
    GDExtensionPtrDestructor destroy_string = nullptr;

    StringNameBuf sn_size;
    StringNameBuf sn_class;
    StringNameBuf sn_parent;
    bool sn_ready = false;
};

GodotApi G;

static StringNameBuf make_sn(const char *s) {
    StringNameBuf b;
    G.string_name_new(&b, s, 0);
    return b;
}

static StringBuf make_str(const char *s) {
    StringBuf b;
    G.string_new(&b, s);
    return b;
}

static inline int64_t arg_int(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_INT) {
        int64_t r = 0;
        G.to_int(&r, (GDExtensionVariantPtr)v);
        return r;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_FLOAT) {
        double d = 0.0;
        G.to_float(&d, (GDExtensionVariantPtr)v);
        if (!std::isfinite(d)) return 0;
        if (d >= 9223372036854774784.0) return INT64_MAX;
        if (d <= -9223372036854775808.0) return INT64_MIN;
        return (int64_t)d;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_BOOL) {
        GDExtensionBool b = 0;
        G.to_bool(&b, (GDExtensionVariantPtr)v);
        return b ? 1 : 0;
    }
    return 0;
}

static inline float arg_float(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_FLOAT) {
        double d = 0.0;
        G.to_float(&d, (GDExtensionVariantPtr)v);
        return (float)d;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_INT) {
        int64_t r = 0;
        G.to_int(&r, (GDExtensionVariantPtr)v);
        return (float)r;
    }
    return 0.0f;
}

static inline bool arg_bool(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_BOOL) {
        GDExtensionBool b = 0;
        G.to_bool(&b, (GDExtensionVariantPtr)v);
        return b != 0;
    }
    return arg_int(v) != 0;
}

static inline int64_t packed_size_of(GDExtensionConstVariantPtr v, GDExtensionVariantType expected) {
    if (G.variant_get_type(v) != expected) {
        return 0;
    }
    VariantBuf ret = {};
    GDExtensionCallError err = {};
    G.variant_call((GDExtensionVariantPtr)v, &G.sn_size, nullptr, 0, &ret, &err);
    int64_t n = 0;
    if (err.error == GDEXTENSION_CALL_OK) {
        n = arg_int(&ret);
    }
    G.variant_destroy(&ret);
    return n > 0 ? n : 0;
}

static inline float *arg_pf32_mut(GDExtensionConstVariantPtr v, int64_t &out_len) {
    out_len = packed_size_of(v, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    if (out_len <= 0) return nullptr;
    void *p = G.ptr_pf32((GDExtensionVariantPtr)v);
    return p ? G.pf32_idx(p, 0) : nullptr;
}

static inline const float *arg_pf32_const(GDExtensionConstVariantPtr v, int64_t &out_len) {
    out_len = packed_size_of(v, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    if (out_len <= 0) return nullptr;
    void *p = G.ptr_pf32((GDExtensionVariantPtr)v);
    return p ? G.pf32_cidx(p, 0) : nullptr;
}

static inline int32_t *arg_pi32_mut(GDExtensionConstVariantPtr v, int64_t &out_len) {
    out_len = packed_size_of(v, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    if (out_len <= 0) return nullptr;
    void *p = G.ptr_pi32((GDExtensionVariantPtr)v);
    return p ? G.pi32_idx(p, 0) : nullptr;
}

static inline void ret_int(GDExtensionVariantPtr r_return, int64_t v) {
    if (r_return) G.from_int(r_return, &v);
}

static inline void ret_bool(GDExtensionVariantPtr r_return, bool v) {
    if (r_return) {
        GDExtensionBool b = v ? 1 : 0;
        G.from_bool(r_return, &b);
    }
}

// =========================================================================
// Per-Object State (Pixelfx3DNative)
// =========================================================================

struct HandleSlot {
    int32_t active_idx = -1;
    uint32_t gen = 1;
};

struct Pixelfx3DState {
    std::vector<CompiledRecipe> recipes;
    ActiveInstances insts;
    std::vector<HandleSlot> slots;
    std::vector<uint32_t> free_slots;
    SceneCollider colliders[MAX_SCENE_COLLIDERS] = {};
    int collider_count = 0;
    IntelState intel = {};

    void clear_intel_state() {
        intel.enabled = false;
    }

    void set_intel_state(const float *buf, int64_t len) {
        if (!buf || len < INTEL_STRIDE || !std::isfinite(buf[0]) || buf[0] <= 0.5f) {
            intel.enabled = false;
            return;
        }
        intel.enabled = true;
        intel.profile_id = safe_lround_int(buf[1], 0, 8, 0);
        intel.caster_pos = {finite_or(buf[2], 0.0f), finite_or(buf[3], 0.0f), finite_or(buf[4], 0.0f)};
        intel.enemy_pos = {finite_or(buf[5], 0.0f), finite_or(buf[6], 0.0f), finite_or(buf[7], 0.0f)};
        intel.enemy_vel = {
            clampf_fast(finite_or(buf[8], 0.0f), -40.0f, 40.0f),
            clampf_fast(finite_or(buf[9], 0.0f), -40.0f, 40.0f),
            clampf_fast(finite_or(buf[10], 0.0f), -40.0f, 40.0f)
        };
        intel.blade_tip = {finite_or(buf[11], 0.0f), finite_or(buf[12], 0.0f), finite_or(buf[13], 0.0f)};
        intel.blade_vel = {
            clampf_fast(finite_or(buf[14], 0.0f), -40.0f, 40.0f),
            clampf_fast(finite_or(buf[15], 0.0f), -40.0f, 40.0f),
            clampf_fast(finite_or(buf[16], 0.0f), -40.0f, 40.0f)
        };
        intel.shield_pos = {finite_or(buf[17], 0.0f), finite_or(buf[18], 0.0f), finite_or(buf[19], 0.0f)};
        intel.shield_active = std::isfinite(buf[20]) && (buf[20] > 0.5f);
        intel.intensity = clampf_fast(finite_or(buf[21], 1.0f), 0.0f, 2.0f);
        intel.fx_phase = clampf_fast(finite_or(buf[22], 0.0f), 0.0f, 1.0f);
        intel.flags = safe_lround_int(buf[23], 0, 65535, 15);
    }

    void clear_colliders() {
        collider_count = 0;
    }

    void set_colliders(const float *buf, int64_t len) {
        collider_count = 0;
        if (!buf || len < COLLIDER_STRIDE) return;

        const int64_t n_records = len / COLLIDER_STRIDE;
        SceneCollider tmp[MAX_SCENE_COLLIDERS];
        int tmp_count = 0;

        for (int64_t rec = 0; rec < n_records && tmp_count < MAX_SCENE_COLLIDERS; ++rec) {
            const float *p = buf + rec * COLLIDER_STRIDE;
            const float raw_t = p[0];
            if (!std::isfinite(raw_t) || raw_t < 0.5f || raw_t > 3.5f) continue;
            const int ctype = safe_lround_int(raw_t, 0, 4, 0);

            if (ctype == 1) {
                const float cx = finite_or(p[1], 0.0f);
                float y_min = finite_or(p[2], 0.0f);
                const float cz = finite_or(p[3], 0.0f);
                float y_max = finite_or(p[4], y_min + 1.0f);
                if (y_max < y_min) {
                    const float t_swap = y_min;
                    y_min = y_max;
                    y_max = t_swap;
                }
                if (y_max - y_min < 0.05f) y_max = y_min + 0.05f;
                const float rad = clampf_fast(finite_or(p[5], 0.5f), 0.05f, 8.0f);
                const float rest = clampf_fast(finite_or(p[6], 0.5f), 0.0f, 0.98f);
                const float flags = finite_or(p[7], 0.0f);
                tmp[tmp_count++] = {1, cx, y_min, cz, y_max, rad, rest, flags};
            } else if (ctype == 2) {
                const float cx = finite_or(p[1], 0.0f);
                const float cy = finite_or(p[2], 0.0f);
                const float cz = finite_or(p[3], 0.0f);
                const float nx_r = p[4];
                const float ny_r = p[5];
                const float nz_r = p[6];
                if (!std::isfinite(nx_r) || !std::isfinite(ny_r) || !std::isfinite(nz_r)) continue;
                const float n2 = nx_r * nx_r + ny_r * ny_r + nz_r * nz_r;
                if (!std::isfinite(n2) || n2 < 1e-10f) continue;
                const float inv_n = 1.0f / std::sqrt(n2);
                const float rad = clampf_fast(finite_or(p[7], 0.48f), 0.1f, 4.0f);
                tmp[tmp_count++] = {2, cx, cy, cz, nx_r * inv_n, ny_r * inv_n, nz_r * inv_n, rad};
            } else if (ctype == 3) {
                const float cx = finite_or(p[1], 0.0f);
                const float floor_y = finite_or(p[2], 0.0f);
                const float cz = finite_or(p[3], 0.0f);
                const float max_h = clampf_fast(finite_or(p[4], 2.5f), 0.05f, 100.0f);
                const float inner_r = clampf_fast(finite_or(p[5], 28.0f), 0.5f, 500.0f);
                const float rest = clampf_fast(finite_or(p[6], 0.45f), 0.0f, 0.98f);
                tmp[tmp_count++] = {3, cx, floor_y, cz, max_h, inner_r, rest, 0.0f};
            }
        }

        // Order deterministically: Type 2 (Shields) -> Type 1 (Capsules/Cylinders) -> Type 3 (Outer Curbs)
        const int order[3] = {2, 1, 3};
        for (int pass = 0; pass < 3; ++pass) {
            const int want = order[pass];
            for (int i = 0; i < tmp_count; ++i) {
                if (tmp[i].type == want) {
                    colliders[collider_count++] = tmp[i];
                }
            }
        }
    }

    static inline int64_t encode_handle(uint32_t slot_id, uint32_t gen) {
        return (int64_t)(((uint64_t)gen << 20u) | (uint64_t)(slot_id & 0xFFFFFu));
    }

    inline int32_t resolve_handle(int64_t handle) const {
        if (handle <= 0) return -1;
        uint64_t h = (uint64_t)handle;
        if ((h >> 51u) != 0u) return -1;
        uint32_t sid = (uint32_t)(h & 0xFFFFFu);
        uint32_t gen = (uint32_t)(h >> 20u);
        if (sid >= slots.size()) return -1;
        const HandleSlot &s = slots[sid];
        if (s.gen != gen || s.active_idx < 0) return -1;
        return s.active_idx;
    }

    inline void remove_active_idx(int32_t idx) {
        if (idx < 0 || (size_t)idx >= insts.size()) return;
        uint32_t dying_sid = insts.slot_id[(size_t)idx];
        size_t last = insts.size() - 1u;
        if ((size_t)idx != last) {
            uint32_t moved_sid = insts.slot_id[last];
            slots[moved_sid].active_idx = idx;
        }
        insts.swap_pop((size_t)idx);
        slots[dying_sid].active_idx = -1;
        slots[dying_sid].gen = (slots[dying_sid].gen + 1u) & 0x7FFFFFFFu;
        if (slots[dying_sid].gen == 0u) slots[dying_sid].gen = 1u;
        free_slots.push_back(dying_sid);
    }

    void clear_instances() {
        for (size_t i = 0; i < insts.size(); ++i) {
            uint32_t sid = insts.slot_id[i];
            slots[sid].active_idx = -1;
            slots[sid].gen = (slots[sid].gen + 1u) & 0x7FFFFFFFu;
            if (slots[sid].gen == 0u) slots[sid].gen = 1u;
            free_slots.push_back(sid);
        }
        insts.clear();
    }
};

// =========================================================================
// Registered GDExtension Methods
// =========================================================================

static void fn_clear_recipes(void *, GDExtensionClassInstancePtr p_inst,
                             const GDExtensionConstVariantPtr *, GDExtensionInt,
                             GDExtensionVariantPtr, GDExtensionCallError *) {
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    st->recipes.clear();
}

static void fn_register_recipe(void *, GDExtensionClassInstancePtr p_inst,
                               const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                               GDExtensionVariantPtr r_return, GDExtensionCallError *err) {
    if (argc < 2) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int64_t rid = arg_int(args[0]);
    if (rid < 0 || rid >= 65536) { ret_bool(r_return, false); return; }

    int64_t len = 0;
    const float *buf = arg_pf32_const(args[1], len);
    if (!buf || len < HEADER_FLOATS + PALETTE_FLOATS) {
        ret_bool(r_return, false);
        return;
    }

    if (!std::isfinite(buf[0]) || !std::isfinite(buf[6])) {
        ret_bool(r_return, false);
        return;
    }
    double lc_d = std::round((double)buf[6]);
    if (lc_d < 0.0 || lc_d > 4096.0) {
        ret_bool(r_return, false);
        return;
    }
    int layer_count = (int)lc_d;
    if (len < HEADER_FLOATS + PALETTE_FLOATS + (int64_t)layer_count * LAYER_STRIDE) {
        ret_bool(r_return, false);
        return;
    }

    CompiledRecipe R;
    R.valid = true;
    R.duration = std::max(0.05f, buf[0]);
    R.inv_duration = 1.0f / R.duration;
    R.loop = std::isfinite(buf[1]) && buf[1] > 0.5f;
    R.base_scale = std::max(0.05f, finite_or(buf[2], 1.0f));
    R.origin_y = finite_or(buf[3], 0.0f);
    R.hit_time = finite_or(buf[4], -1.0f);
    R.shake = std::max(0.0f, finite_or(buf[5], 0.0f));
    R.flags = safe_lround_u32(buf[7], 0u);

    for (int i = 0; i < 4; ++i) {
        int po = HEADER_FLOATS + i * 4;
        R.pal[i][0] = finite_or(buf[po + 0], 1.0f);
        R.pal[i][1] = finite_or(buf[po + 1], 1.0f);
        R.pal[i][2] = finite_or(buf[po + 2], 1.0f);
        R.pal[i][3] = finite_or(buf[po + 3], 1.0f);
    }

    R.layers.resize((size_t)layer_count);
    for (int li = 0; li < layer_count; ++li) {
        const float *b = buf + HEADER_FLOATS + PALETTE_FLOATS + li * LAYER_STRIDE;
        CompiledLayer &L = R.layers[(size_t)li];
        L.kind = safe_lround_int(b[0], -1, 1000, -1);
        L.batch_mode = safe_lround_int(b[1], 0, 16, 0);
        L.t0 = clampf_fast(b[2], 0.0f, 0.999f);
        L.t1 = clampf_fast(finite_or(b[3], 1.0f), L.t0 + 0.001f, 1.0f);
        L.inv_dt = 1.0f / std::max(0.001f, L.t1 - L.t0);
        L.count = safe_lround_int(b[4], 1, 128, 1);
        L.seed_off = safe_lround_u32(b[5], 0u);

        L.pos0 = {finite_or(b[6]), finite_or(b[7]), finite_or(b[8])};
        L.pos1 = {finite_or(b[9]), finite_or(b[10]), finite_or(b[11])};
        L.scale0 = {finite_or(b[12], 1.0f), finite_or(b[13], 1.0f), finite_or(b[14], 1.0f)};
        L.scale1 = {finite_or(b[15], 1.0f), finite_or(b[16], 1.0f), finite_or(b[17], 1.0f)};
        L.rot0 = {finite_or(b[18]), finite_or(b[19]), finite_or(b[20])};
        L.rot1 = {finite_or(b[21]), finite_or(b[22]), finite_or(b[23])};

        L.c0 = safe_lround_int(b[24], -1, 3, 2);
        L.c1 = safe_lround_int(b[25], -1, 3, 1);
        L.alpha_in = clampf_fast(finite_or(b[26], 0.1f), 0.001f, 0.99f);
        L.alpha_out = clampf_fast(finite_or(b[27], 0.45f), 0.001f, 0.99f);
        L.hdr = std::max(0.0f, finite_or(b[28], 0.0f));
        L.style = safe_lround_int(b[29], 0, 64, 0);
        L.spread = finite_or(b[30]);
        L.speed = finite_or(b[31]);
        L.gravity = finite_or(b[32]);
        L.drag = std::max(0.0f, finite_or(b[33], 0.0f));
        L.swirl = finite_or(b[34]);
        L.turbulence = finite_or(b[35]);
        L.arc_span = finite_or(b[36], 1.0f);
        L.ease = safe_lround_int(b[37], 0, 16, 0);
        L.stretch = finite_or(b[38]);
        L.dark_core = finite_or(b[39]);
        L.light_range = std::max(0.5f, finite_or(b[40], 6.0f));
        L.emit_mode = safe_lround_int(b[41], 0, 16, 0);
        L.life_min = clampf_fast(finite_or(b[42], 0.4f), 0.05f, 1.0f);
        L.life_max = clampf_fast(finite_or(b[43], 1.0f), L.life_min, 1.0f);
        L.explicit_rgba[0] = finite_or(b[44], 0.0f);
        L.explicit_rgba[1] = finite_or(b[45], 0.0f);
        L.explicit_rgba[2] = finite_or(b[46], 0.0f);
        L.explicit_rgba[3] = finite_or(b[47], 1.0f);
    }

    if ((size_t)rid >= st->recipes.size()) {
        st->recipes.resize((size_t)rid + 1u);
    }
    st->recipes[(size_t)rid] = std::move(R);
    ret_bool(r_return, true);
}

static void fn_spawn_instance(void *, GDExtensionClassInstancePtr p_inst,
                              const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                              GDExtensionVariantPtr r_return, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int64_t rid = arg_int(args[0]);
    if (rid < 0 || (size_t)rid >= st->recipes.size() || !st->recipes[(size_t)rid].valid) {
        ret_int(r_return, -1);
        return;
    }

    float px = finite_or(arg_float(args[1]), 0.0f);
    float py = finite_or(arg_float(args[2]), 0.0f);
    float pz = finite_or(arg_float(args[3]), 0.0f);
    float yaw = finite_or(arg_float(args[4]), 0.0f);
    float sc = std::max(0.01f, finite_or(arg_float(args[5]), 1.0f));
    float spd = finite_or(arg_float(args[6]), 1.0f);
    if (spd < 0.0f) spd = 0.0f;
    uint32_t seed = (uint32_t)arg_int(args[7]);

    int64_t pal_len = 0;
    const float *pal_ptr = arg_pf32_const(args[8], pal_len);

    uint32_t sid = 0;
    if (!st->free_slots.empty()) {
        sid = st->free_slots.back();
        st->free_slots.pop_back();
    } else {
        if (st->slots.size() >= 0xFFFFEu) {
            ret_int(r_return, -1);
            return;
        }
        sid = (uint32_t)st->slots.size();
        st->slots.push_back(HandleSlot{});
    }

    int32_t active_idx = (int32_t)st->insts.size();
    st->slots[sid].active_idx = active_idx;

    st->insts.recipe_id.push_back((int32_t)rid);
    st->insts.px.push_back(px);
    st->insts.py.push_back(py);
    st->insts.pz.push_back(pz);
    st->insts.yaw.push_back(yaw);
    st->insts.scale.push_back(sc);
    st->insts.speed.push_back(spd);
    st->insts.time.push_back(0.0f);
    st->insts.seed.push_back(seed);
    st->insts.playing.push_back(1u);
    st->insts.slot_id.push_back(sid);

    size_t po_base = st->insts.pal_override.size();
    st->insts.pal_override.resize(po_base + 16u, 1.0f);
    if (pal_ptr && pal_len >= 16) {
        st->insts.has_pal_override.push_back(1u);
        for (size_t k = 0; k < 16u; ++k) {
            st->insts.pal_override[po_base + k] = finite_or(pal_ptr[k], 1.0f);
        }
    } else if (pal_ptr && pal_len >= 12) {
        st->insts.has_pal_override.push_back(1u);
        for (int c = 0; c < 4; ++c) {
            st->insts.pal_override[po_base + c * 4 + 0] = finite_or(pal_ptr[c * 3 + 0], 1.0f);
            st->insts.pal_override[po_base + c * 4 + 1] = finite_or(pal_ptr[c * 3 + 1], 1.0f);
            st->insts.pal_override[po_base + c * 4 + 2] = finite_or(pal_ptr[c * 3 + 2], 1.0f);
            st->insts.pal_override[po_base + c * 4 + 3] = 1.0f;
        }
    } else {
        st->insts.has_pal_override.push_back(0u);
    }

    ret_int(r_return, Pixelfx3DState::encode_handle(sid, st->slots[sid].gen));
}

static void fn_set_instance_transform(void *, GDExtensionClassInstancePtr p_inst,
                                      const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                      GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int32_t idx = st->resolve_handle(arg_int(args[0]));
    if (idx < 0) return;
    st->insts.px[(size_t)idx] = finite_or(arg_float(args[1]), 0.0f);
    st->insts.py[(size_t)idx] = finite_or(arg_float(args[2]), 0.0f);
    st->insts.pz[(size_t)idx] = finite_or(arg_float(args[3]), 0.0f);
    st->insts.yaw[(size_t)idx] = finite_or(arg_float(args[4]), 0.0f);
    float sc = std::max(0.01f, finite_or(arg_float(args[5]), 1.0f));
    st->insts.scale[(size_t)idx] = sc;
}

static void fn_set_instance_time(void *, GDExtensionClassInstancePtr p_inst,
                                 const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                 GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int32_t idx = st->resolve_handle(arg_int(args[0]));
    if (idx < 0) return;
    float t = finite_or(arg_float(args[1]), 0.0f);
    int32_t rid = st->insts.recipe_id[(size_t)idx];
    if (rid >= 0 && (size_t)rid < st->recipes.size() && st->recipes[(size_t)rid].valid) {
        const CompiledRecipe &R = st->recipes[(size_t)rid];
        if (R.loop && R.duration > 0.0f && t >= 0.0f) {
            t = std::fmod(t, R.duration);
            if (!std::isfinite(t) || t < 0.0f) t = 0.0f;
        }
    }
    st->insts.time[(size_t)idx] = t;
    st->insts.playing[(size_t)idx] = arg_bool(args[2]) ? 1u : 0u;
}

static void fn_despawn_instance(void *, GDExtensionClassInstancePtr p_inst,
                                const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 1) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int32_t idx = st->resolve_handle(arg_int(args[0]));
    if (idx >= 0) st->remove_active_idx(idx);
}

static void fn_clear_instances(void *, GDExtensionClassInstancePtr p_inst,
                               const GDExtensionConstVariantPtr *, GDExtensionInt,
                               GDExtensionVariantPtr, GDExtensionCallError *) {
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    st->clear_instances();
}

static void fn_set_colliders(void *, GDExtensionClassInstancePtr p_inst,
                             const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                             GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 1) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int64_t len = 0;
    const float *buf = arg_pf32_const(args[0], len);
    st->set_colliders(buf, len);
}

static void fn_clear_colliders(void *, GDExtensionClassInstancePtr p_inst,
                               const GDExtensionConstVariantPtr *, GDExtensionInt,
                               GDExtensionVariantPtr, GDExtensionCallError *) {
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    st->clear_colliders();
}

static void fn_set_intel_state(void *, GDExtensionClassInstancePtr p_inst,
                               const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                               GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 1) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int64_t len = 0;
    const float *buf = arg_pf32_const(args[0], len);
    st->set_intel_state(buf, len);
}

static void fn_clear_intel_state(void *, GDExtensionClassInstancePtr p_inst,
                                 const GDExtensionConstVariantPtr *, GDExtensionInt,
                                 GDExtensionVariantPtr, GDExtensionCallError *) {
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    st->clear_intel_state();
}

static void fn_active_count(void *, GDExtensionClassInstancePtr p_inst,
                            const GDExtensionConstVariantPtr *, GDExtensionInt,
                            GDExtensionVariantPtr r_return, GDExtensionCallError *) {
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    ret_int(r_return, (int64_t)st->insts.size());
}

static void fn_is_instance_done(void *, GDExtensionClassInstancePtr p_inst,
                                const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                GDExtensionVariantPtr r_return, GDExtensionCallError *err) {
    if (argc < 1) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);
    int32_t idx = st->resolve_handle(arg_int(args[0]));
    if (idx < 0) {
        ret_bool(r_return, true);
        return;
    }
    int32_t rid = st->insts.recipe_id[(size_t)idx];
    if (rid < 0 || (size_t)rid >= st->recipes.size() || !st->recipes[(size_t)rid].valid) {
        ret_bool(r_return, true);
        return;
    }
    const CompiledRecipe &R = st->recipes[(size_t)rid];
    bool done = (!R.loop) && (st->insts.time[(size_t)idx] >= R.duration);
    ret_bool(r_return, done);
}

static void fn_step_and_pack(void *, GDExtensionClassInstancePtr p_inst,
                             const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                             GDExtensionVariantPtr r_return, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    auto *st = static_cast<Pixelfx3DState *>(p_inst);

    float dt = finite_or(arg_float(args[0]), 0.0f);
    if (dt < 0.0f) dt = 0.0f;
    Vec3 cam_pos = {
        finite_or(arg_float(args[1]), 0.0f),
        finite_or(arg_float(args[2]), 0.0f),
        finite_or(arg_float(args[3]), 0.0f)
    };

    float *bptrs[BATCH_COUNT];
    uint32_t bcaps[BATCH_COUNT];
    for (int b = 0; b < BATCH_COUNT; ++b) {
        int64_t len = 0;
        bptrs[b] = arg_pf32_mut(args[4 + b], len);
        bcaps[b] = (bptrs[b] && len >= INSTANCE_STRIDE) ? (uint32_t)(len / INSTANCE_STRIDE) : 0u;
    }

    int64_t lights_len = 0;
    float *lights_ptr = arg_pf32_mut(args[11], lights_len);
    int64_t counts_len = 0;
    int32_t *counts_ptr = arg_pi32_mut(args[12], counts_len);

    // Step 1: advance active instances and prune finished / invalid ones (even when dt == 0)
    {
        size_t i = 0;
        while (i < st->insts.size()) {
            int32_t rid = st->insts.recipe_id[i];
            if (rid < 0 || (size_t)rid >= st->recipes.size() || !st->recipes[(size_t)rid].valid) {
                st->remove_active_idx((int32_t)i);
                continue;
            }
            const CompiledRecipe &R = st->recipes[(size_t)rid];
            float t = st->insts.time[i];
            if (dt > 0.0f && st->insts.playing[i]) {
                t += dt * st->insts.speed[i];
            }
            if (!std::isfinite(t)) {
                if (R.loop) {
                    st->insts.time[i] = 0.0f;
                    ++i;
                } else {
                    st->remove_active_idx((int32_t)i);
                }
                continue;
            }
            if (R.loop) {
                if (t >= R.duration) {
                    t = std::fmod(t, R.duration);
                    if (!std::isfinite(t) || t < 0.0f) t = 0.0f;
                }
                st->insts.time[i] = t;
                ++i;
            } else if (t >= R.duration) {
                st->remove_active_idx((int32_t)i);
            } else {
                st->insts.time[i] = t;
                ++i;
            }
        }
    }

    uint32_t out_counts[BATCH_COUNT] = {};
    TopLights top_lights;
    float max_shake = 0.0f;

    const size_t n_active = st->insts.size();
    if (n_active > 0) {
        EvalContext ctx = {&st->recipes, cam_pos, st->colliders, st->collider_count, &st->intel};
        if (n_active >= 48u) {
            g_pool.run_parallel(ctx, st->insts, bcaps, bptrs, out_counts, top_lights, max_shake);
        } else {
            BatchSink sink;
            sink.use_staging = false;
            for (int b = 0; b < BATCH_COUNT; ++b) {
                sink.direct_ptr[b] = bptrs[b];
                sink.direct_cap[b] = bcaps[b];
                sink.counts[b] = 0;
            }
            evaluate_range(ctx, st->insts, 0, n_active, sink, top_lights, max_shake);
            for (int b = 0; b < BATCH_COUNT; ++b) {
                out_counts[b] = sink.counts[b];
            }
        }
    }

    // Sort Top-8 lights descending by energy so OmniLight3D slots stay stable
    if (top_lights.count > 1) {
        std::sort(top_lights.items, top_lights.items + top_lights.count,
                  [](const LightEntry &a, const LightEntry &b) { return a.energy > b.energy; });
    }

    int lights_written = 0;
    if (lights_ptr && lights_len >= LIGHT_STRIDE) {
        int lights_cap = (int)std::min<int64_t>((int64_t)MAX_LIGHTS, lights_len / LIGHT_STRIDE);
        lights_written = std::min(top_lights.count, lights_cap);
        for (int i = 0; i < lights_written; ++i) {
            const LightEntry &e = top_lights.items[i];
            float *lo = lights_ptr + i * LIGHT_STRIDE;
            lo[0] = e.wx; lo[1] = e.wy; lo[2] = e.wz;
            lo[3] = e.r;  lo[4] = e.g;  lo[5] = e.b;
            lo[6] = e.energy; lo[7] = e.range;
        }
        if (lights_written < lights_cap) {
            std::memset(lights_ptr + lights_written * LIGHT_STRIDE, 0,
                        (size_t)(lights_cap - lights_written) * LIGHT_STRIDE * sizeof(float));
        }
        if (lights_len >= MAX_LIGHTS * LIGHT_STRIDE + 1) {
            lights_ptr[MAX_LIGHTS * LIGHT_STRIDE] = max_shake;
        }
    }

    int64_t total_emitted = 0;
    for (int b = 0; b < BATCH_COUNT; ++b) {
        total_emitted += (int64_t)out_counts[b];
        if (counts_ptr && b < counts_len) {
            counts_ptr[b] = (int32_t)out_counts[b];
        }
    }
    if (counts_ptr && counts_len > BATCH_COUNT) {
        counts_ptr[BATCH_COUNT] = (int32_t)lights_written;
    }

    ret_int(r_return, total_emitted);
}

// =========================================================================
// Class Registration Boilerplate
// =========================================================================

static GDExtensionObjectPtr create_instance(void *, GDExtensionBool) {
    GDExtensionObjectPtr obj = G.construct_object2(&G.sn_parent);
    auto *inst = new Pixelfx3DState();
    G.object_set_instance(obj, &G.sn_class, inst);
    return obj;
}

static void free_instance(void *, GDExtensionClassInstancePtr p_inst) {
    delete static_cast<Pixelfx3DState *>(p_inst);
}

static const char *const ARG_NAMES[16] = {
    "a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7",
    "a8", "a9", "a10", "a11", "a12", "a13", "a14", "a15"
};

static void reg_method(
    const StringNameBuf &cls,
    const char *name,
    GDExtensionClassMethodCall fn,
    uint32_t argc,
    const GDExtensionVariantType *arg_types,
    bool has_ret,
    GDExtensionVariantType ret_type) {
    StringNameBuf mname = make_sn(name);
    StringNameBuf empty_sn = make_sn("");
    StringBuf empty_str = make_str("");
    std::vector<GDExtensionPropertyInfo> arg_info(argc);
    std::vector<GDExtensionClassMethodArgumentMetadata> arg_meta(argc, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE);
    std::vector<StringNameBuf> arg_names(argc);
    for (uint32_t i = 0; i < argc; ++i) {
        arg_names[i] = make_sn(i < 16u ? ARG_NAMES[i] : "arg");
        arg_info[i] = {arg_types[i], &arg_names[i], &empty_sn, 0, &empty_str, 0};
    }
    GDExtensionPropertyInfo ret_info = {ret_type, &empty_sn, &empty_sn, 0, &empty_str, 0};
    GDExtensionClassMethodInfo mi = {};
    mi.name = &mname;
    mi.call_func = fn;
    mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL;
    mi.has_return_value = has_ret ? 1 : 0;
    mi.return_value_info = has_ret ? &ret_info : nullptr;
    mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    mi.argument_count = argc;
    mi.arguments_info = argc ? arg_info.data() : nullptr;
    mi.arguments_metadata = argc ? arg_meta.data() : nullptr;
    G.register_method(G.library, &cls, &mi);

    for (uint32_t i = 0; i < argc; ++i) {
        G.destroy_string_name(&arg_names[i]);
    }
    G.destroy_string(&empty_str);
    G.destroy_string_name(&empty_sn);
    G.destroy_string_name(&mname);
}

using VT = GDExtensionVariantType;
constexpr VT T_NIL = GDEXTENSION_VARIANT_TYPE_NIL;
constexpr VT T_B = GDEXTENSION_VARIANT_TYPE_BOOL;
constexpr VT T_I = GDEXTENSION_VARIANT_TYPE_INT;
constexpr VT T_F = GDEXTENSION_VARIANT_TYPE_FLOAT;
constexpr VT T_PI32 = GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY;
constexpr VT T_PF32 = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY;

static void initialize(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;

    G.string_name_new(&G.sn_size, "size", 0);
    G.string_name_new(&G.sn_class, "Pixelfx3DNative", 0);
    G.string_name_new(&G.sn_parent, "RefCounted", 0);
    G.sn_ready = true;

    GDExtensionClassCreationInfo4 info = {};
    info.is_exposed = 1;
    info.create_instance_func = create_instance;
    info.free_instance_func = free_instance;
    G.register_class4(G.library, &G.sn_class, &G.sn_parent, &info);

    reg_method(G.sn_class, "clear_recipes", fn_clear_recipes, 0, nullptr, false, T_NIL);

    {
        const VT a[] = {T_I, T_PF32};
        reg_method(G.sn_class, "register_recipe", fn_register_recipe, 2, a, true, T_B);
    }
    {
        const VT a[] = {T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_PF32};
        reg_method(G.sn_class, "spawn_instance", fn_spawn_instance, 9, a, true, T_I);
    }
    {
        const VT a[] = {T_I, T_F, T_F, T_F, T_F, T_F};
        reg_method(G.sn_class, "set_instance_transform", fn_set_instance_transform, 6, a, false, T_NIL);
    }
    {
        const VT a[] = {T_I, T_F, T_B};
        reg_method(G.sn_class, "set_instance_time", fn_set_instance_time, 3, a, false, T_NIL);
    }
    {
        const VT a[] = {T_I};
        reg_method(G.sn_class, "despawn_instance", fn_despawn_instance, 1, a, false, T_NIL);
    }
    reg_method(G.sn_class, "clear_instances", fn_clear_instances, 0, nullptr, false, T_NIL);
    {
        const VT a[] = {T_PF32};
        reg_method(G.sn_class, "set_colliders", fn_set_colliders, 1, a, false, T_NIL);
    }
    reg_method(G.sn_class, "clear_colliders", fn_clear_colliders, 0, nullptr, false, T_NIL);
    {
        const VT a[] = {T_PF32};
        reg_method(G.sn_class, "set_intel_state", fn_set_intel_state, 1, a, false, T_NIL);
    }
    reg_method(G.sn_class, "clear_intel_state", fn_clear_intel_state, 0, nullptr, false, T_NIL);
    reg_method(G.sn_class, "active_count", fn_active_count, 0, nullptr, true, T_I);
    {
        const VT a[] = {T_I};
        reg_method(G.sn_class, "is_instance_done", fn_is_instance_done, 1, a, true, T_B);
    }
    {
        const VT a[] = {T_F, T_F, T_F, T_F, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PI32};
        reg_method(G.sn_class, "step_and_pack", fn_step_and_pack, 13, a, true, T_I);
    }
}

static void deinitialize(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    g_pool.shutdown();
    if (G.sn_ready && G.destroy_string_name) {
        G.destroy_string_name(&G.sn_size);
        G.destroy_string_name(&G.sn_class);
        G.destroy_string_name(&G.sn_parent);
        G.sn_ready = false;
    }
}

} // namespace

#if defined(_WIN32)
#define PFX3D_EXPORT __declspec(dllexport)
#else
#define PFX3D_EXPORT __attribute__((visibility("default")))
#endif

extern "C" PFX3D_EXPORT GDExtensionBool pixelfx3d_native_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization) {
    if (!p_get_proc_address || !p_library || !r_initialization) return 0;

    G.library = p_library;
    auto load = [&](const char *name) { return p_get_proc_address(name); };

    G.register_class4 = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClass4>(load("classdb_register_extension_class4"));
    G.register_method = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>(load("classdb_register_extension_class_method"));
    G.construct_object2 = reinterpret_cast<GDExtensionInterfaceClassdbConstructObject2>(load("classdb_construct_object2"));
    G.object_set_instance = reinterpret_cast<GDExtensionInterfaceObjectSetInstance>(load("object_set_instance"));
    G.string_name_new = reinterpret_cast<GDExtensionInterfaceStringNameNewWithLatin1Chars>(load("string_name_new_with_latin1_chars"));
    G.string_new = reinterpret_cast<GDExtensionInterfaceStringNewWithLatin1Chars>(load("string_new_with_latin1_chars"));
    G.variant_get_type = reinterpret_cast<GDExtensionInterfaceVariantGetType>(load("variant_get_type"));
    G.variant_call = reinterpret_cast<GDExtensionInterfaceVariantCall>(load("variant_call"));
    G.variant_destroy = reinterpret_cast<GDExtensionInterfaceVariantDestroy>(load("variant_destroy"));
    G.variant_from_type = reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(load("get_variant_from_type_constructor"));
    G.variant_to_type = reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(load("get_variant_to_type_constructor"));
    G.variant_internal_ptr = reinterpret_cast<GDExtensionInterfaceGetVariantGetInternalPtrFunc>(load("variant_get_ptr_internal_getter"));
    G.variant_destructor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrDestructor>(load("variant_get_ptr_destructor"));
    G.pf32_idx = reinterpret_cast<GDExtensionInterfacePackedFloat32ArrayOperatorIndex>(load("packed_float32_array_operator_index"));
    G.pf32_cidx = reinterpret_cast<GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst>(load("packed_float32_array_operator_index_const"));
    G.pi32_idx = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndex>(load("packed_int32_array_operator_index"));
    G.pi32_cidx = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndexConst>(load("packed_int32_array_operator_index_const"));

    if (!G.register_class4 || !G.register_method || !G.construct_object2 ||
        !G.object_set_instance || !G.string_name_new || !G.string_new ||
        !G.variant_get_type || !G.variant_call || !G.variant_destroy ||
        !G.variant_from_type || !G.variant_to_type || !G.variant_internal_ptr ||
        !G.variant_destructor || !G.pf32_idx || !G.pf32_cidx ||
        !G.pi32_idx || !G.pi32_cidx) {
        return 0;
    }

    G.from_int = G.variant_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.from_bool = G.variant_from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.to_int = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.to_float = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
    G.to_bool = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.ptr_pf32 = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    G.ptr_pi32 = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    G.destroy_string_name = G.variant_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    G.destroy_string = G.variant_destructor(GDEXTENSION_VARIANT_TYPE_STRING);

    if (!G.from_int || !G.from_bool || !G.to_int || !G.to_float || !G.to_bool ||
        !G.ptr_pf32 || !G.ptr_pi32 || !G.destroy_string_name || !G.destroy_string) {
        return 0;
    }

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->initialize = initialize;
    r_initialization->deinitialize = deinitialize;
    return 1;
}
