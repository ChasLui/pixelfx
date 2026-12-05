extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/laser-grid",
	"category": "scifi",
	"theme": "sanctum_laser_trap",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["ancient_lightning"],
		"layers": [
			# Floor security hex hazard perimeter grid
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [4.2, 1.0, 2.2], "scale1": [4.2, 1.0, 2.2],
				"c0": 1, "c1": 2, "hdr": 2.8, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Left obsidian security emitter pylon
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [-1.85, 0.95, 0.0], "pos1": [-1.85, 0.95, 0.0],
				"scale0": [0.18, 1.85, 0.18], "scale1": [0.18, 1.85, 0.18],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Right obsidian security emitter pylon
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [1.85, 0.95, 0.0], "pos1": [1.85, 0.95, 0.0],
				"scale0": [0.18, 1.85, 0.18], "scale1": [0.18, 1.85, 0.18],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Upper scissoring crimson security laser beam sweeping diagonally
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-1.78, 1.72, 0.0], "pos1": [1.78, 0.48, 0.0],
				"scale0": [0.065, 1.0, 0.065], "scale1": [0.055, 1.0, 0.055],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.BEAM_LASER,
				"speed": 9.0, "swirl": 1.2, "turbulence": 0.06,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Opposing diagonal scissoring crimson laser beam
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 97,
				"pos0": [-1.78, 0.48, 0.0], "pos1": [1.78, 1.72, 0.0],
				"scale0": [0.065, 1.0, 0.065], "scale1": [0.055, 1.0, 0.055],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.BEAM_LASER,
				"speed": 9.0, "swirl": -1.2, "turbulence": 0.06,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Low horizontal floor-sweeping laser beam scorching the stone
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 131,
				"pos0": [-1.78, 0.18, 0.0], "pos1": [1.78, 0.18, 0.0],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.07, 1.0, 0.07],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_LASER,
				"speed": 12.0, "swirl": 0.5, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Scorching floor sparks popping where the low laser cuts dust
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 163,
				"pos0": [-1.65, 0.16, 0.0], "pos1": [1.65, 0.16, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.18, "speed": 2.8,
				"gravity": -5.5, "drag": 1.5, "stretch": 3.0,
				"life_min": 0.2, "life_max": 0.55,
			}),
			# Faint suspended crimson-lit haze revealing laser intersections
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 197,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-1.4, 0.95, 0.0], "pos1": [1.4, 1.05, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.75, 0.75, 0.75],
				"color": "#3B141A", "c1": 0, "hdr": 0.45,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.45, "speed": 0.6, "gravity": 0.25, "drag": 1.8,
				"turbulence": 0.3, "life_min": 0.5, "life_max": 0.95,
			}),
			# Crimson security hazard glow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 229,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.4, "light_range": 7.5,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
