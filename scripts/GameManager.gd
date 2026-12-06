extends Node

## Global run state: economy formulas, hitstop, screen shake relay, blanks.

signal player_took_damage(amount: float)
signal reward_dropped(kind: String, is_mimic: bool)
signal blank_used(pos: Vector2, radius: float)

const FLOOR_DPS_CAPS := {1: 120.0, 2: 145.0, 3: 170.0, 4: 195.0, 5: 220.0}

var coolness := 0
var curse := 0
var floor_number := 1
var rooms_cleared := 0
var rooms_without_reward := 0
var player_took_damage_flag := false
var camera: Camera2D = null

var _hitstop_active := false

func _ready() -> void:
	randomize()

func dps_threshold() -> float:
	return float(FLOOR_DPS_CAPS.get(floor_number, 220.0))

func register_player_hit(amount: float) -> void:
	player_took_damage_flag = true
	player_took_damage.emit(amount)

func reset_floor() -> void:
	rooms_without_reward = 0
	player_took_damage_flag = false

func register_room_cleared() -> void:
	rooms_cleared += 1
	if roll_reward():
		rooms_without_reward = 0
	else:
		rooms_without_reward += 1

func reward_chance() -> float:
	var chance := 0.01 + 0.09 * rooms_without_reward
	chance += coolness * 0.015
	chance -= curse * 0.01
	return clampf(chance, 0.0, 1.0)

func roll_reward() -> bool:
	if randf() >= reward_chance():
		return false
	var is_mimic := randf() < (0.02 + curse * 0.025)
	var kind := _roll_loot()
	reward_dropped.emit(kind, is_mimic)
	return true

func _roll_loot() -> String:
	var roll := randf()
	if roll < 0.40:
		return "casings"
	elif roll < 0.55:
		return "half_heart"
	elif roll < 0.68:
		return "heart"
	elif roll < 0.80:
		return "armor"
	elif roll < 0.90:
		return "key"
	elif roll < 0.97:
		return "blank"
	else:
		return "chest"

## Heavy-weapon hitstop: Engine.time_scale = 0.05 for a real 0.025 s.
func hitstop(duration := 0.025, scale := 0.05) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	var prev := Engine.time_scale
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = prev
	_hitstop_active = false

func shake(strength := 6.0, duration := 0.2) -> void:
	if camera and camera.has_method("shake"):
		camera.shake(strength, duration)

## Blank: pushes back bullets and instantly shatters cracked secret walls nearby.
func trigger_blank(pos: Vector2, radius := 140.0) -> void:
	blank_used.emit(pos, radius)
	for wall in get_tree().get_nodes_in_group("secret_walls"):
		if wall.cracked and wall.global_position.distance_to(pos) <= radius:
			wall.shatter()
	shake(9.0, 0.25)
	for bullet in get_tree().get_nodes_in_group("enemy_bullets"):
		if bullet is Projectile and bullet.global_position.distance_to(pos) <= radius:
			bullet.extinguish()
