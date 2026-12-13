class_name Garuda
extends CharacterBody2D

signal health_changed(current: int, max_hp: int)
signal died
signal tempest_gust_fired(origin: Vector2, direction: Vector2)
signal tempest_readiness_changed(ready_to_cast: bool)
signal motion_advanced(delta: float)
signal relocated
signal momentum_changed(ratio: float, charged: bool)
signal momentum_surge_triggered(origin: Vector2, direction: Vector2)

@export var max_health: int = 5
@export var flap_impulse: float = -350.0
@export var air_accel: float = 1230.0
@export var max_cruise_speed: float = 435.0
@export var max_dive_speed: float = 890.0
@export var gravity_normal: float = 760.0
@export var gravity_glide: float = 480.0
@export var dive_gravity: float = 1440.0
@export var walk_speed: float = 215.0
@export var tempest_cooldown_time: float = 1.05

const SHEET_COLS := 6
const SHEET_ROWS := 5
const FRAME_SIZE := 453
const FLAP_FRAMES: Array[int] = [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]
const GLIDE_FRAME := 15
const DIVE_FRAME := 12
const PERCH_FRAME := 16
const CLIMB_SPEED := 285.0
const GLIDE_FALL_SPEED := 146.0
const AIR_BRAKE := 1450.0
const FLAP_INTERVAL := 0.34
const CelestialArt = preload("res://scripts/celestial_art.gd")
const RESIDENT_TEXTURES := [
	preload("res://assets/sprites/sailor.png"),
	preload("res://assets/sprites/sage.png"),
	preload("res://assets/sprites/dhara_guide.png"),
]

var health: int = 5
var facing: int = 1
var input_enabled: bool = true
var cutscene_walk_target_x: float = NAN
var momentum: float = 0.0 # 0.0 to 1.0
var is_diving: bool = false
var is_gliding: bool = false
var dive_strike_active: bool = false
var external_wind: Vector2 = Vector2.ZERO
var tempest_cooldown: float = 0.0
var steady_tempest: bool = false
var invuln_timer: float = 0.0
var _damage_blink_timer: float = 0.0
var _flap_anim_timer: float = 0.0
var _flap_anim_idx: int = 0
var _flap_burst_timer: float = 0.0
var _flap_beat_timer := 0.0
var _dive_sfx_cooldown: float = 0.0
var _hover_time: float = 0.0
var _base_scale: float = 0.35
var _cloth_points: PackedVector2Array = PackedVector2Array()
var _cloth_prev: PackedVector2Array = PackedVector2Array()
var _cloth_render_prev := PackedVector2Array()
var _feather_sparks: Array[Dictionary] = []
var carrying_passenger: String = ""
var precision_enabled := false
var in_precision_form := false
var carry_trained := false
var _cloth_glow_timer: float = 0.0
var _carried_sprite: Sprite2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var cloth_line: Line2D = $RedCloth
@onready var cloth_trim: Line2D = $RedClothTrim
@onready var momentum_aura: GPUParticles2D = $MomentumAura
@onready var gust_particles: GPUParticles2D = $GustParticles
@onready var hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	health = max_health
	_setup_spritesheet()
	_setup_particle_textures()
	_setup_cloth_curves()
	_init_cloth()
	_carried_sprite = Sprite2D.new()
	_carried_sprite.name = "CarriedPassenger"
	_carried_sprite.visible = false
	_carried_sprite.z_index = -1
	add_child(_carried_sprite)
	health_changed.emit(health, max_health)
	GameState.player_health_changed.emit(health, max_health)


func _setup_particle_textures() -> void:
	# Soft luminous radial orb texture so GPUParticles2D never renders flat squares
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.96, 0.86, 0.55),
		Color(1.0, 0.90, 0.70, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.width = 24
	rtex.height = 24
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	if momentum_aura != null:
		momentum_aura.texture = rtex
	if gust_particles != null:
		gust_particles.texture = rtex


func _setup_spritesheet() -> void:
	var tex: Texture2D = load("res://assets/sprites/garuda_fly_sheet_6x5.png")
	if tex != null:
		sprite.texture = tex
		sprite.hframes = SHEET_COLS
		sprite.vframes = SHEET_ROWS
		sprite.frame = PERCH_FRAME
		sprite.scale = Vector2(_base_scale, _base_scale)


func _setup_cloth_curves() -> void:
	# Graceful taper from shoulder to trailing tip
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.95))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(0.82, 0.62))
	c.add_point(Vector2(1.0, 0.16))
	cloth_line.width_curve = c
	cloth_trim.width_curve = c


func _init_cloth() -> void:
	_cloth_points.clear()
	_cloth_prev.clear()
	for i in range(16):
		var p := global_position + Vector2(-i * 6.5 * facing, -12.0 + i * 1.1)
		_cloth_points.append(p)
		_cloth_prev.append(p)
	cloth_line.top_level = true
	cloth_trim.top_level = true
	_cloth_render_prev = _cloth_points.duplicate()
	cloth_line.points = _cloth_points
	cloth_trim.points = _cloth_points


func set_carrying_passenger(passenger_id: String) -> void:
	carrying_passenger = passenger_id
	if _carried_sprite == null:
		return
	if passenger_id == "sailor":
		_carried_sprite.texture = load("res://assets/sprites/sailor.png")
		_carried_sprite.scale = Vector2(0.30, 0.30)
		_carried_sprite.visible = true
	elif passenger_id == "dhara":
		_carried_sprite.texture = load("res://assets/sprites/dhara_guide.png")
		_carried_sprite.scale = Vector2(0.38, 0.38)
		_carried_sprite.visible = true
	elif passenger_id in ["water", "amrita"]:
		_carried_sprite.texture = CelestialArt.texture(CelestialArt.POT)
		_carried_sprite.scale = Vector2(0.075, 0.075)
		_carried_sprite.modulate = Color("#a9d8e6")
		_carried_sprite.visible = true
	elif passenger_id.begins_with("resident_"):
		var index := clampi(int(passenger_id.get_slice("_", 1)), 0, RESIDENT_TEXTURES.size() - 1)
		_carried_sprite.texture = RESIDENT_TEXTURES[index]
		_carried_sprite.scale = Vector2(0.28, 0.28)
		_carried_sprite.visible = true
	else:
		_carried_sprite.visible = false
	if passenger_id != "water":
		_carried_sprite.modulate = Color.WHITE


func trigger_cloth_adjust_effect() -> void:
	_cloth_glow_timer = 1.6
	_spawn_feathers(6, 0.85)


func reset_for_checkpoint(spawn_pos: Vector2) -> void:
	relocate(spawn_pos)
	velocity = Vector2.ZERO
	health = max_health
	momentum = 0.0
	is_diving = false
	is_gliding = false
	dive_strike_active = false
	in_precision_form = false
	external_wind = Vector2.ZERO
	invuln_timer = 1.0
	_damage_blink_timer = 0.0 # Never flicker on clean spawn or cutscene!
	_flap_beat_timer = 0.0
	tempest_cooldown = 0.0
	tempest_readiness_changed.emit(true)
	input_enabled = true
	set_carrying_passenger("")
	sprite.modulate = Color.WHITE
	_init_cloth()
	health_changed.emit(health, max_health)
	GameState.player_health_changed.emit(health, max_health)


func relocate(point: Vector2) -> void:
	global_position = point
	reset_physics_interpolation()
	_init_cloth()
	relocated.emit()


func heal_full() -> void:
	health = max_health
	health_changed.emit(health, max_health)
	GameState.player_health_changed.emit(health, max_health)


func _spawn_feathers(count: int, speed_scale: float = 1.0) -> void:
	for i in range(count):
		_feather_sparks.append({
			"pos": global_position + Vector2(randf_range(-18.0, 18.0), randf_range(-12.0, 12.0)),
			"vel": Vector2(-facing * randf_range(40.0, 130.0) * speed_scale, randf_range(-30.0, 70.0)),
			"rot": randf_range(0.0, TAU),
			"rot_spd": randf_range(-5.0, 5.0),
			"age": 0.0,
			"life": randf_range(0.45, 0.85),
			"gold": i % 2 == 0,
		})


func _physics_process(delta: float) -> void:
	_hover_time += delta
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	if _damage_blink_timer > 0.0:
		_damage_blink_timer = maxf(0.0, _damage_blink_timer - delta)
		sprite.modulate.a = 0.52 if int(_damage_blink_timer * 18.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0

	if tempest_cooldown > 0.0:
		tempest_cooldown = maxf(0.0, tempest_cooldown - delta)
		if tempest_cooldown == 0.0:
			tempest_readiness_changed.emit(true)
	if _dive_sfx_cooldown > 0.0:
		_dive_sfx_cooldown = maxf(0.0, _dive_sfx_cooldown - delta)
	if _flap_burst_timer > 0.0:
		_flap_burst_timer = maxf(0.0, _flap_burst_timer - delta)
	if _cloth_glow_timer > 0.0:
		_cloth_glow_timer = maxf(0.0, _cloth_glow_timer - delta)

	_update_feathers(delta)

	if not input_enabled:
		_flap_beat_timer = 0.0
		is_diving = false
		is_gliding = false
		dive_strike_active = false
		_process_cutscene_motion(delta)
		_update_visuals(delta)
		_update_cloth(delta)
		queue_redraw()
		motion_advanced.emit(delta)
		return

	var move_x := Input.get_axis("move_left", "move_right")
	if absf(move_x) > 0.12:
		facing = 1 if move_x > 0.0 else -1

	var flap_held := Input.is_action_pressed("flap")
	var dive_held := Input.is_action_pressed("dive")
	in_precision_form = precision_enabled and Input.is_action_pressed("precision_form")

	var carrying := carrying_passenger != ""
	var carry_flap_mult := (0.91 if carry_trained else 0.84) if carrying else 1.0
	var carry_grav_mult := (1.20 if carry_trained else 1.32) if carrying else 1.0
	var carry_speed_mult := (0.88 if carry_trained else 0.82) if carrying else 1.0
	var precision_speed := 0.68 if in_precision_form else 1.0
	if in_precision_form:
		carry_speed_mult *= precision_speed

	# Tempest Wings directional gust
	if GameState.has_tempest_wings and tempest_cooldown <= 0.0 and Input.is_action_just_pressed("tempest_gust"):
		_trigger_tempest_wings(move_x, dive_held, flap_held)

	var on_floor := is_on_floor()
	var was_diving := is_diving
	is_diving = dive_held and not on_floor
	var climbing := flap_held and not dive_held
	is_gliding = not on_floor and not is_diving and not climbing
	if on_floor and not climbing:
		is_diving = false
		velocity.x = move_toward(velocity.x, move_x * walk_speed * carry_speed_mult, 1150.0 * delta)
		velocity.y += gravity_normal * delta
		momentum = move_toward(momentum, 0.0, 1.4 * delta)
		_flap_beat_timer = 0.0
	else:
		var cruise := max_cruise_speed * carry_speed_mult
		if is_diving:
			velocity.y += dive_gravity * carry_grav_mult * delta
			_steer(move_x, (cruise + 175.0) * move_x, delta)
			var speed_ratio := clampf((velocity.length() - 240.0) / 460.0, 0.0, 1.0)
			momentum = move_toward(momentum, maxf(speed_ratio, 0.38), (1.8 if GameState.has_momentum_strike else 1.55) * delta)
			if momentum > 0.48 and _dive_sfx_cooldown <= 0.0:
				AudioManager.play_sfx("dive_whoosh", -5.5, randf_range(0.96, 1.14))
				_spawn_feathers(3, 1.4)
				_dive_sfx_cooldown = 0.55
		else:
			var cruise_bonus := momentum * (175.0 if GameState.has_momentum_strike else 130.0)
			_steer(move_x, (cruise + cruise_bonus) * move_x, delta)
			if climbing:
				var pull_up := was_diving or Input.is_action_just_pressed("flap") or on_floor
				if pull_up:
					var lift_bonus := momentum * (180.0 if GameState.has_momentum_strike else 115.0)
					if on_floor or was_diving:
						velocity.y = minf(velocity.y, (flap_impulse * carry_flap_mult - lift_bonus) * precision_speed)
					_flap_beat_timer = 0.0
					_flap_anim_timer = 0.0
					_flap_anim_idx = 0
					if was_diving and momentum >= 0.55:
						momentum_surge_triggered.emit(global_position, velocity.normalized())
				var climb := -CLIMB_SPEED * carry_flap_mult * precision_speed
				velocity.y = move_toward(velocity.y, climb, (3100.0 if velocity.y > 0.0 else 1250.0) * delta)
				_play_flap_beat(delta, carrying)
			else:
				var fall_speed := GLIDE_FALL_SPEED * carry_grav_mult * precision_speed
				var glide_accel := gravity_glide
				if velocity.y > fall_speed:
					glide_accel = 2250.0
				elif velocity.y < 0.0:
					glide_accel = gravity_normal
				velocity.y = move_toward(velocity.y, fall_speed, glide_accel * delta)
				_flap_beat_timer = 0.0
			momentum = move_toward(momentum, 0.0, 0.58 * delta)

		if is_diving:
			_flap_beat_timer = 0.0
		velocity += external_wind * delta
		if is_diving and velocity.length() > max_dive_speed:
			velocity = velocity.normalized() * max_dive_speed
		velocity.y = clampf(velocity.y, -700.0, 820.0)

	# Dive / Momentum Strike active threshold
	var strike_threshold := 0.48 if GameState.has_momentum_strike else 0.56
	dive_strike_active = not in_precision_form and is_diving and momentum >= strike_threshold and velocity.length() >= 420.0
	momentum_changed.emit(momentum, dive_strike_active)

	move_and_slide()
	external_wind = Vector2.ZERO

	# Keep Garuda gracefully below sky ceiling
	if global_position.y < -280.0:
		global_position.y = -280.0
		velocity.y = maxf(velocity.y, 0.0)

	_update_visuals(delta)
	_update_cloth(delta)
	queue_redraw()
	motion_advanced.emit(delta)


func _steer(move_x: float, target: float, delta: float) -> void:
	var accel := air_accel
	if is_zero_approx(move_x):
		accel = AIR_BRAKE
	elif velocity.x * move_x < 0.0:
		accel *= 1.8
	velocity.x = move_toward(velocity.x, target, accel * delta)


func _play_flap_beat(delta: float, carrying: bool) -> void:
	_flap_beat_timer -= delta
	if _flap_beat_timer > 0.0:
		return
	_flap_beat_timer = FLAP_INTERVAL
	_flap_burst_timer = FLAP_INTERVAL
	_spawn_feathers(3, 0.85 + momentum)
	AudioManager.play_sfx("wingbeat", -5.0, randf_range(0.85, 0.95) if carrying else randf_range(0.96, 1.06))


func _process_cutscene_motion(delta: float) -> void:
	if not is_nan(cutscene_walk_target_x):
		var dx := cutscene_walk_target_x - global_position.x
		if absf(dx) > 8.0:
			facing = 1 if dx > 0.0 else -1
			velocity.x = signf(dx) * 165.0
		else:
			velocity.x = 0.0
			cutscene_walk_target_x = NAN
	else:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	velocity.y += gravity_normal * delta
	move_and_slide()


func _trigger_tempest_wings(move_x: float, dive_held: bool, flap_held: bool) -> void:
	tempest_cooldown = tempest_cooldown_time
	tempest_readiness_changed.emit(false)
	var dir := Vector2(move_x if absf(move_x) > 0.15 else float(facing), 0.0)
	if steady_tempest:
		dir = Vector2(facing, 0.0)
	else:
		if dive_held:
			dir.y = 0.65
		elif flap_held:
			dir.y = -0.45
		dir = dir.normalized()
		velocity.y = minf(velocity.y, -275.0)
		velocity.x += dir.x * 195.0
	_flap_burst_timer = 0.5
	_spawn_feathers(3 if steady_tempest else 7, 1.8)
	AudioManager.play_sfx("tempest_gust", -1.0, randf_range(0.95, 1.06))

	gust_particles.rotation = dir.angle()
	gust_particles.restart()
	gust_particles.emitting = true

	tempest_gust_fired.emit(global_position + dir * 28.0, dir)


func apply_wind_force(force: Vector2) -> void:
	external_wind += force


func bounce_off_target(away_vec: Vector2, is_successful_strike: bool) -> void:
	var n := away_vec.normalized()
	if is_successful_strike:
		velocity = Vector2(n.x * 360.0, -490.0)
		momentum = 0.38
		invuln_timer = maxf(invuln_timer, 0.85)
		_spawn_feathers(6, 1.6)
	else:
		velocity = Vector2(n.x * 330.0, -245.0)
		momentum = 0.0


func take_damage(amount: int, knockback: Vector2) -> void:
	if invuln_timer > 0.0 or not input_enabled:
		return
	health = maxi(0, health - amount)
	invuln_timer = 1.4
	_damage_blink_timer = 1.35
	velocity = knockback
	momentum = 0.0
	_spawn_feathers(8, 1.5)
	AudioManager.play_sfx("impact_armor", -1.0, 0.75)
	health_changed.emit(health, max_health)
	GameState.player_health_changed.emit(health, max_health)
	if health <= 0:
		input_enabled = false
		died.emit()


func _update_visuals(delta: float) -> void:
	sprite.flip_h = facing < 0
	var flight_scale := _base_scale * (0.67 if in_precision_form else 1.0)

	if is_on_floor():
		sprite.frame = PERCH_FRAME
		sprite.rotation = lerpf(sprite.rotation, 0.0, 10.0 * delta)
		var bob := sin(_hover_time * 3.5) * 1.8
		sprite.position.y = lerpf(sprite.position.y, -12.0 + bob, 10.0 * delta)
		sprite.scale = sprite.scale.lerp(Vector2(flight_scale, flight_scale), 10.0 * delta)
	elif is_diving:
		sprite.frame = DIVE_FRAME
		var target_rot := clampf(velocity.y / 640.0, 0.16, 0.84) * facing
		sprite.rotation = lerpf(sprite.rotation, target_rot, 11.0 * delta)
		sprite.position.y = lerpf(sprite.position.y, -6.0, 10.0 * delta)
		# Subtle aerodynamic stretch during high-speed dive
		sprite.scale = sprite.scale.lerp(Vector2(flight_scale * 1.07, flight_scale * 0.94), 8.0 * delta)
	elif _flap_burst_timer > 0.0 or velocity.y < -120.0:
		_flap_anim_timer += delta * FLAP_FRAMES.size() / FLAP_INTERVAL
		if _flap_anim_timer >= 1.0:
			_flap_anim_timer -= 1.0
			_flap_anim_idx = (_flap_anim_idx + 1) % FLAP_FRAMES.size()
		sprite.frame = FLAP_FRAMES[_flap_anim_idx]
		var target_rot := clampf(velocity.y / 880.0, -0.34, 0.34) * facing
		sprite.rotation = lerpf(sprite.rotation, target_rot, 8.5 * delta)
		sprite.position.y = lerpf(sprite.position.y, -8.0, 8.0 * delta)
		sprite.scale = sprite.scale.lerp(Vector2(flight_scale, flight_scale), 8.0 * delta)
	else:
		sprite.frame = GLIDE_FRAME
		var target_rot := clampf(velocity.y / 760.0, -0.25, 0.42) * facing
		sprite.rotation = lerpf(sprite.rotation, target_rot, 7.0 * delta)
		sprite.position.y = lerpf(sprite.position.y, -8.0 + sin(_hover_time * 5.0) * 2.5, 8.0 * delta)
		sprite.scale = sprite.scale.lerp(Vector2(flight_scale, flight_scale), 8.0 * delta)

	momentum_aura.emitting = dive_strike_active
	if dive_strike_active:
		sprite.modulate = sprite.modulate.lerp(Color(1.26, 1.08, 0.76, sprite.modulate.a), 10.0 * delta)
		cloth_trim.default_color = Color(1.0, 0.92, 0.48, 0.98)
	elif _cloth_glow_timer > 0.0:
		var gp := 0.5 + 0.5 * sin(_hover_time * 10.0)
		sprite.modulate = sprite.modulate.lerp(Color(1.08, 1.02, 0.92, sprite.modulate.a), 8.0 * delta)
		cloth_trim.default_color = Color(1.0, 0.92, 0.52, 0.95 + gp * 0.05)
	else:
		sprite.modulate = sprite.modulate.lerp(Color(1.0, 1.0, 1.0, sprite.modulate.a), 8.0 * delta)
		cloth_trim.default_color = Color(0.96, 0.78, 0.28, 0.88)

	if _carried_sprite != null and _carried_sprite.visible:
		var sway := clampf(-velocity.x * 0.00055, -0.26, 0.26) + sin(_hover_time * 4.2) * 0.04
		_carried_sprite.position = Vector2(-facing * 6.0, 48.0 + sin(_hover_time * 5.0) * 2.5)
		_carried_sprite.rotation = lerpf(_carried_sprite.rotation, sway, 8.0 * delta)
		_carried_sprite.flip_h = facing < 0


func _update_cloth(delta: float) -> void:
	if _cloth_points.is_empty():
		return
	_cloth_render_prev = _cloth_points.duplicate()
	var anchor := global_position + Vector2(-7.0 * facing, -16.0)
	_cloth_points[0] = anchor
	_cloth_prev[0] = anchor

	var wind_drift := Vector2(-facing * (128.0 + velocity.length() * 0.38), 18.0 + sin(_hover_time * 6.5) * 18.0) - velocity * 0.24
	if external_wind.length() > 10.0:
		wind_drift += external_wind * 0.18

	var seg_len := 6.5
	for i in range(1, _cloth_points.size()):
		var cur := _cloth_points[i]
		var vel := (cur - _cloth_prev[i]) * 0.78
		_cloth_prev[i] = cur
		var wave := Vector2(0.0, sin(_hover_time * 9.5 - i * 0.52) * (12.0 + momentum * 28.0))
		_cloth_points[i] = cur + vel + (wind_drift + wave) * delta * delta * 14.5

	for _iter in range(4):
		_cloth_points[0] = anchor
		for i in range(1, _cloth_points.size()):
			var prev_p := _cloth_points[i - 1]
			var diff := _cloth_points[i] - prev_p
			var dist := diff.length()
			if dist > 0.001:
				_cloth_points[i] = prev_p + diff * (seg_len / dist)

func _process(_delta: float) -> void:
	if _cloth_points.is_empty() or _cloth_render_prev.size() != _cloth_points.size():
		return
	var t := Engine.get_physics_interpolation_fraction()
	var smooth_points := PackedVector2Array()
	smooth_points.resize(_cloth_points.size())
	for i in _cloth_points.size():
		smooth_points[i] = _cloth_render_prev[i].lerp(_cloth_points[i], t)
	cloth_line.points = smooth_points
	cloth_trim.points = smooth_points


func _update_feathers(delta: float) -> void:
	var i := _feather_sparks.size() - 1
	while i >= 0:
		var f: Dictionary = _feather_sparks[i]
		f["age"] += delta
		var vel: Vector2 = f["vel"]
		vel.y += 45.0 * delta
		vel.x *= (1.0 - 1.6 * delta)
		f["vel"] = vel
		f["pos"] = (f["pos"] as Vector2) + vel * delta
		f["rot"] += float(f["rot_spd"]) * delta
		if float(f["age"]) >= float(f["life"]):
			_feather_sparks.remove_at(i)
		i -= 1


func _draw() -> void:
	# Soft elliptical contact shadow when perched on stone terraces
	if is_on_floor():
		draw_set_transform(Vector2(0.0, 36.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 32.0, Color(0.04, 0.02, 0.06, 0.34))
		draw_circle(Vector2.ZERO, 20.0, Color(0.04, 0.02, 0.06, 0.24))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Subtle warm golden aura when momentum is building or charged
	if dive_strike_active or momentum > 0.35:
		var glow_a := clampf((momentum - 0.30) * 0.28, 0.0, 0.22)
		draw_circle(Vector2(0.0, -6.0), 52.0 + momentum * 18.0, Color(1.0, 0.88, 0.45, glow_a * 0.45))
		draw_circle(Vector2(0.0, -6.0), 30.0 + momentum * 10.0, Color(1.0, 0.94, 0.64, glow_a * 0.72))

	# Wind-streak slipstream lines during high-speed dive / Momentum Strike
	if dive_strike_active and velocity.length() > 380.0:
		var back := -velocity.normalized()
		var perp := Vector2(-back.y, back.x)
		for s in range(-1, 2):
			var start := perp * float(s) * 18.0 + back * 14.0
			var end := start + back * (52.0 + momentum * 48.0)
			var col := Color(1.0, 0.90, 0.48, 0.55 if s == 0 else 0.30)
			draw_line(start, end, col, 3.0 if s == 0 else 1.8, true)

	# Painterly drifting feathers on flaps & surges
	for f in _feather_sparks:
		var t: float = clampf(float(f["age"]) / float(f["life"]), 0.0, 1.0)
		var lp := to_local(f["pos"] as Vector2)
		var dir := Vector2(cos(float(f["rot"])), sin(float(f["rot"])))
		var perp := Vector2(-dir.y, dir.x)
		var fade := (1.0 - t) * (1.0 - t * 0.35)
		var col := Color(1.0, 0.86, 0.40, 0.82 * fade) if f["gold"] else Color(0.92, 0.28, 0.22, 0.78 * fade)
		var poly := PackedVector2Array([
			lp - dir * 7.5,
			lp + perp * 2.4,
			lp + dir * 7.5,
			lp - perp * 2.4,
		])
		draw_colored_polygon(poly, col)
