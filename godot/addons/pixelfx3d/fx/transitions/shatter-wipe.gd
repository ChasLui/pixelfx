extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/shatter-wipe",
	"category": "transitions",
	"theme": "Carian Glintstone Shatter-Glass Veil",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.56,
	"shake": 0.46,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			# Phase 1: Fracturing Carian glintstone glass pane cracking under tension
			S.shell({
				"t0": 0.0, "t1": 0.56, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.8, 2.1, 0.65], "scale1": [3.5, 2.5, 0.72],
				"c0": 1, "c1": 2, "hdr": 3.8, "style": 1, "turbulence": 0.45,
				"dark_core": 0.85, "alpha_in": 0.08, "alpha_out": 0.12,
				"ease": S.EASE_IN_QUAD,
			}),
			# Spiderweb fracture lightning racing diagonally across the glass sheet
			S.bolts({
				"t0": 0.16, "t1": 0.58, "count": 12, "seed_off": 29,
				"pos0": [-2.8, 2.35, 0.0], "pos1": [2.8, 0.55, 0.0],
				"scale0": [0.045, 1.0, 0.045], "scale1": [0.085, 1.0, 0.085],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.72, "speed": 18.0,
				"turbulence": 0.78, "alpha_in": 0.10, "alpha_out": 0.12,
				"ease": S.EASE_IN_QUAD,
			}),
			# Phase 2 Hero Shatter: Explosive shockwave shell & blinding flare
			S.shell({
				"t0": 0.50, "t1": 0.78, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [4.1, 3.2, 4.1],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.52,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.50, "t1": 0.76, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.0, 0.60, 1.0], "scale1": [4.2, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.10, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# 24 tumbling faceted Carian glintstone glass shards exploding outward
			S.solid({
				"t0": 0.50, "t1": 1.0, "count": 24, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.28, 0.42, 0.12], "scale1": [0.12, 0.18, 0.06],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.SOLID_CRYSTAL,
				"dark_core": 0.75, "emit_mode": S.EMIT_SPHERE, "spread": 1.35,
				"speed": 6.8, "gravity": -9.8, "drag": 0.65,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Glittering frost-crystal glass dust bursting across viewport
			S.burst({
				"t0": 0.50, "t1": 0.96, "count": 32, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.25, "speed": 6.4,
				"gravity": -3.6, "drag": 1.7, "stretch": 1.0,
				"life_min": 0.38, "life_max": 0.92,
			}),
			# Razor-sharp Carian spark streaks radiating from the shatter point
			S.burst({
				"t0": 0.50, "t1": 0.92, "count": 26, "seed_off": 139,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.75, "speed": 7.6,
				"gravity": -2.4, "drag": 1.6, "stretch": 3.4,
				"life_min": 0.32, "life_max": 0.85,
			}),
			# Cool Carian sapphire dust cloud billowing behind the falling panes
			S.burst({
				"t0": 0.51, "t1": 1.0, "count": 20, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [1.42, 1.42, 1.42],
				"color": "#1E2B5C", "alpha_in": 0.08, "alpha_out": 0.60,
				"hdr": 0.46, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.1, "speed": 2.8, "gravity": -0.4, "drag": 2.0,
				"turbulence": 0.4, "stretch": 1.0,
				"life_min": 0.52, "life_max": 1.0,
			}),
			# Piercing Carian sapphire shatter light
			S.light({
				"t0": 0.14, "t1": 0.94, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "light_range": 12.0,
				"alpha_in": 0.28, "alpha_out": 0.60, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
