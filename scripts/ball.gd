extends RigidBody3D

const BALL_RADIUS := 1.15
const GRAVITY_SCALE := 0.65 # softer than the cars, easier to follow in the air
const MAX_SPEED := 40.0
const MAX_SPIN := 8.0
const BOUNCE := 0.65
const ARENA_HALF_WIDTH := 18.0
const ARENA_HALF_LENGTH := 30.0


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
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)
	state.angular_velocity = state.angular_velocity.limit_length(MAX_SPIN)
	_keep_inside(state)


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
