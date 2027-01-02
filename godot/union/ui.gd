extends Control
## One-way view of expedition state. All choices, including navigation, belong to
## the caller. Only map inspection and scrolling are local to this control.

signal action(id: String)

const Book = preload("res://union/ui/chart.gd")
const Face = preload("res://art/fonts/PT_Serif-Web-Regular.ttf")
const Display = preload("res://art/fonts/Kurale-Regular.ttf")
const Italic = preload("res://art/fonts/PT_Serif-Web-Italic.ttf")
const GOLD := Color("#ebc785")
const WHITE := Color("#fff2d3")
const INK := Color("#11282c")
const BRASS := Color("#ad8b53")
const EDGE := 20.0
const GAP := 6.0

var _view := {}
var _area := Rect2()
var _toolbar := Rect2()
var _clock := ""
var _stats := ""
var _left: Label
var _right: Label
var _card := Rect2()
var _title_height := 0.0
var _map: Control


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_resize_view)


func _resize_view() -> void:
	if not _view.is_empty():
		render.call_deferred(_view)


func _box(bg: Color, border: Color, radius := 4, margin := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(1)
	b.set_corner_radius_all(radius)
	b.content_margin_left = margin
	b.content_margin_right = margin
	b.content_margin_top = 5
	b.content_margin_bottom = 5
	return b


func _label(parent: Node, value: String, font: Font, px: int, color: Color) -> Label:
	var t := Label.new()
	t.text = value
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", px)
	t.add_theme_color_override("font_color", color)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _button(parent: Node, id: String, caption: String, px: int, wide: bool) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Face)
	b.add_theme_font_size_override("font_size", px)
	var margin := 13 if wide else 12
	var hot := id in ["attack", "join", "intervene", "follow", "interact"]
	var normal := Color("#533622") if hot else Color("#1d3838")
	b.add_theme_stylebox_override("normal", _box(normal, GOLD if hot else Color("#83724e"), 4, margin))
	b.add_theme_stylebox_override("hover", _box(Color("#36514a"), GOLD, 4, margin))
	b.add_theme_stylebox_override("pressed", _box(Color("#8f5a39"), WHITE, 4, margin))
	b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD, 4, margin))
	b.add_theme_color_override("font_color", WHITE)
	b.add_theme_color_override("font_hover_color", Color("#ffe0a2"))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.custom_minimum_size.y = 38.0
	if wide:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(_send.bind(id))
	parent.add_child(b)
	return b


func _send(id: String) -> void:
	action.emit(id)


func render(s: Dictionary) -> void:
	_view = s
	_left = null
	_right = null
	_map = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_area = Rect2(Vector2(EDGE, EDGE), size - Vector2.ONE * EDGE * 2.0)
	_card = Rect2()
	_toolbar = Rect2()
	var layout: String = s.get("layout", "none")
	mouse_filter = MOUSE_FILTER_IGNORE if layout == "none" else MOUSE_FILTER_STOP
	if layout == "map":
		_map = Book.new()
		add_child(_map)
		_map.open(s)
		_map.close.connect(_send.bind("back"))
		queue_redraw()
		return
	if s.get("hud", true):
		_left = _label(self, _clock, Display, 19, GOLD)
		_right = _label(self, _stats, Face, 17, WHITE)
		_left.position = _area.position + Vector2(50, 0)
		var w := floorf(_area.size.x * .46)
		_left.size = Vector2(w - 56, 42)
		_right.position = _area.position + Vector2(w, 0)
		_right.size = Vector2(_area.size.x - w - 18, 42)
		_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for label: Label in [_left, _right]:
			label.clip_text = true
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status(_clock, _stats)
		_area.position.y += 54
		_area.size.y -= 54
	_draw_actions(s.get("buttons", []), s.get("hint", ""))
	if layout in ["center", "panel"]:
		_make_panel(s, layout == "center")
	queue_redraw()


func status(line: String, stats: String) -> void:
	_clock = line
	_stats = stats
	if _left == null:
		return
	if _left.text != line:
		_left.text = line
	if _right.text != stats:
		_right.text = stats
	_fit(_left, Display, 19)
	_fit(_right, Face, 17)


func _fit(t: Label, font: Font, px: int) -> void:
	var target := px
	while target > 12 and font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, target).x > t.size.x:
		target -= 1
	if target != t.get_theme_font_size("font_size"):
		t.add_theme_font_size_override("font_size", target)


func _draw_actions(actions: Array, hint: String) -> void:
	if actions.is_empty() and hint.is_empty():
		return
	var available := _area.size.x - 20
	var rows := []
	var row := []
	var widths := []
	var width := 0.0
	var total := 0.0
	for pair in actions:
		total += Face.get_string_size(str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30
	var px := 15 if total > available else 17
	for pair in actions:
		var b := _button(self, str(pair[0]), str(pair[1]), px, false)
		var bw := b.get_combined_minimum_size().x
		if not row.is_empty() and width + bw > available:
			rows.append(row)
			widths.append(width - GAP)
			row = []
			width = 0.0
		row.append(b)
		width += bw + GAP
	if not row.is_empty():
		rows.append(row)
		widths.append(width - GAP)
	var y := _area.end.y - rows.size() * 44 - 3
	var max_width := 0.0
	for i in rows.size():
		var x: float = (size.x - widths[i]) * 0.5
		max_width = maxf(max_width, widths[i])
		for b: Button in rows[i]:
			b.position = Vector2(floorf(x), y)
			b.size = b.get_combined_minimum_size()
			x += b.size.x + GAP
		y += 44
	var height := rows.size() * 44.0 + 12
	if not hint.is_empty():
		var h := _label(self, hint, Italic, 17, Color("#f3d99f"))
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		max_width = maxf(max_width, minf(available, Italic.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 10))
		h.size.x = max_width
		var hh := _height(hint, Italic, 17, max_width)
		height += hh + 7
		h.position = Vector2((size.x - max_width) * .5, _area.end.y - height + 7)
	_toolbar = Rect2((size.x - max_width) * .5 - 9, _area.end.y - height, max_width + 18, height)
	_area.size.y -= height + 10


func _height(value: String, font: Font, px: int, width: float, spacing := 3) -> float:
	var h := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, px).y
	var lines := maxi(1, roundi(h / font.get_height(px)))
	return ceilf(h) + spacing * (lines-1)


func _make_panel(s: Dictionary, center: bool) -> void:
	var w := minf(_area.size.x, clampf(size.x * (.5 if center else .4), 450, 660 if center else 560))
	var inner := w - 52.0
	var h := 22.0
	var x := (size.x - w) * .5 if center else EDGE
	var portrait: String = s.get("portrait", "")
	var thumb: TextureRect
	if not portrait.is_empty() and ResourceLoader.exists(portrait):
		thumb = TextureRect.new()
		thumb.texture = load(portrait)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.size = Vector2(74, 74)
		add_child(thumb)
	var header := []
	for key in ["subtitle", "title"]:
		var txt: String = s.get(key, "")
		if txt.is_empty():
			continue
		var small: bool = key == "subtitle"
		var t := _label(self, txt.to_upper() if small else txt, Face if small else Display, 14 if small else 33, GOLD if small else WHITE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size.x = inner - (82 if thumb != null else 0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center and thumb == null else HORIZONTAL_ALIGNMENT_LEFT
		t.position.y = h
		h += _height(t.text, Face if small else Display, 14 if small else 33, t.size.x) + 3
		header.append(t)
	_title_height = maxf(h + 8, 104 if thumb != null else 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(GAP))
	scroll.add_child(stack)
	var required := 0.0
	var body: String = s.get("body", "")
	if not body.is_empty():
		var text := _label(stack, body, Face, 18, Color("#efe6d2"))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_constant_override("line_spacing", 4)
		text.size.x = inner
		required += _height(body, Face, 18, inner, 4) + 16
		var spacer := Control.new()
		spacer.custom_minimum_size.y = 5
		stack.add_child(spacer)
	for pair in s.get("choices", []):
		var b := _button(stack, str(pair[0]), str(pair[1]), 17, true)
		b.size.x = inner
		required += maxf(38.0, 10 + _height(b.text, Face, 17, inner - 26)) + GAP
	h = minf(_area.size.y, _title_height + 16 + required + 29)
	var y := floorf(_area.position.y + (_area.size.y - h) * .5)
	_card = Rect2(x, y, w, h)
	for t: Label in header:
		t.position += Vector2(x + 26, y)
	if thumb != null:
		thumb.position = Vector2(x+w-98, y+17)
	scroll.position = Vector2(x + 26, y + _title_height + 16)
	scroll.size = Vector2(inner, maxf(28, h - _title_height - 38))


func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2.UP*r, c + Vector2.RIGHT*r, c + Vector2.DOWN*r, c + Vector2.LEFT*r]), color)


func _plate(rect: Rect2, fancy: bool) -> void:
	var box := _box(Color("#102326f5"), BRASS, 7)
	box.shadow_size = 11
	box.shadow_offset = Vector2(0, 4)
	box.shadow_color = Color(0, 0, 0, .42)
	draw_style_box(box, rect)
	if not fancy:
		return
	var frame := rect.grow(-6)
	draw_rect(frame, Color(BRASS, .46), false, 1.0)
	for x in [frame.position.x, frame.end.x]:
		for y in [frame.position.y, frame.end.y]:
			_diamond(Vector2(x, y), 4, GOLD)
	var p := Vector2(frame.get_center().x, rect.position.y + _title_height)
	draw_line(Vector2(frame.position.x + 15, p.y), p - Vector2(12, 0), BRASS)
	draw_line(p + Vector2(12, 0), Vector2(frame.end.x - 15, p.y), BRASS)
	_diamond(p, 5, GOLD)


func _draw() -> void:
	if _map != null:
		return
	if _view.get("layout", "") == "center":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, .07, .09, .38))
	if _left:
		_plate(Rect2(EDGE, EDGE, size.x - EDGE*2, 42), false)
		var c := Vector2(EDGE + 26, EDGE + 21)
		draw_arc(c, 10, 0, TAU, 32, BRASS, 1, true)
		for i in 4:
			var p := Vector2.UP.rotated(i * PI / 2)
			var o := p.orthogonal() * 3
			draw_colored_polygon(PackedVector2Array([c - o, c + p * 15, c + o]), GOLD)
		_diamond(c, 4, INK)
	if _toolbar.has_area():
		_plate(_toolbar, false)
	if _card.has_area():
		_plate(_card, true)
