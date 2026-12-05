extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/jetpack",
	"category": "scifi",
	"theme": "Crucible Twin-Furnace Thruster Plume",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Left thruster roaring crucible flame plume
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [-0.26, 1.32, -0.22], "pos1": [-0.36, 0.06, -0.44],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.36, 1.0, 0.36],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.BEAM_FLAME,
				"speed": 10.5, "swirl": 2.6, "turbulence": 0.38,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Right thruster roaring crucible flame plume
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.26, 1.32, -0.22], "pos1": [0.36, 0.06, -0.44],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.36, 1.0, 0.36],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.BEAM_FLAME,
				"speed": 10.5, "swirl": -2.6, "turbulence": 0.38,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# White-hot mach-diamond inner core jets inside nozzles
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 37,
				"pos0": [0.0, 1.30, -0.22], "pos1": [0.0, 0.42, -0.36],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 3, "hdr": 6.8, "style": S.BEAM_LASER,
				"spread": 0.26, "speed": 14.0, "turbulence": 0.12,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Thruster bell heat-shimmer aura
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [0.0, 1.24, -0.25], "pos1": [0.0, 1.24, -0.25],
				"scale0": [0.48, 0.34, 0.36], "scale1": [0.56, 0.40, 0.42],
				"c0": 3, "c1": 2, "hdr": 4.2, "turbulence": 0.45,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Floor scorch glow pool beneath exhaust wash
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 0.025, -0.42], "pos1": [0.0, 0.025, -0.42],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.7, 1.0, 2.7],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.DECAL_GLOW,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Ground wash pressure ring rippling across dust
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 79,
				"pos0": [0.0, 0.032, -0.42], "pos1": [0.0, 0.032, -0.42],
				"scale0": [0.9, 1.0, 0.9], "scale1": [2.9, 1.0, 2.9],
				"c0": 2, "c1": 1, "hdr": 2.6, "style": S.DECAL_RING,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# High-velocity downward furnace spark streaks
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 97,
				"pos0": [0.0, 1.24, -0.24], "pos1": [0.0, 0.06, -0.46],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.42, "speed": 6.4,
				"gravity": -4.2, "drag": 1.2, "turbulence": 0.35, "stretch": 3.2,
				"life_min": 0.24, "life_max": 0.58,
			}),
			# Billowing self-shadowed exhaust smoke rolling out across the floor
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.24, -0.42], "pos1": [0.0, 0.85, -1.15],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.18, 1.18, 1.18],
				"color": "#261B16", "alpha_in": 0.12, "alpha_out": 0.58,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 0.55, "speed": 2.4, "gravity": 0.95, "drag": 1.8,
				"turbulence": 0.52, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# Rising ember ash kicked up by the exhaust wash
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 157,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.15, -0.42], "pos1": [0.0, 1.4, -0.85],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_RING, "spread": 0.85, "speed": 2.2,
				"gravity": 1.2, "drag": 1.5, "swirl": 1.6, "turbulence": 0.65,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.85,
			}),
			# Warm fiery thruster light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 0.72, -0.36], "pos1": [0.0, 0.72, -0.36],
				"c0": 2, "c1": 3, "hdr": 5.4, "light_range": 8.6,
				"turbulence": 0.36, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
