extends Node3D


const MOUSE_SENSITIVITY := 0.003
const PITCH_MIN := deg_to_rad(-45.0)
const PITCH_MAX := deg_to_rad(60.0)

@onready var spring_arm: SpringArm3D = $SpringArm3D

@export var player_path: NodePath = "/root/Main/Player"
@export var camera_height: float = 1.5

var yaw: float = 0.0
var _pitch: float = 0.0
var _player: CharacterBody3D = null


func _ready() -> void:
	# Находим игрока
	_player = get_node(player_path) as CharacterBody3D
	if not _player:
		push_error("CameraPivot: Player not found at path: %s" % player_path)
	
	# Начинаем со спины игрока (180 градусов)
	yaw = PI
	rotation.y = yaw


func _process(delta: float) -> void:
	if _player:
		# Следуем за позицией игрока, добавляя высоту камеры
		global_position = _player.global_position + Vector3(0, camera_height, 0)


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED):
		return

	yaw -= event.relative.x * MOUSE_SENSITIVITY
	_pitch = clamp(_pitch - event.relative.y * MOUSE_SENSITIVITY, PITCH_MIN, PITCH_MAX)

	rotation.y = yaw
	spring_arm.rotation.x = _pitch
