extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/health-bar-hit",
	"category": "ui",
	"theme": "Destined Death Crimson Vitality Drain Jolt",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.54,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			# Primary crimson vitality gauge bar jolting under heavy strike
			S.beam({
				"t0": 0.0, "t1": 0.86, "count": 1, "seed_off": 11,
				"pos0": [-1.55, 1.55, 0.0], "pos1": [1.55, 1.55, 0.0],
				"scale0": [0.14, 1.0, 0.14], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 1, "hdr": 5.2, "style": S.BEAM_LASER,
				"speed": 10.0, "turbulence": 0.24,
				"alpha_in": 0.04, "alpha_out": 0.48, "ease": S.EASE_OUT_QUAD,
			}),
			# Trailing golden-white delayed damage-burn segment bleeding down
			S.beam({
				"t0": 0.12, "t1": 0.80, "count": 1, "seed_off": 23,
				"pos0": [0.15, 1.55, 0.0], "pos1": [1.55, 1.55, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.BEAM_FLAME,
				"speed": 8.0, "swirl": 2.4, "turbulence": 0.35,
				"alpha_in": 0.05, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hero hit-jolt anamorphic crimson-gold rupture flare on bar break
			S.burst({
				"t0": 0.16, "t1": 0.52, "count": 4, "seed_off": 37,
				"pos0": [0.45, 1.55, 0.0], "pos1": [0.25, 1.55, 0.0],
				"scale0": [2.4, 0.44, 1.0], "scale1": [3.2, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Destined Death crimson drain crackle arcing across the severed segment
			S.bolts({
				"t0": 0.14, "t1": 0.58, "count": 8, "seed_off": 53,
				"pos0": [-0.25, 1.55, 0.0], "pos1": [1.55, 1.55, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.018, 1.0, 0.018],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.28, "speed": 24.0,
				"turbulence": 0.68, "alpha_in": 0.05, "alpha_out": 0.55,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Fracturing obsidian-crimson lost-HP bar shards peeling and falling away
			S.solid({
				"t0": 0.18, "t1": 0.96, "count": 14, "seed_off": 71,
				"pos0": [0.25, 1.55, 0.0], "pos1": [1.45, 1.55, 0.0],
				"scale0": [0.16, 0.16, 0.08], "scale1": [0.06, 0.06, 0.04],
				"c0": 2, "c1": 1, "hdr": 3.8, "style": S.SOLID_SHARD,
				"dark_core": 1.0, "emit_mode": S.EMIT_LINE, "spread": 0.28,
				"speed": 3.8, "gravity": -8.8, "drag": 0.9,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Sharp crimson-gold spark streaks shearing off the drained segment
			S.burst({
				"t0": 0.18, "t1": 0.78, "count": 28, "seed_off": 103,
				"pos0": [0.2, 1.55, 0.0], "pos1": [1.5, 1.55, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.35, "speed": 5.4,
				"gravity": -4.2, "drag": 1.5, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Dripping crimson blood droplets & blackened Destined Death burn smoke
			S.burst({
				"t0": 0.20, "t1": 0.96, "count": 18, "seed_off": 137,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.2, 1.55, 0.0], "pos1": [1.4, 1.55, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "hdr": 1.2, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_LINE, "spread": 0.32, "speed": 2.4,
				"gravity": -7.8, "drag": 0.9, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.92,
			}),
			S.burst({
				"t0": 0.22, "t1": 1.0, "count": 16, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.3, 1.55, 0.0], "pos1": [1.3, 1.85, 0.0],
				"scale0": [0.30, 0.30, 0.30], "scale1": [0.95, 0.95, 0.95],
				"color": "#16050B", "alpha_in": 0.08, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.35, "speed": 1.8, "gravity": 1.1, "drag": 1.6,
				"stretch": 1.0, "life_min": 0.5, "life_max": 1.0,
			}),
			# Crimson vitality jolt light
			S.light({
				"t0": 0.04, "t1": 0.88, "seed_off": 197,
				"pos0": [0.35, 1.58, 0.0], "pos1": [0.35, 1.58, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.4, "light_range": 8.6,
				"turbulence": 0.25, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
