extends CharacterBody3D

const MAX_SPEED := 25.0
const BOOST_SPEED := 39.0
const ACCELERATION := 31.0
const TURN_RATE := 2.35
const GRAVITY := 24.0
const HIT_MARGIN := 0.25 # hit just before the bodies touch
const BALL_RADIUS := 1.15
const FENNEC_SCENE: PackedScene = preload("res://fennec.glb")

@export var bot_controlled := false
@export var paint := Color(0.08, 0.72, 1.0)

var ball: RigidBody3D
var boost := 100.0
var steering := 0.0
var throttle := 0.0
var boosting := false
var jump_requested := false
var spawn_position := Vector3.ZERO
var spawn_yaw := 0.0
var kickoff_locked := false
var jumps_used := 0
var bot_jump_cooldown := 0.0
var ball_hit_cooldown := 0.0
var visual_root: Node3D
signal ball_hit(speed: float)
signal ball_hit_requested(speed: float, change: Vector3, impact: Vector3, weight: float)
var send_hits_over_network := false
var skill_speed := 1.0
var skill_lead := 0.3
var drifting := false
var car_model: Node3D


func _ready() -> void:
	_build_car()
	spawn_position = global_position
	spawn_yaw = rotation.y


func _physics_process(delta: float) -> void:
	if global_position.y < -2.0:
		reset_car()
		global_position.y = 0.1
		force_update_transform()
		apply_floor_snap()
	bot_jump_cooldown = maxf(0.0, bot_jump_cooldown - delta)
	ball_hit_cooldown = maxf(0.0, ball_hit_cooldown - delta)
	if not bot_controlled:
		jump_requested = Input.is_action_just_pressed("jump")
	if is_on_floor():
		jumps_used = 0
	if bot_controlled:
		_update_bot()
	else:
		_update_player_input()
	if kickoff_locked:
		throttle = 0.0
		steering = 0.0
		boosting = false
		jump_requested = false

	var forward := -global_transform.basis.z
	var forward_speed := Vector2(velocity.x, velocity.z).dot(Vector2(forward.x, forward.z))
	var speed_limit := BOOST_SPEED if boosting and boost > 0.0 else MAX_SPEED
	speed_limit *= skill_speed
	var target_speed := throttle * speed_limit
	var acceleration := ACCELERATION if absf(target_speed) > absf(forward_speed) else ACCELERATION * 1.8
	if absf(throttle) < 0.01:
		acceleration = 8.0
	var grounded := is_on_floor()
	var turn_direction := 1.0 if forward_speed >= 0.0 else -1.0
	var turn_strength := clampf(absf(forward_speed) / 5.0, 0.25, 1.0)
	rotation.y -= steering * TURN_RATE * turn_direction * delta * turn_strength * (1.7 if drifting else 1.0) * (1.0 if grounded else 0.45)
	forward = -global_transform.basis.z
	if grounded:
		forward_speed = move_toward(forward_speed, target_speed, acceleration * delta)
		var grip := 1.0 - exp(-(2.5 if drifting else 30.0) * delta)
		velocity.x = lerpf(velocity.x, forward.x * forward_speed, grip)
		velocity.z = lerpf(velocity.z, forward.z * forward_speed, grip)
	else:
		var air_velocity := Vector3(velocity.x, 0.0, velocity.z)
		air_velocity = air_velocity.move_toward(forward * target_speed, ACCELERATION * 0.28 * delta)
		velocity.x = air_velocity.x
		velocity.z = air_velocity.z

	if not grounded:
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	if jump_requested and jumps_used < 2:
		jumps_used += 1
		if jumps_used == 1:
			velocity.y = 9.5
		else:
			var dodge_direction := forward * maxf(throttle, 0.35)
			dodge_direction += global_transform.basis.x * steering
			dodge_direction = dodge_direction.normalized()
			velocity.x = dodge_direction.x * 22.0
			velocity.z = dodge_direction.z * 22.0
			velocity.y = 5.5
			rotation.y -= steering * 0.45
	if boosting and boost > 0.0:
		boost = maxf(0.0, boost - 34.0 * delta)

	move_and_slide()
	_hit_ball()
	var flame := visual_root.get_node_or_null("BoostFlame") as MeshInstance3D
	if flame:
		flame.visible = boosting and boost > 0.0 and not kickoff_locked
	if visual_root:
		var pitch_target := 0.12 if not is_on_floor() and velocity.y > 1.0 else (-0.12 if not is_on_floor() and velocity.y < -1.0 else 0.0)
		visual_root.rotation.x = move_toward(visual_root.rotation.x, pitch_target, delta * 1.8)
		visual_root.rotation.z = move_toward(visual_root.rotation.z, steering * 0.12 if not is_on_floor() else 0.0, delta * 2.5)
	jump_requested = false


# The car never collides with the ball: it only senses it, so nothing can slow it down.
# The ball still collides with the car (see ball.gd) and is the only one that reacts.
func _hit_ball() -> void:
	if ball == null or kickoff_locked or (ball.freeze and not send_hits_over_network):
		return
	# Closest point of the car's hitbox to the ball centre.
	var local := to_local(ball.global_position)
	var closest := Vector3(clampf(local.x, -0.975, 0.975), clampf(local.y, 0.0, 1.05), clampf(local.z, -1.475, 1.475))
	if local.distance_to(closest) > BALL_RADIUS + HIT_MARGIN:
		return
	# Own hit rule: direction mixes "car centre to ball centre" with the car's nose.
	var centre := global_position + Vector3.UP * 0.525
	var to_ball := (ball.global_position - centre).normalized()
	var closing := (velocity - ball.linear_velocity).dot(to_ball)
	if ball_hit_cooldown > 0.0 or closing <= 0.5:
		return
	var forward := -global_transform.basis.z
	var car_speed := Vector2(velocity.x, velocity.z).length()
	var direction := (to_ball * 0.65 + forward * 0.35).normalized()
	# Never drive the ball into a wall or the floor it is resting against.
	var pinch: Vector3 = ball.pinch_surface_normal()
	if pinch != Vector3.ZERO and direction.dot(pinch) < 0.0:
		direction = (direction.slide(pinch) + pinch * 0.2).normalized()
	var strength := 5.0 + car_speed * 0.95
	var change := direction * maxf(0.0, strength - ball.linear_velocity.dot(direction))
	if to_ball.y > -0.3:
		change.y += 2.0 + car_speed * 0.12 # lift, so a fast hit feels like a shot
	# Squeezed against a wall: pop the ball up so the car can pass underneath.
	if pinch != Vector3.ZERO and pinch.y == 0.0 and velocity.dot(pinch) < -1.0:
		change.y = maxf(change.y, 6.0 + car_speed * 0.25 - ball.linear_velocity.y)
	var hit_weight := 1.0 + maxf(to_ball.y, 0.0) * 0.25
	if jumps_used >= 2:
		hit_weight *= 1.12
	if send_hits_over_network:
		ball.call("queue_hit", change, self, to_ball, hit_weight)
		ball_hit_requested.emit(car_speed, change, to_ball, hit_weight)
	else:
		ball.call("queue_hit", change, self, to_ball, hit_weight)
	ball_hit_cooldown = 0.08
	ball_hit.emit(car_speed)


func reset_car() -> void:
	global_position = spawn_position
	rotation.y = spawn_yaw
	velocity = Vector3.ZERO
	boost = 100.0
	jumps_used = 0


func set_paint(color: Color) -> void:
	paint = color
	if car_model:
		_apply_model_paint(color)


func _update_player_input() -> void:
	throttle = Input.get_axis("drive_reverse", "drive_forward")
	steering = Input.get_axis("steer_left", "steer_right")
	boosting = Input.is_action_pressed("boost") and throttle > 0.0
	drifting = Input.is_action_pressed("powerslide")


func _update_bot() -> void:
	if ball == null:
		return
	var attack_goal := Vector3(0.0, 0.0, 30.0)
	var future := ball.global_position + ball.linear_velocity * skill_lead
	future.x = clampf(future.x, -16.0, 16.0)
	future.z = clampf(future.z, -28.0, 28.0)
	var goal_direction := (attack_goal - future).normalized()
	var target := future - goal_direction * 3.0
	# On the wrong side of the ball: circle around instead of own-goaling.
	if global_position.z > future.z + 1.0:
		var side := 1.0 if global_position.x >= future.x else -1.0
		target = future + Vector3(side * 5.0, 0.0, -6.0)
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 1.2:
		to_target = ball.global_position - global_position
	var desired_yaw := atan2(-to_target.x, -to_target.z)
	var angle_error := wrapf(desired_yaw - rotation.y, -PI, PI)
	steering = clampf(-angle_error * 1.7, -1.0, 1.0)
	throttle = 1.0 if absf(angle_error) < 2.25 else 0.35
	boosting = absf(angle_error) < 0.45 and boost > 15.0 and global_position.distance_to(ball.global_position) > 7.0
	if ball.global_position.y > 1.7 and global_position.distance_to(ball.global_position) < 5.0 and jumps_used < 2 and bot_jump_cooldown <= 0.0:
		jump_requested = true
		bot_jump_cooldown = 0.65


func _build_car() -> void:
	collision_layer = 4
	collision_mask = 1 | 4 # cars collide with the world and each other, but not the ball
	safe_margin = 0.06
	floor_snap_length = 0.4
	# Never treat the ball as ground, and never inherit its velocity.
	platform_floor_layers = 1
	platform_wall_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	var collider := CollisionShape3D.new()
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(1.95, 1.05, 2.95)
	collider.shape = body_shape
	collider.position.y = 0.525
	add_child(collider)
	visual_root = Node3D.new()
	visual_root.name = "CarVisuals"
	add_child(visual_root)
	car_model = FENNEC_SCENE.instantiate() as Node3D
	car_model.name = "Fennec"
	visual_root.add_child(car_model)
	_fit_model_to_car()
	_apply_model_paint(paint)
	_add_boost_flames()


func _fit_model_to_car() -> void:
	var meshes := car_model.find_children("*", "MeshInstance3D", true, false)
	var combined := AABB()
	var first_mesh := true
	var model_inverse := car_model.global_transform.affine_inverse()
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		var mesh_bounds: AABB = (model_inverse * mesh_instance.global_transform) * mesh_instance.get_aabb()
		if first_mesh:
			combined = mesh_bounds
			first_mesh = false
		else:
			combined = combined.merge(mesh_bounds)
	if first_mesh or combined.size.x <= 0.001 or combined.size.y <= 0.001 or combined.size.z <= 0.001:
		return
	var model_is_sideways := combined.size.x > combined.size.z
	var yaw_correction := PI / 2.0 if model_is_sideways else 0.0
	car_model.rotation.y = yaw_correction
	var horizontal_width := combined.size.z if model_is_sideways else combined.size.x
	var horizontal_length := combined.size.x if model_is_sideways else combined.size.z
	var fit_scale := minf(1.8 / horizontal_width, minf(1.15 / combined.size.y, 2.7 / horizontal_length))
	car_model.scale = Vector3.ONE * fit_scale
	var horizontal_center := combined.get_center()
	var ground_anchor := Vector3(horizontal_center.x, combined.position.y, horizontal_center.z)
	car_model.position = -(Basis.from_euler(car_model.rotation) * ground_anchor) * fit_scale


func _apply_model_paint(color: Color) -> void:
	for node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			continue
		var source := mesh_instance.get_active_material(0)
		var material := source.duplicate() as StandardMaterial3D if source is StandardMaterial3D else StandardMaterial3D.new()
		material.albedo_color = color
		mesh_instance.material_override = material


func _add_boost_flames() -> void:
	var flame := MeshInstance3D.new()
	flame.name = "BoostFlame"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.24
	cone.height = 0.9
	flame.mesh = cone
	flame.rotation.x = PI / 2.0
	flame.position = Vector3(0.0, 0.62, 1.82)
	flame.visible = false
	flame.material_override = _material(Color(0.05, 0.72, 1.0), 0.0, 0.3, 2.5)
	visual_root.add_child(flame)


func _add_box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = at
	visual_root.add_child(mesh_instance)
	return mesh_instance


func _material(color: Color, metallic: float, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = metallic
	result.roughness = roughness
	if emission > 0.0:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = emission
	return result
