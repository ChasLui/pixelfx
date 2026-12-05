extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/tornado",
	"category": "nature",
	"theme": "Farum Azula Roaring Tempest Funnel",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#161522", "#4E4A63", "#A4A0BA", "#EAE8F5"],
		"layers": [
			# Scouring wind-ring floor footprint
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.8, 1.0, 2.8], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.2, "style": S.DECAL_RING, "ease": S.EASE_LINEAR,
			}),
			# Snaking towering tempest tornado funnel column
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.42, 5.2, 0.18],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.85, 1.0, 1.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.4, "style": S.BEAM_TORNADO, "speed": 5.5,
				"swirl": 6.0, "turbulence": 0.48, "ease": S.EASE_LINEAR,
			}),
			# Flared churning storm-anvil collar crowning the top of the funnel
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.4, 4.95, 0.16], "pos1": [0.45, 5.1, 0.2],
				"scale0": [2.1, 0.85, 2.1], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.2, "turbulence": 0.55, "ease": S.EASE_PULSE,
			}),
			# Flickering storm lightning crackling inside the upper funnel throat
			S.bolts({
				"t0": 0.1, "t1": 0.85, "count": 7, "seed_off": 47,
				"pos0": [0.42, 5.0, 0.18], "pos1": [0.15, 2.4, 0.05],
				"scale0": [0.1, 1.0, 0.1], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "color": "#C4DCFF",
				"alpha_in": 0.05, "alpha_out": 0.35,
				"hdr": 5.2, "spread": 0.85, "speed": 14.0,
				"turbulence": 0.72, "ease": S.EASE_PULSE,
			}),
			# Sweeping gale wind bands whipping around the funnel shaft
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 73,
				"pos0": [0.0, 0.8, 0.0], "pos1": [0.35, 4.3, 0.15],
				"scale0": [0.9, 0.55, 0.9], "scale1": [2.35, 0.75, 2.35],
				"rot0": [0.12, 0.0, -0.1], "rot1": [0.12, 6.2832, -0.1],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.14,
				"hdr": 2.8, "arc_span": 0.95, "stretch": 0.55,
				"turbulence": 0.32, "ease": S.EASE_LINEAR,
			}),
			# Boiling brown-grey earth dust collar churning violently at its foot
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 109,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.15, 1.45, 0.05],
				"scale0": [0.6, 0.6, 0.6], "scale1": [1.65, 1.65, 1.65],
				"c0": 1, "c1": 0, "color": "#8E7A62",
				"alpha_in": 0.2, "alpha_out": 0.45,
				"hdr": 0.52, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.15, "speed": 2.2,
				"gravity": 0.75, "drag": 0.7, "swirl": 5.2, "turbulence": 0.6,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Whirling curled autumn leaves & torn debris orbiting up the vortex
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 149,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.38, 4.6, 0.15],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.10, 0.10, 0.10],
				"c0": 3, "c1": 2, "color": "#E6A246",
				"alpha_in": 0.1, "alpha_out": 0.3,
				"hdr": 2.4, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 1.55, "speed": 3.0,
				"gravity": 1.4, "drag": 0.3, "swirl": 6.2, "turbulence": 0.5,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Flying stone & timber debris shards caught in the cyclone
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 181,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.32, 3.8, 0.12],
				"scale0": [0.14, 0.22, 0.14], "scale1": [0.09, 0.16, 0.09],
				"rot0": [0.2, 0.0, 0.3], "rot1": [3.5, 6.2832, 2.8],
				"c0": 0, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.12,
				"hdr": 0.9, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.45, "speed": 2.2,
				"swirl": 5.8, "gravity": 0.6, "drag": 0.2,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Stormy twilight illumination pulsing with upper lightning
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.2, 2.6, 0.1], "pos1": [0.2, 2.6, 0.1],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.2, "turbulence": 0.38, "light_range": 9.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
