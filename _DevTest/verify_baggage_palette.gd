extends SceneTree

const BaggagePaletteScript = preload("res://scripts/baggage/baggage_palette.gd")

func _init() -> void:
	print("Verifying BaggagePalette...")
	assert(BaggagePaletteScript.DEFAULT_MIN_STEP == 0.18)
	
	# Verify all categories have high-contrast palettes
	for cat: int in [BaggagePaletteScript.Category.FABRIC, BaggagePaletteScript.Category.LEATHER, BaggagePaletteScript.Category.POLYMER, BaggagePaletteScript.Category.METAL]:
		var pal: Array[Color] = BaggagePaletteScript.get_palette(cat)
		assert(pal.size() >= 6)
		for i: int in range(pal.size()):
			for j: int in range(i + 1, pal.size()):
				var d: float = BaggagePaletteScript.perceptual_distance(pal[i], pal[j])
				assert(d >= 0.18, "Palette violation in category %d: %s vs %s (d=%.4f)" % [cat, pal[i], pal[j], d])

	# Verify stepped color
	var c0: Color = BaggagePaletteScript.get_stepped_color(BaggagePaletteScript.Category.FABRIC, 0)
	var c1: Color = BaggagePaletteScript.get_stepped_color(BaggagePaletteScript.Category.FABRIC, 1)
	assert(c0 != c1)
	assert(BaggagePaletteScript.perceptual_distance(c0, c1) >= 0.18)

	# Verify distinct color selection with existing colors
	var existing: Array[Color] = [c0]
	var distinct: Color = BaggagePaletteScript.get_distinct_color(BaggagePaletteScript.Category.FABRIC, existing, 0.18)
	assert(BaggagePaletteScript.perceptual_distance(distinct, c0) >= 0.18)

	print("BAGGAGE PALETTE VERIFIED: PASS")
	quit(0)
