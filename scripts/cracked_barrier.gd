class_name CrackedBarrier
extends StaticBody2D

signal shattered(world_pos: Vector2)
signal bumped_without_momentum

@export var required_momentum: float = 0.52

var is_shattered: bool = false
var _time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var col_shape: CollisionShape2D = $CollisionShape2D
@onready var hit_area: Area2D = $HitArea


func _ready() -> void:
	hit_area.body_entered.connect(_on_hit_body_entered)


func reset_barrier() -> void:
	is_shattered = false
	visible = true
	col_shape.set_deferred("disabled", false)
	hit_area.set_deferred("monitoring", true)


func _process(delta: float) -> void:
	if is_shattered:
		return
	_time += delta
	# Subtle golden pulse on the cracked stone fissures
	var pulse := 0.5 + 0.5 * sin(_time * 4.2)
	sprite.modulate = Color(1.0 + pulse * 0.12, 0.98 + pulse * 0.08, 0.95)


func _on_hit_body_entered(body: Node2D) -> void:
	if is_shattered or not (body is Garuda):
		return
	var garuda := body as Garuda
	if garuda.dive_strike_active or garuda.momentum >= required_momentum or garuda.velocity.length() >= 480.0:
		_shatter(garuda)
	else:
		AudioManager.play_sfx("impact_armor", -2.0, 0.88)
		garuda.bounce_off_target(garuda.global_position - global_position, false)
		bumped_without_momentum.emit()


func _shatter(garuda: Garuda) -> void:
	open_passage()
	AudioManager.play_sfx("stone_shatter", 1.0, randf_range(0.95, 1.05))
	AudioManager.play_sfx("momentum_boom", -2.0, 1.02)
	garuda.velocity.x = maxf(garuda.velocity.x, 380.0)
	garuda.velocity.y = minf(garuda.velocity.y, -140.0)
	shattered.emit(global_position)


func open_passage() -> void:
	is_shattered = true
	visible = false
	col_shape.set_deferred("disabled", true)
	hit_area.set_deferred("monitoring", false)
