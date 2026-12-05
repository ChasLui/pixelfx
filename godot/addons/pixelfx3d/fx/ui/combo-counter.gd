extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/combo-counter",
	"category": "ui",
	"theme": "Ash of War Parry & Combo Surge",
	"duration": 1.45,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.24,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			# Crisp shockwave floor ring snapping outward under the combo strike
			S.decal({
				"t0": 0.0, "t1": 0.65, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [3.2, 1.0, 3.2],
				"c0": 3, "c1": 2, "hdr": 3.8, "style": S.DECAL_RING,
				"alpha_in": 0.04, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Immediate blinding parry-cross anamorphic lens flare
			S.burst({
				"t0": 0.0, "t1": 0.42, "count": 4, "seed_off": 23,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [2.6, 0.52, 1.0], "scale1": [3.6, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.03, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Expanding translucent golden kinetic surge shell
			S.shell({
				"t0": 0.0, "t1": 0.46, "count": 1, "seed_off": 37,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [1.85, 1.72, 1.85],
				"c0": 3, "c1": 2, "hdr": 2.6, "turbulence": 0.34,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Twin sweeping calligraphic combo-flourish ribbons climbing upward
			S.ribbon({
				"t0": 0.02, "t1": 0.72, "count": 2, "seed_off": 53,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.68, 0.22, 0.68], "scale1": [2.05, 0.14, 2.05],
				"rot0": [0.26, 0.0, 0.16], "rot1": [0.26, 5.4, 0.16],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.36, "stretch": 0.64,
				"alpha_in": 0.04, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Counter-spinning high-tempo slash-echo ribbon
			S.ribbon({
				"t0": 0.06, "t1": 0.68, "count": 1, "seed_off": 67,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.95, 0.0],
				"scale0": [0.55, 0.16, 0.55], "scale1": [2.25, 0.10, 2.25],
				"rot0": [-0.30, 0.0, -0.22], "rot1": [-0.30, -4.8, -0.22],
				"c0": 2, "c1": 3, "hdr": 5.0, "stretch": 0.62,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Snapping golden lightning arc underscoring the combo rank escalation
			S.bolts({
				"t0": 0.02, "t1": 0.44, "count": 8, "seed_off": 83,
				"pos0": [-0.95, 1.35, 0.0], "pos1": [0.95, 1.85, 0.0],
				"scale0": [0.065, 1.0, 0.065], "scale1": [0.018, 1.0, 0.018],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.35, "speed": 24.0,
				"turbulence": 0.68, "alpha_in": 0.04, "alpha_out": 0.58,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Razor-sharp golden steel sparks erupting off the parry-combo surge
			S.burst({
				"t0": 0.02, "t1": 0.78, "count": 34, "seed_off": 113,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.42, "speed": 6.8,
				"gravity": -3.8, "drag": 1.6, "stretch": 3.4,
				"life_min": 0.32, "life_max": 0.85,
			}),
			# Rising golden rank runes floating briefly above the flourish
			S.burst({
				"t0": 0.06, "t1": 0.96, "count": 16, "seed_off": 149,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_RING, "spread": 0.95, "speed": 2.4,
				"gravity": 1.4, "drag": 1.4, "swirl": 2.0, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Punchy golden parry flash light
			S.light({
				"t0": 0.0, "t1": 0.72, "seed_off": 197,
				"pos0": [0.0, 1.58, 0.0], "pos1": [0.0, 1.72, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "light_range": 9.8,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
