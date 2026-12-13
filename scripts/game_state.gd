extends Node

signal checkpoint_changed(checkpoint_name: String)
signal tempest_wings_unlocked
signal momentum_strike_unlocked
signal player_health_changed(current: int, max_hp: int)
signal boss_health_changed(current: int, max_hp: int, active: bool, boss_name: String)
signal audio_preferences_loaded

enum Checkpoint {
	DAWN_HOME,
	SAGE_HERMITAGE,
	OCEAN_COLOSSUS,
	MOUNTAIN_GORGE,
	SANCTUARY,
	BURNING_FOREST,
	SERPENT_COURT,
	SKY_THRESHOLD,
	CELESTIAL_RESISTANCE,
	AMRITA_VAULT,
	HOMECOMING,
}

enum OceanCheckpoint { SHOALS, REFUGE, TEMPEST, BREAKERS, PASSAGE }
enum MountainCheckpoint { CANYON, GUIDE, GUARDIAN, MOMENTUM, FRACTURE, RESCUE, CARRY }

const SAVE_KEY := "garuda_campaign_v3"
const LOCAL_SAVE := "user://garuda_campaign.cfg"
const FIRST_LATE_CHAPTER := 4
const LAST_CHAPTER := 10
const DEFAULT_EFFECTS_VOLUME := 0.72
const TITLE_SCENE := "res://scenes/title_screen.tscn"
const OPENING_SCENE := "res://scenes/world_journey.tscn"
const ASCENT_SCENE := "res://scenes/celestial_journey.tscn"

var current_checkpoint: Checkpoint = Checkpoint.DAWN_HOME
var start_chapter: int = 1
var trial_checkpoint := 0
var ocean_checkpoint: OceanCheckpoint = OceanCheckpoint.SHOALS
var mountain_checkpoint: MountainCheckpoint = MountainCheckpoint.CANYON
var journey_complete := false
var progress_loaded := false
var has_tempest_wings: bool = false
var has_momentum_strike: bool = false
var lamp_retrieved: bool = false
var lantern_basket_retrieved: bool = false
var sage_met: bool = false
var sailor_met: bool = false
var sailor_rescued: bool = false
var colossus_defeated: bool = false
var dhara_met: bool = false
var dhara_caught: bool = false
var guardian_defeated: bool = false
var muted: bool = false
var effects_volume := DEFAULT_EFFECTS_VOLUME
var reduced_effects := false
var highest_chapter_reached: int = 1
var has_saved_journey: bool = false
var _unsub_auto_save: Callable


func _ready() -> void:
	await _load_saved_progress()
	audio_preferences_loaded.emit()
	progress_loaded = true
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {
			SAVE_KEY: _build_save_dict()
		}
	, {"intervalMs": 15000})


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _build_save_dict() -> Dictionary:
	return {
		"schemaVersion": 6,
		"checkpoint": int(current_checkpoint),
		"highestChapter": highest_chapter_reached,
		"hasTempestWings": has_tempest_wings,
		"hasMomentumStrike": has_momentum_strike,
		"colossusDefeated": colossus_defeated,
		"guardianDefeated": guardian_defeated,
		"trialCheckpoint": trial_checkpoint,
		"oceanCheckpoint": int(ocean_checkpoint),
		"mountainCheckpoint": int(mountain_checkpoint),
		"journeyComplete": journey_complete,
		"reducedEffects": reduced_effects,
		"muted": muted,
		"effectsVolume": effects_volume,
	}


func _load_saved_progress() -> void:
	var stored: Variant
	if OS.has_feature("web"):
		var response := await PillowfortStorage.get_value(SAVE_KEY, null)
		stored = response.get("data") if response.get("ok", false) else null
	else:
		var config := ConfigFile.new()
		if config.load(LOCAL_SAVE) == OK:
			stored = config.get_value("campaign", "progress", null)
	if not (stored is Dictionary):
		return
	var raw: Dictionary = stored
	var cp_int := int(raw.get("checkpoint", 0))
	if cp_int >= 0 and cp_int < Checkpoint.size():
		current_checkpoint = cp_int as Checkpoint
		has_saved_journey = cp_int > 0
	highest_chapter_reached = clampi(int(raw.get("highestChapter", 1)), 1, LAST_CHAPTER)
	has_tempest_wings = bool(raw.get("hasTempestWings", false))
	has_momentum_strike = bool(raw.get("hasMomentumStrike", false))
	colossus_defeated = bool(raw.get("colossusDefeated", false))
	guardian_defeated = bool(raw.get("guardianDefeated", false))
	trial_checkpoint = 0
	if current_checkpoint == Checkpoint.AMRITA_VAULT:
		trial_checkpoint = clampi(int(raw.get("trialCheckpoint", 0)), 0, 2)
	elif current_checkpoint >= Checkpoint.SANCTUARY:
		trial_checkpoint = clampi(int(raw.get("trialCheckpoint", 0)), 0, 3)
	journey_complete = bool(raw.get("journeyComplete", false))
	reduced_effects = bool(raw.get("reducedEffects", false))
	muted = bool(raw.get("muted", false))
	effects_volume = clampf(float(raw.get("effectsVolume", DEFAULT_EFFECTS_VOLUME)), 0.0, 1.0)
	if current_checkpoint == Checkpoint.OCEAN_COLOSSUS:
		var legacy := OceanCheckpoint.SHOALS
		if colossus_defeated:
			legacy = OceanCheckpoint.PASSAGE
		elif has_tempest_wings:
			legacy = OceanCheckpoint.TEMPEST
		ocean_checkpoint = clampi(int(raw.get("oceanCheckpoint", legacy)), OceanCheckpoint.SHOALS, OceanCheckpoint.PASSAGE) as OceanCheckpoint
	if current_checkpoint == Checkpoint.MOUNTAIN_GORGE:
		var legacy := MountainCheckpoint.CANYON
		if guardian_defeated:
			legacy = MountainCheckpoint.RESCUE
		elif has_momentum_strike:
			legacy = MountainCheckpoint.MOMENTUM
		mountain_checkpoint = clampi(int(raw.get("mountainCheckpoint", legacy)), MountainCheckpoint.CANYON, MountainCheckpoint.CARRY) as MountainCheckpoint


func save_progress_async() -> void:
	has_saved_journey = current_checkpoint != Checkpoint.DAWN_HOME
	if OS.has_feature("web"):
		PillowfortStorage.set_value(SAVE_KEY, _build_save_dict())
		return
	var config := ConfigFile.new()
	config.set_value("campaign", "progress", _build_save_dict())
	var error := config.save(LOCAL_SAVE + ".tmp")
	if error == OK:
		error = DirAccess.rename_absolute(LOCAL_SAVE + ".tmp", LOCAL_SAVE)
	if error != OK:
		push_warning("Could not save Garuda's checkpoint: %s" % error_string(error))


func reset_new_journey() -> void:
	current_checkpoint = Checkpoint.DAWN_HOME
	start_chapter = 1
	trial_checkpoint = 0
	ocean_checkpoint = OceanCheckpoint.SHOALS
	mountain_checkpoint = MountainCheckpoint.CANYON
	journey_complete = false
	has_tempest_wings = false
	has_momentum_strike = false
	lamp_retrieved = false
	lantern_basket_retrieved = false
	sage_met = false
	sailor_met = false
	sailor_rescued = false
	colossus_defeated = false
	dhara_met = false
	dhara_caught = false
	guardian_defeated = false


func start_colossus_chapter() -> void:
	current_checkpoint = Checkpoint.OCEAN_COLOSSUS
	ocean_checkpoint = OceanCheckpoint.SHOALS
	start_chapter = 2
	highest_chapter_reached = maxi(highest_chapter_reached, 2)
	has_tempest_wings = false
	has_momentum_strike = false
	lamp_retrieved = true
	lantern_basket_retrieved = true
	sage_met = true
	sailor_met = false
	sailor_rescued = false
	colossus_defeated = false
	dhara_met = false
	dhara_caught = false
	guardian_defeated = false


func start_mountain_chapter() -> void:
	current_checkpoint = Checkpoint.MOUNTAIN_GORGE
	mountain_checkpoint = MountainCheckpoint.CANYON
	start_chapter = 3
	highest_chapter_reached = maxi(highest_chapter_reached, 3)
	has_tempest_wings = true
	has_momentum_strike = false
	lamp_retrieved = true
	lantern_basket_retrieved = true
	sage_met = true
	sailor_met = true
	sailor_rescued = true
	colossus_defeated = true
	dhara_met = false
	dhara_caught = false
	guardian_defeated = false


func set_checkpoint(cp: Checkpoint) -> void:
	current_checkpoint = cp
	if cp == Checkpoint.OCEAN_COLOSSUS:
		highest_chapter_reached = maxi(highest_chapter_reached, 2)
	elif cp == Checkpoint.MOUNTAIN_GORGE:
		highest_chapter_reached = maxi(highest_chapter_reached, 3)
	checkpoint_changed.emit(Checkpoint.keys()[cp])
	save_progress_async()


func set_ocean_checkpoint(point: OceanCheckpoint) -> void:
	ocean_checkpoint = point
	set_checkpoint(Checkpoint.OCEAN_COLOSSUS)


func set_mountain_checkpoint(point: MountainCheckpoint) -> void:
	mountain_checkpoint = point
	set_checkpoint(Checkpoint.MOUNTAIN_GORGE)


func start_late_chapter(chapter: int) -> void:
	start_chapter = clampi(chapter, FIRST_LATE_CHAPTER, LAST_CHAPTER)
	highest_chapter_reached = maxi(highest_chapter_reached, start_chapter)
	trial_checkpoint = 0
	journey_complete = false
	has_tempest_wings = true
	has_momentum_strike = true
	set_checkpoint((Checkpoint.SANCTUARY + start_chapter - FIRST_LATE_CHAPTER) as Checkpoint)


func continue_journey() -> void:
	if current_checkpoint == Checkpoint.HOMECOMING and journey_complete:
		start_late_chapter(LAST_CHAPTER)
	if current_checkpoint >= Checkpoint.SANCTUARY:
		start_chapter = FIRST_LATE_CHAPTER + current_checkpoint - Checkpoint.SANCTUARY
		has_tempest_wings = true
		has_momentum_strike = true
		get_tree().change_scene_to_file(ASCENT_SCENE)
	else:
		start_chapter = 1
		get_tree().change_scene_to_file(OPENING_SCENE)


func unlock_tempest_wings() -> void:
	if not has_tempest_wings:
		has_tempest_wings = true
		tempest_wings_unlocked.emit()
		save_progress_async()


func unlock_momentum_strike() -> void:
	if not has_momentum_strike:
		has_momentum_strike = true
		momentum_strike_unlocked.emit()
		save_progress_async()
