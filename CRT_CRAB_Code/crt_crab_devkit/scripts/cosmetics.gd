class_name Cosmetics
extends RefCounted

static var entries: Array = []

static func catalog() -> Array:
	if entries.is_empty(): entries = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmetics.json"))
	return entries

static func valid(id: String) -> bool:
	return catalog().any(func(item): return item.id==id)

static func grant_earned(data: Dictionary) -> void:
	for item in catalog():
		var condition: String = item.condition
		if condition in ["default","purchase"] or data.wardrobe.owned.has(item.id): continue
		if data.flags.get(condition,false) or data.collected.has(condition):
			data.wardrobe.owned.append(item.id)

static func frame(id: String, row: int, index: int = 0) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = load("res://assets/pixel/skins/"+(id if valid(id) else "classic_orange")+".png")
	var size := result.atlas.get_size()/Vector2(8,6)
	result.region = Rect2(Vector2(index%8,row)*size,size)
	return result
