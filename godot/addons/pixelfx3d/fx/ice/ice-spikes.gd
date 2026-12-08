extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/ice-spikes",
	"category": "ice",
	"theme": "Hoarfrost Glacier Spire Wave",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.85,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	# Strictly 19 layers (<= 20-layer budget) choreographed across 5 cinematic acts:
	#   Act I   (0.00..0.24): Hoarfrost stomp ring + 3 racing parallax frost-fissure pads + leading ice needles
	#   Act II  (0.06..0.32): 5-cluster rising sculpted Hoarfrost Glacier Spire wave (SOLID_ICE_SPIRE = 6)
	#   Act III (0.32..0.66): Travelling prismatic diamond glint wave + ridge star-glints + wispy floor mist
	#   Act IV  (0.66..0.76): Synchronized tremor, glowing internal fracture veins & diamond flash
	#   Act V   (0.71..1.00): 38 tumbling faceted shards + 44 razor splinters + 28 frost stars + melting rime
	return {
		"palette": S.PAL["glacier_spire"],
		"layers": [
			# 1. Opening cryogenic shockwave ring at caster's stomp foot
			S.decal({
				"t0": 0.02, "t1": 0.24, "seed_off": 7,
				"pos0": [0.46, 0.024, 0.0], "pos1": [0.46, 0.024, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.35, 1.0, 2.35],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.58,
				"hdr": 3.2, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# 2-4. Three staggered organic parallax-occluded glacial frost-fissure footprints racing along +X
			S.decal({
				"t0": 0.03, "t1": 0.84, "seed_off": 11,
				"pos0": [0.76, 0.026, 0.02], "pos1": [0.76, 0.026, 0.02],
				"scale0": [0.40, 1.0, 0.40], "scale1": [2.10, 1.0, 2.10],
				"rot0": [0.0, 0.22, 0.0], "rot1": [0.0, 0.26, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.36,
				"hdr": 2.8, "style": S.DECAL_FROST_RIME, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.09, "t1": 0.88, "seed_off": 19,
				"pos0": [1.68, 0.027, -0.06], "pos1": [1.68, 0.027, -0.06],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 1.45, 0.0], "rot1": [0.0, 1.50, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.36,
				"hdr": 3.0, "style": S.DECAL_FROST_RIME, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.16, "t1": 0.92, "seed_off": 29,
				"pos0": [2.62, 0.028, 0.04], "pos1": [2.62, 0.028, 0.04],
				"scale0": [0.48, 1.0, 0.48], "scale1": [2.68, 1.0, 2.68],
				"rot0": [0.0, 2.75, 0.0], "rot1": [0.0, 2.80, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.36,
				"hdr": 3.2, "style": S.DECAL_FROST_RIME, "ease": S.EASE_OUT_CUBIC,
			}),
			# 5. Racing leading freeze-front needles skimming across the flagstones
			S.stream({
				"t0": 0.02, "t1": 0.26, "count": 28, "seed_off": 37,
				"pos0": [0.48, 0.10, 0.0], "pos1": [2.92, 0.16, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.35, "speed": 6.4,
				"gravity": -6.0, "drag": 1.6, "stretch": 3.0,
				"life_min": 0.22, "life_max": 0.48,
			}),

			# 6-10. Five staggered sculpted Hoarfrost Glacier Spire clusters rising in a crescendo wave
			# (Synchronized t1=0.72 so all spires tremble, glow with fracture veins & shatter as one!)
			S.solid({
				"t0": 0.06, "t1": 0.72, "count": 1, "seed_off": 43,
				"pos0": [0.64, 0.0, 0.06], "pos1": [0.64, 0.0, 0.06],
				"scale0": [0.70, 1.04, 0.68], "scale1": [0.74, 1.10, 0.72],
				"rot0": [0.05, 0.18, -0.22], "rot1": [0.05, 0.18, -0.25],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.04,
				"hdr": 2.3, "style": S.SOLID_ICE_SPIRE, "dark_core": 0.34,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.11, "t1": 0.72, "count": 1, "seed_off": 53,
				"pos0": [1.18, 0.0, -0.22], "pos1": [1.18, 0.0, -0.22],
				"scale0": [0.86, 1.40, 0.84], "scale1": [0.90, 1.46, 0.88],
				"rot0": [-0.08, -0.24, -0.20], "rot1": [-0.08, -0.24, -0.23],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.04,
				"hdr": 2.4, "style": S.SOLID_ICE_SPIRE, "dark_core": 0.40,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.16, "t1": 0.72, "count": 1, "seed_off": 67,
				"pos0": [1.74, 0.0, 0.22], "pos1": [1.74, 0.0, 0.22],
				"scale0": [1.00, 1.80, 0.96], "scale1": [1.06, 1.88, 1.02],
				"rot0": [0.08, 0.36, -0.18], "rot1": [0.08, 0.36, -0.21],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.04,
				"hdr": 2.5, "style": S.SOLID_ICE_SPIRE, "dark_core": 0.46,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.21, "t1": 0.72, "count": 1, "seed_off": 79,
				"pos0": [2.32, 0.0, -0.10], "pos1": [2.32, 0.0, -0.10],
				"scale0": [1.20, 2.26, 1.14], "scale1": [1.26, 2.36, 1.20],
				"rot0": [-0.05, -0.14, -0.16], "rot1": [-0.05, -0.14, -0.19],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.04,
				"hdr": 2.7, "style": S.SOLID_ICE_SPIRE, "dark_core": 0.52,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.26, "t1": 0.72, "count": 1, "seed_off": 101,
				"pos0": [2.84, 0.0, 0.14], "pos1": [2.84, 0.0, 0.14],
				"scale0": [0.94, 1.72, 0.90], "scale1": [0.98, 1.80, 0.94],
				"rot0": [0.08, -0.44, -0.24], "rot1": [0.08, -0.44, -0.28],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.04,
				"hdr": 2.6, "style": S.SOLID_ICE_SPIRE, "dark_core": 0.58,
				"ease": S.EASE_OUT_CUBIC,
			}),

			# 11. Upward punch-through razor ice splinter spray kicking off the erupting wave
			S.stream({
				"t0": 0.06, "t1": 0.34, "count": 32, "seed_off": 113,
				"pos0": [0.64, 0.14, 0.0], "pos1": [2.86, 0.26, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.75, "speed": 7.6,
				"gravity": -10.5, "drag": 1.3, "stretch": 2.8,
				"life_min": 0.30, "life_max": 0.68,
			}),
			# 12. Subtle diamond star-glints winking along the standing glacier ridge peaks (Act III)
			S.stream({
				"t0": 0.30, "t1": 0.66, "count": 16, "seed_off": 127,
				"pos0": [0.75, 0.95, 0.0], "pos1": [2.85, 2.08, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.46,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.45, "speed": 0.45,
				"gravity": 0.25, "drag": 2.0, "stretch": 0.0,
				"life_min": 0.22, "life_max": 0.46,
			}),
			# 13. Airy, pale icy floor condensation vapour hugging the frozen flagstones
			# (Bright pale arctic blue instead of dark navy, low & translucent so spires shine crisp!)
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.08, "t1": 0.84, "count": 14, "seed_off": 139,
				"pos0": [0.70, 0.14, 0.0], "pos1": [2.85, 0.20, 0.0],
				"scale0": [0.36, 0.24, 0.36], "scale1": [0.88, 0.48, 0.88],
				"color": "#9CE6FF", "c1": 2, "alpha_in": 0.18, "alpha_out": 0.65,
				"hdr": 0.95, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_LINE, "spread": 0.52, "speed": 1.25,
				"gravity": -0.20, "drag": 2.3, "turbulence": 0.35,
				"life_min": 0.46, "life_max": 0.88,
			}),

			# 14. Act IV synchronized diamond resonance star-flashes bursting off the glacier peaks
			S.burst({
				"t0": 0.68, "t1": 0.79, "count": 7, "seed_off": 149,
				"pos0": [0.75, 0.95, 0.0], "pos1": [2.82, 1.98, 0.0],
				"scale0": [1.30, 0.44, 1.0], "scale1": [0.12, 0.08, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.60,
				"hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.32, "speed": 0.85,
				"gravity": 0.0, "drag": 2.4, "stretch": 0.0,
				"ease": S.EASE_POP, "life_min": 0.42, "life_max": 0.80,
			}),

			# 15. Act V cataclysmic tumbling faceted ice chunks & toppling glacial panes
			S.solid({
				"t0": 0.71, "t1": 1.0, "count": 38, "seed_off": 181,
				"pos0": [0.68, 0.62, 0.0], "pos1": [2.88, 1.62, 0.0],
				"scale0": [0.22, 0.44, 0.20], "scale1": [0.07, 0.16, 0.07],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.4, 6.2, 4.8],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.32,
				"hdr": 2.4, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_LINE, "spread": 0.56, "speed": 5.4,
				"gravity": -11.8, "drag": 1.0, "life_min": 0.58, "life_max": 1.0,
			}),
			# 16. Act V high-velocity razor diamond ice needles blasting outward on shatter
			S.burst({
				"t0": 0.71, "t1": 0.98, "count": 44, "seed_off": 197,
				"pos0": [0.68, 0.65, 0.0], "pos1": [2.88, 1.68, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.74, "speed": 8.6,
				"gravity": -10.2, "drag": 1.5, "stretch": 3.0,
				"life_min": 0.36, "life_max": 0.82,
			}),
			# 17. Sparkling 6-fold dendritic frost stars swirling & drifting across ridge and aftermath
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.12, "t1": 0.98, "count": 28, "seed_off": 211,
				"pos0": [0.68, 0.52, 0.0], "pos1": [2.90, 1.78, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_LINE, "spread": 0.78, "speed": 2.8,
				"gravity": -0.75, "drag": 1.9, "swirl": 1.25, "turbulence": 0.45,
				"life_min": 0.50, "life_max": 1.0,
			}),
			# 18-19. Dynamic Glacial Lighting (Travelling Wave Light + Synchronized Shatter Flash)
			S.light({
				"t0": 0.03, "t1": 0.74, "seed_off": 241,
				"pos0": [0.70, 0.85, 0.0], "pos1": [2.55, 1.35, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.25,
				"hdr": 4.8, "turbulence": 0.16, "light_range": 9.5,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.light({
				"t0": 0.68, "t1": 0.86, "seed_off": 257,
				"pos0": [2.25, 1.25, 0.0], "pos1": [2.25, 1.10, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.68,
				"hdr": 6.0, "turbulence": 0.12, "light_range": 12.0,
				"ease": S.EASE_POP,
			}),
		],
	}
