class_name CameraController
extends Camera2D

## Dynamic camera: leads toward the mouse (18% of the player->cursor vector,
## capped at 80 px) plus decaying sinusoidal shake.

const AIM_FOLLOW := 0.18
const MAX_AIM_OFFSET := 80.0

var _shake_strength := 0.0
var _shake_t := 0.0
var _shake_duration := 0.0

func _ready() -> void:
	top_level = true
	make_current()

func _process(delta: float) -> void:
	var player := get_parent() as Node2D
	if player == null:
		return
	var mouse := get_global_mouse_position()
	var lead := (mouse - player.global_position) * AIM_FOLLOW
	lead = lead.limit_length(MAX_AIM_OFFSET)
	global_position = player.global_position + lead
	if _shake_duration > 0.0:
		_shake_t += delta
		var k := 1.0 - _shake_t / _shake_duration
		if k <= 0.0:
			_shake_duration = 0.0
			offset = Vector2.ZERO
		else:
			offset = Vector2(sin(_shake_t * 60.0), cos(_shake_t * 47.0)) * _shake_strength * k
	else:
		offset = Vector2.ZERO

func shake(strength := 6.0, duration := 0.2) -> void:
	_shake_strength = strength
	_shake_duration = duration
	_shake_t = 0.0
