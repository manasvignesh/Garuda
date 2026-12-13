class_name OceanColossus
extends Node2D

signal armor_deflected
signal crown_struck(remaining_hp: int, hit_pos: Vector2)
signal tempest_awakening_triggered
signal defeated
signal request_camera_shake(intensity: float, duration: float)
signal request_shockwave(world_pos: Vector2, color: Color, radius: float)

enum Attack { BITE, SPRAY, BREAKER }
enum Beat { WATCHING, WINDUP, STRIKING, RECOVERY }

const TOTAL_HP := 5
const TEMPEST_HP := 4
const BREAKERS_HP := 2
const BOSS_NAME := "The Ocean Colossus"
const HEAD_REST := Vector2(150, -169)
const TAIL_REST := Vector2(-330, 7)
const VORTEX := Vector2(0, 91)
const BITE_WIDTH := 101.0
const CROWN_REACH := 67.0
const WATER := Color("#a9ebf8")
const DANGER := Color("#ffae88")
const GOLD := Color("#ffdc89")
const ROAR = preload("res://assets/sprites/colossus_roar.png")

@export var whirlpool_radius := 555.0
@export var whirlpool_pull_strength := 325.0

var hp := TOTAL_HP
var battle_active := false
var emerging := false
var defeated_state := false
var attack := Attack.BITE
var beat := Beat.WATCHING
var beat_time := 0.0
var beat_duration := 0.7
var crown_open := false
var _time := 0.0
var _hurt_flash := 0.0
var _hit_lock := 0.0
var _attack_index := 0
var _attack_start := Vector2.ZERO
var _attack_end := Vector2.ZERO
var _already_hit := false
var _armor_grace := 0.0
var _projectiles: Array[Dictionary] = []
var _foam: Array[Dictionary] = []
var _motion_tween: Tween
var _player: Garuda
var _threat_draw: Node2D
var _normal_texture: Texture2D

@onready var head_sprite: Sprite2D = $HeadRoot/HeadSprite
@onready var tail_sprite: Sprite2D = $TailRoot/TailSprite
@onready var head_root: Node2D = $HeadRoot
@onready var tail_root: Node2D = $TailRoot
@onready var crown_area: Marker2D = $HeadRoot/CrownWeakpoint
@onready var armor_area: Marker2D = $HeadRoot/ArmorBody


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Garuda
	_normal_texture = head_sprite.texture
	_threat_draw = Node2D.new()
	_threat_draw.z_index = 4
	add_child(_threat_draw)
	_threat_draw.draw.connect(_draw_threats)
	reset_for_battle()


func reset_for_battle(remaining_hp: int = TOTAL_HP) -> void:
	if _motion_tween and _motion_tween.is_valid():
		_motion_tween.kill()
	hp = clampi(remaining_hp, 1, TOTAL_HP)
	battle_active = false
	emerging = false
	defeated_state = false
	visible = false
	_time = 0.0
	_attack_index = 0
	_hit_lock = 0.0
	_hurt_flash = 0.0
	_armor_grace = 0.0
	_projectiles.clear()
	_foam.clear()
	_set_beat(Beat.WATCHING, 1.15)
	crown_open = false
	head_root.position = HEAD_REST + Vector2(0, 465)
	tail_root.position = TAIL_REST + Vector2(0, 350)
	head_root.rotation = 0.0
	tail_root.rotation = 0.0
	_face_right(false)
	_show_roar(false)
	_publish_health(false)


func begin_emergence(animated: bool = true) -> void:
	if emerging or battle_active or defeated_state:
		return
	visible = true
	if not animated:
		head_root.position = HEAD_REST
		tail_root.position = TAIL_REST
		_activate()
		return
	emerging = true
	AudioManager.play_sfx("colossus_roar", 0.0, 0.85)
	request_camera_shake.emit(12.0, 1.2)
	request_shockwave.emit(to_global(VORTEX), Color(WATER, 0.76), 495.0)
	_emit_foam(Vector2(-10, 65), Vector2.UP * 170.0, 42)
	_motion_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(head_root, "position", HEAD_REST, 1.85)
	_motion_tween.tween_property(tail_root, "position", TAIL_REST, 1.55)
	_motion_tween.chain().tween_callback(_activate)


func _activate() -> void:
	emerging = false
	battle_active = true
	_publish_health(true)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_hurt_flash = maxf(_hurt_flash - delta * 3.2, 0.0)
	head_sprite.modulate = Color.WHITE.lerp(Color(1.6, 1.25, 0.92), _hurt_flash)
	_update_foam(delta)
	if battle_active and is_instance_valid(_player) and _player.input_enabled:
		_hit_lock = maxf(_hit_lock - delta, 0.0)
		_armor_grace = maxf(_armor_grace - delta, 0.0)
		_update_attack(delta)
		_update_pose(delta)
		_update_whirlpool_pull()
		_update_projectiles(delta)
		if battle_active:
			_update_body_contact()
	queue_redraw()
	_threat_draw.queue_redraw()


func _set_beat(next_beat: Beat, duration: float) -> void:
	beat = next_beat
	beat_time = 0.0
	beat_duration = duration


func _beat_fraction() -> float:
	return clampf(beat_time / beat_duration, 0.0, 1.0)


func _update_attack(delta: float) -> void:
	beat_time += delta
	if beat == Beat.STRIKING:
		_check_attack_contact()
	if beat_time < beat_duration:
		return
	match beat:
		Beat.WATCHING:
			_choose_attack()
		Beat.WINDUP:
			_commit_attack()
		Beat.STRIKING:
			_enter_recovery()
		Beat.RECOVERY:
			crown_open = false
			_set_beat(Beat.WATCHING, 0.52 if hp <= BREAKERS_HP else 0.82)


func _choose_attack() -> void:
	var pattern: Array[Attack] = [Attack.BITE]
	if hp <= BREAKERS_HP:
		pattern.assign([Attack.BREAKER, Attack.SPRAY, Attack.BITE])
	elif hp <= TEMPEST_HP:
		pattern.assign([Attack.SPRAY, Attack.BITE])
	attack = pattern[_attack_index % pattern.size()]
	_attack_index += 1
	_already_hit = false
	_face_right(_player.global_position.x > head_root.global_position.x + 54.0)
	_attack_start = to_local(_mouth_position())
	var target := to_local(_player.global_position)
	var distance := clampf(_attack_start.distance_to(target), 230.0, 477.0)
	_attack_end = _attack_start + _attack_start.direction_to(target) * distance
	match attack:
		Attack.BITE:
			_set_beat(Beat.WINDUP, 0.98 if hp <= BREAKERS_HP else 1.22)
			AudioManager.play_sfx("colossus_roar", -11.0, 0.72)
		Attack.SPRAY:
			_set_beat(Beat.WINDUP, 0.88 if hp <= BREAKERS_HP else 1.15)
			AudioManager.play_sfx("tempest_gust", -11.0, 0.72)
		Attack.BREAKER:
			_attack_start = Vector2(TAIL_REST.x + 20, -48)
			_attack_end = Vector2(1040, -48)
			_set_beat(Beat.WINDUP, 1.48)
			AudioManager.play_sfx("stone_slam", -9.0, 0.73)


func _commit_attack() -> void:
	match attack:
		Attack.BITE:
			_set_beat(Beat.STRIKING, 0.47)
			AudioManager.play_sfx("water_splash", 0.0, 0.82)
			_emit_foam(_attack_start, _attack_start.direction_to(_attack_end) * 310.0, 27)
			request_camera_shake.emit(6.0, 0.26)
		Attack.SPRAY:
			_set_beat(Beat.STRIKING, 0.28)
			_spawn_spray()
		Attack.BREAKER:
			_set_beat(Beat.STRIKING, 1.50)
			_emit_foam(_attack_start + Vector2(0, 73), Vector2(210, -210), 36)
			AudioManager.play_sfx("water_splash", 0.0, 0.73)
			request_camera_shake.emit(10.0, 0.52)


func _enter_recovery() -> void:
	crown_open = attack != Attack.SPRAY
	var duration := 3.55 if hp <= BREAKERS_HP else 4.15
	_set_beat(Beat.RECOVERY, duration if crown_open else 2.25)
	if crown_open:
		AudioManager.play_sfx("pickup", -9.0, 0.86)


func _face_right(right: bool) -> void:
	head_sprite.flip_h = right
	crown_area.position.x = 16.0 if right else -16.0
	armor_area.position.x = -28.0 if right else 28.0


func _mouth_position() -> Vector2:
	return head_root.to_global(Vector2(147.0 if head_sprite.flip_h else -147.0, -57.0))


func _update_pose(delta: float) -> void:
	var fraction := _beat_fraction()
	var sway := Vector2(sin(_time * 1.6) * 23.0, cos(_time * 1.2) * 14.0)
	var extension := Vector2.ZERO
	var facing_angle := 0.0
	var mouth_open := false
	var tail_raise := 0.0
	if attack == Attack.BITE and beat == Beat.WINDUP:
		extension = -(_attack_end - _attack_start).limit_length(80.0) * smoothstep(0.0, 1.0, fraction)
		facing_angle = -0.12
		mouth_open = fraction > 0.21
	elif attack == Attack.BITE and beat == Beat.STRIKING:
		extension = (_attack_end - _attack_start).limit_length(375.0) * sin(fraction * PI)
		mouth_open = true
	elif attack == Attack.SPRAY and beat in [Beat.WINDUP, Beat.STRIKING]:
		extension = Vector2(23.0, -18.0)
		mouth_open = true
	elif attack == Attack.BREAKER and beat == Beat.WINDUP:
		tail_raise = 133.0 * smoothstep(0.0, 1.0, fraction)
	elif attack == Attack.BREAKER and beat == Beat.STRIKING:
		tail_raise = -31.0 * sin(fraction * PI)
	if crown_open:
		extension.y += 45.0
		facing_angle = 0.13
	head_root.position = head_root.position.lerp(HEAD_REST + sway + extension, minf(delta * 14.0, 1.0))
	head_root.rotation = lerpf(head_root.rotation, facing_angle + sin(_time * 1.2) * 0.048, minf(delta * 9.0, 1.0))
	tail_root.position = TAIL_REST + Vector2(sin(_time * 2.2) * 29.0, -tail_raise + cos(_time * 2.4) * 14.0)
	tail_root.rotation = sin(_time * 2.2) * 0.12 + tail_raise * 0.0028
	_show_roar(mouth_open)


func _show_roar(show: bool) -> void:
	var texture: Texture2D = ROAR if show else _normal_texture
	if head_sprite.texture != texture:
		head_sprite.texture = texture
		head_sprite.scale = _normal_texture.get_size() / texture.get_size() * 0.95


func _update_whirlpool_pull() -> void:
	var toward := to_global(VORTEX) - _player.global_position
	var distance := toward.length()
	if distance >= whirlpool_radius or distance < 20.0:
		return
	var height := clampf((to_local(_player.global_position).y + 285.0) / 370.0, 0.0, 1.0)
	var strength := whirlpool_pull_strength * (1.24 if hp <= BREAKERS_HP else 1.0)
	var curl := toward.normalized().orthogonal() * 0.38
	_player.apply_wind_force((toward.normalized() + curl) * strength * height * (1.0 - distance / whirlpool_radius))


func _check_attack_contact() -> void:
	if _already_hit or attack == Attack.SPRAY:
		return
	var pos := to_local(_player.global_position)
	var fraction := _beat_fraction()
	var hit := false
	if attack == Attack.BITE:
		var tip := _attack_start.lerp(_attack_end, sin(fraction * PI))
		hit = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, _attack_start, tip)) <= BITE_WIDTH * 0.5
	else:
		var wave_x := lerpf(-690.0, 1090.0, fraction) - 50.0
		hit = absf(pos.x - wave_x) < 91.0 and pos.y >= _attack_start.y
	if hit:
		_already_hit = true
		_player.take_damage(1, Vector2(-235, -270) if attack == Attack.BITE else Vector2(350, -270))


func _update_body_contact() -> void:
	# The crown and armor use the same moving transforms as the art.
	if _hit_lock > 0.0 or _armor_grace > 0.0:
		return
	if _player.global_position.distance_to(crown_area.global_position) <= CROWN_REACH:
		if crown_open and (_player.dive_strike_active or (_player.is_diving and _player.velocity.y > 255.0)):
			_strike_crown()
		else:
			_deflect_from_armor()
	elif _player.global_position.distance_to(armor_area.global_position) < 104.0:
		_deflect_from_armor()


func _deflect_from_armor() -> void:
	_armor_grace = 0.42
	_player.bounce_off_target(_player.global_position - head_root.global_position, false)
	AudioManager.play_sfx("impact_armor", -4.0, 0.88)
	armor_deflected.emit()


func _spawn_spray() -> void:
	var origin := _mouth_position()
	var bearing := origin.direction_to(to_global(_attack_end))
	var count := 3 if hp <= BREAKERS_HP else 2
	for i in count:
		var spread := (float(i) - float(count - 1) * 0.5) * 0.22
		var speed := 365.0 - float(i) * 34.0
		var direction := bearing.rotated(spread)
		_projectiles.append({
			"pos": origin, "vel": direction * speed, "reflected": false, "life": 4.5,
		})
	_emit_foam(to_local(origin), bearing * 195.0, 19)
	AudioManager.play_sfx("water_splash", -2.0, 1.05)


func handle_tempest_gust(origin: Vector2, direction: Vector2) -> void:
	if not battle_active:
		return
	var best := -1
	var nearest := 360.0
	for i in _projectiles.size():
		var projectile: Dictionary = _projectiles[i]
		if projectile["reflected"]:
			continue
		var offset: Vector2 = projectile["pos"] - origin
		if offset.length() < nearest and (offset.length() < 67.0 or offset.normalized().dot(direction) > 0.18):
			nearest = offset.length()
			best = i
	if best < 0:
		return
	_projectiles[best]["reflected"] = true
	_projectiles[best]["life"] = 2.2
	AudioManager.play_sfx("pickup", -2.0, 1.28)
	request_camera_shake.emit(4.5, 0.22)
	request_shockwave.emit(_projectiles[best]["pos"], Color(WATER, 0.84), 110.0)


func _update_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = _projectiles[i]
		var from: Vector2 = projectile["pos"]
		if projectile["reflected"]:
			projectile["vel"] = from.direction_to(crown_area.global_position) * 725.0
		var motion: Vector2 = projectile["vel"]
		var next := from + motion * delta
		projectile["pos"] = next
		projectile["life"] -= delta
		var target := crown_area.global_position if projectile["reflected"] else _player.global_position
		var touched := target.distance_to(Geometry2D.get_closest_point_to_segment(target, from, next)) < 44.0
		if touched and projectile["reflected"]:
			_projectiles.remove_at(i)
			if _hit_lock <= 0.0:
				_strike_crown(false)
				return
		elif touched:
			_projectiles.remove_at(i)
			_player.take_damage(1, motion.normalized() * 260.0 + Vector2(0, -130))
		elif projectile["life"] <= 0.0:
			_projectiles.remove_at(i)


func _strike_crown(lunge: bool = true) -> void:
	hp -= 1
	_hit_lock = 1.05
	_hurt_flash = 1.0
	_projectiles.clear()
	crown_open = false
	_set_beat(Beat.WATCHING, 1.48)
	var impact := crown_area.global_position
	_emit_foam(to_local(impact), Vector2(-45, -160), 31)
	AudioManager.play_sfx("impact_strike", 0.0, 0.97 if lunge else 1.14)
	request_camera_shake.emit(13.5, 0.46)
	request_shockwave.emit(impact, Color(GOLD, 0.92), 245.0)
	if lunge:
		var away_x := -1.0 if _player.global_position.x < head_root.global_position.x else 1.0
		_player.bounce_off_target(Vector2(away_x, -1.22), true)
	_publish_health(hp > 0)
	crown_struck.emit(hp, impact)
	if hp == TEMPEST_HP:
		_attack_index = 0
		tempest_awakening_triggered.emit()
	elif hp == BREAKERS_HP:
		_attack_index = 0
	elif hp <= 0:
		_begin_defeat()


func _begin_defeat() -> void:
	defeated_state = true
	battle_active = false
	_show_roar(false)
	request_camera_shake.emit(8.0, 0.7)
	request_shockwave.emit(to_global(VORTEX), Color(WATER, 0.82), 540.0)
	_emit_foam(VORTEX, Vector2(0, -210), 52)
	AudioManager.play_sfx("colossus_roar", -4.0, 0.67)
	_motion_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_motion_tween.tween_property(head_root, "position", HEAD_REST + Vector2(75, 550), 2.15)
	_motion_tween.tween_property(tail_root, "position", TAIL_REST + Vector2(-80, 410), 1.75)
	_motion_tween.chain().tween_callback(func() -> void:
		visible = false
		GameState.colossus_defeated = true
		defeated.emit()
	)


func _publish_health(active: bool) -> void:
	var phase_name := "The Crown"
	if hp <= BREAKERS_HP:
		phase_name = "The Breakers"
	elif hp <= TEMPEST_HP:
		phase_name = "The Riptide"
	GameState.boss_health_changed.emit(hp, TOTAL_HP, active, BOSS_NAME + "  ·  " + phase_name)


func _emit_foam(point: Vector2, velocity: Vector2, count: int) -> void:
	for i in count:
		_foam.append({
			"pos": point + Vector2(randf_range(-35, 35), randf_range(-20, 20)),
			"vel": velocity + Vector2(randf_range(-225, 225), randf_range(-135, 45)),
			"age": 0.0, "life": randf_range(0.42, 1.25), "radius": randf_range(2.0, 8.0),
		})


func _update_foam(delta: float) -> void:
	for i in range(_foam.size() - 1, -1, -1):
		var droplet: Dictionary = _foam[i]
		droplet["age"] += delta
		if droplet["age"] > droplet["life"]:
			_foam.remove_at(i)
		else:
			droplet["pos"] += droplet["vel"] * delta
			droplet["vel"] += Vector2(0, 530) * delta


func _draw() -> void:
	if not visible:
		return
	# Broken foam lines tighten toward the eye of the vortex.
	for strand in 6:
		var points := PackedVector2Array()
		for index in 38:
			var progress := index / 37.0
			var angle := strand * TAU / 6.0 + progress * PI * 2.15 - _time * 1.8
			var radius := lerpf(505.0, 44.0, progress)
			points.append(VORTEX + Vector2(cos(angle) * radius, sin(angle) * radius * 0.107))
		draw_polyline(points, Color(WATER, 0.28 + strand % 2 * 0.17), 2.0 + strand % 3, true)


func _draw_threats() -> void:
	if not visible:
		return
	_draw_waterline()
	for droplet in _foam:
		var progress: float = droplet["age"] / droplet["life"]
		var p: Vector2 = droplet["pos"]
		var motion: Vector2 = droplet["vel"]
		var radius: float = droplet["radius"]
		_threat_draw.draw_line(p, p - motion * 0.03, Color(WATER, (1.0 - progress) * 0.73), maxf(1.0, radius * (1.0 - progress)), true)
	if battle_active:
		_draw_attack()
		_draw_crown()
	for projectile in _projectiles:
		var color := GOLD if projectile["reflected"] else WATER
		var p := to_local(projectile["pos"])
		var motion: Vector2 = projectile["vel"]
		var tail := motion.normalized() * 53.0
		_threat_draw.draw_line(p - tail, p, Color(color, 0.55), 8.0, true)
		_threat_draw.draw_circle(p, 24, Color(color, 0.20), true, -1, true)
		_threat_draw.draw_circle(p, 14, color, true, -1, true)
		_threat_draw.draw_arc(p, 19, -_time * 7.0, -_time * 7.0 + 4.8, 21, Color("#f4fcff"), 2.0, true)


func _draw_waterline() -> void:
	for base_x: float in [head_root.position.x + 76.0, tail_root.position.x + 90.0]:
		var base := Vector2(base_x, VORTEX.y - 3.0)
		for i in 5:
			var ridge := PackedVector2Array()
			var width := 88.0 + i * 14.0
			for j in 17:
				var fraction := j / 16.0
				var x := lerpf(-width, width, fraction)
				var y := sin(fraction * TAU * 2.0 + _time * 4.8 + i) * 4.5 - sin(fraction * PI) * (17.0 - i * 2.2)
				ridge.append(base + Vector2(x, y + i * 3.3))
			var shade := Color(WATER, 0.16 + (4 - i) * 0.058)
			_threat_draw.draw_polyline(ridge, shade, 2.3 + (4 - i) * 0.7, true)


func _draw_attack() -> void:
	if beat == Beat.WINDUP:
		var progress := _beat_fraction()
		match attack:
			Attack.BITE:
				_threat_draw.draw_line(_attack_start, _attack_end, Color(DANGER, 0.12 + progress * 0.18), BITE_WIDTH, true)
				_threat_draw.draw_dashed_line(_attack_start, _attack_end, DANGER, 2.5, 14.0, false, true)
				_threat_draw.draw_arc(_attack_end, BITE_WIDTH * 0.5, 0.0, TAU, 36, DANGER, 3.0, true)
			Attack.SPRAY:
				var origin := to_local(_mouth_position())
				var angle := (_attack_end - origin).angle()
				for spread in [-0.22, 0.0, 0.22]:
					var vector := Vector2.from_angle(angle + spread)
					_threat_draw.draw_dashed_line(origin + vector * 24.0, origin + vector * 380.0, Color(WATER, 0.27 + progress * 0.46), 2, 11)
				_threat_draw.draw_arc(origin, 15 + progress * 30, 0, TAU, 32, WATER, 2.2, true)
			Attack.BREAKER:
				var start := Vector2(-700, _attack_start.y)
				var finish := Vector2(1095, _attack_start.y)
				_threat_draw.draw_colored_polygon(PackedVector2Array([start, finish, finish + Vector2(0, 148), start + Vector2(0, 148)]), Color(DANGER, 0.15 + progress * 0.14))
				_threat_draw.draw_dashed_line(start, finish, DANGER, 3.5, 19)
	elif beat == Beat.STRIKING and attack == Attack.BREAKER:
		var wave_x := lerpf(-690.0, 1090.0, _beat_fraction())
		for strand in 9:
			var wave := PackedVector2Array()
			for segment in 13:
				var frac := segment / 12.0
				var x := wave_x - frac * (155.0 + strand * 5.0) + sin(_time * 10.0 + strand * 0.7) * 10.0
				var y := 88.0 - sin(frac * PI) * (142.0 - strand * 9.0) + strand * 5.0
				wave.append(Vector2(x, y))
			_threat_draw.draw_polyline(wave, Color(WATER, 0.64 - strand * 0.044), 7.0 - strand * 0.55, true)


func _draw_crown() -> void:
	var p := to_local(crown_area.global_position)
	if crown_open:
		var pulse := 0.5 + sin(_time * 8.0) * 0.5
		_threat_draw.draw_circle(p, CROWN_REACH, Color(GOLD, 0.10 + pulse * 0.09), true, -1.0, true)
		_threat_draw.draw_arc(p, CROWN_REACH, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _beat_fraction()), 44, GOLD, 3.6, true)
		_threat_draw.draw_polyline(PackedVector2Array([p + Vector2(-10, -83), p + Vector2(0, -72), p + Vector2(10, -83)]), GOLD, 3.2, true)
	else:
		_threat_draw.draw_arc(p, 26.0, -PI * 0.24, PI * 1.24, 24, Color(GOLD, 0.31), 1.5, true)
