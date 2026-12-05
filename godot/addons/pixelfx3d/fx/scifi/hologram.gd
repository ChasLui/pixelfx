extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/hologram",
	"category": "scifi",
	"theme": "Nokron Primeval Glintstone Orrery",
	"duration": 4.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Floor hex projector dais
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.4, 1.0, 2.4], "scale1": [2.5, 1.0, 2.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.8, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Inner Carian astrolabe sigil glowing at emitter focus
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.45, 1.0, 1.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Upward volumetric glintstone projection beam rising cleanly from floor
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 2.85, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"scale0": [0.52, 1.0, 0.52], "scale1": [1.22, 1.0, 1.22],
				"c0": 1, "c1": 2, "hdr": 2.3, "style": S.BEAM_PILLAR,
				"speed": 2.2, "swirl": 1.2, "turbulence": 0.16,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Suspended faceted glintstone artifact projected at center
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.54, 0.0],
				"scale0": [0.46, 0.88, 0.46], "scale1": [0.48, 0.90, 0.48],
				"rot0": [0.18, 0.0, 0.12], "rot1": [0.18, 6.2832, 0.12],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": S.SOLID_CRYSTAL,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Translucent hex-mesh holographic envelope
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.88, 1.08, 0.88], "scale1": [0.94, 1.14, 0.94],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.4, "style": 1, "turbulence": 0.28,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Dual tilted astrolabe orbital data rings
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 97,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.22, 0.15, 1.22], "scale1": [1.22, 0.15, 1.22],
				"rot0": [0.48, 0.0, 0.28], "rot1": [0.48, 6.2832, 0.28],
				"c0": 3, "c1": 2, "hdr": 4.4, "spread": 0.35, "stretch": 0.52,
				"turbulence": 0.14, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Periodic holographic scan-jitter pulse
			S.ribbon({
				"t0": 0.60, "t1": 0.76, "count": 1, "seed_off": 113,
				"pos0": [0.10, 1.15, 0.0], "pos1": [-0.10, 1.78, 0.0],
				"scale0": [1.02, 0.12, 1.02], "scale1": [1.14, 0.08, 1.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "stretch": 0.45, "turbulence": 0.75,
				"alpha_in": 0.1, "alpha_out": 0.4, "ease": S.EASE_OUT_QUAD,
			}),
			# Ascending holographic rune-glyphs floating inside the cone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 131,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.92, "speed": 0.9,
				"gravity": 0.85, "drag": 0.5, "swirl": 1.6, "turbulence": 0.18,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Fine glintstone stardust drifting around the projection
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 157,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.15, "speed": 0.65,
				"gravity": 0.45, "drag": 0.7, "swirl": 1.1, "turbulence": 0.25,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.88,
			}),
			# Cool azure projector light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "light_range": 7.4,
				"turbulence": 0.14, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
