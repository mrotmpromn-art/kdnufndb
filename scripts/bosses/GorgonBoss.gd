class_name GorgonBoss
extends BossBase

## Gorgon: expanding ring of light across the arena. At the flash moment the
## dot product of the player's aim and the boss direction is checked; if the
## player is looking at the boss (angle < 90 degrees) they turn to stone.

@export var gaze_interval := 4.0
@export var ring_speed := 600.0
@export var flash_radius := 280.0
@export var max_ring_radius := 900.0

var _attack_timer := 2.0
var _ring_active := false
var _ring_radius := 0.0
var _flash_done := false

func _ready() -> void:
	super()
	max_health = 700.0
	health = max_health

func _physics_process(delta: float) -> void:
	if not _ring_active:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_start_gaze()
	else:
		_ring_radius += ring_speed * delta
		if not _flash_done and _ring_radius >= flash_radius:
			_flash_done = true
			_check_player_gaze()
		if _ring_radius >= max_ring_radius:
			_ring_active = false
			_ring_radius = 0.0
			_flash_done = false
			_attack_timer = gaze_interval
	queue_redraw()

func _start_gaze() -> void:
	_ring_active = true
	_ring_radius = 0.0
	_flash_done = false
	Sfx.play(self, 500.0, 0.4, 0.35)

func _check_player_gaze() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var to_boss := (global_position - player.global_position).normalized()
	if player.aim_direction.dot(to_boss) > 0.0:
		player.petrify(3.0)
		Sfx.play(player, 160.0, 0.4, 0.4)

func _draw() -> void:
	if _ring_active:
		var flash_col := Color(1.0, 1.0, 0.75) if not _flash_done else Color(1.0, 1.0, 1.0)
		draw_arc(Vector2.ZERO, _ring_radius, 0.0, TAU, 96, Color(flash_col.r, flash_col.g, flash_col.b, 0.85), 6.0 + 14.0 * (1.0 - _ring_radius / max_ring_radius))
		draw_circle(Vector2.ZERO, _ring_radius, Color(flash_col.r, flash_col.g, flash_col.b, 0.08))
	draw_circle(Vector2.ZERO, 18.0, Color(0.3, 0.75, 0.5))
	draw_circle(Vector2(-6, -4), 4.0, Color(1.0, 1.0, 0.4))
	draw_circle(Vector2(6, -4), 4.0, Color(1.0, 1.0, 0.4))
