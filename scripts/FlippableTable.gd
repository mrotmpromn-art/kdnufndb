class_name FlippableTable
extends StaticBody2D

## Flippable table: 4 interaction triggers, E to flip away from the player,
## a 0.1 s bullet-deflecting impulse on impact, 35 HP cover once flipped and
## an on_table_jumped signal for Table Tech artifacts.

signal on_table_jumped

const TABLE_HP := 35.0
const IMPULSE_TIME := 0.1
const FLIP_DISTANCE := 44.0

var flipped := false
var hp := -1.0

var _player_near := false
var _impulse_active := false

@onready var impulse_area: Area2D = $ImpulseArea
@onready var sprite: Polygon2D = $Sprite

func _ready() -> void:
	add_to_group("tables")
	impulse_area.monitoring = false
	impulse_area.body_entered.connect(_on_impulse_body)
	for trigger_name in ["TriggerUp", "TriggerDown", "TriggerLeft", "TriggerRight"]:
		var trigger: Area2D = get_node(trigger_name)
		trigger.body_entered.connect(func(body: Node2D) -> void:
			if body.is_in_group("player"):
				_player_near = true)
		trigger.body_exited.connect(func(body: Node2D) -> void:
			if body.is_in_group("player"):
				_player_near = false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _player_near and not flipped:
		_flip()

func _flip() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var away := global_position - player.global_position
	flip_table(away)

func flip_table(away: Vector2) -> void:
	if flipped:
		return
	flipped = true
	hp = TABLE_HP
	var dir := away
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	if absf(dir.x) >= absf(dir.y):
		dir = Vector2(signf(dir.x), 0)
	else:
		dir = Vector2(0, signf(dir.y))
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "position", position + dir * FLIP_DISTANCE, 0.18)
	tw.parallel().tween_property(self, "rotation_degrees", 90.0 * signf(dir.x if dir.x != 0.0 else dir.y), 0.18)
	_impulse_active = true
	impulse_area.monitoring = true
	for body in impulse_area.get_overlapping_bodies():
		_on_impulse_body(body)
	get_tree().create_timer(IMPULSE_TIME).timeout.connect(func() -> void:
		_impulse_active = false
		impulse_area.monitoring = false)
	Sfx.play(self, 240.0, 0.15, 0.4)

func _on_impulse_body(body: Node2D) -> void:
	if not _impulse_active:
		return
	if body is Projectile and not body.from_player:
		body.extinguish()

func take_damage(amount: float) -> void:
	if not flipped:
		return
	hp -= amount
	sprite.modulate = Color(1.0, 0.5, 0.4)
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		sprite.modulate = Color.WHITE)
	if hp <= 0.0:
		queue_free()

func notify_player_rolled_over() -> void:
	on_table_jumped.emit()
