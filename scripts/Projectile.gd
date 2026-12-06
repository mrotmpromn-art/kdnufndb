class_name Projectile
extends CharacterBody2D

## Generic projectile: gravity, bounces, lifetime, table interaction,
## secret wall interaction and boss-facing reflection (5x damage).

var speed := 600.0
var damage := 10.0
var gravity := 0.0
var bounces := 0
var lifetime := 2.0
var from_player := true
var reflectable := false
var piercing := false
var sets_fire := false
var infinite_ammo_source := false
var velocity := Vector2.ZERO

@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	if from_player:
		add_to_group("player_bullets")
		set_collision_layer_value(4, true)
		hitbox.collision_mask = 4 | 32
	else:
		add_to_group("enemy_bullets")
		set_collision_layer_value(5, true)
		hitbox.collision_mask = 2 | 32
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	hitbox.area_entered.connect(_on_hitbox_area_entered)

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	velocity.y += gravity * delta
	var col := move_and_collide(velocity * delta)
	if col:
		_handle_collision(col)

func _handle_collision(col: KinematicCollision2D) -> void:
	var collider = col.get_collider()
	if collider == null:
		return
	if collider.is_in_group("tables"):
		if from_player:
			add_collision_exception_with(collider)
			move_and_collide(velocity * delta)
			return
		collider.take_damage(damage)
		extinguish()
		return
	if collider.is_in_group("secret_walls"):
		if from_player and not infinite_ammo_source and collider.has_method("take_damage"):
			collider.take_damage(damage)
		extinguish()
		return
	if bounces > 0:
		bounces -= 1
		velocity = velocity.bounce(col.get_normal())
	else:
		extinguish()

func _on_hitbox_body_entered(body: Node2D) -> void:
	if from_player and body.is_in_group("enemies") and body.has_method("take_damage"):
		body.take_damage(damage, false)
		if sets_fire and body.has_method("ignite"):
			body.ignite()
		if not piercing:
			extinguish()
	elif not from_player and body.is_in_group("player"):
		body.take_damage(damage * 0.5)
		extinguish()

func _on_hitbox_area_entered(area: Area2D) -> void:
	if from_player and area.is_in_group("enemies") and area.has_method("take_damage"):
		area.take_damage(damage, false)
		if not piercing:
			extinguish()

## Invert into the target, switch to the player-bullet layer, 5x damage.
func reflect(target: Node2D) -> void:
	from_player = true
	reflectable = false
	damage *= 5.0
	set_collision_layer_value(5, false)
	set_collision_layer_value(4, true)
	hitbox.collision_mask = 4 | 32
	remove_from_group("enemy_bullets")
	add_to_group("player_bullets")
	if is_instance_valid(target):
		velocity = (target.global_position - global_position).normalized() * speed
	else:
		velocity = -velocity
	modulate = Color(0.6, 0.9, 1.0)

func extinguish() -> void:
	queue_free()
