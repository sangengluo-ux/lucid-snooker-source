extends RefCounted

static func sans() -> SystemFont:
	var font: = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	font.font_weight = 550
	return font

static func title_cn() -> FontVariation:
	var font: = FontVariation.new()
	font.base_font = sans()
	font.variation_embolden = 1.5
	font.variation_transform = Transform2D(Vector2(0.92, 0), Vector2(0.16, 1.0), Vector2.ZERO)
	return font

static func display() -> FontVariation:
	var base: = SystemFont.new()
	base.font_names = PackedStringArray(["Bahnschrift", "Arial Black", "Arial"])
	base.font_weight = 800
	var font: = FontVariation.new()
	font.base_font = base
	font.variation_embolden = 0.75
	font.variation_transform = Transform2D(Vector2(0.87, 0), Vector2(0.12, 1.0), Vector2.ZERO)
	return font
