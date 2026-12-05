extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/scanner",
	"category": "scifi",
	"theme": "astral_target_scan",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#051C10", "#147A3C", "#42E87A", "#DCFFE4"],
		"layers": [
			# Tactical hex-grid telemetry ring projected beneath target
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.6, 1.0, 2.6], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.0944, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.DECAL_HEX,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Horizontal scanline ring sweeping downward from head to toe
			S.ribbon({
				"t0": 0.08, "t1": 0.56, "count": 2, "seed_off": 29,
				"pos0": [0.0, 2.1, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [1.05, 0.12, 1.05], "scale1": [1.05, 0.12, 1.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "stretch": 0.6, "turbulence": 0.08,
				"alpha_in": 0.1, "alpha_out": 0.2, "ease": S.EASE_IN_OUT,
			}),
			# Return scan sweep climbing from feet back up to head
			S.ribbon({
				"t0": 0.56, "t1": 0.94, "count": 2, "seed_off": 47,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [1.05, 0.10, 1.05], "scale1": [1.05, 0.10, 1.05],
				"rot0": [0.0, 3.1416, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "stretch": 0.5, "turbulence": 0.08,
				"alpha_in": 0.1, "alpha_out": 0.25, "ease": S.EASE_IN_OUT,
			}),
			# Vertical snapping targeting bracket arcs framing target silhouette
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 71,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 1.1, 0.0],
				"scale0": [1.28, 0.14, 1.28], "scale1": [1.14, 0.14, 1.14],
				"rot0": [1.5708, 0.0, 0.0], "rot1": [1.5708, 0.0, 3.1416],
				"c0": 2, "c1": 3, "hdr": 3.8, "stretch": 0.35, "turbulence": 0.05,
				"alpha_in": 0.06, "alpha_out": 0.06, "ease": S.EASE_PULSE,
			}),
			# Translucent diagnostic body-scan outline shell pulsing as scan completes
			S.shell({
				"t0": 0.2, "t1": 0.85, "count": 1, "seed_off": 97,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.68, 1.18, 0.68], "scale1": [0.74, 1.22, 0.74],
				"c0": 2, "c1": 1, "hdr": 2.4, "turbulence": 0.2,
				"alpha_in": 0.18, "alpha_out": 0.35, "ease": S.EASE_PULSE,
			}),
			# Ascending emerald readout rune glyphs streaming up around target
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.0, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.92, "speed": 1.2,
				"gravity": 0.9, "drag": 0.5, "swirl": 1.6,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Crisp lock-on confirmation glint at head height
			S.burst({
				"t0": 0.72, "t1": 0.96, "count": 4, "seed_off": 163,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 0.45, "speed": 0.6,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Emerald HUD scanner ambient light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.4, "light_range": 6.2,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
