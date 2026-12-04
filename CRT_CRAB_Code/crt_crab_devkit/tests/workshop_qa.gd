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
	if visual: await snap_screen("workshop-ladder-foot")
	Input.action_press("move_up")
	var found_turn:=false
	for i in 315:
		await frames(1)
		if game.tutorial.prompt(game.world).contains("向右下梯"):
			found_turn=true
			break
	Input.action_release("move_up")
	check("landing gives a usable right-turn cue while still on the ladder",found_turn and game.world.player.climbing and absf(game.world.player.position.y-152)<18)
	if failed: finish(); return
	if visual: await snap_screen("workshop-ladder-turn")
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
	if not failed: await returning_academy_player()
	if not failed: await sail_locker_route()
	finish()

func sail_locker_route() -> void:
	game.return_to_title()
	game.save.data.active="POP-UP"
	game.save.data.screen_unlocked["POP-UP"]=true
	game.save.data.screen_unlock_seen["POP-UP"]=true
	game.begin_adventure(false)
	await frames(12)
	await walk_to(112)
	await press("move_up",305)
	await walk_to(147)
	var world:SideWorld=game.world
	check("loft ladder reaches the pirate winch",world.current_area=="loft" and world.nearest.get("object",{}).get("id","")=="spider_bridge")
	if failed: return
	game._checkpoint()
	var old:Dictionary=game.save.data.duplicate(true)
	for i in 540:
		if not world.flags.get("popup_wire_live",false): break
		await frames(1)
	await press("interact")
	check("slack bridge gives a clue and keeps the outfit locked",not world.flags.get("popup_web_moored",false) and not game.save.data.wardrobe.owned.has("pirate_crab") and game.hud.toast_label.text.contains("蜘蛛"))
	if visual: await snap_screen("sail-slack")
	for i in 900:
		if world.flags.get("popup_wire_live",false): break
		await frames(1)
	await press("interact")
	await frames(140)
	check("winch holds the bridge through the next spider phase",world.flags.get("popup_web_moored",false) and not world.mechanisms.colliders.spider_bridge.disabled)
	if failed: return
	game.return_to_title()
	game.begin_adventure(false)
	await frames(12)
	world=game.world
	check("reloading at the winch keeps the bridge fixed",world.flags.get("popup_web_moored",false) and not world.mechanisms.colliders.spider_bridge.disabled)
	await walk_to(177)
	await press("jump")
	for i in 80:
		if game.world.player.is_on_floor() and absf(game.world.player.position.y-120)<2: break
		await frames(1)
	check("first jump lands on the actual silk bridge",absf(world.player.position.y-120)<2 and world.player.is_on_floor())
	if failed: return
	if visual: await snap_screen("sail-bridge")
	await walk_to(190)
	Input.action_press("move_right")
	await press("jump",29)
	Input.action_release("move_right")
	await frames(22)
	await walk_to(243)
	check("second jump lands by the sail locker",absf(world.player.position.y-88)<2 and world.nearest.get("object",{}).get("id","")=="sail_locker")
	if failed: return
	await tap_interact()
	check("touch opens the locker without collecting the original loft chest",game.save.data.wardrobe.owned.count("pirate_crab")==1 and not game.save.data.collected.has("popup_hidden"))
	if failed: return
	if visual: await snap_screen("sail-locker")
	await press("interact")
	check("opening the sail locker twice awards one outfit",game.save.data.wardrobe.owned.count("pirate_crab")==1 and game.hud.toast_label.text.contains("已空"))
	game.hud.set_paused(true)
	game.hud.show_pause_page("wardrobe")
	await activate(pause_button("海盗小蟹"))
	await frames(4)
	check("pirate equips on the sail deck without moving",game.world==world and absf(world.player.position.y-88)<2 and world.player.sprite.texture.atlas.resource_path.ends_with("/pirate_crab.png"))
	await attack_cycle("pirate_crab")
	var disk:=SaveStore.new()
	disk.path=game.save.path
	disk.load_progress()
	check("sail locker reward and equipped pirate survive disk reload",disk.data.flags.get("popup_sail_locker",false) and disk.data.wardrobe.equipped=="pirate_crab")
	game.return_to_title()
	old.worlds.popup_01.defeated.append("cache_cable_spider")
	game.save.commit(old)
	game.begin_adventure(false)
	await frames(12)
	check("old defeated-spider save offers the manual winch",game.world.nearest.get("prompt","").contains("手动收绳"))
	await tap_interact()
	check("manual winding restores the crossing without giving the outfit",game.world.flags.get("popup_web_moored",false) and not game.world.mechanisms.colliders.spider_bridge.disabled and not game.save.data.wardrobe.owned.has("pirate_crab"))

func returning_academy_player() -> void:
	game.return_to_title()
	var old:Dictionary=game.save.data.duplicate(true)
	old.active="ARCHIVE"
	old.screen_unlocked.ARCHIVE=true
	old.screen_unlock_seen.ARCHIVE=true
	old.flags.archive_cabinet_open=true
	old.flags.archive_receipt=true
	old.wardrobe.owned.erase("academy_crab")
	old.flags.error_owl_precision=true
	old.wardrobe.owned.erase("player_one_crab")
	old.flags.boot_service_power=true
	old.wardrobe.owned.erase("chef_crab")
	check("write a pre-outfit cabinet save to the isolated test file",game.save.commit(old))
	game.save.load_progress()
	check("returning players with power can still earn the griddle reward",not game.save.data.wardrobe.owned.has("chef_crab") and game.save.data.flags.get("boot_service_power",false))
	check("a previously broken precision target grants 1P gear once on load",game.save.data.wardrobe.owned.count("player_one_crab")==1)
	check("an old cabinet save gains the outfit once and keeps equipment and crystals",game.save.data.wardrobe.owned.count("academy_crab")==1 and game.save.data.wardrobe.equipped==old.wardrobe.equipped and game.save.data.crystals==old.crystals)
	game.begin_adventure(false)
	await frames(14)
	var active_world:SideWorld=game.world
	var before:Vector2=active_world.player.position
	var crystals:int=game.save.data.crystals
	game.hud.set_paused(true)
	await activate(pause_button("更换服装"))
	check("field wardrobe offers owned outfits without a stale reward over the choices",pause_button("魔法学院小蟹")!=null and pause_button("银壳蟹")==null and not game.hud.toast_label.visible)
	if failed: return
	if visual: await capture("field-wardrobe")
	game.save.writable=false
	await activate(pause_button("魔法学院小蟹"))
	check("failed field equip preserves pause, position and original outfit",game.hud.paused and game.hud.pause_page_id=="detail" and active_world.player.position==before and game.save.data.wardrobe.equipped==old.wardrobe.equipped)
	game.save.writable=true
	await activate(pause_button("返回暂停"))
	await activate(pause_button("更换服装"))
	await activate(pause_button("魔法学院小蟹"))
	await frames(3)
	check("successful field equip resumes the same player at the same point",game.world==active_world and active_world.player.position.distance_to(before)<1 and active_world.enabled and not game.hud.paused and active_world.player.sprite.texture.atlas.resource_path.ends_with("/academy_crab.png"))
	check("field equip preserves wallet and live puzzle flag ownership",game.save.data.crystals==crystals and is_same(active_world.flags,game.save.data.flags))
	await attack_cycle("academy_crab")
	var disk:=SaveStore.new()
	disk.path=game.save.path
	disk.load_progress()
	check("equipped academy outfit persists across disk reload",disk.data.wardrobe.equipped=="academy_crab" and disk.data.wardrobe.owned.count("academy_crab")==1)

func pause_button(label: String) -> Button:
	for control in game.hud.pause_panel.find_children("*","Button",true,false):
		if control.is_visible_in_tree() and control.text==label: return control
	return null

func master_tape_route() -> void:
	game.return_to_title()
	game.save.data.active="ERROR"
	game.begin_adventure(false)
	await frames(10)
	if not is_instance_valid(game.world):
		check("ERROR entrance is playable",false)
		return
	await foyer_target_and_return_ladder()
	if failed: return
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

func foyer_target_and_return_ladder() -> void:
	var world: SideWorld=game.world
	check("unexplored return ladder stays hidden",not world.state.discovered_connections.has("west_ladder"))
	await walk_to(80)
	await press("move_down",445)
	await walk_to(310)
	var door: Dictionary=world.doors.filter(func(d): return d.id=="core_a_return")[0]
	await press("move_right",55)
	check("descending from the foyer discovers the ladder and the locked A gate",world.current_area=="west" and world.state.discovered_connections.has("west_ladder") and world.state.discovered_connections.has("a_loop") and not door.open and world.player.position.x<336)
	if visual: await snap_screen("error-return-locked")
	await walk_to(80)
	Input.action_press("move_up")
	for i in 420:
		await frames(1)
		if world.player.position.y<449: break
	Input.action_release("move_up")
	await walk_to(305)
	check("return ladder leads back to foyer with outfit still locked",world.current_area=="foyer" and not game.save.data.wardrobe.owned.has("player_one_crab"))
	if failed: return
	await press("attack")
	check("a claw on the 1P target cannot award the suit",not world.flags.get("error_owl_precision",false))
	var owl: MechanicalAnimal=world.mechanisms.animals.filter(func(a): return is_instance_valid(a) and a.species=="owl")[0]
	for i in 540:
		if owl.phase=="cue" and absf(owl.aim.x-304)<12: break
		await frames(1)
	check("owl visibly locks onto the occupied precision target",owl.phase=="cue" and absf(owl.aim.x-304)<12)
	if failed: return
	if visual: await snap_screen("error-precision-aim")
	await walk_to(279)
	for i in 150:
		if owl.phase=="landed": break
		await frames(1)
	check("dodged dive opens the 1P target and names the outfit",owl.phase=="landed" and game.save.data.wardrobe.owned.count("player_one_crab")==1 and game.hud.toast_label.text.contains("玩家一号"))
	if failed: return
	var health:=owl.health
	await press("move_right",2)
	await press("attack")
	check("the owl can be countered during its visible landing recovery",owl.health==health-1)
	if visual: await snap_screen("error-precision-earned")
	await press("reset_puzzle")
	check("resetting the owl keeps the 1P reward unique",world.flags.get("error_owl_precision",false) and game.save.data.wardrobe.owned.count("player_one_crab")==1)
	await wear("玩家一号小蟹","player_one_crab")
	await attack_cycle("player_one_crab")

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
