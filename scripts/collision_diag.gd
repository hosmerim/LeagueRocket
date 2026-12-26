extends SceneTree


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var car: CharacterBody3D = game.player
	var ball: RigidBody3D = game.ball
	car.set_physics_process(false)
	car.global_position = Vector3(0.0, 0.0, 3.0)
	ball.global_position = Vector3(0.0, 1.2, 0.0)
	await physics_frame
	var collision := KinematicCollision3D.new()
	var hit := car.test_move(car.global_transform, Vector3(0.0, 0.0, -2.0), collision)
	print("layers car=", car.collision_layer, "/", car.collision_mask, " ball=", ball.collision_layer, "/", ball.collision_mask)
	print("test_move hit=", hit, " collider=", collision.get_collider())
	quit()
