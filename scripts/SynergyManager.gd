extends Node

## Synergy engine: recomputes an inventory hash on every pickup/drop,
## detects known ID pairs, pops the blue arrow and overrides weapon stats.

signal synergy_acquired(synergy_id: StringName)
signal inventory_changed

const SYNERGIES := {
	&"rusty_ruby": {
		"items": ["rusty_sidearm", "ruby_bracelet"],
		"fire_rate_mult": 1.5,
		"damage_mult": 1.25,
		"projectile_mod": "flame",
		"sets_fire": true,
	},
	&"ice_mage": {
		"items": ["flame_bellow", "chill_bullets"],
		"damage_mult": 1.4,
		"projectile_mod": "frost",
	},
	&"rail_wizard": {
		"items": ["railgun", "energy_shield"],
		"fire_rate_mult": 1.5,
		"charge_time_mult": 0.6,
		"pierce": true,
	},
}

var inventory: Array[String] = []
var active_synergies: Array[StringName] = []
var _last_hash := 0

func add_item(id: String) -> void:
	inventory.append(id)
	recalc()

func remove_item(id: String) -> void:
	inventory.erase(id)
	recalc()

func recalc() -> void:
	var h := hash(inventory)
	if h == _last_hash:
		return
	_last_hash = h
	var previous := active_synergies.duplicate()
	active_synergies.clear()
	for id in SYNERGIES:
		var data: Dictionary = SYNERGIES[id]
		if _has_all(data["items"]):
			active_synergies.append(id)
	for id in active_synergies:
		if not previous.has(id):
			synergy_acquired.emit(id)
			_spawn_arrow_popup()
			Sfx.play(self, 1250.0, 0.12, 0.35)
	inventory_changed.emit()

func _has_all(items: Array) -> bool:
	for item in items:
		if not inventory.has(item):
			return false
	return true

## Returns a stat-overridden copy of the weapon for the current synergies.
func apply_to_weapon(base: WeaponData) -> WeaponData:
	if base == null:
		return null
	var w := base.duplicate() as WeaponData
	for id in active_synergies:
		var data: Dictionary = SYNERGIES[id]
		w.fire_rate *= data.get("fire_rate_mult", 1.0)
		w.damage *= data.get("damage_mult", 1.0)
		w.charge_time *= data.get("charge_time_mult", 1.0)
		if data.get("sets_fire", false):
			w.sets_fire = true
		if data.get("pierce", false):
			w.bounces = maxi(w.bounces, 0)
		match data.get("projectile_mod", ""):
			"flame":
				w.sets_fire = true
				w.projectile_color = Color(1.0, 0.45, 0.1)
			"frost":
				w.projectile_color = Color(0.5, 0.8, 1.0)
	return w

func _spawn_arrow_popup() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var arrow := SynergyArrow.new()
	arrow.position = player.global_position + Vector2(0, -30)
	player.get_parent().add_child(arrow)
	var tw := arrow.create_tween()
	tw.tween_property(arrow, "position:y", arrow.position.y - 18.0, 0.6)
	tw.parallel().tween_property(arrow, "modulate:a", 0.0, 0.6).set_delay(0.4)
	tw.tween_callback(arrow.queue_free)

class SynergyArrow extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array([
			Vector2(0, -9), Vector2(7, 0), Vector2(3, 0), Vector2(3, 9),
			Vector2(-3, 9), Vector2(-3, 0), Vector2(-7, 0),
		])
		draw_colored_polygon(pts, Color(0.45, 0.7, 1.0))
