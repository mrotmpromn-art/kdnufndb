class_name AgunimBoss
extends BossBase

## Agunim: teleports around the arena and casts volleys of reflectable
## projectiles that the player can parry or roll-reflect back for 5x damage.

@export var volley_size := 5
@export var cast_interval := 2.2
@export var teleport_interval := 4.0
@export var arena_bounds := Rect2(80, 80, 640, 360)

var _cast_timer := 1.5
var _teleport_timer := 4.0

func _ready() -> void:
	super()
	max_health = 600.0
	health = max_health

func _physics_process(delta: float) -> void:
	_cast_timer -= delta
	_teleport_timer -= delta
	if _teleport_timer <= 0.0:
		_teleport_timer = teleport_interval
		_teleport()
	if _cast_timer <= 0.0:
		_cast_timer = cast_interval
		_cast_volley()

func _teleport() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var pos := Vector2.ZERO
	for i in 12:
		pos = Vector2(
			randf_range(arena_bounds.position.x, arena_bounds.end.x),
			randf_range(arena_bounds.position.y, arena_bounds.end.y))
		if player == null or pos.distance_to(player.global_position) > 140.0:
			break
	global_position = pos
	modulate.a = 0.4
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	Sfx.play(self, 900.0, 0.12, 0.3)

func _cast_volley() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var base_dir := (player.global_position - global_position).normalized()
	for i in volley_size:
		var angle := deg_to_rad((i - (volley_size - 1) * 0.5) * 12.0)
		var proj := _spawn_reflectable()
		proj.velocity = base_dir.rotated(angle) * proj.speed
		player.get_parent().add_child(proj)
		proj.global_position = global_position + base_dir.rotated(angle) * 20.0
	Sfx.play(self, 350.0, 0.2, 0.35)

func _spawn_reflectable() -> Projectile:
	var scene: PackedScene = load("res://scenes/Projectile.tscn")
	var proj: Projectile = scene.instantiate()
	proj.speed = 220.0
	proj.damage = 1.0
	proj.from_player = false
	proj.reflectable = true
	proj.lifetime = 6.0
	proj.modulate = Color(0.7, 0.5, 1.0)
	return proj

func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.5, 0.35, 0.75))
	draw_circle(Vector2.ZERO, 10.0, Color(0.85, 0.75, 1.0))
	draw_rect(Rect2(-16, 12, 32, 4), Color(0.35, 0.25, 0.5))
