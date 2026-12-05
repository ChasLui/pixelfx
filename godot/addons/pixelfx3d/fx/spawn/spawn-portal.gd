extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/spawn-portal",
	"category": "spawn",
	"theme": "Tarnished Abyssal Summon Gate",
	"duration": 3.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.44,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			# Phase 1: Abyssal event-horizon aperture tearing open on the arena floor
			S.decal({
				"t0": 0.0, "t1": 0.95, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.40, 1.0, 0.40], "scale1": [4.2, 1.0, 4.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.2, "style": S.DECAL_ABYSS,
				"alpha_in": 0.10, "alpha_out": 0.46, "ease": S.EASE_OUT_CUBIC,
			}),
			# Counter-rotating golden-violet summon rune seal inside the gate
			S.decal({
				"t0": 0.06, "t1": 0.92, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [3.0, 1.0, 3.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.6, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.DECAL_RUNE,
				"alpha_in": 0.10, "alpha_out": 0.48, "ease": S.EASE_OUT_CUBIC,
			}),
			# Swirling calligraphic event-horizon ribbons with dark-void inner edges
			S.ribbon({
				"t0": 0.08, "t1": 0.90, "count": 3, "seed_off": 29,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.60, 0.24, 0.60], "scale1": [2.05, 0.30, 2.05],
				"rot0": [0.12, 0.0, 0.0], "rot1": [0.12, 6.2832, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.0, "spread": 0.35, "stretch": 0.65,
				"dark_core": 0.85, "alpha_in": 0.10, "alpha_out": 0.45,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2 Hero Emergence: Rising gravity tornado funnel pulling summon forth
			S.beam({
				"t0": 0.16, "t1": 0.88, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 3.65, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.8, 0.0],
				"scale0": [1.22, 1.0, 1.22], "scale1": [0.46, 1.0, 0.46],
				"c0": 1, "c1": 2, "hdr": 3.8, "style": S.BEAM_TORNADO,
				"speed": 4.8, "swirl": 3.2, "turbulence": 0.36,
				"alpha_in": 0.12, "alpha_out": 0.48, "ease": S.EASE_OUT_QUAD,
			}),
			# Emergence shock dome pulsing right at hit_time
			S.shell({
				"t0": 0.34, "t1": 0.64, "count": 1, "seed_off": 67,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [2.45, 2.25, 2.45],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.45,
				"alpha_in": 0.06, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic portal arrival flare star
			S.burst({
				"t0": 0.34, "t1": 0.62, "count": 4, "seed_off": 83,
				"pos0": [0.0, 1.18, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [2.4, 0.52, 1.0], "scale1": [3.4, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.05, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Crackling void-lightning snapping up from the rift rim
			S.bolts({
				"t0": 0.24, "t1": 0.80, "count": 9, "seed_off": 101,
				"pos0": [0.0, 0.10, 0.0], "pos1": [0.0, 3.25, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.72, "speed": 20.0,
				"turbulence": 0.72, "alpha_in": 0.08, "alpha_out": 0.45,
				"ease": S.EASE_PULSE,
			}),
			# Spiraling summon runes ascending out of the gate
			S.stream({
				"t0": 0.16, "t1": 0.92, "count": 28, "seed_off": 127,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 3.7, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.32, "speed": 1.8,
				"gravity": 1.45, "drag": 0.65, "swirl": 2.8, "turbulence": 0.28,
				"stretch": 1.0, "life_min": 0.42, "life_max": 0.88,
			}),
			# Sharp golden-violet arrival sparks bursting from emergence
			S.burst({
				"t0": 0.35, "t1": 0.84, "count": 28, "seed_off": 157,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFE090", "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 5.6,
				"gravity": -2.6, "drag": 1.7, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Dark abyssal miasma smoke billowing up from the rift floor
			S.stream({
				"t0": 0.14, "t1": 0.96, "count": 26, "seed_off": 173,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 1.95, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [1.38, 1.38, 1.38],
				"color": "#1E0F36", "alpha_in": 0.12, "alpha_out": 0.58,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.35, "speed": 1.8, "gravity": 1.1, "drag": 1.4,
				"swirl": 1.6, "turbulence": 0.48, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Deep violet-gold summon rift light
			S.light({
				"t0": 0.08, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.4, "light_range": 11.5,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
