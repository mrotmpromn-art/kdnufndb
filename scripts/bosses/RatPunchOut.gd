class_name RatPunchOut
extends Node2D

## Punch-Out!! style minigame (phase 3 of the Resourceful Rat): back view of
## the player against the boss on a ring, 0.4 s yellow telegraph before each
## strike, dodges left/right/back, block and super stars earned by counters.

signal finished(player_won: bool)

enum State { INTRO, THINK, WINDUP, STRIKE, VULNERABLE, WIN, LOSE }

enum Attack { LEFT, RIGHT, OVERHEAD }

enum PlayerAction { NONE, DODGE_LEFT, DODGE_RIGHT, BLOCK }

const WINDUP_TIME := 0.4
const STRIKE_TIME := 0.12
const VULNERABLE_TIME := 0.7
const BOSS_MAX_HP := 200.0

var state: int = State.INTRO
var boss_hp := BOSS_MAX_HP
var player_hp := 3
var stars := 0
var current_attack: int = Attack.LEFT
var _state_t := 1.0
var _player_action: int = PlayerAction.NONE
var _action_registered := false
var _boss_offset := Vector2.ZERO
var _dodge_offset := Vector2.ZERO
var _flash := 0.0

func _ready() -> void:
	_state_t = 1.2

func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.0)
	match state:
		State.INTRO:
			_state_t -= delta
			if _state_t <= 0.0:
				_enter(State.THINK, randf_range(0.5, 1.0))
		State.THINK:
			_state_t -= delta
			if _state_t <= 0.0:
				current_attack = [Attack.LEFT, Attack.RIGHT, Attack.OVERHEAD][randi() % 3]
				_player_action = PlayerAction.NONE
				_action_registered = false
				_flash = 1.0
				_enter(State.WINDUP, WINDUP_TIME)
				Sfx.play(self, 800.0, 0.15, 0.35)
		State.WINDUP:
			_state_t -= delta
			_read_dodge_input()
			if _state_t <= 0.0:
				_resolve_strike()
		State.STRIKE:
			_state_t -= delta
			_boss_offset = _boss_offset.move_toward(Vector2.ZERO, 900.0 * delta)
			if _state_t <= 0.0:
				if _player_action == PlayerAction.NONE:
					player_hp -= 1
					_flash = 1.0
					GameManager.shake(8.0, 0.2)
					if player_hp <= 0:
						_enter(State.LOSE, 2.0)
						return
				_enter(State.THINK, randf_range(0.6, 1.2))
		State.VULNERABLE:
			_state_t -= delta
			if Input.is_action_just_pressed("shoot") and not _action_registered:
				_action_registered = true
				_counter_hit(15.0)
			if _state_t <= 0.0:
				_enter(State.THINK, randf_range(0.5, 1.0))
		State.WIN, State.LOSE:
			_state_t -= delta
			if _state_t <= 0.0:
				finished.emit(state == State.WIN)
				queue_free()
	queue_redraw()

func _enter(new_state: int, duration: float) -> void:
	state = new_state
	_state_t = duration
	if new_state == State.WINDUP:
		_boss_offset = Vector2(0, -20)

func _read_dodge_input() -> void:
	if _action_registered:
		return
	if Input.is_action_just_pressed("move_left"):
		_player_action = PlayerAction.DODGE_LEFT
		_action_registered = true
	elif Input.is_action_just_pressed("move_right"):
		_player_action = PlayerAction.DODGE_RIGHT
		_action_registered = true
	elif Input.is_action_just_pressed("move_down"):
		_player_action = PlayerAction.BLOCK
		_action_registered = true

func _resolve_strike() -> void:
	var dodged := false
	match current_attack:
		Attack.LEFT:
			dodged = _player_action == PlayerAction.DODGE_LEFT
		Attack.RIGHT:
			dodged = _player_action == PlayerAction.DODGE_RIGHT
		Attack.OVERHEAD:
			dodged = _player_action == PlayerAction.BLOCK
	if dodged:
		_dodge_offset = Vector2(-60 if current_attack == Attack.LEFT else 60, 10)
		_enter(State.VULNERABLE, VULNERABLE_TIME)
		Sfx.play(self, 1200.0, 0.1, 0.3)
	else:
		_boss_offset = Vector2(0, 60)
		_enter(State.STRIKE, STRIKE_TIME)

func _counter_hit(amount: float) -> void:
	boss_hp -= amount
	stars = mini(stars + 1, 3)
	_flash = 1.0
	GameManager.hitstop()
	Sfx.play(self, 600.0, 0.12, 0.4)
	if boss_hp <= 0.0:
		_enter(State.WIN, 2.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and stars >= 3 and state == State.THINK:
		stars = 0
		_counter_hit(40.0)
		_flash = 1.0

func _draw() -> void:
	draw_rect(Rect2(-320, -180, 640, 360), Color(0.08, 0.08, 0.12))
	draw_rect(Rect2(-240, -40, 480, 220), Color(0.16, 0.12, 0.1))
	draw_rect(Rect2(-240, -40, 480, 220), Color(0.25, 0.2, 0.15), false, 4.0)

	var boss_col := Color(0.7, 0.3, 0.3)
	if state == State.WINDUP:
		boss_col = Color(1.0, 0.85, 0.2, 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.04))
	elif state == State.VULNERABLE:
		boss_col = Color(0.95, 0.95, 0.95)
	var boss_pos := Vector2(0, -90) + _boss_offset
	draw_circle(boss_pos, 46.0, boss_col)
	draw_circle(boss_pos + Vector2(-14, -8), 6.0, Color(0.1, 0.1, 0.1))
	draw_circle(boss_pos + Vector2(14, -8), 6.0, Color(0.1, 0.1, 0.1))
	var glove := Vector2.ZERO
	match current_attack:
		Attack.LEFT:
			glove = Vector2(-30, 10)
		Attack.RIGHT:
			glove = Vector2(30, 10)
		Attack.OVERHEAD:
			glove = Vector2(0, -30)
	if state in [State.WINDUP, State.STRIKE]:
		draw_circle(boss_pos + glove, 14.0, Color(0.8, 0.2, 0.2))

	var player_pos := Vector2(0, 90) + _dodge_offset
	_dodge_offset = _dodge_offset.move_toward(Vector2.ZERO, 2.0)
	draw_circle(player_pos + Vector2(-18, 0), 16.0, Color(0.85, 0.75, 0.6))
	draw_circle(player_pos + Vector2(18, 0), 16.0, Color(0.85, 0.75, 0.6))

	for i in player_hp:
		draw_circle(Vector2(-280 + i * 24, -160), 8.0, Color(0.9, 0.3, 0.35))
	for i in stars:
		_draw_star(Vector2(280 - i * 26, -160))

	draw_rect(Rect2(-100, -170, 200, 10), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-100, -170, 200.0 * maxf(boss_hp, 0.0) / BOSS_MAX_HP, 10), Color(0.85, 0.3, 0.3))

func _draw_star(pos: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var r := 10.0 if i % 2 == 0 else 4.0
		pts.append(pos + Vector2.from_angle(-PI / 2.0 + i * TAU / 10.0) * r)
	draw_colored_polygon(pts, Color(1.0, 0.9, 0.3))
