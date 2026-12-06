class_name SerpentBoss
extends BossBase

## Serpent boss: a head plus segments that follow the recorded head position
## history with an offset (no linear movement), each segment with its own HP.
## Biting an arena turret heals 15% HP and raises speed by 25%.

@export var segment_count := 8
@export var segment_spacing := 10
@export var move_speed := 90.0
@export var turn_rate := 3.0

var segments: Array = []
var position_history := PackedVector2Array()
var current_speed := 90.0
var _steer_angle := 0.0
var _bite_cooldown := 0.0

func _ready() -> void:
	super()
	max_health = 800.0
	health = max_health
	current_speed = move_speed
	position_history.append(global_position)
	for i in segment_count:
		var seg := SerpentSegment.new()
		seg.boss = self
		seg.index = i
		seg.position = global_position - Vector2((i + 1) * segment_spacing, 0)
		get_parent().add_child.call_deferred(seg)
		segments.append(seg)

func _physics_process(delta: float) -> void:
	_bite_cooldown = maxf(0.0, _bite_cooldown - delta)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		var desired := (player.global_position - global_position).angle()
		_steer_angle = rotate_toward(_steer_angle, desired, turn_rate * delta)
	velocity = Vector2.from_angle(_steer_angle) * current_speed
	move_and_slide()
	position_history.append(global_position)
	var max_history := segment_count * segment_spacing + segment_spacing + 8
	if position_history.size() > max_history:
		position_history = position_history.slice(position_history.size() - max_history)
	_update_segments()
	_check_turret_bite()

func _update_segments() -> void:
	for seg in segments:
		if not is_instance_valid(seg):
			continue
		var idx := position_history.size() - 1 - (seg.index + 1) * segment_spacing
		if idx >= 0:
			seg.global_position = position_history[idx]

func _check_turret_bite() -> void:
	if _bite_cooldown > 0.0:
		return
	var head_area := $HeadSensor as Area2D
	if head_area == null:
		return
	for area in head_area.get_overlapping_areas():
		if area.is_in_group("turrets"):
			_bite_cooldown = 1.0
			health = minf(max_health, health + max_health * 0.15)
			current_speed *= 1.25
			area.get_parent().queue_free()
			var tw := create_tween()
			tw.tween_property(self, "scale", Vector2(1.25, 1.25), 0.1)
			tw.tween_property(self, "scale", Vector2.ONE, 0.15)
			Sfx.play(self, 200.0, 0.2, 0.4)
			return

func die() -> void:
	for seg in segments:
		if is_instance_valid(seg):
			seg.queue_free()
	super()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 14.0, Color(0.75, 0.3, 0.2))
	draw_circle(Vector2(-5, -4), 3.5, Color(1.0, 0.9, 0.3))
	draw_circle(Vector2(5, -4), 3.5, Color(1.0, 0.9, 0.3))
	draw_line(Vector2(-4, 6), Vector2(4, 6), Color(0.4, 0.1, 0.05), 2.0)

class SerpentSegment extends Area2D:
	var boss: SerpentBoss
	var index := 0
	var hp := 80.0

	func _ready() -> void:
		add_to_group("enemies")
		collision_layer = 4
		collision_mask = 0
		monitorable = true
		monitoring = false
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 9.0
		shape.shape = circle
		add_child(shape)

	func take_damage(amount: float, _ignore_cap := false) -> void:
		hp -= amount
		modulate = Color(1.0, 0.5, 0.5)
		get_tree().create_timer(0.08).timeout.connect(func() -> void:
			if is_instance_valid(self):
				modulate = Color.WHITE)
		if hp <= 0.0 and boss:
			boss.take_damage(30.0, true)
			queue_free()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 9.0, Color(0.65, 0.25, 0.15))
		draw_circle(Vector2.ZERO, 5.0, Color(0.85, 0.45, 0.25))
