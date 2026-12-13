class_name StormMistGate
extends Area2D

signal dispersed

@export var gate_height: float = 240.0
var is_dispersed: bool = false
var _time: float = 0.0
var _disperse_alpha: float = 1.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if is_dispersed and _disperse_alpha > 0.0:
		_disperse_alpha = maxf(0.0, _disperse_alpha - delta * 2.2)
	queue_redraw()


func reset_mist() -> void:
	is_dispersed = false
	_disperse_alpha = 1.0


func try_disperse(origin: Vector2, direction: Vector2) -> bool:
	if is_dispersed:
		return false
	var to_gate := global_position - origin
	if to_gate.length() < 360.0 and to_gate.normalized().dot(direction) > 0.25:
		is_dispersed = true
		AudioManager.play_sfx("pickup", -2.0, 1.15)
		dispersed.emit()
		var garuda := get_tree().get_first_node_in_group("player") as Garuda
		if garuda != null:
			garuda.velocity.x += 260.0
			garuda.velocity.y = minf(garuda.velocity.y, -180.0)
		return true
	return false


func _on_body_entered(body: Node2D) -> void:
	if not is_dispersed and body is Garuda:
		# Gentle pushback until scattered with Tempest Wings!
		var g := body as Garuda
		g.velocity.x = minf(g.velocity.x, -120.0)


func _draw() -> void:
	if _disperse_alpha <= 0.02:
		return
	var half_h := gate_height * 0.5
	for i in range(6):
		var y := lerpf(-half_h, half_h, float(i) / 5.0)
		var x := sin(_time * 2.8 + i * 1.1) * 18.0
		var r := (38.0 + sin(_time * 3.0 + i) * 8.0) * (1.0 + (1.0 - _disperse_alpha) * 0.8)
		var col := Color(0.58, 0.72, 0.78, 0.52 * _disperse_alpha)
		draw_circle(Vector2(x, y), r, col)
		draw_arc(Vector2(x, y), r * 0.78, _time * 2.0 + i, _time * 2.0 + i + PI, 12, Color(0.95, 0.88, 0.62, 0.65 * _disperse_alpha), 2.5, true)
