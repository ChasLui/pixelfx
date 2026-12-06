extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/haste",
	"category": "status",
	"theme": "Bloodhound Golden Vow Windstep",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0D2430", "#2A9EB8", "#A6F2FF", "#FFF6C4"],
		"layers": [
			# Swept floor gale pressure ring rippling beneath sprinting boots
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [-0.35, 0.025, 0.0], "pos1": [-0.35, 0.025, 0.0],
				"scale0": [2.8, 1.0, 1.8], "scale1": [3.3, 1.0, 2.1],
				"c0": 1, "c1": 2, "hdr": 3.0, "style": S.DECAL_RING,
				"alpha_in": 0.04, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Twin razor-clean aerodynamic wind-ribbons whipping around the runner
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 23,
				"pos0": [0.15, 0.98, 0.0], "pos1": [-0.55, 1.12, 0.0],
				"scale0": [1.05, 0.16, 1.05], "scale1": [1.28, 0.12, 1.28],
				"rot0": [0.22, 0.0, 0.12], "rot1": [0.22, 6.2832, 0.12],
				"c0": 2, "c1": 3, "hdr": 4.8, "spread": 0.45, "stretch": 0.65,
				"turbulence": 0.18, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Secondary golden-vow speed crest ribbon slicing past the shoulders
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [0.22, 1.38, 0.0], "pos1": [-0.65, 1.38, 0.0],
				"scale0": [0.88, 0.12, 0.88], "scale1": [1.18, 0.09, 1.18],
				"rot0": [-0.18, 0.0, 0.0], "rot1": [-0.18, -6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "stretch": 0.68, "turbulence": 0.14,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Horizontal slipstream wind-cone trailing behind the caster
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [0.42, 1.08, 0.0], "pos1": [-2.55, 1.08, 0.0],
				"scale0": [0.44, 1.0, 0.44], "scale1": [0.16, 1.0, 0.16],
				"c0": 2, "c1": 3, "hdr": 2.8, "style": S.BEAM_TORNADO,
				"speed": 9.5, "swirl": 4.2, "turbulence": 0.25,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# High-velocity horizontal speed-line streaks flying backward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 71,
				"pos0": [0.65, 1.05, 0.0], "pos1": [-2.85, 1.05, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.52, "speed": 7.8,
				"gravity": 0.0, "drag": 0.5, "turbulence": 0.18, "stretch": 3.8,
				"life_min": 0.24, "life_max": 0.58,
			}),
			# Golden Vow haste runes whipping swiftly in helical wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.2, 0.35, 0.0], "pos1": [-1.4, 1.95, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.85, "speed": 2.6,
				"gravity": 0.5, "drag": 0.6, "swirl": 3.2, "turbulence": 0.2,
				"stretch": 1.0, "life_min": 0.32, "life_max": 0.72,
			}),
			# Wispy low-ground dust kicked up by Bloodhound step footfalls
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.1, 0.16, 0.0], "pos1": [-2.1, 0.55, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.88, 0.88, 0.88],
				"color": "#587D8C", "alpha_in": 0.10, "alpha_out": 0.58,
				"hdr": 0.46, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.35, "speed": 3.6, "gravity": 0.35, "drag": 1.4,
				"turbulence": 0.32, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.75,
			}),
			# Crisp wind-cyan & gold haste aura light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.15, 0.0], "pos1": [-0.25, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 7.6,
				"turbulence": 0.16, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
