extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/warp-in",
	"category": "scifi",
	"theme": "Carian Astral Arrival Pillar",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.68,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["scifi_gold"],
		"layers": [
			# Phase 1: Hairline celestial guide beam locking onto landing coordinates
			S.beam({
				"t0": 0.0, "t1": 0.22, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 7.6, 0.0],
				"scale0": [0.05, 1.0, 0.05], "scale1": [0.16, 1.0, 0.16],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.BEAM_LASER,
				"speed": 14.0, "swirl": 1.0, "turbulence": 0.06,
				"alpha_in": 0.08, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 1b: Imploding astral sparks drawing inward to the arrival axis
			S.burst({
				"t0": 0.0, "t1": 0.26, "count": 20, "seed_off": 19,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_IMPLODE, "spread": 2.6, "speed": 4.8,
				"swirl": 3.2, "stretch": 2.8, "life_min": 0.55, "life_max": 0.95,
			}),
			# Phase 2: Monumental astral warp arrival pillar slamming down from zenith
			S.beam({
				"t0": 0.14, "t1": 0.86, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 8.2, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.8, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [0.38, 1.0, 0.38],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.BEAM_PILLAR,
				"speed": 6.5, "swirl": 2.6, "turbulence": 0.18,
				"alpha_in": 0.06, "alpha_out": 0.42, "ease": S.EASE_OUT_QUAD,
			}),
			# Crisp inner Carian white-gold extraction axis beam at arrival snap
			S.beam({
				"t0": 0.48, "t1": 0.80, "count": 1, "seed_off": 35,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 8.2, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.BEAM_LASER,
				"speed": 14.0, "turbulence": 0.08,
				"alpha_in": 0.06, "alpha_out": 0.48, "ease": S.EASE_OUT_QUAD,
			}),
			# Arrival hex-rune matrix etching across the arena stone
			S.decal({
				"t0": 0.14, "t1": 0.94, "count": 1, "seed_off": 43,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [4.1, 1.0, 4.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": S.DECAL_HEX,
				"alpha_in": 0.06, "alpha_out": 0.48, "ease": S.EASE_OUT_CUBIC,
			}),
			# Shockwave ring expanding cleanly on final materialization snap
			S.decal({
				"t0": 0.56, "t1": 0.96, "count": 1, "seed_off": 53,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [4.8, 1.0, 4.8],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.DECAL_RING,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Descending tomographic materialization ribbons weaving hero top-to-bottom
			S.ribbon({
				"t0": 0.18, "t1": 0.70, "count": 2, "seed_off": 71,
				"pos0": [0.0, 2.45, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [1.18, 0.18, 1.18], "scale1": [1.32, 0.15, 1.32],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.45, "stretch": 0.58,
				"turbulence": 0.14, "alpha_in": 0.08, "alpha_out": 0.35,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Hex-grid materialization cocoon glowing around hero body
			S.shell({
				"t0": 0.22, "t1": 0.68, "count": 1, "seed_off": 89,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.82, 1.42, 0.82], "scale1": [0.58, 1.12, 0.58],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": 1, "turbulence": 0.35,
				"alpha_in": 0.10, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 3 Hero Snap: Anamorphic white-gold arrival lens flare
			S.burst({
				"t0": 0.58, "t1": 0.84, "count": 4, "seed_off": 103,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [2.6, 0.56, 1.0], "scale1": [3.5, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.15,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# High-voltage beam-pinch lightning snapping vertically
			S.bolts({
				"t0": 0.58, "t1": 0.88, "count": 10, "seed_off": 127,
				"pos0": [0.0, 4.6, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [0.085, 1.0, 0.085], "scale1": [0.022, 1.0, 0.022],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.48, "speed": 24.0,
				"turbulence": 0.72, "alpha_in": 0.06, "alpha_out": 0.58,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Radial starlight streak burst erupting on snap
			S.burst({
				"t0": 0.58, "t1": 1.0, "count": 36, "seed_off": 157,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFE066", "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.72, "speed": 5.4,
				"gravity": -2.4, "drag": 1.9, "stretch": 3.2,
				"life_min": 0.38, "life_max": 0.92,
			}),
			# Orbiting Carian astral runes lingering in the beam wake
			S.stream({
				"t0": 0.22, "t1": 0.96, "count": 22, "seed_off": 173,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 3.2, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.15, "speed": 1.2,
				"gravity": 0.95, "drag": 0.7, "swirl": 2.2, "turbulence": 0.22,
				"stretch": 1.0, "life_min": 0.42, "life_max": 0.88,
			}),
			# Low-floor ozone condensation vapour rolling radially outward
			S.burst({
				"t0": 0.56, "t1": 1.0, "count": 18, "seed_off": 191,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [1.22, 1.22, 1.22],
				"color": "#1E384D", "alpha_in": 0.08, "alpha_out": 0.60,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 0.85, "speed": 2.8, "gravity": 0.35, "drag": 2.2,
				"turbulence": 0.35, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Radiant arrival beam dynamic light
			S.light({
				"t0": 0.12, "t1": 0.92, "seed_off": 211,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "light_range": 12.0,
				"alpha_in": 0.06, "alpha_out": 0.58, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
