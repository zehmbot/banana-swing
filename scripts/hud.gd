class_name Hud
extends CanvasLayer
## The banana count, the two buttons and the start, pause and end panels.

signal pause_pressed
signal sound_pressed

const FONT: FontFile = preload("res://fonts/fredoka.woff2")
## Small windows are not shrunk below this share of the design size, while the panel still fits.
const SMALLEST_SCALE := 0.65
const PANEL_ROOM := Vector2(600, 500)

var _count: Label
var _side: CenterContainer
var _panel: PanelContainer
var _title: Label
var _lines: Label
var _pause: Button
var _sound: Button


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

	_side = CenterContainer.new()
	_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_side)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _cream(28, 24))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	_title = _label(52)
	column.add_child(_title)
	_lines = _label(30)
	column.add_child(_lines)

	_pause = _button(root, Control.PRESET_TOP_LEFT, pause_pressed)
	_sound = _button(root, Control.PRESET_TOP_RIGHT, sound_pressed)
	_sound.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	show_muted(false)

	get_window().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var window := get_window()
	var size := Vector2(window.size)
	var design := Vector2(window.content_scale_size)
	var scale_now := minf(size.x / design.x, size.y / design.y)
	var readable := minf(SMALLEST_SCALE, minf(size.x / PANEL_ROOM.x, size.y / PANEL_ROOM.y))
	window.content_scale_factor = maxf(1.0, readable / scale_now)
	# The panel stands beside the monkey in a wide window and below him in a narrow one.
	var wide := size.aspect() >= 1.4
	_side.anchor_left = 0.52 if wide else 0.0
	_side.anchor_top = 0.0 if wide else 0.55


func _label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Palette.DARK_PLUM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## A button that never takes the keyboard, so the space bar stays with the monkey.
func _button(parent: Control, corner: Control.LayoutPreset, pressed: Signal) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 28)
	for colour: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(colour, Palette.DARK_PLUM)
	button.add_theme_stylebox_override("normal", _cream(24, 10))
	button.add_theme_stylebox_override("hover", _cream(24, 10, Palette.CREAM.lightened(0.5)))
	button.add_theme_stylebox_override("pressed", _cream(24, 10, Palette.TAN))
	parent.add_child(button)
	button.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 16)
	button.pressed.connect(pressed.emit)
	return button


func _cream(corner: int, pad: int, colour := Palette.CREAM) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(corner)
	box.set_content_margin_all(pad)
	box.content_margin_left = pad + 24
	box.content_margin_right = pad + 24
	box.shadow_color = Color(Palette.DARK_PLUM, 0.3)
	box.shadow_size = 10
	return box


func show_start(best: int) -> void:
	_show_panel("Banana Swing", "Hold to swing, let go to fly\nSpace bar or mouse button\nBest: %d" % best)
	_count.visible = false
	_pause.visible = false


func show_play() -> void:
	_count.visible = true
	_panel.visible = false
	_pause.visible = true
	_pause.text = "Pause"


func show_pause() -> void:
	_show_panel("Paused", "Press P or Escape,\nor the Continue button")
	_pause.text = "Continue"


func show_end(score: int, best: int, new_best: bool) -> void:
	var title := "%d %s" % [score, "banana" if score == 1 else "bananas"]
	_show_panel(title, "%s: %d\nPress to try again" % ["New best" if new_best else "Best", best])
	_count.visible = false
	_pause.visible = false


func show_muted(muted: bool) -> void:
	_sound.text = "Sound off" if muted else "Sound on"


func _show_panel(title: String, lines: String) -> void:
	_panel.visible = true
	_title.text = title
	_lines.text = lines


func set_score(score: int) -> void:
	var text := str(score)
	if _count.text == text:
		return
	_count.text = text
	_count.pivot_offset = _count.size / 2.0
	_count.scale = Vector2.ONE * 1.25
	create_tween().tween_property(_count, "scale", Vector2.ONE, 0.2)
