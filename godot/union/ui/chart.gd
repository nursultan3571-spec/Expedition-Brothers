extends Control
## Captain's parchment. Panning, zoom and inspection do not move the company.
signal close

const Routes = preload("res://union/routes.gd")
const Fibres = preload("res://art/noise.png")
const Display = preload("res://art/fonts/Kurale-Regular.ttf")
const Face = preload("res://art/fonts/PT_Serif-Web-Regular.ttf")
const Italic = preload("res://art/fonts/PT_Serif-Web-Italic.ttf")
const Peak = preload("res://art/region_01/map/f2.webp")
const Hill = preload("res://art/region_01/map/h2.webp")
const Ink := Color("#432e20")
const Paper := Color("#e9d6a7")
const Gold := Color("#eac785")
const Known := Color("#195554")
const Red := Color("#982f20")

var _atlas: Dictionary
var _company: Vector2
var _season: int
var _explored: Array
var _detailed: bool
var _selected := -1
var _zoom := 1.0
var _pan := Vector2.ZERO
var _scale: float
var _paper: Rect2
var _drag := false
var _distance := 0.0
var _info: Label
var _heading: Label
var _markers := {}


func _label(parent: Control, value: String, font: Font, px: int, color: Color) -> Label:
	var t := Label.new()
	parent.add_child(t)
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", px)
	t.add_theme_color_override("font_color", color)
	t.text = value
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return t


func _button(text: String, rect: Rect2, callback: Callable) -> void:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.text = text
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Face)
	b.add_theme_font_size_override("font_size", 17)
	for k in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#1b3333") if k == "normal" else Color("#415349")
		box.set_corner_radius_all(4)
		box.set_border_width_all(1)
		box.border_color = Gold
		if k == "focus":
			box.bg_color = Color.TRANSPARENT
		b.add_theme_stylebox_override(k, box)
		b.add_theme_color_override("font_color" if k == "normal" else "font_" + k + "_color", Gold)
	add_child(b)
	b.pressed.connect(callback)


func open(s: Dictionary) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_atlas = s.atlas
	_company = s.position
	_season = s.get("season", 2)
	_explored = s.get("known", [])
	_detailed = s.get("detailed", false)
	var panel := clampf(size.x * .26, 260, 385)
	_paper = Rect2(22, 22, size.x - panel - 42, size.y - 44)
	_scale = minf(_paper.size.x / 1030, _paper.size.y / 790)
	var x := _paper.end.x + 25
	var w := size.x - x - 22
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.position = Vector2(x, 25)
	scroll.size = Vector2(w, size.y - 160)
	var col := VBoxContainer.new()
	scroll.add_child(col)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	_label(col, "КАРТА КАПИТАНА", Face, 15, Gold)
	_label(col, "Союз народов", Display, 31, Color("#fff2d3"))
	var map_type := "Региональная карта" if _detailed else "Общая карта"
	_label(col, map_type + "   ·   " + ["Весна", "Лето", "Осень", "Зима"][_season], Italic, 17, Gold)
	var ink := Color("#f1e2c5")
	var clues: String = s.get("clues", "")
	if not clues.is_empty():
		_label(col, clues, Face, 16, ink)
	_heading = _label(col, "", Display, 24, Gold)
	_info = _label(col, "", Face, 16, ink)
	var foot := _label(self, "Колесо — масштаб   ·   Тянуть — сдвиг", Italic, 14, Gold)
	foot.position = Vector2(x, size.y - 126)
	foot.size.x = w
	_button("−", Rect2(x, size.y - 95, 38, 34), _magnify.bind(.8, _paper.get_center()))
	_button("+", Rect2(x + 44, size.y - 95, 38, 34), _magnify.bind(1.25, _paper.get_center()))
	_button("Вся карта", Rect2(x + 89, size.y - 95, w - 89, 34), _reset)
	_button("Свернуть карту", Rect2(x, size.y - 54, w, 36), close.emit)
	_inspect(-1)


func _inspect(i: int) -> void:
	_selected = i
	if i < 0:
		_heading.text = "Ориентиры"
		_info.text = "Красная метка — ваш отряд. Зелёным отмечены знакомые места. Сплошная линия — тракт, пунктир — тропа.\n\nВыберите место на карте, чтобы осмотреть пути."
	else:
		var n: Dictionary = _atlas.nodes[i]
		_heading.text = n.name
		var notes := PackedStringArray()
		if i in _explored:
			notes.append(n.get("desc", "") + "\n")
		for index in _atlas.edges.size():
			var e: Dictionary = _atlas.edges[index]
			if not _visible_road(e) or (int(e.a) != i and int(e.b) != i):
				continue
			var j := int(e.a) if i != int(e.a) else int(e.b)
			var kind := "тропа" if e.trail else "тракт"
			var hours := Routes.hours(_atlas, index, _season)
			var cost := "закрыто" if hours < 0 else "%d ч" % int(hours)
			notes.append("%s · %s · %s" % [_atlas.nodes[j].name, kind, cost])
		_info.text = "\n".join(notes) if not notes.is_empty() else "Местные дороги пока неизвестны."
	queue_redraw()


func _visible_place(i: int) -> bool:
	return _detailed or i in _explored or i in [0, 10]


func _visible_road(e: Dictionary) -> bool:
	return (_detailed and not e.trail) or (int(e.a) in _explored and int(e.b) in _explored)


func _node(i: int) -> Vector2:
	var n: Dictionary = _atlas.nodes[i]
	return Vector2(n.x, n.y)


func _project(p: Vector2) -> Vector2:
	return _paper.get_center() + (p - Vector2(515, 395)) * _scale * _zoom + _pan


func _magnify(amount: float, anchor: Vector2) -> void:
	var original := _zoom
	_zoom = clampf(_zoom * amount, .9, 3.5)
	var offset := anchor - _paper.get_center()
	_pan = offset + (_pan - offset) * (_zoom / original)
	_limit_pan()


func _limit_pan() -> void:
	var bounds := _paper.size * maxf(0, _zoom - .75) * .5
	_pan = _pan.clamp(-bounds, bounds)
	queue_redraw()


func _reset() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _drag and _distance < 6 and _paper.has_point(event.position):
				var pick := -1
				for id in _markers:
					if _markers[id].has_point(event.position) or _project(_node(id)).distance_to(event.position) < 17:
						pick = id
						break
				_inspect(pick)
			_drag = false
		if not event.pressed or not _paper.has_point(event.position):
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_drag = true
				_distance = 0
			MOUSE_BUTTON_WHEEL_UP:
				_magnify(1.2, event.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				_magnify(1.0 / 1.2, event.position)
	elif event is InputEventMouseMotion and _drag:
		_distance += event.relative.length()
		_pan += event.relative
		_limit_pan()


func _line(chart_points: Array, c: Color, width: float) -> void:
	var line := PackedVector2Array()
	for p in chart_points:
		line.append(_project(Vector2(p[0], p[1])))
	if line.size() >= 2:
		draw_polyline(line, c, width, true)


func _terrain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4791
	var unit := _scale * _zoom
	for group in [[190, 260, 230, false], [873, 297, 218, false], [495, 82, 164, false], [402, 536, 184, true], [735, 650, 115, true]]:
		var tex: Texture2D = Hill if group[3] else Peak
		for i in 9:
			var wh := tex.get_size() * unit * rng.randf_range(.2, .4)
			var p := _project(Vector2(group[0] + rng.randf_range(-102,102), group[1] + (i-4) * group[2] * .18))
			draw_texture_rect(tex, Rect2(p - wh * .5, wh), false, Color(1, .92, .8, .55))
	for group in [[845, 35, 168], [943, 113, 107], [551, 545, 43], [363, 588, 39], [655, 331, 37], [816, 463, 29], [312, 358, 21], [120, 580, 27]]:
		for i in group[2]:
			var p := _project(Vector2(group[0] + rng.randf_range(-86,86), group[1] + (float(i)/group[2]-.5)*83))
			var r := rng.randf_range(3, 9) * unit
			draw_line(p, p + Vector2.DOWN * r, Color("#62583798"), unit)
			draw_colored_polygon(PackedVector2Array([p + Vector2.LEFT*r, p + Vector2.UP*r*2.4, p + Vector2.RIGHT*r]), Color("#48624690"))
	for key in ["river", "brook"]:
		var width := 12 if key == "river" else 6
		var path: Array = _atlas.get(key, [])
		_line(path, Color("#46787b"), width * unit)
		_line(path, Color("#8fb5ac"), (width - 2) * unit)
		_line(path, Color("#e0dab5"), 1.1)


func _roads() -> void:
	for index in _atlas.edges.size():
		var e: Dictionary = _atlas.edges[index]
		if not _visible_road(e):
			continue
		var c := Ink
		if int(e.a) == _selected or int(e.b) == _selected:
			c = Red
		var blocked := Routes.hours(_atlas, index, _season) < 0
		if blocked:
			c = Color("#927555")
		if e.trail:
			var dash := 0.0
			for point in e.points:
				var p := _project(Vector2(point[0], point[1]))
				if dash <= 0:
					draw_circle(p, 1.7, c)
					dash = 3
				dash -= 1
		else:
			_line(e.points, Color(Paper, .78), 5)
			_line(e.points, c, 2.1)
		if blocked:
			var mid: Array = e.points[e.points.size() / 2]
			var p := _project(Vector2(mid[0], mid[1]))
			draw_line(p - Vector2(5, 5), p + Vector2(5, 5), Red, 2, true)
			draw_line(p - Vector2(5, -5), p + Vector2(5, -5), Red, 2, true)


func _places() -> void:
	_markers.clear()
	for i in _atlas.nodes.size():
		if not _visible_place(i):
			continue
		var p := _project(_node(i))
		var c := Known if i in _explored else Ink
		if _selected == i:
			c = Red
			draw_arc(p, 12, 0, TAU, 32, c, 2.5, true)
		var city: bool = i in [0, 10]
		draw_circle(p, 8 if city else 6, c)
		draw_circle(p, 4 if city else 3, Paper)
		var px := 19 if city else 16
		var caption: String = _atlas.nodes[i].name
		var w := Display.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var side: bool = i in [5, 7, 10, 13, 14, 18, 19]
		var text_pos := p + Vector2(-w - 16 if side else 15, 5)
		if i in [1, 3, 5, 9, 16, 19]:
			text_pos = p + Vector2(-w * .5, -15)
		if i in [0, 4, 6, 11, 12, 15, 17]:
			text_pos = p + Vector2(-w * .5, 30)
		var rect := Rect2(text_pos - Vector2(4, px), Vector2(w + 8, px + 5))
		_markers[i] = rect
		draw_rect(rect, Color(Paper, .86))
		draw_string(Display, text_pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	var player := _project(_company)
	draw_circle(player, 11, Paper)
	draw_circle(player, 9, Red)
	draw_circle(player, 4, Color("#ffe5aa"))
	draw_arc(player, 14, 0, TAU, 32, Red, 1.7, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#102628"))
	draw_rect(_paper, Paper)
	for j in 8:
		var x := _paper.position.x + _paper.size.x * j / 8.0
		draw_line(Vector2(x, _paper.position.y), Vector2(x, _paper.end.y), Color(Ink, .1))
	for j in 6:
		var y := _paper.position.y + _paper.size.y * j / 6.0
		draw_line(Vector2(_paper.position.x, y), Vector2(_paper.end.x, y), Color(Ink, .1))
	for j in 24:
		draw_rect(_paper.grow(-j), Color("#914c1a0a"), false, 1.2)
	draw_texture_rect(Fibres, _paper, true, Color(1, .9, .72, .09))
	_terrain()
	_roads()
	_places()
	for i in 3:
		draw_rect(_paper.grow(-2.0 - i*2), Color(Ink, .32), false)
	var bg := Color("#102628")
	draw_rect(Rect2(0,0,size.x,_paper.position.y),bg)
	draw_rect(Rect2(0,0,_paper.position.x,size.y),bg)
	draw_rect(Rect2(_paper.end.x,0,size.x-_paper.end.x,size.y),bg)
	draw_rect(Rect2(0,_paper.end.y,size.x,size.y-_paper.end.y),bg)
	draw_rect(_paper.grow(2), Gold, false, 1)
	var c := _paper.position + Vector2(44, 51)
	draw_arc(c, 17, 0, TAU, 48, Ink, 1, true)
	for i in 8:
		var p := Vector2.UP.rotated(i*PI*.25)
		var o := p.orthogonal()*4
		var end := c + p*(24 if i%2 == 0 else 14)
		draw_colored_polygon(PackedVector2Array([c-o,end,c+o]), Ink)
		draw_colored_polygon(PackedVector2Array([c-o,end,c]), Red)
	draw_string(Display, c + Vector2(-5,-26), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ink)
