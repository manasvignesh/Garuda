extends RefCounted

const SHEET = preload("res://assets/sprites/celestial_encounters.png")

const POT := Rect2(104, 17, 414, 556)
const WARDEN := Rect2(611, 36, 625, 508)
const SERPENT := Rect2(63, 614, 498, 601)
const WHEEL := Rect2(633, 614, 586, 599)
const WHEEL_PIVOT := Vector2(922, 917)
const WHEEL_SCALE := 0.76


static func texture(region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = region
	atlas.filter_clip = true
	return atlas
