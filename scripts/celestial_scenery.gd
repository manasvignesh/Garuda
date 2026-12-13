extends Node2D

const Route = preload("res://scripts/celestial_route.gd")
const CelestialArt = preload("res://scripts/celestial_art.gd")
const DAWN = preload("res://assets/backgrounds/bg_dawn_sky.png")
const STORM = preload("res://assets/backgrounds/bg_ocean_storm.png")
const GORGE = preload("res://assets/backgrounds/bg_gorge_sky.png")
const ATLAS = preload("res://assets/backgrounds/celestial_atlas.jpg")
const SHRINE = preload("res://assets/sprites/hermitage_shrine.png")
const HOUSE = preload("res://assets/sprites/home_pavilion.png")
const STONE = preload("res://assets/sprites/cliff_terrace.png")
const VINATA = preload("res://assets/sprites/vinata.png")
const KADRU = preload("res://assets/sprites/kadru.png")
const CAST_PATH := "res://assets/sprites/celestial_cast.png"
const RESIDENTS := [
	preload("res://assets/sprites/sailor.png"),
	preload("res://assets/sprites/sage.png"),
	preload("res://assets/sprites/dhara_guide.png"),
]
const INK := Color("#242031")
const GOLD := Color("#f2be68")
const SKYBLUE := Color("#94e5ff")
const DANGER := Color("#ff997e")
const GROUND := [Color("#55613b"), Color("#6f4637"), Color("#51445d"), Color("#5d6675"),
	Color("#ad855b"), Color("#78624b"), Color("#74583e")]
const EDGES := [Color("#c0bf67"), Color("#bb854e"), Color("#b281c3"), Color("#aab8cb"),
	Color("#ffdb94"), Color("#d4a965"), Color("#c7bc6b")]

var journey: Node2D
var chapter: int
var background: TextureRect
var dust: Array[Vector3] = []
var pot: AtlasTexture
var warden: AtlasTexture
var serpent: AtlasTexture
var wheel: AtlasTexture
var nila: AtlasTexture
var vishnu: AtlasTexture
var indra: AtlasTexture
var visible_world := Rect2()


func _ready() -> void:
	chapter = journey.chapter
	var terrain := Node2D.new()
	terrain.z_index = -1
	add_child(terrain)
	terrain.draw.connect(func() -> void:
		for ledge: Rect2 in journey.region["platforms"]:
			_draw_ledge(terrain, ledge)
	)
	pot = CelestialArt.texture(CelestialArt.POT)
	warden = CelestialArt.texture(CelestialArt.WARDEN)
	serpent = CelestialArt.texture(CelestialArt.SERPENT)
	wheel = CelestialArt.texture(CelestialArt.WHEEL)
	if chapter == 6:
		nila = _cast_sprite(load(CAST_PATH), Rect2(79, 101, 343, 877))
	elif chapter == 10:
		var cast_atlas: Texture2D = load(CAST_PATH)
		vishnu = _cast_sprite(cast_atlas, Rect2(551, 8, 400, 972))
		indra = _cast_sprite(cast_atlas, Rect2(1074, 6, 432, 974))
	var art: int = journey.region["art"]
	var viewport_layer := CanvasLayer.new()
	viewport_layer.layer = -4
	add_child(viewport_layer)
	var backdrop: Texture2D = [DAWN, GORGE, GORGE, GORGE, STORM, DAWN][art]
	var tint: Color = [Color.WHITE, Color("#c38369"), Color("#9a82be"), Color("#ffe0b0"),
		Color("#8199c2"), Color("#ffbf9c")][art]
	if chapter == 7:
		backdrop = load("res://assets/backgrounds/bg_threshold_storm.png")
		tint = Color.WHITE
	elif chapter == 9:
		backdrop = load("res://assets/backgrounds/bg_amrita_vault.png")
		tint = Color.WHITE
	elif chapter == 10:
		backdrop = load("res://assets/backgrounds/bg_vinata_homecoming.png")
		tint = Color.WHITE
	elif art < 4:
		var half := ATLAS.get_size() / 2.0
		var tile := AtlasTexture.new()
		tile.atlas = ATLAS
		tile.region = Rect2(Vector2(art % 2, floori(art * 0.5)) * half, half).grow(-2.0)
		tile.filter_clip = true
		backdrop = tile
		tint = Color.WHITE
	elif art == 4:
		var clouds := AtlasTexture.new()
		clouds.atlas = STORM
		clouds.region = Rect2(Vector2.ZERO, STORM.get_size() * Vector2(1.0, 0.68))
		clouds.filter_clip = true
		backdrop = clouds
	background = _background_layer(viewport_layer, backdrop, tint)

	var random := RandomNumberGenerator.new()
	random.seed = 6991 + chapter
	for i in 95:
		dust.append(Vector3(random.randf_range(0, journey.region["length"]), random.randf_range(-250, 660), random.randf_range(0.5, 2.1)))


func _cast_sprite(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = region
	frame.filter_clip = true
	return frame


func _background_layer(parent: CanvasLayer, texture: Texture2D, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(rect)
	return rect


func _process(_delta: float) -> void:
	var size_px := get_viewport_rect().size
	var center: Vector2 = journey.camera.get_screen_center_position()
	var span: Vector2 = size_px / journey.camera.zoom
	visible_world = Rect2(center - span * 0.5, span).grow(95.0)
	var scroll: float = clampf(center.x / float(journey.region["length"]), 0.0, 1.0)
	var desired := size_px + Vector2(175, 60)
	if background.size != desired:
		background.size = desired
	background.position = Vector2(-175.0 * scroll, -24.0 - center.y * 0.08)
	queue_redraw()


func _draw() -> void:
	if journey == null:
		return
	_draw_location_props()
	_draw_particles()
	for zone: Rect2 in journey.current_zones:
		_draw_current(zone)

	match chapter:
		4: _draw_rescue()
		5: _draw_water_trial(Route.FOREST_POOLS, Route.FOREST_FIRES)
		6: _draw_court()
		7: _draw_storm()
		8: _draw_guard()
		9: _draw_vault()
		10: _draw_homecoming()

	if not journey.objective_label.is_empty():
		_beacon(journey.objective, GOLD)
	if not journey.fire_prompt.is_empty():
		_draw_action_prompt(journey.fire_prompt_position, journey.fire_prompt)
	if not journey.water_preview.is_empty():
		_draw_water_guide()
	if not journey.local_prompt.is_empty():
		_draw_action_prompt(journey.local_prompt_point, journey.local_prompt)
	for pulse: Dictionary in journey.impact_pulses:
		var age := float(pulse["age"]) / 0.58
		var color: Color = pulse["color"]
		var radius := lerpf(16.0, float(pulse["size"]), ease(age, 0.45))
		draw_arc(pulse["position"], radius, 0, TAU, 40, Color(color, (1.0 - age) * 0.72), lerpf(5.0, 1.2, age), true)
		if not GameState.reduced_effects:
			for i in 9:
				var ray := Vector2.from_angle(i * TAU / 9.0)
				draw_line(pulse["position"] + ray * (radius * 0.84), pulse["position"] + ray * (radius * 1.12),
					Color(color, (1.0 - age) * 0.60), 2.2, true)
	if journey.gust_flash > 0.0 and chapter != 8:
		var age: float = 1.0 - journey.gust_flash / 0.44
		var direction: Vector2 = journey.gust_direction
		var origin: Vector2 = journey.gust_origin
		for i in 3:
			var radius := 48.0 + 174.0 * age - i * 15.0
			var angle := direction.angle()
			draw_arc(origin, radius, angle - 0.62, angle + 0.62, 30, Color(SKYBLUE, (1.0 - age) * (0.55 - 0.11 * i)), 4.0 - i, true)


func _draw_location_props() -> void:
	match chapter:
		4:
			_sprite(HOUSE, Vector2(451, 546), 308.0)
			_sprite(HOUSE, Vector2(1110, 547), 294.0, Color("#e8cd91"))
			_sprite(HOUSE, Vector2(1570, 425), 260.0, Color("#f3d59a"))
			_sprite(SHRINE, Vector2(2385, 525), 326.0)
			_sprite(HOUSE, Vector2(2160, 525), 245.0, Color("#f3d59a"))
		5:
			_sprite(SHRINE, Vector2(2718, 515), 190.0, Color("#dca26d"))
		7:
			_sprite(SHRINE, Vector2(2220, 175), 228.0)
		8:
			for ledge: Rect2 in journey.region["platforms"]:
				_sprite(SHRINE, Vector2(ledge.get_center().x, ledge.position.y), 230.0, Color(1, 0.87, 0.60, 0.72))
		9:
			for x in [325.0, 1250.0, 1810.0, 2190.0, 3020.0]:
				_draw_brazier(Vector2(x, 551))
		10:
			_sprite(SHRINE, Vector2(770, 471), 205.0)
			_sprite(SHRINE, Vector2(1375, 530), 155.0, Color("#cfac85"))
			_sprite(HOUSE, Vector2(2310, 540), 338.0, Color("#ffdaa0"))


func _draw_ledge(terrain: Node2D, rect: Rect2) -> void:
	var color: Color = GROUND[chapter - 4]
	var lip: Color = EDGES[chapter - 4]
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	var span := rect.size.x
	var silhouette := PackedVector2Array([Vector2(x, y), Vector2(right, y),
		Vector2(right - 18, bottom - 24), Vector2(x + span * 0.61, bottom),
		Vector2(x + span * 0.27, bottom - 8), Vector2(x + 23, bottom - 29)])
	terrain.draw_colored_polygon(silhouette, color.darkened(0.34))
	terrain.draw_line(Vector2(x, y + 3), Vector2(right, y + 3), color.lightened(0.16), 14.0)
	terrain.draw_line(Vector2(x, y), Vector2(right, y), lip, 4.5, true)
	for i in range(1, maxi(2, ceili(span / 43.0))):
		var edge := x + 23.0 + i * 38.0 + sin(i * 5.1 + x) * 10.0
		if edge > right - 22:
			break
		var depth := minf(rect.size.y * 0.60, 34.0 + fposmod(i * 19.0, 65.0))
		terrain.draw_colored_polygon(PackedVector2Array([
			Vector2(edge - 18, y + 11), Vector2(edge + 13, y + 7),
			Vector2(edge + 18, y + depth), Vector2(edge - 8, y + depth + 4)]),
			color.lerp(INK, fposmod(i * 0.21, 0.64)))
		terrain.draw_line(Vector2(edge - 11, y + 8), Vector2(edge + 2, y + 6), Color(lip, 0.33), 3.0, true)
		if (chapter == 4 or chapter == 10) and i % 2 == 0:
			for blade in 3:
				var root := Vector2(edge + blade * 4, y)
				terrain.draw_line(root, root + Vector2((blade - 1) * 5, -7 - i % 8), lip.darkened(0.12), 1.3, true)
	var stone_tint := color.lerp(Color.WHITE, 0.64)
	var tile_count := maxi(1, roundi(span / 300.0))
	var tile_width := span / tile_count
	var tile_height := minf(87.0, rect.size.y + 7.0)
	for i in tile_count:
		var section := Rect2(x + i * tile_width, y - 8.0, tile_width, tile_height)
		if tile_count == 1:
			terrain.draw_texture_rect(STONE, section, false, stone_tint)
		else:
			var trim_left := 0.0 if i == 0 else 45.0
			var trim_right := 0.0 if i == tile_count - 1 else 42.0
			var source := Rect2(trim_left, 0, STONE.get_width() - trim_left - trim_right, STONE.get_height())
			terrain.draw_texture_rect_region(STONE, section, source, stone_tint)
	if chapter == 7 or chapter == 8 or chapter == 9:
		terrain.draw_line(Vector2(x + 8.0, y + 18.0), Vector2(right - 8.0, y + 18.0), Color(lip, 0.62), 2.4, true)
		for tile_index in range(1, ceili(span / 80.0)):
			var seam_x := x + tile_index * 80.0
			terrain.draw_line(Vector2(seam_x, y + 4.0), Vector2(seam_x - 3.0, y + 18.0), Color(INK, 0.65), 2.0, true)


func _draw_brazier(base: Vector2) -> void:
	if not visible_world.has_point(base):
		return
	var fire := base - Vector2(0, 44)
	var bronze := Color("#967046")
	draw_texture_rect(STONE, Rect2(base + Vector2(-34, -26), Vector2(68, 35)), false, Color("#cf9d63"))
	draw_colored_polygon(PackedVector2Array([fire + Vector2(-33, 2), fire + Vector2(33, 2),
		fire + Vector2(17, 20), fire + Vector2(-17, 20)]), bronze)
	draw_line(fire + Vector2(-34, 2), fire + Vector2(34, 2), GOLD, 4, true)
	draw_circle(fire, 41, Color("#ffb15b", 0.12), true, -1, true)
	for i in 4:
		var heat := fire + Vector2(i * 9 - 12, -5)
		var tip := heat + Vector2(sin(journey.elapsed * 7.0 + i) * 8.0, -14 - i % 3 * 6)
		draw_colored_polygon(PackedVector2Array([heat - Vector2(7, -4), tip, heat + Vector2(7, 4)]),
			Color("#f4834b").lerp(GOLD, i * 0.31))


func _draw_particles() -> void:
	var time: float = journey.elapsed
	var shade := Color("#ffb96f") if chapter == 5 else Color("#fff1bc")
	for mote in dust:
		var pos := Vector2(mote.x + sin(time * 0.8 + mote.x) * 19.0,
			fposmod(mote.y - time * (7.0 + 5.0 * mote.z), 910.0) - 230.0)
		if visible_world.has_point(pos):
			draw_circle(pos, mote.z, Color(shade, 0.20 + sin(mote.x + time * 3.1) * 0.12), true, -1, true)


func _draw_current(zone: Rect2) -> void:
	if not visible_world.intersects(zone):
		return
	for i in range(7):
		var travel := fposmod(float(i) / 7.0 + journey.elapsed * 0.53, 1.0)
		var p := zone.position + Vector2(zone.size.x * (0.5 + sin(i * 2.2) * 0.34), zone.size.y * (1.0 - travel))
		var color := Color(SKYBLUE, sin(travel * PI) * 0.52)
		var ribbon := PackedVector2Array([p + Vector2(-17, 40), p + Vector2(-8, 13), p + Vector2(6, -16), p + Vector2(19, -45)])
		draw_polyline(ribbon, color, 2.0, true)
		draw_polyline(PackedVector2Array([p + Vector2(6, -34), p + Vector2(19, -45), p + Vector2(22, -29)]), color, 2.3, true)


func _draw_rescue() -> void:
	for i in Route.SANCTUARY_REFUGES.size():
		var shelter: Vector2 = Route.SANCTUARY_REFUGES[i]
		_lantern(shelter + Vector2(-32, 35))
		if journey.resident == i:
			_beacon(shelter, GOLD)
	if journey.progress == 1:
		_draw_current(Route.SANCTUARY_DRAFT)
	for i in Route.SANCTUARY_RESIDENTS.size():
		if i >= journey.progress and i != journey.resident:
			var pos: Vector2 = Route.SANCTUARY_RESIDENTS[i]
			_sprite(RESIDENTS[i], pos + Vector2(0, 33), 86.0)
	for i in journey.progress:
		_sprite(RESIDENTS[i], Route.SANCTUARY_REFUGES[i] + Vector2(46, 34), 70.0)
	if not journey.rescue_prompt.is_empty():
		var point: Vector2 = journey.objective - Vector2(0, 88)
		_draw_action_prompt(point, journey.rescue_prompt)
	for fall: Dictionary in journey.roof_warnings:
		var x: float = fall["x"]
		var time: float = fall["time"]
		if time < 0.88:
			draw_rect(Rect2(x - 27, 15, 54, 540), Color(1.0, 0.24, 0.15, 0.13 + time * 0.13))
			draw_polyline(PackedVector2Array([Vector2(x - 24, 250), Vector2(x, 272), Vector2(x + 24, 250)]),
				Color("#ffbc7d"), 4.0, true)
		else:
			var p := Vector2(x, -80 + (time - 0.88) * 1050)
			draw_line(p + Vector2(-27, -13), p + Vector2(27, 13), INK, 19.0, true)
			draw_line(p + Vector2(-27, -15), p + Vector2(25, 10), Color("#ac7950"), 11.0, true)


func _draw_action_prompt(point: Vector2, text: String) -> void:
	var font := ThemeDB.fallback_font
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var bounds := Rect2(point - Vector2(size.x * 0.5 + 11.0, 23.0), Vector2(size.x + 22.0, 33.0))
	draw_rect(bounds, Color(0.10, 0.09, 0.12, 0.92))
	draw_rect(bounds, GOLD, false, 1.0)
	draw_string(font, point - Vector2(size.x * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)


func _draw_water_guide() -> void:
	var points: PackedVector2Array = journey.water_preview
	var tint := SKYBLUE if journey.water_on_target else Color(SKYBLUE, 0.54)
	for i in range(0, points.size() - 1, 2):
		draw_line(points[i], points[i + 1], tint, 2.6, true)
	draw_circle(points[points.size() - 1], 13.0, tint, false, 2.6, true)


func _draw_water_trial(pools: Array, fires: Array) -> void:
	for i in pools.size():
		_draw_pool(pools[i], i == journey.cooled.find(false))
	for i in fires.size():
		_draw_fire(fires[i], journey.cooled[i], i)
	for drop: Dictionary in journey.water_drops:
		var point: Vector2 = drop["position"]
		for i in 6:
			draw_line(point + Vector2(-25 + i * 10, i % 3 * 8), point + Vector2(-30 + i * 12, -29 - i % 3 * 10),
				Color(SKYBLUE, 0.75), 4, true)


func _draw_pool(pool: Vector2, active: bool) -> void:
	draw_set_transform(pool + Vector2(0, 29), 0.0, Vector2(1, 0.24))
	draw_circle(Vector2.ZERO, 96, Color("#24444e"), true, -1, true)
	draw_circle(Vector2.ZERO, 90, Color("#22617d") if active else Color("#3b5f63"), true, -1, true)
	draw_circle(Vector2.ZERO, 94, Color("#80cece") if active else Color("#54777e"), false, 4, true)
	for i in 4:
		draw_arc(Vector2.ZERO, 43.0 + i * 15.0, journey.elapsed + i, journey.elapsed + i + 2.4, 28, Color("#8cdeea"), 3.5, true)
	draw_set_transform(Vector2.ZERO)


func _draw_fire(p: Vector2, extinguished: bool, index: int) -> void:
	if extinguished:
		for j in 4:
			var up := fposmod(journey.elapsed * 0.43 + j / 4.0, 1.0)
			draw_circle(p + Vector2(sin(j + up * 3.0) * 22, -up * 100), 10 + up * 22, Color(0.72, 0.92, 0.93, (1.0 - up) * 0.18))
		return
	for j in 5:
		var up := fposmod(journey.elapsed * 0.28 + j / 5.0, 1.0)
		var smoke := p + Vector2(up * 120 + sin(j * 2.2 + up * 5.0) * 22.0, -40.0 - up * 224.0)
		draw_circle(smoke, 20.0 + up * 27.0, Color("#362d37", sin(up * PI) * 0.19), true, -1, true)
		if not GameState.reduced_effects:
			draw_circle(smoke + Vector2(-27, 26), 2.2, Color(GOLD, sin(up * PI) * 0.68), true, -1, true)
	for j in 8:
		var lift := 45.0 + 71.0 * absf(sin(j * 3.1 + journey.elapsed * 4.0 + index))
		var root := p + Vector2(j * 11 - 38, 4)
		var lean := sin(j * 5.0 + journey.elapsed * 4.0) * 22.0
		var flame := PackedVector2Array([root + Vector2(-16, 0), root + Vector2(-21, -12),
			root + Vector2(-16, -lift * 0.37), root + Vector2(lean * 0.48 - 4, -lift * 0.66),
			root + Vector2(lean, -lift), root + Vector2(lean * 0.45 + 8, -lift * 0.61),
			root + Vector2(17, -lift * 0.30), root + Vector2(20, -10), root + Vector2(14, 0)])
		draw_colored_polygon(flame, Color("#f24920").lerp(GOLD, float(j % 3) / 3))
		var core := PackedVector2Array([root + Vector2(-7, 0), root + Vector2(-8, -lift * 0.19),
			root + Vector2(lean * 0.5, -lift * 0.62), root + Vector2(8, -lift * 0.26), root + Vector2(9, 0)])
		draw_colored_polygon(core, Color("#ffcf73"))
	draw_circle(p + Vector2(0, -35), 53, Color(1.0, 0.42, 0.14, 0.14))


func _draw_court() -> void:
	for index in Route.COURT_GATES.size():
		var gap: Rect2 = Route.COURT_GATES[index]
		var lit: bool = index == journey.progress
		var rim := Color("#e5baff") if lit else Color("#86749a")
		if index >= journey.progress:
			for strip: Rect2 in [Rect2(gap.position.x, -500, gap.size.x, gap.position.y + 500),
				Rect2(gap.position.x, gap.end.y, gap.size.x, 725.0 - gap.end.y)]:
				draw_rect(strip, Color("#382b45"))
				for height in range(0, int(strip.size.y), 65):
					var band := Rect2(strip.position + Vector2(0, height), Vector2(strip.size.x, minf(68.0, strip.size.y - height)))
					draw_texture_rect(STONE, band, false, Color("#876b9f"))
		draw_rect(gap, Color(rim, 0.09 if lit else 0.015))
		draw_line(gap.position, gap.position + Vector2(gap.size.x, 0), rim, 5.0, true)
		draw_line(gap.end, gap.end - Vector2(gap.size.x, 0), rim, 5.0, true)
		_crystals(gap.position + Vector2(-15, 0), true, rim)
		_crystals(gap.end + Vector2(13, 1), false, rim)
	for index in Route.COURT_HEADS.size():
		var base: Vector2 = Route.COURT_HEADS[index]
		var head: Vector2 = journey.court_head(index)
		if journey.court_attack == index and not journey.court_hit and journey.court_clock < 0.91:
			_lunge_warning(base.x, base.x - 345.0, journey.court_lane, 54.0)
		_serpent(head, false, Color("#d29edb") if journey.court_attack == index else Color("#857197"), 218.0)
	_lantern(Route.COURT_PERCHES[2] + Vector2(0, 41))
	_sprite(nila, Vector2(2180, 475), 58.0, Color("#dac5ee"))


func _crystals(base: Vector2, hanging: bool, color: Color) -> void:
	var direction := 1.0 if hanging else -1.0
	for i in 3:
		var foot := base + Vector2(i * 14.0 - 14.0, 0)
		var peak := foot + Vector2(5.0 - i * 4.0, direction * (35.0 - i * 5.0))
		draw_colored_polygon(PackedVector2Array([foot - Vector2(10, 0), peak, foot + Vector2(11, 0)]), Color(color, 0.76))
		draw_line(foot, peak, Color("#efdcff"), 1.7, true)


func _lunge_warning(from_x: float, to_x: float, y: float, half_height: float) -> void:
	var lane := Rect2(to_x, y - half_height, from_x - to_x, half_height * 2.0)
	draw_rect(lane, Color(DANGER, 0.12))
	draw_dashed_line(lane.position, lane.position + Vector2(lane.size.x, 0), DANGER, 2.3, 14.0)
	draw_dashed_line(lane.end, lane.end - Vector2(lane.size.x, 0), DANGER, 2.3, 14.0)
	for i in 3:
		var arrow := Vector2(lerpf(to_x, from_x, (i + 1) * 0.25), y)
		draw_polyline(PackedVector2Array([arrow + Vector2(13, -11), arrow, arrow + Vector2(13, 11)]), DANGER, 3.2, true)


func _draw_storm() -> void:
	for i in Route.SKY_MARKS.size():
		var perch: Vector2 = Route.SKY_MARKS[i]
		_lantern(perch + Vector2(-48, 49))
		_lantern(perch + Vector2(48, 49))
		if i == journey.progress:
			draw_arc(perch, 55, 0, TAU, 36, Color(SKYBLUE, 0.72), 3, true)
	for p: Vector2 in Route.SKY_DUST:
		for i in 7:
			draw_circle(p + Vector2(i * 9 - 28, -i % 3 * 7 - 8), 13 + i, Color(0.71, 0.64, 0.59, 0.25))
	if journey.dust_timer > 0.0:
		for i in 13:
			var theta: float = i * 0.48 + journey.elapsed * 0.7
			draw_circle(journey.dust_origin + Vector2.from_angle(theta) * (42 + i * 6),
				36 + i * 4, Color(0.68, 0.61, 0.54, minf(journey.dust_timer, 1.0) * 0.13))
	var x: float = journey.lightning_x
	var clock: float = journey.lightning_clock
	if journey.lightning_warning:
		var strike: bool = clock > journey.STORM_WINDUP
		var width: float = journey.STORM_STRIKE_WIDTH
		var column := Rect2(x - width, -520, width * 2.0, 1170)
		var intensity := 0.20 if strike and not GameState.reduced_effects else 0.12
		draw_rect(column, Color(0.78, 0.73, 1.0, intensity))
		draw_dashed_line(column.position, Vector2(column.position.x, column.end.y), Color("#c4a6ff"), 3.0, 15.0)
		draw_dashed_line(Vector2(column.end.x, column.position.y), column.end, Color("#c4a6ff"), 3.0, 15.0)
		if strike:
			draw_polyline(PackedVector2Array([Vector2(x + 34, -520), Vector2(x - 25, -136),
				Vector2(x + 30, -12), Vector2(x - 16, 245), Vector2(x + 23, 354), Vector2(x - 24, 650)]),
				Color("#f5efff"), 7.5, true)
	var mark: Vector2 = journey.objective
	for i in 7:
		var p := mark + Vector2(20 + i * 13, -32 - i * 8 + sin(journey.elapsed * 2.5 + i) * 8.0)
		draw_polyline(PackedVector2Array([p + Vector2(-10, -4), p, p + Vector2(9, -6)]),
			Color("#fff6d6"), 2.8, true)
	for i in (36 if GameState.reduced_effects else 95):
		var mote := dust[i % dust.size()]
		var p := Vector2(mote.x, fposmod(mote.y + journey.elapsed * 540, 960.0) - 320.0)
		if visible_world.has_point(p):
			draw_line(p, p + Vector2(-20, 51), Color(0.67, 0.83, 1, 0.24), 1.0, true)


func _draw_guard() -> void:
	for i in Route.WARDENS.size():
		var p: Vector2 = Route.WARDENS[i]
		var active: bool = i == journey.warden_idx
		var spent: bool = i < journey.warden_idx
		var tint := Color.WHITE if active else Color("#b8acc1")
		if spent:
			p += Vector2(38.0, -32.0)
			tint = Color(0.78, 0.74, 0.81, 0.67)
		var scale_px := 0.36 + float(i) * 0.036
		var size_px := warden.get_size() * scale_px
		draw_texture_rect(warden, Rect2(p - size_px * Vector2(0.37, 0.56), size_px), false, tint)
		if not active:
			continue
		if journey.guard_open > 0.0:
			var radius: float = journey.WARDEN_SEAL_RADIUS
			draw_circle(p, radius, Color(GOLD, 0.15), true, -1.0, true)
			draw_arc(p, radius, 0.0, TAU, 48, Color("#4e352c", 0.73), 6.5, true)
			draw_arc(p, radius, -PI / 2.0, -PI / 2.0 + TAU * journey.guard_open / 5.7, 48, GOLD, 4.5, true)
			var cue := p - Vector2(0, radius + 18)
			draw_polyline(PackedVector2Array([cue + Vector2(-14, -11), cue, cue + Vector2(14, -11)]), GOLD, 4.0, true)
			_draw_action_prompt(cue + Vector2(116.0, -10), "DIVE HERE")
		elif journey.guard_charge > 0.0:
			draw_dashed_line(p, journey.guard_aim, Color(SKYBLUE, 0.60), 2.4, 17.0)
			draw_arc(p, 46.0 + journey.guard_charge * 30.0, 0, TAU, 38, Color(SKYBLUE, 0.77), 3.0, true)
		else:
			draw_arc(p, 58, -2.7, 1.62, 39, Color(GOLD, 0.56), 3.3, true)
	if journey.bolt_live:
		var p: Vector2 = journey.bolt_position
		var v: Vector2 = journey.bolt_velocity.normalized()
		var color := GOLD if journey.bolt_reflected else SKYBLUE
		if journey.bolt_reflected:
			draw_dashed_line(p, Route.WARDENS[journey.warden_idx], Color(GOLD, 0.65), 3.4, 17.0)
			v = p.direction_to(Route.WARDENS[journey.warden_idx])
		draw_line(p - v * 70.0, p, Color(color, 0.45), 15, true)
		draw_circle(p, 23, Color(color, 0.23), true, -1, true)
		draw_circle(p, 12, color, true, -1, true)
		draw_circle(p, 5, Color.WHITE, true, -1, true)
		if journey.guard_gust_ready:
			_draw_action_prompt(p - Vector2(0, 49), "GUST")


func _draw_vault() -> void:
	if journey.stage == 0:
		_draw_water_trial(Route.VAULT_POOLS, Route.VAULT_FIRES)
		var gate := Vector2(1392, 530)
		draw_texture_rect(STONE, Rect2(gate + Vector2(-29, -700), Vector2(58, 700)), false, Color("#a47952"))
		draw_line(gate + Vector2(-27, -635), gate + Vector2(-27, 0.0), Color("#e18c57"), 3, true)
	_lantern(Vector2(1885, 550))
	if journey.stage == 1:
		var radius := 215.0
		draw_arc(Route.WHEEL, radius, 0, TAU, 52, Color("#f1b977", 0.64), 2.1, true)
		for i in 12:
			var direction := Vector2.from_angle(i * TAU / 12.0)
			draw_line(Route.WHEEL + direction * radius, Route.WHEEL + direction * (radius + 14.0),
				Color("#f1b977", 0.62), 2.2, true)
	draw_set_transform(Route.WHEEL, journey.wheel_angle(), Vector2.ONE * CelestialArt.WHEEL_SCALE)
	draw_texture(wheel, CelestialArt.WHEEL.position - CelestialArt.WHEEL_PIVOT)
	draw_set_transform(Vector2.ZERO)
	if journey.stage == 2:
		for i in Route.VAULT_SERPENTS.size():
			var center: Vector2 = journey.serpent_head(i)
			var active: bool = not journey.serpent_defeated[i]
			var open: bool = journey.serpent_open(i)
			var engaging: bool = i == journey.serpent_defeated.find(false)
			var start: Vector2 = Route.VAULT_SERPENTS[i]
			if engaging and journey.serpent_clock(i) < 1.11:
				_lunge_warning(start.x, start.x - 233.0 - i * 36.0, start.y, 60.0)
			var tint := Color("#ffe3a2") if active else Color(0.61, 0.51, 0.49, 0.73)
			_serpent(center, false, tint, 214.0 + 24.0 * i)
			if open:
				draw_arc(center, 54, 0, TAU, 42, Color(SKYBLUE, 0.86), 3.0, true)
				if center.distance_to(journey.garuda.position) < 290.0:
					_draw_action_prompt(center - Vector2(0, 61), "GUST")
	if journey.garuda.carrying_passenger != "amrita":
		var pedestal := Route.AMRITA + Vector2(0, 40)
		draw_texture_rect(STONE, Rect2(pedestal - Vector2(54, 39), Vector2(108, 42)), false, Color("#edc88f"))
		_sprite(pot, pedestal - Vector2(0, 34), 59.0)


func _draw_homecoming() -> void:
	var stops := Route.HOME_LANTERNS
	for i in stops.size():
		var point: Vector2 = stops[i]
		_lantern(point + Vector2(-55, 34))
		_lantern(point + Vector2(51, 34))
		if i == journey.progress:
			draw_set_transform(point + Vector2(0, 28), 0.0, Vector2(1.0, 0.25))
			draw_arc(Vector2.ZERO, 65, 0, TAU, 36, Color(GOLD, 0.67), 2.6, true)
			draw_set_transform(Vector2.ZERO)
	if journey.progress > 2:
		var offering: Vector2 = stops[2] + Vector2(0, 39)
		_sprite(pot, offering, 42.0)
	_sprite(vishnu, stops[0] + Vector2(47, 40), 69.0, Color("#fff0cc"))
	_sprite(indra, stops[1] + Vector2(47, 40), 77.0, Color("#ffe0bd"))
	if journey.progress <= 2:
		_sprite(KADRU, stops[2] + Vector2(25, 38), 117.0)
	_sprite(VINATA, stops[3] + Vector2(30, 39), 121.0)


func _lantern(foot: Vector2) -> void:
	var flame := foot - Vector2(0, 46)
	var flicker := sin(journey.elapsed * 5.2 + foot.x) * 2.0
	draw_line(foot, flame, Color("#68442a"), 5.0, true)
	draw_line(foot + Vector2(-7, -2), foot + Vector2(7, -2), Color("#aa784a"), 4.0, true)
	draw_circle(flame, 24.0 + flicker, Color(GOLD, 0.13), true, -1, true)
	draw_circle(flame, 8.0 + flicker * 0.45, GOLD, true, -1, true)
	draw_circle(flame - Vector2(0, 1), 4.2, Color("#fff7bb"), true, -1, true)


func _serpent(center: Vector2, faces_right: bool, color: Color, width: float) -> void:
	var heading := 1.0 if faces_right else -1.0
	draw_set_transform(center, 0, Vector2(-heading, 1))
	var texture_size := serpent.get_size()
	var size_px := texture_size * (width / texture_size.x)
	draw_texture_rect(serpent, Rect2(-size_px * Vector2(0.17, 0.36), size_px), false, color)
	draw_set_transform(Vector2.ZERO)


func _sprite(texture: Texture2D, foot: Vector2, width: float, tint: Color = Color.WHITE) -> void:
	var natural := texture.get_size()
	var size_px := natural * (width / natural.x)
	draw_texture_rect(texture, Rect2(foot - Vector2(size_px.x * 0.5, size_px.y), size_px), false, tint)


func _beacon(point: Vector2, color: Color) -> void:
	var pulse := sin(journey.elapsed * 3.2) * 0.2 + 0.8
	var p := point - Vector2(0, 37)
	draw_circle(p, 21 + pulse * 7, Color(color, 0.12 * pulse), true, -1, true)
	draw_polyline(PackedVector2Array([p - Vector2(0, 10), p + Vector2(8, 0), p + Vector2(0, 10),
		p - Vector2(8, 0), p - Vector2(0, 10)]), Color(color, pulse), 2.0, true)
