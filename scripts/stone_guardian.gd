class_name StoneGuardian
extends Node2D

signal seam_struck(remaining_hp: int, hit_pos: Vector2)
signal armor_deflected
signal momentum_awakening_triggered
signal defeated(world_pos: Vector2)
signal request_camera_shake(intensity: float, duration: float)
signal request_shockwave(world_pos: Vector2, color: Color, radius: float)
signal request_rock_shards(world_pos: Vector2, count: int)
signal dust_updraft_pulse(active: bool)
signal guidance_changed(message: String)

enum Beat { DORMANT, EMERGING, WATCHING, WINDUP, STRIKING, COUNTER, RECOVERY, STAGGER, DEFEATED }
enum Attack { SLAM, SWEEP, QUAKE }

const TOTAL_HP := 6
const MOMENTUM_HP := 5
const FRACTURE_HP := 3
const TORSO := Vector2(180, -40)
const FIST_REST := Vector2(-245, 57)
const SLAM_TOP := Vector2(-400, -250)
const SLAM_BOTTOM := Vector2(-400, 156)
const SWEEP_START := Vector2(58, -20)
const SWEEP_END := Vector2(-660, -20)
const FIST_RADIUS := Vector2(144, 83)
const SEAM_RADIUS := 66.0
const COUNTER_DIVE_RADIUS := 84.0
const COUNTER_GUST_RANGE := 460.0
const GOLD := Color("#ffe2a2")
const DANGER := Color("#ffae83")
const COUNTER_BLUE := Color("#97edff")
const RIFT_RADIUS := 91.0
const GROUND_Y := 178.0
const STONE_SURFACE := preload("res://assets/sprites/stone_guardian_fist.png")

var hp := TOTAL_HP
var beat := Beat.DORMANT
var attack := Attack.SLAM
var beat_time := 0.0
var beat_duration := 1.0
var seam_open := false
var _time := 0.0
var _damage_flash := 0.0
var _attack_index := 0
var _combo_followup := false
var _attack_side := 1.0
var _counter_prompt := 0
var _fist_hit := false
var _contact_grace := 0.0
var _slam_x := SLAM_BOTTOM.x
var _sweep_y := SWEEP_START.y
var _rifts: PackedFloat32Array = []
var _counter: Dictionary = {}
var _waves: Array[Dictionary] = []
var _boulders: Array[Dictionary] = []
var _motion_tween: Tween
var _player: Garuda
var _overlay: Node2D

@onready var torso_root: Node2D = $TorsoRoot
@onready var torso_sprite: Sprite2D = $TorsoRoot/TorsoSprite
@onready var fist_root: Node2D = $FistRoot
@onready var fist_sprite: Sprite2D = $FistRoot/FistSprite
@onready var shoulder_seam: Marker2D = $TorsoRoot/ShoulderSeam
@onready var chest_seam: Marker2D = $TorsoRoot/ChestSeam
@onready var armor_body: Marker2D = $TorsoRoot/ArmorBody


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Garuda
	_overlay = Node2D.new()
	_overlay.z_index = 4
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	reset_for_battle()


func reset_for_battle(remaining_hp: int = TOTAL_HP) -> void:
	if _motion_tween and _motion_tween.is_valid():
		_motion_tween.kill()
	hp = clampi(remaining_hp, 1, TOTAL_HP)
	_set_beat(Beat.DORMANT, 1.0)
	visible = false
	attack = Attack.SLAM
	_attack_index = 0
	_combo_followup = false
	_face_attack(1.0)
	_counter_prompt = 0
	_counter.clear()
	_waves.clear()
	_rifts.clear()
	_time = 0.0
	_contact_grace = 0.0
	_damage_flash = 0.0
	_boulders.clear()
	seam_open = false
	torso_root.position = TORSO + Vector2(260, 320)
	fist_root.position = FIST_REST + Vector2(200, 360)
	torso_root.rotation = 0.0
	fist_root.rotation = 0.0
	dust_updraft_pulse.emit(false)
	_publish_health(false)


func begin_emergence(animated: bool = true) -> void:
	if beat != Beat.DORMANT:
		return
	visible = true
	if not animated:
		torso_root.position = TORSO
		fist_root.position = FIST_REST
		_activate()
		return
	_set_beat(Beat.EMERGING, 1.85)
	AudioManager.play_sfx("stone_slam", -1.0, 0.72)
	request_camera_shake.emit(13.0, 1.25)
	request_rock_shards.emit(global_position + Vector2(-60, -180), 16)
	_motion_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(torso_root, "position", TORSO, 1.85)
	_motion_tween.tween_property(fist_root, "position", FIST_REST, 1.63)
	_motion_tween.chain().tween_callback(_activate)


func _activate() -> void:
	_set_beat(Beat.WATCHING, 1.22)
	_publish_health(true)


func _set_beat(next: Beat, duration: float) -> void:
	beat = next
	beat_time = 0.0
	beat_duration = duration


func _fraction() -> float:
	return clampf(beat_time / beat_duration, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_damage_flash = maxf(0.0, _damage_flash - delta * 3.2)
	var stone_tint := Color(1.13, 0.94, 0.78) if hp <= FRACTURE_HP else Color.WHITE
	torso_sprite.modulate = stone_tint.lerp(Color(1.46, 1.27, 1.04), _damage_flash)
	if beat in [Beat.WATCHING, Beat.WINDUP, Beat.STRIKING, Beat.COUNTER, Beat.RECOVERY, Beat.STAGGER] and is_instance_valid(_player) and _player.input_enabled:
		_contact_grace = maxf(0.0, _contact_grace - delta)
		_update_beat(delta)
		_update_pose(delta)
		_update_boulders(delta)
		_update_waves(delta)
		_update_counter(delta)
		if _player.input_enabled and beat != Beat.DEFEATED:
			_check_contact()
	queue_redraw()
	_overlay.queue_redraw()


func _update_beat(delta: float) -> void:
	beat_time += delta
	if beat_time < beat_duration:
		return
	match beat:
		Beat.WATCHING:
			_choose_attack()
		Beat.WINDUP:
			var duration := 0.42 if attack == Attack.SLAM else 0.88
			if attack == Attack.QUAKE:
				duration = 0.95
				request_camera_shake.emit(15.0, 0.74)
				AudioManager.play_sfx("stone_slam", -1.0, 0.62)
				for x in _rifts:
					request_rock_shards.emit(to_global(Vector2(x, GROUND_Y)), 8)
			_set_beat(Beat.STRIKING, duration)
			AudioManager.play_sfx("dive_whoosh", -5.0, 0.72)
		Beat.STRIKING:
			_finish_attack()
		Beat.COUNTER, Beat.RECOVERY, Beat.STAGGER:
			_counter.clear()
			seam_open = false
			dust_updraft_pulse.emit(false)
			_set_beat(Beat.WATCHING, 0.46 if hp <= FRACTURE_HP else 0.71)
			_show_neutral_guidance()


func _choose_attack() -> void:
	if hp > MOMENTUM_HP:
		_start_attack(Attack.SLAM, 1.26)
		return
	if hp > FRACTURE_HP:
		_combo_followup = true
		_start_attack(Attack.SWEEP, 1.07)
		return
	var final_pattern: Array[Attack] = [Attack.QUAKE, Attack.SWEEP, Attack.SLAM]
	_start_attack(final_pattern[_attack_index % final_pattern.size()], 1.12)
	_attack_index += 1


func _start_attack(next_attack: Attack, windup: float) -> void:
	attack = next_attack
	_fist_hit = false
	var target := to_local(_player.global_position)
	if absf(target.x - TORSO.x) > 78.0:
		_face_attack(1.0 if target.x < TORSO.x else -1.0)
	_slam_x = clampf(_side_x(target.x), -930.0 if _attack_side > 0.0 else -500.0, 64.0)
	_sweep_y = -92.0 if target.y < -90.0 else 21.0
	_rifts = PackedFloat32Array([-1040.0, -620.0, -205.0, 212.0, 620.0] if target.x < -535.0 else [-1200.0, -790.0, -390.0, 33.0, 510.0])
	_set_beat(Beat.WINDUP, windup)
	AudioManager.play_sfx("stone_slam", -10.0, 1.07 if attack == Attack.SWEEP else 0.73)


func _side_x(x: float) -> float:
	return TORSO.x + (x - TORSO.x) * _attack_side


func _face_attack(side: float) -> void:
	if _attack_side != side:
		fist_root.position.x = 2.0 * TORSO.x - fist_root.position.x
		fist_root.reset_physics_interpolation()
	_attack_side = side
	torso_sprite.flip_h = side < 0.0
	fist_sprite.flip_h = side < 0.0
	shoulder_seam.position.x = 87.0 * side
	chest_seam.position.x = -117.0 * side
	armor_body.position.x = 20.0 * side


func lift_x() -> float:
	if counter_seal_open():
		return chest_seam.global_position.x - _attack_side * 140.0
	return to_global(Vector2(_side_x(-400.0), 0.0)).x


func counter_seal_open() -> bool:
	return seam_open and hp <= FRACTURE_HP


func counter_seal_position() -> Vector2:
	return chest_seam.global_position


func _finish_attack() -> void:
	if attack == Attack.SLAM:
		_emit_slam()
	if _combo_followup:
		_combo_followup = false
		_start_attack(Attack.SLAM, 1.0)
		return
	if hp <= FRACTURE_HP:
		_start_counter()
		return
	_enter_recovery()
	if hp <= MOMENTUM_HP:
		_queue_boulders(2)


func _enter_recovery() -> void:
	seam_open = true
	var duration := 3.7 if hp > MOMENTUM_HP else 3.0
	if counter_seal_open():
		duration = 5.8
	dust_updraft_pulse.emit(true)
	_set_beat(Beat.RECOVERY, duration)
	AudioManager.play_sfx("pickup", -7.0, 0.88)
	if counter_seal_open():
		guidance_changed.emit("Seal open! Fly above the gold ring, then hold Dive.")
	else:
		guidance_changed.emit("Climb above the gold ring, then dive through it.")


func _emit_slam() -> void:
	var impact := to_global(Vector2(_side_x(_slam_x), GROUND_Y))
	AudioManager.play_sfx("stone_slam", 0.0, 0.85)
	request_camera_shake.emit(14.0, 0.55)
	request_shockwave.emit(impact, Color(GOLD, 0.82), 340.0)
	request_rock_shards.emit(impact, 19)
	if hp <= MOMENTUM_HP:
		for heading in [-1.0, 1.0]:
			_waves.append({"x": _side_x(_slam_x), "dir": heading, "life": 2.0, "hit": false})


func _update_waves(delta: float) -> void:
	var player_local := to_local(_player.global_position)
	for i in range(_waves.size() - 1, -1, -1):
		var wave := _waves[i]
		wave["x"] += 430.0 * wave["dir"] * delta
		wave["life"] -= delta
		if not wave["hit"] and absf(player_local.x - wave["x"]) < 69.0 and player_local.y >= GROUND_Y - 99.0:
			wave["hit"] = true
			_player.take_damage(1, Vector2(260.0 * wave["dir"], -280.0))
		if wave["life"] <= 0.0:
			_waves.remove_at(i)


func _start_counter() -> void:
	_set_beat(Beat.COUNTER, 7.0)
	_counter_prompt = 0
	_waves.clear()
	_boulders.clear()
	_counter = {
		"pos": to_global(Vector2(_side_x(16), -180)), "velocity": Vector2.ZERO,
		"charge": 1.15, "reflected": false,
	}
	guidance_changed.emit("Blue stone incoming. Face it and get ready to Gust.")


func _update_counter(delta: float) -> void:
	if _counter.is_empty():
		return
	var point: Vector2 = _counter["pos"]
	if _counter["charge"] > 0.0:
		_counter["charge"] -= delta
		if _counter["charge"] <= 0.0:
			_counter["velocity"] = point.direction_to(_player.global_position) * 280.0
			AudioManager.play_sfx("stone_shatter", -6.0, 1.16)
		return
	if _counter["reflected"]:
		var target := chest_seam.global_position
		point = point.move_toward(target, 920.0 * delta)
		if point.distance_to(target) < 38.0:
			_counter.clear()
			_contact_grace = 0.0
			_waves.clear()
			_boulders.clear()
			attack = Attack.QUAKE
			_enter_recovery()
			request_rock_shards.emit(target, 10)
			request_shockwave.emit(target, Color(GOLD, 0.86), 160.0)
			AudioManager.play_sfx("impact_strike", -1.0, 0.9)
			return
	else:
		var velocity: Vector2 = _counter["velocity"]
		point += velocity * delta
		var to_stone := point - _player.global_position
		if to_stone.length() <= COUNTER_GUST_RANGE:
			var instruction := 1
			if not _stone_in_front(to_stone, _player.facing):
				instruction = 2
			elif _player.tempest_cooldown > 0.0:
				instruction = 3
			if instruction != _counter_prompt:
				_counter_prompt = instruction
				match instruction:
					1:
						guidance_changed.emit("Gust the blue stone now!")
						AudioManager.play_sfx("pickup", -10.0, 1.1)
					2: guidance_changed.emit("Turn toward the blue stone.")
					3: guidance_changed.emit("Gust is recharging. Move clear of the stone.")
		elif _counter_prompt != 0:
			_counter_prompt = 0
			guidance_changed.emit("Keep the blue stone in front of you.")
		if point.distance_to(_player.global_position) < 48.0:
			_player.take_damage(1, velocity.normalized() * 290.0 + Vector2(0, -165))
			_missed_counter()
			return
		if absf(point.x - global_position.x) > 1540.0 or point.y < -500.0 or point.y > 730.0:
			_missed_counter()
			return
	_counter["pos"] = point


func _stone_in_front(offset: Vector2, facing: float) -> bool:
	return offset.x * facing >= -45.0


func _missed_counter() -> void:
	_counter.clear()
	_set_beat(Beat.WATCHING, 0.62)
	_show_neutral_guidance()


func _show_neutral_guidance() -> void:
	if hp <= FRACTURE_HP:
		guidance_changed.emit("Dodge the next attack and watch for a blue stone.")
	elif hp <= MOMENTUM_HP:
		guidance_changed.emit("Dodge both punches. Then dive through the gold ring.")
	else:
		guidance_changed.emit("Move out of the fist’s path. Look for a gold ring.")


func _active_seam() -> Marker2D:
	return shoulder_seam if attack == Attack.SLAM else chest_seam


func _attack_path() -> Array[Vector2]:
	if attack == Attack.SWEEP:
		return [Vector2(_side_x(SWEEP_START.x), _sweep_y), Vector2(_side_x(SWEEP_END.x if _attack_side > 0 else -470.0), _sweep_y)]
	return [Vector2(_side_x(_slam_x), SLAM_TOP.y), Vector2(_side_x(_slam_x), SLAM_BOTTOM.y)]


func _update_pose(delta: float) -> void:
	var torso_target := TORSO + Vector2(sin(_time * 1.4) * 9.0, cos(_time * 1.2) * 12.0)
	if seam_open or beat == Beat.STAGGER:
		torso_target += Vector2(-23.0, 32.0)
	elif attack == Attack.QUAKE and beat == Beat.WINDUP:
		torso_target.y -= 41.0 * _fraction()
	torso_root.position = torso_root.position.lerp(torso_target, minf(7.0 * delta, 1.0))
	torso_root.rotation = lerpf(torso_root.rotation, 0.08 if seam_open else 0.0, minf(7.0 * delta, 1.0))
	var destination := Vector2(_side_x(FIST_REST.x), FIST_REST.y)
	var angle := 0.0
	var path := _attack_path()
	if attack == Attack.QUAKE and beat in [Beat.WINDUP, Beat.STRIKING]:
		destination = Vector2(_side_x(-290), 142) if beat == Beat.STRIKING else Vector2(_side_x(-145), -223)
		angle = 0.45
	elif beat == Beat.WINDUP:
		destination = path[0]
		angle = 0.35 if attack == Attack.SLAM else -0.2
	elif beat == Beat.STRIKING:
		var speed := ease(_fraction(), 1.55) if attack == Attack.SLAM else smoothstep(0, 1, _fraction())
		destination = path[0].lerp(path[1], speed)
	elif beat == Beat.RECOVERY or beat == Beat.STAGGER:
		destination = path[1] if attack == Attack.SLAM else Vector2(_side_x(-440), 115)
		angle = -0.13
	fist_root.position = destination if beat == Beat.STRIKING else fist_root.position.lerp(destination, minf(9.0 * delta, 1.0))
	fist_root.rotation = lerpf(fist_root.rotation, angle * _attack_side, minf(10.0 * delta, 1.0))


func _check_contact() -> void:
	var point := _player.global_position
	if beat == Beat.STRIKING and not _fist_hit and _attack_hits(to_local(point)):
		_fist_hit = true
		_player.take_damage(1, Vector2(-325 * _attack_side, -235))
	if _contact_grace > 0.0 or not _player.input_enabled:
		return
	var seam := _active_seam()
	var offset := point - seam.global_position
	if counter_seal_open() and absf(offset.x) <= COUNTER_DIVE_RADIUS:
		if offset.length() <= COUNTER_DIVE_RADIUS and _player.is_diving and _player.velocity.y > 0.0:
			_strike_seam(seam.global_position)
			return
		if offset.y <= COUNTER_DIVE_RADIUS:
			return
	var in_dive_lane := seam_open and _player.is_diving and offset.y < 0.0 and absf(offset.x) < SEAM_RADIUS * 0.86
	if seam_open and offset.length() <= SEAM_RADIUS:
		if _player.dive_strike_active or (hp > MOMENTUM_HP and _player.is_diving and _player.velocity.y > 335.0):
			_strike_seam(seam.global_position)
			return
		_deflect_from_armor()
	elif not in_dive_lane and Rect2(Vector2(-133, -128), Vector2(228, 254)).has_point(armor_body.to_local(point)):
		_deflect_from_armor()


func _attack_hits(point: Vector2) -> bool:
	if attack != Attack.QUAKE:
		return Rect2(fist_root.position - FIST_RADIUS, FIST_RADIUS * 2).has_point(point)
	if point.y < _rift_top() or point.y > GROUND_Y + 60.0:
		return false
	for x in _rifts:
		if absf(point.x - x) < RIFT_RADIUS:
			return true
	return false


func _rift_top() -> float:
	return GROUND_Y - sin(pow(_fraction(), 0.68) * PI) * 610.0


func _deflect_from_armor() -> void:
	_contact_grace = 0.46
	AudioManager.play_sfx("impact_armor", -4.0, 0.83)
	_player.bounce_off_target(_player.global_position - torso_root.global_position, false)
	armor_deflected.emit()


func _queue_boulders(count: int) -> void:
	var start_x := clampf(_player.global_position.x - 115.0, global_position.x - 660.0, global_position.x - 270.0)
	for i in count:
		var x := clampf(start_x + 215.0 * i, global_position.x - 700.0, global_position.x + 148.0)
		_boulders.append({"pos": Vector2(x, -300), "vel": Vector2(0, 180), "warning": 0.78 + i * 0.34,
			"rot": i * 1.7, "turned": false})


func handle_tempest_gust(origin: Vector2, direction: Vector2) -> void:
	if beat in [Beat.DORMANT, Beat.DEFEATED, Beat.EMERGING]:
		return
	var redirected := false
	if not _counter.is_empty() and _counter["charge"] <= 0.0 and not _counter["reflected"]:
		var offset: Vector2 = _counter["pos"] - _player.global_position
		if offset.length() <= COUNTER_GUST_RANGE and _stone_in_front(offset, direction.x):
			_counter["reflected"] = true
			guidance_changed.emit("Stone returned! Follow it to the Guardian’s chest.")
			beat_duration = maxf(beat_duration, beat_time + 2.5)
			AudioManager.play_sfx("pickup", -2.0, 1.15)
			return
	for rock in _boulders:
		var point: Vector2 = rock["pos"]
		var difference := point - origin
		if rock["warning"] <= 0.0 and not rock["turned"] and difference.length() <= 325.0 and difference.normalized().dot(direction) > 0.14:
			rock["turned"] = true
			rock["vel"] = direction * 670.0 + Vector2(0, -55)
			redirected = true
	if redirected:
		AudioManager.play_sfx("pickup", -2.0, 1.15)
		request_shockwave.emit(origin + direction * 90.0, Color(0.74, 0.94, 1.0, 0.72), 128.0)


func _update_boulders(delta: float) -> void:
	for i in range(_boulders.size() - 1, -1, -1):
		var rock: Dictionary = _boulders[i]
		if rock["warning"] > 0.0:
			rock["warning"] -= delta
			continue
		var point: Vector2 = rock["pos"]
		var velocity: Vector2 = rock["vel"]
		velocity.y += (110.0 if rock["turned"] else 490.0) * delta
		point += velocity * delta
		rock["pos"] = point
		rock["vel"] = velocity
		rock["rot"] += 3.1 * delta
		if rock["turned"] and point.distance_to(armor_body.global_position) < 135.0:
			_boulders.remove_at(i)
			request_rock_shards.emit(point, 10)
			AudioManager.play_sfx("impact_strike", -3.0, 0.84)
			if beat == Beat.RECOVERY:
				beat_time = maxf(0.0, beat_time - 1.25)
		elif not rock["turned"] and point.distance_to(_player.global_position) < 49.0:
			_boulders.remove_at(i)
			_player.take_damage(1, Vector2(-250, -255))
		elif point.y > 720.0 or absf(point.x - global_position.x) > 1300.0:
			_boulders.remove_at(i)


func _strike_seam(hit: Vector2) -> void:
	hp -= 1
	_damage_flash = 1.0
	_contact_grace = 0.95
	seam_open = false
	_boulders.clear()
	_counter.clear()
	_waves.clear()
	_combo_followup = false
	dust_updraft_pulse.emit(false)
	_set_beat(Beat.STAGGER, 1.35)
	AudioManager.play_sfx("stone_shatter", 0.5, 0.95)
	request_camera_shake.emit(16.0, 0.53)
	request_shockwave.emit(hit, Color(GOLD, 0.95), 265.0)
	request_rock_shards.emit(hit, 21)
	_player.bounce_off_target(Vector2(-_attack_side, -1.2), true)
	_publish_health(hp > 0)
	seam_struck.emit(hp, hit)
	if hp == MOMENTUM_HP:
		momentum_awakening_triggered.emit()
	elif hp == FRACTURE_HP:
		_attack_index = 0
	elif hp <= 0:
		_begin_defeat()


func _begin_defeat() -> void:
	_set_beat(Beat.DEFEATED, 1.8)
	request_camera_shake.emit(11.0, 0.9)
	request_rock_shards.emit(torso_root.global_position, 27)
	_motion_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_motion_tween.tween_property(torso_root, "position", TORSO + Vector2(190, 460), 1.82)
	_motion_tween.tween_property(fist_root, "position", FIST_REST + Vector2(95, 405), 1.60)
	_motion_tween.chain().tween_callback(func() -> void:
		visible = false
		GameState.guardian_defeated = true
		defeated.emit(global_position)
	)


func _publish_health(active: bool) -> void:
	var nameplate := "Stone Guardian  ·  The First Seal"
	if hp <= FRACTURE_HP:
		nameplate = "Stone Guardian  ·  The Fracture"
	elif hp <= MOMENTUM_HP:
		nameplate = "Stone Guardian  ·  Momentum"
	GameState.boss_health_changed.emit(hp, TOTAL_HP, active, nameplate)


func _draw() -> void:
	if not visible:
		return
	var wrist := to_local(fist_root.to_global(Vector2(103 * _attack_side, 8)))
	var shoulder := to_local(torso_root.to_global(Vector2(52 * _attack_side, 61)))
	var elbow := wrist.lerp(shoulder, 0.53) + Vector2(0, 46 + absf(wrist.y - shoulder.y) * 0.13)
	var joints := PackedVector2Array([wrist, wrist.lerp(elbow, 0.52), elbow, elbow.lerp(shoulder, 0.52), shoulder])
	for i in range(joints.size() - 1, 0, -1):
		var from := joints[i - 1]
		var to := joints[i]
		var axis := from.direction_to(to)
		var edge := axis.orthogonal()
		var near := 38.0 + i * 7.0
		var far := near + 7.0
		var outline := PackedVector2Array([
			from - axis * 9.0 - edge * near * 0.56,
			from + axis * 6.0 - edge * near,
			to - axis * 5.0 - edge * far,
			to + axis * 6.0 - edge * far * 0.58,
			to + axis * 7.0 + edge * far * 0.72,
			from + axis * 4.0 + edge * near,
		])
		var texture_coords := PackedVector2Array([
			Vector2(0.53, 0.26), Vector2(0.58, 0.17), Vector2(0.89, 0.15),
			Vector2(0.94, 0.29), Vector2(0.93, 0.82), Vector2(0.55, 0.80),
		])
		var tint := Color.WHITE.lerp(Color("#a28c79"), float(i) * 0.12)
		draw_polygon(outline, PackedColorArray([tint]), texture_coords, STONE_SURFACE)
		outline.append(outline[0])
		draw_polyline(outline, Color("#332c29"), 4.2, true)
		draw_polyline(PackedVector2Array([from - edge * (near - 5.0), from.lerp(to, 0.30) - edge * (near + 2.0),
			from.lerp(to, 0.46) - edge * near * 0.42, from.lerp(to, 0.62) - edge * near * 0.61]), Color("#d5a961"), 2.4, true)


func _draw_overlay() -> void:
	if not visible:
		return
	if attack == Attack.QUAKE and beat in [Beat.WINDUP, Beat.STRIKING]:
		_draw_rifts()
	elif beat == Beat.WINDUP:
		var path := _attack_path()
		var start := path[0]
		var end := path[1]
		var span := Rect2(start.min(end) - FIST_RADIUS, (end - start).abs() + FIST_RADIUS * 2.0)
		_overlay.draw_rect(span, Color(DANGER, 0.07 + _fraction() * 0.17))
		_overlay.draw_rect(span, Color(DANGER, 0.67), false, 2.2)
		_overlay.draw_dashed_line(start, end, DANGER, 3.2, 15.0)
	_draw_waves()
	_draw_counter()
	if seam_open:
		var seam := to_local(_active_seam().global_position)
		_draw_open_seal(seam)
	for rock in _boulders:
		var point := to_local(rock["pos"])
		if rock["warning"] > 0.0:
			_overlay.draw_dashed_line(Vector2(point.x, -425), Vector2(point.x, 154), Color(DANGER, 0.58), 2.0, 12.0)
			continue
		var silhouette := PackedVector2Array()
		for i in 8:
			var angle: float = i * TAU / 8.0 + rock["rot"]
			silhouette.append(point + Vector2.from_angle(angle) * (28.0 + 4.0 * sin(i * 4.2)))
		var rim := Color("#a4ecff") if rock["turned"] else Color("#c49e6b")
		_overlay.draw_colored_polygon(silhouette, Color("#534743"))
		silhouette.append(silhouette[0])
		_overlay.draw_polyline(silhouette, rim, 2.7, true)


func _draw_open_seal(seam: Vector2) -> void:
	var radius := COUNTER_DIVE_RADIUS if counter_seal_open() else SEAM_RADIUS
	_overlay.draw_circle(seam, radius, Color(GOLD, 0.15), true, -1.0, true)
	_overlay.draw_arc(seam, radius, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _fraction()), 48, GOLD, 4.0, true)
	for i in 2:
		var arrow := seam + Vector2(0, -radius - 15.0 - 24.0 * i)
		_overlay.draw_polyline(PackedVector2Array([arrow + Vector2(-12, -12), arrow, arrow + Vector2(12, -12)]), GOLD, 4.0, true)
	if counter_seal_open():
		_draw_action_badge(seam + Vector2(0, -radius - 82.0), "DIVE HERE", GOLD)


func _draw_action_badge(center: Vector2, action: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var badge := Rect2(center - Vector2(width * 0.5 + 12.0, 18.0), Vector2(width + 24.0, 36.0))
	_overlay.draw_rect(badge, Color(0.07, 0.09, 0.11, 0.94))
	_overlay.draw_rect(badge, color, false, 2.0)
	_overlay.draw_string(font, center + Vector2(-width * 0.5, 7), action, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)


func _draw_rifts() -> void:
	for x in _rifts:
		if beat == Beat.WINDUP:
			var warning := Rect2(x - RIFT_RADIUS, -480.0, RIFT_RADIUS * 2.0, 706.0)
			_overlay.draw_rect(warning, Color(DANGER, 0.075 + _fraction() * 0.16))
			for side: float in [-1.0, 1.0]:
				var boundary := x + side * RIFT_RADIUS
				_overlay.draw_dashed_line(Vector2(boundary, -480), Vector2(boundary, 225), DANGER, 2.8, 18.0)
		else:
			var top := _rift_top()
			var height := GROUND_Y - top
			var shaft := Rect2(x - RIFT_RADIUS, top, RIFT_RADIUS * 2.0, height + 60.0)
			_overlay.draw_rect(shaft, Color("#f6803d", 0.22))
			for spur in range(7):
				var root := Vector2(x + spur * 24.0 - 75.0, GROUND_Y + 53.0)
				var tip := Vector2(root.x + sin(_time * 9.0 + spur * 2.5) * 15.0,
					top + (height * 0.32) * fposmod(spur * 0.37, 1.0))
				_overlay.draw_colored_polygon(PackedVector2Array([
					root + Vector2(-17, 0), root.lerp(tip, 0.75) - Vector2(9, 0), tip,
					root.lerp(tip, 0.48) + Vector2(13, 0), root + Vector2(14, 0),
				]), Color("#f4a052", 0.63 if spur % 2 == 0 else 0.36))
				_overlay.draw_line(root, tip, Color(GOLD, 0.58), 2.4, true)


func _draw_waves() -> void:
	for wave in _waves:
		var x: float = wave["x"]
		var heading: float = wave["dir"]
		var fade := minf(float(wave["life"]) * 2.5, 1.0)
		var profile := PackedVector2Array([
			Vector2(x - heading * 68.0, GROUND_Y + 12.0),
			Vector2(x - heading * 36.0, GROUND_Y - 25.0),
			Vector2(x + heading * 31.0, GROUND_Y - 98.0),
			Vector2(x + heading * 68.0, GROUND_Y - 47.0),
			Vector2(x + heading * 66.0, GROUND_Y + 16.0),
		])
		_overlay.draw_colored_polygon(profile, Color("#f9a15f", 0.34 * fade))
		_overlay.draw_polyline(profile, Color(DANGER, 0.87 * fade), 4.0, true)
		for i in range(6):
			var point := Vector2(x - heading * (i * 18.0 + 22.0), GROUND_Y - 15.0 - fposmod(i * 19.0 + _time * 110.0, 63.0))
			_overlay.draw_line(point, point + Vector2(-heading * 19.0, 8.0), Color(GOLD, 0.68 * fade), 2.7, true)


func _draw_counter() -> void:
	if _counter.is_empty():
		return
	var local := to_local(_counter["pos"])
	var returned: bool = _counter["reflected"]
	var color := GOLD if returned else COUNTER_BLUE
	if _counter["charge"] > 0.0:
		var target := to_local(_player.global_position)
		_overlay.draw_dashed_line(local, target, Color(COUNTER_BLUE, 0.64), 3.0, 16.0)
	elif returned:
		var target := to_local(chest_seam.global_position)
		_overlay.draw_dashed_line(local, target, Color(GOLD, 0.68), 4.0, 16.0)
		_overlay.draw_arc(target, COUNTER_DIVE_RADIUS, 0.0, TAU, 44, Color(GOLD, 0.6), 3.0, true)
	else:
		var flight: Vector2 = _counter["velocity"]
		_overlay.draw_line(local, local - flight.normalized() * 96.0, Color(COUNTER_BLUE, 0.48), 10.0, true)
	var halo := 47.0 + 4.0 * sin(_time * 9.0)
	_overlay.draw_circle(local, halo + 10.0, Color(color, 0.19), true, -1.0, true)
	_overlay.draw_arc(local, halo, _time * 3.1, _time * 3.1 + 4.8, 36, color, 3.3, true)
	var crystal := PackedVector2Array()
	for i in range(7):
		var angle := TAU * i / 7.0 + _time * 1.8
		crystal.append(local + Vector2.from_angle(angle) * (31.0 + 8.0 * sin(i * 3.7)))
	_overlay.draw_colored_polygon(crystal, Color("#273d49") if not returned else Color("#62432c"))
	crystal.append(crystal[0])
	_overlay.draw_polyline(crystal, color, 3.2, true)
	for i in range(3):
		_overlay.draw_line(local + Vector2(7.0, -11.0), crystal[i * 2], Color(color, 0.72), 2.2, true)
	if _counter_prompt == 1 and not returned:
		_draw_action_badge(local + Vector2(0, -78.0), "GUST", COUNTER_BLUE)
