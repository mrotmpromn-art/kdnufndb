class_name SecretWall
extends StaticBody2D

## Secret room wall: 30 HP, immune to infinite-ammo bullets, switches to a
## cracked tile below 15 HP, instantly shattered by blanks/explosions.

signal wall_destroyed

const WALL_HP := 30.0
const CRACK_THRESHOLD := 15.0

var wall_hp := WALL_HP
var cracked := false

@onready var sprite: Polygon2D = $Sprite

func _ready() -> void:
	add_to_group("secret_walls")

func take_damage(amount: float) -> void:
	wall_hp -= amount
	if wall_hp < CRACK_THRESHOLD and not cracked:
		cracked = true
		sprite.color = Color(0.45, 0.4, 0.35)
		queue_redraw()
	if wall_hp <= 0.0:
		shatter()

func shatter() -> void:
	wall_destroyed.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	Sfx.play(self, 150.0, 0.2, 0.5)

func _draw() -> void:
	if cracked:
		draw_line(Vector2(-8, -8), Vector2(8, 8), Color(0.1, 0.1, 0.1, 0.8), 2.0)
		draw_line(Vector2(6, -10), Vector2(-4, 10), Color(0.1, 0.1, 0.1, 0.8), 1.5)
