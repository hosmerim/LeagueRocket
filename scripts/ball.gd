extends RigidBody3D

const BALL_RADIUS := 1.15
const GRAVITY_SCALE := 0.65 # softer than the cars, easier to follow in the air
const MAX_SPEED := 40.0
const MAX_SPIN := 8.0
const BOUNCE := 0.65
const ARENA_HALF_WIDTH := 18.0
const ARENA_HALF_LENGTH := 30.0
const HIT_WINDOW := 0.04
const NEUTRAL_HIT_LIMIT := 1.25
const NEUTRAL_POP := 1.2
const CAR_RECOIL := 1.25

var pending_hits: Array[Dictionary] = []
var window_hits: Array[Dictionary] = []
var hit_window_active := false
var hit_window_elapsed := 0.0
var applied_hit_delta := Vector3.ZERO
var recoil_applied := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 # world and cars
	mass = 0.6
	gravity_scale = GRAVITY_SCALE
	linear_damp = 0.08
	angular_damp = 0.5
	continuous_cd = true
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.38
	physics_material.bounce = BOUNCE
	physics_material_override = physics_material

	var collider := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = 1.15
	collider.shape = sphere_shape
	add_child(collider)

	var ball_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.15
	sphere.height = 2.3
	sphere.radial_segments = 32
	sphere.rings = 20
	ball_mesh.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.97, 1.0)
	material.metallic = 0.16
	material.roughness = 0.28
	ball_mesh.material_override = material
	add_child(ball_mesh)

	var stripe := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.11
	torus.outer_radius = 1.17
	torus.rings = 8
	torus.ring_segments = 48
	stripe.mesh = torus
	var stripe_material := StandardMaterial3D.new()
	stripe_material.albedo_color = Color(0.06, 0.72, 1.0)
	stripe_material.emission_enabled = true
	stripe_material.emission = Color(0.02, 0.24, 0.5)
	stripe_material.emission_energy_multiplier = 0.6
	stripe.material_override = stripe_material
	stripe.rotation.x = PI / 2.0
	add_child(stripe)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_apply_pending_hits(state)
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)
	state.angular_velocity = state.angular_velocity.limit_length(MAX_SPIN)
	_keep_inside(state)


func queue_hit(change: Vector3, car: CharacterBody3D, impact: Vector3, weight: float = 1.0) -> void:
	if change.length_squared() <= 0.0001:
		return
	pending_hits.append({"change": change, "car": car, "impact": impact, "weight": maxf(weight, 0.01)})


func clear_pending_hits() -> void:
	pending_hits.clear()
	_close_hit_window()


func _apply_pending_hits(state: PhysicsDirectBodyState3D) -> void:
	if hit_window_active and hit_window_elapsed > HIT_WINDOW:
		_close_hit_window()
	if not pending_hits.is_empty():
		if not hit_window_active:
			hit_window_active = true
			hit_window_elapsed = 0.0
			window_hits.clear()
			applied_hit_delta = Vector3.ZERO
			recoil_applied = false
		window_hits.append_array(pending_hits)
		pending_hits.clear()
		window_hits.sort_custom(_hit_before)
		var combined := _combined_hit_change()
		var neutral := _is_neutral_50_50(combined)
		var target_change := Vector3.UP * NEUTRAL_POP if neutral else combined
		state.linear_velocity += target_change - applied_hit_delta
		applied_hit_delta = target_change
		if neutral and not recoil_applied:
			_apply_symmetric_recoil()
			recoil_applied = true
	elif hit_window_active:
		hit_window_elapsed += state.step
		if hit_window_elapsed > HIT_WINDOW:
			_close_hit_window()


func _hit_before(first: Dictionary, second: Dictionary) -> bool:
	var a: Vector3 = first["change"]
	var b: Vector3 = second["change"]
	if not is_equal_approx(a.x, b.x):
		return a.x < b.x
	if not is_equal_approx(a.y, b.y):
		return a.y < b.y
	if not is_equal_approx(a.z, b.z):
		return a.z < b.z
	return float(first["weight"]) < float(second["weight"])


func _combined_hit_change() -> Vector3:
	var total := Vector3.ZERO
	for hit in window_hits:
		var weight: float = hit["weight"]
		total += (hit["change"] as Vector3) * weight
	return total


func _is_neutral_50_50(combined: Vector3) -> bool:
	if window_hits.size() < 2 or combined.length() > NEUTRAL_HIT_LIMIT:
		return false
	var first: Vector3 = window_hits[0]["impact"]
	var second: Vector3 = window_hits[1]["impact"]
	return first.dot(second) < -0.75


func _apply_symmetric_recoil() -> void:
	if window_hits.size() < 2:
		return
	var first_car := window_hits[0]["car"] as CharacterBody3D
	var second_car := window_hits[1]["car"] as CharacterBody3D
	if not is_instance_valid(first_car) or not is_instance_valid(second_car) or first_car == second_car:
		return
	var first_impact: Vector3 = window_hits[0]["impact"]
	var second_impact: Vector3 = window_hits[1]["impact"]
	first_car.velocity -= first_impact.normalized() * CAR_RECOIL
	second_car.velocity -= second_impact.normalized() * CAR_RECOIL


func _close_hit_window() -> void:
	hit_window_active = false
	hit_window_elapsed = 0.0
	window_hits.clear()
	applied_hit_delta = Vector3.ZERO
	recoil_applied = false


# A car can't be stopped by the ball, so make sure it can't squeeze it through a wall.
func _keep_inside(state: PhysicsDirectBodyState3D) -> void:
	var at := state.transform.origin
	var safe := at
	var max_x := ARENA_HALF_WIDTH - 0.5 - BALL_RADIUS + 0.25
	var max_z := ARENA_HALF_LENGTH - 0.5 - BALL_RADIUS + 0.25
	safe.x = clampf(at.x, -max_x, max_x)
	safe.y = maxf(at.y, BALL_RADIUS - 0.25)
	if absf(at.x) > 6.0 or at.y > 6.5: # not the goal mouth
		safe.z = clampf(at.z, -max_z, max_z)
	if safe == at:
		return
	var velocity := state.linear_velocity
	for axis in 3:
		if safe[axis] != at[axis] and velocity[axis] * (at[axis] - safe[axis]) > 0.0:
			velocity[axis] = 0.0
	state.linear_velocity = velocity
	state.transform.origin = safe


func clamp_speed(max_speed: float = MAX_SPEED) -> void:
	if linear_velocity.length() > max_speed:
		linear_velocity = linear_velocity.normalized() * max_speed


func pinch_surface_normal() -> Vector3:
	var side_wall_gap := ARENA_HALF_WIDTH - 0.5 - absf(global_position.x) - BALL_RADIUS
	if side_wall_gap < 0.45:
		return Vector3(-signf(global_position.x), 0.0, 0.0)
	var end_wall_gap := ARENA_HALF_LENGTH - 0.5 - absf(global_position.z) - BALL_RADIUS
	if end_wall_gap < 0.45:
		return Vector3(0.0, 0.0, -signf(global_position.z))
	if global_position.y < BALL_RADIUS + 0.3:
		return Vector3.UP
	return Vector3.ZERO
