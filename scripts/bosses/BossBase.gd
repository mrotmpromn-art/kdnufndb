class_name BossBase
extends CharacterBody2D

## Boss foundation: 1-second DPS cap window (excess damage multiplied by 0.15,
## bypassed for special weapons) and no-damage tracking for the Master Round.

signal boss_died(no_damage_run: bool)

@export var max_health := 500.0
@export var dps_threshold := 120.0

var health := 500.0
var _damage_events: Array[Vector2] = []

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	add_to_group("bosses")

func take_damage(amount: float, ignore_cap := false) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_prune_events(now)
	var effective := amount
	if not ignore_cap:
		var window_sum := 0.0
		for e in _damage_events:
			window_sum += e.y
		var projected := window_sum + amount
		if projected > dps_threshold:
			var excess := projected - dps_threshold
			effective = amount - excess * 0.85
	effective = maxf(effective, 0.0)
	health -= effective
	_damage_events.append(Vector2(now, effective))
	_on_damaged(effective)
	if health <= 0.0:
		die()

func _prune_events(now: float) -> void:
	_damage_events = _damage_events.filter(func(e: Vector2) -> bool:
		return now - e.x <= 1.0)

func _on_damaged(_effective: float) -> void:
	modulate = Color(1.0, 0.6, 0.6)
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if is_instance_valid(self):
			modulate = Color.WHITE)

func die() -> void:
	var no_damage := not GameManager.player_took_damage_flag
	GameManager.shake(10.0, 0.4)
	boss_died.emit(no_damage)
	queue_free()
