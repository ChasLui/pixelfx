extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/hologram",
	"category": "scifi",
	"theme": "nokron_holo_projector",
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
			# Floor hex-lens projector emitter plate
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.6, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Upward translucent holographic light cone
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [1.18, 1.0, 1.18],
				"c0": 1, "c1": 2, "hdr": 2.4, "style": S.BEAM_PILLAR,
				"speed": 2.2, "swirl": 0.8, "turbulence": 0.14,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Slowly rotating central faceted astral relic wireframe model
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.42, 0.0],
				"scale0": [0.48, 0.86, 0.48], "scale1": [0.48, 0.86, 0.48],
				"rot0": [0.22, 0.0, 0.0], "rot1": [0.22, 6.2832, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": S.SOLID_CRYSTAL,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Translucent holographic field aura shell with subtle scanline ripple
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.42, 0.0],
				"scale0": [0.85, 1.05, 0.85], "scale1": [0.88, 1.08, 0.88],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.6, "turbulence": 0.32,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Circling orbital data ring around the hologram model
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 97,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.42, 0.0],
				"scale0": [1.18, 0.16, 1.18], "scale1": [1.18, 0.16, 1.18],
				"rot0": [0.25, 0.0, 0.0], "rot1": [0.25, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "stretch": 0.5, "turbulence": 0.15,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Brief magenta chromatic tear jittering across the hologram
			S.ribbon({
				"t0": 0.62, "t1": 0.76, "count": 1, "seed_off": 131,
				"pos0": [0.12, 1.25, 0.0], "pos1": [-0.12, 1.55, 0.0],
				"scale0": [0.95, 0.12, 0.95], "scale1": [1.15, 0.08, 1.15],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.0, 0.0],
				"color": "#FF4FD8", "c1": 3, "hdr": 4.6, "stretch": 0.4,
				"turbulence": 0.75, "alpha_in": 0.08, "alpha_out": 0.3,
				"ease": S.EASE_PULSE,
			}),
			# Rising scanline rune data motes floating inside projection cone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 163,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.75, "speed": 1.4,
				"gravity": 1.1, "drag": 0.6, "swirl": 1.4,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Cool cerulean projector glow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "light_range": 6.5,
				"turbulence": 0.25, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
