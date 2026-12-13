extends CanvasLayer

const KEY_ACTIONS := {
	"Space": &"flap", "Shift": &"dive", "X": &"tempest_gust",
	"F": &"journey_interact", "C": &"precision_form",
}
const RADIUS := 43.0

var _buttons: Dictionary = {}
var _bindings: Dictionary = {}


class FlightButton extends TouchScreenButton:
	var caption := ""

	func _draw() -> void:
		var radius := 43.0
		var fill := Color(0.09, 0.07, 0.09, 0.80)
		if is_pressed():
			fill = Color(0.41, 0.28, 0.12, 0.94)
		draw_circle(Vector2(0, 3), radius + 2.0, Color(0.0, 0.0, 0.0, 0.40), true, -1, true)
		draw_circle(Vector2.ZERO, radius, fill, true, -1, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color("#dfb97a"), 2.0, true)
		var font := ThemeDB.fallback_font
		var font_size := 23
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(-width * 0.5, 8), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff0ce"))


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_position_buttons)


func set_controls(bindings: Dictionary) -> void:
	if _bindings == bindings:
		return
	clear_controls()
	_bindings = bindings.duplicate(true)
	if bindings.get("dpad", false):
		_add_button("left", &"move_left", "‹")
		_add_button("right", &"move_right", "›")
	for slot in ["a", "b", "x", "y"]:
		if not bindings.has(slot):
			continue
		var binding: Dictionary = bindings[slot]
		var action_name: StringName = KEY_ACTIONS.get(binding.get("key", ""), &"")
		if not action_name.is_empty():
			_add_button(slot, action_name, binding.get("label", ""))
	_position_buttons()


func clear_controls() -> void:
	_bindings.clear()
	for button: FlightButton in _buttons.values():
		if button.is_pressed():
			Input.action_release(button.action)
		remove_child(button)
		button.queue_free()
	_buttons.clear()


func _add_button(slot: String, action_name: StringName, caption: String) -> void:
	var button := FlightButton.new()
	var hit_area := CircleShape2D.new()
	hit_area.radius = RADIUS + 6.0
	button.shape = hit_area
	button.shape_centered = false
	button.passby_press = slot == "left" or slot == "right"
	button.action = action_name
	button.caption = caption
	button.pressed.connect(button.queue_redraw)
	button.released.connect(button.queue_redraw)
	_buttons[slot] = button
	add_child(button)


func _position_buttons() -> void:
	var board := get_viewport().get_visible_rect().size
	var outer := 74.0
	var bottom := board.y - 68.0
	var inner := 99.0
	var positions := {
		"left": Vector2(outer, bottom),
		"right": Vector2(outer + inner, bottom),
		"a": Vector2(board.x - outer, bottom),
		"b": Vector2(board.x - outer - inner, bottom),
		"x": Vector2(board.x - outer, bottom - inner),
		"y": Vector2(board.x - outer - inner, bottom - inner),
	}
	for slot: String in _buttons:
		_buttons[slot].position = positions[slot]
