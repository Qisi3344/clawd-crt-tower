extends "res://tests/stage2_qa.gd"

var echo_shots := 0

func _run() -> void:
	await frames(12)
	game.save.path="user://qa-workshops-"+str(OS.get_process_id())+".json"
	game.save.enabled=true
	game.change_profile("keyboard")
	game.save.data.started=true
	game.save.data.story.intro_seen=true
	for id in ["RECYCLE","SIGNAL","ERROR"]:
		game.save.data.screen_unlocked[id]=true
		game.save.data.screen_unlock_seen[id]=true
	game.save.data.active="RECYCLE"
	game.begin_adventure(false)
	await frames(12)
	check("chapter entrance loads from the current level catalog",is_instance_valid(game.world))
	if failed: finish(); return
	check("locked workshop gear cannot be equipped",not game.save.equip("mecha_crab") and not game.save.equip("lightning_crab") and not game.save.equip("music_crab"))
	game.toggle_local_map()
	check("unseen workshop stays hidden on the local map",game.hud.map_view.outfit_stations().is_empty())
	game.toggle_local_map()
	await walk_to(80)
	await press("move_up",272)
	await walk_to(125)
	check("left ladder dismount reaches the new hoist catwalk",absf(game.world.player.position.y-152)<2)
	if failed: finish(); return
	var spool: MechanicalAnimal = game.world.mechanisms.animals.filter(func(a):return is_instance_valid(a) and a.species=="spool")[0]
	await walk_to(169)
	game.toggle_local_map()
	var stations: Array[Dictionary]=game.hud.map_view.outfit_stations()
	check("seen unclaimed hoist station appears on the map",stations.size()==1 and stations[0].id=="workwear_case" and not game.world.flags.get(stations[0].flag,false))
	game.toggle_local_map()
	check("spool gives a directional warning before contact",spool.phase in ["cue","roll"] and spool.facing<0)
	if visual: await snap_screen("workshop-spool-cue")
	Input.action_press("move_right")
	for i in 25:
		if absf(spool.position.x-game.world.player.position.x)<27: break
		await frames(1)
	Input.action_release("move_right")
	await press("attack")
	check("player claw redirects shell toward the case",spool.phase=="roll" and spool.facing==1)
	await frames(88)
	check("shell physically strikes latch and grants mecha once",game.save.data.flags.get("recycle_spool_released",false) and game.save.data.wardrobe.owned.count("mecha_crab")==1)
	check("optional hoist leaves main reconstruction incomplete",not game.save.data.flags.get("message_packet_restored",false))
	check("unlock feedback appears over nearby prompts",game.hud.toast_label.text.contains("机甲小蟹") and game.hud.notice_priority>=80)
	game.toggle_local_map()
	stations=game.hud.map_view.outfit_stations()
	check("claimed map station follows the saved reward flag",stations.size()==1 and game.world.flags.get(stations[0].flag,false))
	game.toggle_local_map()
	if failed: finish(); return
	await walk_to(309)
	await frames(80)
	await press("move_left",2)
	await capture("workshop-hoist")
	await wear("机甲小蟹","mecha_crab")
	await attack_cycle("mecha_crab")
	if failed: finish(); return
	game.return_to_title()
	# Start the second route at the chapter entrance of an unlocked mid-campaign save.
	game.save.data.active="SIGNAL"
	game.begin_adventure(false)
	await frames(12)
	game.world.mechanisms.child_entered_tree.connect(func(node):
		if node is SignalProjectile: echo_shots+=1)
	await walk_to(80)
	await press("move_down",235)
	await walk_to(108)
	check("lower water tunnel is accessible from the diagnostic hub",absf(game.world.player.position.y-688)<2)
	if visual: await snap_screen("workshop-echo-cue")
	await frames(80)
	check("echo bat fires two separated pulses per warning",echo_shots==2)
	await walk_to(156)
	await frames(25)
	await press("move_right",3)
	await press("attack")
	await frames(23)
	await press("attack")
	if not game.world.state.defeated.has("water_echo_bat"):
		for animal in game.world.mechanisms.animals:
			if is_instance_valid(animal) and animal.species=="echo_bat":
				print("Bat at ",animal.position," hp ",animal.health," player ",game.world.player.position," facing ",game.world.player.facing)
	check("both claw strikes interrupt and defeat the echo bat",game.world.state.defeated.has("water_echo_bat"))
	await walk_to(263)
	await press("interact")
	var reload:=SaveStore.new()
	reload.path=game.save.path
	reload.load_progress()
	check("half-finished dial is saved without granting the outfit",int(reload.data.worlds.signal_01.mechanisms.water_dial_a)==1 and not reload.data.wardrobe.owned.has("lightning_crab"))
	game.return_to_title()
	game.save.load_progress()
	game.begin_adventure(false)
	await frames(8)
	await tap_interact()
	await walk_to(337)
	await tap_interact()
	check("real touch buttons complete the two matching traces",game.save.data.flags.get("signal_wave_matched",false) and game.save.data.wardrobe.owned.count("lightning_crab")==1)
	check("tuning the bypass does not repair the main signal bus",not game.save.data.flags.get("signal_core_ready",false))
	if failed: finish(); return
	await capture("workshop-tuning")
	await press("reset_puzzle")
	await walk_to(263)
	await press("interact")
	check("room reset keeps the reward and locks calibrated dials",game.hud.toast_label.text.contains("已收入衣橱") and game.save.data.wardrobe.owned.count("lightning_crab")==1)
	await wear("闪电小蟹","lightning_crab")
	await attack_cycle("lightning_crab")
	reload.load_progress()
	check("real save reload retains both earned suits and equipped choice",reload.data.wardrobe==game.save.data.wardrobe and reload.data.wardrobe.owned.count("mecha_crab")==1 and reload.data.wardrobe.equipped=="lightning_crab")
	if not failed: await master_tape_route()
	finish()

func master_tape_route() -> void:
	game.return_to_title()
	game.save.data.active="ERROR"
	game.begin_adventure(false)
	await frames(10)
	if not is_instance_valid(game.world):
		check("ERROR entrance is playable",false)
		return
	await walk_to(80)
	await press("move_up",221)
	await walk_to(110)
	check("foyer ladder reaches the observation ring",game.world.current_area=="observation" and absf(game.world.player.position.y-208)<2)
	var owl: MechanicalAnimal=game.world.mechanisms.animals.filter(func(a):return is_instance_valid(a) and a.species=="owl")[0]
	var aimed_upstairs:=false
	for i in 260:
		await frames(1)
		if owl.phase=="cue" and owl.aim.y<288: aimed_upstairs=true
	check("foyer owl cannot acquire a player on another floor",not aimed_upstairs)
	await walk_to(300)
	await press("interact")
	await frames(110)
	var system: ChapterMechanics=game.world.mechanisms
	check("unaligned mirror sends the calibration pulse past the tape",int(system.switches.get("master_tape",0))==0 and not game.save.data.flags.get("error_master_tape",false))
	await walk_to(190)
	await press("interact")
	await walk_to(300)
	await press("interact")
	await frames(110)
	check("manual emitter records one real reflected pulse",int(system.switches.get("master_tape",0))==1 and not game.save.data.wardrobe.owned.has("music_crab"))
	if visual: await snap_screen("workshop-tape-partial")
	var partial_take: Dictionary=game.save.data.duplicate(true)
	await walk_to(312)
	await press("jump",12)
	await press("attack")
	await frames(23)
	await press("attack")
	await walk_to(262)
	await frames(25)
	await walk_to(300)
	await press("interact")
	await frames(110)
	check("backup emitter completes the take when the bat is defeated",game.world.state.defeated.has("booth_echo_bat") and game.save.data.flags.get("error_master_tape",false))
	# Replay the other solution from the same isolated mid-puzzle save.
	game.return_to_title()
	game.save.commit(partial_take)
	game.begin_adventure(false)
	await frames(10)
	system=game.world.mechanisms
	await press("reset_puzzle")
	check("optional reset clears a partial take",not system.switches.has("master_tape") and not system.switches.has("booth_mirror"))
	await walk_to(190)
	await press("interact")
	await walk_to(282)
	await press("jump",14)
	await walk_to(254)
	await frames(174)
	check("luring the bat then ducking records both pitches and unlocks music",game.save.data.flags.get("error_master_tape",false) and game.save.data.wardrobe.owned.count("music_crab")==1)
	check("tape booth leaves the core authorization and shields intact",not game.save.data.flags.get("error_diagnostic_cleared",false) and system.boss.stage==0)
	if failed: return
	await capture("workshop-master-tape")
	await wear("音乐小蟹","music_crab")
	await attack_cycle("music_crab")

func tap_interact() -> void:
	game.change_profile("touch")
	await frames(3)
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=7
		event.position=game.touch_controls.centers().interact
		event.pressed=down
		get_viewport().push_input(event,true)
		await frames(2)
	game.change_profile("keyboard")
	await frames(2)

func wear(label: String, id: String) -> void:
	game.return_to_title()
	await activate(button("更换服装"))
	for child in game.front_end.column.get_children():
		if child is Button and child.text.contains(label+" ·"):
			await activate(child)
			break
	await activate(button("装备"))
	await activate(button("返回主菜单"))
	await activate(button("继续冒险"))
	await frames(5)
	check("wardrobe equips "+id+" in the actual chapter",game.world.player.sprite.texture.atlas.resource_path.ends_with(id+".png"))

func attack_cycle(id: String) -> void:
	await press("move_left",3)
	var player: SideCrab=game.world.player
	var sounds: Array[String]=[]
	game.world.sound_requested.connect(func(kind:String): sounds.append(kind))
	Input.action_press("attack")
	var indices: Array[int]=[]
	for i in 16:
		await frames(1)
		var region: Rect2=player.sprite.texture.region
		if roundi(region.position.y/region.size.y)==3:
			var index:=roundi(region.position.x/region.size.x)
			if not indices.has(index): indices.append(index)
			if index==4 and visual: await snap_screen("workshop-attack-"+id)
	Input.action_release("attack")
	check(id+" plays ordered swing and recovery facing left",indices==[0,1,2,3,4,5,6,7] and player.sprite.flip_h and player.get_child(0).shape.size==Vector2(12,18))
	if id=="music_crab": check("equipped horn uses the normal volume-controlled sound bank",sounds.has("horn") and game.audio.sounds.has("horn"))

func snap_screen(label: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw()
	game.viewport.get_texture().get_image().save_png("res://artifacts/"+label+"-screen.png")

func finish() -> void:
	if not game.in_menu: game.return_to_title()
	super.finish()
