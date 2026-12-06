extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/force-field",
	"category": "scifi",
	"theme": "astral_hex_barrier",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": 1.02,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["scifi_gold"],
		"layers": [
			# Hex-plate perimeter anchor glowing on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [3.3, 1.0, 3.3], "scale1": [3.3, 1.0, 3.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.7854, 0.0],
				"c0": 1, "c1": 2, "hdr": 4.2, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Primary iridescent Fresnel contact-lit hex shield dome enveloping hero
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [1.55, 1.72, 1.55], "scale1": [1.60, 1.76, 1.60],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 1, "c1": 2, "hdr": 2.1, "style": 1, "turbulence": 0.22,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Impact ripple hex shell flashing when projectile strikes the +X shield face
			S.shell({
				"t0": 0.34, "t1": 0.68, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [1.58, 1.74, 1.58], "scale1": [1.68, 1.84, 1.68],
				"c0": 2, "c1": 3, "hdr": 2.8, "style": 1, "turbulence": 0.65,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic deflection flare on the +X barrier strike point
			S.burst({
				"t0": 0.34, "t1": 0.62, "count": 4, "seed_off": 59,
				"pos0": [1.55, 1.22, 0.0], "pos1": [1.58, 1.22, 0.0],
				"scale0": [1.85, 0.55, 1.0], "scale1": [2.5, 0.16, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.12,
				"alpha_in": 0.05, "alpha_out": 0.58, "life_min": 0.65, "life_max": 1.0,
			}),
			# Impact stress cracks of light racing across the +X barrier skin
			S.bolts({
				"t0": 0.35, "t1": 0.62, "count": 9, "seed_off": 71,
				"pos0": [1.52, 1.22, 0.0], "pos1": [0.85, 1.95, 0.72],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.38, "speed": 20.0,
				"turbulence": 0.65, "alpha_in": 0.06, "alpha_out": 0.6,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Glancing golden sparks ricocheting off the shield surface
			S.burst({
				"t0": 0.36, "t1": 0.78, "count": 24, "seed_off": 97,
				"pos0": [1.55, 1.22, 0.0], "pos1": [2.2, 1.45, 0.3],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFE066", "c1": 2, "hdr": 5.6,
				"style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CONE,
				"spread": 0.85, "speed": 5.8, "gravity": -5.5, "drag": 1.6,
				"stretch": 3.4, "life_min": 0.3, "life_max": 0.85,
			}),
			# Orbiting protective hex-rune glyphs gliding over the barrier
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 131,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "hdr": 3.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.56, "speed": 1.2,
				"swirl": 2.2, "turbulence": 0.18, "life_min": 0.45, "life_max": 0.9,
			}),
			# Cool cyan-astral ambient barrier light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.6, "light_range": 6.8,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
