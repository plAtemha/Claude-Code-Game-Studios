extends Node
## F-16C kokpit sahnesinin giriş noktası.
## - Piksel hattı: tüm 3D sahne `pixel_scale` kat küçük bir SubViewport'ta çizilir,
##   en-yakın örneklemeyle büyütülür ve post_pixel_dither shader'ı uygulanır.
## - Girdi: fare = baş; sol tık / E = etkileşim; klavye kısayolları (F1 yardım).
## - Uçuş modeli 120 Hz fizik adımında ilerler.
##
## Komut satırı (otomatik ekran görüntüsü için, `--` sonrasında):
##   --shot=PATH        N kare sonra PNG kaydet ve çık
##   --frames=N         (varsayılan 90)
##   --scenario=ground|air
##   --look=YAW,PITCH   baş açısı (derece)
##   --time=SAAT        gün saati (ör. 19.5)
##   --hover=ID         ilgili kumandayı vurgula (araç ipucu testi)
##   --set=ID:DEĞER,…   kumandaları ayarla (ör. gear_handle:0)

const CONFIG_PATH := "res://assets/data/f16_config.json"

var cfg: Dictionary
var container: SubViewportContainer
var vp: SubViewport
var world: World
var aircraft: Aircraft
var cockpit: Cockpit
var head: HeadCamera
var overlay: Overlay

var cursor_mode := false
var _hovered: Interactable
var _dragging: Interactable
var _time_presets := [5.7, 9.0, 13.0, 17.0, 19.5, 21.8]
var _args := {}
var _frame := 0
var _msg := ""
var _msg_t := 0.0


func _ready() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_parse_args()
	_setup_input()
	_build_pipeline()

	world = World.new(cfg.world)
	world.name = "World"
	vp.add_child(world)
	aircraft = Aircraft.new(cfg.flight, world)
	aircraft.name = "F16"
	vp.add_child(aircraft)
	cockpit = Cockpit.new()
	cockpit.name = "Cockpit"
	cockpit.position = Aircraft.EYE
	aircraft.add_child(cockpit)
	cockpit.setup(aircraft)
	head = HeadCamera.new()
	head.name = "Head"
	head.configure(cfg.camera)
	cockpit.add_child(head)
	cockpit.connect_interactables(_on_control)
	aircraft.crashed.connect(_on_crashed)

	overlay = Overlay.new()
	overlay.setup(aircraft)
	vp.add_child(overlay)

	if _args.get("scenario", "ground") == "air":
		aircraft.start_airborne(float(cfg.world.airborne_start_alt_m), float(cfg.world.airborne_start_speed_ms))
	else:
		aircraft.start_on_runway()
	if _args.has("time"):
		world.set_time(float(_args.time))
	head.center()
	if _args.has("look"):
		var p: PackedStringArray = String(_args.look).split(",")
		head.set_look_deg(float(p[0]), float(p[1]), true)
	else:
		head.set_look_deg(0.0, -17.0, true)
	if _args.has("set"):
		for pair in String(_args.set).split(","):
			var kv := pair.split(":")
			cockpit.force_value(kv[0], int(kv[1]))
	if _args.has("dump_atlas"):
		cockpit.atlas.albedo.save_png(String(_args.dump_atlas))
	if not _args.has("shot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not _args.has("nomsg"):
		_flash("Hoş geldin pilot. F1: kontroller · Fare: bak · Sol tık/E: etkileşim")


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]


func _build_pipeline() -> void:
	var scale: int = int(cfg.render.pixel_scale)
	container = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = scale
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	post.shader = load("res://assets/shaders/post_pixel_dither.gdshader")
	post.set_shader_parameter("dither_strength", float(cfg.render.dither_strength))
	post.set_shader_parameter("color_levels", float(cfg.render.color_levels))
	container.material = post
	add_child(container)
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.positional_shadow_atlas_size = 1024
	vp.handle_input_locally = false
	container.add_child(vp)


func _setup_input() -> void:
	var map := {
		"pitch_up": [KEY_S, KEY_DOWN], "pitch_down": [KEY_W, KEY_UP],
		"roll_left": [KEY_A, KEY_LEFT], "roll_right": [KEY_D, KEY_RIGHT],
		"yaw_left": [KEY_Z], "yaw_right": [KEY_X],
		"throttle_up": [KEY_SHIFT, KEY_PAGEUP], "throttle_down": [KEY_CTRL, KEY_PAGEDOWN],
		"brake": [KEY_SPACE], "interact": [KEY_E],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ girdi
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			cockpit.drag(_dragging, mm.relative)
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			head.look(mm.relative)
		elif cursor_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			head.look(mm.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not cursor_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if mb.button_index == MOUSE_BUTTON_LEFT or (mb.button_index == MOUSE_BUTTON_RIGHT and not cursor_mode):
			if mb.pressed and _hovered:
				var dir := 1 if mb.button_index == MOUSE_BUTTON_LEFT else -1
				if _hovered.kind == Interactable.Kind.DRAG:
					_dragging = _hovered
				else:
					_hovered.click(dir)
			elif not mb.pressed:
				_dragging = null
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _hovered and _hovered.kind in [Interactable.Kind.KNOB, Interactable.Kind.DRAG]:
				cockpit.wheel(_hovered, 1)
			else:
				head.zoom = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _hovered and _hovered.kind in [Interactable.Kind.KNOB, Interactable.Kind.DRAG]:
				cockpit.wheel(_hovered, -1)
			else:
				head.zoom = false
	elif event is InputEventKey and event.pressed and not event.echo:
		_key((event as InputEventKey).physical_keycode)


func _key(code: int) -> void:
	var fm := aircraft.fm
	match code:
		KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			cursor_mode = false
		KEY_TAB:
			cursor_mode = not cursor_mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if cursor_mode else Input.MOUSE_MODE_CAPTURED
			_flash("İmleç modu: AÇIK (sağ tık basılı = bak)" if cursor_mode else "İmleç modu: KAPALI (ekran ortası nişangâh)")
		KEY_E:
			if _hovered:
				_hovered.click(1)
		KEY_G:
			cockpit.press("gear_handle")
		KEY_F:
			cockpit.press("alt_flaps")
		KEY_B:
			cockpit.press("speedbrake")
		KEY_P:
			cockpit.press("parking_brake")
		KEY_L:
			cockpit.press("landing_light", 1)
		KEY_H:
			cockpit.press("hud_power")
		KEY_K:
			cockpit.press("canopy_handle")
		KEY_M:
			cockpit.press("master_arm", 1)
		KEY_N:
			cockpit.press("nav_lights", 1)
		KEY_C:
			head.center()
		KEY_V:
			head.zoom = not head.zoom
		KEY_T:
			var i := 0
			for k in _time_presets.size():
				if _time_presets[k] > world.hours + 0.01:
					i = k
					break
			world.set_time(_time_presets[i])
			_flash("Gün saati %02d:%02d" % [int(world.hours), int(fmod(world.hours, 1.0) * 60.0)])
		KEY_R:
			aircraft.start_on_runway()
			cockpit.sync_from_systems()
			_flash("Pist başına dönüldü")
		KEY_F2:
			aircraft.start_airborne(float(cfg.world.airborne_start_alt_m), float(cfg.world.airborne_start_speed_ms))
			cockpit.sync_from_systems()
			_flash("Havada başlatıldı: %d m" % int(cfg.world.airborne_start_alt_m))
		KEY_F1:
			overlay.show_help = not overlay.show_help
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			var pages := ["FCR", "TGP", "HSD", "SMS", "FCS"]
			aircraft.mfd_page_r = pages[code - KEY_1]
		KEY_0:
			fm.throttle = 0.0
		KEY_9:
			fm.throttle = 1.0


func _on_crashed(reason: String) -> void:
	_flash("ÇARPMA: %s — R ile yeniden başla" % reason, 8.0)


func _on_control(it: Interactable, value: int) -> void:
	var text := cockpit.apply_control(it, value)
	if text != "":
		_flash(text, 2.0)


func _flash(text: String, secs := 4.0) -> void:
	_msg = text
	_msg_t = secs


# ------------------------------------------------------------------ döngü
func _physics_process(delta: float) -> void:
	if _args.has("shot") and _args.has("freeze"):
		return
	var fm := aircraft.fm
	var t_rate := 0.45
	if Input.is_action_pressed("throttle_up"):
		fm.throttle = clampf(fm.throttle + t_rate * delta, 0.0, 1.0)
	if Input.is_action_pressed("throttle_down"):
		fm.throttle = clampf(fm.throttle - t_rate * delta, 0.0, 1.0)
	var inp := {
		"pitch": Input.get_axis("pitch_down", "pitch_up"),
		"roll": Input.get_axis("roll_left", "roll_right"),
		"yaw": Input.get_axis("yaw_left", "yaw_right"),
		"brake": 1.0 if Input.is_action_pressed("brake") else 0.0,
	}
	cockpit.stick_input = Vector2(inp.roll, inp.pitch)
	aircraft.physics_step(delta, inp)


func _process(delta: float) -> void:
	_frame += 1
	_msg_t -= delta
	head.g_offset = clampf((aircraft.fm.g_load - 1.0) * 0.004, -0.01, 0.03)
	_update_hover()
	cockpit.update_instruments(delta)
	overlay.hovered = _hovered
	overlay.message = _msg if _msg_t > 0.0 else ""
	overlay.cursor_mode = cursor_mode
	overlay.cursor_pos = _cursor_vp_pos()
	if _args.has("shot") and _frame == int(_args.get("frames", "90")):
		await RenderingServer.frame_post_draw
		var path: String = _args.shot
		var img: Image
		if _args.get("small", "0") == "1":
			img = vp.get_texture().get_image()
		else:
			img = get_viewport().get_texture().get_image()
		img.save_png(path)
		get_tree().quit()


func _cursor_vp_pos() -> Vector2:
	var s := float(container.stretch_shrink)
	if cursor_mode:
		return get_viewport().get_mouse_position() / s
	return Vector2(vp.size) * 0.5


func _update_hover() -> void:
	if _dragging:
		return
	var cam := head.cam
	var p := _cursor_vp_pos()
	var origin := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var best: Interactable = null
	if _args.has("hover"):
		best = cockpit.by_id.get(_args.hover)
	else:
		best = cockpit.pick(origin, dir)
	if best != _hovered:
		if _hovered:
			_hovered.set_hover(false)
		_hovered = best
		if _hovered:
			_hovered.set_hover(true)
