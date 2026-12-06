class_name ReloadBar
extends Node2D

## Horizontal bar above the player's head: reload progress with a bright
## active-reload zone, or the charge meter for Charge weapons.

@export var weapon_system: WeaponSystem

const BAR_WIDTH := 26.0
const BAR_HEIGHT := 3.0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if weapon_system == null:
		return
	if weapon_system.is_reloading():
		var p := weapon_system.reload_progress()
		draw_rect(Rect2(-BAR_WIDTH * 0.5, -24.0, BAR_WIDTH, BAR_HEIGHT), Color(0, 0, 0, 0.6))
		if weapon_system.has_active_reload_zone():
			var zone := weapon_system.active_reload_zone()
			var zx := -BAR_WIDTH * 0.5 + zone.x * BAR_WIDTH
			var zw := (zone.y - zone.x) * BAR_WIDTH
			draw_rect(Rect2(zx, -24.0, zw, BAR_HEIGHT), Color(1, 1, 1, 0.95))
		draw_rect(Rect2(-BAR_WIDTH * 0.5, -24.0, p * BAR_WIDTH, BAR_HEIGHT), Color(0.35, 0.8, 1.0, 0.9))
	elif weapon_system.get_charge() > 0.0:
		var c := weapon_system.get_charge()
		draw_rect(Rect2(-BAR_WIDTH * 0.5, -24.0, BAR_WIDTH, BAR_HEIGHT), Color(0, 0, 0, 0.6))
		var col := Color(1.0, 0.9, 0.3) if c >= 1.0 else Color(0.9, 0.6, 0.2)
		draw_rect(Rect2(-BAR_WIDTH * 0.5, -24.0, c * BAR_WIDTH, BAR_HEIGHT), col)
