class_name ChapterMechanics
extends Node2D

var world: SideWorld
var entries: Array = []
var animals: Array[MechanicalAnimal] = []
var switches: Dictionary = {}
var clock := 0.0
var griddle_flip_started := -1.0
var boss: Node2D
var colliders: Dictionary={}

func _ready() -> void:
	if not world.state.get("mechanisms") is Dictionary: world.state.mechanisms={}
	switches=world.state.mechanisms
	entries=world.definition.get("mechanisms",[])
	for entry in entries:
		if entry.type not in ["popup_panel","web_bridge"]: continue
		var body:=StaticBody2D.new();body.position=SideWorld.point(entry.position);add_child(body)
		var shape:=CollisionShape2D.new();var rect:=RectangleShape2D.new()
		rect.size=Vector2(14,40) if entry.type=="popup_panel" else Vector2(48,8)
		shape.shape=rect;shape.position.y=-20 if entry.type=="popup_panel" else -4
		shape.one_way_collision=entry.type=="web_bridge"
		if shape.one_way_collision: world.ladder_platforms.append(body)
		body.add_child(shape);colliders[entry.id]=shape
	for entry in world.definition.get("animals",[]):
		if world.state.defeated.has(entry.id): continue
		var animal:=MechanicalAnimal.new();animal.system=self;animal.entry=entry
		add_child(animal);animals.append(animal)
	if world.definition.has("boss"):
		boss=Node2D.new();boss.set_script(load("res://scripts/enemies/bsod_core.gd"));boss.system=self;add_child(boss)
	z_index=4

func _physics_process(delta: float) -> void:
	if not world.enabled: return
	clock+=delta
	for entry in entries:
		var p:=SideWorld.point(entry.position)
		match str(entry.type):
			"popup_panel":
				var active:bool=not world.flags.get(entry.get("disabled_by",""),false) and fmod(clock,3.2)>=.7 and fmod(clock,3.2)<1.5
				colliders[entry.id].set_deferred("disabled",not active)
			"web_bridge":
				var active:=bool(world.flags.get(entry.get("mooring",""),false))
				for animal in animals:
					if is_instance_valid(animal) and animal.species=="spider" and animal.phase=="weave" and absf(animal.position.x-p.x)<20: active=true
				colliders[entry.id].set_deferred("disabled",not active)
				world.flags[entry.flag]=active
			"crusher":
				if crusher_active(entry):
					var rect:=Rect2(p.x-14,p.y-28,28,28)
					if rect.has_point(world.player.position-Vector2(0,8)): world.player.take_damage()
					for animal in animals:
						if is_instance_valid(animal) and rect.has_point(animal.position-Vector2(0,6)):
							animal.hit(true)
							if entry.has("flag"): latch(str(entry.flag))
			"hazard":
				if not world.flags.get(entry.get("disabled_by",""),false) and fmod(clock,2.5)>.7 and fmod(clock,2.5)<1.2:
					var rect:=Rect2(p.x-10,p.y-26,20,26)
					if rect.has_point(world.player.position-Vector2(0,8)): world.player.take_damage()
			"fragment":
				if not world.flags.get(entry.flag,false) and p.distance_to(world.player.position-Vector2(0,8))<20:
					latch(str(entry.flag));world.pickup_burst(p);world.message.emit("通信碎片已保存 · 可安全离开或复位")
			"sensor":
				for animal in animals:
					if is_instance_valid(animal) and not animal.defeated and p.distance_to(animal.position)<19: latch(str(entry.flag))
			"relay":
				if not entry.get("temporary",false): continue
				var active: bool=world.flags.get(entry.get("bypass",""),false)
				for animal in animals:
					if is_instance_valid(animal) and animal.species=="bee" and animal.phase=="relay" and animal.position.distance_to(p)<22:
						active=true
						if entry.has("charge_flag"): latch(str(entry.charge_flag))
				if world.flags.get(entry.flag,false)!=active:
					if active: world.learning_event.emit("relay")
					world.flags[entry.flag]=active;world.progress_changed.emit()
	queue_redraw()

func candidates() -> Array[Dictionary]:
	var list: Array[Dictionary]=[]
	for entry in entries:
		if entry.type in ["puzzle","reflector","conveyor","magnet","stop","pulse","assembly","repair","insulator","inspect","diagnostic","spool_case","wave_dial","griddle","sail_locker"] or entry.has("required_hits") or entry.has("mooring"):
			list.append({"type":"mechanism","position":entry.get("control",entry.position),"object":entry,"prompt":"E  "+mechanism_prompt(entry)})
	if is_instance_valid(boss): list.append_array(boss.candidates())
	return list

func interact(entry: Dictionary) -> void:
	var id:=str(entry.id)
	world.learning_event.emit(str(entry.type))
	match str(entry.type):
		"puzzle":
			world.puzzle_requested.emit(entry)
			return
		"inspect","diagnostic":
			world.message.emit(inspect_message(entry))
		"griddle":
			world.puzzle_feedback.emit(griddle_hint(entry))
			return
		"web_bridge":
			if world.flags.get(entry.mooring,false):
				world.puzzle_feedback.emit("丝桥已固定。跳上桥面，再向右跳到帆台。")
			elif world.flags.get(entry.flag,false) or world.state.defeated.has(entry.spider):
				latch(entry.mooring)
				world.puzzle_feedback.emit("绞盘扣紧！跳上丝桥，再向右跳到帆台。")
			else:
				world.puzzle_feedback.emit("等蜘蛛接好线，桥面连成实线时按互动扣紧绞盘。")
			return
		"sail_locker":
			if world.flags.get(entry.flag,false): world.puzzle_feedback.emit("帆箱已空 · 海盗小蟹已收入衣橱。")
			elif world.player.is_on_floor() and absf(world.player.position.y-SideWorld.point(entry.position).y)<4:
				latch(entry.flag)
				world.pickup_burst(SideWorld.point(entry.position)-Vector2(0,15))
				world.puzzle_feedback.emit("帆箱已打开！获得海盗小蟹 · 暂停后可更换服装")
			else: world.puzzle_feedback.emit("先站稳在帆台上，再打开帆箱。")
			return
		"receiver":
			world.puzzle_feedback.emit("母带录好了 · 音乐小蟹已收入衣橱" if world.flags.get(entry.flag,false) else "让镜子向下。在右台引出蝠鸣，或用手动试音键发出两声。")
		"spool_case":
			if world.flags.get(entry.flag,false): world.puzzle_feedback.emit("机甲小蟹已收入衣橱。")
			else: world.puzzle_feedback.emit("朝箱子出螯，把卷盘蟹打向卡扣。蟹被击坏时可复位本区。")
		"wave_dial":
			if world.flags.get(entry.flag,false):
				world.puzzle_feedback.emit("双路同频 · 闪电小蟹已收入衣橱。")
				return
			switches[id]=(int(switches.get(id,0))+1)%3
			var tuned:=true
			for dial in entries:
				if dial.type=="wave_dial" and dial.flag==entry.flag and int(switches.get(dial.id,0))!=int(dial.reference_wave): tuned=false
			if tuned:
				latch(str(entry.flag))
				world.pickup_burst(SideWorld.point(entry.position)-Vector2(0,26))
				world.puzzle_feedback.emit("双路同频！获得闪电小蟹 · 暂停后可更换服装")
			else:
				world.sound_requested.emit("select")
				world.puzzle_feedback.emit("上下两行要相同 · "+str(entry.label)+(" 已对准，去另一台" if int(switches[id])==int(entry.reference_wave) else " 继续调节"))
		"reflector":
			switches[id]=(int(switches.get(id,0))+1)%3
			world.sound_requested.emit("select")
			world.message.emit("导流方向："+["上折 ↑","下折 ↓","原路返回 ←"][int(switches[id])]+" · 观察弹道或用备用脉冲测试")
		"conveyor","magnet","stop","insulator":
			switches[id]=not bool(switches.get(id,entry.get("on",false)))
			if entry.has("flag"): world.flags[entry.flag]=switches[id]
			world.sound_requested.emit("select")
			world.message.emit(mechanism_prompt(entry))
		"pulse":
			shoot(SideWorld.point(entry.get("emitter",entry.position)),SideWorld.point(entry.get("direction",[1,0]),Vector2.RIGHT))
		"repair","assembly":
			var missing: Array[String]=[]
			for flag in entry.get("requires_all",[]):
				if not world.flags.get(flag,false): missing.append(str(flag))
			if entry.get("circuit",false) and not WorldProgress.missing_inputs(world.flags).is_empty():
				world.message.emit("缺少跨屏输入："+WorldProgress.missing_inputs(world.flags));return
			if not missing.is_empty():
				world.message.emit(str(entry.get("locked_hint","尚未完成本房间机关。")));return
			for flag in entry.get("outputs",[]): latch(str(flag))
			world.message.emit(str(entry.get("success","本段链路已修复 · 其他屏幕也已收到信号")))
		"core":
			if is_instance_valid(boss): boss.interact()
	world.progress_changed.emit()

func mechanism_prompt(entry: Dictionary) -> String:
	var label:=str(entry.get("label","操作机关"))
	var id:=str(entry.id)
	match str(entry.type):
		"griddle": return "查看夜班煎台"
		"web_bridge":
			if world.flags.get(entry.mooring,false): return "查看固定丝桥"
			if world.state.defeated.has(entry.spider): return "手动收绳"
			return "扣紧丝桥绞盘" if world.flags.get(entry.flag,false) else "检查松绳"
		"sail_locker": return "查看空帆箱" if world.flags.get(entry.flag,false) else "打开旧帆箱"
		"receiver":
			if entry.has("required_hits"): return "检查母带 [%d/%d]"%[int(entry.required_hits) if world.flags.get(entry.flag,false) else int(switches.get(id,0)),int(entry.required_hits)]
		"spool_case": return "查看工装箱" if world.flags.get(entry.flag,false) else "检查卷盘卡扣"
		"wave_dial": return str(entry.label)+(" · 已锁定" if world.flags.get(entry.flag,false) else " · 切换下方波形")
		"puzzle": return label+(" [已接通]" if world.flags.get(entry.flag,false) else "")
		"reflector": return label+" ["+["↑","↓","←"][int(switches.get(id,0))%3]+"]"
		"conveyor": return label+(" [← 向左]" if switches.get(id,false) else " [→ 向右]")
		"magnet": return label+(" [吸持中 · 再按释放]" if switches.get(id,false) else " [已释放]")
		"stop": return label+(" [已停机 · 安全通过]" if switches.get(id,false) else " [运转 · 黄灯后落下]")
		"insulator": return label+(" [已绝缘]" if switches.get(id,false) else " [通电危险]")
		"repair","assembly":
			var ready:=0
			for flag in entry.get("requires_all",[]):
				if world.flags.get(flag,false): ready+=1
			return label+" [%d/%d]"%[ready,entry.get("requires_all",[]).size()]
	return label

func inspect_message(entry: Dictionary) -> String:
	if entry.type=="diagnostic":
		var missing:=WorldProgress.missing_inputs(world.flags)
		return "实时线路："+("A / B / C 全部有效 · 可校准本地分支" if missing.is_empty() else "缺少 "+missing)
	var ready:=0
	for flag in entry.get("watch_flags",[]):
		if world.flags.get(flag,false): ready+=1
	return str(entry.get("label","现场检测"))+" · %d / %d · "%[ready,entry.get("watch_flags",[]).size()]+str(entry.get("hint",""))

func griddle_hint(entry: Dictionary) -> String:
	if world.flags.get(entry.flag,false): return "夜班饼已出锅。可暂停换上厨师服，向右出螯破箱试铲。"
	if not world.flags.get(entry.requires,false): return "煎台没电。回大厅，沿左侧上行梯接好维护线盒。"
	return "等指针进入右边框内，亮出「翻」时在炉边出螯。错过可以再试。"

func griddle_needle() -> int:
	return roundi(24 * pingpong(clock / 1.4,1.0))

func latch(flag: String) -> void:
	if flag.is_empty() or world.flags.get(flag,false): return
	world.flags[flag]=true
	world.sound_requested.emit("unlock")
	world.progress_changed.emit()

func shoot(p: Vector2, direction: Vector2) -> void:
	var shot:=SignalProjectile.new();shot.system=self;shot.position=p;shot.velocity=direction.normalized()*70
	add_child(shot)
	world.sound_requested.emit("select")

func projectile_step(shot: SignalProjectile, _previous: Vector2) -> void:
	for entry in entries:
		var p:=SideWorld.point(entry.position)
		if shot.position.distance_to(p)>10: continue
		if entry.type=="reflector" and shot.last_reflector!=str(entry.id):
			shot.last_reflector=str(entry.id);shot.reflected=true
			var orientation:=int(switches.get(entry.id,0))
			if orientation==2: shot.velocity=-shot.velocity
			else: shot.velocity=Vector2(0,70 if orientation==1 else -70) if absf(shot.velocity.x)>0 else Vector2(70 if orientation==1 else -70,0)
			shot.position=p+shot.velocity.normalized()*11
			world.sound_requested.emit("hit")
		elif entry.type=="receiver" and (shot.reflected or not entry.get("reflected",true)) and (not entry.has("reflector") or shot.last_reflector==str(entry.reflector)):
			shot.queue_free()
			if world.flags.get(entry.flag,false): return
			if entry.has("required_hits"):
				var hits:=int(switches.get(entry.id,0))+1
				switches[entry.id]=hits
				if hits<int(entry.required_hits):
					world.sound_requested.emit("hit")
					world.progress_changed.emit()
					world.puzzle_feedback.emit("已录下第一声 · 还差一声回波")
					return
				world.pickup_burst(p)
				latch(str(entry.flag))
				world.puzzle_feedback.emit(str(entry.success))
			else:
				latch(str(entry.flag))
				world.message.emit(str(entry.get("success","接收器已锁定 · 本路危险解除，可继续检查下一路")))
			return
	if is_instance_valid(boss) and boss.receive(shot): shot.queue_free();return
	if shot.reflected:
		for animal in animals:
			if is_instance_valid(animal) and not animal.defeated and shot.position.distance_to(animal.position)<17:
				animal.hit(true);shot.queue_free();return
	if shot.position.distance_to(world.player.position-Vector2(0,9))<11:
		world.player.take_damage();shot.queue_free()

func conveyor_velocity(p: Vector2) -> float:
	for entry in entries:
		if entry.type!="conveyor": continue
		var pos:=SideWorld.point(entry.position)
		if absf(p.y-pos.y)<14 and absf(p.x-pos.x)<float(entry.get("width",96))/2:
			return -26 if switches.get(entry.id,entry.get("on",false)) else 26
	return 0

func magnet_target(p: Vector2) -> Vector2:
	for entry in entries:
		if entry.type=="magnet" and switches.get(entry.id,false):
			var target:=SideWorld.point(entry.get("target",entry.position))
			if p.distance_to(SideWorld.point(entry.position))<float(entry.get("range",140)): return target
	return Vector2(-1,-1)

func crusher_active(entry: Dictionary) -> bool:
	return not switches.get(entry.get("stop",""),false) and fmod(clock+float(entry.get("offset",0)),3.2)>1.2 and fmod(clock+float(entry.get("offset",0)),3.2)<1.8

func conduct_near(p: Vector2) -> void:
	for entry in entries:
		if entry.type=="relay" and not entry.get("temporary",false) and SideWorld.point(entry.position).distance_to(p)<22: latch(str(entry.flag))

func owl_impact(p: Vector2) -> void:
	for entry in entries:
		if entry.type!="break_panel" or world.flags.get(entry.flag,false) or SideWorld.point(entry.position).distance_to(p)>=30: continue
		latch(str(entry.flag))
		if entry.has("success"):
			world.pickup_burst(SideWorld.point(entry.position)-Vector2(0,15))
			world.puzzle_feedback.emit(str(entry.success))

func spool_impact(id: String, p: Vector2) -> bool:
	for entry in entries:
		if entry.type!="spool_case" or entry.id!=id or world.flags.get(entry.flag,false): continue
		var latch_pos:=SideWorld.point(entry.position)
		if absf(latch_pos.x-p.x)<14 and absf(latch_pos.y-p.y)<12:
			latch(str(entry.flag))
			world.pickup_burst(latch_pos-Vector2(0,18))
			world.learning_event.emit("spool_case")
			world.puzzle_feedback.emit("卷盘撞开了工装箱！获得机甲小蟹 · 暂停后可更换服装")
			return true
	return false

func attack() -> void:
	var p:=world.player.position-Vector2(0,8)
	for animal in animals:
		if not is_instance_valid(animal): continue
		var offset:=animal.position-p
		if animal.species=="spider" and animal.phase=="weave" and absf(offset.x)<28 and p.y>animal.position.y and p.y<animal.position.y+100:
			animal.stun=1.2;world.sound_requested.emit("hit")
		if absf(offset.x)<31 and absf(offset.y)<25 and offset.x*world.player.facing>-5: animal.hit()
	for entry in entries:
		if entry.type=="griddle" and not world.flags.get(entry.flag,false):
			var offset:=SideWorld.point(entry.position)-world.player.position
			if absf(offset.x)>24 or absf(offset.y)>12: continue
			if not world.flags.get(entry.requires,false) or griddle_needle()<17:
				world.puzzle_feedback.emit(griddle_hint(entry))
			else:
				griddle_flip_started=clock
				latch(entry.flag)
				world.pickup_burst(SideWorld.point(entry.position)-Vector2(0,22))
				world.puzzle_feedback.emit("翻面成功！获得厨师小蟹 · 暂停后可更换服装")
		if entry.type=="break_panel" and SideWorld.point(entry.position).distance_to(p)<28:
			if world.flags.get(entry.flag,false): continue
			if entry.get("impact_only",false): world.message.emit("装甲板抵挡螯击 · 站到标记处诱导俯冲，锁定后移开")
			else: latch(str(entry.flag))
	if is_instance_valid(boss): boss.attack(p)

func break_marked(id: String) -> void:
	for i in range(world.breakables.size()-1,-1,-1):
		var block:Dictionary=world.breakables[i]
		if str(block.id)!=id: continue
		world.state.broken.append(id);block.body.queue_free();world.breakables.remove_at(i)
		world.sound_requested.emit("hit");world.progress_changed.emit()

func reset_local(area: Dictionary = {}) -> void:
	for child in get_children():
		if child is SignalProjectile and world.belongs_to_area(child.position,area): child.queue_free()
	for entry in entries:
		if not world.belongs_to_area(SideWorld.point(entry.get("control",entry.position)),area): continue
		if entry.type=="insulator" and entry.has("flag"): world.flags[entry.flag]=bool(entry.get("on",false))
		switches.erase(entry.id)
	if is_instance_valid(boss) and world.belongs_to_area(boss.position,area): boss.reset_attempt()
	# Any puzzle-dependent species can be recovered even after it was defeated.
	for i in range(animals.size()-1,-1,-1):
		if not is_instance_valid(animals[i]): animals.remove_at(i)
		elif world.belongs_to_area(animals[i].origin,area): animals[i].free();animals.remove_at(i)
	for entry in world.definition.get("animals",[]):
		if not world.belongs_to_area(SideWorld.point(entry.position),area): continue
		world.state.defeated.erase(entry.id)
		var animal:=MechanicalAnimal.new();animal.system=self;animal.entry=entry;add_child(animal);animals.append(animal)

func _draw() -> void:
	var font:=preload("res://assets/fonts/fusion-pixel.otf")
	var ink:=Color("182433");var green:=Color("54cfc3");var gold:=Color("efcd79");var red:=Color("ed839c")
	for entry in entries:
		var p:=SideWorld.point(entry.position)
		var on: bool=bool(switches.get(entry.id,entry.get("on",false)))
		match str(entry.type):
			"griddle":
				var powered:=bool(world.flags.get(entry.requires,false))
				var served:=bool(world.flags.get(entry.flag,false))
				var needle:=griddle_needle()
				var ready:=powered and needle>=17
				var metal:=Color("85919b")
				draw_rect(Rect2(p+Vector2(-28,-63),Vector2(56,34)),ink)
				draw_rect(Rect2(p+Vector2(-28,-63),Vector2(56,34)),metal,false,1)
				draw_string(font,p+Vector2(-22,-49),"已出锅" if served else ("翻！" if ready else ("预热" if powered else "待送电")),HORIZONTAL_ALIGNMENT_LEFT,-1,12,green if served or ready else gold)
				draw_rect(Rect2(p+Vector2(-21,-44),Vector2(28,9)),Color("384852"))
				draw_rect(Rect2(p+Vector2(-3,-44),Vector2(9,9)),green if powered else metal,false,1)
				if powered and not served: draw_rect(Rect2(p+Vector2(-20+needle,-46),Vector2(2,12)),Color("fff2c6"))
				if served: draw_polyline(PackedVector2Array([p+Vector2(12,-41),p+Vector2(16,-37),p+Vector2(23,-45)]),green,2)
				draw_rect(Rect2(p+Vector2(-25,-15),Vector2(50,14)),ink)
				draw_rect(Rect2(p+Vector2(-26,-16),Vector2(52,3)),metal)
				for x in [-18,-11,-4]: draw_rect(Rect2(p+Vector2(x,-10),Vector2(3,6)),gold if powered else metal)
				draw_line(p+Vector2(9,-20),p+Vector2(21,-24),metal,3)
				draw_rect(Rect2(p+Vector2(-17,-21),Vector2(29,5)),ink)
				var flip:=clampf((clock-griddle_flip_started)/.48,0,1) if served and griddle_flip_started>=0 else 1.0
				var lift:=roundi(sin(flip*PI)*12)
				var width:=maxi(3,roundi(absf(cos(flip*PI))*20))
				draw_rect(Rect2(p+Vector2(-3-width*.5,-23-lift),Vector2(width,3)),Color("cf894f") if served else Color("f1d69d"))
				if served: draw_rect(Rect2(p+Vector2(-9,-25),Vector2(13,2)),Color("efbb74"))
			"spool_case":
				var opened: bool=world.flags.get(entry.flag,false)
				var steel:=Color("85969b")
				for sign in entry.get("approach_signs",[]):
					var pos:=SideWorld.point(sign.position)
					var tint:=green if opened else gold
					var width:=font.get_string_size(str(sign.label),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+22
					draw_rect(Rect2(pos,Vector2(width,17)),ink)
					draw_line(pos+Vector2(2,1),pos+Vector2(width-2,1),tint)
					var direction:=Vector2.UP if sign.direction=="up" else Vector2.RIGHT
					var tip:=pos+Vector2(9,9)+direction*4
					draw_line(tip-direction*8,tip,tint,2)
					draw_polyline(PackedVector2Array([tip-direction*4+direction.orthogonal()*3,tip,tip-direction*4-direction.orthogonal()*3]),tint,2)
					draw_string(font,pos+Vector2(18,13),str(sign.label),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f1e5c9"))
				# The crane rail ends directly over the latch the shell must strike.
				draw_rect(Rect2(p-Vector2(102,66),Vector2(126,6)),ink)
				draw_line(p-Vector2(102,64),p+Vector2(24,-64),steel,2)
				for x in [-92,-64,-36,-8,14]:
					draw_line(p+Vector2(x,-65),p+Vector2(x+5,-61),gold,2)
				draw_rect(Rect2(p-Vector2(9,62),Vector2(18,8)),steel)
				var hook_y:float=-48 if opened else -30
				draw_line(p-Vector2(0,54),p+Vector2(0,hook_y),steel,2)
				draw_arc(p+Vector2(3,hook_y),4,0,PI,8,gold,2)
				draw_rect(Rect2(p-Vector2(15,21),Vector2(31,21)),ink)
				draw_rect(Rect2(p-Vector2(11,17),Vector2(23,14)),Color("84654d"))
				draw_rect(Rect2(p-Vector2(15,31 if opened else 22),Vector2(31,5)),green if opened else gold)
				for x in [-11,11]:
					draw_line(p+Vector2(x,-17),p+Vector2(x,-2),steel,2)
					draw_rect(Rect2(p+Vector2(x-1,-3),Vector2(3,2)),ink)
				if opened:
					draw_rect(Rect2(p-Vector2(8,24),Vector2(16,12)),Color("344856"))
					draw_polyline(PackedVector2Array([p+Vector2(-6,-16),p+Vector2(-2,-20),p+Vector2(2,-20),p+Vector2(6,-16),p+Vector2(-6,-16)]),green,1)
				else:
					draw_polyline(PackedVector2Array([p+Vector2(-5,-15),p+Vector2(1,-10),p+Vector2(-5,-6)]),gold,2)
				draw_rect(Rect2(p-Vector2(16,13),Vector2(5,8)),green if opened else gold)
			"wave_dial":
				var locked:bool=world.flags.get(entry.flag,false)
				var target:int=int(entry.reference_wave)
				var value:int=target if locked else int(switches.get(entry.id,0))
				draw_line(p-Vector2(0,70),p-Vector2(0,44),Color("7595a7"),1)
				for y in [-61,-56,-51]: draw_rect(Rect2(p+Vector2(-4,y),Vector2(9,2)),Color("98bab9"))
				draw_rect(Rect2(p-Vector2(23,46),Vector2(46,39)),ink)
				draw_rect(Rect2(p-Vector2(21,44),Vector2(42,35)),Color("657e91"),false,2)
				draw_rect(Rect2(p-Vector2(18,41),Vector2(36,27)),Color("102b36"))
				draw_line(p+Vector2(-16,-28),p+Vector2(16,-28),Color("355363"),1)
				draw_wave(p+Vector2(-13,-35),target,gold)
				draw_wave(p+Vector2(-13,-22),value,green)
				for x in [-20,19]: draw_rect(Rect2(p+Vector2(x,-43),Vector2(2,2)),Color("adbfba"))
				draw_rect(Rect2(p-Vector2(12,8),Vector2(24,8)),ink)
				draw_rect(Rect2(p-Vector2(9,6),Vector2(13,2)),green if value==target else gold)
				draw_circle(p+Vector2(11,-11),2,green if value==target else gold)
				if locked: draw_polyline(PackedVector2Array([p+Vector2(6,-5),p+Vector2(8,-3),p+Vector2(12,-7)]),green,1)
			"popup_panel":
				var active:bool=not world.flags.get(entry.get("disabled_by",""),false) and fmod(clock,3.2)>=.7 and fmod(clock,3.2)<1.5
				var warning:bool=not world.flags.get(entry.get("disabled_by",""),false) and fmod(clock,3.2)<.7
				var top:=p-Vector2(10,40 if active else 70)
				draw_rect(Rect2(top,Vector2(20,36)),Color("785777") if active else Color("3a3c54"))
				draw_rect(Rect2(top,Vector2(20,8)),red if warning else gold)
				draw_line(top+Vector2(13,2),top+Vector2(18,6),ink,1);draw_line(top+Vector2(18,2),top+Vector2(13,6),ink,1)
				if warning: draw_line(p-Vector2(10,0),p+Vector2(10,0),gold,1)
			"web_bridge":
				var active:bool=world.flags.get(entry.flag,false)
				var deck:=p-Vector2(0,8)
				for x in range(-24,24,6):
					var width:=6 if active else 3
					draw_rect(Rect2(deck+Vector2(x,-1),Vector2(width,5)),ink)
					draw_rect(Rect2(deck+Vector2(x,0),Vector2(width,2)),green if active else Color("a392aa"))
				for x in [-24,23]: draw_rect(Rect2(deck+Vector2(x,-3),Vector2(2,7)),gold)
				if entry.has("mooring"):
					var hub:=SideWorld.point(entry.control)-Vector2(0,12)
					var locked:=bool(world.flags.get(entry.mooring,false))
					draw_line(hub,deck-Vector2(24,0),ink,4)
					draw_line(hub,deck-Vector2(24,0),green if active else gold,1)
					draw_rect(Rect2(hub+Vector2(-8,4),Vector2(16,8)),ink)
					draw_circle(hub,9,ink)
					draw_circle(hub,6,green if locked else gold,false,2)
					draw_line(hub,hub+Vector2(5,-5 if locked else 4),Color.WHITE,2)
			"sail_locker":
				var open:=bool(world.flags.get(entry.flag,false))
				# Rigging and deck sit behind the chest, level with the one-way shelf.
				var mast:=p+Vector2(21,-51)
				draw_line(mast,p+Vector2(21,2),ink,4)
				draw_line(mast+Vector2(-1,2),p+Vector2(20,-1),Color("ae8e68"),1)
				draw_line(mast,p+Vector2(-35,0),ink,2)
				var sail:=PackedVector2Array([mast+Vector2(-4,4),p+Vector2(-22,-20),p+Vector2(-12,-22),p+Vector2(-10,-19),p+Vector2(17,-23)])
				draw_colored_polygon(sail,Color("dec8a3"))
				draw_polyline(sail,Color("735762"),1)
				draw_line(mast+Vector2(-6,9),p+Vector2(3,-22),Color("b79883"),1)
				draw_colored_polygon(PackedVector2Array([mast+Vector2(1,0),mast+Vector2(18,3),mast+Vector2(1,8)]),Color("dd856b"))
				draw_rect(Rect2(p+Vector2(-46,0),Vector2(77,4)),Color("553e48"))
				for x in range(-44,30,12): draw_rect(Rect2(p+Vector2(x,0),Vector2(10,2)),Color("b99273"))
				draw_rect(Rect2(p-Vector2(15,17),Vector2(30,17)),ink)
				draw_rect(Rect2(p-Vector2(13,13),Vector2(26,11)),Color("855c55"))
				if open: draw_rect(Rect2(p-Vector2(14,22),Vector2(27,8)),Color("4e3643"))
				draw_rect(Rect2(p-Vector2(15,25 if open else 19),Vector2(30,6)),gold)
				for x in [-10,8]: draw_rect(Rect2(p+Vector2(x,-14),Vector2(3,12)),gold.darkened(.2))
				if open: draw_polyline(PackedVector2Array([p+Vector2(-4,-10),p+Vector2(-1,-7),p+Vector2(5,-13)]),green,2)
				else: draw_rect(Rect2(p+Vector2(-2,-15),Vector2(5,5)),gold)
			"reflector":
				var orientation:=int(switches.get(entry.id,0))%3
				var output:Vector2=[Vector2.UP,Vector2.DOWN,Vector2.LEFT][orientation]
				draw_circle(p,11,ink);draw_circle(p,11,gold,false,1)
				if orientation==2: draw_line(p+Vector2(0,-7),p+Vector2(0,7),green,3)
				else: draw_line(p+Vector2(-7,-7 if orientation==1 else 7),p+Vector2(7,7 if orientation==1 else -7),green,3)
				draw_line(p,p+output*28,green,2)
				draw_line(p+output*28,p+output*22+output.orthogonal()*4,green,2)
				draw_line(p+output*28,p+output*22-output.orthogonal()*4,green,2)
				var ctrl:=SideWorld.point(entry.get("control",entry.position))
				draw_line(p,ctrl,Color("536675"),1);draw_rect(Rect2(ctrl-Vector2(7,13),Vector2(14,13)),gold)
			"receiver","relay","sensor":
				var active: bool=world.flags.get(entry.flag,false)
				if entry.has("required_hits"):
					var hits:=int(entry.required_hits) if active else int(switches.get(entry.id,0))
					draw_rect(Rect2(p-Vector2(22,11),Vector2(44,23)),ink)
					draw_rect(Rect2(p-Vector2(20,9),Vector2(40,19)),Color("92738e"),false,2)
					draw_line(p+Vector2(-10,5),p+Vector2(10,5),gold,1)
					for i in 2:
						var hub:=p+Vector2(-10+20*i,-2)
						draw_circle(hub,6,green if hits>i else Color("80768a"))
						draw_circle(hub,4,ink)
						draw_line(hub,hub+Vector2.from_angle(clock*(4 if active else 1)+i)*4,gold,1)
					continue
				draw_rect(Rect2(p-Vector2(8,8),Vector2(16,16)),ink)
				draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),green if active else gold,false,2)
				if active: draw_line(p-Vector2(4,0),p+Vector2(4,0),green,2)
			"hazard":
				var disabled: bool=world.flags.get(entry.get("disabled_by",""),false)
				var t:=fmod(clock,2.5)
				var color:=green if disabled else (red if t>.7 and t<1.2 else gold)
				draw_rect(Rect2(p-Vector2(8,26),Vector2(16,26)),Color(color,.25))
				draw_line(p-Vector2(8,0),p+Vector2(8,0),color,2)
				if not disabled: draw_line(p-Vector2(0,25),p,color,2 if t>.7 and t<1.2 else 1)
			"conveyor":
				var width:=float(entry.get("width",96))
				draw_rect(Rect2(p-Vector2(width/2,5),Vector2(width,5)),Color("687481"))
				for x in range(int(p.x-width/2)+8,int(p.x+width/2),16):
					var d:float=-1 if on else 1
					draw_line(Vector2(x-3*d,p.y-4),Vector2(x+3*d,p.y-2),gold,1)
			"crusher":
				var t:=fmod(clock+float(entry.get("offset",0)),3.2)
				var y:=p.y-60
				if not switches.get(entry.get("stop",""),false):
					if t>1.2 and t<1.8: y=p.y-16
					elif t>=1.8: y=lerpf(p.y-16,p.y-60,minf((t-1.8)/.7,1))
				draw_line(p-Vector2(0,85),Vector2(p.x,y),Color("687481"),4)
				draw_rect(Rect2(p.x-15,y-8,30,12),Color("9f9ca2"))
				draw_line(Vector2(p.x-15,y+5),Vector2(p.x+15,y+5),red,3)
				if t>.5 and t<1.2: draw_line(p-Vector2(14,0),p+Vector2(14,0),gold,2)
			"magnet":
				draw_arc(p,12,0,PI,12,red if on else Color("6d8291"),4)
				if on: draw_line(p,SideWorld.point(entry.get("target",entry.position)),Color("54cfc366"),1)
			"fragment":
				if not world.flags.get(entry.flag,false): draw_colored_polygon(PackedVector2Array([p+Vector2(0,-7),p+Vector2(6,0),p+Vector2(0,7),p+Vector2(-6,0)]),green)
			"break_panel":
				if entry.get("outfit_station",false):
					var earned:=bool(world.flags.get(entry.flag,false))
					var accent:=green if earned else gold
					draw_rect(Rect2(p-Vector2(26,56),Vector2(53,16)),ink)
					draw_string(font,p+Vector2(-24,-43),"精准命中" if earned else "诱导俯冲",HORIZONTAL_ALIGNMENT_LEFT,-1,12,accent)
					draw_rect(Rect2(p-Vector2(15,37),Vector2(30,37)),ink)
					draw_rect(Rect2(p-Vector2(13,35),Vector2(26,33)),Color("575870"),false,2)
					draw_string(font,p+Vector2(-7,-21),"1P",HORIZONTAL_ALIGNMENT_LEFT,-1,12,accent)
					if earned:
						draw_polyline(PackedVector2Array([p+Vector2(-7,-11),p+Vector2(-2,-6),p+Vector2(8,-16)]),accent,2)
					else:
						draw_circle(p-Vector2(0,11),7,accent,false,1)
						draw_circle(p-Vector2(0,11),3,accent)
				elif not world.flags.get(entry.flag,false):
					draw_rect(Rect2(p-Vector2(12,20),Vector2(24,20)),Color("727587"));draw_line(p-Vector2(4,18),p+Vector2(4,-2),gold,2)
					if entry.has("label"):
						draw_rect(Rect2(p-Vector2(21,40),Vector2(42,16)),ink)
						draw_string(font,p+Vector2(-18,-27),str(entry.label),HORIZONTAL_ALIGNMENT_LEFT,-1,12,gold)
			"diagnostic":
				draw_rect(Rect2(p-Vector2(0,64),Vector2(260,64)),ink)
				var i:=0
				for key in WorldProgress.circuit_inputs(world.flags):
					var active: bool=WorldProgress.circuit_inputs(world.flags)[key]
					draw_string(font,p+Vector2(7,-48+i*16),("[OK] " if active else "[--] ")+str(key),HORIZONTAL_ALIGNMENT_LEFT,-1,12,green if active else gold);i+=1
			"puzzle":
				var lit: Color = green if world.flags.get(entry.flag,false) else (gold if p.distance_to(world.player.position)<27 else Color("a88496"))
				if entry.game=="cabinet":
					var open:bool=world.flags.get(entry.flag,false)
					draw_rect(Rect2(p+Vector2(12,-26),Vector2(18,26)),ink)
					draw_rect(Rect2(p+Vector2(14,-24),Vector2(14,21)),Color("3e4a5c"))
					if open:
						draw_rect(Rect2(p+Vector2(28,-24),Vector2(4,23)),green)
						draw_polyline(PackedVector2Array([p+Vector2(16,-13),p+Vector2(21,-17),p+Vector2(25,-13),p+Vector2(16,-13)]),green)
					else:
						draw_colored_polygon(PackedVector2Array([p+Vector2(16,-12),p+Vector2(22,-21),p+Vector2(26,-12)]),Color("ac94bf"))
						draw_rect(Rect2(p+Vector2(15,-12),Vector2(12,2)),Color("85c9bb"))
						draw_rect(Rect2(p+Vector2(13,-25),Vector2(16,24)),Color("a4abb8"),false,1)
				draw_rect(Rect2(p-Vector2(11,22),Vector2(22,22)),ink)
				draw_rect(Rect2(p-Vector2(9,20),Vector2(18,13)),lit,false,2)
				draw_line(p-Vector2(5,4),p+Vector2(5,-4),lit,2)
			"stop","pulse","assembly","repair","insulator","inspect":
				draw_rect(Rect2(p-Vector2(8,16),Vector2(16,16)),ink)
				draw_rect(Rect2(p-Vector2(6,14),Vector2(12,10)),green if on else gold,false,2)
				draw_line(p-Vector2(4,6),p+Vector2(4,-6),gold)

func draw_wave(p: Vector2, shape: int, color: Color) -> void:
	var points:=PackedVector2Array()
	for x in range(27):
		var t:=x%12
		var y:=0
		if shape==1: y=-3 if t<6 else 3
		if shape==2: y=absi(t-6)-3
		points.append(p+Vector2(x,y))
	draw_polyline(points,color,1)
