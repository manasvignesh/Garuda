extends Control

const Route = preload("res://scripts/celestial_route.gd")
const OPENING_CHAPTERS := ["I · The Promise", "II · Ocean Colossus", "III · Stone Guardian"]

var _time := 0.0
var _motes := PackedVector3Array()
var _campaign_menu_loaded := false
var _pending_chapter := 1
var _return_focus: Control

@onready var backdrop_fx: Node2D = $AtmosphereDraw
@onready var title_label: Label = $UI/Margin/CenterBox/TitleLabel
@onready var subtitle_label: Label = $UI/Margin/CenterBox/SubtitleLabel
@onready var begin_btn: Button = $UI/Margin/CenterBox/BeginBtn
@onready var continue_btn: Button = $UI/Margin/CenterBox/ContinueBtn
@onready var chapter_select: MenuButton = $UI/Margin/CenterBox/ChapterSelect
@onready var replace_checkpoint: ConfirmationDialog = $UI/ReplaceCheckpoint


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	var theme := UITheme.get_theme()
	$UI/Margin.theme = theme
	replace_checkpoint.theme = theme
	var bold := UITheme.get_bold_font()
	title_label.add_theme_font_override("font", bold)
	title_label.add_theme_font_size_override("font_size", 94)
	title_label.add_theme_color_override("font_color", Color("#fff0c6"))
	title_label.add_theme_constant_override("outline_size", 4)
	title_label.add_theme_color_override("font_outline_color", Color("#241827"))
	subtitle_label.add_theme_font_override("font", bold)
	subtitle_label.add_theme_font_size_override("font_size", 24)
	subtitle_label.add_theme_color_override("font_color", Color("#f3c77c"))

	begin_btn.pressed.connect(_request_chapter.bind(1, begin_btn))
	continue_btn.pressed.connect(GameState.continue_journey)
	var chapters := chapter_select.get_popup()
	chapters.theme = theme
	chapters.id_pressed.connect(_request_selected_chapter)
	replace_checkpoint.confirmed.connect(_start_pending_chapter)
	replace_checkpoint.canceled.connect(_restore_focus)
	_update_campaign_menu()

	var random := RandomNumberGenerator.new()
	random.seed = 3025
	for i in 26:
		_motes.append(Vector3(random.randf(), random.randf(), random.randf_range(0.6, 1.6)))
	backdrop_fx.draw.connect(_draw_embers)
	AudioManager.play_music("vinata", 1.2)


func _process(delta: float) -> void:
	if GameState.progress_loaded and not _campaign_menu_loaded:
		_update_campaign_menu()
	if not GameState.reduced_effects:
		_time += delta
		backdrop_fx.queue_redraw()


func _update_campaign_menu() -> void:
	if not GameState.progress_loaded:
		return
	_campaign_menu_loaded = true
	continue_btn.visible = GameState.has_saved_journey
	continue_btn.text = "Replay Homecoming" if GameState.journey_complete else "Continue"
	begin_btn.text = "New Journey" if continue_btn.visible else "Begin Journey"
	var chapters := chapter_select.get_popup()
	chapters.clear()
	for i in OPENING_CHAPTERS.size():
		chapters.add_item(OPENING_CHAPTERS[i], i + 1)
	for chapter in range(GameState.FIRST_LATE_CHAPTER, GameState.highest_chapter_reached + 1):
		chapters.add_item(Route.CHAPTERS[chapter]["title"], chapter)
	if continue_btn.visible:
		continue_btn.grab_focus()
	else:
		begin_btn.grab_focus()


func _request_selected_chapter(chapter: int) -> void:
	_request_chapter(chapter, chapter_select)


func _request_chapter(chapter: int, source: Control) -> void:
	_pending_chapter = chapter
	if not GameState.has_saved_journey:
		_start_pending_chapter()
		return
	_return_focus = source
	replace_checkpoint.dialog_text = "Starting here replaces your current checkpoint."
	replace_checkpoint.popup_centered(Vector2i(455, 160))
	replace_checkpoint.get_cancel_button().grab_focus()


func _restore_focus() -> void:
	if is_instance_valid(_return_focus):
		_return_focus.grab_focus()


func _start_pending_chapter() -> void:
	AudioManager.play_sfx("ui_advance", -2.0)
	match _pending_chapter:
		1:
			GameState.reset_new_journey()
			GameState.save_progress_async()
		2:
			GameState.start_colossus_chapter()
			GameState.save_progress_async()
		3:
			GameState.start_mountain_chapter()
			GameState.save_progress_async()
		_:
			GameState.start_late_chapter(_pending_chapter)
	var scene := GameState.OPENING_SCENE if _pending_chapter < GameState.FIRST_LATE_CHAPTER else GameState.ASCENT_SCENE
	get_tree().change_scene_to_file(scene)


func _draw_embers() -> void:
	if GameState.reduced_effects:
		return
	var size_px := get_viewport_rect().size
	for mote in _motes:
		var x := fposmod(mote.x * size_px.x + _time * (7.0 + 6.0 * mote.z), size_px.x)
		var y := fposmod(mote.y * size_px.y - _time * (7.0 + 4.0 * mote.z), size_px.y)
		var opacity := 0.21 + sin(mote.x * TAU + _time * 0.85) * 0.13
		backdrop_fx.draw_circle(Vector2(x, y), mote.z * 1.25, Color(1.0, 0.82, 0.46, opacity), true, -1.0, true)
