extends Node
# Keep the instrument display and HUD legible at all 3D resolutions.
var light: DirectionalLight3D
var low := false
var stats: Label
var signaled := 0.0
var show_stats := false
var refresh_time := 0.0
var responsive := false
var pacing_key := "responsive"
var smooth_mouse := true
var prefs := ConfigFile.new()
var previous_frame := 0
var intervals: Array[float] = []
var timing := ""
const PREFS := "user://display.cfg"

func setup(sun: DirectionalLight3D, hud: CanvasLayer) -> void:
	light = sun
	stats = hud.line(hud,"",17,"ffffff",1)
	stats.add_theme_constant_override("outline_size",6)
	stats.add_theme_color_override("font_outline_color",Color("153552"))
	stats.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	stats.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stats.position += Vector2(-28,86)
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var software := "llvmpipe" in adapter or "swiftshader" in adapter or "softpipe" in adapter
	var args := OS.get_cmdline_user_args()
	apply("--low" in args or ((software or OS.has_feature("web")) and "--normal" not in args))
	prefs.load(PREFS)
	smooth_mouse = prefs.get_value("input","smooth_mouse",true)
	# Keep the old OpenGL choice available when switching backends.
	if RenderingServer.get_current_rendering_method() == "mobile":
		pacing_key = "responsive_mobile"
	var use_fast: bool = prefs.get_value("display",pacing_key,false)
	if "--sync" in args or "--responsive" in args:
		use_fast = "--responsive" in args
	if DisplayServer.get_name()!="headless" and not "--disable-vsync" in OS.get_cmdline_args():
		set_pacing(use_fast)
		if "--window" in args:
			# Reproduce F11 after the first frame so the fullscreen swapchain
			# has been initialized before Windows restores the window.
			RenderingServer.frame_post_draw.connect(restore_window, CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func restore_window() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		reset_timings()

func set_pacing(fast: bool) -> void:
	responsive = fast
	var hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = clampi(roundi(hz*2),120,240) if fast else 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if fast else DisplayServer.VSYNC_ENABLED)
	reset_timings()
	signaled = 2.5
	refresh_time = 0

func reset_timings() -> void:
	previous_frame = 0
	intervals.clear()
	timing = ""

func apply(value: bool) -> void:
	low = value
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	view.scaling_3d_scale = 0.7 if low else 1.0
	RenderingServer.directional_shadow_atlas_set_size(768 if low else 1536, true)
	reset_timings()
	light.shadow_blur = 0.6 if low else 2.0
	signaled = 2.5
	refresh_time = 0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
				reset_timings()
			KEY_F3:
				reset_timings()
				show_stats = not show_stats
				signaled = 0
				refresh_time = 0
			KEY_F4: apply(not low)
			KEY_F5:
				set_pacing(not responsive)
				prefs.set_value("display",pacing_key,responsive)
				prefs.save(PREFS)
			KEY_F6:
				smooth_mouse = not smooth_mouse
				prefs.set_value("input","smooth_mouse",smooth_mouse)
				prefs.save(PREFS)
				signaled = 2.5
				refresh_time = 0

func _process(delta: float) -> void:
	if show_stats:
		# Wall time captures long frames even when Godot clamps the game delta.
		var now := Time.get_ticks_usec()
		if previous_frame:
			intervals.append((now-previous_frame)/1000.0)
		previous_frame = now
		if intervals.size()>=maxi(15,Engine.get_frames_per_second()):
			timing = "\n%.1f ms en moyenne   •   pic %.1f ms" % [intervals.reduce(func(a,b):return a+b)/intervals.size(),intervals.max()]
			intervals.clear()
	signaled = maxf(signaled-delta,0)
	stats.visible = show_stats or signaled > 0
	if not stats.visible: return
	refresh_time -= delta
	if refresh_time <= 0:
		refresh_time = 0.35
		stats.text = "F4   •   " + ("Léger" if low else "Standard")
		stats.text += "     F5   •   " + ("Réactif" if responsive else "Synchronisé")
		stats.text += "     F6   •   " + ("Souris lissée" if smooth_mouse else "Souris directe")
		if show_stats: stats.text += "     %d i/s" % Engine.get_frames_per_second() + timing
