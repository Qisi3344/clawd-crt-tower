class_name ControlProfile
extends RefCounted

signal input_hint_changed

# Match full button combinations before replacing individual key names.
const TOUCH_HINTS := {
	"Shift · ": "", "按住 E + A/D": "按住互动 + 摇杆", "按住 E + 方向": "按住互动 + 摇杆",
	"E / Esc": "跳过按钮", "E  ": "互动 · ", "按住 E": "按住互动", "按 E": "点互动",
	"W 爬梯": "摇杆向上爬梯", "Tab": "阵列", "R 复位": "暂停中复位",
	"R 重置谜题": "暂停中复位谜题", "J ": "螯击 ", "W/S": "摇杆上下"
}
const GAMEPAD_HINTS := {
	"Shift · ": "RB / R1 · ", "按住 E + A/D": "按住 Y + 摇杆", "按住 E + 方向": "按住 Y + 摇杆",
	"E / Esc": "Y / Start", "E  ": "Y  ", "按住 E": "按住 Y", "按 E": "按 Y",
	"W 爬梯": "摇杆向上爬梯", "Tab": "Back", "R 复位": "按下左摇杆复位",
	"R 重置谜题": "按下左摇杆重置谜题", "J ": "X ", "W/S": "摇杆上下"
}

var path := "user://controls.cfg"
var enabled := true
var profile := "keyboard"
var using_gamepad := false:
	set(value):
		if using_gamepad == value: return
		using_gamepad = value
		input_hint_changed.emit()
var chosen := false
var show_tutorial := true

func load_preferences() -> void:
	if not enabled: chosen=true;return
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK: return
	var value=cfg.get_value("controls","profile","")
	if value not in ["keyboard","touch"]: return
	profile=value
	var picked=cfg.get_value("controls","chosen",false)
	var hints=cfg.get_value("controls","show_tutorial",true)
	chosen=picked is bool and picked
	show_tutorial=hints if hints is bool else true

func apply(value: String, tutorial: bool) -> bool:
	if value not in ["keyboard","touch"]: return false
	if enabled:
		var cfg:=ConfigFile.new()
		cfg.set_value("controls","profile",value);cfg.set_value("controls","chosen",true);cfg.set_value("controls","show_tutorial",tutorial)
		if cfg.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
	profile=value;chosen=true;show_tutorial=tutorial
	return true

func hint(text: String) -> String:
	if profile=="keyboard" and not using_gamepad: return text
	var replacements := TOUCH_HINTS if profile=="touch" else GAMEPAD_HINTS
	for key in replacements:
		text = text.replace(key,replacements[key])
	return text
