extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/coin-drop",
	"category": "spawn",
	"theme": "golden_rune_drop",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.14,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Initial soft pop flash where the enemy vanishes
			S.shell({
				"t0": 0.0, "t1": 0.18, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.05, 1.05, 1.05],
				"c0": 3, "c1": 2, "hdr": 5.2, "turbulence": 0.3,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Soft twilight-violet vanish puff behind the bursting coins
			S.burst({
				"t0": 0.02, "t1": 0.45, "count": 16, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.85, 0.85, 0.85],
				"color": "#5C5470", "c1": 0, "hdr": 0.4,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 2.2, "gravity": 0.7, "drag": 2.4,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Fountain of spinning golden coins/rune shards arcing out & landing
			S.solid({
				"t0": 0.04, "t1": 0.94, "count": 11, "seed_off": 47,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.14, 0.14, 0.045], "scale1": [0.13, 0.13, 0.045],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.75, "speed": 4.4,
				"gravity": -8.2, "drag": 0.9, "swirl": 1.4,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Floor twinkle cross-flares glinting where coins settle
			S.stream({
				"t0": 0.28, "t1": 0.98, "count": 18, "seed_off": 71,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.22, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.25, "speed": 0.4,
				"gravity": 0.25, "life_min": 0.22, "life_max": 0.5,
			}),
			# Rising golden rune motes sparkling up from the loot scatter
			S.stream({
				"t0": 0.1, "t1": 0.95, "count": 22, "seed_off": 97,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_RING, "spread": 1.15, "speed": 1.2,
				"gravity": 1.1, "drag": 0.8, "swirl": 1.6,
				"life_min": 0.35, "life_max": 0.8,
			}),
			# Warm golden pool highlighting the dropped coins on the stone floor
			S.decal({
				"t0": 0.08, "t1": 0.96, "count": 1, "seed_off": 131,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [2.8, 1.0, 2.8],
				"c0": 2, "c1": 1, "hdr": 2.6, "style": S.DECAL_GLOW,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Warm tarnished-gold dynamic loot light
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 163,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 0.35, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 6.5,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
