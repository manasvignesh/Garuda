class_name GameHUD
extends CanvasLayer

signal dialogue_finished
signal retry_checkpoint_requested
signal restart_journey_requested
signal return_to_title_requested

var _dialogue_queue: Array[Dictionary] = []
var _dialogue_active: bool = false
var _dialogue_input_cd: float = 0.0
var _ui_time: float = 0.0
var _hint_tween: Tween
var _banner_tween: Tween
var _title_tween: Tween
var _dialogue_tween: Tween
var _letterbox_tween: Tween
var _using_gamepad := false
var _momentum_charged := false

@onready var root_margin: MarginContainer = $SafeMargin
@onready var health_box: HBoxContainer = $SafeMargin/TopBar/LeftStats/HealthRow
@onready var momentum_bar: ProgressBar = $SafeMargin/TopBar/LeftStats/MomentumRow/MomentumBar
@onready var momentum_label: Label = $SafeMargin/TopBar/LeftStats/MomentumRow/MomentumLabel
@onready var abilities_row: HBoxContainer = $SafeMargin/TopBar/LeftStats/AbilitiesRow
@onready var tempest_badge: PanelContainer = $SafeMargin/TopBar/LeftStats/AbilitiesRow/TempestBadge
@onready var tempest_label: Label = $SafeMargin/TopBar/LeftStats/AbilitiesRow/TempestBadge/TempestLabel
@onready var momentum_badge: PanelContainer = $SafeMargin/TopBar/LeftStats/AbilitiesRow/MomentumBadge
@onready var momentum_badge_label: Label = $SafeMargin/TopBar/LeftStats/AbilitiesRow/MomentumBadge/MomentumBadgeLabel
@onready var weight_badge: PanelContainer = $SafeMargin/TopBar/LeftStats/AbilitiesRow/WeightBadge
@onready var weight_badge_label: Label = $SafeMargin/TopBar/LeftStats/AbilitiesRow/WeightBadge/WeightBadgeLabel

@onready var objective_panel: PanelContainer = $SafeMargin/TopBar/CenterArea/ObjectivePanel
@onready var objective_label: Label = $SafeMargin/TopBar/CenterArea/ObjectivePanel/ObjectiveLabel
@onready var boss_panel: PanelContainer = $SafeMargin/TopBar/CenterArea/BossPanel
@onready var boss_name_label: Label = $SafeMargin/TopBar/CenterArea/BossPanel/BossVBox/BossName
@onready var boss_hp_bar: ProgressBar = $SafeMargin/TopBar/CenterArea/BossPanel/BossVBox/BossHPBar

@onready var settings_btn: Button = $SafeMargin/TopBar/RightButtons/SettingsBtn
@onready var pause_btn: Button = $SafeMargin/TopBar/RightButtons/PauseBtn

@onready var chapter_banner_box: VBoxContainer = $SafeMargin/ChapterBannerMargin/ChapterBannerBox
@onready var chapter_banner: Label = $SafeMargin/ChapterBannerMargin/ChapterBannerBox/ChapterBanner
@onready var chapter_sub_banner: Label = $SafeMargin/ChapterBannerMargin/ChapterBannerBox/ChapterSubBanner
@onready var hint_panel: PanelContainer = $SafeMargin/HintPanel
@onready var hint_label: Label = $SafeMargin/HintPanel/HintLabel
@onready var waypoint_badge: PanelContainer = $WaypointBadge
@onready var waypoint_label: Label = $WaypointBadge/WaypointLabel
@onready var letterbox_top: ColorRect = $LetterboxTop
@onready var letterbox_bottom: ColorRect = $LetterboxBottom

@onready var dialogue_panel: PanelContainer = $SafeMargin/DialoguePanel
@onready var speaker_label: Label = $SafeMargin/DialoguePanel/DialogueVBox/SpeakerLabel
@onready var dialogue_text: Label = $SafeMargin/DialoguePanel/DialogueVBox/DialogueText
@onready var continue_label: Label = $SafeMargin/DialoguePanel/DialogueVBox/ContinueLabel

@onready var title_reveal_box: VBoxContainer = $SafeMargin/TitleRevealBox
@onready var title_main: Label = $SafeMargin/TitleRevealBox/TitleMain
@onready var title_sub: Label = $SafeMargin/TitleRevealBox/TitleSub

@onready var modal_layer: CanvasLayer = $ModalLayer
@onready var pause_overlay: ColorRect = $ModalLayer/PauseOverlay
@onready var resume_btn: Button = $ModalLayer/PauseOverlay/Center/Panel/VBox/ResumeBtn
@onready var sound_toggle: CheckButton = $ModalLayer/PauseOverlay/Center/Panel/VBox/SoundToggle
@onready var effects_slider: HSlider = $ModalLayer/PauseOverlay/Center/Panel/VBox/EffectsVolume/VolumeSlider
@onready var effects_volume_label: Label = $ModalLayer/PauseOverlay/Center/Panel/VBox/EffectsVolume/VolumeLabel
@onready var effects_toggle: CheckButton = $ModalLayer/PauseOverlay/Center/Panel/VBox/EffectsToggle
@onready var defeat_overlay: ColorRect = $ModalLayer/DefeatOverlay
@onready var defeat_desc: Label = $ModalLayer/DefeatOverlay/Center/Panel/VBox/Desc
@onready var finale_overlay: ColorRect = $ModalLayer/FinaleOverlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_using_gamepad = not Input.get_connected_joypads().is_empty()
	var theme := UITheme.get_theme()
	root_margin.theme = theme
	pause_overlay.theme = theme
	defeat_overlay.theme = theme
	finale_overlay.theme = theme

	var bold := UITheme.get_bold_font()
	var reg := UITheme.get_regular_font()

	# Elevated museum-grade dialogue panel styling with subtle golden divider
	var dlg_sb := StyleBoxFlat.new()
	dlg_sb.bg_color = Color(0.055, 0.04, 0.08, 0.92)
	dlg_sb.border_color = Color(0.92, 0.75, 0.38, 0.88)
	dlg_sb.set_border_width_all(1)
	dlg_sb.border_width_top = 2
	dlg_sb.border_width_bottom = 2
	dlg_sb.set_corner_radius_all(10)
	dlg_sb.content_margin_left = 28
	dlg_sb.content_margin_right = 28
	dlg_sb.content_margin_top = 18
	dlg_sb.content_margin_bottom = 16
	dlg_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	dlg_sb.shadow_size = 20
	dlg_sb.shadow_offset = Vector2(0, 6)
	dialogue_panel.add_theme_stylebox_override("panel", dlg_sb)

	# Insert a delicate antique-gold hairline divider under the speaker name
	var dlg_vbox := $SafeMargin/DialoguePanel/DialogueVBox as VBoxContainer
	if dlg_vbox != null and dlg_vbox.get_node_or_null("SpeakerRule") == null:
		var rule := ColorRect.new()
		rule.name = "SpeakerRule"
		rule.custom_minimum_size = Vector2(180, 1)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.color = Color(0.94, 0.76, 0.36, 0.45)
		dlg_vbox.add_child(rule)
		dlg_vbox.move_child(rule, 1)

	speaker_label.add_theme_font_override("font", bold)
	speaker_label.add_theme_font_size_override("font_size", 21)
	speaker_label.add_theme_color_override("font_color", Color(0.99, 0.84, 0.42))
	speaker_label.add_theme_constant_override("outline_size", 2)
	speaker_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06, 0.85))
	dialogue_text.add_theme_font_override("font", reg)
	dialogue_text.add_theme_font_size_override("font_size", 19)
	dialogue_text.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	continue_label.add_theme_font_override("font", reg)
	continue_label.add_theme_font_size_override("font_size", 13)
	continue_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.56, 0.90))
	_update_dialogue_prompt()

	boss_name_label.add_theme_font_override("font", bold)
	boss_name_label.add_theme_font_size_override("font_size", 17)
	boss_name_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.44))

	objective_label.add_theme_font_override("font", bold)
	objective_label.add_theme_font_size_override("font_size", 15)
	objective_label.add_theme_color_override("font_color", Color(0.99, 0.91, 0.68))

	chapter_banner.add_theme_font_override("font", bold)
	chapter_banner.add_theme_font_size_override("font_size", 16)
	chapter_banner.add_theme_color_override("font_color", Color(0.98, 0.80, 0.38))
	chapter_banner.add_theme_constant_override("outline_size", 3)
	chapter_banner.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 0.92))

	chapter_sub_banner.add_theme_font_override("font", bold)
	chapter_sub_banner.add_theme_font_size_override("font_size", 32)
	chapter_sub_banner.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	chapter_sub_banner.add_theme_constant_override("outline_size", 5)
	chapter_sub_banner.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 0.92))

	title_main.add_theme_font_override("font", bold)
	title_main.add_theme_font_size_override("font_size", 68)
	title_main.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	title_main.add_theme_constant_override("outline_size", 6)
	title_main.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.06, 0.94))

	title_sub.add_theme_font_override("font", bold)
	title_sub.add_theme_font_size_override("font_size", 24)
	title_sub.add_theme_color_override("font_color", Color(0.98, 0.78, 0.36))
	title_sub.add_theme_constant_override("outline_size", 4)
	title_sub.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.06, 0.92))

	momentum_label.add_theme_font_override("font", bold)
	momentum_label.add_theme_font_size_override("font_size", 13)
	momentum_label.add_theme_constant_override("outline_size", 3)
	momentum_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))

	tempest_label.add_theme_font_override("font", bold)
	tempest_label.add_theme_font_size_override("font_size", 13)
	tempest_label.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0))

	momentum_badge_label.add_theme_font_override("font", bold)
	momentum_badge_label.add_theme_font_size_override("font_size", 13)
	momentum_badge_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))

	weight_badge_label.add_theme_font_override("font", bold)
	weight_badge_label.add_theme_font_size_override("font_size", 13)
	weight_badge_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.56))

	waypoint_label.add_theme_font_override("font", bold)
	waypoint_label.add_theme_font_size_override("font_size", 14)
	waypoint_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52))

	hint_label.add_theme_font_override("font", reg)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))

	# Compact subtle style for ability badges & objective pill
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(0.06, 0.05, 0.10, 0.84)
	badge_sb.border_color = Color(0.86, 0.70, 0.34, 0.82)
	badge_sb.set_border_width_all(1)
	badge_sb.set_corner_radius_all(6)
	badge_sb.content_margin_left = 12
	badge_sb.content_margin_right = 12
	badge_sb.content_margin_top = 4
	badge_sb.content_margin_bottom = 4
	tempest_badge.add_theme_stylebox_override("panel", badge_sb)
	momentum_badge.add_theme_stylebox_override("panel", badge_sb.duplicate())
	weight_badge.add_theme_stylebox_override("panel", badge_sb.duplicate())

	var obj_sb := StyleBoxFlat.new()
	obj_sb.bg_color = Color(0.055, 0.045, 0.095, 0.82)
	obj_sb.border_color = Color(0.94, 0.78, 0.40, 0.78)
	obj_sb.set_border_width_all(1)
	obj_sb.set_corner_radius_all(15)
	obj_sb.content_margin_left = 18
	obj_sb.content_margin_right = 18
	obj_sb.content_margin_top = 6
	obj_sb.content_margin_bottom = 6
	obj_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	obj_sb.shadow_size = 8
	obj_sb.shadow_offset = Vector2(0, 2)
	objective_panel.add_theme_stylebox_override("panel", obj_sb)
	waypoint_badge.add_theme_stylebox_override("panel", obj_sb.duplicate())

	var hint_sb := obj_sb.duplicate()
	hint_sb.set_corner_radius_all(10)
	hint_sb.bg_color = Color(0.055, 0.042, 0.085, 0.86)
	hint_sb.content_margin_left = 20
	hint_sb.content_margin_right = 20
	hint_sb.content_margin_top = 8
	hint_sb.content_margin_bottom = 8
	hint_panel.add_theme_stylebox_override("panel", hint_sb)

	# Wire buttons
	settings_btn.pressed.connect(_on_settings_pressed)
	pause_btn.pressed.connect(_on_pause_pressed)
	resume_btn.pressed.connect(_on_resume_pressed)
	$ModalLayer/PauseOverlay/Center/Panel/VBox/RetryBtn.pressed.connect(_on_retry_pressed)
	$ModalLayer/PauseOverlay/Center/Panel/VBox/TitleBtn.pressed.connect(_on_title_pressed)
	sound_toggle.toggled.connect(_on_sound_toggled)
	effects_slider.value_changed.connect(_on_effects_volume_changed)
	effects_toggle.toggled.connect(_on_effects_toggled)

	$ModalLayer/DefeatOverlay/Center/Panel/VBox/RiseAgainBtn.pressed.connect(_on_retry_pressed)
	$ModalLayer/DefeatOverlay/Center/Panel/VBox/TitleBtn.pressed.connect(_on_title_pressed)

	$ModalLayer/FinaleOverlay/Center/Panel/VBox/ReplayChapterBtn.pressed.connect(_on_retry_pressed)
	$ModalLayer/FinaleOverlay/Center/Panel/VBox/PlayAgainBtn.pressed.connect(_on_restart_pressed)
	$ModalLayer/FinaleOverlay/Center/Panel/VBox/TitleBtn.pressed.connect(_on_title_pressed)

	# Initial visibility
	objective_panel.visible = false
	boss_panel.visible = false
	dialogue_panel.visible = false
	hint_panel.visible = false
	waypoint_badge.visible = false
	letterbox_top.visible = false
	letterbox_bottom.visible = false
	chapter_banner_box.modulate.a = 0.0
	title_reveal_box.modulate.a = 0.0
	pause_overlay.visible = false
	defeat_overlay.visible = false
	finale_overlay.visible = false
	tempest_badge.visible = GameState.has_tempest_wings
	momentum_badge.visible = GameState.has_momentum_strike
	weight_badge.visible = false

	GameState.player_health_changed.connect(update_health)
	GameState.boss_health_changed.connect(update_boss_health)
	GameState.tempest_wings_unlocked.connect(_on_tempest_unlocked)
	GameState.momentum_strike_unlocked.connect(_on_momentum_unlocked)
	update_health(5, 5)


func _process(delta: float) -> void:
	_ui_time += delta
	if _dialogue_input_cd > 0.0:
		_dialogue_input_cd = maxf(0.0, _dialogue_input_cd - delta)
	if _dialogue_active and continue_label != null:
		var pulse := 0.62 + 0.38 * sin(_ui_time * 3.6)
		continue_label.modulate.a = pulse


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		if not _using_gamepad:
			_using_gamepad = true
			_update_dialogue_prompt()
	elif event is InputEventKey or event is InputEventMouseButton:
		if _using_gamepad:
			_using_gamepad = false
			_update_dialogue_prompt()
	if not _dialogue_active:
		return
	if pause_overlay.visible or defeat_overlay.visible or finale_overlay.visible:
		return
	if _dialogue_input_cd > 0.0:
		return

	var should_advance := false
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.is_echo():
			if (
				key_ev.keycode == KEY_SPACE
				or key_ev.physical_keycode == KEY_SPACE
				or key_ev.keycode == KEY_ENTER
				or key_ev.keycode == KEY_KP_ENTER
				or event.is_action_pressed("flap")
				or event.is_action_pressed("ui_accept")
			):
				should_advance = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			should_advance = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			should_advance = true
	elif event.is_action_pressed("flap") or event.is_action_pressed("ui_accept"):
		should_advance = true

	if should_advance:
		get_viewport().set_input_as_handled()
		_advance_dialogue()


func _unhandled_input(event: InputEvent) -> void:
	if _dialogue_active:
		return

	if event.is_action_pressed("pause_game"):
		if not defeat_overlay.visible and not finale_overlay.visible:
			get_viewport().set_input_as_handled()
			if get_tree().paused:
				_on_resume_pressed()
			else:
				_on_pause_pressed()


func update_health(current: int, max_hp: int) -> void:
	for child in health_box.get_children():
		child.queue_free()
	for i in range(max_hp):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(24, 14)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(4)
		sb.set_border_width_all(1)
		if i < current:
			sb.bg_color = Color(0.88, 0.20, 0.18, 0.96)
			sb.border_color = Color(1.0, 0.84, 0.42, 0.95)
			sb.shadow_color = Color(0.95, 0.25, 0.15, 0.35)
			sb.shadow_size = 4
		else:
			sb.bg_color = Color(0.10, 0.08, 0.14, 0.65)
			sb.border_color = Color(0.55, 0.46, 0.30, 0.45)
		pip.add_theme_stylebox_override("panel", sb)
		health_box.add_child(pip)


func update_momentum(ratio: float, charged: bool) -> void:
	momentum_bar.value = clampf(ratio * 100.0, 0.0, 100.0)
	if charged == _momentum_charged:
		return
	_momentum_charged = charged
	if charged:
		momentum_label.text = "MOMENTUM STRIKE READY" if GameState.has_momentum_strike else "DIVE STRIKE READY"
		momentum_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	else:
		momentum_label.text = "MOMENTUM"
		momentum_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))


func update_boss_health(current: int, max_hp: int, active: bool, b_name: String = "THE OCEAN COLOSSUS") -> void:
	boss_panel.visible = active
	boss_name_label.text = b_name
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = current
	$SafeMargin/ChapterBannerMargin.add_theme_constant_override("margin_top", 128 if active else 68)


func set_objective(text: String) -> void:
	if text == "":
		objective_panel.visible = false
	else:
		objective_label.text = "◆  " + text
		objective_panel.visible = true


func set_carrying_badge(passenger_id: String) -> void:
	if passenger_id == "sailor":
		weight_badge_label.text = "CARRYING SAILOR — HEAVY FLIGHT"
		weight_badge.visible = true
	elif passenger_id == "dhara":
		weight_badge_label.text = "CARRYING DHARA — SOAR TO SANCTUARY"
		weight_badge.visible = true
	elif passenger_id in ["water", "amrita", "resident"]:
		weight_badge_label.text = "CARRYING " + passenger_id.to_upper()
		weight_badge.visible = true
	else:
		weight_badge.visible = false


func set_cinematic_bars(active: bool) -> void:
	if _letterbox_tween and _letterbox_tween.is_valid():
		_letterbox_tween.kill()
	$SafeMargin/TopBar.visible = not active
	if active:
		letterbox_top.visible = true
		letterbox_bottom.visible = true
		letterbox_top.modulate.a = 0.0
		letterbox_bottom.modulate.a = 0.0
		_letterbox_tween = create_tween()
		_letterbox_tween.set_parallel(true)
		_letterbox_tween.tween_property(letterbox_top, "modulate:a", 1.0, 0.32)
		_letterbox_tween.tween_property(letterbox_bottom, "modulate:a", 1.0, 0.32)
	else:
		_letterbox_tween = create_tween()
		_letterbox_tween.set_parallel(true)
		_letterbox_tween.tween_property(letterbox_top, "modulate:a", 0.0, 0.28)
		_letterbox_tween.tween_property(letterbox_bottom, "modulate:a", 0.0, 0.28)
		_letterbox_tween.chain().tween_callback(func() -> void:
			letterbox_top.visible = false
			letterbox_bottom.visible = false
		)


func update_waypoint_indicator(screen_pos: Vector2, active: bool, label_text: String = "") -> void:
	if not active or _dialogue_active or pause_overlay.visible or defeat_overlay.visible or finale_overlay.visible:
		waypoint_badge.visible = false
		return
	var view := get_viewport().get_visible_rect().size
	var safe := Rect2(Vector2(36.0, 94.0), view - Vector2(72.0, 172.0))
	if OS.has_feature("mobile"):
		safe.size.y -= 100.0
	if safe.has_point(screen_pos):
		waypoint_badge.visible = false
		return
	var direction := (screen_pos - safe.get_center()) / (safe.size * 0.5)
	var arrow := ("◀" if direction.x < 0.0 else "▶") if absf(direction.x) > absf(direction.y) else ("▲" if direction.y < 0.0 else "▼")
	waypoint_label.text = (arrow + " " + label_text) if label_text != "" else arrow
	var badge_size := waypoint_badge.get_combined_minimum_size()
	var edge := safe.get_center() + (screen_pos - safe.get_center()) / maxf(absf(direction.x), absf(direction.y))
	waypoint_badge.size = badge_size
	waypoint_badge.position = (edge - badge_size * 0.5).clamp(safe.position, safe.end - badge_size)
	waypoint_badge.visible = true


func flap_prompt() -> String:
	if OS.has_feature("mobile"):
		return "Flap"
	return "A" if _using_gamepad else "Space"


func _update_dialogue_prompt() -> void:
	if OS.has_feature("mobile"):
		continue_label.text = "Tap to continue"
	elif _using_gamepad:
		continue_label.text = "Press A to continue"
	else:
		continue_label.text = "Space, Enter, or click to continue"


func _on_tempest_unlocked() -> void:
	tempest_badge.visible = true
	update_tempest_readiness(true)


func update_tempest_readiness(ready_to_cast: bool) -> void:
	tempest_label.text = "TEMPEST WINGS (E / X)" if ready_to_cast else "TEMPEST RECHARGING"
	tempest_badge.modulate.a = 1.0 if ready_to_cast else 0.66


func _on_momentum_unlocked() -> void:
	momentum_badge.visible = true


func show_chapter_banner(text: String, duration: float = 3.2) -> void:
	var parts := text.split("—")
	if parts.size() >= 2:
		chapter_banner.text = parts[0].strip_edges()
		chapter_sub_banner.text = parts[1].strip_edges()
		chapter_sub_banner.visible = true
	else:
		chapter_banner.text = "AWAKENING"
		chapter_sub_banner.text = text.strip_edges()
		chapter_sub_banner.visible = true

	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	chapter_banner_box.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(chapter_banner_box, "modulate:a", 1.0, 0.75)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(chapter_banner_box, "modulate:a", 0.0, 0.95)


func show_title_reveal() -> void:
	if _title_tween and _title_tween.is_valid():
		_title_tween.kill()
	title_reveal_box.modulate.a = 0.0
	_title_tween = create_tween()
	_title_tween.tween_property(title_reveal_box, "modulate:a", 1.0, 1.1)
	_title_tween.tween_interval(3.4)
	_title_tween.tween_property(title_reveal_box, "modulate:a", 0.0, 1.4)


func show_hint(text: String, duration: float = 5.5) -> void:
	hint_label.text = text
	hint_panel.visible = true
	hint_panel.modulate.a = 0.0
	if _hint_tween and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_panel, "modulate:a", 1.0, 0.35)
	if duration > 0.0:
		_hint_tween.tween_interval(duration)
		_hint_tween.tween_property(hint_panel, "modulate:a", 0.0, 0.6)
		_hint_tween.tween_callback(func() -> void: hint_panel.visible = false)


func hide_hint() -> void:
	hint_panel.visible = false


func start_dialogue(lines: Array[Dictionary]) -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_dialogue_queue = lines.duplicate(true)
	_dialogue_active = true
	_dialogue_input_cd = 0.14
	dialogue_panel.visible = true
	dialogue_panel.modulate.a = 0.0
	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	_dialogue_tween = create_tween()
	_dialogue_tween.tween_property(dialogue_panel, "modulate:a", 1.0, 0.24)
	PillowfortGamepad.clear_controls()
	_show_current_line()


func cancel_dialogue() -> void:
	_dialogue_queue.clear()
	_dialogue_active = false
	_dialogue_input_cd = 0.0
	dialogue_panel.visible = false


func _show_current_line() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_active = false
		_dialogue_input_cd = 0.0
		dialogue_panel.visible = false
		dialogue_finished.emit()
		return
	var entry: Dictionary = _dialogue_queue[0]
	var spk := str(entry.get("speaker", ""))
	speaker_label.text = spk
	dialogue_text.text = str(entry.get("text", ""))
	var accent := Color(0.99, 0.84, 0.42)
	if spk == "KADRU":
		accent = Color(0.55, 0.92, 0.68)
	elif spk == "GARUDA":
		accent = Color(1.0, 0.58, 0.42)
	elif spk == "STRANDED SAILOR" or spk == "TEMPEST WINGS":
		accent = Color(0.66, 0.94, 1.0)
	elif spk == "WISE SAGE":
		accent = Color(1.0, 0.88, 0.52)
	speaker_label.add_theme_color_override("font_color", accent)
	var rule := $SafeMargin/DialoguePanel/DialogueVBox.get_node_or_null("SpeakerRule") as ColorRect
	if rule != null:
		rule.color = Color(accent.r, accent.g, accent.b, 0.45)

	dialogue_text.modulate.a = 0.0
	var line_tw := create_tween()
	line_tw.tween_property(dialogue_text, "modulate:a", 1.0, 0.16)


func _advance_dialogue() -> void:
	if not _dialogue_active:
		return
	_dialogue_input_cd = 0.10
	AudioManager.play_sfx("ui_advance", -4.0)
	if not _dialogue_queue.is_empty():
		_dialogue_queue.remove_at(0)
	_show_current_line()


func is_dialogue_active() -> bool:
	return _dialogue_active


func show_defeat_screen(custom_hint: String = "") -> void:
	PillowfortGamepad.clear_controls()
	if custom_hint != "":
		defeat_desc.text = custom_hint
	defeat_overlay.visible = true
	get_tree().paused = true


func show_finale_screen() -> void:
	PillowfortGamepad.clear_controls()
	finale_overlay.visible = true
	get_tree().paused = true


func _on_sound_toggled(enabled: bool) -> void:
	AudioManager.set_muted(not enabled)


func _on_effects_volume_changed(value: float) -> void:
	AudioManager.set_effects_volume(value)
	_update_effects_volume_label(value)


func _update_effects_volume_label(value: float) -> void:
	effects_volume_label.text = "Effects volume   %d%%" % roundi(value * 100.0)


func _on_settings_pressed() -> void:
	_open_pause_menu(sound_toggle)


func _on_pause_pressed() -> void:
	_open_pause_menu(resume_btn)


func _open_pause_menu(initial_focus: Control) -> void:
	PillowfortGamepad.clear_controls()
	sound_toggle.set_pressed_no_signal(not GameState.muted)
	effects_slider.set_value_no_signal(GameState.effects_volume)
	_update_effects_volume_label(GameState.effects_volume)
	effects_toggle.set_pressed_no_signal(GameState.reduced_effects)
	pause_overlay.visible = true
	get_tree().paused = true
	initial_focus.grab_focus()


func _on_effects_toggled(enabled: bool) -> void:
	GameState.reduced_effects = enabled
	GameState.save_progress_async()


func _on_resume_pressed() -> void:
	pause_overlay.visible = false
	get_tree().paused = false


func _on_retry_pressed() -> void:
	pause_overlay.visible = false
	defeat_overlay.visible = false
	finale_overlay.visible = false
	get_tree().paused = false
	retry_checkpoint_requested.emit()


func _on_restart_pressed() -> void:
	pause_overlay.visible = false
	defeat_overlay.visible = false
	finale_overlay.visible = false
	get_tree().paused = false
	restart_journey_requested.emit()


func _on_title_pressed() -> void:
	pause_overlay.visible = false
	defeat_overlay.visible = false
	finale_overlay.visible = false
	get_tree().paused = false
	return_to_title_requested.emit()
