class_name Enemy
extends CharacterBody2D

## Basic chase enemy with burn support; used for arena testing and room clears.

@export var max_health := 40.0
@export var speed := 55.0
@export var chase := true
@export var contact_damage := 0.5

var health := 40.0
var burning := false
var _burn_ticks := 0.0

func _ready() -> void:
	health = max_health
	add_to_group("enemies")

func _physics_process(delta: float) -> void:
	if burning:
		_burn_ticks -= delta
		if _burn_ticks <= 0.0:
			_burn_ticks = 0.5
			take_damage(4.0)
		modulate = Color(1.0, 0.5 + 0.3 * sin(Time.get_ticks_msec() * 0.02), 0.4)
	if not chase:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dir := (player.global_position - global_position).normalized()
	velocity = dir * speed
	move_and_slide()
	if global_position.distance_to(player.global_position) < 16.0 and player.has_method("take_damage"):
		player.take_damage(contact_damage)

func take_damage(amount: float, _ignore_cap := false) -> void:
	health -= amount
	modulate = Color(1.0, 0.4, 0.4)
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if is_instance_valid(self) and not burning:
			modulate = Color.WHITE)
	if health <= 0.0:
		die()

func ignite() -> void:
	burning = true
	_burn_ticks = 0.5

func die() -> void:
	queue_free()
