extends Control

# Graduated glassware and a chromatogram, drawn at the menu's canvas scale.
var mono: Font
var face: Font
const MINT := Color("71e4ca")
const GLASS := Color("e2faf5")
const AMBER := Color("ffbe63")

func _draw() -> void:
	var w := size.x
	var h := size.y
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("103946")
	bg.corner_radius_top_left = 20
	bg.corner_radius_bottom_left = 20
	draw_style_box(bg,Rect2(Vector2.ZERO,size))
	for x in range(20,int(w),20):
		for y in range(100,int(h)-65,20):
			draw_circle(Vector2(x,y),1.2,Color("35616a"))
	draw_string(face,Vector2(26,53),"Betalab",HORIZONTAL_ALIGNMENT_LEFT,-1,36,GLASS)
	draw_string(mono,Vector2(28,78),"L E   V E R G E R",HORIZONTAL_ALIGNMENT_LEFT,-1,15,MINT)
	draw_set_transform(Vector2(w/2,h/2))
	var shape := PackedVector2Array([Vector2(-19,-87),Vector2(-19,-34),Vector2(-72,59),Vector2(-72,68),Vector2(-65,76),Vector2(65,76),Vector2(72,68),Vector2(72,59),Vector2(19,-34),Vector2(19,-87)])
	draw_colored_polygon(shape,Color("194954"))
	draw_colored_polygon(PackedVector2Array([Vector2(-36,10),Vector2(-8,15),Vector2(34,7),Vector2(64,61),Vector2(60,68),Vector2(-60,68),Vector2(-64,61)]),MINT)
	draw_polyline(shape,GLASS,4,true)
	draw_line(Vector2(-26,-87),Vector2(26,-87),GLASS,6,true)
	for i in 5:
		draw_line(Vector2(15,-76+9*i),Vector2(5 if i%2 else 0,-76+9*i),MINT,2)
	for point in [Vector2(-14,38),Vector2(7,51),Vector2(0,30)]:
		draw_circle(point,4,Color("20998a"),true,-1,true)
	for point in [Vector2(-5,-6),Vector2(8,-25),Vector2(-8,-46),Vector2(3,-106)]:
		draw_circle(point,4,AMBER,true,-1,true)
	draw_set_transform(Vector2.ZERO)
	var trace := PackedVector2Array()
	for x in range(26,int(w)-25):
		var y := 20*exp(-pow((x-69)/5.0,2))+48*exp(-pow((x-108)/4.0,2))+13*exp(-pow((x-128)/7.0,2))+26*exp(-pow((x-174)/3.0,2))
		trace.append(Vector2(x,h-61-y))
	draw_polyline(trace,AMBER,2,true)
	draw_string(mono,Vector2(26,h-28),"LC-MS/MS   •   V01",HORIZONTAL_ALIGNMENT_LEFT,-1,16,GLASS)
