extends RigidBody3D

const BALL_RADIUS := 1.15
const ARENA_HALF_WIDTH := 18.0
const ARENA_HALF_LENGTH := 30.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	mass = 2.0
	gravity_scale = 1.0
	linear_damp = 0.025
	angular_damp = 0.08
	continuous_cd = true
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.38
	physics_material.bounce = 0.82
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


func clamp_speed(max_speed: float = 48.0) -> void:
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
