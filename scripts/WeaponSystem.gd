class_name WeaponSystem
extends Node2D

## Firing logic for Projectile / Beam / Charge / Burst weapons, empty-click
## auto reload, active reload zone bar, slow-mo weapon switching and synergy
## stat override.

signal ammo_changed(mag: int, reserve: int)
signal reload_started(duration: float)
signal reload_finished(buffed: bool)
signal weapon_switched(weapon: WeaponData)
signal charge_changed(value: float)

const SLOWMO_SCALE := 0.15
const SLOWMO_WHEEL_WINDOW := 0.4
const MUZZLE_OFFSET := 14.0

const DEFAULT_WEAPONS := [
	"res://weapons/rusty_sidearm.tres",
	"res://weapons/flame_bellow.tres",
	"res://weapons/railgun.tres",
	"res://weapons/burst_rifle.tres",
]

@export var player: Player

var weapons: Array[WeaponData] = []
var current_index := 0
var mag := 0
var reserve := 0

var _weapon: WeaponData
var _cooldown := 0.0
var _reloading := false
var _reload_t := 0.0
var _reload_buff := 1.0
var _charging := false
var _charge_t := 0.0
var _beam_tick_t := 0.0
var _burst_running := false
var _slowmo := false
var _slowmo_wheel_t := 0.0
var _beam_line: Line2D

func _ready() -> void:
	if weapons.is_empty():
		for path in DEFAULT_WEAPONS:
			var res := load(path)
			if res is WeaponData:
				weapons.append(res)
	_beam_line = Line2D.new()
	_beam_line.width = 4.0
	_beam_line.visible = false
	_beam_line.z_index = 5
	add_child(_beam_line)
	SynergyManager.inventory_changed.connect(_reapply_synergies)
	equip(0)

func equip(index: int) -> void:
	if weapons.is_empty():
		return
	current_index = wrapi(index, 0, weapons.size())
	_weapon = SynergyManager.apply_to_weapon(weapons[current_index])
	_reloading = false
	_charging = false
	_charge_t = 0.0
	mag = _weapon.magazine_size
	reserve = _weapon.reserve_ammo
	_reload_buff = 1.0
	ammo_changed.emit(mag, reserve)
	weapon_switched.emit(_weapon)

func _weapon_base() -> WeaponData:
	return weapons[current_index] if current_index < weapons.size() else null

func _reapply_synergies() -> void:
	if weapons.is_empty():
		return
	var base := _weapon_base()
	_weapon = SynergyManager.apply_to_weapon(base)
	weapon_switched.emit(_weapon)

func _aim_dir() -> Vector2:
	if player:
		return player.aim_direction
	return (get_global_mouse_position() - global_position).normalized()

func _muzzle_pos() -> Vector2:
	return global_position + _aim_dir() * MUZZLE_OFFSET

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(1)
	elif event.is_action_pressed("reload"):
		_on_reload_pressed()

func _cycle_weapon(dir: int) -> void:
	_slowmo_wheel_t = SLOWMO_WHEEL_WINDOW
	if not _slowmo:
		_slowmo = true
		Engine.time_scale = SLOWMO_SCALE
	equip(current_index + dir)
	Sfx.play(self, 950.0, 0.05, 0.25)

func _end_slowmo() -> void:
	_slowmo = false
	Engine.time_scale = 1.0

func _process(delta: float) -> void:
	var ctrl := Input.is_action_pressed("weapon_menu")
	if ctrl and not _slowmo:
		_slowmo = true
		Engine.time_scale = SLOWMO_SCALE
	if _slowmo_wheel_t > 0.0:
		_slowmo_wheel_t -= delta / Engine.time_scale
		if _slowmo_wheel_t <= 0.0 and not ctrl:
			_end_slowmo()
	elif not ctrl and _slowmo:
		_end_slowmo()

	if _weapon == null or player == null:
		return
	if _reloading:
		_update_reload(delta)
		return
	if Engine.time_scale < 0.5:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	match _weapon.type:
		WeaponData.Type.PROJECTILE:
			if Input.is_action_pressed("shoot") and _cooldown <= 0.0:
				_shoot_projectile(1.0, false)
		WeaponData.Type.BEAM:
			_update_beam(delta)
		WeaponData.Type.CHARGE:
			_update_charge(delta)
		WeaponData.Type.BURST:
			if Input.is_action_just_pressed("shoot") and not _burst_running:
				_start_burst()

func _try_consume_ammo() -> bool:
	if mag <= 0:
		Sfx.play(self, 180.0, 0.05, 0.2)
		_start_reload()
		return false
	mag -= 1
	ammo_changed.emit(mag, reserve)
	return true

func _spawn_projectile(damage_mult: float, speed_mult: float, piercing: bool) -> void:
	var dir := _aim_dir().rotated(deg_to_rad(randf_range(-_weapon.spread_angle, _weapon.spread_angle)))
	var scene: PackedScene = _weapon.projectile_scene
	if scene == null:
		scene = load("res://scenes/Projectile.tscn")
	var proj: Projectile = scene.instantiate()
	proj.speed = _weapon.projectile_speed * speed_mult
	proj.damage = _weapon.damage * damage_mult * _reload_buff
	proj.gravity = _weapon.projectile_gravity
	proj.bounces = _weapon.bounces
	proj.lifetime = _weapon.lifetime
	proj.from_player = true
	proj.piercing = piercing
	proj.sets_fire = _weapon.sets_fire
	proj.infinite_ammo_source = _weapon.infinite_ammo
	proj.velocity = dir * proj.speed
	proj.modulate = _weapon.projectile_color
	player.get_parent().add_child(proj)
	proj.global_position = _muzzle_pos()

func _shoot_projectile(damage_mult: float, piercing: bool) -> void:
	if not _try_consume_ammo():
		return
	_cooldown = 1.0 / maxf(_weapon.fire_rate, 0.01)
	_spawn_projectile(damage_mult, 1.0, piercing)
	Sfx.play(self, 700.0 + randf() * 200.0, 0.06, 0.3)
	if _weapon.heavy:
		GameManager.hitstop()
		GameManager.shake(4.0, 0.12)

func _update_beam(delta: float) -> void:
	var firing := Input.is_action_pressed("shoot")
	_beam_line.visible = firing
	if not firing:
		return
	var from := _muzzle_pos()
	var to := from + _aim_dir() * _weapon.beam_range
	var query := PhysicsRayQueryParameters2D.create(from, to)
	query.exclude = [player.get_rid()]
	query.collision_mask = 1 | 4
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	var end_point := to
	if hit:
		end_point = hit.position
		var collider = hit.collider
		if collider and collider.is_in_group("enemies") and collider.has_method("take_damage"):
			_beam_tick_t += delta
			while _beam_tick_t >= _weapon.beam_tick_interval:
				_beam_tick_t -= _weapon.beam_tick_interval
				collider.take_damage(_weapon.damage * _weapon.beam_tick_interval * _reload_buff, _weapon.dps_cap_immune)
				if _weapon.sets_fire and collider.has_method("ignite"):
					collider.ignite()
				if _weapon.shoots_lightning:
					LiquidSystem.electrify(end_point)
				if not _try_consume_ammo():
					_beam_line.visible = false
					return
		elif collider and collider.is_in_group("secret_walls") and not _weapon.infinite_ammo:
			collider.take_damage(_weapon.damage * delta)
	_beam_line.width = _weapon.beam_width
	_beam_line.default_color = _weapon.beam_color
	_beam_line.points = PackedVector2Array([to_local(from), to_local(end_point)])

func _update_charge(delta: float) -> void:
	if Input.is_action_just_pressed("shoot"):
		_charging = true
		_charge_t = 0.0
	if _charging and Input.is_action_pressed("shoot"):
		_charge_t = minf(1.0, _charge_t + delta / maxf(_weapon.charge_time, 0.01))
		charge_changed.emit(_charge_t)
	if _charging and Input.is_action_just_released("shoot"):
		_charging = false
		if _charge_t >= 1.0:
			if _try_consume_ammo():
				_spawn_projectile(2.5, 1.4, true)
				GameManager.hitstop()
				GameManager.shake(5.0, 0.15)
				Sfx.play(self, 300.0, 0.2, 0.4)
		elif _charge_t > 0.1:
			_spawn_projectile(0.4, 0.9, false)
			Sfx.play(self, 500.0, 0.05, 0.2)
		_charge_t = 0.0
		charge_changed.emit(0.0)

func _start_burst() -> void:
	_burst_running = true
	for i in _weapon.burst_count:
		if mag <= 0:
			_start_reload()
			break
		_shoot_projectile(1.0, false)
		await get_tree().create_timer(_weapon.burst_delay).timeout
	_burst_running = false

func _start_reload() -> void:
	if _reloading or _weapon == null or mag == _weapon.magazine_size or _weapon.infinite_ammo:
		return
	_reloading = true
	_reload_t = 0.0
	_reload_buff = 1.0
	reload_started.emit(_weapon.reload_time)

func _update_reload(delta: float) -> void:
	if not _reloading:
		return
	_reload_t += delta
	if _reload_t >= _weapon.reload_time:
		_finish_reload(false)

func _on_reload_pressed() -> void:
	if _reloading and _weapon.active_reload:
		var p := _reload_t / _weapon.reload_time
		if p >= _weapon.active_reload_zone_start and p <= _weapon.active_reload_zone_end:
			_finish_reload(true)
		else:
			Sfx.play(self, 200.0, 0.05, 0.2)

func _finish_reload(buffed: bool) -> void:
	_reloading = false
	if _weapon.infinite_ammo:
		mag = _weapon.magazine_size
	else:
		var taken := mini(_weapon.magazine_size - mag, reserve)
		mag += taken
		reserve -= taken
	_reload_buff = _weapon.active_reload_buff if buffed else 1.0
	ammo_changed.emit(mag, reserve)
	reload_finished.emit(buffed)
	Sfx.play(self, 1100.0 if buffed else 800.0, 0.1)

func is_reloading() -> bool:
	return _reloading

func reload_progress() -> float:
	if _weapon == null or not _reloading:
		return 0.0
	return clampf(_reload_t / _weapon.reload_time, 0.0, 1.0)

func active_reload_zone() -> Vector2:
	if _weapon == null:
		return Vector2.ZERO
	return Vector2(_weapon.active_reload_zone_start, _weapon.active_reload_zone_end)

func has_active_reload_zone() -> bool:
	return _weapon != null and _weapon.active_reload

func get_charge() -> float:
	return _charge_t
