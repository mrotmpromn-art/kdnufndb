class_name WeaponData
extends Resource

## Data-driven weapon definition: 4 fundamental architectures
## (Projectile / Beam / Charge / Burst) plus reload, synergy and economy flags.

enum Type { PROJECTILE, BEAM, CHARGE, BURST }

@export var id := ""
@export var display_name := ""
@export var type: Type = Type.PROJECTILE

@export_group("Stats")
@export var damage := 10.0
@export var fire_rate := 5.0
@export var magazine_size := 12
@export var reload_time := 1.2

@export_group("Reload")
@export var active_reload := false
@export var active_reload_zone_start := 0.55
@export var active_reload_zone_end := 0.80
@export var active_reload_buff := 1.5

@export_group("Projectile")
@export var spread_angle := 4.0
@export var projectile_speed := 600.0
@export var projectile_gravity := 0.0
@export var bounces := 0
@export var lifetime := 2.0
@export var projectile_scene: PackedScene
@export var projectile_color := Color(1, 1, 1)

@export_group("Beam")
@export var beam_range := 600.0
@export var beam_tick_interval := 0.05
@export var beam_width := 4.0
@export var beam_color := Color(1.0, 0.3, 0.25)
@export var shoots_lightning := false

@export_group("Charge")
@export var charge_time := 1.0

@export_group("Burst")
@export var burst_count := 3
@export var burst_delay := 0.06

@export_group("Economy / Flags")
@export var infinite_ammo := false
@export var reserve_ammo := 250
@export var reflectable := false
@export var dps_cap_immune := false
@export var sets_fire := false
@export var heavy := false
