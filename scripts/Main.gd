extends Node2D

## Test arena bootstrap: pours demo liquids so reactions can be tried
## (shoot into the oil to ignite it, use a blank near cracked walls).

const WATER_POS := Vector2(300, 380)
const OIL_POS := Vector2(600, 150)

func _ready() -> void:
	LiquidSystem.pour(WATER_POS, LiquidSystem.Type.WATER, 2)
	LiquidSystem.pour(OIL_POS, LiquidSystem.Type.OIL, 2)
	LiquidSystem.explosion_at.connect(_on_explosion)
	LiquidSystem.steam_at.connect(_on_steam)

func _process(_delta: float) -> void:
	for c in LiquidSystem.cells:
		pass

func _on_explosion(pos: Vector2, radius: float) -> void:
	GameManager.shake(10.0, 0.3)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.global_position.distance_to(pos) <= radius and enemy.has_method("take_damage"):
			enemy.take_damage(40.0)

func _on_steam(_pos: Vector2) -> void:
	pass
