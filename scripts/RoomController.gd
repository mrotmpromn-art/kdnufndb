class_name RoomController
extends Node2D

## Room lifecycle: clear detection, reward drop formula hookup, Master Round
## pedestal when the boss dies without the player taking any damage.

@export var is_boss_room := false
@export var is_shop_room := false

var cleared := false
var player_took_damage := false

func _ready() -> void:
	GameManager.player_took_damage.connect(func(_amount: float) -> void:
		player_took_damage = true)

func _process(_delta: float) -> void:
	if cleared:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_on_cleared()

func _on_cleared() -> void:
	cleared = true
	GameManager.register_room_cleared()
	if is_boss_room and not player_took_damage:
		_spawn_master_round()

func _spawn_master_round() -> void:
	var pedestal := Area2D.new()
	pedestal.collision_layer = 32
	pedestal.collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	pedestal.add_child(shape)
	var visual := MasterRoundVisual.new()
	pedestal.add_child(visual)
	pedestal.body_entered.connect(func(body: Node2D) -> void:
		if body.is_in_group("player"):
			body.add_heart_container()
			Sfx.play(body, 1500.0, 0.3, 0.4)
			pedestal.queue_free())
	add_child(pedestal)
	pedestal.global_position = global_position + Vector2(0, -20)

class MasterRoundVisual extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 8.0, Color(0.95, 0.85, 0.4))
		draw_circle(Vector2.ZERO, 5.0, Color(0.8, 0.6, 0.2))
		draw_rect(Rect2(-1.5, -14, 3, 6), Color(0.95, 0.85, 0.4))
		var t := Time.get_ticks_msec() / 1000.0
		draw_circle(Vector2.ZERO, 9.0, Color(1, 1, 0.6, 0.25 + 0.15 * sin(t * 4.0)))

	func _process(_delta: float) -> void:
		queue_redraw()
