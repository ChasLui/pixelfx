extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/warp-out",
	"category": "scifi",
	"theme": "Primeval Glintstone Extraction Pillar",
	"duration": 2.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.22,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Phase 1: Floor hex-rune extraction lock contracting inward
			S.decal({
				"t0": 0.0, "t1": 0.86, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.5, 1.0, 3.5], "scale1": [0.45, 1.0, 0.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 1, "c1": 3, "hdr": 4.2, "style": S.DECAL_HEX,
				"alpha_in": 0.08, "alpha_out": 0.42, "ease": S.EASE_IN_QUAD,
			}),
			# Dematerializing hex cocoon tightening around the departing figure
			S.shell({
				"t0": 0.06, "t1": 0.64, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [1.05, 1.48, 1.05], "scale1": [0.16, 2.25, 0.16],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": 1, "turbulence": 0.42,
				"alpha_in": 0.10, "alpha_out": 0.35, "ease": S.EASE_IN_QUAD,
			}),
			# Ascending calligraphic scan rings sweeping feet-to-zenith
			S.ribbon({
				"t0": 0.08, "t1": 0.66, "count": 2, "seed_off": 47,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 3.4, 0.0],
				"scale0": [1.28, 0.18, 1.28], "scale1": [0.42, 0.14, 0.42],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.4, "spread": 0.45, "stretch": 0.58,
				"turbulence": 0.16, "alpha_in": 0.08, "alpha_out": 0.35,
				"ease": S.EASE_IN_QUAD,
			}),
			# Phase 2 Hero Extraction: Skyward beam igniting to yank hero into astral sea
			S.beam({
				"t0": 0.34, "t1": 0.88, "count": 1, "seed_off": 67,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.2, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -4.4, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [1.18, 1.0, 1.18],
				"c0": 2, "c1": 3, "hdr": 5.2, "style": S.BEAM_PILLAR,
				"speed": 8.0, "swirl": -3.0, "turbulence": 0.18,
				"alpha_in": 0.08, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Razor-thin white-hot core extraction laser
			S.beam({
				"t0": 0.42, "t1": 0.82, "count": 1, "seed_off": 83,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 8.2, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 3, "hdr": 6.8, "style": S.BEAM_LASER,
				"speed": 14.0, "turbulence": 0.08,
				"alpha_in": 0.05, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Anamorphic departure collapse flare at hit_time
			S.burst({
				"t0": 0.42, "t1": 0.72, "count": 4, "seed_off": 101,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [2.4, 0.52, 1.0], "scale1": [3.2, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.18,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.55,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Spiraling glintstone rune stream sucked skyward
			S.stream({
				"t0": 0.10, "t1": 0.92, "count": 28, "seed_off": 127,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 5.2, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.05, "speed": 2.4,
				"gravity": 2.6, "drag": 0.4, "swirl": 3.4, "turbulence": 0.22,
				"stretch": 1.0, "life_min": 0.42, "life_max": 0.88,
			}),
			# Soaring skyward starlight streak trails on extraction flash
			S.burst({
				"t0": 0.44, "t1": 0.98, "count": 32, "seed_off": 157,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 4.4, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.55, "speed": 5.6,
				"gravity": 4.2, "drag": 0.8, "stretch": 3.4,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Snapping departure discharge lightning along the beam
			S.bolts({
				"t0": 0.44, "t1": 0.80, "count": 9, "seed_off": 173,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 5.2, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.42, "speed": 22.0,
				"turbulence": 0.7, "alpha_in": 0.06, "alpha_out": 0.55,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Lingering chilled astral ozone vapour curling up in the empty space
			S.burst({
				"t0": 0.48, "t1": 1.0, "count": 16, "seed_off": 191,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.4, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.18, 1.18, 1.18],
				"color": "#14274A", "alpha_in": 0.08, "alpha_out": 0.58,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.65, "speed": 1.4, "gravity": 1.1, "drag": 1.6,
				"turbulence": 0.38, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Brilliant azure extraction light
			S.light({
				"t0": 0.10, "t1": 0.88, "seed_off": 211,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 3.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.4, "light_range": 11.5,
				"alpha_in": 0.12, "alpha_out": 0.58, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
