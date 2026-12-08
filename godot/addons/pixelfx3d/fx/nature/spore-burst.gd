extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/spore-burst",
	"category": "nature",
	"theme": "Bioluminescent Ancestral Fungal Spore Bloom",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.96,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spore_bloom"],
		"layers": [
			# 0: Organic branching bioluminescent mycelial rhizomorph network & fairy-ring nodules
			S.decal({
				"t0": 0.0, "t1": 0.95,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [4.2, 1.0, 4.2],
				"c0": 1, "c1": 2, "alpha_in": 0.09, "alpha_out": 0.34,
				"hdr": 2.4, "style": S.DECAL_MYCELIUM, "ease": S.EASE_OUT_CUBIC,
			}),
			# 1: Hero Mother Toadstool — sculpted velvety Amanita dome, 36 fluted bioluminescent gills,
			#    pleated veil skirt & fibrous curved stalk with elastic sprout/tremble/squash-rebound/wilt
			S.solid({
				"t0": 0.01, "t1": 0.86, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.92, 1.18, 0.92], "scale1": [0.92, 1.18, 0.92],
				"rot0": [0.0, 0.32, 0.0], "rot1": [0.0, 0.36, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.14,
				"hdr": 2.9, "style": S.SOLID_FUNGAL, "dark_core": 0.34,
				"ease": S.EASE_LINEAR,
			}),
			# 2: Left-front companion toadstool leaning organically outward from the mycelial bed
			S.solid({
				"t0": 0.04, "t1": 0.82, "count": 1, "seed_off": 29,
				"pos0": [-0.50, 0.05, 0.36], "pos1": [-0.50, 0.05, 0.36],
				"scale0": [0.54, 0.68, 0.54], "scale1": [0.54, 0.68, 0.54],
				"rot0": [0.16, 1.25, 0.20], "rot1": [0.16, 1.28, 0.20],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.16,
				"hdr": 2.6, "style": S.SOLID_FUNGAL, "dark_core": 0.33,
				"ease": S.EASE_LINEAR,
			}),
			# 3: Right-back companion toadstool completing the asymmetrical fairy cluster
			S.solid({
				"t0": 0.06, "t1": 0.80, "count": 1, "seed_off": 41,
				"pos0": [0.48, 0.05, -0.32], "pos1": [0.48, 0.05, -0.32],
				"scale0": [0.46, 0.58, 0.46], "scale1": [0.46, 0.58, 0.46],
				"rot0": [-0.14, -2.15, -0.18], "rot1": [-0.14, -2.12, -0.18],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.16,
				"hdr": 2.5, "style": S.SOLID_FUNGAL, "dark_core": 0.32,
				"ease": S.EASE_LINEAR,
			}),
			# 4: Front-right juvenile button toadstool nestled at the cluster edge
			S.solid({
				"t0": 0.08, "t1": 0.76, "count": 1, "seed_off": 53,
				"pos0": [0.34, 0.05, 0.44], "pos1": [0.34, 0.05, 0.44],
				"scale0": [0.32, 0.38, 0.32], "scale1": [0.32, 0.38, 0.32],
				"rot0": [0.20, 0.55, -0.16], "rot1": [0.20, 0.58, -0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.18,
				"hdr": 2.4, "style": S.SOLID_FUNGAL, "dark_core": 0.31,
				"ease": S.EASE_LINEAR,
			}),
			# 5: Disturbed mossy soil & mycelium dust puff as the cluster breaks through the flagstones
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.01, "t1": 0.24, "count": 10, "seed_off": 59,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.24, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.54, 0.54, 0.54],
				"c0": 0, "c1": 1, "color": "#142D32",
				"alpha_in": 0.12, "alpha_out": 0.55,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "stretch": 1.0,
				"emit_mode": S.EMIT_RING, "spread": 0.48, "speed": 1.15,
				"gravity": 0.08, "drag": 2.4, "turbulence": 0.32,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# 6: Phase 1 Charge — glowing bioluminescent spores drawing inward toward the trembling gills
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.09, "t1": 0.31, "count": 26, "seed_off": 67,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 0.78, 0.0],
				"scale0": [0.095, 0.095, 0.095], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.25,
				"hdr": 3.4, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.45, "speed": 2.1,
				"swirl": 2.4, "turbulence": 0.22,
				"life_min": 0.45, "life_max": 0.85,
			}),
			# 7: Phase 2 Gill Rupture — 360-degree pressurized bioluminescent spore jets venting from the 36 gills
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.29, "t1": 0.44, "count": 26, "seed_off": 73,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 0.78, 0.0],
				"scale0": [0.065, 0.065, 0.065], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 3.4, "style": S.PARTICLE_STREAK, "stretch": 2.1,
				"emit_mode": S.EMIT_RING, "spread": 0.46, "speed": 4.6,
				"gravity": 0.35, "drag": 4.2, "turbulence": 0.22,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# 8: Soft turquoise floor pressure ripple sweeping outward across the mycelial mat
			S.decal({
				"t0": 0.29, "t1": 0.54,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [3.9, 1.0, 3.9],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.68,
				"hdr": 1.6, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# 9: Focused rising volcanic-mushroom spore plume stem surging cleanly up from the ruptured gills
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.29, "t1": 0.88, "count": 20, "seed_off": 83,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.32, 1.32, 1.32],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 0.90, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_CONE, "spread": 0.28, "speed": 3.55,
				"gravity": 0.42, "drag": 1.95, "swirl": 0.85, "turbulence": 0.52,
				"life_min": 0.58, "life_max": 0.98,
			}),
			# 10: Phase 3 — Primary billowing internally-lit bioluminescent teal-viridian mushroom spore canopy
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.29, "t1": 0.96, "count": 36, "seed_off": 89,
				"pos0": [0.0, 0.84, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.58, 1.58, 1.58],
				"c0": 2, "c1": 1, "alpha_in": 0.09, "alpha_out": 0.54,
				"hdr": 0.88, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_CONE, "spread": 0.66, "speed": 3.15,
				"gravity": 0.34, "drag": 1.88, "swirl": 0.95, "turbulence": 0.64,
				"life_min": 0.58, "life_max": 1.0,
			}),
			# 11: Low curling ground-hugging deep teal spore collar billowing radially from beneath the gills
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.29, "t1": 0.78, "count": 22, "seed_off": 103,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 0.68, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.24, 1.24, 1.24],
				"c0": 1, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.56,
				"hdr": 0.68, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_RING, "spread": 0.52, "speed": 2.45,
				"gravity": 0.04, "drag": 2.05, "swirl": -0.65, "turbulence": 0.55,
				"life_min": 0.50, "life_max": 0.95,
			}),
			# 12: Luminous inner seafoam-chartreuse spore heart mist backlighting the billowing canopy
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.30, "t1": 0.80, "count": 14, "seed_off": 113,
				"pos0": [0.0, 0.90, 0.0], "pos1": [0.0, 2.00, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.14, 1.14, 1.14],
				"c0": 3, "c1": 2, "color": "#5CE6BA",
				"alpha_in": 0.08, "alpha_out": 0.56,
				"hdr": 0.92, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 2.25,
				"gravity": 0.28, "drag": 2.1, "swirl": 1.1, "turbulence": 0.50,
				"life_min": 0.52, "life_max": 0.94,
			}),
			# 13: Phase 4 — Dense primary twinkling bioluminescent aqua-pearl spore constellation
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.29, "t1": 1.0, "count": 56, "seed_off": 127,
				"pos0": [0.0, 0.84, 0.0], "pos1": [0.0, 1.90, 0.0],
				"scale0": [0.135, 0.135, 0.135], "scale1": [0.038, 0.038, 0.038],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.44,
				"hdr": 3.6, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.62, "speed": 3.55,
				"gravity": -0.88, "drag": 2.28, "swirl": 1.35, "turbulence": 0.62,
				"life_min": 0.62, "life_max": 1.0,
			}),
			# 14: Delicate warm rose-coral cap-pollen spore specks twinkling inside the turquoise nebula
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.30, "t1": 0.96, "count": 26, "seed_off": 149,
				"pos0": [0.0, 0.88, 0.0], "pos1": [0.0, 1.60, 0.0],
				"scale0": [0.105, 0.105, 0.105], "scale1": [0.030, 0.030, 0.030],
				"c0": 2, "c1": 3, "color": "#FF8DA8",
				"alpha_in": 0.07, "alpha_out": 0.46,
				"hdr": 3.2, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.54, "speed": 2.95,
				"gravity": -0.75, "drag": 2.25, "swirl": -1.1, "turbulence": 0.56,
				"life_min": 0.55, "life_max": 0.96,
			}),
			# 15: Lingering post-burst bioluminescent spore snowfall drifting gently down from the high canopy
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.34, "t1": 1.0, "count": 42, "seed_off": 163,
				"pos0": [0.0, 2.25, 0.0], "pos1": [0.0, 0.22, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.028, 0.028, 0.028],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 3.4, "style": S.PARTICLE_SPORE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.85, "speed": 0.42,
				"gravity": -0.62, "drag": 1.65, "swirl": 0.85, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 0.85,
			}),
			# 16: Crisp bioluminescent star-sparkle glints popping inside the erupting canopy
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.29, "t1": 0.58, "count": 8, "seed_off": 179,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 3.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.68, "speed": 2.0,
				"gravity": -0.35, "drag": 2.4, "turbulence": 0.35,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# 17: Pulsing bioluminescent cyan-emerald fungal light bathing both knights & flagstones
			S.light({
				"t0": 0.10, "t1": 0.92,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.35, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.52,
				"hdr": 3.8, "turbulence": 0.16, "light_range": 8.4,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
