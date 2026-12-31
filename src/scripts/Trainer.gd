extends CanvasLayer
## ETC 修改器 for 恶魔轮盘 (Buckshot Roulette)
## autoload 挂载：右上角 "ETC" 悬浮球 → 打开面板。
## 功能：自己每发实弹 / 恶魔每枪空包弹 / 血量调整 / 音量滑杆 / 快速签名 /
##       署名与恶魔名称弹窗修改（实时生效）/ 双倍伤害 / 崩溃日志复制到剪贴板。

const CFG_PATH := "user://etc_trainer.cfg"
const LOCK_PATH := "user://etc_session.lock"

var player_live := false
var dealer_blank := false
var double_damage := false
var player_name := "etc"
var dealer_name := "DEALER"

var _panel: PanelContainer
var _dialog: PanelContainer
var _name_edit: LineEdit
var _dealer_edit: LineEdit
var _status: Label
var _hp_slider: HSlider
var _ehp_slider: HSlider
var _vol_slider: HSlider
var _hp_value: Label
var _ehp_value: Label
var _vol_value: Label
var _resync_t := 0.0

func _ready() -> void:
	layer = 100
	_load_cfg()
	_build_ui()
	_build_dialog()
	_detect_crash()
	print("ETC Trainer ready")

func _exit_tree() -> void:
	if FileAccess.file_exists(LOCK_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_PATH))

func _process(delta: float) -> void:
	_resync_t += delta
	if _resync_t >= 1.0:
		_resync_t = 0.0
		if dealer_name != "DEALER":
			_apply_dealer_name()

# ---------------------------------------------------------------- 查找游戏节点

func _find(script_file: String) -> Node:
	return _find_rec(get_tree().root, script_file)

func _find_rec(n: Node, script_file: String) -> Node:
	var s = n.get_script()
	if s != null and String(s.resource_path).ends_with("/" + script_file):
		return n
	for c in n.get_children():
		var r = _find_rec(c, script_file)
		if r != null:
			return r
	return null

# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var fab := Button.new()
	fab.text = "ETC"
	fab.focus_mode = Control.FOCUS_NONE
	fab.position = Vector2(878, 10)
	fab.size = Vector2(70, 44)
	fab.add_theme_font_size_override("font_size", 18)
	fab.pressed.connect(func(): _panel.visible = not _panel.visible)
	add_child(fab)

	_panel = PanelContainer.new()
	_panel.position = Vector2(420, 10)
	_panel.custom_minimum_size = Vector2(450, 0)
	_panel.visible = false
	add_child(_panel)

	var vb := VBoxContainer.new()
	_panel.add_child(vb)

	var title := Label.new()
	title.text = "ETC 修改器 · 恶魔轮盘"
	title.add_theme_font_size_override("font_size", 20)
	vb.add_child(title)

	var cb1 := CheckButton.new()
	cb1.text = "自己每发都是实弹"
	cb1.button_pressed = player_live
	cb1.toggled.connect(func(on: bool):
		player_live = on
		_save_cfg())
	vb.add_child(cb1)

	var cb2 := CheckButton.new()
	cb2.text = "恶魔每枪都是空包弹"
	cb2.button_pressed = dealer_blank
	cb2.toggled.connect(func(on: bool):
		dealer_blank = on
		_save_cfg())
	vb.add_child(cb2)

	var cb3 := CheckButton.new()
	cb3.text = "双倍伤害（我方开枪伤害 2）"
	cb3.button_pressed = double_damage
	cb3.toggled.connect(func(on: bool):
		double_damage = on
		_apply_damage()
		_save_cfg())
	vb.add_child(cb3)

	var hp_row := HBoxContainer.new()
	vb.add_child(hp_row)
	var hp_l := Label.new()
	hp_l.text = "我的血量"
	hp_row.add_child(hp_l)
	_hp_slider = HSlider.new()
	_hp_slider.min_value = 0
	_hp_slider.max_value = 10
	_hp_slider.step = 1
	_hp_slider.value = 4
	_hp_slider.custom_minimum_size = Vector2(200, 0)
	_hp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_hp_slider)
	_hp_value = Label.new()
	_hp_value.text = "4"
	hp_row.add_child(_hp_value)
	_hp_slider.value_changed.connect(_on_hp_changed)

	var ehp_row := HBoxContainer.new()
	vb.add_child(ehp_row)
	var ehp_l := Label.new()
	ehp_l.text = "恶魔血量"
	ehp_row.add_child(ehp_l)
	_ehp_slider = HSlider.new()
	_ehp_slider.min_value = 0
	_ehp_slider.max_value = 10
	_ehp_slider.step = 1
	_ehp_slider.value = 4
	_ehp_slider.custom_minimum_size = Vector2(200, 0)
	_ehp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ehp_row.add_child(_ehp_slider)
	_ehp_value = Label.new()
	_ehp_value.text = "4"
	ehp_row.add_child(_ehp_value)
	_ehp_slider.value_changed.connect(_on_ehp_changed)

	var vol_row := HBoxContainer.new()
	vb.add_child(vol_row)
	var vol_l := Label.new()
	vol_l.text = "声音音量"
	vol_row.add_child(vol_l)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0
	_vol_slider.max_value = 100
	_vol_slider.step = 1
	_vol_slider.value = 100
	_vol_slider.custom_minimum_size = Vector2(200, 0)
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(_vol_slider)
	_vol_value = Label.new()
	_vol_value.text = "100%"
	vol_row.add_child(_vol_value)
	_vol_slider.value_changed.connect(_on_vol_changed)

	var b1 := Button.new()
	b1.text = "快速签名（用上面的署名）"
	b1.focus_mode = Control.FOCUS_NONE
	b1.pressed.connect(_quick_sign)
	vb.add_child(b1)

	var b2 := Button.new()
	b2.text = "修改署名 / 恶魔名称…"
	b2.focus_mode = Control.FOCUS_NONE
	b2.pressed.connect(_open_name_dialog)
	vb.add_child(b2)

	var b3 := Button.new()
	b3.text = "复制错误日志到剪贴板"
	b3.focus_mode = Control.FOCUS_NONE
	b3.pressed.connect(func(): _copy_log("错误日志已复制到剪贴板"))
	vb.add_child(b3)

	_status = Label.new()
	_status.text = "就绪"
	_status.add_theme_font_size_override("font_size", 14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(430, 0)
	vb.add_child(_status)

func _build_dialog() -> void:
	_dialog = PanelContainer.new()
	_dialog.position = Vector2(270, 120)
	_dialog.custom_minimum_size = Vector2(380, 0)
	_dialog.visible = false
	add_child(_dialog)

	var vb := VBoxContainer.new()
	_dialog.add_child(vb)

	var t := Label.new()
	t.text = "修改名称"
	t.add_theme_font_size_override("font_size", 20)
	vb.add_child(t)

	var l1 := Label.new()
	l1.text = "我的署名（最多 6 个字符，实时生效）"
	vb.add_child(l1)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 6
	_name_edit.placeholder_text = "etc"
	vb.add_child(_name_edit)
	_name_edit.text_changed.connect(func(txt: String):
		var nm := txt.strip_edges()
		if nm != "":
			player_name = nm
			_apply_player_name()
			_apply_signature_letters())

	var l2 := Label.new()
	l2.text = "恶魔名称（实时生效）"
	vb.add_child(l2)
	_dealer_edit = LineEdit.new()
	_dealer_edit.max_length = 16
	_dealer_edit.placeholder_text = "DEALER"
	vb.add_child(_dealer_edit)
	_dealer_edit.text_changed.connect(func(txt: String):
		var nm := txt.strip_edges()
		if nm != "":
			dealer_name = nm
			_apply_dealer_name())

	var row := HBoxContainer.new()
	vb.add_child(row)
	var ok := Button.new()
	ok.text = "保存"
	ok.focus_mode = Control.FOCUS_NONE
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_on_dialog_save)
	row.add_child(ok)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func(): _dialog.visible = false)
	row.add_child(cancel)

func _open_name_dialog() -> void:
	_name_edit.text = player_name
	_dealer_edit.text = dealer_name
	_dialog.visible = true

func _on_dialog_save() -> void:
	var nm := _name_edit.text.strip_edges()
	if nm != "":
		player_name = nm
	var dn := _dealer_edit.text.strip_edges()
	if dn != "":
		dealer_name = dn
	_apply_player_name()
	_apply_signature_letters()
	_apply_dealer_name()
	_save_cfg()
	_dialog.visible = false
	_status.text = "已保存：署名 " + player_name + " / 恶魔 " + dealer_name

# ---------------------------------------------------------------- 功能实现

func _on_hp_changed(v: float) -> void:
	_hp_value.text = str(int(v))
	var rm = _find("RoundManager.gd")
	if rm != null:
		rm.health_player = int(v)
		var hc = _find("HealthCounter.gd")
		if hc != null:
			hc.UpdateDisplay()

func _on_ehp_changed(v: float) -> void:
	_ehp_value.text = str(int(v))
	var rm = _find("RoundManager.gd")
	if rm != null:
		rm.health_opponent = int(v)
		var hc = _find("HealthCounter.gd")
		if hc != null:
			hc.UpdateDisplay()

func _on_vol_changed(v: float) -> void:
	_vol_value.text = str(int(v)) + "%"
	var om = _find("OptionsManager.gd")
	if om != null:
		om.setting_volume = v / 100.0
		if om.has_method("ApplySettings_volume"):
			om.ApplySettings_volume()
		if om.ui_volume != null:
			om.ui_volume.text = str(snapped(om.setting_volume * 100, .01)) + "%"
	else:
		AudioServer.set_bus_volume_db(0, linear_to_db(v / 100.0))

func _apply_damage() -> void:
	var rm = _find("RoundManager.gd")
	if rm != null:
		rm.currentShotgunDamage = 2 if double_damage else 1

func _apply_player_name() -> void:
	var rm = _find("RoundManager.gd")
	if rm == null:
		return
	rm.playerData.playername = " " + player_name
	var hc = _find("HealthCounter.gd")
	if hc != null:
		var up = rm.playerData.playername.to_upper()
		hc.ui_playername.text = up
		hc.ui_playerwin.text = tr("PLAYERWIN") % [up]

func _apply_signature_letters() -> void:
	var sig = _find("SignatureManager.gd")
	if sig == null:
		return
	var n = sig.letterArray.size()
	for i in range(n):
		var ch := ""
		if i < player_name.length():
			ch = player_name.substr(i, 1)
		sig.letterArray[i].text = ch
	sig.markerIndex = min(player_name.length(), n)
	sig.UpdateMarkerPosition()
	sig.UpdateLEDArray()

func _quick_sign() -> void:
	var sig = _find("SignatureManager.gd")
	if sig == null:
		_status.text = "还没进入对局"
		return
	if not sig.btnParent_signature.visible:
		_status.text = "现在不在签名界面（签名机还没弹出来）"
		return
	var nm := player_name
	if nm == "" or nm == "dealer" or nm == "god":
		nm = "etc"
		player_name = nm
	_apply_signature_letters()
	sig.Input_Enter()
	_status.text = "已快速签名：" + nm

func _apply_dealer_name() -> void:
	_set_dealer_rec(get_tree().root, dealer_name)

func _set_dealer_rec(n: Node, nm: String) -> void:
	if n is Label3D:
		var nn := String(n.name)
		if nn == "text dealer" or nn == "text_dealer":
			n.text = nm
	for c in n.get_children():
		_set_dealer_rec(c, nm)

# ---------------------------------------------------------------- 配置 / 崩溃日志

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("trainer", "player_live", player_live)
	cf.set_value("trainer", "dealer_blank", dealer_blank)
	cf.set_value("trainer", "double_damage", double_damage)
	cf.set_value("trainer", "player_name", player_name)
	cf.set_value("trainer", "dealer_name", dealer_name)
	cf.save(CFG_PATH)

func _load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) == OK:
		player_live = bool(cf.get_value("trainer", "player_live", false))
		dealer_blank = bool(cf.get_value("trainer", "dealer_blank", false))
		double_damage = bool(cf.get_value("trainer", "double_damage", false))
		player_name = str(cf.get_value("trainer", "player_name", "etc"))
		dealer_name = str(cf.get_value("trainer", "dealer_name", "DEALER"))

func _detect_crash() -> void:
	var crashed := FileAccess.file_exists(LOCK_PATH)
	var f := FileAccess.open(LOCK_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(str(Time.get_unix_time_from_system()))
		f.close()
	if crashed:
		_copy_log("上次运行异常退出：错误日志已复制到剪贴板，发给开发者即可")

func _copy_log(msg: String) -> void:
	var txt := ""
	for p in ["user://logs/godot.log", "user://logs/godot.log.old"]:
		if FileAccess.file_exists(p):
			txt = FileAccess.get_file_as_string(p)
			if txt != "":
				break
	if txt == "":
		txt = "(没有找到日志文件)"
	if txt.length() > 30000:
		txt = txt.substr(txt.length() - 30000)
	DisplayServer.clipboard_set(txt)
	if _status != null:
		_status.text = msg
