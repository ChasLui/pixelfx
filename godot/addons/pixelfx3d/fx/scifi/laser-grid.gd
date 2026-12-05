extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/laser-grid",
	"category": "scifi",
	"theme": "Carian Sanctum Crystalline Laser Lattice",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["ancient_lightning"],
		"layers": [
			# Floor warded hex-lattice perimeter grid
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [4.3, 1.0, 2.3], "scale1": [4.3, 1.0, 2.3],
				"c0": 1, "c1": 2, "hdr": 3.2, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Left obsidian-crimson rune emitter obelisk
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [-1.92, 0.98, 0.0], "pos1": [-1.92, 0.98, 0.0],
				"scale0": [0.19, 1.92, 0.19], "scale1": [0.19, 1.92, 0.19],
				"c0": 2, "c1": 1, "hdr": 2.6, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
			# Right obsidian-crimson rune emitter obelisk
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [1.92, 0.98, 0.0], "pos1": [1.92, 0.98, 0.0],
				"scale0": [0.19, 1.92, 0.19], "scale1": [0.19, 1.92, 0.19],
				"c0": 2, "c1": 1, "hdr": 2.6, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
			# Lower horizontal crimson-gold cutting laser rail
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [-1.88, 0.48, 0.0], "pos1": [1.88, 0.48, 0.0],
				"scale0": [0.048, 1.0, 0.048], "scale1": [0.064, 1.0, 0.064],
				"c0": 2, "c1": 3, "hdr": 6.2, "style": S.BEAM_LASER,
				"speed": 12.0, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Upper diagonal cross-laser rail (high-left to mid-right)
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [-1.88, 1.68, 0.0], "pos1": [1.88, 1.02, 0.0],
				"scale0": [0.048, 1.0, 0.048], "scale1": [0.064, 1.0, 0.064],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.BEAM_LASER,
				"speed": 12.0, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Counter-diagonal cross-laser rail (mid-left to high-right)
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 83,
				"pos0": [-1.88, 1.02, 0.0], "pos1": [1.88, 1.68, 0.0],
				"scale0": [0.048, 1.0, 0.048], "scale1": [0.064, 1.0, 0.064],
				"c0": 2, "c1": 3, "hdr": 6.2, "style": S.BEAM_LASER,
				"speed": 12.0, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# High-voltage crimson arc snapping intermittently across the lattice center
			S.bolts({
				"t0": 0.24, "t1": 0.72, "count": 10, "seed_off": 101,
				"pos0": [-1.85, 1.35, 0.0], "pos1": [1.85, 1.35, 0.0],
				"scale0": [0.045, 1.0, 0.045], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.28, "speed": 24.0,
				"turbulence": 0.65, "alpha_in": 0.08, "alpha_out": 0.45,
				"ease": S.EASE_PULSE,
			}),
			# Anamorphic beam intersection flare at the X-crossing focal point
			S.burst({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 113,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [1.35, 0.28, 1.0], "scale1": [1.75, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.08,
				"stretch": 1.0, "alpha_in": 0.08, "alpha_out": 0.12,
				"life_min": 0.7, "life_max": 1.0,
			}),
			# Sizzling crimson-gold ion sparks spitting from the laser nodes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 137,
				"pos0": [-1.85, 1.08, 0.0], "pos1": [1.85, 1.08, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.45, "speed": 3.4,
				"gravity": -4.8, "drag": 1.6, "turbulence": 0.4, "stretch": 2.8,
				"life_min": 0.25, "life_max": 0.65,
			}),
			# Subtle ionized dust motes suspended in the laser plane
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 163,
				"pos0": [-1.8, 0.45, 0.0], "pos1": [1.8, 1.68, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 1, "hdr": 3.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_LINE, "spread": 0.4, "speed": 0.55,
				"gravity": 0.28, "drag": 0.8, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Crimson sanctum hazard light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "light_range": 8.8,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
