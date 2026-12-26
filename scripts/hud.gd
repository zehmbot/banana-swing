class_name Hud
extends CanvasLayer
## The banana count and the start and end panels.

const FONT: FontFile = preload("res://fonts/fredoka.woff2")

var _count: Label
var _panel: PanelContainer
var _title: Label
var _lines: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 16
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	_count = _label(64)
	_count.add_theme_stylebox_override("normal", _cream(40, 4))
	_count.custom_minimum_size.x = 160
	top.add_child(_count)

	var side := CenterContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.anchor_left = 0.52
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(side)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _cream(28, 24))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_panel)
	var column := VBoxContainer.new()
	_panel.add_child(column)
	_title = _label(52)
	column.add_child(_title)
	_lines = _label(30)
	column.add_child(_lines)


func _label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Palette.DARK_PLUM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _cream(corner: int, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CREAM
	box.set_corner_radius_all(corner)
	box.set_content_margin_all(pad)
	box.content_margin_left = pad + 24
	box.content_margin_right = pad + 24
	box.shadow_color = Color(Palette.DARK_PLUM, 0.3)
	box.shadow_size = 10
	return box


func show_start() -> void:
	_count.visible = false
	_panel.visible = true
	_title.text = "Banana Swing"
	_lines.text = "Hold to swing, let go to fly\nSpace bar or mouse button"


func show_play() -> void:
	_count.visible = true
	_panel.visible = false


func show_end(score: int) -> void:
	_count.visible = false
	_panel.visible = true
	_title.text = "%d %s" % [score, "banana" if score == 1 else "bananas"]
	_lines.text = "Press to try again"


func set_score(score: int) -> void:
	var text := str(score)
	if _count.text == text:
		return
	_count.text = text
	_count.pivot_offset = _count.size / 2.0
	_count.scale = Vector2.ONE * 1.25
	create_tween().tween_property(_count, "scale", Vector2.ONE, 0.2)
