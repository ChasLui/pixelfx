extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/bird",
	"category": "critters",
	"theme": "Stormhawk Deenh Spirit Ash",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Soaring Spirit-Ash Stormhawks banking in a regal aerial orbit
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 13,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.24, 0.0],
				"scale0": [0.56, 0.14, 0.28], "scale1": [0.52, 0.16, 0.26],
				"rot0": [0.14, 0.0, 0.24], "rot1": [0.14, 6.283, 0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.72, "speed": 3.9, "swirl": 2.9, "turbulence": 0.42,
				"ease": S.EASE_LINEAR,
			}),
			# Ethereal updraft gale column lifting the circling hawks
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 3.05, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [1.42, 1.0, 1.42],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.8, "style": S.BEAM_TORNADO, "speed": 3.6,
				"swirl": 3.8, "turbulence": 0.45, "ease": S.EASE_LINEAR,
			}),
			# Sweeping twin calligraphic wingtip vortex ribbons
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 37,
				"pos0": [0.0, 2.10, 0.0], "pos1": [0.0, 2.14, 0.0],
				"scale0": [1.92, 0.38, 1.92], "scale1": [2.04, 0.42, 2.04],
				"rot0": [0.20, 0.0, 0.18], "rot1": [0.20, 6.283, 0.18],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "stretch": 0.62, "turbulence": 0.34, "ease": S.EASE_LINEAR,
			}),
			# Crisp aerodynamic wind-shear streaks peeling off the wingtips
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 53,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.18, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.44,
				"hdr": 4.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.68, "speed": 4.0, "gravity": 0.0, "drag": 0.55,
				"swirl": 3.4, "stretch": 2.9, "life_min": 0.30, "life_max": 0.72,
			}),
			# Pale spirit-ash starlight glints flickering along the wingspan
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 67,
				"pos0": [0.0, 2.14, 0.0], "pos1": [0.0, 2.28, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.62, "speed": 2.8, "gravity": 0.25, "drag": 0.65,
				"swirl": 3.0, "turbulence": 0.40, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.78,
			}),
			# Shedding luminous Spirit-Ash feathers drifting gently downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 83,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 2.10, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 2.6, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.74, "speed": 2.2, "gravity": -0.45, "drag": 0.85,
				"swirl": 2.6, "turbulence": 0.72, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Translucent Stormveil mist eddies curling beneath the wings
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.48, 0.48, 0.48], "scale1": [1.18, 1.18, 1.18],
				"color": "#2A3E48", "alpha_in": 0.16, "alpha_out": 0.54,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.35, "speed": 1.6, "gravity": 0.55, "drag": 0.95,
				"swirl": 2.8, "turbulence": 0.52, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.95,
			}),
			# Circular downdraft wind-pressure ring on the stone arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.55, 1.0, 1.55], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 2.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			# Pale Spirit-Ash aerial light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.12, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "light_range": 8.5, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
