extends Node3D

const CarScript = preload("res://scripts/car.gd")
const BallScript = preload("res://scripts/ball.gd")
const ARENA_HALF_WIDTH := 18.0
const ARENA_HALF_LENGTH := 30.0
const GOAL_HALF_WIDTH := 6.0
const GOAL_HEIGHT := 6.5
const GOAL_LINE := ARENA_HALF_LENGTH - 0.25
const BALL_RADIUS := 1.15
# Index 0 is blue (you), 1 is orange (bot).
var goals := [0, 0]
var shots := [0, 0]
var saves := [0, 0]
var last_touch := -1
var pending := []
var popup_label: Label
var popup_seconds := 0.0
var bot_button: Button
var length_button: Button

var player: CharacterBody3D
var opponent: CharacterBody3D
var ball: RigidBody3D
var camera: Camera3D
var score_blue := 0
var score_orange := 0
var match_seconds := 180.0
var message_seconds := 0.0
var score_label: Label
var timer_label: Label
var status_label: Label
var boost_gauge: Control
var end_layer: CanvasLayer
var end_title: Label
var end_score: Label
var end_stats: Label
var menu_pages: Array = []
var speed_label: Label
var hud_layer: CanvasLayer
var kickoff_seconds := 0.0
var game_started := false
var menu_layer: CanvasLayer
var loading_layer: CanvasLayer
var instructions_label: Label
var controls_button: Button
var garage_button: Button
var garage_label: Label
var paint_picker: ColorPickerButton
var stadium_time := 0.0
const LEVELS := [["ROOKIE", 0.7, 0.0], ["PRO", 0.9, 0.3], ["ALL-STAR", 1.05, 0.45]]
var level := 1
var match_length := 180.0
var sfx: Node
var ball_cam := true
var overtime := false
var celebrating := false
var shake := 0.0
var last_count := 0
var marker: MeshInstance3D
var boost_orbs: Array[Node3D] = []
var world_scoreboards: Array[Label3D] = []

var turf_material: StandardMaterial3D
var wall_material: StandardMaterial3D
var blue_material: StandardMaterial3D
var orange_material: StandardMaterial3D
var line_material: StandardMaterial3D


func _ready() -> void:
	_setup_language()
	_build_loading_screen()
	_build_materials()
	_build_world()
	_build_arena()
	_build_players()
	_build_hud()
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	var hotkeys := preload("res://scripts/hotkeys.gd").new()
	hotkeys.game = self
	hotkeys.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hotkeys)
	for car in [player, opponent]:
		car.ball_hit.connect(_on_ball_hit.bind(0 if car == player else 1))
	marker = MeshInstance3D.new()
	var marker_ring := TorusMesh.new()
	marker_ring.inner_radius = 0.9
	marker_ring.outer_radius = 1.1
	marker.mesh = marker_ring
	marker.material_override = _mat(Color(1.0, 0.95, 0.3), 0.0, 0.5, 2.0)
	add_child(marker)
	_build_main_menu()
	_build_end_menu()
	_reset_kickoff()
	hud_layer.hide()
	menu_layer.hide()
	_finish_loading_screen()


func _build_loading_screen() -> void:
	loading_layer = CanvasLayer.new()
	loading_layer.layer = 30
	add_child(loading_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_layer.add_child(root)
	var artwork := TextureRect.new()
	artwork.texture = load("res://loading.jpeg") as Texture2D
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(artwork)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.055, 0.26)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var title := _label(root, "LEAGUE ROCKET", Vector2(56.0, 500.0), Vector2(600.0, 72.0), 52, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	title.add_theme_font_size_override("font_size", 50)
	var subtitle := _label(root, "ARCADE CAR SOCCER  •  GET READY TO PLAY", Vector2(60.0, 570.0), Vector2(600.0, 32.0), 19, Color(0.62, 0.87, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	subtitle.add_theme_font_size_override("font_size", 18)
	var progress := ProgressBar.new()
	progress.position = Vector2(60.0, 625.0)
	progress.size = Vector2(420.0, 14.0)
	progress.min_value = 0.0
	progress.max_value = 100.0
	progress.value = 5.0
	progress.show_percentage = false
	root.add_child(progress)
	var loading_text := _label(root, "LOADING THE ARENA", Vector2(60.0, 642.0), Vector2(420.0, 24.0), 13, Color(0.82, 0.9, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	loading_text.add_theme_font_size_override("font_size", 13)
	root.set_meta("loading_progress", progress)


func _finish_loading_screen() -> void:
	var root := loading_layer.get_child(0) as Control
	var progress := root.get_meta("loading_progress") as ProgressBar
	var loading_tween := create_tween()
	loading_tween.tween_property(progress, "value", 100.0, 1.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await loading_tween.finished
	var fade_tween := create_tween()
	fade_tween.tween_property(root, "modulate:a", 0.0, 0.55)
	await fade_tween.finished
	loading_layer.hide()
	menu_layer.show()


func _process(delta: float) -> void:
	if game_started and match_seconds > 0.0 and kickoff_seconds <= 0.0 and not celebrating:
		match_seconds = maxf(0.0, match_seconds - delta)
	if message_seconds > 0.0:
		message_seconds -= delta
		if message_seconds <= 0.0:
			status_label.text = ""
	if game_started and kickoff_seconds > 0.0 and message_seconds <= 0.0 and match_seconds > 0.0:
		status_label.text = tr("KICKOFF  •  %d") % ceili(kickoff_seconds)
	elif status_label.text.begins_with(tr("KICKOFF  •  %d").get_slice(" ", 0)):
		status_label.text = ""
	if game_started and match_seconds <= 0.0 and score_blue == score_orange and not overtime and not celebrating:
		overtime = true
		_reset_kickoff()
	var count := ceili(kickoff_seconds) if game_started else 0
	if count != last_count:
		sfx.play("beep", 2.0 if count == 0 else 1.0)
		last_count = count
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	sfx.loop("engine", game_started and not is_over(), 0.7 + speed / 25.0)
	sfx.loop("boost", player.boosting and player.boost > 0.0 and not player.kickoff_locked)
	shake = move_toward(shake, 0.0, delta * 1.5)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	# Ring on the floor shows where the ball will land.
	var p := ball.global_position
	var v := ball.linear_velocity
	var fall := (v.y + sqrt(maxf(0.0, v.y * v.y + 31.2 * (p.y - 1.15)))) / 15.6
	marker.position = Vector3(clampf(p.x + v.x * fall, -16.5, 16.5), 0.1, clampf(p.z + v.z * fall, -28.5, 28.5))
	marker.visible = game_started and p.y > 2.5
	_update_stats(delta)
	if player != null and camera != null:
		if game_started:
			var forward := -player.global_transform.basis.z
			var desired_position := player.global_position - forward * 12.0 + Vector3.UP * 6.7
			var look := player.global_position + Vector3.UP + forward * 3.0
			if ball_cam:
				var to_ball := ball.global_position - player.global_position
				to_ball.y = 0.0
				if to_ball.length() > 0.5:
					desired_position = player.global_position - to_ball.normalized() * 11.0 + Vector3.UP * 5.5
					look = player.global_position.lerp(ball.global_position, 0.6) + Vector3.UP
			desired_position.x = clampf(desired_position.x, -17.0, 17.0)
			desired_position.z = clampf(desired_position.z, -35.0, 35.0)
			camera.global_position = camera.global_position.lerp(desired_position, 1.0 - exp(-7.0 * delta))
			camera.look_at(look, Vector3.UP)
			var speed_ratio := clampf(Vector2(player.velocity.x, player.velocity.z).length() / 39.0, 0.0, 1.0)
			camera.fov = lerpf(camera.fov, 76.0 + speed_ratio * 10.0, 1.0 - exp(-3.0 * delta))
		else:
			camera.global_position = camera.global_position.lerp(Vector3(4.8, 5.2, 20.0), 1.0 - exp(-3.5 * delta))
			camera.look_at(Vector3(0.0, 1.0, 12.0), Vector3.UP)
			player.rotation.y = deg_to_rad(140.0)
		stadium_time += delta
		for index in boost_orbs.size():
			var orb := boost_orbs[index]
			orb.position.y = 1.9 + sin(stadium_time * 2.4 + float(index)) * 0.28
			var pulse := 1.0 + sin(stadium_time * 3.1 + float(index)) * 0.08
			orb.scale = Vector3.ONE * pulse
	if score_label:
		score_label.text = "%02d    :    %02d" % [score_blue, score_orange]
		timer_label.text = "%02d:%02d" % [floori(match_seconds / 60.0), int(match_seconds) % 60]
		if overtime:
			timer_label.text = "OVERTIME"
		boost_gauge.value = player.boost
		speed_label.text = tr("%03d KM/H") % int(Vector2(player.velocity.x, player.velocity.z).length() * 5.0)
	for board in world_scoreboards:
		board.text = tr("LEAGUE ROCKET\nBLUE  %d  :  %d  ORANGE") % [score_blue, score_orange]
	var finished := game_started and is_over() and not celebrating
	if finished and not end_layer.visible:
		_fill_end_menu()
	end_layer.visible = finished


func _physics_process(delta: float) -> void:
	_check_rules(delta)
	if not game_started:
		if player != null:
			player.kickoff_locked = true
		if opponent != null:
			opponent.kickoff_locked = true
		return
	kickoff_seconds = maxf(0.0, kickoff_seconds - delta)
	if player != null:
		player.kickoff_locked = kickoff_seconds > 0.0 or is_over()
	if opponent != null:
		opponent.kickoff_locked = kickoff_seconds > 0.0 or is_over()
	if ball != null:
		ball.clamp_speed()
		if ball.global_position.y < -4.0:
			_reset_kickoff()


func _build_materials() -> void:
	turf_material = _mat(Color(0.07, 0.48, 0.22), 0.05, 0.86)
	wall_material = _mat(Color(0.12, 0.32, 0.48, 0.16), 0.35, 0.38, 0.18)
	wall_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue_material = _mat(Color(0.025, 0.42, 0.95), 0.35, 0.25)
	orange_material = _mat(Color(1.0, 0.28, 0.055), 0.25, 0.28)
	line_material = _mat(Color(0.86, 0.97, 1.0), 0.0, 0.35, 1.0)


func _build_world() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.018, 0.035, 0.075)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.55, 0.78)
	environment.ambient_light_energy = 0.65
	environment_node.environment = environment
	add_child(environment_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54.0, -25.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	camera = Camera3D.new()
	camera.current = true
	camera.fov = 76.0
	camera.near = 0.1
	camera.far = 180.0
	add_child(camera)


func _build_arena() -> void:
	_add_box(self, Vector3(0.0, -0.35, 0.0), Vector3(36.0, 0.7, 60.0), turf_material, true)
	var blue_turf := _mat(Color(0.025, 0.22, 0.8, 0.18), 0.0, 0.8, 0.14)
	blue_turf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var orange_turf := _mat(Color(0.88, 0.16, 0.025, 0.18), 0.0, 0.8, 0.14)
	orange_turf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_box(self, Vector3(0.0, 0.012, -15.0), Vector3(35.5, 0.025, 29.8), orange_turf, false)
	_add_box(self, Vector3(0.0, 0.013, 15.0), Vector3(35.5, 0.025, 29.8), blue_turf, false)
	for z in range(-25, 30, 5):
		_add_box(self, Vector3(0.0, 0.035, float(z)), Vector3(35.6, 0.035, 0.055), line_material, false)
	_add_box(self, Vector3(0.0, 0.04, 0.0), Vector3(35.7, 0.06, 0.14), line_material, false)
	_add_box(self, Vector3(0.0, 0.04, 0.0), Vector3(0.14, 0.06, 59.5), line_material, false)
	_add_box(self, Vector3(0.0, 0.04, -15.0), Vector3(0.13, 0.06, 29.8), _mat(Color(1.0, 0.34, 0.12), 0.0, 0.3, 1.4), false)
	_add_box(self, Vector3(0.0, 0.04, 15.0), Vector3(0.13, 0.06, 29.8), _mat(Color(0.18, 0.55, 1.0), 0.0, 0.3, 1.4), false)
	var center_ring := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 4.8
	ring.outer_radius = 4.9
	ring.rings = 8
	ring.ring_segments = 64
	center_ring.mesh = ring
	center_ring.material_override = line_material
	center_ring.position.y = 0.05
	add_child(center_ring)

	_add_box(self, Vector3(-ARENA_HALF_WIDTH, 4.0, 0.0), Vector3(1.0, 8.0, 60.0), wall_material, true)
	_add_box(self, Vector3(ARENA_HALF_WIDTH, 4.0, 0.0), Vector3(1.0, 8.0, 60.0), wall_material, true)
	_add_box(self, Vector3(0.0, 4.0, -ARENA_HALF_LENGTH), Vector3(36.0, 8.0, 1.0), wall_material, true, true)
	_add_box(self, Vector3(0.0, 4.0, ARENA_HALF_LENGTH), Vector3(36.0, 8.0, 1.0), wall_material, true, true)
	_add_goal(1.0)
	_add_goal(-1.0)
	for side in [-1.0, 1.0]:
		_add_box(self, Vector3(0.0, 0.075, side * GOAL_LINE), Vector3(GOAL_HALF_WIDTH * 2.0, 0.07, 0.26), _mat(Color.WHITE, 0.0, 0.3, 2.5), false)
	_build_forcefield()
	_build_grandstands()
	_build_stadium_lights()
	_build_scoreboards()
	_build_blimps()

	# Small boost pickups are arranged along both sidelines.
	for side in [-1.0, 1.0]:
		for z in [-20.0, -10.0, 0.0, 10.0, 20.0]:
			_add_boost_pad(Vector3(side * 13.0, 0.0, z), 35.0, 2.0)
	for x in [-14.5, 14.5]:
		for z in [-24.0, 24.0]:
			_add_boost_orb(Vector3(x, 1.9, z))
	for x in [-15.0, 15.0]:
		_add_boost_orb(Vector3(x, 1.9, 0.0))


func _add_boost_pad(at: Vector3, amount: float, radius: float) -> void:
	var pad := Area3D.new()
	pad.name = "BoostPickup"
	pad.position = at
	pad.set_meta("ready", true)
	var pickup_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	pickup_shape.shape = sphere
	pickup_shape.position.y = 0.9
	pad.add_child(pickup_shape)
	var indicator := Node3D.new()
	indicator.name = "Indicator"
	pad.collision_layer = 0
	pad.collision_mask = 4
	pad.add_child(indicator)
	var base := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.62 if amount < 100.0 else 1.0
	cylinder.bottom_radius = cylinder.top_radius
	cylinder.height = 0.12
	base.mesh = cylinder
	base.material_override = _mat(Color(1.0, 0.58, 0.08), 0.25, 0.2, 1.2)
	base.position.y = 0.1
	indicator.add_child(base)
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.72 if amount < 100.0 else 1.08
	ring.outer_radius = ring.inner_radius + 0.1
	ring.ring_segments = 32
	halo.mesh = ring
	halo.material_override = _mat(Color(1.0, 0.76, 0.22), 0.1, 0.25, 1.6)
	halo.position.y = 0.18
	indicator.add_child(halo)
	var respawn_timer := Timer.new()
	respawn_timer.name = "RespawnTimer"
	respawn_timer.one_shot = true
	respawn_timer.wait_time = 4.0 if amount < 100.0 else 10.0
	respawn_timer.timeout.connect(_respawn_boost_pad.bind(pad))
	pad.add_child(respawn_timer)
	pad.body_entered.connect(_on_boost_pad_entered.bind(pad, amount))
	add_child(pad)


func _add_boost_orb(at: Vector3) -> void:
	var orb := Area3D.new()
	orb.name = "LargeBoostOrb"
	orb.position = at
	orb.set_meta("ready", true)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 3.2
	collision.shape = shape
	orb.add_child(collision)
	var core := MeshInstance3D.new()
	core.name = "OrbCore"
	var sphere := SphereMesh.new()
	sphere.radius = 0.82
	sphere.height = 1.64
	sphere.radial_segments = 24
	sphere.rings = 16
	core.mesh = sphere
	core.material_override = _mat(Color(1.0, 0.63, 0.08), 0.08, 0.18, 2.6)
	orb.add_child(core)
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 1.08
	ring.outer_radius = 1.18
	orb.collision_layer = 0
	orb.collision_mask = 4
	ring.ring_segments = 36
	halo.mesh = ring
	halo.material_override = _mat(Color(1.0, 0.8, 0.24), 0.0, 0.2, 2.0)
	halo.rotation.x = PI / 2.0
	orb.add_child(halo)
	var respawn_timer := Timer.new()
	respawn_timer.name = "RespawnTimer"
	respawn_timer.one_shot = true
	respawn_timer.wait_time = 10.0
	respawn_timer.timeout.connect(_respawn_boost_pad.bind(orb))
	orb.add_child(respawn_timer)
	orb.body_entered.connect(_on_boost_pad_entered.bind(orb, 100.0))
	boost_orbs.append(orb)
	add_child(orb)


func _on_boost_pad_entered(body: Node3D, pad: Area3D, amount: float) -> void:
	if not pad.get_meta("ready", false) or (body != player and body != opponent):
		return
	var car := body as CharacterBody3D
	car.boost = minf(100.0, car.boost + amount)
	pad.set_meta("ready", false)
	if car == player:
		sfx.play("pickup")
	pad.set_deferred("monitoring", false)
	var pickup_visual := pad.get_node_or_null("Indicator") as Node3D
	if pickup_visual:
		pickup_visual.visible = false
	else:
		for child in pad.get_children():
			if child is MeshInstance3D:
				child.visible = false
	var respawn_timer := pad.get_node_or_null("RespawnTimer") as Timer
	if respawn_timer:
		respawn_timer.start()


func _respawn_boost_pad(pad: Area3D) -> void:
	if is_instance_valid(pad):
		pad.set_meta("ready", true)
		var pickup_visual := pad.get_node_or_null("Indicator") as Node3D
		if pickup_visual:
			pickup_visual.visible = true
		else:
			for child in pad.get_children():
				if child is MeshInstance3D:
					child.visible = true
		pad.set_deferred("monitoring", true)


func _build_forcefield() -> void:
	var field_shader := Shader.new()
	field_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_prepass_alpha, cull_disabled;
uniform vec4 barrier_color : source_color = vec4(0.15, 0.72, 1.0, 1.0);
void fragment() {
	vec2 p = UV * vec2(92.0, 34.0);
	float row = floor(p.y);
	float x = p.x + mod(row, 2.0) * 0.5;
	vec2 f = fract(vec2(x, p.y)) - vec2(0.5);
	float hex_distance = max(abs(f.y), abs(f.x) * 0.866025 + abs(f.y) * 0.5);
	float wire = 1.0 - smoothstep(0.025, 0.065, abs(hex_distance - 0.39));
	float glow = 0.22 + 0.18 * sin(TIME * 1.4 + UV.y * 18.0);
	ALBEDO = barrier_color.rgb * (0.25 + wire * 0.85);
	EMISSION = barrier_color.rgb * (glow + wire * 1.8);
	ALPHA = 0.035 + wire * 0.23;
}
"""
	var barrier := ShaderMaterial.new()
	barrier.shader = field_shader
	barrier.set_shader_parameter("barrier_color", Color(0.12, 0.66, 1.0, 1.0))
	for side in [-1.0, 1.0]:
		_add_box(self, Vector3(side * 18.15, 6.5, 0.0), Vector3(0.16, 13.0, 60.0), barrier, false)
		_add_box(self, Vector3(0.0, 6.5, side * 30.15), Vector3(36.0, 13.0, 0.16), barrier, false)

	var dome_mesh := ArrayMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var latitudes := 18
	var segments := 96
	for lat in latitudes:
		var phi_a := (float(lat) / float(latitudes)) * PI / 2.0
		var phi_b := (float(lat + 1) / float(latitudes)) * PI / 2.0
		for segment in segments:
			var theta_a := (float(segment) / float(segments)) * TAU
			var theta_b := (float(segment + 1) / float(segments)) * TAU
			var a := _dome_point(phi_a, theta_a)
			var b := _dome_point(phi_a, theta_b)
			var c := _dome_point(phi_b, theta_a)
			var d := _dome_point(phi_b, theta_b)
			_add_dome_triangle(surface, a, c, b)
			_add_dome_triangle(surface, b, c, d)
	surface.generate_normals()
	dome_mesh = surface.commit()
	var dome := MeshInstance3D.new()
	dome.name = "HexagonalDome"
	dome.mesh = dome_mesh
	dome.material_override = barrier
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	var dome_collider := StaticBody3D.new()
	dome_collider.name = "DomeCollision"
	dome_collider.collision_mask = 7
	var dome_shape_node := CollisionShape3D.new()
	var dome_shape := ConcavePolygonShape3D.new()
	dome_shape.set_faces(dome_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	dome_shape.backface_collision = true
	dome_shape_node.shape = dome_shape
	dome_collider.add_child(dome_shape_node)
	add_child(dome_collider)


func _dome_point(phi: float, theta: float) -> Vector3:
	var ring_radius := cos(phi)
	return Vector3(sin(theta) * ring_radius * 19.8, 5.0 + sin(phi) * 24.0, cos(theta) * ring_radius * 33.0)


func _add_dome_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_uv(Vector2(a.x / 40.0 + 0.5, a.z / 66.0 + 0.5))
	surface.add_vertex(a)
	surface.set_uv(Vector2(b.x / 40.0 + 0.5, b.z / 66.0 + 0.5))
	surface.add_vertex(b)
	surface.set_uv(Vector2(c.x / 40.0 + 0.5, c.z / 66.0 + 0.5))
	surface.add_vertex(c)


func _build_grandstands() -> void:
	var audience_material := StandardMaterial3D.new()
	audience_material.albedo_color = Color.WHITE
	audience_material.vertex_color_use_as_albedo = true
	audience_material.roughness = 0.7
	audience_material.emission_enabled = true
	audience_material.emission = Color(0.2, 0.25, 0.35)
	audience_material.emission_energy_multiplier = 0.45
	var egg := SphereMesh.new()
	egg.radius = 0.3
	egg.height = 0.72
	egg.radial_segments = 8
	egg.rings = 6
	_add_crowd_band(true, -1.0, egg, audience_material)
	_add_crowd_band(true, 1.0, egg, audience_material)
	_add_crowd_band(false, -1.0, egg, audience_material)
	_add_crowd_band(false, 1.0, egg, audience_material)


func _add_crowd_band(side: bool, team_direction: float, egg: SphereMesh, material: StandardMaterial3D) -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var variants := [Color(0.15, 0.68, 1.0), Color(1.0, 0.35, 0.14), Color(0.95, 0.86, 0.55), Color(0.48, 0.9, 0.75), Color(0.8, 0.62, 1.0), Color(1.0, 1.0, 1.0)]
	var rows := 9
	var steps := 64 if side else 40
	for row in rows:
		for step in steps:
			var along := -30.0 + float(step) * (60.0 / float(steps - 1)) if side else -18.0 + float(step) * (36.0 / float(steps - 1))
			var outward := 21.2 + float(row) * 0.78
			var spectator_position := Vector3(team_direction * outward, 3.8 + float(row) * 0.72, along) if side else Vector3(along, 3.8 + float(row) * 0.72, team_direction * (31.5 + float(row) * 0.78))
			var egg_scale := Vector3(0.7 + randf() * 0.45, 0.72 + randf() * 0.45, 0.7 + randf() * 0.45)
			transforms.append(Transform3D(Basis.from_scale(egg_scale), spectator_position))
			colors.append(variants[randi_range(0, variants.size() - 1)])
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = egg
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		multimesh.set_instance_color(index, colors[index])
	var crowd := MultiMeshInstance3D.new()
	crowd.multimesh = multimesh
	crowd.material_override = material
	add_child(crowd)
	var stand := MeshInstance3D.new()
	var tier := BoxMesh.new()
	tier.size = Vector3(1.6, 0.65, 63.0) if side else Vector3(38.0, 0.65, 1.6)
	stand.mesh = tier
	stand.position = Vector3(team_direction * 24.7, 3.0, 0.0) if side else Vector3(0.0, 3.0, team_direction * 35.0)
	stand.material_override = _mat(Color(0.035, 0.065, 0.12), 0.4, 0.5)
	add_child(stand)


func _build_stadium_lights() -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var mast_position := Vector3(x * 23.0, 9.0, z * 34.0)
			_add_box(self, mast_position, Vector3(0.48, 18.0, 0.48), _mat(Color(0.12, 0.2, 0.32), 0.8, 0.28), false)
			_add_box(self, mast_position + Vector3(0.0, 9.0, 0.0), Vector3(3.0, 0.45, 1.0), _mat(Color(0.72, 0.9, 1.0), 0.15, 0.16, 2.0), false)
			var lamp := OmniLight3D.new()
			lamp.position = mast_position + Vector3(0.0, 8.2, 0.0)
			lamp.light_color = Color(0.64, 0.82, 1.0)
			lamp.light_energy = 3.0
			lamp.omni_range = 42.0
			add_child(lamp)


func _build_scoreboards() -> void:
	for side in [-1.0, 1.0]:
		var board := MeshInstance3D.new()
		var board_mesh := BoxMesh.new()
		board_mesh.size = Vector3(0.35, 3.0, 8.0)
		board.mesh = board_mesh
		board.position = Vector3(side * 27.8, 13.2, 0.0)
		board.material_override = _mat(Color(0.015, 0.035, 0.08), 0.45, 0.25)
		add_child(board)
		var title := Label3D.new()
		title.text = "LEAGUE ROCKET\nBLUE  0  :  0  ORANGE"
		title.font_size = 48
		title.pixel_size = 0.012
		title.modulate = Color(0.58, 0.9, 1.0)
		title.position = Vector3(side * 27.55, 13.3, 0.0)
		title.rotation.y = PI / 2.0 if side > 0.0 else -PI / 2.0
		add_child(title)
		world_scoreboards.append(title)


func _build_blimps() -> void:
	for side in [-1.0, 1.0]:
		var blimp := MeshInstance3D.new()
		var shell := SphereMesh.new()
		shell.radius = 2.6
		shell.height = 3.4
		blimp.mesh = shell
		blimp.scale = Vector3(1.0, 0.72, 2.2)
		blimp.position = Vector3(side * 38.0, 23.0, side * 6.0)
		blimp.material_override = _mat(Color(0.12, 0.28, 0.46), 0.68, 0.25, 0.2)
		add_child(blimp)
		var gondola := MeshInstance3D.new()
		var gondola_mesh := BoxMesh.new()
		gondola_mesh.size = Vector3(1.1, 0.6, 3.2)
		gondola.mesh = gondola_mesh
		gondola.position = blimp.position + Vector3(0.0, -1.8, 0.0)
		gondola.material_override = _mat(Color(0.04, 0.09, 0.15), 0.7, 0.24)
		add_child(gondola)


func _add_goal(sign_z: float) -> void:
	var goal_color := orange_material if sign_z < 0.0 else blue_material
	var z := sign_z * (ARENA_HALF_LENGTH - 0.25)
	var alloy := _mat(Color(0.32, 0.48, 0.62), 0.88, 0.2)
	var led := _mat(goal_color.albedo_color.lightened(0.18), 0.12, 0.2, 2.2)
	_add_box(self, Vector3(-GOAL_HALF_WIDTH - 0.24, GOAL_HEIGHT / 2.0, z), Vector3(0.62, GOAL_HEIGHT + 0.45, 0.62), alloy, true)
	_add_box(self, Vector3(GOAL_HALF_WIDTH + 0.24, GOAL_HEIGHT / 2.0, z), Vector3(0.62, GOAL_HEIGHT + 0.45, 0.62), alloy, true)
	_add_box(self, Vector3(0.0, GOAL_HEIGHT + 0.25, z), Vector3(GOAL_HALF_WIDTH * 2.0 + 0.95, 0.62, 0.62), alloy, true)
	_add_box(self, Vector3(-GOAL_HALF_WIDTH - 0.24, GOAL_HEIGHT / 2.0, z - sign_z * 0.34), Vector3(0.14, GOAL_HEIGHT, 0.16), led, false)
	_add_box(self, Vector3(GOAL_HALF_WIDTH + 0.24, GOAL_HEIGHT / 2.0, z - sign_z * 0.34), Vector3(0.14, GOAL_HEIGHT, 0.16), led, false)
	_add_box(self, Vector3(0.0, GOAL_HEIGHT + 0.25, z - sign_z * 0.34), Vector3(GOAL_HALF_WIDTH * 2.0, 0.14, 0.16), led, false)
	# Goal tunnel floor and glowing back panel.
	_add_box(self, Vector3(0.0, -0.02, sign_z * 33.0), Vector3(12.0, 0.12, 7.0), goal_color, true)
	_add_box(self, Vector3(0.0, 3.0, sign_z * 36.2), Vector3(12.0, 6.0, 0.2), _mat(goal_color.albedo_color.darkened(0.55), 0.1, 0.5, 0.5), true)
	# Close the tunnel so nothing can fall off the map.
	for side in [-1.0, 1.0]:
		_add_box(self, Vector3(side * (GOAL_HALF_WIDTH + 0.25), GOAL_HEIGHT / 2.0, sign_z * 33.25), Vector3(0.5, GOAL_HEIGHT, 6.5), wall_material, true)
	_add_box(self, Vector3(0.0, GOAL_HEIGHT + 0.25, sign_z * 33.25), Vector3(GOAL_HALF_WIDTH * 2.0 + 1.0, 0.5, 6.5), wall_material, true)


func _build_players() -> void:
	player = CarScript.new()
	player.name = "BlueCar"
	player.paint = Color(0.03, 0.48, 1.0)
	player.position = Vector3(0.0, 0.0, 12.0)
	player.rotation.y = 0.0
	add_child(player)

	opponent = CarScript.new()
	opponent.name = "OrangeBot"
	opponent.bot_controlled = true
	opponent.paint = Color(1.0, 0.27, 0.055)
	opponent.position = Vector3(0.0, 0.0, -12.0)
	opponent.rotation.y = PI
	add_child(opponent)

	ball = BallScript.new()
	ball.name = "SoccerBall"
	ball.position = Vector3(0.0, 1.2, 0.0)
	ball.add_to_group("soccer_ball")
	ball.collision_layer = 2
	ball.collision_mask = 1
	ball.freeze = true
	add_child(ball)
	player.ball = ball
	opponent.ball = ball


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	var canvas := hud_layer

	var top_panel := ColorRect.new()
	top_panel.color = Color(0.012, 0.025, 0.055, 0.78)
	top_panel.position = Vector2(0.0, 0.0)
	top_panel.size = Vector2(1280.0, 90.0)
	canvas.add_child(top_panel)

	var title := _label(canvas, "LEAGUE ROCKET", Vector2(36, 23), Vector2(340, 42), 23, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	title.add_theme_font_size_override("font_size", 21)
	score_label = _label(canvas, "00    :    00", Vector2(475, 13), Vector2(330, 46), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	timer_label = _label(canvas, "03:00", Vector2(585, 57), Vector2(110, 24), 16, Color(0.65, 0.78, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	status_label = _label(canvas, "", Vector2(390, 128), Vector2(500, 74), 37, Color(0.72, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	status_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.12, 0.24, 0.9))
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)

	var controls := _label(canvas, "W / S  DRIVE     A / D  STEER     SPACE  JUMP  •  SPACE AGAIN  DODGE     SHIFT BOOST   CTRL SLIDE   C CAM", Vector2(260, 674), Vector2(800, 28), 14, Color(0.72, 0.82, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	controls.add_theme_font_size_override("font_size", 13)
	popup_label = _label(canvas, "", Vector2(240, 210), Vector2(800, 70), 26, Color(1.0, 0.88, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	speed_label = _label(canvas, "000 KM/H", Vector2(32, 622), Vector2(170, 30), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	boost_gauge = preload("res://scripts/boost_gauge.gd").new()
	boost_gauge.position = Vector2(1098, 538)
	boost_gauge.size = Vector2(150, 150)
	canvas.add_child(boost_gauge)


func _build_main_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(root)

	# Dark fade on the left so text reads well and the car stays visible.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.005, 0.015, 0.04, 0.96))
	gradient.set_color(1, Color(0.005, 0.015, 0.04, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var fade := TextureRect.new()
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.size = Vector2(760.0, 720.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	_label(root, "LEAGUE", Vector2(64, 48), Vector2(500, 70), 64, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_label(root, "ROCKET", Vector2(64, 112), Vector2(500, 70), 64, Color(0.2, 0.72, 1.0), HORIZONTAL_ALIGNMENT_LEFT)

	var home := _menu_page(root)
	var garage := _menu_page(root)
	var help := _menu_page(root)

	var play := _menu_button(home, "PLAY MATCH", true)
	play.pressed.connect(_start_match)
	var bot := _menu_button(home, "BOT")
	bot_button = bot
	bot.pressed.connect(_cycle_level.bind(bot))
	var length := _menu_button(home, "LENGTH")
	length_button = length
	length.pressed.connect(_cycle_length.bind(length))
	_menu_button(home, "GARAGE").pressed.connect(_show_page.bind(garage, [home, garage, help]))
	_menu_button(home, "HOW TO PLAY").pressed.connect(_show_page.bind(help, [home, garage, help]))
	var language := _menu_button(home, "LANGUAGE: ENGLISH")
	language.pressed.connect(_toggle_language.bind(language))
	_refresh_menu_text()
	_menu_button(home, "QUIT").pressed.connect(get_tree().quit)

	_label(garage, "PAINT YOUR CAR", Vector2.ZERO, Vector2(380, 30), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	garage.add_child(grid)
	for color in [Color(0.03, 0.48, 1.0), Color(0.55, 0.2, 0.95), Color(0.95, 0.15, 0.45), Color(0.9, 0.08, 0.08), Color(1.0, 0.75, 0.05), Color(0.1, 0.8, 0.35), Color(0.92, 0.94, 0.97), Color(0.06, 0.07, 0.09)]:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(86, 64)
		for state in ["normal", "hover", "pressed", "focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = color
			box.set_corner_radius_all(10)
			box.set_border_width_all(3 if state in ["hover", "focus"] else 0)
			box.border_color = Color.WHITE if color.get_luminance() < 0.8 else Color(0.2, 0.72, 1.0)
			swatch.add_theme_stylebox_override(state, box)
		swatch.pressed.connect(_on_paint_changed.bind(color))
		grid.add_child(swatch)
	paint_picker = ColorPickerButton.new()
	paint_picker.text = "CUSTOM COLOR"
	paint_picker.custom_minimum_size = Vector2(380, 46)
	paint_picker.color = player.paint
	paint_picker.color_changed.connect(_on_paint_changed)
	garage.add_child(paint_picker)
	_menu_button(garage, "BACK").pressed.connect(_show_page.bind(home, [home, garage, help]))

	_label(help, "W / S   Drive and reverse\nA / D   Steer\nSPACE   Jump, press again to dodge\nSHIFT   Boost\nCTRL   Powerslide\nC   Ball cam\nESC   Pause\nR   Rematch after full time\n\nScore in the orange goal!", Vector2.ZERO, Vector2(380, 290), 19, Color(0.82, 0.9, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	_menu_button(help, "BACK").pressed.connect(_show_page.bind(home, [home, garage, help]))

	player.visual_root.scale = Vector3.ONE * 2.5
	player.set_physics_process(false)
	opponent.set_physics_process(false)
	menu_pages = [home, garage, help]
	_show_page(home, menu_pages)
	# The menu appears after loading, so focus the first button then.
	menu_layer.visibility_changed.connect(func():
		if menu_layer.visible:
			play.grab_focus())


func _menu_page(root: Control) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.position = Vector2(64, 200)
	page.size = Vector2(380, 450)
	page.add_theme_constant_override("separation", 9)
	root.add_child(page)
	return page


func _menu_button(page: Control, text: String, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(380, 62 if primary else 48)
	button.add_theme_font_size_override("font_size", 28 if primary else 19)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		var active: bool = state != "normal"
		box.bg_color = Color(0.05, 0.55, 0.95) if active else Color(0.04, 0.12, 0.22, 0.85)
		box.border_color = Color(0.2, 0.72, 1.0)
		box.border_width_left = 8 if primary or active else 3
		box.set_corner_radius_all(6)
		box.content_margin_left = 34.0 if active else 24.0
		button.add_theme_stylebox_override(state, box)
	button.mouse_entered.connect(button.grab_focus)
	page.add_child(button)
	return button


func _show_page(target: Control, pages: Array) -> void:
	for page in pages:
		page.visible = page == target
	target.modulate.a = 0.0
	target.position.x = 30.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(target, "modulate:a", 1.0, 0.2)
	tween.tween_property(target, "position:x", 64.0, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for child in target.get_children():
		if child is Button:
			child.grab_focus()
			break


func _cycle_length(button: Button) -> void:
	match_length = 60.0 if match_length >= 300.0 else (300.0 if match_length >= 180.0 else 180.0)
	_refresh_menu_text()


func _on_paint_changed(color: Color) -> void:
	if player:
		player.set_paint(color)


func is_over() -> bool:
	return match_seconds <= 0.0 and not overtime and score_blue != score_orange


func rematch() -> void:
	goals = [0, 0]
	shots = [0, 0]
	saves = [0, 0]
	last_touch = -1
	score_blue = 0
	score_orange = 0
	match_seconds = match_length
	message_seconds = 0.0
	status_label.text = ""
	_reset_kickoff()


func _cycle_level(button: Button) -> void:
	level = (level + 1) % LEVELS.size()
	_refresh_menu_text()


func _on_ball_hit(speed: float, team: int) -> void:
	last_touch = team
	pending.append({"team": team, "time": 0.12, "before": _predict_goal()})
	sfx.play("hit", randf_range(0.85, 1.15))
	shake = maxf(shake, speed / 120.0)


func _start_match() -> void:
	match_seconds = match_length
	opponent.skill_speed = LEVELS[level][1]
	opponent.skill_lead = LEVELS[level][2]
	game_started = true
	menu_layer.hide()
	hud_layer.show()
	player.visual_root.scale = Vector3.ONE
	player.set_physics_process(true)
	opponent.set_physics_process(true)
	ball.freeze = false
	_reset_kickoff()


func _build_end_menu() -> void:
	end_layer = CanvasLayer.new()
	end_layer.layer = 15
	end_layer.visible = false
	add_child(end_layer)
	var shade := ColorRect.new() # also blocks clicks to anything behind it
	shade.color = Color(0.005, 0.015, 0.04, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	end_title = _label(column, "", Vector2.ZERO, Vector2.ZERO, 56, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	end_score = _label(column, "", Vector2.ZERO, Vector2.ZERO, 44, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	end_stats = _label(column, "", Vector2.ZERO, Vector2.ZERO, 20, Color(0.82, 0.9, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	_end_button(column, "REMATCH", true).pressed.connect(rematch)
	_end_button(column, "MAIN MENU").pressed.connect(_return_to_menu)


# Mouse only, so a held SPACE (jump) can't skip the screen by accident.
func _end_button(parent: Control, text: String, primary := false) -> Button:
	var button := _menu_button(parent, text, primary)
	button.mouse_entered.disconnect(button.grab_focus)
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button


func _fill_end_menu() -> void:
	status_label.text = ""
	var won := score_blue > score_orange
	end_title.text = "YOU WIN!" if won else "BOT WINS"
	end_title.add_theme_color_override("font_color", Color(0.2, 0.72, 1.0) if won else Color(1.0, 0.5, 0.2))
	end_score.text = "%d  :  %d" % [score_blue, score_orange]
	var row := tr("GOALS %d    SHOTS %d    SAVES %d")
	end_stats.text = tr("BLUE") + ":   " + row % [goals[0], shots[0], saves[0]] + "\n" + tr("ORANGE") + ":   " + row % [goals[1], shots[1], saves[1]]


func _return_to_menu() -> void:
	game_started = false
	end_layer.hide()
	hud_layer.hide()
	rematch() # clears score, stats and positions
	overtime = false
	pending.clear()
	popup_seconds = 0.0
	shake = 0.0
	camera.fov = 76.0
	ball.freeze = true
	for car in [player, opponent]:
		car.set_physics_process(false)
		car.boosting = false
		car.visual_root.rotation = Vector3.ZERO
		car.visual_root.get_node("BoostFlame").visible = false
	player.visual_root.scale = Vector3.ONE * 2.5
	_show_page(menu_pages[0], menu_pages)
	menu_layer.show()


func _label(parent: Node, text: String, at: Vector2, dimensions: Vector2, size: int, color: Color, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dimensions
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material, collision: bool, goal_opening := false) -> void:
	if goal_opening:
		var side_width := (dimensions.x - GOAL_HALF_WIDTH * 2.0) / 2.0
		_add_box(parent, at + Vector3(-(GOAL_HALF_WIDTH + side_width / 2.0), 0.0, 0.0), Vector3(side_width, dimensions.y, dimensions.z), material, collision)
		_add_box(parent, at + Vector3(GOAL_HALF_WIDTH + side_width / 2.0, 0.0, 0.0), Vector3(side_width, dimensions.y, dimensions.z), material, collision)
		_add_box(parent, at + Vector3(0.0, GOAL_HEIGHT + (dimensions.y - GOAL_HEIGHT) / 2.0, 0.0), Vector3(GOAL_HALF_WIDTH * 2.0, dimensions.y - GOAL_HEIGHT, dimensions.z), material, collision)
		return
	if collision:
		var body := StaticBody3D.new()
		body.position = at
		body.collision_mask = 7
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		shape_node.shape = shape
		body.add_child(shape_node)
		var mesh_node := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = dimensions
		mesh_node.mesh = box_mesh
		mesh_node.material_override = material
		body.add_child(mesh_node)
		parent.add_child(body)
	else:
		var mesh_node := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = dimensions
		mesh_node.mesh = box_mesh
		mesh_node.material_override = material
		mesh_node.position = at
		parent.add_child(mesh_node)


func _on_goal_entered(body: Node3D, sign_z: float) -> void:
	if body != ball or kickoff_seconds > 0.0 or is_over() or celebrating:
		return
	var scorer := 1 if sign_z > 0.0 else 0
	if last_touch == scorer:
		goals[scorer] += 1
		_popup("GOAL!")
	last_touch = -1
	pending.clear()
	if sign_z > 0.0:
		score_orange += 1
		status_label.text = "GOAL!  ORANGE SCORES"
	else:
		score_blue += 1
		status_label.text = "GOAL!  BLUE SCORES"
	_play_goal_effect(sign_z)
	message_seconds = 2.4
	overtime = false
	celebrating = true
	sfx.play("goal")
	shake = 0.7
	Engine.time_scale = 0.35
	await get_tree().create_timer(1.6, false, false, true).timeout
	Engine.time_scale = 1.0
	celebrating = false
	if not is_over():
		_reset_kickoff()


func _play_goal_effect(sign_z: float) -> void:
	var team_color := Color(0.08, 0.48, 1.0) if sign_z > 0.0 else Color(1.0, 0.28, 0.06)
	var effect_root := Node3D.new()
	effect_root.position = Vector3(0.0, 3.0, sign_z * 30.8)
	add_child(effect_root)
	var flash := OmniLight3D.new()
	flash.light_color = team_color
	flash.light_energy = 0.0
	flash.omni_range = 24.0
	effect_root.add_child(flash)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.8
	ring_mesh.outer_radius = 1.0
	ring_mesh.ring_segments = 40
	ring.mesh = ring_mesh
	ring.rotation.x = PI / 2.0
	ring.material_override = _mat(team_color, 0.05, 0.2, 3.0)
	effect_root.add_child(ring)
	var particles := GPUParticles3D.new()
	particles.amount = 72
	particles.lifetime = 1.15
	particles.one_shot = true
	particles.explosiveness = 1.0
	var particle_process := ParticleProcessMaterial.new()
	particle_process.direction = Vector3(0.0, 0.1, 0.0)
	particle_process.spread = 180.0
	particle_process.initial_velocity_min = 5.0
	particle_process.initial_velocity_max = 14.0
	particle_process.gravity = Vector3(0.0, 0.0, 0.0)
	particle_process.scale_min = 0.12
	particle_process.scale_max = 0.3
	particles.process_material = particle_process
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.18
	particle_mesh.height = 0.36
	var particle_material := _mat(team_color.lightened(0.45), 0.0, 0.25, 2.5)
	particles.draw_pass_1 = particle_mesh
	particles.material_override = particle_material
	effect_root.add_child(particles)
	particles.emitting = true
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "light_energy", 10.0, 0.08)
	tween.tween_property(ring, "scale", Vector3(8.0, 8.0, 8.0), 0.7)
	tween.tween_property(flash, "light_energy", 0.0, 0.8).set_delay(0.1)
	tween.chain().tween_callback(effect_root.queue_free).set_delay(1.0)


func _reset_kickoff() -> void:
	if player == null or ball == null:
		return
	player.reset_car()
	if opponent != null:
		opponent.reset_car()
	ball.global_position = Vector3(0.0, 1.2, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	kickoff_seconds = 3.0
	if player != null:
		player.kickoff_locked = true
	if opponent != null:
		opponent.kickoff_locked = true


func _mat(color: Color, metallic: float, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material


func _check_rules(delta: float) -> void:
	if not game_started or ball == null or celebrating or kickoff_seconds > 0.0 or is_over():
		pending.clear()
		return
	var p := ball.global_position
	# A goal counts only when the whole ball is over the line, between the posts.
	if absf(p.z) - BALL_RADIUS > GOAL_LINE and absf(p.x) < GOAL_HALF_WIDTH and p.y < GOAL_HEIGHT:
		_on_goal_entered(ball, signf(p.z))
		return
	# Judge each touch a moment later, once the ball has its new velocity.
	for touch in pending.duplicate():
		touch.time -= delta
		if touch.time > 0.0:
			continue
		pending.erase(touch)
		var team: int = touch.team
		var own_goal := 1.0 if team == 0 else -1.0
		var heading := _predict_goal()
		if touch.before == own_goal and heading != own_goal:
			saves[team] += 1
			_popup("SAVE!")
		elif heading == -own_goal and touch.before != -own_goal:
			shots[team] += 1
			_popup("SHOT ON GOAL!")


# Returns the z sign of the goal the ball is heading into, or 0.
func _predict_goal() -> float:
	var p := ball.global_position
	var v := ball.linear_velocity
	var step := 1.0 / 30.0
	for i in 90:
		v.y -= 15.6 * step
		p += v * step
		if p.y < BALL_RADIUS:
			p.y = BALL_RADIUS
			v.y = absf(v.y) * 0.65
		if absf(p.x) > 16.35:
			v.x = -v.x * 0.8
			p.x = clampf(p.x, -16.35, 16.35)
		if absf(p.z) > GOAL_LINE:
			return signf(p.z) if absf(p.x) < GOAL_HALF_WIDTH and p.y < GOAL_HEIGHT else 0.0
	return 0.0


func _popup(text: String) -> void:
	popup_label.text = text
	popup_seconds = 1.8


func _update_stats(delta: float) -> void:
	popup_seconds = maxf(0.0, popup_seconds - delta)
	popup_label.visible = popup_seconds > 0.0 and not is_over()


func _setup_language() -> void:
	var turkish := Translation.new()
	turkish.locale = "tr"
	var words := preload("res://scripts/turkish.gd").WORDS
	for key in words:
		turkish.add_message(key, words[key])
	TranslationServer.add_translation(turkish)
	TranslationServer.set_locale("tr" if OS.get_locale_language() == "tr" else "en")


func _toggle_language(button: Button) -> void:
	TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("tr") else "tr")
	button.text = "LANGUAGE: ENGLISH"
	_refresh_menu_text()


func _refresh_menu_text() -> void:
	bot_button.text = tr("BOT   <  %s  >") % tr(LEVELS[level][0])
	length_button.text = tr("LENGTH   <  %d MIN  >") % int(match_length / 60.0)
