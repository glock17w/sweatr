extends CharacterBody3D

signal stamina_changed(value: float)

const WALK_SPEED := 3.0
const RUN_SPEED := 6.0
const CROUCH_SPEED := 1.5
const ACCELERATION := 6.0
const DECELERATION := 10.0
const JUMP_VELOCITY := 4.2
const GRAVITY := 14.0

const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 18.0
const STAMINA_REGEN := 10.0
const STAMINA_REGEN_DELAY := 1.0
const STAMINA_RUN_MIN := 20.0  # порог для разрешения бега после истощения

const BODY_TURN_SPEED := 10.0  # скорость доворота тела к направлению движения

const CAMERA_PIVOT_HEIGHT_STAND := 1.5
const CAMERA_PIVOT_HEIGHT_CROUCH := 0.8
const CAMERA_LERP_SPEED := 8.0
const COYOTE_TIME := 0.15
const INTERACT_RANGE := 3.0
const INTERACT_RAY_LENGTH := 50.0
const INTERACT_SPHERE_RADIUS := 0.3  # Радиус "толстого луча"

@export var camera_pivot_path: NodePath = "/root/Main/CameraPivot"
@export var hud_path: NodePath = "/root/Main/HUD"

@onready var camera_pivot: Node3D = get_node(camera_pivot_path)
@onready var stand_shape: CollisionShape3D = $StandShape
@onready var crouch_shape: CollisionShape3D = $CrouchShape
@onready var inventory: Node = $PlayerInventory
@onready var hud: CanvasLayer = get_node(hud_path)

var stamina: float = STAMINA_MAX
var _stamina_regen_timer: float = 0.0
var _is_crouching: bool = false
var _coyote_timer: float = 0.0
var _was_on_floor: bool = false
var _stamina_exhausted: bool = false  # заблокирован бег до восстановления порога
var _input_dir: Vector2 = Vector2.ZERO  # WASD последнего кадра, для проверки спринта


func _physics_process(delta: float) -> void:
	_update_coyote(delta)
	_apply_gravity(delta)
	_handle_crouch()
	_handle_jump()
	_handle_movement(delta)
	_handle_interact()
	_update_stamina(delta)
	_update_camera_height(delta)
	move_and_slide()


func _update_coyote(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = COYOTE_TIME
		_was_on_floor = true
	else:
		_coyote_timer -= delta


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta


func _handle_crouch() -> void:
	var want_crouch := Input.is_action_pressed("crouch")
	if want_crouch == _is_crouching:
		return

	if want_crouch:
		_set_crouch(true)
	else:
		# Встаём только если потолка нет
		if _can_stand_up():
			_set_crouch(false)


func _set_crouch(crouching: bool) -> void:
	_is_crouching = crouching
	stand_shape.disabled = crouching
	crouch_shape.disabled = not crouching


func _can_stand_up() -> bool:
	# Шут-тест вверх на высоту стоячей капсулы
	var space := get_world_3d().direct_space_state
	var params := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.6,
		global_position + Vector3.UP * 1.9
	)
	params.exclude = [self]
	var result := space.intersect_ray(params)
	return result.is_empty()


func _handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and _coyote_timer > 0.0 and not _is_crouching:
		velocity.y = JUMP_VELOCITY
		_coyote_timer = 0.0


func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_input_dir = input_dir
	var moving: bool = input_dir.length() > 0.01

	# Вектор движения в мировых координатах, относительно угла камеры
	var cam_yaw: float = camera_pivot.yaw
	var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right   := Vector3( cos(cam_yaw), 0.0, -sin(cam_yaw))
	var direction := Vector3.ZERO
	if moving:
		direction = (forward * -input_dir.y + right * input_dir.x).normalized()

	# Плавный поворот тела лицом к направлению движения
	if direction.length() > 0.01:
		var target_angle := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_angle, BODY_TURN_SPEED * delta)

	# Определяем целевую скорость
	var target_speed: float
	if _is_crouching:
		target_speed = CROUCH_SPEED
	elif _try_run(moving):
		target_speed = RUN_SPEED
	else:
		target_speed = WALK_SPEED

	# Плавный разгон/торможение
	var accel := ACCELERATION if moving else DECELERATION
	var target_xz := direction * target_speed
	velocity.x = move_toward(velocity.x, target_xz.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_xz.z, accel * delta)


func _try_run(moving: bool) -> bool:
	if not moving or not is_on_floor() or _is_crouching:
		return false
	if not Input.is_action_pressed("run"):
		return false
	# Спринт только при W-компоненте (вперёд относительно камеры)
	if _input_dir.y >= -0.1:
		return false
	if _stamina_exhausted:
		return false
	if stamina <= 0.0:
		return false
	return true


func _update_stamina(delta: float) -> void:
	var is_running := _try_run(velocity.length() > 0.1)

	if is_running:
		stamina = max(0.0, stamina - STAMINA_DRAIN * delta)
		_stamina_regen_timer = STAMINA_REGEN_DELAY
		if stamina == 0.0:
			_stamina_exhausted = true
	else:
		if _stamina_regen_timer > 0.0:
			_stamina_regen_timer -= delta
		else:
			stamina = min(STAMINA_MAX, stamina + STAMINA_REGEN * delta)

	# Снимаем блок истощения когда восстановились до порога
	if _stamina_exhausted and stamina >= STAMINA_RUN_MIN:
		_stamina_exhausted = false

	stamina_changed.emit(stamina)


func _update_camera_height(delta: float) -> void:
	var target_y := CAMERA_PIVOT_HEIGHT_CROUCH if _is_crouching else CAMERA_PIVOT_HEIGHT_STAND
	camera_pivot.camera_height = lerp(camera_pivot.camera_height, target_y, CAMERA_LERP_SPEED * delta)


func _handle_interact() -> void:
	# Получаем камеру
	var camera := camera_pivot.get_node("SpringArm3D/Camera3D") as Camera3D
	if not camera:
		hud.show_interact_hint(false)
		return
	
	# Создаём луч из камеры вперед с небольшим радиусом
	var space_state := get_world_3d().direct_space_state
	var from := camera.global_position
	var forward := -camera.global_transform.basis.z
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	
	# Пробуем несколько лучей в радиусе для "толстого" raycast
	var offsets := [
		Vector3.ZERO,                    # Центр
		right * INTERACT_SPHERE_RADIUS,  # Вправо
		-right * INTERACT_SPHERE_RADIUS, # Влево
		up * INTERACT_SPHERE_RADIUS,     # Вверх
		-up * INTERACT_SPHERE_RADIUS     # Вниз
	]
	
	var closest_result := {}
	var closest_distance := INF
	
	for offset in offsets:
		var ray_from: Vector3 = from + offset
		var ray_to: Vector3 = ray_from + forward * INTERACT_RAY_LENGTH
		
		var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		query.collision_mask = 2  # Только слой Interactable
		query.exclude = [self]
		
		var result := space_state.intersect_ray(query)
		if not result.is_empty():
			var hit_position: Vector3 = result.position
			var distance: float = global_position.distance_to(hit_position)
			if distance < closest_distance and distance <= INTERACT_RANGE:
				closest_distance = distance
				closest_result = result
	
	# Если ничего не нашли — скрываем hint
	if closest_result.is_empty():
		hud.show_interact_hint(false)
		return
	
	var collider: Object = closest_result.collider
	if not collider.has_method("pickup"):
		hud.show_interact_hint(false)
		return
	
	# Предмет виден и в пределах дистанции — показываем hint
	hud.show_interact_hint(true)
	
	# Если нажата E — подбираем
	if Input.is_action_just_pressed("interact"):
		collider.pickup(inventory)
