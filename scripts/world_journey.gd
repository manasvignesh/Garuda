extends Node2D

enum StoryPhase {
	DAWN_INTRO,
	RETRIEVE_LAMP,
	RETURN_TO_VINATA,
	KADRU_REVEAL,
	DEPARTURE,
	VALLEY_TO_HERMITAGE,
	SAGE_TRIAL,
	SAGE_RETURN,
	SAGE_COMPLETION,
	OCEAN_APPROACH,
	SAILOR_PICKUP,
	RESCUE_SAILOR,
	COLOSSUS_EMERGENCE,
	COLOSSUS_BATTLE,
	SAILOR_REVEALS_PASSAGE,
	HIGH_ROCK_ARCH,
	GORGE_APPROACH,
	DHARA_MEET,
	GUARDIAN_EMERGENCE,
	GUARDIAN_BATTLE,
	LEDGE_COLLAPSE,
	CATCH_DHARA,
	CARRY_DHARA_TO_SANCTUARY,
	FINALE,
}

var phase: StoryPhase = StoryPhase.DAWN_INTRO
var _flight_lesson := 0
var _time: float = 0.0
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration := 0.0
var _camera_lead := Vector2(48, -49)
var _ocean_blend: float = 0.0
var _storm_blend: float = 0.0
var _hermitage_storm_blend: float = 0.0
var _mountain_blend: float = 0.0
var _gorge_blend: float = 0.0
var _title_shown: bool = false
var _ch2_banner_shown: bool = false
var _sage_completed: bool = false
var _armor_hint_shown: bool = false
var _barrier_hint_shown: bool = false
var _guardian_hint_shown: bool = false
var _water_splash_cd: float = 0.0
var _ambient_birds: Array[Dictionary] = []
var _water_ripples: Array[Dictionary] = []
var _loose_stones: Array[Dictionary] = []
var _loose_stone_timer: float = 0.8
var _sailor_on_safe_island: bool = false
var _sailor_approach_hint := false
var _dhara_falling: bool = false
var _dhara_fall_vel_y: float = 0.0
var _dhara_catch_retry_lock: bool = false
var _dhara_attempts := 0
var _ledge_tween: Tween
var _mountain_attempt := 0

# Directed cinematic camera override (world position + zoom)
var _cam_override_active: bool = false
var _cam_override_world: Vector2 = Vector2.ZERO
var _cam_override_zoom: Vector2 = Vector2(1.0, 1.0)

# Active story waypoint & soft east boundary to prevent random wandering
var _active_waypoint: Vector2 = Vector2.ZERO
var _active_waypoint_label: String = ""
var _waypoint_enabled: bool = false
var _soft_east_bound_x: float = INF

@onready var garuda: Garuda = $Garuda
@onready var camera: Camera2D = $Camera2D
@onready var hud: GameHUD = $GameHUD
@onready var atmosphere_fx: AtmosphereFX = $AtmosphereFX
@onready var biome_tint: ColorRect = $ColorGradeLayer/BiomeTint

@onready var vinata_sprite: Sprite2D = $StoryActors/Vinata
@onready var vinata_chains: Line2D = $StoryActors/VinataChains
@onready var kadru_sprite: Sprite2D = $StoryActors/Kadru
@onready var sage_sprite: Sprite2D = $StoryActors/Sage
@onready var lamp_node: Area2D = $StoryActors/SacredLamp
@onready var lantern_basket_node: Area2D = $StoryActors/LanternBasket
@onready var amrita_vision: Sprite2D = $StoryActors/AmritaVision
@onready var vessel_sprite: Sprite2D = $StoryActors/Vessel
@onready var sailor_sprite: Sprite2D = $StoryActors/Sailor
@onready var dhara_sprite: Sprite2D = $StoryActors/Dhara
@onready var collapsing_ledge: StaticBody2D = $Terrain/CollapsingLedge

@onready var colossus: OceanColossus = $OceanColossus
@onready var guardian: StoneGuardian = $StoneGuardian
@onready var barrier_1: CrackedBarrier = $Barriers/CrackedBarrier1

@onready var colossus_wall_east: StaticBody2D = $WorldBounds/ColossusEastWall
@onready var colossus_wall_west: StaticBody2D = $WorldBounds/ColossusWestWall
@onready var guardian_wall_east: StaticBody2D = $WorldBounds/GuardianEastWall
@onready var guardian_wall_west: StaticBody2D = $WorldBounds/GuardianWestWall

@onready var hermitage_cliff_updraft: WindUpdraft = $Updrafts/HermitageCliffUpdraft
@onready var updraft_left: WindUpdraft = $Updrafts/ColossusUpdraftLeft
@onready var updraft_right: WindUpdraft = $Updrafts/ColossusUpdraftRight
@onready var shoal_draft: WindUpdraft = $Updrafts/ShoalDraft
@onready var refuge_draft: WindUpdraft = $Updrafts/RefugeDraft
@onready var arch_draft: WindUpdraft = $Updrafts/ArchDraft
@onready var guardian_dust_updraft: WindUpdraft = $Updrafts/GuardianDustUpdraft
@onready var mist_gate_1: StormMistGate = $MistGates/StormMistGate1
@onready var mist_gate_2: StormMistGate = $MistGates/StormMistGate2

@onready var bg_dawn_sky: Sprite2D = $ParallaxBG/DawnSkyLayer/Sprite2D
@onready var bg_dawn_mid: Sprite2D = $ParallaxBG/DawnMidLayer/Sprite2D
@onready var bg_ocean_sky: Sprite2D = $ParallaxBG/OceanSkyLayer/Sprite2D
@onready var bg_ocean_storm: Sprite2D = $ParallaxBG/OceanStormLayer/Sprite2D
@onready var bg_mountain: Sprite2D = $ParallaxBG/MountainLayer/Sprite2D
@onready var bg_gorge_sky: Sprite2D = $ParallaxBG/GorgeSkyLayer/Sprite2D
@onready var bg_gorge_mid: Sprite2D = $ParallaxBG/GorgeMidLayer/Sprite2D
@onready var water_fx: Node2D = $WaterSurfaceFX


func _ready() -> void:
	garuda.motion_advanced.connect(_update_camera)
	garuda.relocated.connect(_snap_camera)
	atmosphere_fx.set_camera(camera)
	_init_ambient_birds()
	_connect_signals()

	# Initial actor visibility
	kadru_sprite.visible = false
	kadru_sprite.modulate.a = 0.0
	vinata_chains.visible = false
	amrita_vision.visible = false
	amrita_vision.modulate.a = 0.0
	lantern_basket_node.visible = false
	updraft_left.active = false
	updraft_right.active = false
	guardian_dust_updraft.active = false
	_set_colossus_walls(false)
	_set_guardian_walls(false)

	if GameState.start_chapter == 3 or GameState.current_checkpoint == GameState.Checkpoint.MOUNTAIN_GORGE:
		_start_from_mountain_checkpoint()
	elif GameState.start_chapter == 2 or GameState.current_checkpoint == GameState.Checkpoint.OCEAN_COLOSSUS:
		_start_from_colossus_checkpoint()
	elif GameState.current_checkpoint == GameState.Checkpoint.SAGE_HERMITAGE:
		_resume_from_hermitage()
	else:
		_start_from_dawn_opening()


func _init_ambient_birds() -> void:
	_ambient_birds.clear()
	for i in range(16):
		_ambient_birds.append({
			"x": 180.0 + i * 440.0,
			"y": 105.0 + (i % 4) * 52.0,
			"speed": 68.0 + (i % 3) * 26.0,
			"phase": float(i) * 0.9,
			"fleeing": false,
		})


func _connect_signals() -> void:
	garuda.momentum_changed.connect(hud.update_momentum)
	garuda.died.connect(_on_garuda_died)
	garuda.tempest_gust_fired.connect(_on_tempest_gust_fired)
	garuda.tempest_readiness_changed.connect(hud.update_tempest_readiness)
	garuda.momentum_surge_triggered.connect(_on_momentum_surge)
	lamp_node.body_entered.connect(_on_lamp_body_entered)
	lantern_basket_node.body_entered.connect(_on_lantern_basket_entered)

	colossus.armor_deflected.connect(_on_colossus_armor_deflected)
	colossus.crown_struck.connect(_on_colossus_crown_struck)
	colossus.tempest_awakening_triggered.connect(_on_tempest_awakening)
	colossus.defeated.connect(_on_colossus_defeated)
	colossus.request_camera_shake.connect(trigger_camera_shake)
	colossus.request_shockwave.connect(_on_request_shockwave)

	barrier_1.shattered.connect(_on_barrier_shattered)
	barrier_1.bumped_without_momentum.connect(_on_barrier_bumped)

	guardian.armor_deflected.connect(_on_guardian_armor_deflected)
	guardian.seam_struck.connect(_on_guardian_seam_struck)
	guardian.momentum_awakening_triggered.connect(_on_momentum_awakening)
	guardian.defeated.connect(_on_guardian_defeated)
	guardian.request_camera_shake.connect(trigger_camera_shake)
	guardian.request_shockwave.connect(_on_request_shockwave)
	guardian.request_rock_shards.connect(_on_request_rock_shards)
	guardian.dust_updraft_pulse.connect(_on_guardian_dust_pulse)
	guardian.guidance_changed.connect(_on_guardian_guidance)

	hud.retry_checkpoint_requested.connect(_on_retry_checkpoint)
	hud.restart_journey_requested.connect(_on_restart_journey)
	hud.return_to_title_requested.connect(_on_return_to_title)
	hud.pause_overlay.visibility_changed.connect(_refresh_touch_controls, CONNECT_DEFERRED)
	mist_gate_1.dispersed.connect(_update_mist_route)
	mist_gate_2.dispersed.connect(_update_mist_route)


func _configure_touch_controls(enable: bool) -> void:
	if not enable:
		PillowfortGamepad.clear_controls()
		return
	var cfg := {
		"dpad": "wasd",
		"a": {"label": "Flap", "key": "Space"},
		"b": {"label": "Dive", "key": "Shift"},
	}
	if GameState.has_tempest_wings:
		cfg["x"] = {"label": "Gust", "key": "X"}
	PillowfortGamepad.set_controls(cfg)


func _refresh_touch_controls() -> void:
	_configure_touch_controls(not get_tree().paused and garuda.input_enabled and not hud.is_dialogue_active())


func _set_waypoint(world_pos: Vector2, label_text: String, objective_text: String, east_bound: float = INF) -> void:
	_active_waypoint = world_pos
	_active_waypoint_label = label_text
	_waypoint_enabled = true
	_soft_east_bound_x = east_bound
	hud.set_objective(objective_text)


func _clear_waypoint(objective_text: String = "", east_bound: float = INF) -> void:
	_waypoint_enabled = false
	_soft_east_bound_x = east_bound
	hud.set_objective(objective_text)
	hud.update_waypoint_indicator(Vector2.ZERO, false)


func _set_camera_override(world_pos: Vector2, zoom_val: float = 1.0) -> void:
	_cam_override_active = true
	_cam_override_world = world_pos
	_cam_override_zoom = Vector2(zoom_val, zoom_val)


func _clear_camera_override() -> void:
	_cam_override_active = false


func _snap_camera() -> void:
	_camera_lead = Vector2(48, -49)
	camera.position = _cam_override_world if _cam_override_active else garuda.global_position + _camera_lead
	camera.reset_physics_interpolation()
	camera.reset_smoothing()


# ==============================================================================
# CHAPTER I — THE PROMISE
# ==============================================================================

func _start_from_dawn_opening() -> void:
	phase = StoryPhase.DAWN_INTRO
	garuda.reset_for_checkpoint(Vector2(395.0, 500.0))
	garuda.input_enabled = false
	garuda.facing = 1
	lamp_node.visible = true
	lamp_node.global_position = Vector2(538.0, 510.0)
	lantern_basket_node.visible = false
	_sailor_on_safe_island = false
	_dhara_falling = false
	hud.set_carrying_badge("")
	hud.set_cinematic_bars(true)
	_clear_waypoint("", 1520.0)

	# Intimate dawn framing on Vinata and Garuda
	_set_camera_override(Vector2(495.0, 470.0), 1.12)
	AudioManager.play_music("vinata", 1.2)
	hud.show_chapter_banner("CHAPTER I — THE PROMISE", 3.0)

	garuda.cutscene_walk_target_x = 472.0
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

	# Vinata gently adjusts Garuda's crimson cloth
	garuda.trigger_cloth_adjust_effect()
	atmosphere_fx.spawn_shockwave(Vector2(490.0, 485.0), Color(1.0, 0.86, 0.44, 0.65), 110.0, 0.5)

	hud.start_dialogue([
		{"speaker": "VINATA", "text": "Come closer, Garuda. Let me straighten your sash before you fly."},
		{"speaker": "VINATA", "text": "The wind has caught our sacred lamp! Follow it to the banyan cliff."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Directed gust carries the sacred lamp across the courtyard while the camera tracks it!
	AudioManager.play_sfx("dive_whoosh", -3.0, 1.15)
	atmosphere_fx.spawn_shockwave(lamp_node.global_position, Color(1.0, 0.90, 0.52, 0.72), 140.0, 0.45)
	_set_camera_override(Vector2(1130.0, 340.0), 0.96)
	var tw := create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(lamp_node, "global_position", Vector2(1280.0, 265.0), 1.10)
	await tw.finished
	if not is_inside_tree():
		return

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.RETRIEVE_LAMP
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_flight_lesson = 0
	_set_waypoint(Vector2(1280.0, 265.0), "Sacred Lamp", "Recover the lamp from the banyan cliff.", 1540.0)
	hud.show_hint("Hold %s to take flight. Steer right toward the gold current." % hud.flap_prompt(), 0.0)


func _on_lamp_body_entered(body: Node2D) -> void:
	if phase != StoryPhase.RETRIEVE_LAMP or not (body is Garuda):
		return
	GameState.lamp_retrieved = true
	lamp_node.visible = false
	AudioManager.play_sfx("pickup", -1.0)
	atmosphere_fx.spawn_shockwave(lamp_node.global_position, Color(1.0, 0.88, 0.44, 0.85), 145.0, 0.42)
	phase = StoryPhase.RETURN_TO_VINATA
	_set_waypoint(Vector2(560.0, 470.0), "Mother Vinata", "Glide back west and land beside Mother Vinata", 1540.0)
	hud.show_hint("Release %s to glide. Ease off steering as you land beside Vinata." % hud.flap_prompt(), 0.0)


func _trigger_kadru_sequence() -> void:
	phase = StoryPhase.KADRU_REVEAL
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	garuda.facing = 1
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_clear_waypoint("", 1540.0)
	_set_camera_override(Vector2(615.0, 440.0), 1.06)

	AudioManager.fade_to_silence(1.3)
	kadru_sprite.visible = true
	var tw := create_tween()
	tw.tween_property(kadru_sprite, "modulate:a", 1.0, 0.95)
	await tw.finished
	if not is_inside_tree():
		return

	vinata_chains.visible = true
	AudioManager.play_sfx("impact_armor", -3.0, 0.8)
	trigger_camera_shake(6.0, 0.25)

	hud.start_dialogue([
		{"speaker": "KADRU", "text": "Your wager is lost, Vinata. By your own word, you are bound to serve me and my serpents."},
		{"speaker": "GARUDA", "text": "Deception! You rigged that wager—release my mother at once!"},
		{"speaker": "VINATA", "text": "Garuda, stop! Strength without understanding breaks what it tries to save."},
		{"speaker": "KADRU", "text": "If the eagle wishes to buy his mother's freedom, let him bring us Amrita—the celestial nectar of immortality."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Tilt camera skyward to reveal the distant celestial realm of Amrita
	amrita_vision.visible = true
	amrita_vision.global_position = Vector2(675.0, 185.0)
	_set_camera_override(Vector2(675.0, 260.0), 0.98)
	AudioManager.play_sfx("awaken", -4.0, 1.08)
	var vtw := create_tween()
	vtw.tween_property(amrita_vision, "modulate:a", 0.96, 1.05)
	await get_tree().create_timer(1.45).timeout
	if not is_inside_tree():
		return

	_set_camera_override(Vector2(575.0, 450.0), 1.08)
	hud.start_dialogue([
		{"speaker": "KADRU", "text": "Guarded by divine fire, the spinning wheel, and the gods themselves. Bring it, and Vinata goes free."},
		{"speaker": "VINATA", "text": "Promise me only this, my son: do not lose yourself."},
		{"speaker": "GARUDA", "text": "I promise, Mother. I will cross every sea and storm—and I will bring you home."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	var fade_out := create_tween()
	fade_out.set_parallel(true)
	fade_out.tween_property(kadru_sprite, "modulate:a", 0.0, 0.85)
	fade_out.tween_property(amrita_vision, "modulate:a", 0.0, 0.85)
	fade_out.chain().tween_callback(func() -> void:
		kadru_sprite.visible = false
		amrita_vision.visible = false
	)

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.DEPARTURE
	garuda.input_enabled = true
	_configure_touch_controls(true)
	AudioManager.play_music("vinata", 1.2)
	_set_waypoint(Vector2(2150.0, 420.0), "Dawn Cliff", "Walk to the Dawn Cliff edge and leap into the sky", 5050.0)
	hud.show_hint("Cross east to the Dawn Cliff and leap into the open sky!", 6.0)


func _trigger_sage_encounter() -> void:
	GameState.sage_met = true
	phase = StoryPhase.SAGE_TRIAL
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	garuda.heal_full()
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_set_camera_override(Vector2(4520.0, 430.0), 1.04)
	AudioManager.play_music("vinata", 1.3)

	hud.start_dialogue([
		{"speaker": "WISE SAGE", "text": "Shelter here from the squall, child of Vinata. Few wings climb this ridge carrying a vow so heavy."},
		{"speaker": "GARUDA", "text": "I seek the celestial Amrita to free my mother. Yet these mountain winds throw me off course."},
		{"speaker": "WISE SAGE", "text": "Do not fight the gale—listen to the stone. When storm wind strikes a cliff face, it rushes upward along the mountain surface."},
		{"speaker": "WISE SAGE", "text": "Ah! That gust has knocked my lantern basket down into the lower cliff alcove. Ride the rising cliff wind to bring it back!"},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Gust blows the fallen lantern basket down to the lower cliff alcove
	lantern_basket_node.visible = true
	lantern_basket_node.global_position = Vector2(4550.0, 465.0)
	AudioManager.play_sfx("dive_whoosh", -2.5, 0.96)
	_set_camera_override(Vector2(4220.0, 460.0), 0.94)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(lantern_basket_node, "global_position", Vector2(4080.0, 505.0), 1.25)
	await tw.finished
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_set_waypoint(Vector2(4080.0, 505.0), "Lantern Basket", "Dive to the lower alcove & retrieve the Fallen Lantern Basket", 4980.0)
	hud.show_hint("Glide down west to the alcove, then ride the rising cliff-face wind back up to the Sage!", 7.0)


func _on_lantern_basket_entered(body: Node2D) -> void:
	if phase != StoryPhase.SAGE_TRIAL or not (body is Garuda):
		return
	GameState.lantern_basket_retrieved = true
	lantern_basket_node.visible = false
	AudioManager.play_sfx("pickup", -1.0, 1.08)
	atmosphere_fx.spawn_shockwave(lantern_basket_node.global_position, Color(1.0, 0.86, 0.45, 0.85), 140.0, 0.4)
	phase = StoryPhase.SAGE_RETURN
	_set_waypoint(Vector2(4610.0, 434.0), "Wise Sage", "Ride the mountain-surface updraft back up to the Sage", 4980.0)
	hud.show_hint("Basket secured! Ride the rising cliff wind right beside the rock wall back up to the Sage!", 6.0)


func _trigger_sage_completion() -> void:
	if _sage_completed:
		return
	_sage_completed = true
	phase = StoryPhase.SAGE_COMPLETION
	GameState.set_checkpoint(GameState.Checkpoint.SAGE_HERMITAGE)
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	garuda.heal_full()
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_clear_waypoint("", INF)
	_set_camera_override(Vector2(4640.0, 420.0), 1.02)

	# Storm clouds part gently above the hermitage with a warm golden blessing!
	AudioManager.play_sfx("awaken", -6.0, 1.08)
	atmosphere_fx.spawn_shockwave(sage_sprite.global_position, Color(1.0, 0.90, 0.56, 0.36), 130.0, 0.72)

	hud.start_dialogue([
		{"speaker": "WISE SAGE", "text": "Well flown! Now you see how the earth itself lifts those who read the wind."},
		{"speaker": "WISE SAGE", "text": "Beyond this ridge lies the Great Ocean—and beyond its waves, the mountain passes leading toward the heavens."},
		{"speaker": "WISE SAGE", "text": "Remember: Lord Vishnu guards the balance of worlds out of dharma, not malice. When the sea rises against you, ride the outer wind—never fight the vortex head-on."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Reveal the sunlit ocean route to the east
	_set_camera_override(Vector2(5250.0, 390.0), 0.92)
	await get_tree().create_timer(1.15).timeout
	if not is_inside_tree():
		return

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.OCEAN_APPROACH
	garuda.input_enabled = true
	_configure_touch_controls(true)
	AudioManager.play_music("flight", 1.5)
	_set_waypoint(Vector2(6420.0, 520.0), "Ocean Route", "Soar east across the sunlit islands toward the Ocean", 6660.0)
	hud.show_hint("The storm clears! Follow the sunlit wind east toward the Great Ocean.", 6.0)


# ==============================================================================
# CHAPTER II — THE OCEAN THAT PULLS THE SKY
# ==============================================================================

func _start_from_colossus_checkpoint() -> void:
	if GameState.ocean_checkpoint != GameState.OceanCheckpoint.SHOALS:
		_resume_ocean_checkpoint()
		return
	GameState.set_ocean_checkpoint(GameState.OceanCheckpoint.SHOALS)
	phase = StoryPhase.OCEAN_APPROACH
	_sage_completed = true
	_ch2_banner_shown = true
	_ocean_blend = 1.0
	_storm_blend = 0.0
	_hermitage_storm_blend = 0.0
	_gorge_blend = 0.0
	_title_shown = true
	lamp_node.visible = false
	lantern_basket_node.visible = false
	_sailor_on_safe_island = false
	_sailor_approach_hint = false
	sailor_sprite.visible = true
	sailor_sprite.position = Vector2(6418.0, 552.0)
	colossus.reset_for_battle()
	guardian.reset_for_battle()
	updraft_left.active = false
	updraft_right.active = false
	shoal_draft.active = true
	refuge_draft.active = false
	arch_draft.active = false
	_set_colossus_walls(false)
	_set_guardian_walls(false)
	garuda.reset_for_checkpoint(Vector2(5480.0, 340.0))
	garuda.facing = 1
	hud.set_carrying_badge("")
	hud.set_cinematic_bars(false)
	AudioManager.play_music("flight", 1.0)
	_configure_touch_controls(true)
	hud.show_chapter_banner("CHAPTER II — THE OCEAN THAT PULLS THE SKY", 3.4)
	_set_waypoint(Vector2(6420.0, 505.0), "Stranded Sailor", "Follow the shoals and come down beside the damaged boat.", 6630.0)
	hud.show_hint("Catch the blue current over the shoals. Ease off your dive when you reach the sail.", 7.0)


func _trigger_sailor_pickup() -> void:
	if GameState.sailor_met:
		return
	GameState.sailor_met = true
	phase = StoryPhase.SAILOR_PICKUP
	garuda.input_enabled = false
	garuda.velocity = Vector2(20.0, -15.0)
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_set_camera_override(Vector2(6560.0, 490.0), 1.02)

	hud.start_dialogue([
		{"speaker": "STRANDED SAILOR", "text": "The keel is split. See that lamp on the far rock? My brother tends it."},
		{"speaker": "GARUDA", "text": "Hold my arm. I’ll bring you to the lamp."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Garuda lifts the sailor — carrying changes flight weight!
	sailor_sprite.visible = false
	garuda.set_carrying_passenger("sailor")
	hud.set_carrying_badge("sailor")
	AudioManager.play_sfx("wingbeat", -1.0, 0.82)
	atmosphere_fx.spawn_shockwave(garuda.global_position, Color(0.85, 0.96, 1.0, 0.72), 115.0, 0.35)

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.RESCUE_SAILOR
	shoal_draft.active = false
	refuge_draft.active = true
	garuda.velocity = Vector2(120.0, -252.0)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_set_waypoint(Vector2(6870.0, 510.0), "Lantern Refuge", "Carry the sailor through the sea wind and land by the lamp.", 7040.0)
	hud.show_hint("Flap into the rising wind, then release your flap and descend toward the lamp.", 6.5)


func _trigger_sailor_delivered_and_colossus() -> void:
	GameState.sailor_rescued = true
	_sailor_on_safe_island = true
	refuge_draft.active = false
	garuda.set_carrying_passenger("")
	hud.set_carrying_badge("")
	sailor_sprite.visible = true
	sailor_sprite.position = Vector2(6788.0, 506.0)
	sailor_sprite.rotation = 0.0
	AudioManager.play_sfx("pickup", -2.0, 1.05)

	# Eerie calm & whirlpool emergence!
	phase = StoryPhase.COLOSSUS_EMERGENCE
	GameState.set_ocean_checkpoint(GameState.OceanCheckpoint.REFUGE)
	garuda.input_enabled = false
	garuda.velocity = Vector2(30.0, -25.0)
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_clear_waypoint("", INF)

	# Birds flee upward and music drops into eerie silence
	for b in _ambient_birds:
		b["fleeing"] = true
	AudioManager.fade_to_silence(1.1)
	_set_camera_override(Vector2(7150.0, 440.0), 0.90)
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return

	hud.start_dialogue([
		{"speaker": "STRANDED SAILOR", "text": "The birds have turned back. Garuda, look at the water. It’s running out from under the boat."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	_set_colossus_walls(true)
	updraft_left.active = true
	updraft_right.active = true
	_set_camera_override(Vector2(7420.0, 390.0), 0.80)
	atmosphere_fx.trigger_lightning_flash(7420.0)
	colossus.begin_emergence()
	await get_tree().create_timer(1.85).timeout
	if not is_inside_tree():
		return

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	AudioManager.play_music("colossus", 0.9)
	phase = StoryPhase.COLOSSUS_BATTLE
	garuda.relocate(Vector2(6910, 330))
	garuda.velocity = Vector2(35.0, -140.0)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_show_ocean_combat_guidance()


func _on_colossus_armor_deflected() -> void:
	if not _armor_hint_shown:
		_armor_hint_shown = true
		hud.show_hint("The crown opens after a lunge or breaker. Wait for the gold ring, then dive through it.", 5.5)


func _on_colossus_crown_struck(remaining_hp: int, _hit_pos: Vector2) -> void:
	if remaining_hp == OceanColossus.BREAKERS_HP:
		GameState.set_ocean_checkpoint(GameState.OceanCheckpoint.BREAKERS)
		garuda.heal_full()
		hud.show_chapter_banner("THE BREAKERS — Climb above the crest", 1.8)
		_show_ocean_combat_guidance()
	elif remaining_hp <= 0:
		garuda.input_enabled = false
		garuda.velocity = Vector2.ZERO
		hud.set_objective("")
		hud.hide_hint()


func _on_tempest_awakening() -> void:
	GameState.ocean_checkpoint = GameState.OceanCheckpoint.TEMPEST
	GameState.unlock_tempest_wings()
	garuda.input_enabled = false
	_configure_touch_controls(false)
	hud.set_cinematic_bars(true)
	AudioManager.play_sfx("awaken", 1.0)
	trigger_camera_shake(10.0, 0.5)
	atmosphere_fx.spawn_shockwave(garuda.global_position, Color(0.75, 0.96, 1.0, 0.95), 260.0, 0.55)

	hud.show_chapter_banner("AWAKENING — TEMPEST WINGS", 3.4)
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return

	hud.start_dialogue([
		{"speaker": "GARUDA", "text": "I can feel where the storm wants to go. Let it come."},
		{"speaker": "TEMPEST WINGS", "text": "Face an incoming water orb and gust with E or X. The wind will carry the orb back to the crown."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	hud.set_cinematic_bars(false)
	garuda.heal_full()
	garuda.relocate(Vector2(7020, 284))
	garuda.velocity = Vector2(45, -90)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_show_ocean_combat_guidance()


func _on_tempest_gust_fired(origin: Vector2, direction: Vector2) -> void:
	if phase != StoryPhase.GUARDIAN_BATTLE:
		atmosphere_fx.spawn_shockwave(origin, Color(0.78, 0.96, 1.0, 0.78), 150.0, 0.35)
	colossus.handle_tempest_gust(origin, direction)
	guardian.handle_tempest_gust(origin, direction)
	if phase == StoryPhase.GORGE_APPROACH:
		_clear_canyon_debris(origin, direction)
	if phase == StoryPhase.HIGH_ROCK_ARCH:
		var gate := mist_gate_2 if mist_gate_1.is_dispersed else mist_gate_1
		gate.try_disperse(origin, direction)


func _on_momentum_surge(origin: Vector2, _direction: Vector2) -> void:
	atmosphere_fx.spawn_shockwave(origin, Color(1.0, 0.86, 0.38, 0.72), 115.0, 0.3)


func _on_colossus_defeated() -> void:
	phase = StoryPhase.SAILOR_REVEALS_PASSAGE
	GameState.set_ocean_checkpoint(GameState.OceanCheckpoint.PASSAGE)
	_set_colossus_walls(false)
	updraft_left.active = false
	updraft_right.active = false
	garuda.heal_full()
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	_configure_touch_controls(false)
	hud.set_cinematic_bars(true)

	AudioManager.play_music("vinata", 1.8)
	hud.show_chapter_banner("VICTORY — THE OCEAN CALMS", 3.0)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return

	# Sailor reveals the hidden mountain passage through the High Rock Arch!
	hud.start_dialogue([
		{"speaker": "STRANDED SAILOR", "text": "There’s the reef again. When the mist breaks, look for the arch. The current behind it will carry you inland."},
	])
	await hud.dialogue_finished
	if not is_inside_tree():
		return

	# Brief dramatic look-ahead toward the High Rock Arch
	_set_camera_override(Vector2(9360.0, 360.0), 0.88)
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return

	_begin_mist_passage()


func _resume_ocean_checkpoint() -> void:
	var checkpoint := GameState.ocean_checkpoint
	_sage_completed = true
	_ch2_banner_shown = true
	_title_shown = true
	_sailor_on_safe_island = true
	GameState.sailor_met = true
	GameState.sailor_rescued = true
	GameState.has_tempest_wings = checkpoint >= GameState.OceanCheckpoint.TEMPEST
	GameState.colossus_defeated = checkpoint == GameState.OceanCheckpoint.PASSAGE
	lamp_node.hide()
	lantern_basket_node.hide()
	sailor_sprite.show()
	sailor_sprite.position = Vector2(6788, 506)
	sailor_sprite.rotation = 0.0
	shoal_draft.active = false
	refuge_draft.active = false
	_ocean_blend = 1.0
	_clear_camera_override()
	hud.set_cinematic_bars(false)
	hud.set_carrying_badge("")
	_armor_hint_shown = false

	if GameState.colossus_defeated:
		colossus.reset_for_battle()
		garuda.reset_for_checkpoint(Vector2(8470, 321))
		_begin_mist_passage()
	else:
		var remaining_hp := OceanColossus.TOTAL_HP
		if checkpoint == GameState.OceanCheckpoint.TEMPEST:
			remaining_hp = OceanColossus.TEMPEST_HP
		elif checkpoint == GameState.OceanCheckpoint.BREAKERS:
			remaining_hp = OceanColossus.BREAKERS_HP
		phase = StoryPhase.COLOSSUS_BATTLE
		_storm_blend = 1.0
		colossus.reset_for_battle(remaining_hp)
		garuda.reset_for_checkpoint(Vector2(6980, 325))
		garuda.velocity = Vector2(30.0, -105.0)
		_set_colossus_walls(true)
		updraft_left.active = true
		updraft_right.active = true
		arch_draft.active = false
		colossus.begin_emergence(false)
		_configure_touch_controls(true)
		AudioManager.play_music("colossus", 0.55)
		_show_ocean_combat_guidance()
	garuda.facing = 1
	camera.reset_smoothing()


func _show_ocean_combat_guidance() -> void:
	var objective := "Evade the lunge, then dive through the gold crown ring."
	var hint := "Blue currents lift you. After the lunge, hold S or Shift to strike the exposed crown."
	if colossus.hp <= OceanColossus.BREAKERS_HP:
		objective = "Climb over the breakers and finish the Colossus."
		hint = "Fly above the marked wave line. Reflect a water orb or dive when the crown opens."
	elif colossus.hp <= OceanColossus.TEMPEST_HP:
		objective = "Turn the water orbs back with Tempest Wings."
		hint = "Face an orb and press E or X as it approaches. You can still dive through a gold crown ring."
	_clear_waypoint(objective)
	hud.show_hint(hint, 7.0)


func _begin_mist_passage() -> void:
	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.HIGH_ROCK_ARCH
	garuda.input_enabled = true
	_set_colossus_walls(false)
	updraft_left.active = false
	updraft_right.active = false
	arch_draft.active = true
	mist_gate_1.reset_mist()
	mist_gate_2.reset_mist()
	_configure_touch_controls(true)
	AudioManager.play_music("flight", 1.25)
	_update_mist_route()
	hud.show_hint("Face the mist and gust with E or X. The arch current will carry you toward the upper bank.", 7.0)


func _update_mist_route() -> void:
	if phase != StoryPhase.HIGH_ROCK_ARCH:
		return
	if not mist_gate_1.is_dispersed:
		_set_waypoint(mist_gate_1.global_position, "Reef mist", "Clear the reef mist with Tempest Wings.", mist_gate_1.global_position.x + 30.0)
	elif not mist_gate_2.is_dispersed:
		_set_waypoint(mist_gate_2.global_position, "Upper mist", "Take the current up and clear the mist over the arch.", mist_gate_2.global_position.x + 30.0)
	else:
		_set_waypoint(Vector2(10050, 365), "Mountain passage", "Glide through the clearing toward the mountain pass.")
		arch_draft.active = false


# ==============================================================================
# CHAPTER III — THE MOUNTAIN THAT MOVES
# ==============================================================================

func _start_from_mountain_checkpoint() -> void:
	_mountain_attempt += 1
	var checkpoint := GameState.mountain_checkpoint
	GameState.set_mountain_checkpoint(checkpoint)
	phase = StoryPhase.GORGE_APPROACH
	_ocean_blend = 0.0
	_storm_blend = 0.0
	_hermitage_storm_blend = 0.0
	_mountain_blend = 1.0
	_gorge_blend = 1.0
	_title_shown = true
	lamp_node.visible = false
	lantern_basket_node.visible = false
	_dhara_falling = false
	_dhara_catch_retry_lock = false
	_dhara_attempts = 0
	_barrier_hint_shown = false
	_guardian_hint_shown = false
	_loose_stones.clear()
	_loose_stone_timer = 0.8
	GameState.has_tempest_wings = true
	GameState.has_momentum_strike = checkpoint >= GameState.MountainCheckpoint.MOMENTUM
	GameState.dhara_met = checkpoint >= GameState.MountainCheckpoint.GUARDIAN
	GameState.guardian_defeated = checkpoint >= GameState.MountainCheckpoint.RESCUE
	GameState.dhara_caught = checkpoint == GameState.MountainCheckpoint.CARRY
	dhara_sprite.visible = true
	dhara_sprite.position = Vector2(12410.0, 424.0)
	dhara_sprite.rotation = 0.0
	if _ledge_tween and _ledge_tween.is_valid():
		_ledge_tween.kill()
	collapsing_ledge.visible = true
	collapsing_ledge.position = Vector2(14560.0, 415.0)
	collapsing_ledge.get_node("CollisionShape2D").set_deferred("disabled", false)
	colossus.reset_for_battle()
	guardian.reset_for_battle()
	barrier_1.reset_barrier()
	updraft_left.active = false
	updraft_right.active = false
	guardian_dust_updraft.active = false
	_set_colossus_walls(false)
	_set_guardian_walls(false)
	garuda.reset_for_checkpoint(Vector2(10680.0, 420.0))
	garuda.facing = 1
	hud.set_carrying_badge("")
	hud.set_cinematic_bars(false)
	AudioManager.play_music("mountain", 1.1)
	_configure_touch_controls(true)
	if checkpoint >= GameState.MountainCheckpoint.GUIDE:
		barrier_1.open_passage()
	match checkpoint:
		GameState.MountainCheckpoint.CANYON:
			_show_canyon_route()
		GameState.MountainCheckpoint.GUIDE:
			garuda.reset_for_checkpoint(Vector2(11840, 354))
			_show_dhara_route()
		GameState.MountainCheckpoint.GUARDIAN, GameState.MountainCheckpoint.MOMENTUM, GameState.MountainCheckpoint.FRACTURE:
			var remaining := StoneGuardian.TOTAL_HP
			if checkpoint == GameState.MountainCheckpoint.MOMENTUM:
				remaining = StoneGuardian.MOMENTUM_HP
			elif checkpoint == GameState.MountainCheckpoint.FRACTURE:
				remaining = StoneGuardian.FRACTURE_HP
			dhara_sprite.position = Vector2(14560, 315)
			guardian.reset_for_battle(remaining)
			_set_guardian_walls(true)
			garuda.reset_for_checkpoint(Vector2(13215, 295))
			phase = StoryPhase.GUARDIAN_BATTLE
			guardian.begin_emergence(false)
			_show_guardian_guidance()
		GameState.MountainCheckpoint.RESCUE, GameState.MountainCheckpoint.CARRY:
			collapsing_ledge.hide()
			collapsing_ledge.get_node("CollisionShape2D").set_deferred("disabled", true)
			if checkpoint == GameState.MountainCheckpoint.RESCUE:
				_begin_dhara_catch_sequence()
			else:
				garuda.reset_for_checkpoint(Vector2(14690, 240))
				_begin_dhara_escort()
	camera.reset_smoothing()


func _enter_chapter_three() -> void:
	phase = StoryPhase.GORGE_APPROACH
	GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.CANYON)
	dhara_sprite.visible = true
	dhara_sprite.position = Vector2(12410.0, 424.0)
	collapsing_ledge.visible = true
	collapsing_ledge.position = Vector2(14560.0, 415.0)
	collapsing_ledge.get_node("CollisionShape2D").set_deferred("disabled", false)
	AudioManager.play_music("mountain", 1.5)
	_show_canyon_route()


func _show_canyon_route() -> void:
	hud.show_chapter_banner("CHAPTER III — THE MOUNTAIN THAT MOVES", 3.6)
	_set_waypoint(Vector2(11380, 400), "Cracked Barrier", "Use the canyon current and dive into the cracked barrier.", 11405.0)
	hud.show_hint("Gust to clear falling stones. Climb the blue current, then dive toward the cracks with S or Shift.", 8.0)


func _show_dhara_route() -> void:
	_set_waypoint(Vector2(12410, 452), "Dhara’s overlook", "Descend beside Dhara on the eastern overlook.", 12600.0)


func _on_barrier_bumped() -> void:
	if not _barrier_hint_shown:
		_barrier_hint_shown = true
		hud.show_hint("Ordinary flight bounces off the rock! Ride the updraft behind you high, then Dive (S / Shift) into the glowing cracks!", 6.5)


func _on_barrier_shattered(world_pos: Vector2) -> void:
	GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.GUIDE)
	trigger_camera_shake(14.0, 0.4)
	atmosphere_fx.spawn_shockwave(world_pos, Color(1.0, 0.84, 0.36, 0.95), 240.0, 0.45)
	atmosphere_fx.spawn_rock_shards(world_pos, 18)
	_show_dhara_route()


func _trigger_dhara_encounter() -> void:
	if GameState.dhara_met:
		return
	var attempt := _mountain_attempt
	GameState.dhara_met = true
	phase = StoryPhase.DHARA_MEET
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	garuda.heal_full()
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_set_camera_override(Vector2(12350.0, 410.0), 1.04)

	hud.start_dialogue([
		{"speaker": "DHARA", "text": "I guide people through these passes. Until this morning, that ridge was a mile farther east."},
		{"speaker": "GARUDA", "text": "Then I’ll need to get past whatever moved it."},
		{"speaker": "DHARA", "text": "Watch its fist. After it strikes, the dust rises and the stone opens at the seams. I’ll signal from the far ledge."},
	])
	await hud.dialogue_finished
	if not is_inside_tree() or attempt != _mountain_attempt:
		return

	# Dhara moves ahead to the eastern overlook ledge (which will collapse after the battle!)
	dhara_sprite.position = Vector2(14560.0, 315.0)
	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.GORGE_APPROACH
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_set_waypoint(Vector2(13300.0, 380.0), "Colossal Gorge", "Enter the colossal gorge east to confront the Stone Guardian")
	hud.show_hint("Continue east into the colossal canyon to confront the Stone Guardian!", 5.5)


func _trigger_guardian_emergence() -> void:
	var attempt := _mountain_attempt
	phase = StoryPhase.GUARDIAN_EMERGENCE
	GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.GUARDIAN)
	garuda.input_enabled = false
	garuda.velocity = Vector2(30.0, -25.0)
	_configure_touch_controls(false)
	hud.hide_hint()
	hud.set_cinematic_bars(true)
	_clear_waypoint("")

	AudioManager.fade_to_silence(1.1)
	_set_camera_override(Vector2(13820.0, 370.0), 0.80)
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or attempt != _mountain_attempt or phase != StoryPhase.GUARDIAN_EMERGENCE:
		return

	_set_guardian_walls(true)
	guardian.begin_emergence()
	await get_tree().create_timer(1.88).timeout
	if not is_inside_tree() or attempt != _mountain_attempt or phase != StoryPhase.GUARDIAN_EMERGENCE:
		return

	_clear_camera_override()
	hud.set_cinematic_bars(false)
	AudioManager.play_music("mountain", 0.8)
	phase = StoryPhase.GUARDIAN_BATTLE
	garuda.relocate(Vector2(13215, 297))
	garuda.velocity = Vector2(65, -105)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_show_guardian_guidance()


func _show_guardian_guidance() -> void:
	var objective := "Evade the fist, then dive into the open seam."
	var hint := "Let the fist fall. Ride the gold dust upward and dive through the bright ring."
	if guardian.hp <= StoneGuardian.FRACTURE_HP:
		objective = "Dodge the attack, then face the blue stone."
		hint = "Gust (E or controller X) sends it into his chest. Dive (S / Shift or controller B) through the gold ring that opens there."
	elif guardian.hp <= StoneGuardian.MOMENTUM_HP:
		objective = "Dodge the sweep and slam, then strike with Momentum."
		hint = "The sweep leads into a slam. Climb over the ground waves and dive through the gold ring."
	_clear_waypoint(objective)
	hud.show_hint(hint, 7.0)


func _on_guardian_armor_deflected() -> void:
	if not _guardian_hint_shown:
		_guardian_hint_shown = true
		if guardian.hp <= StoneGuardian.FRACTURE_HP:
			if not guardian.counter_seal_open():
				hud.show_hint("Face the blue stone and Gust to open the chest seal.", 4.0)
		else:
			hud.show_hint("Wait for the gold ring, then build speed and dive through it.", 5.5)


func _on_guardian_seam_struck(remaining_hp: int, _hit_pos: Vector2) -> void:
	if remaining_hp == StoneGuardian.FRACTURE_HP:
		GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.FRACTURE)
		_guardian_hint_shown = false
		garuda.heal_full()
		hud.show_chapter_banner("THE FRACTURE — The gorge comes loose", 1.8)
		_show_guardian_guidance()
	elif remaining_hp <= 0:
		garuda.velocity = Vector2.ZERO
		garuda.input_enabled = false
		hud.set_objective("")
		hud.hide_hint()


func _on_momentum_awakening() -> void:
	var attempt := _mountain_attempt
	GameState.mountain_checkpoint = GameState.MountainCheckpoint.MOMENTUM
	GameState.unlock_momentum_strike()
	garuda.input_enabled = false
	_configure_touch_controls(false)
	hud.set_cinematic_bars(true)
	AudioManager.play_sfx("awaken", 1.0)
	AudioManager.play_sfx("momentum_boom", 0.0, 1.05)
	trigger_camera_shake(12.0, 0.5)
	atmosphere_fx.spawn_shockwave(garuda.global_position, Color(1.0, 0.86, 0.36, 0.96), 280.0, 0.55)

	hud.show_chapter_banner("AWAKENING — MOMENTUM STRIKE", 3.4)
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or attempt != _mountain_attempt:
		return

	hud.start_dialogue([
		{"speaker": "MOMENTUM STRIKE", "text": "Build speed in a dive, then flap to carry that speed into a climb. A charged dive can break the Guardian’s seals."},
	])
	await hud.dialogue_finished
	if not is_inside_tree() or attempt != _mountain_attempt:
		return

	hud.set_cinematic_bars(false)
	garuda.heal_full()
	garuda.relocate(Vector2(13215, 270))
	garuda.velocity = Vector2(45, -90)
	garuda.input_enabled = true
	_configure_touch_controls(true)
	_show_guardian_guidance()


func _on_guardian_dust_pulse(active: bool) -> void:
	if active:
		guardian_dust_updraft.global_position.x = guardian.lift_x()
		guardian_dust_updraft.reset_physics_interpolation()
	guardian_dust_updraft.active = active


func _on_guardian_guidance(message: String) -> void:
	if phase == StoryPhase.GUARDIAN_BATTLE:
		if guardian.beat == StoneGuardian.Beat.COUNTER or guardian.counter_seal_open():
			hud.hide_hint()
		hud.set_objective(message)


func _on_guardian_defeated(world_pos: Vector2) -> void:
	phase = StoryPhase.LEDGE_COLLAPSE
	GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.RESCUE)
	_set_guardian_walls(false)
	guardian_dust_updraft.active = false
	garuda.heal_full()
	atmosphere_fx.spawn_shockwave(world_pos, Color(1.0, 0.88, 0.44, 0.95), 360.0, 0.7)
	trigger_camera_shake(16.0, 1.6)
	atmosphere_fx.spawn_rock_shards(Vector2(14560.0, 415.0), 22)

	# Collapsing gorge climax — Dhara's ledge gives way!
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	_configure_touch_controls(false)
	hud.set_cinematic_bars(true)
	dhara_sprite.visible = true
	dhara_sprite.position = Vector2(14560.0, 315.0)
	_set_camera_override(Vector2(14460.0, 360.0), 0.92)

	hud.show_chapter_banner("THE GORGE COLLAPSES — Reach Dhara", 2.0)
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree() or phase != StoryPhase.LEDGE_COLLAPSE:
		return

	AudioManager.play_sfx("stone_shatter", 1.5, 0.82)
	atmosphere_fx.spawn_rock_shards(collapsing_ledge.global_position, 24)
	collapsing_ledge.get_node("CollisionShape2D").set_deferred("disabled", true)
	_ledge_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_ledge_tween.tween_property(collapsing_ledge, "position:y", 860.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_begin_dhara_catch_sequence()


func _begin_dhara_catch_sequence() -> void:
	_clear_camera_override()
	hud.set_cinematic_bars(false)
	phase = StoryPhase.CATCH_DHARA
	_dhara_falling = true
	_dhara_catch_retry_lock = false
	_dhara_fall_vel_y = 65.0
	dhara_sprite.visible = true
	dhara_sprite.position = Vector2(14560.0, 295.0)
	dhara_sprite.rotation = 0.0
	var recover_height := minf(float(_dhara_attempts), 3.0) * 23.0
	garuda.reset_for_checkpoint(Vector2(14300.0, 121.0 + recover_height))
	garuda.velocity = Vector2(365.0, -56.0)
	garuda.facing = 1
	garuda.input_enabled = true
	_configure_touch_controls(true)
	camera.reset_smoothing()
	_set_waypoint(dhara_sprite.global_position, "Dhara", "Dive east to catch Dhara.")
	hud.show_hint("Steer right and hold S or Shift to intercept her fall.", 5.0)


func _on_dhara_caught() -> void:
	GameState.dhara_caught = true
	GameState.set_mountain_checkpoint(GameState.MountainCheckpoint.CARRY)
	_dhara_falling = false
	Engine.time_scale = 1.0
	garuda.velocity = Vector2(280.0, -390.0)
	AudioManager.play_sfx("awaken", 0.5, 1.12)
	AudioManager.play_sfx("wingbeat", 0.0, 0.88)
	atmosphere_fx.spawn_shockwave(garuda.global_position, Color(1.0, 0.90, 0.48, 0.95), 240.0, 0.5)
	trigger_camera_shake(9.0, 0.3)
	_begin_dhara_escort()


func _begin_dhara_escort() -> void:
	dhara_sprite.hide()
	garuda.set_carrying_passenger("dhara")
	hud.set_carrying_badge("dhara")
	phase = StoryPhase.CARRY_DHARA_TO_SANCTUARY
	AudioManager.play_music("vinata", 1.8)
	_set_waypoint(Vector2(15345, 418), "Sanctuary landing", "Carry Dhara through the last updraft and land by the sanctuary.")
	hud.show_hint("Use the gold current to clear the gap, then release your flap and descend to the landing.", 6.5)


func _trigger_sanctuary_finale() -> void:
	var attempt := _mountain_attempt
	phase = StoryPhase.FINALE
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	garuda.set_carrying_passenger("")
	hud.set_carrying_badge("")
	_configure_touch_controls(false)
	_clear_waypoint("")
	hud.hide_hint()
	hud.set_cinematic_bars(true)

	# Set Dhara down safely on the Sanctuary Vista Ledge
	dhara_sprite.visible = true
	dhara_sprite.position = Vector2(15340.0, 396.0)
	_set_camera_override(Vector2(15320.0, 390.0), 1.0)
	AudioManager.play_music("vinata", 2.0)

	hud.start_dialogue([
		{"speaker": "DHARA", "text": "I thought I knew every safe foothold in that gorge. Thank you for coming back for me."},
		{"speaker": "GARUDA", "text": "Can you walk? The lamps are just ahead. We’ll go together."},
	])
	await hud.dialogue_finished
	if not is_inside_tree() or attempt != _mountain_attempt:
		return

	hud.set_cinematic_bars(false)
	_clear_camera_override()
	GameState.start_late_chapter(4)
	get_tree().change_scene_to_file(GameState.ASCENT_SCENE)


# ==============================================================================
# FRAME UPDATE, CAMERA, ATMOSPHERE, TRIGGERS, & GUIDANCE
# ==============================================================================

func _physics_process(delta: float) -> void:
	_time += delta
	if _water_splash_cd > 0.0:
		_water_splash_cd = maxf(0.0, _water_splash_cd - delta)

	_enforce_soft_story_bounds()
	_update_atmosphere(delta)
	_update_story_triggers(delta)
	_update_water_interaction()
	_update_ambient_birds(delta)
	_update_water_ripples(delta)
	_update_canyon_loose_stones(delta)
	water_fx.queue_redraw()


func _process(_delta: float) -> void:
	_update_waypoint_hud()


func _enforce_soft_story_bounds() -> void:
	if _soft_east_bound_x < 1e9 and garuda.input_enabled and garuda.global_position.x > _soft_east_bound_x:
		garuda.global_position.x = _soft_east_bound_x
		garuda.velocity.x = minf(garuda.velocity.x, 0.0)


func _update_camera(delta: float) -> void:
	if _cam_override_active:
		camera.zoom = camera.zoom.lerp(_cam_override_zoom, 1.0 - exp(-3.0 * delta))
		camera.position = _cam_override_world
	else:
		var in_boss := (
			phase == StoryPhase.COLOSSUS_EMERGENCE
			or phase == StoryPhase.COLOSSUS_BATTLE
			or phase == StoryPhase.GUARDIAN_EMERGENCE
			or phase == StoryPhase.GUARDIAN_BATTLE
		)
		var target_zoom := Vector2(0.80, 0.80) if in_boss else Vector2(0.96, 0.96)
		if phase == StoryPhase.CATCH_DHARA:
			target_zoom = Vector2(0.88, 0.88)
		camera.zoom = camera.zoom.lerp(target_zoom, 1.0 - exp(-2.4 * delta))

		var look_ahead_x := clampf(garuda.velocity.x * 0.27, -155.0, 145.0)
		var target_lead := Vector2(155.0 if in_boss else 48.0 + look_ahead_x, -49.0)
		if phase == StoryPhase.GUARDIAN_BATTLE:
			target_lead.x = clampf((guardian.global_position.x + 140.0 - garuda.global_position.x) * 0.30, -215.0, 210.0)
			if guardian.counter_seal_open():
				var to_seal := guardian.counter_seal_position() - garuda.global_position
				target_lead.x = clampf(to_seal.x * 0.45, -275.0, 275.0)
				target_lead.y = clampf((to_seal.y - 115.0) * 0.35, -115.0, 80.0)
		_camera_lead = _camera_lead.lerp(target_lead, 1.0 - exp(-3.3 * delta))
		camera.position = garuda.global_position + _camera_lead

	if GameState.reduced_effects:
		_shake_timer = 0.0
		_shake_intensity = 0.0
		camera.offset = Vector2.ZERO
	elif _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta / maxf(Engine.time_scale, 0.01))
		var falloff := pow(_shake_timer / _shake_duration, 1.8) * _shake_intensity
		var shake_time := Time.get_ticks_msec() * 0.001
		camera.offset = Vector2(
			sin(shake_time * 40.0) * falloff,
			sin(shake_time * 53.0 + 0.9) * falloff * 0.64
		)
	else:
		_shake_intensity = 0.0
		camera.offset = camera.offset.lerp(Vector2.ZERO, 10.0 * delta)


func trigger_camera_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, minf(intensity * 0.42, 7.0))
	_shake_timer = maxf(_shake_timer, duration)
	_shake_duration = _shake_timer


func _update_atmosphere(delta: float) -> void:
	var gx := garuda.global_position.x
	var target_gorge := clampf((gx - 9950.0) / 850.0, 0.0, 1.0)
	_gorge_blend = lerpf(_gorge_blend, target_gorge, 2.5 * delta)

	var target_ocean := clampf((gx - 5000.0) / 850.0, 0.0, 1.0) * (1.0 - _gorge_blend)
	_ocean_blend = lerpf(_ocean_blend, target_ocean, 2.8 * delta)

	var in_hermitage_squall := (
		(phase == StoryPhase.VALLEY_TO_HERMITAGE and gx > 3550.0)
		or phase == StoryPhase.SAGE_TRIAL
		or phase == StoryPhase.SAGE_RETURN
	)
	var target_h_storm := 0.72 if in_hermitage_squall else 0.0
	_hermitage_storm_blend = lerpf(_hermitage_storm_blend, target_h_storm, 1.8 * delta)

	var target_storm := 1.0 if (phase == StoryPhase.COLOSSUS_EMERGENCE or phase == StoryPhase.COLOSSUS_BATTLE) else 0.0
	_storm_blend = lerpf(_storm_blend, target_storm, 1.4 * delta)

	var target_mountain := clampf((gx - 8550.0) / 1100.0, 0.0, 1.0) * (1.0 - _gorge_blend * 0.85) if GameState.colossus_defeated else 0.0
	_mountain_blend = lerpf(_mountain_blend, target_mountain, 2.0 * delta)

	var dawn_alpha := clampf(1.0 - _ocean_blend - _gorge_blend, 0.0, 1.0)
	bg_dawn_sky.modulate.a = dawn_alpha
	bg_dawn_mid.modulate.a = dawn_alpha
	bg_ocean_sky.modulate.a = _ocean_blend * (1.0 - _storm_blend * 0.85)
	bg_ocean_storm.modulate.a = maxf(_storm_blend, _hermitage_storm_blend * 0.55)
	bg_mountain.modulate.a = _mountain_blend
	bg_gorge_sky.modulate.a = _gorge_blend
	bg_gorge_mid.modulate.a = _gorge_blend

	atmosphere_fx.set_biome_weights(_ocean_blend, maxf(_storm_blend, _hermitage_storm_blend * 0.6), _gorge_blend)

	# Subtle biome color grading overlay
	var grade := Color(1.0, 0.86, 0.56, 0.05) # Warm dawn gold
	if _gorge_blend > 0.15:
		grade = grade.lerp(Color(0.95, 0.72, 0.42, 0.07), _gorge_blend)
	elif _storm_blend > 0.1:
		grade = grade.lerp(Color(0.08, 0.18, 0.26, 0.16), _storm_blend)
	elif _hermitage_storm_blend > 0.1:
		grade = grade.lerp(Color(0.14, 0.22, 0.30, 0.13), _hermitage_storm_blend)
	elif _ocean_blend > 0.1:
		grade = grade.lerp(Color(0.28, 0.76, 0.84, 0.05), _ocean_blend)
	biome_tint.color = grade

	# Gentle bobbing on the damaged fishing vessel
	if vessel_sprite != null:
		var rock_amp := 0.14 if phase == StoryPhase.COLOSSUS_BATTLE else 0.065
		var bob_y := sin(_time * 1.9) * (9.0 if phase == StoryPhase.COLOSSUS_BATTLE else 4.5)
		vessel_sprite.rotation = sin(_time * 2.4) * rock_amp
		vessel_sprite.position.y = 576.0 + bob_y
		if sailor_sprite != null and sailor_sprite.visible and not _sailor_on_safe_island:
			sailor_sprite.position.y = 552.0 + bob_y
			sailor_sprite.rotation = sin(_time * 2.4) * rock_amp * 0.7

	# Gentle float on sacred lamp & lantern basket
	if lamp_node.visible and phase == StoryPhase.RETRIEVE_LAMP:
		lamp_node.get_node("Sprite2D").position.y = sin(_time * 3.8) * 6.0
	if lantern_basket_node.visible and phase == StoryPhase.SAGE_TRIAL:
		lantern_basket_node.get_node("Sprite2D").position.y = sin(_time * 4.0) * 6.0

	# Subtle living breathing animation on grounded story characters
	if vinata_sprite != null:
		vinata_sprite.scale = Vector2(0.45, 0.45 + sin(_time * 1.9) * 0.006)
	if sage_sprite != null:
		sage_sprite.scale = Vector2(0.45, 0.45 + sin(_time * 1.6 + 0.8) * 0.005)
	if dhara_sprite != null and not _dhara_falling:
		dhara_sprite.scale = Vector2(0.46, 0.46 + sin(_time * 2.1 + 1.4) * 0.006)


func _update_story_triggers(delta: float) -> void:
	if hud.is_dialogue_active():
		return

	var gx := garuda.global_position.x
	var gy := garuda.global_position.y

	match phase:
		StoryPhase.RETRIEVE_LAMP:
			if _flight_lesson == 0 and not garuda.is_on_floor() and garuda.velocity.y < -110.0:
				_flight_lesson = 1
				hud.show_hint("Release %s to glide. Hold it again when you need more height." % hud.flap_prompt(), 0.0)
			elif _flight_lesson == 1 and garuda.is_gliding:
				_flight_lesson = 2
				hud.show_hint("Follow the gold current up to the lamp.", 5.0)

		StoryPhase.RETURN_TO_VINATA:
			if absf(gx - vinata_sprite.global_position.x) < 158.0 and garuda.is_on_floor():
				hud.hide_hint()
				_trigger_kadru_sequence()

		StoryPhase.DEPARTURE:
			if gx > 2120.0 and not _title_shown:
				_title_shown = true
				phase = StoryPhase.VALLEY_TO_HERMITAGE
				AudioManager.play_music("flight", 1.5)
				hud.show_title_reveal()
				_set_waypoint(Vector2(4610.0, 434.0), "Mountain Hermitage", "Follow the migrating birds east to the Mountain Hermitage", 4980.0)
				hud.show_hint("Hold Dive to build momentum. Release Dive and hold Flap to pull up.", 6.5)

		StoryPhase.VALLEY_TO_HERMITAGE:
			if gx > 4380.0 and gx < 4920.0 and not GameState.sage_met:
				_trigger_sage_encounter()

		StoryPhase.SAGE_RETURN:
			if gx > 4420.0 and gy < 505.0 and GameState.lantern_basket_retrieved and not _sage_completed:
				_trigger_sage_completion()

		StoryPhase.OCEAN_APPROACH:
			if gx > 5220.0 and not GameState.sailor_met and _ocean_blend > 0.3 and not _ch2_banner_shown:
				_ch2_banner_shown = true
				GameState.set_ocean_checkpoint(GameState.OceanCheckpoint.SHOALS)
				shoal_draft.active = true
				hud.show_chapter_banner("CHAPTER II — THE OCEAN THAT PULLS THE SKY", 3.4)
				_set_waypoint(Vector2(6420, 505), "Stranded Sailor", "Follow the shoals and descend beside the damaged boat.", 6630.0)
			var approach_distance := garuda.global_position.distance_to(sailor_sprite.global_position)
			if not GameState.sailor_met and approach_distance < 145.0:
				if garuda.velocity.length() < 500.0 and not garuda.is_diving:
					_trigger_sailor_pickup()
				elif not _sailor_approach_hint:
					_sailor_approach_hint = true
					hud.show_hint("Release dive and steer gently down beside the sailor.", 4.5)

		StoryPhase.RESCUE_SAILOR:
			if absf(gx - 6870.0) < 153.0 and garuda.is_on_floor():
				_trigger_sailor_delivered_and_colossus()

		StoryPhase.HIGH_ROCK_ARCH:
			if gx > 10050.0 and mist_gate_1.is_dispersed and mist_gate_2.is_dispersed:
				arch_draft.active = false
				_enter_chapter_three()

		StoryPhase.GORGE_APPROACH:
			if barrier_1.is_shattered and not GameState.dhara_met and garuda.global_position.distance_to(dhara_sprite.global_position) < 142.0:
				_trigger_dhara_encounter()
			elif gx > 13050.0 and GameState.dhara_met:
				_trigger_guardian_emergence()

		StoryPhase.CATCH_DHARA:
			if _dhara_falling and not _dhara_catch_retry_lock:
				_dhara_fall_vel_y = minf(_dhara_fall_vel_y + 115.0 * delta, 210.0)
				dhara_sprite.position.y += _dhara_fall_vel_y * delta
				dhara_sprite.rotation = sin(_time * 8.0) * 0.16
				_active_waypoint = dhara_sprite.global_position
				var reach := 102.0 + minf(float(_dhara_attempts), 3.0) * 14.0
				if garuda.global_position.distance_to(dhara_sprite.global_position) < reach:
					_on_dhara_caught()
				elif dhara_sprite.position.y > 650.0:
					_retry_dhara_catch()

		StoryPhase.CARRY_DHARA_TO_SANCTUARY:
			if gx > 15140.0 and gx < 15765.0 and garuda.is_on_floor() and absf(gy - 440.0) < 56.0:
				_trigger_sanctuary_finale()


func _retry_dhara_catch() -> void:
	_dhara_catch_retry_lock = true
	_dhara_attempts += 1
	garuda.input_enabled = false
	garuda.velocity = Vector2.ZERO
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree() and phase == StoryPhase.CATCH_DHARA and _dhara_catch_retry_lock:
		_begin_dhara_catch_sequence()


func _clear_canyon_debris(origin: Vector2, direction: Vector2) -> void:
	for i in range(_loose_stones.size() - 1, -1, -1):
		var stone: Vector2 = _loose_stones[i]["pos"]
		var offset := stone - origin
		if offset.length() < 310.0 and offset.normalized().dot(direction) > 0.17:
			_loose_stones.remove_at(i)
			atmosphere_fx.spawn_rock_shards(stone, 6, Color(0.67, 0.90, 0.96, 1.0))


func _update_canyon_loose_stones(delta: float) -> void:
	# Active falling loose stones in Chapter III canyon approach (x = 10750..11320)
	if phase == StoryPhase.GORGE_APPROACH and garuda.global_position.x > 10500.0 and garuda.global_position.x < 11550.0 and not barrier_1.is_shattered:
		_loose_stone_timer -= delta
		if _loose_stone_timer <= 0.0:
			_loose_stone_timer = randf_range(0.75, 1.35)
			_loose_stones.append({
				"pos": Vector2(randf_range(10820.0, 11300.0), -110.0),
				"vel": Vector2(randf_range(-25.0, 15.0), randf_range(190.0, 270.0)),
				"radius": randf_range(14.0, 22.0),
				"rot": randf_range(0.0, TAU),
			})

	var i := _loose_stones.size() - 1
	while i >= 0:
		var s: Dictionary = _loose_stones[i]
		var vel: Vector2 = s["vel"]
		vel.y += 320.0 * delta
		var pos: Vector2 = (s["pos"] as Vector2) + vel * delta
		s["vel"] = vel
		s["pos"] = pos
		s["rot"] += 3.2 * delta
		var remove := pos.y > 670.0
		if not remove and garuda.input_enabled and pos.distance_to(garuda.global_position) < (float(s["radius"]) + 20.0):
			garuda.take_damage(1, Vector2(-210.0, -180.0))
			atmosphere_fx.spawn_rock_shards(pos, 6)
			remove = true
		if remove:
			_loose_stones.remove_at(i)
		i -= 1


func _update_waypoint_hud() -> void:
	if phase == StoryPhase.GUARDIAN_BATTLE and guardian.counter_seal_open():
		var screen_pos := get_viewport().get_canvas_transform() * guardian.counter_seal_position()
		hud.update_waypoint_indicator(screen_pos, true, "Dive at chest")
		return
	if not _waypoint_enabled:
		hud.update_waypoint_indicator(Vector2.ZERO, false)
		return
	var canvas_xform := get_viewport().get_canvas_transform()
	var screen_pos := canvas_xform * _active_waypoint
	hud.update_waypoint_indicator(screen_pos, true, _active_waypoint_label)


func _update_water_interaction() -> void:
	# Water surface across the ocean (x = 5300..10450, y >= 602)
	if garuda.global_position.x > 5300.0 and garuda.global_position.x < 10450.0 and garuda.global_position.y > 602.0:
		if _water_splash_cd <= 0.0:
			AudioManager.play_sfx("water_splash", -4.0, randf_range(0.95, 1.15))
			_water_ripples.append({"x": garuda.global_position.x, "age": 0.0})
			_water_splash_cd = 0.55
		garuda.global_position.y = 602.0
		if phase == StoryPhase.COLOSSUS_BATTLE:
			garuda.velocity.y = -335.0
			if absf(garuda.global_position.x - colossus.global_position.x) < 250.0:
				garuda.take_damage(1, Vector2(-220.0, -340.0))
		else:
			garuda.velocity.y = -275.0

	# Safety updraft cushion in Chapter III canyon floor so falling below ledges lifts Garuda gently
	if garuda.global_position.x >= 10450.0 and garuda.global_position.y > 645.0:
		garuda.global_position.y = 645.0
		garuda.velocity.y = -360.0


func _update_ambient_birds(delta: float) -> void:
	for b in _ambient_birds:
		if b["fleeing"]:
			b["y"] -= 120.0 * delta
			b["x"] += 150.0 * delta
			if float(b["y"]) < -240.0:
				b["fleeing"] = false
				b["y"] = 130.0
		else:
			b["x"] += float(b["speed"]) * delta
			if float(b["x"]) > 6850.0:
				b["x"] = 180.0


func _update_water_ripples(delta: float) -> void:
	var i := _water_ripples.size() - 1
	while i >= 0:
		_water_ripples[i]["age"] += delta
		if float(_water_ripples[i]["age"]) > 1.1:
			_water_ripples.remove_at(i)
		i -= 1


func _on_request_shockwave(world_pos: Vector2, color: Color, radius: float) -> void:
	atmosphere_fx.spawn_shockwave(world_pos, color, radius)


func _on_request_rock_shards(world_pos: Vector2, count: int) -> void:
	atmosphere_fx.spawn_rock_shards(world_pos, count)


func _on_garuda_died() -> void:
	Engine.time_scale = 1.0
	if phase == StoryPhase.GUARDIAN_BATTLE:
		hud.show_defeat_screen("Stay outside the outlined fist path. The checkpoint preserves any phase you reached.")
	elif GameState.current_checkpoint == GameState.Checkpoint.MOUNTAIN_GORGE:
		hud.show_defeat_screen("Use Tempest Wings to clear falling rocks, then cross in the canyon current.")
	elif colossus.hp <= OceanColossus.BREAKERS_HP:
		hud.show_defeat_screen("Fly above the marked waterline when the tail rises. Retry starts at the Breakers.")
	elif colossus.hp <= OceanColossus.TEMPEST_HP:
		hud.show_defeat_screen("Face an incoming orb and send it back with Tempest Wings. Your new ability is saved.")
	else:
		hud.show_defeat_screen("Move out of the lunge’s marked path. Dive through the gold ring once the crown opens.")


func _on_retry_checkpoint() -> void:
	Engine.time_scale = 1.0
	_clear_camera_override()
	hud.cancel_dialogue()
	hud.set_cinematic_bars(false)
	hud.set_carrying_badge("")
	if GameState.current_checkpoint == GameState.Checkpoint.MOUNTAIN_GORGE:
		_start_from_mountain_checkpoint()
	elif GameState.current_checkpoint == GameState.Checkpoint.OCEAN_COLOSSUS or phase == StoryPhase.COLOSSUS_BATTLE or phase == StoryPhase.HIGH_ROCK_ARCH:
		_start_from_colossus_checkpoint()
	elif GameState.current_checkpoint == GameState.Checkpoint.SAGE_HERMITAGE:
		_resume_from_hermitage()
	else:
		_on_restart_journey()


func _resume_from_hermitage() -> void:
	_sage_completed = true
	GameState.lamp_retrieved = true
	GameState.lantern_basket_retrieved = true
	GameState.sage_met = true
	lamp_node.hide()
	lantern_basket_node.hide()
	garuda.reset_for_checkpoint(Vector2(4550.0, 430.0))
	camera.reset_smoothing()
	phase = StoryPhase.OCEAN_APPROACH
	AudioManager.play_music("flight")
	_configure_touch_controls(true)
	_set_waypoint(Vector2(6420.0, 520.0), "Fishing Vessel", "Soar east across the sunlit islands toward the fishing vessel", 6660.0)


func _on_restart_journey() -> void:
	Engine.time_scale = 1.0
	GameState.reset_new_journey()
	get_tree().change_scene_to_file("res://scenes/world_journey.tscn")


func _on_return_to_title() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")


func _set_colossus_walls(enabled: bool) -> void:
	colossus_wall_east.get_node("CollisionShape2D").set_deferred("disabled", not enabled)
	colossus_wall_west.get_node("CollisionShape2D").set_deferred("disabled", not enabled)


func _set_guardian_walls(enabled: bool) -> void:
	garuda.steady_tempest = enabled
	guardian_wall_east.get_node("CollisionShape2D").set_deferred("disabled", not enabled)
	guardian_wall_west.get_node("CollisionShape2D").set_deferred("disabled", not enabled)


# ==============================================================================
# WORLD-SPACE WATER, CHARACTER AURAS & SHADOWS, AMBIENT BIRDS, & DIEGETIC FX
# ==============================================================================

func _draw_soft_shadow(canvas: Node2D, pos: Vector2, rx: float, ry: float, alpha: float = 0.34) -> void:
	canvas.draw_set_transform(pos, 0.0, Vector2(1.0, ry / maxf(rx, 1.0)))
	canvas.draw_circle(Vector2.ZERO, rx, Color(0.05, 0.03, 0.07, alpha * 0.55))
	canvas.draw_circle(Vector2.ZERO, rx * 0.65, Color(0.05, 0.03, 0.07, alpha * 0.80))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_water_fx_callback(canvas: Node2D) -> void:
	var viewport_span := get_viewport_rect().size / camera.zoom
	var visible_world := Rect2(camera.get_screen_center_position() - viewport_span * 0.5, viewport_span).grow(100.0)
	# 0. Soft contact shadows & organic warm auras integrating story characters into the world
	if vinata_sprite != null and vinata_sprite.visible:
		_draw_soft_shadow(canvas, vinata_sprite.global_position + Vector2(0.0, 52.0), 42.0, 10.0, 0.34)
	if kadru_sprite != null and kadru_sprite.visible and kadru_sprite.modulate.a > 0.05:
		_draw_soft_shadow(canvas, kadru_sprite.global_position + Vector2(0.0, 74.0), 54.0, 12.0, 0.34 * kadru_sprite.modulate.a)
	if dhara_sprite != null and dhara_sprite.visible and not _dhara_falling:
		_draw_soft_shadow(canvas, dhara_sprite.global_position + Vector2(0.0, 56.0), 38.0, 9.0, 0.32)
	if sailor_sprite != null and sailor_sprite.visible and _sailor_on_safe_island:
		_draw_soft_shadow(canvas, sailor_sprite.global_position + Vector2(0.0, 38.0), 30.0, 8.0, 0.32)

	# Wise Sage — subtle, organic handcrafted golden aura, warm rim glow, and gentle floating prayer motes
	if sage_sprite != null and sage_sprite.visible and visible_world.has_point(sage_sprite.global_position):
		var sp := sage_sprite.global_position
		_draw_soft_shadow(canvas, sp + Vector2(0.0, 52.0), 48.0, 11.0, 0.36)
		var breath := 0.5 + 0.5 * sin(_time * 1.65)
		var aura_center := sp + Vector2(0.0, -8.0)
		# Soft layered warm radiance behind the Sage (gentle & atmospheric, never harsh)
		canvas.draw_circle(aura_center, 88.0 + breath * 10.0, Color(1.0, 0.84, 0.44, 0.042 + breath * 0.018))
		canvas.draw_circle(aura_center, 58.0 + breath * 6.0, Color(1.0, 0.88, 0.52, 0.070 + breath * 0.024))
		canvas.draw_circle(aura_center, 34.0 + breath * 4.0, Color(1.0, 0.94, 0.68, 0.095 + breath * 0.030))
		# Subtle sunlit rim arc crowning the Sage
		canvas.draw_arc(aura_center + Vector2(0.0, -6.0), 44.0 + breath * 2.5, PI * 1.12, PI * 1.88, 24, Color(1.0, 0.92, 0.62, 0.16 + breath * 0.09), 2.0, true)
		# Gentle rising golden prayer motes around the Sage & hermitage shrine
		for m in range(10):
			var mp := fmod(_time * (0.20 + float(m % 3) * 0.05) + float(m) * 0.13, 1.0)
			var mx := sp.x + sin(_time * 1.1 + float(m) * 1.85) * (36.0 + float(m % 3) * 20.0)
			var my := sp.y + 42.0 - mp * 145.0
			var ma := sin(mp * PI) * (0.34 + 0.24 * sin(_time * 3.0 + float(m)))
			var msz := 1.6 + float(m % 3) * 0.7
			canvas.draw_circle(Vector2(mx, my), msz * 2.5, Color(1.0, 0.86, 0.44, ma * 0.24))
			canvas.draw_circle(Vector2(mx, my), msz, Color(1.0, 0.96, 0.76, ma))

	# Warm candle/lantern glow halos on Sacred Lamp & Fallen Lantern Basket
	if lamp_node != null and lamp_node.visible:
		var lp := lamp_node.global_position
		var flk := 0.5 + 0.5 * sin(_time * 5.2)
		canvas.draw_circle(lp, 46.0 + flk * 8.0, Color(1.0, 0.84, 0.38, 0.10 + flk * 0.04))
		canvas.draw_circle(lp, 22.0 + flk * 4.0, Color(1.0, 0.93, 0.62, 0.18 + flk * 0.06))
	if lantern_basket_node != null and lantern_basket_node.visible:
		var bp := lantern_basket_node.global_position
		var flk2 := 0.5 + 0.5 * sin(_time * 4.8 + 1.0)
		canvas.draw_circle(bp, 44.0 + flk2 * 8.0, Color(1.0, 0.82, 0.36, 0.10 + flk2 * 0.04))
		canvas.draw_circle(bp, 22.0 + flk2 * 4.0, Color(1.0, 0.92, 0.58, 0.18 + flk2 * 0.06))

	# 1. Ambient migrating birds guiding Garuda across the valley & sunlit ocean
	for b in _ambient_birds:
		var bx: float = b["x"]
		if bx < visible_world.position.x or bx > visible_world.end.x:
			continue
		var by: float = float(b["y"]) + sin(_time * 2.2 + float(b["phase"])) * 12.0
		var wing := sin(_time * 7.5 + float(b["phase"])) * 5.5
		var col := Color(0.20, 0.13, 0.16, 0.64)
		canvas.draw_line(Vector2(bx - 10.0, by - wing), Vector2(bx, by), col, 2.0, true)
		canvas.draw_line(Vector2(bx, by), Vector2(bx + 10.0, by - wing), col, 2.0, true)

	# 2. Luminous undulating Dawn River below the Homeland terrace (x = -200..2400)
	if visible_world.intersects(Rect2(-200, 625, 2650, 200)):
		var r_pts := PackedVector2Array()
		var river_poly := PackedVector2Array()
		for k in range(54):
			var rx := -200.0 + float(k) * 50.0
			var ry := 636.0 + sin(_time * 2.1 + float(k) * 0.55) * 3.0
			r_pts.append(Vector2(rx, ry))
			river_poly.append(Vector2(rx, ry))
		river_poly.append(Vector2(2450.0, 820.0))
		river_poly.append(Vector2(-200.0, 820.0))
		canvas.draw_colored_polygon(river_poly, Color(0.14, 0.40, 0.48, 0.72))
		canvas.draw_rect(Rect2(-200.0, 676.0, 2650.0, 140.0), Color(0.08, 0.24, 0.34, 0.52))
		canvas.draw_polyline(r_pts, Color(1.0, 0.92, 0.68, 0.54), 2.5, true)

		for i in range(22):
			var sx := fmod(float(i) * 125.0 + _time * 36.0, 2500.0) - 100.0
			var sy := 648.0 + float(i % 4) * 13.0
			var w := 36.0 + sin(_time * 3.0 + float(i)) * 16.0
			var a := 0.22 + 0.22 * sin(_time * 2.6 + float(i) * 1.4)
			canvas.draw_line(Vector2(sx, sy), Vector2(sx + w, sy), Color(1.0, 0.90, 0.60, a), 2.0, true)

	# 3. Great Ocean undulating wave-topped depth & animated wave crests (x = 5150..10200)
	if visible_world.intersects(Rect2(5150, 598, 5050, 282)):
		var mid_sea := Color(0.09, 0.40, 0.48, 0.80).lerp(Color(0.05, 0.15, 0.22, 0.92), _storm_blend)
		var deep_sea := Color(0.04, 0.22, 0.30, 0.62).lerp(Color(0.02, 0.08, 0.14, 0.78), _storm_blend)
		var foam_col := Color(0.96, 0.94, 0.80, 0.68).lerp(Color(0.62, 0.90, 0.96, 0.82), _storm_blend)
		var wave_pts := PackedVector2Array()
		var sea_poly := PackedVector2Array()
		var wave_amp := 5.0 + _storm_blend * 11.0
		for k in range(0, 102):
			var wx := 5150.0 + float(k) * 50.0
			var wy := 616.0 + sin(_time * (2.6 + _storm_blend * 2.2) + float(k) * 0.55) * wave_amp
			wave_pts.append(Vector2(wx, wy))
			sea_poly.append(Vector2(wx, wy))
		sea_poly.append(Vector2(10200.0, 880.0))
		sea_poly.append(Vector2(5150.0, 880.0))
		canvas.draw_colored_polygon(sea_poly, mid_sea)
		canvas.draw_rect(Rect2(5150.0, 670.0, 5050.0, 210.0), deep_sea)
		canvas.draw_polyline(wave_pts, foam_col, 3.6, true)

		var swell_pts := PackedVector2Array()
		for k in range(0, 102):
			var wx := 5150.0 + float(k) * 50.0
			var wy := 642.0 + cos(_time * (2.1 + _storm_blend * 1.8) + float(k) * 0.42) * (wave_amp * 0.65)
			swell_pts.append(Vector2(wx, wy))
		canvas.draw_polyline(swell_pts, Color(foam_col.r, foam_col.g, foam_col.b, 0.26), 2.0, true)

		for r in _water_ripples:
			var t: float = clampf(float(r["age"]) / 1.1, 0.0, 1.0)
			var rx: float = r["x"]
			var rad := lerpf(18.0, 115.0, t)
			canvas.draw_arc(Vector2(rx, 618.0), rad, PI, TAU, 18, Color(0.92, 0.98, 1.0, (1.0 - t) * 0.72), 3.0 * (1.0 - t) + 0.8, true)

	# 4. Misty canyon abyss haze below Chapter III Mountain Gorge (x = 10200..16200)
	canvas.draw_rect(Rect2(10200.0, 622.0, 6000.0, 40.0), Color(0.92, 0.80, 0.60, 0.20))
	canvas.draw_rect(Rect2(10200.0, 662.0, 6000.0, 180.0), Color(0.32, 0.26, 0.24, 0.40))

	# 5. Loose falling canyon stones (Chapter III)
	for s in _loose_stones:
		var sp_stone: Vector2 = s["pos"]
		var sr: float = s["radius"]
		var srot: float = s["rot"]
		var spts := PackedVector2Array()
		for k in range(6):
			var ang := float(k) / 6.0 * TAU + srot
			var rr := sr * (0.85 if k % 2 == 0 else 1.12)
			spts.append(sp_stone + Vector2(cos(ang) * rr, sin(ang) * rr))
		canvas.draw_colored_polygon(spts, Color(0.48, 0.40, 0.33, 0.95))
		canvas.draw_polyline(spts, Color(0.95, 0.78, 0.42, 0.55), 1.8, true)

	# 6. Refined Diegetic Golden Wind-Stream Guidance & Soft Shimmer Beacon
	if _waypoint_enabled and garuda != null and not hud.is_dialogue_active():
		var target := _active_waypoint
		var pulse := 0.5 + 0.5 * sin(_time * 3.8)
		var ring_col := Color(1.0, 0.88, 0.44, 0.34 + pulse * 0.24)
		if phase == StoryPhase.CATCH_DHARA:
			ring_col = Color(1.0, 0.45, 0.25, 0.58 + pulse * 0.30)

		# Delicate soft halo + floating golden diamond shimmer (subtle & handcrafted)
		canvas.draw_circle(target, 28.0 + pulse * 8.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.11))
		canvas.draw_arc(target, 26.0 + pulse * 8.0, 0.0, TAU, 28, Color(ring_col.r, ring_col.g, ring_col.b, ring_col.a * 0.72), 1.8, true)
		var d_pos := target + Vector2(0.0, -48.0 + sin(_time * 3.0) * 5.0)
		var diamond := PackedVector2Array([
			d_pos + Vector2(0.0, -7.0),
			d_pos + Vector2(5.5, 0.0),
			d_pos + Vector2(0.0, 7.0),
			d_pos + Vector2(-5.5, 0.0),
		])
		canvas.draw_colored_polygon(diamond, Color(1.0, 0.93, 0.62, 0.65 + pulse * 0.25))

		# Flowing diegetic wind-trail ribbons curving from Garuda toward the active target
		var to_target := target - garuda.global_position
		var dist := to_target.length()
		if dist > 180.0:
			var dir := to_target / dist
			var perp := Vector2(-dir.y, dir.x)
			for w_idx in range(3):
				var frac_start := fmod(_time * 0.58 + float(w_idx) * 0.33, 1.0)
				var span := minf(dist * 0.82, 400.0)
				var r_start := garuda.global_position + dir * (78.0 + frac_start * span)
				var w_pts := PackedVector2Array()
				for seg in range(7):
					var sf := float(seg) / 6.0
					var wp := r_start + dir * (sf * 105.0) + perp * sin(_time * 4.5 + float(w_idx) * 2.0 + sf * 4.0) * 13.0
					w_pts.append(wp)
				var wa := sin(frac_start * PI) * 0.44
				canvas.draw_polyline(w_pts, Color(1.0, 0.93, 0.66, wa), 2.2, true)
