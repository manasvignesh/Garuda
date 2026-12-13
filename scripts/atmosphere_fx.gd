class_name AtmosphereFX
extends Node2D

## World-space volumetric sunbeams (god rays), drifting atmospheric motes,
## storm lightning flashes, and dramatic expanding shockwave rings.

var _time: float = 0.0
var _ocean_blend: float = 0.0
var _storm_blend: float = 0.0
var _gorge_blend: float = 0.0
var _lightning_alpha: float = 0.0
var _lightning_timer: float = 3.2
var _lightning_x: float = 7500.0
var _motes: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []
var _debris_bursts: Array[Dictionary] = []
var _camera_ref: Camera2D = null


func _ready() -> void:
	z_index = 6
	for i in range(42):
		_motes.append({
			"offset_x": randf_range(-780.0, 780.0),
			"offset_y": randf_range(-420.0, 420.0),
			"size": randf_range(1.8, 4.4),
			"speed_x": randf_range(-18.0, 26.0),
			"speed_y": randf_range(-24.0, -7.0),
			"phase": randf_range(0.0, TAU),
		})


func set_camera(cam: Camera2D) -> void:
	_camera_ref = cam


func set_biome_weights(ocean_b: float, storm_b: float, gorge_b: float) -> void:
	_ocean_blend = ocean_b
	_storm_blend = storm_b
	_gorge_blend = gorge_b


func spawn_shockwave(world_pos: Vector2, color: Color = Color(1.0, 0.88, 0.42, 0.9), max_radius: float = 190.0, duration: float = 0.45) -> void:
	_shockwaves.append({
		"pos": world_pos,
		"color": color,
		"max_radius": max_radius,
		"age": 0.0,
		"duration": duration,
	})


func spawn_rock_shards(world_pos: Vector2, count: int = 14, color: Color = Color(0.68, 0.56, 0.42, 1.0)) -> void:
	for i in range(count):
		var ang := randf_range(-PI * 0.9, PI * 0.15)
		var spd := randf_range(160.0, 460.0)
		_debris_bursts.append({
			"pos": world_pos + Vector2(randf_range(-35.0, 35.0), randf_range(-55.0, 55.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"size": randf_range(6.0, 15.0),
			"rot": randf_range(0.0, TAU),
			"rot_spd": randf_range(-7.0, 7.0),
			"color": color.lerp(Color(0.98, 0.78, 0.34, 1.0), 0.35 if i % 3 == 0 else 0.0),
			"age": 0.0,
			"life": randf_range(0.75, 1.35),
		})


func trigger_lightning_flash(world_x: float = NAN) -> void:
	if GameState.reduced_effects:
		return
	_lightning_alpha = 0.85
	if not is_nan(world_x):
		_lightning_x = world_x


func _process(delta: float) -> void:
	_time += delta

	# Occasional storm lightning during Ocean Colossus battle
	if GameState.reduced_effects:
		_lightning_alpha = 0.0
	elif _storm_blend > 0.45:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(4.2, 8.5)
			_lightning_alpha = randf_range(0.45, 0.78)
			if _camera_ref != null:
				_lightning_x = _camera_ref.get_screen_center_position().x + randf_range(-360.0, 360.0)
	if _lightning_alpha > 0.0:
		_lightning_alpha = maxf(0.0, _lightning_alpha - delta * 2.8)

	# Update shockwaves
	var si := _shockwaves.size() - 1
	while si >= 0:
		_shockwaves[si]["age"] += delta
		if _shockwaves[si]["age"] >= _shockwaves[si]["duration"]:
			_shockwaves.remove_at(si)
		si -= 1

	# Update rock shards
	var di := _debris_bursts.size() - 1
	while di >= 0:
		var d: Dictionary = _debris_bursts[di]
		d["age"] += delta
		var vel: Vector2 = d["vel"]
		vel.y += 760.0 * delta
		d["vel"] = vel
		d["pos"] = (d["pos"] as Vector2) + vel * delta
		d["rot"] += float(d["rot_spd"]) * delta
		if d["age"] >= d["life"]:
			_debris_bursts.remove_at(di)
		di -= 1

	queue_redraw()


func _draw() -> void:
	var cam_center := _camera_ref.get_screen_center_position() if _camera_ref != null else Vector2(640.0, 360.0)
	var local_center := to_local(cam_center)

	# 1. Volumetric diagonal sunbeams / god rays (Dawn Homeland & Sunlit Mountain Gorge)
	var sun_strength := clampf((1.0 - _ocean_blend * 0.85) * (1.0 - _storm_blend) + _gorge_blend * 0.92, 0.0, 1.0)
	if sun_strength > 0.04:
		var ray_tint := Color(1.0, 0.90, 0.60, 0.055 * sun_strength).lerp(
			Color(1.0, 0.80, 0.44, 0.068 * sun_strength),
			_gorge_blend
		)
		for r in range(5):
			var sway := sin(_time * 0.32 + float(r) * 1.3) * 32.0
			var base_x := local_center.x - 560.0 + float(r) * 280.0 + sway - fmod(cam_center.x * 0.14, 280.0)
			var top_y := local_center.y - 460.0
			var bot_y := local_center.y + 420.0
			var w_top := 54.0 + float(r % 2) * 26.0
			var w_bot := 165.0 + float(r % 3) * 44.0
			var slant := 230.0
			var pulse := 0.72 + 0.28 * sin(_time * 0.65 + float(r) * 1.9)
			# Soft outer penumbra + warm luminous core
			var outer_poly := PackedVector2Array([
				Vector2(base_x - w_top * 0.82, top_y),
				Vector2(base_x + w_top * 0.82, top_y),
				Vector2(base_x + slant + w_bot * 0.82, bot_y),
				Vector2(base_x + slant - w_bot * 0.82, bot_y),
			])
			draw_colored_polygon(outer_poly, Color(ray_tint.r, ray_tint.g, ray_tint.b, ray_tint.a * 0.48 * pulse))
			var core_poly := PackedVector2Array([
				Vector2(base_x - w_top * 0.44, top_y),
				Vector2(base_x + w_top * 0.44, top_y),
				Vector2(base_x + slant + w_bot * 0.44, bot_y),
				Vector2(base_x + slant - w_bot * 0.44, bot_y),
			])
			draw_colored_polygon(core_poly, Color(ray_tint.r, ray_tint.g, ray_tint.b, ray_tint.a * 0.85 * pulse))

	# 2. Atmospheric drifting golden pollen / sea spray / canyon dust motes
	var mote_color := Color(1.0, 0.93, 0.68, 0.55)
	if _gorge_blend > 0.4:
		mote_color = Color(1.0, 0.84, 0.52, 0.52)
	elif _storm_blend > 0.4:
		mote_color = Color(0.75, 0.94, 0.98, 0.48)
	elif _ocean_blend > 0.4:
		mote_color = Color(0.95, 0.98, 1.0, 0.42)

	for m in _motes:
		var ox := fmod(float(m["offset_x"]) + _time * float(m["speed_x"]) + 1560.0, 1560.0) - 780.0
		var oy := fmod(float(m["offset_y"]) + _time * float(m["speed_y"]) + 840.0, 840.0) - 420.0
		var pos := local_center + Vector2(ox, oy)
		var twinkle := 0.45 + 0.55 * sin(_time * 2.4 + float(m["phase"]))
		var sz := float(m["size"])
		draw_circle(pos, sz * 2.2, Color(mote_color.r, mote_color.g, mote_color.b, mote_color.a * 0.20 * twinkle))
		draw_circle(pos, sz, Color(mote_color.r, mote_color.g, mote_color.b, mote_color.a * twinkle))

	# 3. Storm Lightning Bolt & Sky Flash
	if _lightning_alpha > 0.05:
		var lx := to_local(Vector2(_lightning_x, 0.0)).x
		var top_y := local_center.y - 420.0
		var bolt := PackedVector2Array([
			Vector2(lx, top_y),
			Vector2(lx - 26.0, top_y + 135.0),
			Vector2(lx + 14.0, top_y + 240.0),
			Vector2(lx - 32.0, top_y + 390.0),
			Vector2(lx + 8.0, top_y + 520.0),
		])
		draw_polyline(bolt, Color(0.72, 0.92, 1.0, _lightning_alpha * 0.55), 11.0, true)
		draw_polyline(bolt, Color(0.96, 0.99, 1.0, _lightning_alpha * 0.95), 3.5, true)
		draw_rect(Rect2(local_center - Vector2(960.0, 540.0), Vector2(1920.0, 1080.0)), Color(0.75, 0.90, 1.0, _lightning_alpha * 0.16))

	# 4. Expanding Shockwave Rings (soft, refined halo + delicate inner shimmer)
	for s in _shockwaves:
		var t: float = clampf(float(s["age"]) / float(s["duration"]), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var rad := lerpf(18.0, float(s["max_radius"]), ease_t)
		var col: Color = s["color"]
		var alpha := (1.0 - t) * (1.0 - t * 0.25) * col.a
		var p := to_local(s["pos"] as Vector2)
		draw_arc(p, rad, 0.0, TAU, 40, Color(col.r, col.g, col.b, alpha * 0.42), lerpf(10.0, 2.0, t), true)
		draw_arc(p, rad, 0.0, TAU, 40, Color(1.0, 0.97, 0.88, alpha * 0.85), lerpf(2.8, 0.7, t), true)

	# 5. Shattered Rock Shards
	for d in _debris_bursts:
		var t: float = clampf(float(d["age"]) / float(d["life"]), 0.0, 1.0)
		var p := to_local(d["pos"] as Vector2)
		var sz := float(d["size"]) * (1.0 - t * 0.45)
		var rot := float(d["rot"])
		var col: Color = d["color"]
		col.a = 1.0 - t
		var poly := PackedVector2Array([
			p + Vector2(-sz, -sz * 0.6).rotated(rot),
			p + Vector2(sz * 0.8, -sz * 0.9).rotated(rot),
			p + Vector2(sz, sz * 0.7).rotated(rot),
			p + Vector2(-sz * 0.6, sz).rotated(rot),
		])
		draw_colored_polygon(poly, col)
