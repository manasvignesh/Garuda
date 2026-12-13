class_name WindUpdraft
extends Area2D

@export var updraft_strength: float = 1150.0
@export var horizontal_drift: float = 0.0
@export var column_width: float = 130.0
@export var column_height: float = 440.0
@export var active: bool = true
@export var tint_color: Color = Color(0.88, 0.96, 1.0, 0.34)

var _time: float = 0.0
var _garuda_inside: Garuda = null
var _was_painted := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape is RectangleShape2D:
		var rect := shape_node.shape.duplicate() as RectangleShape2D
		rect.size = Vector2(column_width, column_height)
		shape_node.shape = rect


func _physics_process(delta: float) -> void:
	_time += delta
	var screen_x := get_global_transform_with_canvas().origin.x
	var paint := active and screen_x > -column_width and screen_x < get_viewport_rect().size.x + column_width
	if paint or _was_painted:
		queue_redraw()
	_was_painted = paint
	if active and is_instance_valid(_garuda_inside) and _garuda_inside.input_enabled:
		var local_x := absf(to_local(_garuda_inside.global_position).x)
		var edge := 1.0 - smoothstep(column_width * 0.28, column_width * 0.54, local_x)
		var lift_boost := 620.0 * smoothstep(-450.0, -340.0, _garuda_inside.velocity.y)
		_garuda_inside.apply_wind_force(Vector2(horizontal_drift, -updraft_strength - lift_boost) * edge)


func _on_body_entered(body: Node2D) -> void:
	if body is Garuda:
		_garuda_inside = body


func _on_body_exited(body: Node2D) -> void:
	if body == _garuda_inside:
		_garuda_inside = null


func _draw() -> void:
	if not _was_painted:
		return
	var half_w := column_width * 0.5
	var half_h := column_height * 0.5

	# 1. Soft, feathered organic air-column shimmer (no hard rectangular box!)
	for layer in range(3):
		var w_scale := 0.88 - float(layer) * 0.24
		var lw := half_w * w_scale
		var sway := sin(_time * 1.4 + float(layer) * 1.1) * 10.0
		var poly := PackedVector2Array()
		var steps := 10
		# Left edge going up
		for s in range(steps + 1):
			var frac := float(s) / float(steps)
			var yy := lerpf(half_h, -half_h, frac)
			var pinch := sin(frac * PI)
			var wave := sin(_time * 2.2 + frac * 4.2 + float(layer)) * 12.0 * pinch
			poly.append(Vector2(-lw * (0.45 + 0.55 * pinch) + sway * pinch + wave, yy))
		# Right edge going down
		for s in range(steps, -1, -1):
			var frac := float(s) / float(steps)
			var yy := lerpf(half_h, -half_h, frac)
			var pinch := sin(frac * PI)
			var wave := sin(_time * 2.2 + frac * 4.2 + float(layer)) * 12.0 * pinch
			poly.append(Vector2(lw * (0.45 + 0.55 * pinch) + sway * pinch + wave, yy))
		var base_a := tint_color.a * (0.065 + float(layer) * 0.032)
		draw_colored_polygon(poly, Color(tint_color.r, tint_color.g, tint_color.b, base_a))

	# 2. Flowing, tapered painterly air ribbons spiraling gently upward
	for i in range(6):
		var phase := fmod(_time * (1.15 + float(i % 3) * 0.16) + float(i) * 0.17, 1.0)
		var x_base := lerpf(-half_w * 0.62, half_w * 0.62, float(i) / 5.0)
		var y_bot := half_h + 24.0 - phase * (column_height + 48.0)
		var ribbon_len := 128.0 + float(i % 2) * 34.0
		var fade := sin(phase * PI)
		var segs := 10
		var prev_pt := Vector2.ZERO
		for s in range(segs + 1):
			var frac := float(s) / float(segs)
			var yy := y_bot - frac * ribbon_len
			var xx := x_base + sin(_time * 3.8 + float(i) * 1.9 + frac * 4.6) * (15.0 + float(i % 2) * 5.0)
			var cur_pt := Vector2(xx, yy)
			if s > 0:
				var taper := sin(frac * PI)
				var alpha := clampf(fade * taper * tint_color.a * 1.55, 0.0, 0.72)
				var outer_w := 1.4 + taper * 3.6
				var core_w := 0.8 + taper * 1.4
				draw_line(prev_pt, cur_pt, Color(tint_color.r, tint_color.g, tint_color.b, alpha * 0.52), outer_w, true)
				draw_line(prev_pt, cur_pt, Color(1.0, 0.99, 0.94, alpha * 0.88), core_w, true)
			prev_pt = cur_pt

	# 3. Delicate rising air motes & fluttering sunlit petals
	for j in range(10):
		var p2 := fmod(_time * (0.95 + float(j % 3) * 0.14) + float(j) * 0.11, 1.0)
		var mx := sin(float(j) * 2.4 + _time * 2.2 + p2 * 3.0) * (half_w * 0.62)
		var my := half_h - p2 * column_height
		var a2 := sin(p2 * PI) * 0.70
		if j % 3 == 0:
			# Tiny tilted fluttering leaf/petal streak
			var ang := _time * 3.5 + float(j) * 1.3
			var d := Vector2(cos(ang), sin(ang)) * 4.8
			draw_line(Vector2(mx, my) - d, Vector2(mx, my) + d, Color(1.0, 0.95, 0.78, a2 * 0.9), 2.2, true)
		else:
			draw_circle(Vector2(mx, my), 4.2, Color(tint_color.r, tint_color.g, tint_color.b, a2 * 0.25))
			draw_circle(Vector2(mx, my), 2.1, Color(1.0, 0.98, 0.90, a2))
