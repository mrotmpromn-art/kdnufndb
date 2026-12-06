class_name Player
extends CharacterBody2D

## Game-feel player controller: vector movement with hard accel/friction,
## two-phase dodge roll (i-frames, input buffer, fire extinguish, contact damage),
## pit coyote time with respawn, petrification, parry.

signal rolled
signal roll_landed
signal jumped_over_table(table: Node)
signal fire_scale_changed(value: float)
signal health_changed(current: float, max_current: float)
signal petrify_state_changed(is_petrified: bool)
signal died

const ACCELERATION := 2200.0
const FRICTION := 2600.0
const BASE_SPEED := 125.0

const ROLL_DURATION := 0.70
const ROLL_FLIGHT_TIME := 0.35
const ROLL_START_MULT := 1.45
const ROLL_LAND_MULT := 0.65
const ROLL_BUFFER_WINDOW := 0.12
const ROLL_FIRE_EXTINGUISH := 0.45
const ROLL_LANDING_DAMAGE := 15.0

const PIT_COYOTE_TIME := 0.15
const PIT_DAMAGE := 0.5
const PIT_RESPAWN_INVULN := 1.5

const FIRE_TICK_INTERVAL := 1.0
const FIRE_TICK_DAMAGE := 0.5
const FIRE_DECAY := 0.03

enum State { MOVE, ROLL, FALL, PETRIFIED }

var state: int = State.MOVE
var inventory: Array[String] = []

var health := 6.0
var max_health := 6.0
var armor := 0
var blanks := 3
var keys := 0
var casings := 0

var aim_direction := Vector2.RIGHT
var contact_damage := ROLL_LANDING_DAMAGE
var roll_artifact_parry := false

var _roll_t := 0.0
var _roll_dir := Vector2.RIGHT
var _roll_buffer := 0.0
var _flight_ended := false
var _jumped_tables: Array = []
var _invuln_t := 0.0
var _fire_scale := 0.0
var _fire_tick := 0.0
var _coyote_t := 0.0
var _on_pit := false
var _last_safe := Vector2.ZERO
var _petrify_t := 0.0

@onready var camera: Camera2D = $Camera2D
@onready var pit_detector: Area2D = $PitDetector
@onready var roll_hitbox: Area2D = $RollHitbox
@onready var parry_area: Area2D = $ParryArea
@onready var weapon_system: WeaponSystem = $WeaponSystem
@onready var sprite: Node2D = $Sprite

func _ready() -> void:
	add_to_group("player")
	_last_safe = global_position
	roll_hitbox.monitoring = false
	parry_area.monitoring = false
	GameManager.camera = camera

func _physics_process(delta: float) -> void:
	aim_direction = (get_global_mouse_position() - global_position).normalized()
	_update_invulnerability(delta)
	_update_fire(delta)
	match state:
		State.MOVE:
			_state_move(delta)
		State.ROLL:
			_state_roll(delta)
		State.PETRIFIED:
			_state_petrified(delta)
		State.FALL:
			pass

func _state_move(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec != Vector2.ZERO:
		velocity = velocity.move_toward(input_vec * BASE_SPEED, ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	move_and_slide()
	_update_pit_state(delta)
	if Input.is_action_just_pressed("roll"):
		_start_roll(input_vec)
	if Input.is_action_just_pressed("blank") and blanks > 0:
		blanks -= 1
		GameManager.trigger_blank(global_position)

func _update_pit_state(delta: float) -> void:
	_on_pit = pit_detector.get_overlapping_areas().size() > 0
	if _on_pit:
		_coyote_t += delta
		if _coyote_t >= PIT_COYOTE_TIME:
			_fall_into_pit()
	else:
		_coyote_t = 0.0
		_last_safe = global_position

func _start_roll(input_vec: Vector2) -> void:
	var dir := input_vec if input_vec != Vector2.ZERO else aim_direction
	state = State.ROLL
	_roll_t = 0.0
	_roll_dir = dir.normalized()
	_roll_buffer = 0.0
	_flight_ended = false
	_jumped_tables.clear()
	roll_hitbox.monitoring = true
	if _fire_scale > 0.0:
		_fire_scale = maxf(0.0, _fire_scale - ROLL_FIRE_EXTINGUISH)
		fire_scale_changed.emit(_fire_scale)
	rolled.emit()

func _state_roll(delta: float) -> void:
	_roll_t += delta
	if _roll_t <= ROLL_FLIGHT_TIME:
		set_collision_layer_value(2, false)
		var t := _roll_t / ROLL_FLIGHT_TIME
		var ease_out := 1.0 - pow(1.0 - t, 3.0)
		var speed := lerpf(BASE_SPEED * ROLL_START_MULT, BASE_SPEED * ROLL_LAND_MULT, ease_out)
		velocity = _roll_dir * speed
		_check_table_jump()
		_check_roll_parry()
		if Input.is_action_just_pressed("roll") and ROLL_DURATION - _roll_t <= ROLL_BUFFER_WINDOW:
			_roll_buffer = ROLL_BUFFER_WINDOW
	else:
		if not _flight_ended:
			_on_flight_end()
		set_collision_layer_value(2, true)
		velocity = _roll_dir * BASE_SPEED * ROLL_LAND_MULT
		if Input.is_action_just_pressed("roll"):
			_roll_buffer = ROLL_BUFFER_WINDOW
		else:
			_roll_buffer = maxf(0.0, _roll_buffer - delta)
	move_and_slide()
	if _roll_t >= ROLL_DURATION:
		_end_roll()

func _on_flight_end() -> void:
	_flight_ended = true
	set_collision_layer_value(2, true)
	roll_landed.emit()
	for body in roll_hitbox.get_overlapping_bodies():
		if body != self and body.is_in_group("enemies") and body.has_method("take_damage"):
			body.take_damage(contact_damage, false)
			GameManager.hitstop()
			GameManager.shake(5.0, 0.15)

func _end_roll() -> void:
	state = State.MOVE
	roll_hitbox.monitoring = false
	set_collision_layer_value(2, true)
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _roll_buffer > 0.0:
		_start_roll(input_vec)

func _check_table_jump() -> void:
	for body in roll_hitbox.get_overlapping_bodies():
		if body.is_in_group("tables") and not _jumped_tables.has(body):
			_jumped_tables.append(body)
			jumped_over_table.emit(body)
			if body.has_method("notify_player_rolled_over"):
				body.notify_player_rolled_over()

func _check_roll_parry() -> void:
	if not roll_artifact_parry:
		return
	for area in roll_hitbox.get_overlapping_areas():
		var proj := area.get_parent()
		if proj is Projectile and proj.reflectable and not proj.from_player:
			proj.reflect(_nearest_boss_or_enemy())

func _nearest_boss_or_enemy() -> Node2D:
	var boss := get_tree().get_first_node_in_group("bosses")
	if boss:
		return boss
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var d := global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func parry() -> void:
	parry_area.monitoring = true
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		parry_area.monitoring = false)
	for area in parry_area.get_overlapping_areas():
		var proj := area.get_parent()
		if proj is Projectile and proj.reflectable and not proj.from_player:
			proj.reflect(_nearest_boss_or_enemy())
			GameManager.hitstop()
			Sfx.play(self, 1400.0, 0.1)

func _update_invulnerability(delta: float) -> void:
	if _invuln_t > 0.0:
		_invuln_t -= delta
		sprite.modulate.a = 0.35 + 0.65 * absf(sin(_invuln_t * 20.0))
		if _invuln_t <= 0.0:
			sprite.modulate.a = 1.0

func _update_fire(delta: float) -> void:
	if _fire_scale <= 0.0:
		return
	_fire_tick += delta
	if _fire_tick >= FIRE_TICK_INTERVAL:
		_fire_tick = 0.0
		take_damage(FIRE_TICK_DAMAGE)
	_fire_scale = maxf(0.0, _fire_scale - delta * FIRE_DECAY)
	fire_scale_changed.emit(_fire_scale)

func ignite_fire(strength := 1.0) -> void:
	_fire_scale = clampf(_fire_scale + strength, 0.0, 1.0)
	fire_scale_changed.emit(_fire_scale)

func take_damage(amount: float, bypass_invuln := false) -> void:
	if state == State.ROLL and _roll_t <= ROLL_FLIGHT_TIME and not bypass_invuln:
		return
	if _invuln_t > 0.0 and not bypass_invuln:
		return
	if armor > 0:
		armor -= 1
		GameManager.register_player_hit(1.0)
		health_changed.emit(health, max_health)
		_invuln_t = maxf(_invuln_t, 0.5)
		Sfx.play(self, 300.0, 0.1)
		return
	health = maxf(0.0, health - amount * 2.0)
	health_changed.emit(health, max_health)
	GameManager.register_player_hit(amount)
	_invuln_t = maxf(_invuln_t, 1.0)
	GameManager.shake(7.0, 0.25)
	Sfx.play(self, 220.0, 0.12)
	if health <= 0.0:
		died.emit()

func heal(amount: float) -> void:
	health = minf(max_health, health + amount * 2.0)
	health_changed.emit(health, max_health)

func add_heart_container() -> void:
	max_health += 2.0
	health = max_health
	health_changed.emit(health, max_health)

func _fall_into_pit() -> void:
	state = State.FALL
	velocity = Vector2.ZERO
	_coyote_t = 0.0
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(0.1, 0.1), 0.3)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.3)
	await tw.finished
	take_damage(PIT_DAMAGE, true)
	global_position = _last_safe
	velocity = Vector2.ZERO
	sprite.scale = Vector2.ONE
	sprite.modulate.a = 1.0
	state = State.MOVE
	_invuln_t = PIT_RESPAWN_INVULN

func petrify(duration: float) -> void:
	if state == State.ROLL and _roll_t <= ROLL_FLIGHT_TIME:
		return
	if state == State.PETRIFIED:
		_petrify_t = maxf(_petrify_t, duration)
		return
	state = State.PETRIFIED
	_petrify_t = duration
	petrify_state_changed.emit(true)

func _state_petrified(delta: float) -> void:
	velocity = Vector2.ZERO
	var mashing := Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO
	_petrify_t -= delta * (2.5 if mashing else 1.0)
	sprite.modulate = Color(0.62, 0.68, 0.75)
	if _petrify_t <= 0.0:
		sprite.modulate = Color.WHITE
		state = State.MOVE
		petrify_state_changed.emit(false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("parry"):
		parry()
