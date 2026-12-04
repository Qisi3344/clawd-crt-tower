extends SceneTree
## Run with a graphical Godot renderer after importing the base crab atlas.

func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var viewport := SubViewport.new()
	var cell := Vector2i(64,32)
	viewport.size = cell*Vector2i(8,6)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(viewport)
	for id in ["mecha_crab","lightning_crab","music_crab","academy_crab","player_one_crab","chef_crab","pirate_crab"]:
		for row in 6:
			for index in 8:
				var tile := Node2D.new()
				viewport.add_child(tile)
				tile.position=Vector2(Vector2i(index,row)*cell)+Vector2(cell)/2
				tile.draw.connect(paint_frame.bind(tile,id,row,index))
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		RenderingServer.force_draw()
		var image := viewport.get_texture().get_image()
		if image == null or image.is_empty() or image.get_used_rect().size==Vector2i.ZERO:
			push_error("No rendered pixels for "+id)
			quit(1)
			return
		if image.save_png("res://assets/pixel/skins/"+id+".png")!=OK:
			quit(1)
			return
		for tile in viewport.get_children(): tile.free()
	quit()

func paint_frame(tile: Node2D, id: String, row: int, index: int) -> void:
	var progress := float(index)/7
	SkinDrafts.paint(tile,id,row,index,progress,true)
	tile.draw_texture(SkinDrafts.body(row,index),Vector2(-16,-16))
	SkinDrafts.paint(tile,id,row,index,progress,false)
