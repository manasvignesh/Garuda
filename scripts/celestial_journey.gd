extends Node2D

const Route = preload("res://scripts/celestial_route.gd")
const Scenery = preload("res://scripts/celestial_scenery.gd")
const CelestialArt = preload("res://scripts/celestial_art.gd")
const GUST_REACH := 270.0
const ACTION_DISTANCE := 92.0
const WARDEN_GUST_RANGE := 420.0
const WARDEN_SEAL_RADIUS := 80.0
const WARDEN_SEALS := [1, 1, 2]
const STORM_WINDUP := 1.12
const STORM_STRIKE_END := 1.44
const STORM_STRIKE_WIDTH := 68.0

var chapter: int
var stage: int
var region: Dictionary
var elapsed := 0.0
var progress := 0
var resident := -1
var rescue_prompt := ""
var cooled: Array[bool] = []
var current_zones: Array[Rect2] = []
var previous_x := 0.0
var court_attack := -1
var court_clock := 0.0
var court_lane := 0.0
var court_hit := false
var dust_timer := 0.0
var dust_origin := Vector2.ZERO
var lightning_x := -1000.0
var lightning_clock := 0.0
var lightning_warning := false
var lightning_hit := false
var launch_delay := 2.0
var warden_idx := 0
var bolt_position := Vector2.ZERO
var bolt_velocity := Vector2.ZERO
var bolt_live := false
var bolt_reflected := false
var guard_charge := 0.0
var guard_aim := Vector2.ZERO
var guard_open := 0.0
var guard_hits := 0
var guard_gust_ready := false
var roof_warnings: Array[Dictionary] = []
var water_drops: Array[Dictionary] = []
var water_preview := PackedVector2Array()
var water_on_target := false
var fire_prompt := ""
var fire_prompt_position := Vector2.ZERO
var serpent_defeated: Array[bool] = [false, false]
var serpent_origin := 0.0
var local_prompt := ""
var local_prompt_point := Vector2.ZERO
var impact_pulses: Array[Dictionary] = []
var wheel_image: Image
var gust_origin := Vector2.ZERO
var gust_direction := Vector2.RIGHT
var gust_flash := 0.0
var objective := Vector2.ZERO
var objective_label := ""
var finished := false
var _camera_lead := 48.0

@onready var garuda: Garuda = $Garuda
@onready var camera: Camera2D = $Camera2D
@onready var hud: GameHUD = $HUD


func _ready() -> void:
	chapter = clampi(GameState.start_chapter, GameState.FIRST_LATE_CHAPTER, GameState.LAST_CHAPTER)
	stage = GameState.trial_checkpoint if chapter == 9 else 0
	progress = GameState.trial_checkpoint if chapter != 9 else 0
	warden_idx = progress if chapter == 8 else 0
	region = Route.CHAPTERS[chapter]
	var scenery := Scenery.new()
	scenery.journey = self
	scenery.z_index = -2
	add_child(scenery)
	for platform: Rect2 in region["platforms"]:
		var ledge := StaticBody2D.new()
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = platform.size
		collider.shape = shape
		ledge.position = platform.get_center()
		ledge.add_child(collider)
		add_child(ledge)

	garuda.tempest_gust_fired.connect(_on_gust)
	garuda.tempest_readiness_changed.connect(hud.update_tempest_readiness)
	garuda.momentum_changed.connect(hud.update_momentum)
	garuda.died.connect(_on_defeat.bind("Take a breath. The trial begins again from your last perch."))
	garuda.motion_advanced.connect(_update_camera)
	hud.retry_checkpoint_requested.connect(_retry)
	hud.restart_journey_requested.connect(_restart_journey)
	hud.return_to_title_requested.connect(_return_to_title)
	hud.pause_overlay.visibility_changed.connect(_sync_touch_controls, CONNECT_DEFERRED)
	garuda.precision_enabled = chapter >= 6
	garuda.carry_trained = chapter >= 5
	garuda.steady_tempest = chapter == 8
	garuda.reset_for_checkpoint(_spawn_point())
	previous_x = garuda.position.x
	_update_camera(0.0)
	camera.reset_physics_interpolation()
	camera.reset_smoothing()
	_sync_touch_controls()
	AudioManager.play_music(region["music"])
	hud.show_chapter_banner(String(region["title"]).replace(" · ", " — "), 3.4)
	hud.set_objective(region["brief"])
	hud.show_hint(region["hint"], 8.5)

	match chapter:
		4:
			_show_rescue_leg()
		5:
			_setup_fire(Route.FOREST_FIRES)
			_mark_fire_pool(Route.FOREST_POOLS)
		6:
			_mark_court()
		7:
			current_zones.assign(Route.SKY_THERMALS)
			_mark_sky()
		8:
			_mark_guard()
		9:
			wheel_image = CelestialArt.SHEET.get_image()
			_setup_vault_stage()
		10:
			if progress < 3:
				_set_cargo("amrita")
			_mark_home()


func _spawn_point() -> Vector2:
	if progress > 0:
		match chapter:
			4: return Route.SANCTUARY_REFUGES[progress - 1] - Vector2(0, 35)
			5: return (Route.FOREST_POOLS[progress] if progress < 3 else Vector2(2460, 440)) - Vector2(0, 24)
			6: return Route.COURT_PERCHES[progress - 1] - Vector2(0, 24)
			7: return Route.SKY_MARKS[progress - 1] - Vector2(0, 18)
			8: return (Route.WARDEN_PERCHES[progress] if progress < 3 else Vector2(2050, 482)) - Vector2(0, 16)
			10: return Route.HOME_LANTERNS[progress] - Vector2(90, 20)
	if chapter == 9 and stage > 0:
		return Vector2(1455, 510) if stage == 1 else Vector2(2015, 500)
	return Vector2(155, 490)


func _sync_touch_controls() -> void:
	if get_tree().paused or finished:
		PillowfortGamepad.clear_controls()
		return
	var bindings := {
		"dpad": "wasd",
		"a": {"label": "Flap", "key": "Space"},
		"b": {"label": "Dive", "key": "Shift"},
		"x": {"label": "Gust", "key": "X"},
	}
	if chapter == 6:
		bindings["y"] = {"label": "Fold", "key": "C"}
	elif chapter == 4 or chapter == 5 or chapter >= 9:
		bindings["y"] = {"label": "Act", "key": "F"}
	PillowfortGamepad.set_controls(bindings)


func _process(_delta: float) -> void:
	if not objective_label.is_empty():
		var screen_position := get_global_transform_with_canvas() * objective
		hud.update_waypoint_indicator(screen_position, true, objective_label)


func _physics_process(delta: float) -> void:
	if finished or hud.is_dialogue_active() or not garuda.input_enabled:
		return
	elapsed += delta
	local_prompt = ""
	for i in range(impact_pulses.size() - 1, -1, -1):
		impact_pulses[i]["age"] += delta
		if impact_pulses[i]["age"] >= 0.58:
			impact_pulses.remove_at(i)
	gust_flash = maxf(gust_flash - delta, 0.0)
	dust_timer = maxf(dust_timer - delta, 0.0)
	garuda.position.x = clampf(garuda.position.x, 38.0, float(region["length"]) - 38.0)
	if garuda.position.y > 755.0:
		_on_defeat("The wind dropped away. Try the next ledge or climb with another flap.")
		return

	for zone in current_zones:
		if zone.has_point(garuda.position) and garuda.velocity.y > -280.0:
			garuda.apply_wind_force(Vector2(140.0, -680.0))
			break

	var interact := Input.is_action_just_pressed("journey_interact")
	match chapter:
		4: _update_rescue(delta, interact)
		5: _update_fire(delta, interact, Route.FOREST_POOLS, Route.FOREST_FIRES)
		6: _update_court(delta)
		7: _update_storm(delta)
		8: _update_wardens(delta)
		9: _update_vault(delta, interact)
		10: _update_homecoming(interact)
	previous_x = garuda.position.x


func _update_camera(delta: float) -> void:
	var half_width := get_viewport_rect().size.x * 0.5
	var right := maxf(half_width, float(region["length"]) - half_width)
	var lead := 45.0 + clampf(garuda.velocity.x * 0.28, -155.0, 140.0)
	_camera_lead = lerpf(_camera_lead, lead, 1.0 - exp(-3.8 * delta))
	camera.position.x = clampf(garuda.position.x + _camera_lead, half_width, right)
	camera.position.y = clampf(garuda.position.y - 45.0, 0.0, 322.0)


func _mark(point: Vector2, label: String) -> void:
	objective = point
	objective_label = label


func _near(point: Vector2, radius: float = ACTION_DISTANCE) -> bool:
	return garuda.position.distance_to(point) <= radius


func _set_cargo(cargo: String) -> void:
	garuda.set_carrying_passenger("resident_%d" % resident if cargo == "resident" else cargo)
	hud.set_carrying_badge(cargo)


func _confirm(point: Vector2, label: String, description: String) -> void:
	AudioManager.play_sfx("pickup", -1.0)
	_mark(point, label)
	hud.set_objective(description)


func _save_perch() -> void:
	GameState.trial_checkpoint = progress
	GameState.save_progress_async()
	garuda.heal_full()


func _impact(point: Vector2, color: Color, size: float) -> void:
	impact_pulses.append({"position": point, "color": color, "size": size, "age": 0.0})


func _update_rescue(delta: float, interact: bool) -> void:
	rescue_prompt = ""
	if progress == 1 and Route.SANCTUARY_DRAFT.has_point(garuda.position) and garuda.velocity.y > -260.0:
		garuda.apply_wind_force(Vector2(95.0, -705.0))
	if progress == 2:
		_update_roof(delta)
	if resident >= 0:
		var shelter: Vector2 = Route.SANCTUARY_REFUGES[resident]
		var within_reach := _near(shelter, 102.0)
		var steady := garuda.velocity.length() < 315.0
		if within_reach:
			rescue_prompt = _act_label("Set down") if steady else "Release steering to slow down"
		if interact and within_reach and steady:
			progress += 1
			rescue_prompt = ""
			resident = -1
			_set_cargo("")
			_save_perch()
			_impact(shelter, Color("#ffc976"), 112.0)
			AudioManager.play_sfx("pickup", -1.0)
			roof_warnings.clear()
			_show_rescue_leg()
	elif progress < Route.SANCTUARY_RESIDENTS.size():
		if _near(Route.SANCTUARY_RESIDENTS[progress]):
			rescue_prompt = _act_label("Lift")
			if interact:
				resident = progress
				rescue_prompt = ""
				_set_cargo("resident")
				if resident == 2:
					launch_delay = 0.42
				var directions: Array[String] = [
					"Carry the caretaker across the gap to the gold lantern.",
					"Ride the blue current to the upper shelter. Glide in to set the sage down.",
					"Glide between the falling beams and reach the gold lantern.",
				]
				_confirm(Route.SANCTUARY_REFUGES[resident], "Gold lantern", directions[resident])
	elif _at_exit():
		_finish_chapter([
			{"speaker": "SAGE", "text": "The bells ring for everyone you brought home. Remember that sound when you reach the Amrita."},
			{"speaker": "GARUDA", "text": "I will. Which road takes me to the sky?"},
			{"speaker": "SAGE", "text": "The forest road, if you can open it. Take a vessel from the river."},
		])


func _show_rescue_leg() -> void:
	if progress >= Route.SANCTUARY_RESIDENTS.size():
		_open_exit("Everyone is safe. The eastern shrine is open.")
		return
	_mark(Route.SANCTUARY_RESIDENTS[progress], Route.SANCTUARY_NAMES[progress])
	if progress > 0:
		hud.set_objective("%d of 3 safe. Reach the %s." % [progress, String(Route.SANCTUARY_NAMES[progress]).to_lower()])


func _act_label(verb: String) -> String:
	return verb + ("  ·  Act" if OS.has_feature("mobile") else "  ·  F / Y")


func _update_roof(delta: float) -> void:
	launch_delay -= delta
	if launch_delay <= 0.0 and garuda.position.x > 1490.0 and garuda.position.x < 2025.0:
		roof_warnings.append({"x": clampf(garuda.position.x + garuda.velocity.x * 0.36, 1540.0, 2030.0), "time": 0.0})
		launch_delay = 2.45
		AudioManager.play_sfx("impact_armor", -10.0, 0.65)
	for i in range(roof_warnings.size() - 1, -1, -1):
		var fall: Dictionary = roof_warnings[i]
		fall["time"] += delta
		if fall["time"] > 1.56:
			roof_warnings.remove_at(i)
		elif fall["time"] > 0.88:
			var debris := Vector2(fall["x"], -80.0 + (float(fall["time"]) - 0.88) * 1050.0)
			if _near(debris, 57.0):
				garuda.take_damage(1, Vector2(-160, -140))


func _setup_fire(fires: Array) -> void:
	cooled.resize(fires.size())
	cooled.fill(false)
	current_zones.clear()
	if chapter == 5:
		for i in progress:
			cooled[i] = true
		current_zones.assign(Route.FOREST_THERMALS)
		return
	for point: Vector2 in fires:
		current_zones.append(Rect2(point.x - 245, point.y - 335, 205, 345))


func _mark_fire_pool(pools: Array) -> void:
	var next := cooled.find(false)
	if next < 0:
		_open_exit("The smoke is lifting. Fly to the eastern shrine.")
	else:
		_mark(pools[next], "Fill vessel")
		hud.set_objective("Fill at the blue pool. Fires cleared  %d / %d" % [next, cooled.size()])


func _update_fire(delta: float, interact: bool, pools: Array, fires: Array) -> void:
	fire_prompt = ""
	water_preview.clear()
	var next := cooled.find(false)
	if next < 0:
		if chapter == 5 and _at_exit():
			_finish_chapter([
				{"speaker": "TRAVELER", "text": "The forest road is open again. Look for Nila in the court below. She knows the way into the clouds."},
			])
		return
	var pool: Vector2 = pools[next]
	var flame: Vector2 = fires[next]
	if garuda.carrying_passenger.is_empty() and water_drops.is_empty() and _near(pool, 116.0):
		fire_prompt = _act_label("Fill vessel")
		fire_prompt_position = pool - Vector2(0, 75)
		if interact:
			_set_cargo("water")
			_mark(flame - Vector2(0, 186), "Release water above the fire")
			hud.set_objective("Fly above the fire. Drop when the water trail lights up.")
			fire_prompt = ""
			AudioManager.play_sfx("water_splash", -5.0)
	elif garuda.carrying_passenger == "water":
		var origin := garuda.position + Vector2(0, 20)
		var fall := Vector2(garuda.velocity.x * 0.13, 250)
		if interact:
			water_drops.append({"position": origin, "velocity": fall})
			_set_cargo("")
		else:
			_preview_water(origin, fall, flame)
	for i in fires.size():
		var point: Vector2 = fires[i]
		if not cooled[i] and Rect2(point.x - 43, point.y - 128, 86, 147).has_point(garuda.position):
			garuda.take_damage(1, Vector2(-170.0 * garuda.facing, -220.0))
	if not water_drops.is_empty():
		var drop := water_drops[0]
		drop["velocity"] += Vector2(0, 620.0 * delta)
		drop["position"] += drop["velocity"] * delta
		var impact: Vector2 = drop["position"]
		if _water_contacts(impact, flame):
			water_drops.clear()
			cooled[next] = true
			AudioManager.play_sfx("water_splash")
			_impact(flame, Color("#a9edff"), 165.0)
			if chapter == 5:
				progress += 1
				_save_perch()
			if chapter == 9 and not cooled.has(false):
				_save_trial(1)
			else:
				_mark_fire_pool(pools)
		elif impact.y > 720.0:
			water_drops.clear()
			_mark_fire_pool(pools)


func _water_contacts(point: Vector2, flame: Vector2) -> bool:
	return absf(flame.x - point.x) <= 116.0 and point.y >= flame.y - 112.0 and point.y <= flame.y + 45.0


func _preview_water(origin: Vector2, fall: Vector2, flame: Vector2) -> void:
	water_on_target = false
	for i in range(1, 25):
		var t := i * 0.041
		var point := origin + fall * t + Vector2(0, 310.0 * t * t)
		if point.y > 695.0:
			break
		water_preview.append(point)
		if _water_contacts(point, flame):
			water_on_target = true
			fire_prompt_position = garuda.position - Vector2(0, 83)
			fire_prompt = _act_label("Drop water")
			return


func _update_court(delta: float) -> void:
	if progress < Route.COURT_GATES.size():
		var gap: Rect2 = Route.COURT_GATES[progress]
		var point := garuda.position
		var inside_y := point.y >= gap.position.y + 15.0 and point.y <= gap.end.y - 15.0
		if absf(point.x - gap.get_center().x) < 220.0:
			local_prompt_point = gap.position + Vector2(gap.size.x * 0.5, -17)
			local_prompt = "Hold Fold" if not garuda.in_precision_form else "Fly through"
		if point.x >= gap.position.x - 19.0 and previous_x < gap.end.x:
			if not inside_y or not garuda.in_precision_form:
				var edge := gap.position.x - 20.0 if previous_x < gap.position.x else previous_x
				garuda.position.x = minf(point.x, edge)
				garuda.velocity.x = minf(0.0, garuda.velocity.x)
			elif point.x >= gap.end.x:
				progress += 1
				_save_perch()
				_impact(gap.get_center(), Color("#dba8ff"), 104.0)
				AudioManager.play_sfx("pickup", -4.0)
				_mark_court()
	_update_court_serpents(delta)
	if progress == Route.COURT_GATES.size() and _at_exit():
		_finish_chapter([
			{"speaker": "NILA", "text": "Arka’s followers wanted you to bring back more than the bargain requires. The old storm road is yours if you can fly it."},
			{"speaker": "NILA", "text": "Beyond the clouds stand three protections. Fire, a wheel, and two guardians. Remember how you crossed the forest."},
		])


func _mark_court() -> void:
	if progress >= Route.COURT_GATES.size():
		_open_exit("Nila is waiting beyond the last gallery.")
	else:
		_mark(Route.COURT_GATES[progress].get_center(), "Crystal opening")
		hud.set_objective("Fold through the violet opening  %d / 3" % (progress + 1))


func _update_court_serpents(delta: float) -> void:
	if progress < 1 or progress > Route.COURT_HEADS.size():
		court_attack = -1
		return
	var index := progress - 1
	var source: Vector2 = Route.COURT_HEADS[index]
	if court_attack != index:
		court_attack = index
		court_clock = 2.15
		court_hit = true
	court_clock += delta
	if court_clock >= 2.15 and _near(source, 510.0):
		court_clock = 0.0
		court_lane = clampf(garuda.position.y, 155.0, 485.0)
		court_hit = false
		AudioManager.play_sfx("colossus_roar", -12.0, 1.25)
	if not court_hit and court_clock >= 0.91 and court_clock < 1.47:
		var head := court_head(index)
		if _near(head, 65.0):
			court_hit = true
			garuda.take_damage(1, Vector2(-210, -130))


func court_head(index: int) -> Vector2:
	var source: Vector2 = Route.COURT_HEADS[index]
	if court_attack != index:
		return source
	var stretch := sin(clampf((court_clock - 0.89) / 0.91, 0.0, 1.0) * PI)
	return source.lerp(Vector2(source.x - 340.0, court_lane), stretch)


func _update_storm(delta: float) -> void:
	if progress < Route.SKY_MARKS.size() and _near(Route.SKY_MARKS[progress], 126.0):
		_impact(Route.SKY_MARKS[progress], Color("#b7f3ff"), 130.0)
		progress += 1
		_save_perch()
		_mark_sky()
		lightning_warning = false
		lightning_clock = 0.0
		AudioManager.play_sfx("pickup", -4.0)
	if progress < Route.SKY_MARKS.size():
		_update_lightning(delta)
	if progress == Route.SKY_MARKS.size() and _at_exit(175.0):
		_finish_chapter([
			{"speaker": "GARUDA", "text": "I thought the storm would never end. The palaces are close enough now to see their lamps."},
		])


func _mark_sky() -> void:
	if progress >= Route.SKY_MARKS.size():
		_open_exit("The flock has cleared the storm. Fly to the sunlit gate.")
	else:
		_mark(Route.SKY_MARKS[progress], "Brass perch")
		hud.set_objective("Ride the blue current to perch %d / 3." % (progress + 1))


func _update_lightning(delta: float) -> void:
	lightning_clock += delta
	var next: Vector2 = Route.SKY_MARKS[progress]
	var previous: Vector2 = Route.SKY_MARKS[progress - 1] if progress > 0 else Vector2(263, 540)
	var left := previous.x + 150.0
	var right := next.x - 125.0
	if not lightning_warning:
		if lightning_clock >= (2.8 if progress == 0 else 1.62) and garuda.position.x > left - 38.0:
			lightning_clock = 0.0
			lightning_x = clampf(garuda.position.x + garuda.velocity.x * 0.3, left, right)
			lightning_warning = true
			lightning_hit = false
			AudioManager.play_sfx("impact_armor", -8.0, 0.68)
		return
	if lightning_clock >= STORM_STRIKE_END:
		lightning_warning = false
		lightning_clock = 0.0
	elif lightning_clock > STORM_WINDUP and not lightning_hit and absf(garuda.position.x - lightning_x) < STORM_STRIKE_WIDTH:
		if dust_timer <= 0.0 or not _near(dust_origin, 170.0):
			lightning_hit = true
			garuda.take_damage(1, Vector2(-180.0, -140.0))


func _update_wardens(delta: float) -> void:
	if warden_idx >= Route.WARDENS.size():
		if _at_exit():
			_finish_chapter([
				{"speaker": "WARDEN", "text": "You turned our light aside and spared us. The vault is open. What you do with the nectar will matter more than how you reached it."},
			])
		return
	var source: Vector2 = Route.WARDENS[warden_idx]
	if guard_open > 0.0:
		guard_open = maxf(0.0, guard_open - delta)
		if _near(source, WARDEN_SEAL_RADIUS) and garuda.is_diving and garuda.velocity.y > 0.0:
			_strike_guard(source)
		elif guard_open == 0.0:
			_mark(source, "Shield bearer")
			hud.set_objective("Shield restored. Face the next blue bolt.")
		return
	guard_gust_ready = false
	if bolt_live:
		if bolt_reflected:
			bolt_position = bolt_position.move_toward(source, 830.0 * delta)
			if bolt_position.distance_to(source) < 35.0:
				bolt_live = false
				guard_open = 5.7
				guard_gust_ready = false
				_mark(source, "Dive at the seal")
				hud.set_objective("Shield broken! Fly above the gold ring, then Dive.")
				_impact(source, Color("#ffda91"), 155.0)
				AudioManager.play_sfx("impact_strike")
			return
		bolt_position += bolt_velocity * delta
		guard_gust_ready = _guard_bolt_in_range() and garuda.tempest_cooldown <= 0.0
		if _near(bolt_position, 34.0):
			bolt_live = false
			garuda.take_damage(1, bolt_velocity.normalized() * 225.0)
		elif bolt_position.distance_to(source) > 1100.0:
			bolt_live = false
		return
	if guard_charge > 0.0:
		guard_charge = maxf(0.0, guard_charge - delta)
		if guard_charge == 0.0:
			bolt_position = source
			var direction := source.direction_to(guard_aim)
			bolt_velocity = (Vector2.LEFT if direction.is_zero_approx() else direction) * (250.0 + warden_idx * 48.0)
			bolt_live = true
			bolt_reflected = false
			launch_delay = 1.12
			AudioManager.play_sfx("tempest_gust", -8.0, 0.86)
		return
	launch_delay = maxf(launch_delay - delta, 0.0)
	if launch_delay == 0.0 and _near(source, 730.0):
		guard_charge = 1.0 - warden_idx * 0.08
		guard_aim = garuda.position + garuda.velocity.limit_length(340.0) * (0.13 * warden_idx)
		if guard_aim.distance_to(source) < 95.0:
			guard_aim = source + Vector2(-garuda.facing * 110.0, 35.0)
		hud.hide_hint()
		hud.set_objective("Face the blue bolt. Gust when the cue lights up.")
		AudioManager.play_sfx("impact_armor", -11.0, 1.18)


func _guard_bolt_in_range() -> bool:
	var offset := bolt_position - garuda.position
	return offset.length() <= WARDEN_GUST_RANGE and offset.x * garuda.facing >= -44.0


func _mark_guard() -> void:
	var seals_left := 4 - warden_idx - guard_hits
	hud.update_boss_health(0 if warden_idx == 3 else seals_left, 4, warden_idx < 3, "THE CELESTIAL GUARD")
	if warden_idx >= Route.WARDENS.size():
		_open_exit("The last seal is broken. Fly to the vault gate.")
	else:
		_mark(Route.WARDENS[warden_idx], "Shield bearer %d / 3" % (warden_idx + 1))
		hud.set_objective("Approach shield bearer %d / 3." % (warden_idx + 1))


func _strike_guard(source: Vector2) -> void:
	guard_open = 0.0
	guard_hits += 1
	launch_delay = 1.5
	garuda.bounce_off_target(Vector2(-garuda.facing * 0.35, -1), true)
	_impact(source, Color("#ffd384"), 235.0)
	AudioManager.play_sfx("stone_shatter", -2.0, 1.2)
	if guard_hits == WARDEN_SEALS[warden_idx]:
		warden_idx += 1
		guard_hits = 0
		progress = warden_idx
		_save_perch()
	_mark_guard()


func _setup_vault_stage() -> void:
	match stage:
		0:
			_setup_fire(Route.VAULT_FIRES)
			_mark_fire_pool(Route.VAULT_POOLS)
		1:
			_mark(Vector2(1885, 450), "Beyond the wheel")
			hud.set_objective("Climb over the wheel or glide below the blade tips.")
			hud.show_hint("The gold arc marks the wheel’s reach. Steer around it to the far lantern.")
		2:
			serpent_origin = elapsed
			_mark(Route.VAULT_SERPENTS[0], "Twin guardians")
			hud.update_boss_health(2, 2, true, "THE TWIN GUARDIANS")
			hud.set_objective("Bait the lunge. Gust when the serpent's jaws glow blue.")
			hud.show_hint("Watch for the red lunge warning. Move clear, then Gust at the blue jaws as the serpent pulls back.")


func _save_trial(next_stage: int) -> void:
	stage = next_stage
	current_zones.clear()
	water_drops.clear()
	water_preview.clear()
	fire_prompt = ""
	GameState.trial_checkpoint = stage
	GameState.save_progress_async()
	garuda.heal_full()
	_setup_vault_stage()
	AudioManager.play_sfx("awaken", -4.0)


func _update_vault(delta: float, interact: bool) -> void:
	match stage:
		0:
			_update_fire(delta, interact, Route.VAULT_POOLS, Route.VAULT_FIRES)
			if stage == 0 and garuda.position.x > 1392.0:
				garuda.position.x = 1392.0
				garuda.velocity.x = minf(garuda.velocity.x, 0.0)
		1:
			var offset := garuda.position - Route.WHEEL
			var sample := CelestialArt.WHEEL_PIVOT + offset.rotated(-wheel_angle()) / CelestialArt.WHEEL_SCALE
			if CelestialArt.WHEEL.has_point(sample) and wheel_image.get_pixelv(Vector2i(sample)).a > 0.60:
				garuda.take_damage(1, offset.normalized() * 280.0)
			if garuda.position.x > 1875.0 and garuda.position.y > 315.0 and garuda.position.y < 640.0:
				_impact(Vector2(1885, 460), Color("#ffe0a0"), 138.0)
				_save_trial(2)
		2:
			var active := serpent_defeated.find(false)
			if active >= 0:
				var cycle := serpent_clock(active)
				if cycle > 1.11 and cycle < 1.78 and _near(serpent_head(active), 66.0):
					garuda.take_damage(1, Vector2(-260.0, -120.0))
			elif _near(Route.AMRITA, 118.0):
				local_prompt = _act_label("Lift Amrita")
				local_prompt_point = Route.AMRITA - Vector2(0, 88)
				if not interact:
					return
				_set_cargo("amrita")
				_impact(Route.AMRITA, Color("#ffdfa1"), 205.0)
				_finish_chapter([
					{"speaker": "GARUDA", "text": "After all this, it fits in one hand. Mother, I’m bringing it home."},
				])


func wheel_angle() -> float:
	return elapsed * 1.02


func serpent_clock(index: int) -> float:
	return fposmod(elapsed - serpent_origin, 4.2 + float(index) * 0.18)


func serpent_open(index: int) -> bool:
	var cycle := serpent_clock(index)
	return serpent_defeated.find(false) == index and cycle >= 1.78 and cycle < 3.45


func serpent_head(index: int) -> Vector2:
	var cycle := serpent_clock(index)
	var lunge := 0.0
	if serpent_defeated.find(false) == index:
		lunge = sin(clampf((cycle - 1.05) / 1.6, 0.0, 1.0) * PI) * (188.0 + index * 36.0)
	return Route.VAULT_SERPENTS[index] + Vector2(-lunge, sin(elapsed * 3.5 + index) * 14.0)


func _update_homecoming(interact: bool) -> void:
	var stop: Vector2 = Route.HOME_LANTERNS[progress]
	if not _near(stop, 111.0):
		return
	var steady := garuda.velocity.length() <= 325.0
	local_prompt = _act_label(Route.HOME_ACTIONS[progress]) if steady else "Glide down beside the lantern"
	local_prompt_point = stop - Vector2(0, 85)
	if not interact or not steady:
		return
	_impact(stop, Color("#ffd7a1"), 120.0)
	match progress:
		0:
			_speak([
				{"speaker": "VISHNU", "text": "You have carried immortality and kept your promise. I grant you the life you chose to leave untouched. When the time comes, fly beside me."},
				{"speaker": "GARUDA", "text": "I will come when you call. First, I owe my mother a landing."},
			])
			progress += 1
		1:
			_speak([
				{"speaker": "INDRA", "text": "The nectar cannot remain with the court."},
				{"speaker": "GARUDA", "text": "Let them release my mother when I set it down. Take it back as soon as she is free."},
				{"speaker": "INDRA", "text": "You have my word."},
			])
			progress += 1
		2:
			_set_cargo("")
			_speak([
				{"speaker": "KADRU", "text": "You brought the Amrita. The bargain is paid. Vinata is free."},
				{"speaker": "INDRA", "text": "And the nectar returns with me."},
			])
			progress += 1
		3:
			_finish_chapter([
				{"speaker": "VINATA", "text": "Come here. Your cloth is all tangled."},
				{"speaker": "GARUDA", "text": "I thought about you every time it caught the wind."},
				{"speaker": "VINATA", "text": "Then sit with me awhile. The wind can wait."},
			])
			return
	_save_perch()
	_mark_home()


func _mark_home() -> void:
	_mark(Route.HOME_LANTERNS[progress], Route.HOME_ACTIONS[progress])
	hud.set_objective([
		"Carry the Amrita to the cloud shrine.",
		"Land by Indra’s lantern on the ridge.",
		"Set down the Amrita to free Vinata.",
		"Land beside your mother.",
	][progress])


func _on_gust(origin: Vector2, direction: Vector2) -> void:
	gust_origin = origin
	gust_direction = direction
	gust_flash = 0.44
	if chapter == 7:
		for point: Vector2 in Route.SKY_DUST:
			if _gust_reaches(point - Vector2(0, 25), origin, direction):
				dust_origin = point - Vector2(0, 40)
				dust_timer = 3.3
				break
	elif chapter == 8 and bolt_live and not bolt_reflected and _guard_bolt_in_range():
		bolt_reflected = true
		guard_gust_ready = false
		_impact(bolt_position, Color("#a5e5ff"), 93.0)
		hud.set_objective("Bolt returned. Follow it to the shield.")
		AudioManager.play_sfx("pickup", -2.0, 1.15)
	elif chapter == 9 and stage == 2:
		for i in Route.VAULT_SERPENTS.size():
			if serpent_open(i) and _gust_reaches(serpent_head(i), origin, direction):
				serpent_defeated[i] = true
				serpent_origin = elapsed
				_impact(serpent_head(i), Color("#ffe0a0"), 180.0)
				AudioManager.play_sfx("impact_strike")
				var remaining := serpent_defeated.count(false)
				hud.update_boss_health(remaining, 2, remaining > 0, "THE TWIN GUARDIANS")
				if remaining == 0:
					_confirm(Route.AMRITA, "The Amrita", "Land at the pedestal and lift the Amrita.")
				else:
					_mark(Route.VAULT_SERPENTS[serpent_defeated.find(false)], "Remaining guardian")
				break


func _gust_reaches(point: Vector2, origin: Vector2, direction: Vector2) -> bool:
	var offset := point - origin
	return offset.length() <= GUST_REACH and (offset.length() < 52.0 or offset.normalized().dot(direction) > 0.42)


func _open_exit(description: String) -> void:
	var exit_height := 128.0 if chapter == 7 else 467.0
	_confirm(Vector2(float(region["length"]) - 125.0, exit_height), "Eastern landing", description)


func _at_exit(height := 510.0) -> bool:
	return garuda.position.x > float(region["length"]) - 175.0 and absf(garuda.position.y - height) < 92.0


func _speak(lines: Array[Dictionary]) -> void:
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	hud.set_cinematic_bars(true)
	hud.start_dialogue(lines)
	await hud.dialogue_finished
	hud.set_cinematic_bars(false)
	garuda.input_enabled = true
	_sync_touch_controls()


func _finish_chapter(lines: Array[Dictionary]) -> void:
	finished = true
	_sync_touch_controls()
	objective_label = ""
	hud.update_waypoint_indicator(Vector2.ZERO, false)
	hud.set_objective("")
	hud.hide_hint()
	await _speak(lines)
	garuda.input_enabled = false
	if chapter < GameState.LAST_CHAPTER:
		GameState.start_late_chapter(chapter + 1)
		get_tree().reload_current_scene()
	else:
		garuda.trigger_cloth_adjust_effect()
		GameState.journey_complete = true
		GameState.save_progress_async()
		hud.show_finale_screen()


func _on_defeat(message: String) -> void:
	if garuda.input_enabled:
		garuda.input_enabled = false
		hud.show_defeat_screen(message)


func _retry() -> void:
	if chapter == GameState.LAST_CHAPTER and GameState.journey_complete:
		GameState.start_late_chapter(chapter)
	get_tree().reload_current_scene()


func _restart_journey() -> void:
	GameState.reset_new_journey()
	get_tree().change_scene_to_file(GameState.OPENING_SCENE)


func _return_to_title() -> void:
	get_tree().change_scene_to_file(GameState.TITLE_SCENE)
