extends CanvasLayer

var card: PanelContainer
var title: Label
var detail: Label
var hint: Label
var help: Label
var tag: Label
var dot: Panel
var notes := {}
var muted := false

func panel(parent: Node, color: String, radius: int) -> PanelContainer:
	var node := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(color)
	bg.set_corner_radius_all(radius)
	bg.set_content_margin_all(15)
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.shadow_color = Color("1224402b")
	bg.shadow_size = 8
	bg.shadow_offset = Vector2(0,4)
	node.add_theme_stylebox_override("panel",bg)
	parent.add_child(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func line(parent: Node, value: String, size: int, color: String, weight := 0) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	if weight:
		var font := FontVariation.new()
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = 0.5
		label.add_theme_font_override("font",font)
	parent.add_child(label)
	return label

func _ready() -> void:
	card = panel(self,"fff9ebf7",20)
	card.position = Vector2(28,26)
	var stack := VBoxContainer.new()
	card.add_child(stack)
	title = line(stack,"",16,"11756c",1)
	hint = line(stack,"",23,"193950",1)
	detail = line(stack,"",17,"31596b")
	var bar := panel(self,"132e46e9",24)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -27
	bar.offset_top = -27
	help = line(bar,"",17,"fff9e9")
	tag = line(self,"",17,"ffffff",1)
	tag.add_theme_constant_override("outline_size",6)
	tag.add_theme_color_override("font_outline_color",Color("153552"))
	dot = Panel.new()
	add_child(dot)
	dot.size = Vector2(12,12)
	var d := StyleBoxFlat.new()
	d.bg_color = Color.WHITE
	d.border_color = Color("24475b")
	d.set_border_width_all(2)
	d.set_corner_radius_all(6)
	dot.add_theme_stylebox_override("panel",d)

func cursor(at: Vector2, value: String, fps: bool, carrying: bool) -> void:
	dot.visible = fps
	dot.position = at - dot.size/2
	if tag.text!=value:
		tag.text = value
		tag.reset_size()
	var view := get_viewport().get_visible_rect().size
	if carrying:
		# Keep the edge, the meniscus and the point of contact unobstructed.
		tag.position = Vector2((view.x-tag.size.x)/2,view.y-128)
	else:
		tag.position = Vector2(clampf(at.x-tag.size.x*0.5,10,view.x-tag.size.x-10),maxf(10,at.y-53))
	help.text = get_parent().controls.text("{move}  Marcher   •   {use}  Utiliser   •   {place}  Poser   •   {interact}  Interagir   •   {swap}  Échanger   •   {present}  Action en main   •   {journal}  Carnet   •   Échap  Pause")

func tone(hz: int, duration: float, gain := -14.0) -> void:
	if muted: return
	if not notes.has(hz):
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 22050
		var bytes := PackedByteArray()
		var frames := int(wave.mix_rate*duration)
		bytes.resize(frames*2)
		for i in frames:
			var t := float(i)/wave.mix_rate
			var envelope := minf(1.0,t*240.0)*exp(-5*t/duration)
			var sample := sin(hz*TAU*t)+0.25*sin(hz*TAU*2.08*t)
			bytes.encode_s16(i*2,roundi(envelope*sample*24000))
		wave.data = bytes
		notes[hz] = wave
	var voice := AudioStreamPlayer.new()
	voice.stream = notes[hz]
	voice.volume_db = gain
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
