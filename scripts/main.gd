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
var pause_layer: CanvasLayer
var pause_resume_button: Button
var end_title: Label
var end_score: Label
var end_stats: Label
var menu_pages: Array = []
var speed_label: Label
var hud_layer: CanvasLayer
var kickoff_seconds := 0.0
var game_started := false
var tutorial_mode := false
var tutorial_step := 0
var active_input_device := "keyboard"
var menu_layer: CanvasLayer
var loading_layer: CanvasLayer
var instructions_label: Label
var controls_button: Button
var garage_button: Button
var garage_label: Label
var paint_picker: ColorPickerButton
var stadium_time := 0.0
const LEVELS := [["ROOKIE", 0.7, 0.0], ["PRO", 0.9, 0.3], ["ALL-STAR", 1.05, 0.45]]
const TUTORIAL_ENGLISH := {
	"TUTORIAL": "TUTORIAL",
	"KEYBOARD": "KEYBOARD",
	"CONTROLLER": "CONTROLLER",
	"TUTORIAL_STEP_1_KEYBOARD": "Drive with W / S and steer with A / D.",
	"TUTORIAL_STEP_2_KEYBOARD": "Hold SHIFT while driving forward to boost.",
	"TUTORIAL_STEP_3_KEYBOARD": "Press SPACE to jump. Press it again in the air to dodge.",
	"TUTORIAL_STEP_4_KEYBOARD": "Drive into the ball to hit it.",
	"TUTORIAL_STEP_1_GAMEPAD": "Drive and steer with the left stick.",
	"TUTORIAL_STEP_2_GAMEPAD": "Hold %s while driving forward to boost.",
	"TUTORIAL_STEP_3_GAMEPAD": "Press %s to jump. Press it again in the air to dodge.",
	"TUTORIAL_STEP_4_GAMEPAD": "Drive into the ball to hit it.",
	"TUTORIAL_STEP_COUNT": "STEP %d / %d",
	"TUTORIAL_COMPLETE": "COMPLETE • Free play is yours.",
	"TUTORIAL_COMPLETE_INSTRUCTION": "Nice shot! You finished the tutorial. Keep practicing!",
	"EXIT_TUTORIAL": "EXIT TUTORIAL"
}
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
var settings_root: Control
var settings_title: Label
var settings_language_heading: Label
var settings_controller_heading: Label
var controller_status_label: Label
var controller_help_label: Label
var deadzone_label: Label
var english_button: Button
var turkish_button: Button
var fullscreen_button: Button
var deadzone_slider: HSlider
var preferred_language := ""
var fullscreen_enabled := false
var controller_deadzone := 0.2
var settings_button: Button
var garage_menu_button: Button
var help_menu_button: Button
var play_menu_button: Button
var quit_menu_button: Button
var garage_heading: Label
var help_content: Label
var garage_back_button: Button
var help_back_button: Button
var settings_back_button: Button
var tutorial_layer: CanvasLayer
var tutorial_title: Label
var tutorial_instruction: Label
var tutorial_progress: Label
var tutorial_exit_button: Button
var lobby_relay: Node
var play_modes_root: Control
var private_match_root: Control
var lobby_code_label: Label
var lobby_status_label: Label
var lobby_join_field: LineEdit
var lobby_join_button: Button
var lobby_start_button: Button
var lobby_player_count := 1
var private_lobby_host := false
var lan_mode := false
var lan_host := false
var lan_ip_field: LineEdit
var lan_status_label: Label
var lan_peer: ENetMultiplayerPeer
var queue_button: Button
var queue_status_label: Label
var peer_left_layer: CanvasLayer
var peer_left_message: Label
var queue_active := false
var multiplayer_mode := false
var multiplayer_host := false
var multiplayer_sync_elapsed := 0.0
var multiplayer_snapshot_sequence := 0
var last_remote_snapshot_sequence := -1
var remote_car_position := Vector3.ZERO
var remote_car_yaw := 0.0
var remote_car_velocity := Vector3.ZERO
var remote_ball_position := Vector3.ZERO
var remote_ball_velocity := Vector3.ZERO
var remote_ball_angular_velocity := Vector3.ZERO
var remote_ball_snapshot_valid := false
var remote_ball_hard_snap := false
var pending_lobby_action := ""
var pending_lobby_code := ""
var multiplayer_player_paint := Color.WHITE
var next_remote_hit_id := 1
var processed_remote_hit_ids: Dictionary = {}

var turf_material: StandardMaterial3D
var wall_material: StandardMaterial3D
var blue_material: StandardMaterial3D
var orange_material: StandardMaterial3D
var line_material: StandardMaterial3D


func _ready() -> void:
	_load_settings()
	_setup_input_map()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	multiplayer.peer_connected.connect(_on_lan_peer_connected)
	multiplayer.peer_disconnected.connect(_on_lan_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_lan_connected_to_server)
	multiplayer.connection_failed.connect(_on_lan_connection_failed)
	active_input_device = "gamepad" if not Input.get_connected_joypads().is_empty() else "keyboard"
	_setup_language()
	_apply_fullscreen()
	_build_loading_screen()
	_build_materials()
	_build_world()
	_build_arena()
	_build_players()
	_build_hud()
	lobby_relay = preload("res://scripts/lobby_relay.gd").new()
	lobby_relay.name = "LobbyRelay"
	lobby_relay.lobby_created.connect(_on_lobby_created)
	lobby_relay.lobby_joined.connect(_on_lobby_joined)
	lobby_relay.lobby_updated.connect(_on_lobby_updated)
	lobby_relay.lobby_error.connect(_on_lobby_error)
	lobby_relay.relay_connected.connect(_on_relay_connected)
	lobby_relay.match_started.connect(_on_private_match_started)
	lobby_relay.peer_state_received.connect(_on_peer_state_received)
	lobby_relay.peer_left.connect(_on_peer_left)
	lobby_relay.match_event_received.connect(_on_authoritative_match_event)
	lobby_relay.remote_ball_hit_requested.connect(_on_remote_ball_hit_requested)
	add_child(lobby_relay)
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	var hotkeys := preload("res://scripts/hotkeys.gd").new()
	hotkeys.game = self
	hotkeys.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hotkeys)
	for car in [player, opponent]:
		car.ball_hit.connect(_on_ball_hit.bind(0 if car == player else 1))
		car.ball_hit_requested.connect(_on_ball_hit_requested.bind(car))
	marker = MeshInstance3D.new()
	var marker_ring := TorusMesh.new()
	marker_ring.inner_radius = 0.9
	marker_ring.outer_radius = 1.1
	marker.mesh = marker_ring
	marker.material_override = _mat(Color(1.0, 0.95, 0.3), 0.0, 0.5, 2.0)
	add_child(marker)
	_build_main_menu()
	_build_end_menu()
	_build_pause_menu()
	_build_peer_left_dialog()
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
	if multiplayer_mode and game_started:
		multiplayer_sync_elapsed += delta
		if multiplayer_sync_elapsed >= 1.0 / 30.0:
			multiplayer_sync_elapsed = fmod(multiplayer_sync_elapsed, 1.0 / 30.0)
			_send_multiplayer_state()
		opponent.global_position = opponent.global_position.lerp(remote_car_position, 1.0 - exp(-18.0 * delta))
		opponent.rotation.y = lerp_angle(opponent.rotation.y, remote_car_yaw, 1.0 - exp(-18.0 * delta))
	if game_started and Input.is_action_just_pressed("ball_camera"):
		ball_cam = not ball_cam
	if tutorial_mode:
		_update_tutorial()
	if settings_root != null and settings_root.visible:
		controller_status_label.text = tr("CONTROLLER CONNECTED") if not Input.get_connected_joypads().is_empty() else tr("NO CONTROLLER DETECTED")
	if game_started and not tutorial_mode and (not multiplayer_mode or multiplayer_host) and match_seconds > 0.0 and kickoff_seconds <= 0.0 and not celebrating:
		match_seconds = maxf(0.0, match_seconds - delta)
	if message_seconds > 0.0:
		message_seconds -= delta
		if message_seconds <= 0.0:
			status_label.text = ""
	if game_started and kickoff_seconds > 0.0 and message_seconds <= 0.0 and match_seconds > 0.0:
		status_label.text = tr("KICKOFF  •  %d") % ceili(kickoff_seconds)
	elif status_label.text.begins_with(tr("KICKOFF  •  %d").get_slice(" ", 0)):
		status_label.text = ""
	if game_started and not tutorial_mode and (not multiplayer_mode or multiplayer_host) and match_seconds <= 0.0 and score_blue == score_orange and not overtime and not celebrating:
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
	var finished := game_started and not tutorial_mode and is_over() and not celebrating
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
	if multiplayer_mode and not multiplayer_host:
		player.kickoff_locked = kickoff_seconds > 0.0
		_reconcile_predicted_ball()
		ball.clamp_speed()
		return
	if tutorial_mode:
		player.kickoff_locked = false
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

	play_menu_button = _menu_button(home, "PLAY MATCH", true)
	play_menu_button.pressed.connect(_show_play_modes)
	var bot := _menu_button(home, "BOT")
	bot_button = bot
	bot.pressed.connect(_cycle_level.bind(bot))
	var length := _menu_button(home, "LENGTH")
	length_button = length
	length.pressed.connect(_cycle_length.bind(length))
	garage_menu_button = _menu_button(home, "GARAGE")
	garage_menu_button.pressed.connect(_show_page.bind(garage, [home, garage, help]))
	help_menu_button = _menu_button(home, "HOW TO PLAY")
	help_menu_button.pressed.connect(_start_tutorial)
	settings_button = _menu_button(home, "SETTINGS")
	settings_button.pressed.connect(_show_settings)
	quit_menu_button = _menu_button(home, "QUIT")
	quit_menu_button.pressed.connect(get_tree().quit)

	garage_heading = _label(garage, "PAINT YOUR CAR", Vector2.ZERO, Vector2(380, 30), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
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
	garage_back_button = _menu_button(garage, "BACK")
	garage_back_button.pressed.connect(_show_page.bind(home, [home, garage, help]))

	help_content = _label(help, "W / S   Drive and reverse\nA / D   Steer\nSPACE   Jump, press again to dodge\nSHIFT   Boost\nCTRL   Powerslide\nC   Ball cam\nESC   Pause\nR   Rematch after full time\n\nScore in the orange goal!", Vector2.ZERO, Vector2(380, 290), 19, Color(0.82, 0.9, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	help_back_button = _menu_button(help, "BACK")
	help_back_button.pressed.connect(_show_page.bind(home, [home, garage, help]))
	_build_settings_page(root, home)
	_build_play_modes(root, home)
	_build_tutorial_overlay()

	player.visual_root.scale = Vector3.ONE * 2.5
	player.set_physics_process(false)
	opponent.set_physics_process(false)
	menu_pages = [home, garage, help]
	_refresh_menu_text()
	_show_page(home, menu_pages)
	# The menu appears after loading, so focus the first button then.
	menu_layer.visibility_changed.connect(func():
		if menu_layer.visible:
			play_menu_button.grab_focus())


func _build_settings_page(parent: Control, home: Control) -> void:
	settings_root = Control.new()
	settings_root.name = "SettingsPage"
	settings_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_root.visible = false
	parent.add_child(settings_root)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.04, 0.42)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700.0, 590.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.065, 0.12, 0.98)
	panel_style.border_color = Color(0.12, 0.55, 0.88, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(14)
	panel_style.content_margin_left = 38.0
	panel_style.content_margin_right = 38.0
	panel_style.content_margin_top = 28.0
	panel_style.content_margin_bottom = 28.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	settings_title = _label(column, "SETTINGS", Vector2.ZERO, Vector2(680.0, 54.0), 38, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	settings_language_heading = _label(column, "LANGUAGE", Vector2.ZERO, Vector2(680.0, 30.0), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	var language_row := HBoxContainer.new()
	language_row.add_theme_constant_override("separation", 12)
	column.add_child(language_row)
	english_button = _menu_button(language_row, "ENGLISH")
	english_button.custom_minimum_size = Vector2(220.0, 48.0)
	english_button.pressed.connect(_set_language.bind("en"))
	turkish_button = _menu_button(language_row, "TURKISH")
	turkish_button.custom_minimum_size = Vector2(220.0, 48.0)
	turkish_button.pressed.connect(_set_language.bind("tr"))
	fullscreen_button = _menu_button(column, "FULLSCREEN")
	fullscreen_button.custom_minimum_size = Vector2(452.0, 48.0)
	fullscreen_button.pressed.connect(_toggle_fullscreen)
	var deadzone_row := HBoxContainer.new()
	deadzone_row.add_theme_constant_override("separation", 18)
	column.add_child(deadzone_row)
	deadzone_label = _label(deadzone_row, "STICK DEADZONE: 20%", Vector2.ZERO, Vector2(270.0, 34.0), 17, Color(0.82, 0.9, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	deadzone_slider = HSlider.new()
	deadzone_slider.min_value = 0.05
	deadzone_slider.max_value = 0.5
	deadzone_slider.step = 0.01
	deadzone_slider.value = controller_deadzone
	deadzone_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deadzone_slider.custom_minimum_size = Vector2(320.0, 30.0)
	deadzone_slider.value_changed.connect(_set_controller_deadzone)
	deadzone_row.add_child(deadzone_slider)
	settings_controller_heading = _label(column, "CONTROLLER", Vector2.ZERO, Vector2(680.0, 30.0), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	controller_status_label = _label(column, "NO CONTROLLER DETECTED", Vector2.ZERO, Vector2(680.0, 26.0), 16, Color(0.4, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	controller_help_label = _label(column, "LEFT STICK DRIVE/STEER  •  A JUMP  •  B BOOST  •  X POWERSLIDE  •  Y BALL CAM  •  START PAUSE", Vector2.ZERO, Vector2(680.0, 48.0), 15, Color(0.75, 0.84, 0.94), HORIZONTAL_ALIGNMENT_LEFT)
	controller_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_back_button = _menu_button(column, "BACK")
	settings_back_button.custom_minimum_size = Vector2(220.0, 48.0)
	settings_back_button.pressed.connect(func():
		settings_root.hide()
		_show_page(home, menu_pages))
	_refresh_settings_text()


func _show_settings() -> void:
	for page in menu_pages:
		page.hide()
	settings_root.show()
	_refresh_settings_text()
	english_button.grab_focus()


func _menu_page(root: Control) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.position = Vector2(64, 200)
	page.size = Vector2(380, 450)
	page.add_theme_constant_override("separation", 9)
	root.add_child(page)
	return page


func _menu_button(page: Control, text: String, primary := false) -> Button:
	var button := Button.new()
	button.add_to_group("menu_option_buttons")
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
	var action_hint := Label.new()
	action_hint.name = "ActionHint"
	action_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	action_hint.offset_left = -64.0
	action_hint.offset_right = -14.0
	action_hint.offset_top = -12.0
	action_hint.offset_bottom = 12.0
	action_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_hint.add_theme_font_size_override("font_size", 13)
	action_hint.add_theme_color_override("font_color", Color(0.65, 0.87, 1.0))
	action_hint.text = _controller_select_hint()
	button.add_child(action_hint)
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
	if multiplayer_mode and not multiplayer_host:
		team = 1 - team
	last_touch = team
	pending.append({"team": team, "time": 0.12, "before": _predict_goal()})
	sfx.play("hit", randf_range(0.85, 1.15))
	shake = maxf(shake, speed / 120.0)
	if tutorial_mode and team == 0 and tutorial_step == 3:
		_advance_tutorial()


func _on_ball_hit_requested(speed: float, change: Vector3, impact: Vector3, weight: float, car: CharacterBody3D) -> void:
	if not multiplayer_mode or multiplayer_host or car != player or kickoff_seconds > 0.0:
		return
	var hit := {
		"id": next_remote_hit_id,
		"speed": speed,
		"change": [change.x, change.y, change.z],
		"impact": [impact.x, impact.y, impact.z],
		"weight": weight
	}
	next_remote_hit_id += 1
	if lan_mode:
		rpc_id(1, "_lan_receive_ball_hit", hit)
	else:
		lobby_relay.send_ball_hit_request(hit)


func _send_multiplayer_state() -> void:
	if lan_mode:
		if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			return
	elif lobby_relay == null or not lobby_relay.connected:
		return
	multiplayer_snapshot_sequence = (multiplayer_snapshot_sequence + 1) % 65536
	var state: Array = [
		multiplayer_snapshot_sequence,
		player.global_position.x, player.global_position.y, player.global_position.z,
		player.rotation.y,
		player.velocity.x, player.velocity.y, player.velocity.z,
		score_blue, score_orange, last_touch, match_seconds, kickoff_seconds
	]
	if multiplayer_host:
		state.append_array([
			ball.global_position.x, ball.global_position.y, ball.global_position.z,
			ball.linear_velocity.x, ball.linear_velocity.y, ball.linear_velocity.z,
			ball.angular_velocity.x, ball.angular_velocity.y, ball.angular_velocity.z
		])
	if lan_mode:
		rpc("_lan_receive_state", state, multiplayer_host)
	else:
		lobby_relay.send_game_state(state)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _lan_receive_state(state: Array, state_from_host: bool) -> void:
	_on_peer_state_received(state, state_from_host)


@rpc("any_peer", "call_remote", "reliable", 0)
func _lan_receive_ball_hit(hit: Dictionary) -> void:
	_on_remote_ball_hit_requested(hit)


func _on_remote_ball_hit_requested(hit: Dictionary) -> void:
	if not multiplayer_mode or not multiplayer_host:
		return
	var hit_id := int(hit.get("id", -1))
	if hit_id >= 0 and processed_remote_hit_ids.has(hit_id):
		return
	if kickoff_seconds > 0.0 or celebrating:
		if hit_id >= 0:
			processed_remote_hit_ids[hit_id] = true
		return
	var raw_change: Variant = hit.get("change", [])
	var raw_impact: Variant = hit.get("impact", [])
	if not raw_change is Array or not raw_impact is Array:
		return
	var change_values: Array = raw_change
	var impact_values: Array = raw_impact
	if change_values.size() != 3 or impact_values.size() != 3:
		return
	var change := Vector3(float(change_values[0]), float(change_values[1]), float(change_values[2])).limit_length(24.0)
	var impact := Vector3(float(impact_values[0]), float(impact_values[1]), float(impact_values[2]))
	var weight := clampf(float(hit.get("weight", 1.0)), 0.1, 3.0)
	var speed := clampf(float(hit.get("speed", 0.0)), 0.0, 50.0)
	ball.queue_hit(change, opponent, impact, weight)
	_on_ball_hit(speed, 1)
	if hit_id >= 0:
		processed_remote_hit_ids[hit_id] = true
	if processed_remote_hit_ids.size() > 128:
		processed_remote_hit_ids.erase(processed_remote_hit_ids.keys()[0])


func _on_peer_state_received(state: Array, state_from_host: bool) -> void:
	if not multiplayer_mode or state.size() < 13:
		return
	var sequence := int(state[0])
	if sequence == last_remote_snapshot_sequence or (last_remote_snapshot_sequence >= 0 and not _snapshot_sequence_is_newer(sequence, last_remote_snapshot_sequence)):
		return
	last_remote_snapshot_sequence = sequence
	remote_car_position = Vector3(float(state[1]), float(state[2]), float(state[3]))
	remote_car_yaw = float(state[4])
	remote_car_velocity = Vector3(float(state[5]), float(state[6]), float(state[7]))
	if multiplayer_host:
		opponent.velocity = remote_car_velocity
	if not multiplayer_host and state_from_host and state.size() >= 22:
		remote_ball_position = Vector3(float(state[13]), float(state[14]), float(state[15]))
		var error := remote_ball_position - ball.global_position
		if not remote_ball_snapshot_valid or error.length() > 5.0 or (kickoff_seconds <= 0.0 and float(state[12]) > 0.0):
			remote_ball_hard_snap = true
		remote_ball_snapshot_valid = true
		remote_ball_velocity = Vector3(float(state[16]), float(state[17]), float(state[18]))
		remote_ball_angular_velocity = Vector3(float(state[19]), float(state[20]), float(state[21]))
	if not multiplayer_host:
		score_blue = int(state[8])
		score_orange = int(state[9])
		match_seconds = float(state[11])
		var previous_kickoff := kickoff_seconds
		kickoff_seconds = float(state[12])
		if previous_kickoff <= 0.0 and kickoff_seconds > 0.0:
			player.reset_car()
			_settle_car_on_floor(player)
		player.kickoff_locked = kickoff_seconds > 0.0
	last_touch = int(state[10])


func _snapshot_sequence_is_newer(candidate: int, previous: int) -> bool:
	return ((candidate - previous + 65536) % 65536) < 32768


func _reconcile_predicted_ball() -> void:
	if not remote_ball_snapshot_valid:
		return
	if remote_ball_hard_snap:
		ball.global_position = remote_ball_position
		ball.linear_velocity = remote_ball_velocity
		ball.angular_velocity = remote_ball_angular_velocity
		ball.clear_pending_hits()
		remote_ball_hard_snap = false
		return
	var error := remote_ball_position - ball.global_position
	ball.global_position += error * 0.08
	ball.linear_velocity = ball.linear_velocity.lerp(remote_ball_velocity, 0.08)
	ball.angular_velocity = ball.angular_velocity.lerp(remote_ball_angular_velocity, 0.06)


func _on_authoritative_match_event(event: Dictionary) -> void:
	if not multiplayer_mode or multiplayer_host or str(event.get("type", "")) != "goal":
		return
	var sign_z := float(event.get("sign_z", 0.0))
	if is_zero_approx(sign_z):
		return
	score_blue = int(event.get("score_blue", score_blue))
	score_orange = int(event.get("score_orange", score_orange))
	var scorer_text := "GOAL!  ORANGE SCORES" if sign_z > 0.0 else "GOAL!  BLUE SCORES"
	status_label.text = tr(scorer_text)
	message_seconds = 2.4
	last_touch = -1
	_play_goal_effect(sign_z)
	sfx.play("goal")
	shake = 0.7


@rpc("authority", "call_remote", "reliable", 0)
func _lan_goal_event(event: Dictionary) -> void:
	_on_authoritative_match_event(event)


func _start_match(is_multiplayer: bool = false, is_host: bool = true) -> void:
	multiplayer_mode = is_multiplayer
	multiplayer_host = is_host
	multiplayer_sync_elapsed = 0.0
	multiplayer_snapshot_sequence = 0
	last_remote_snapshot_sequence = -1
	next_remote_hit_id = 1
	processed_remote_hit_ids.clear()
	remote_ball_snapshot_valid = false
	remote_ball_hard_snap = false
	if multiplayer_mode:
		multiplayer_player_paint = player.paint
	tutorial_mode = false
	tutorial_layer.hide()
	match_seconds = match_length
	opponent.skill_speed = LEVELS[level][1]
	opponent.skill_lead = LEVELS[level][2]
	game_started = true
	menu_layer.hide()
	hud_layer.show()
	score_label.show()
	timer_label.show()
	player.visual_root.scale = Vector3.ONE
	player.set_physics_process(not multiplayer_mode)
	player.send_hits_over_network = multiplayer_mode and not multiplayer_host
	opponent.send_hits_over_network = false
	if multiplayer_mode:
		var own_spawn := Vector3(0.0, 0.05, 12.0 if multiplayer_host else -12.0)
		player.global_position = own_spawn
		player.rotation.y = 0.0 if multiplayer_host else PI
		player.spawn_position = own_spawn
		player.spawn_yaw = player.rotation.y
		player.velocity = Vector3.ZERO
		_settle_car_on_floor(player)
		player.set_paint(Color(0.03, 0.48, 1.0) if multiplayer_host else Color(1.0, 0.27, 0.055))
		opponent.global_position = Vector3(0.0, 0.05, -12.0 if multiplayer_host else 12.0)
		opponent.rotation.y = PI if multiplayer_host else 0.0
		opponent.spawn_position = opponent.global_position
		opponent.spawn_yaw = opponent.rotation.y
		opponent.velocity = Vector3.ZERO
		_settle_car_on_floor(opponent)
		opponent.set_paint(Color(1.0, 0.27, 0.055) if multiplayer_host else Color(0.03, 0.48, 1.0))
		opponent.bot_controlled = false
		opponent.visible = true
		opponent.collision_layer = 4
		opponent.collision_mask = 1 | 4
		opponent.set_physics_process(false)
		remote_car_position = opponent.global_position
		remote_car_yaw = opponent.rotation.y
	else:
		opponent.bot_controlled = true
		opponent.visible = true
		opponent.collision_layer = 4
		opponent.collision_mask = 1 | 4
		opponent.set_physics_process(true)
	ball.freeze = false
	ball.collision_layer = 0 if multiplayer_mode and not multiplayer_host else 2
	ball.collision_mask = 1 # world only; validated car hits use the batched hit path
	_reset_kickoff()
	player.velocity = Vector3.ZERO
	opponent.velocity = Vector3.ZERO
	_settle_car_on_floor(player)
	_settle_car_on_floor(opponent)
	if multiplayer_mode:
		await get_tree().physics_frame
		player.velocity = Vector3.ZERO
		_settle_car_on_floor(player)
		player.set_physics_process(true)


func _settle_car_on_floor(car: CharacterBody3D) -> void:
	car.global_position.y = maxf(car.global_position.y, 0.05)
	car.velocity = Vector3.ZERO
	car.force_update_transform()
	car.apply_floor_snap()


func _build_tutorial_overlay() -> void:
	tutorial_layer = CanvasLayer.new()
	tutorial_layer.layer = 12
	tutorial_layer.visible = false
	add_child(tutorial_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_layer.add_child(root)
	var panel := PanelContainer.new()
	panel.position = Vector2(330.0, 105.0)
	panel.size = Vector2(620.0, 170.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.04, 0.085, 0.9)
	panel_style.border_color = Color(0.12, 0.55, 0.88, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 22.0
	panel_style.content_margin_right = 22.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	tutorial_title = _label(column, "TUTORIAL", Vector2.ZERO, Vector2(570.0, 34.0), 24, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	tutorial_instruction = _label(column, "", Vector2.ZERO, Vector2(570.0, 54.0), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	tutorial_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_progress = _label(column, "", Vector2.ZERO, Vector2(570.0, 24.0), 13, Color(0.62, 0.78, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	tutorial_exit_button = _menu_button(column, "EXIT TUTORIAL")
	tutorial_exit_button.custom_minimum_size = Vector2(250.0, 40.0)
	tutorial_exit_button.pressed.connect(_return_to_menu)


func _start_tutorial() -> void:
	tutorial_mode = true
	tutorial_step = 0
	game_started = true
	menu_layer.hide()
	end_layer.hide()
	hud_layer.show()
	score_label.hide()
	timer_label.hide()
	tutorial_layer.show()
	player.reset_car()
	player.position = Vector3(0.0, 0.0, 9.0)
	player.rotation.y = 0.0
	player.visual_root.scale = Vector3.ONE
	player.kickoff_locked = false
	player.set_physics_process(true)
	opponent.set_physics_process(false)
	opponent.visible = false
	opponent.collision_layer = 0
	opponent.collision_mask = 0
	ball.freeze = false
	ball.global_position = Vector3(0.0, BALL_RADIUS + 0.05, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	kickoff_seconds = 0.0
	match_seconds = match_length
	_refresh_tutorial_text()


func _update_tutorial() -> void:
	if tutorial_step == 0 and (Input.is_action_pressed("drive_forward") or Input.is_action_pressed("drive_reverse")):
		_advance_tutorial()
	elif tutorial_step == 1 and Input.is_action_pressed("boost"):
		_advance_tutorial()
	elif tutorial_step == 2 and Input.is_action_just_pressed("jump"):
		_advance_tutorial()


func _advance_tutorial() -> void:
	tutorial_step = mini(tutorial_step + 1, 4)
	_refresh_tutorial_text()


func _refresh_tutorial_text() -> void:
	if tutorial_title == null:
		return
	var device_name := "CONTROLLER" if active_input_device == "gamepad" else "KEYBOARD"
	tutorial_title.text = _tutorial_text("TUTORIAL") + "  •  " + _tutorial_text(device_name)
	var progress_text: String
	if tutorial_step >= 4:
		tutorial_instruction.text = _tutorial_text("TUTORIAL_COMPLETE_INSTRUCTION")
		progress_text = _tutorial_text("TUTORIAL_COMPLETE")
	else:
		var step_key := "TUTORIAL_STEP_%d_%s" % [tutorial_step + 1, "GAMEPAD" if active_input_device == "gamepad" else "KEYBOARD"]
		tutorial_instruction.text = _tutorial_text(step_key)
		if active_input_device == "gamepad" and tutorial_step == 1:
			tutorial_instruction.text %= _tutorial_face_button("boost")
		elif active_input_device == "gamepad" and tutorial_step == 2:
			tutorial_instruction.text %= _tutorial_face_button("jump")
		progress_text = _tutorial_text("TUTORIAL_STEP_COUNT") % [tutorial_step + 1, 4]
	tutorial_progress.text = progress_text
	tutorial_exit_button.text = _tutorial_text("EXIT_TUTORIAL") + "  •  " + _controller_cancel_hint() + " / ESC"


func _tutorial_text(key: String) -> String:
	if TranslationServer.get_locale().begins_with("tr"):
		return tr(key)
	return str(TUTORIAL_ENGLISH.get(key, key))


func _controller_cancel_hint() -> String:
	return "BACK"


func _tutorial_face_button(action: String) -> String:
	var devices := Input.get_connected_joypads()
	var is_playstation := false
	if not devices.is_empty():
		var controller_name := Input.get_joy_name(devices[0]).to_lower()
		is_playstation = "playstation" in controller_name or "dualshock" in controller_name or "dualsense" in controller_name or "sony" in controller_name
	if action == "jump":
		return "×" if is_playstation else "A"
	return "○" if is_playstation else "B"


func _build_peer_left_dialog() -> void:
	peer_left_layer = CanvasLayer.new()
	peer_left_layer.name = "PeerLeftDialog"
	peer_left_layer.layer = 25
	peer_left_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	peer_left_layer.visible = false
	add_child(peer_left_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.04, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	peer_left_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 260.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.065, 0.12, 0.99)
	style.border_color = Color(1.0, 0.4, 0.25, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 30.0
	style.content_margin_right = 30.0
	style.content_margin_top = 26.0
	style.content_margin_bottom = 26.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	peer_left_message = _label(column, "OTHER PLAYER LEFT", Vector2.ZERO, Vector2(470.0, 70.0), 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var return_button := _menu_button(column, "MAIN MENU", true)
	return_button.custom_minimum_size = Vector2(470.0, 54.0)
	return_button.pressed.connect(func():
		peer_left_layer.hide()
		_return_to_menu())


func _on_peer_left() -> void:
	if queue_active:
		_cancel_queue()
		queue_status_label.text = tr("OPPONENT LEFT — SEARCH AGAIN")
		return
	if not multiplayer_mode or not game_started:
		return
	game_started = false
	multiplayer_mode = false
	player.kickoff_locked = true
	player.set_physics_process(false)
	opponent.set_physics_process(false)
	hud_layer.hide()
	if pause_layer != null:
		pause_layer.hide()
	get_tree().paused = false
	peer_left_message.text = tr("OTHER PLAYER LEFT")
	peer_left_layer.show()
	for child in peer_left_layer.get_children():
		for nested in child.get_children():
			for panel_child in nested.get_children():
				for button in panel_child.get_children():
					if button is Button:
						button.grab_focus()
						return


func _build_pause_menu() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.name = "PauseMenu"
	pause_layer.layer = 20
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_layer.visible = false
	add_child(pause_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.04, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480.0, 360.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.065, 0.12, 0.99)
	panel_style.border_color = Color(0.12, 0.55, 0.88, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(14)
	panel_style.content_margin_left = 34.0
	panel_style.content_margin_right = 34.0
	panel_style.content_margin_top = 28.0
	panel_style.content_margin_bottom = 28.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_label(column, "PAUSED", Vector2.ZERO, Vector2(400.0, 58.0), 38, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	pause_resume_button = _menu_button(column, "RESUME", true)
	pause_resume_button.pressed.connect(resume_game)
	var main_menu_button := _menu_button(column, "MAIN MENU")
	main_menu_button.pressed.connect(_return_to_menu)
	var quit_button := _menu_button(column, "QUIT GAME")
	quit_button.pressed.connect(get_tree().quit)


func toggle_pause_menu() -> void:
	if pause_layer == null or not game_started or is_over():
		return
	if get_tree().paused:
		resume_game()
		return
	get_tree().paused = true
	pause_layer.show()
	pause_resume_button.grab_focus()
	for key in ["engine", "boost"]:
		sfx.loop(key, false)


func resume_game() -> void:
	pause_layer.hide()
	get_tree().paused = false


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
	get_tree().paused = false
	lan_mode = false
	lan_host = false
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if lobby_relay != null:
		lobby_relay.leave_lobby()
	if pause_layer != null:
		pause_layer.hide()
	game_started = false
	tutorial_mode = false
	multiplayer_mode = false
	multiplayer_host = false
	player.send_hits_over_network = false
	end_layer.hide()
	hud_layer.hide()
	tutorial_layer.hide()
	rematch() # clears score, stats and positions
	overtime = false
	pending.clear()
	popup_seconds = 0.0
	shake = 0.0
	camera.fov = 76.0
	ball.freeze = true
	opponent.visible = true
	opponent.collision_layer = 4
	opponent.collision_mask = 1 | 4
	opponent.bot_controlled = true
	player.spawn_position = Vector3(0.0, 0.0, 12.0)
	player.spawn_yaw = 0.0
	opponent.spawn_position = Vector3(0.0, 0.0, -12.0)
	opponent.spawn_yaw = PI
	player.reset_car()
	opponent.reset_car()
	if multiplayer_player_paint != Color.WHITE:
		player.set_paint(multiplayer_player_paint)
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
	if multiplayer_mode and multiplayer_host:
		var goal_event := {
			"type": "goal",
			"sign_z": sign_z,
			"score_blue": score_blue,
			"score_orange": score_orange
		}
		if lan_mode:
			_lan_goal_event.rpc(goal_event)
		elif lobby_relay != null:
			lobby_relay.send_match_event(goal_event)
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
	ball.clear_pending_hits()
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
	if not game_started or tutorial_mode or (multiplayer_mode and not multiplayer_host) or ball == null or celebrating or kickoff_seconds > 0.0 or is_over():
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
	var locale := preferred_language
	if locale.is_empty():
		locale = "tr" if OS.get_locale_language() == "tr" else "en"
	TranslationServer.set_locale(locale)


func _load_settings() -> void:
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	preferred_language = str(config.get_value("game", "language", ""))
	fullscreen_enabled = bool(config.get_value("display", "fullscreen", false))
	controller_deadzone = clampf(float(config.get_value("controller", "deadzone", 0.2)), 0.05, 0.5)


func _setup_input_map() -> void:
	var forward_key := InputEventKey.new()
	forward_key.keycode = KEY_W
	var forward_axis := InputEventJoypadMotion.new()
	forward_axis.axis = JOY_AXIS_LEFT_Y
	forward_axis.axis_value = -1.0
	_ensure_input_action("drive_forward", [forward_key, forward_axis], controller_deadzone)
	var reverse_key := InputEventKey.new()
	reverse_key.keycode = KEY_S
	var reverse_axis := InputEventJoypadMotion.new()
	reverse_axis.axis = JOY_AXIS_LEFT_Y
	reverse_axis.axis_value = 1.0
	_ensure_input_action("drive_reverse", [reverse_key, reverse_axis], controller_deadzone)
	var left_key := InputEventKey.new()
	left_key.keycode = KEY_A
	var left_axis := InputEventJoypadMotion.new()
	left_axis.axis = JOY_AXIS_LEFT_X
	left_axis.axis_value = -1.0
	_ensure_input_action("steer_left", [left_key, left_axis], controller_deadzone)
	var right_key := InputEventKey.new()
	right_key.keycode = KEY_D
	var right_axis := InputEventJoypadMotion.new()
	right_axis.axis = JOY_AXIS_LEFT_X
	right_axis.axis_value = 1.0
	_ensure_input_action("steer_right", [right_key, right_axis], controller_deadzone)
	var jump_key := InputEventKey.new()
	jump_key.keycode = KEY_SPACE
	var jump_button := InputEventJoypadButton.new()
	jump_button.button_index = JOY_BUTTON_A
	_ensure_input_action("jump", [jump_key, jump_button])
	var boost_key := InputEventKey.new()
	boost_key.keycode = KEY_SHIFT
	var boost_button := InputEventJoypadButton.new()
	boost_button.button_index = JOY_BUTTON_B
	_ensure_input_action("boost", [boost_key, boost_button])
	var slide_key := InputEventKey.new()
	slide_key.keycode = KEY_CTRL
	var slide_button := InputEventJoypadButton.new()
	slide_button.button_index = JOY_BUTTON_X
	_ensure_input_action("powerslide", [slide_key, slide_button])
	var camera_key := InputEventKey.new()
	camera_key.keycode = KEY_C
	var camera_button := InputEventJoypadButton.new()
	camera_button.button_index = JOY_BUTTON_Y
	_ensure_input_action("ball_camera", [camera_key, camera_button])
	var accept_button := InputEventJoypadButton.new()
	accept_button.button_index = JOY_BUTTON_A
	_ensure_action_event("ui_accept", accept_button)
	var cancel_button := InputEventJoypadButton.new()
	cancel_button.button_index = JOY_BUTTON_B
	_ensure_action_event("ui_cancel", cancel_button)
	var cancel_key := InputEventKey.new()
	cancel_key.keycode = KEY_ESCAPE
	_ensure_action_event("ui_cancel", cancel_key)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		active_input_device = "gamepad"
		_refresh_tutorial_text()
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		active_input_device = "gamepad"
		_refresh_tutorial_text()
	elif event is InputEventKey and event.pressed and not event.echo:
		active_input_device = "keyboard"
		_refresh_tutorial_text()


func _ensure_action_event(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _controller_select_hint() -> String:
	var devices := Input.get_connected_joypads()
	if devices.is_empty():
		return "[ENTER]"
	var controller_name := Input.get_joy_name(devices[0]).to_lower()
	if "playstation" in controller_name or "dualshock" in controller_name or "dualsense" in controller_name or "sony" in controller_name:
		return "[X]"
	return "[A]"


func _refresh_action_hints() -> void:
	var hint := _controller_select_hint()
	for button in get_tree().get_nodes_in_group("menu_option_buttons"):
		var action_hint := button.get_node_or_null("ActionHint") as Label
		if action_hint != null:
			action_hint.text = hint


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_refresh_action_hints()
	if not Input.get_connected_joypads().is_empty() and active_input_device == "keyboard":
		active_input_device = "gamepad"
	_refresh_tutorial_text()
	if settings_root != null and settings_root.visible:
		_refresh_settings_text()


func _unhandled_input(event: InputEvent) -> void:
	if game_started or not menu_layer.visible:
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings_root.visible:
		settings_root.hide()
		_show_page(menu_pages[0], menu_pages)
	elif menu_pages[1].visible or menu_pages[2].visible:
		_show_page(menu_pages[0], menu_pages)


func _ensure_input_action(action: String, events: Array, deadzone: float = 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	if InputMap.action_get_events(action).is_empty():
		for event in events:
			InputMap.action_add_event(action, event)
	InputMap.action_set_deadzone(action, deadzone)


func _set_language(locale: String) -> void:
	preferred_language = locale
	TranslationServer.set_locale(locale)
	_save_settings()
	_refresh_menu_text()
	_refresh_settings_text()


func _toggle_fullscreen() -> void:
	fullscreen_enabled = not fullscreen_enabled
	call_deferred("_apply_fullscreen")
	_save_settings()
	_refresh_settings_text()


func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED)


func _set_controller_deadzone(value: float) -> void:
	controller_deadzone = value
	for action in ["drive_forward", "drive_reverse", "steer_left", "steer_right"]:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, controller_deadzone)
	_save_settings()
	_refresh_settings_text()


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "language", preferred_language)
	config.set_value("display", "fullscreen", fullscreen_enabled)
	config.set_value("controller", "deadzone", controller_deadzone)
	config.save("user://settings.cfg")


func _refresh_settings_text() -> void:
	if settings_root == null:
		return
	settings_title.text = tr("SETTINGS")
	settings_language_heading.text = tr("LANGUAGE")
	english_button.text = tr("ENGLISH")
	turkish_button.text = tr("TURKISH")
	fullscreen_button.text = tr("FULLSCREEN") + ": " + (tr("ON") if fullscreen_enabled else tr("OFF"))
	deadzone_label.text = tr("STICK DEADZONE: %d%%") % roundi(controller_deadzone * 100.0)
	settings_controller_heading.text = tr("CONTROLLER")
	controller_status_label.text = tr("CONTROLLER CONNECTED") if not Input.get_connected_joypads().is_empty() else tr("NO CONTROLLER DETECTED")
	controller_help_label.text = tr("LEFT STICK DRIVE/STEER  •  A JUMP  •  B BOOST  •  X POWERSLIDE  •  Y BALL CAM  •  START PAUSE")
	settings_back_button.text = tr("BACK")


func _refresh_menu_text() -> void:
	bot_button.text = tr("BOT   <  %s  >") % tr(LEVELS[level][0])
	length_button.text = tr("LENGTH   <  %d MIN  >") % int(match_length / 60.0)
	play_menu_button.text = tr("PLAY MATCH")
	garage_menu_button.text = tr("GARAGE")
	help_menu_button.text = tr("HOW TO PLAY")
	settings_button.text = tr("SETTINGS")
	quit_menu_button.text = tr("QUIT")
	garage_heading.text = tr("PAINT YOUR CAR")
	paint_picker.text = tr("CUSTOM COLOR")
	garage_back_button.text = tr("BACK")
	help_back_button.text = tr("BACK")
	help_content.text = tr("W / S   Drive and reverse\nA / D   Steer\nSPACE   Jump, press again to dodge\nSHIFT   Boost\nCTRL   Powerslide\nC   Ball cam\nESC   Pause\nR   Rematch after full time\n\nScore in the orange goal!")
	_refresh_settings_text()


func _build_play_modes(parent: Control, home: Control) -> void:
	play_modes_root = Control.new()
	play_modes_root.name = "PlayModes"
	play_modes_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_modes_root.visible = false
	play_modes_root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(play_modes_root)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.04, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_modes_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_modes_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520.0, 390.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.065, 0.12, 0.99)
	style.border_color = Color(0.12, 0.55, 0.88, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	style.content_margin_top = 28.0
	style.content_margin_bottom = 28.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_label(column, "PLAY", Vector2.ZERO, Vector2(450.0, 52.0), 34, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	queue_button = _menu_button(column, "1V1 QUEUE", true)
	queue_button.custom_minimum_size = Vector2(452.0, 54.0)
	queue_button.pressed.connect(_start_queue)
	queue_status_label = _label(column, "", Vector2.ZERO, Vector2(452.0, 28.0), 15, Color(0.72, 0.88, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	var private_button := _menu_button(column, "PRIVATE MATCH")
	private_button.custom_minimum_size = Vector2(452.0, 54.0)
	private_button.pressed.connect(_show_private_match)
	var bot_button := _menu_button(column, "PLAY WITH BOT")
	bot_button.custom_minimum_size = Vector2(452.0, 54.0)
	bot_button.pressed.connect(_start_match)
	var back_button := _menu_button(column, "BACK")
	back_button.custom_minimum_size = Vector2(452.0, 54.0)
	back_button.pressed.connect(func():
		_cancel_queue()
		play_modes_root.hide()
		_show_page(home, menu_pages))

	private_match_root = Control.new()
	private_match_root.name = "PrivateMatch"
	private_match_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	private_match_root.visible = false
	private_match_root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(private_match_root)
	var private_shade := ColorRect.new()
	private_shade.color = Color(0.005, 0.015, 0.04, 0.68)
	private_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	private_match_root.add_child(private_shade)
	var private_center := CenterContainer.new()
	private_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	private_match_root.add_child(private_center)
	var private_panel := PanelContainer.new()
	private_panel.custom_minimum_size = Vector2(560.0, 620.0)
	private_panel.add_theme_stylebox_override("panel", style)
	private_center.add_child(private_panel)
	var private_scroll := ScrollContainer.new()
	private_scroll.custom_minimum_size = Vector2(500.0, 560.0)
	private_panel.add_child(private_scroll)
	var private_column := VBoxContainer.new()
	private_column.add_theme_constant_override("separation", 10)
	private_scroll.add_child(private_column)
	_label(private_column, "PRIVATE MATCH", Vector2.ZERO, Vector2(490.0, 48.0), 30, Color(0.55, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_label(private_column, "LAN • LOCAL NETWORK", Vector2.ZERO, Vector2(492.0, 24.0), 14, Color(0.4, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	lan_ip_field = LineEdit.new()
	lan_ip_field.placeholder_text = "Host IP (e.g. 192.168.1.20)"
	lan_ip_field.text = "127.0.0.1"
	lan_ip_field.custom_minimum_size = Vector2(492.0, 40.0)
	private_column.add_child(lan_ip_field)
	var lan_buttons := HBoxContainer.new()
	lan_buttons.add_theme_constant_override("separation", 10)
	private_column.add_child(lan_buttons)
	var lan_host_button := _menu_button(lan_buttons, "HOST LAN")
	lan_host_button.custom_minimum_size = Vector2(238.0, 42.0)
	lan_host_button.pressed.connect(_host_lan_match)
	var lan_join_button := _menu_button(lan_buttons, "JOIN LAN")
	lan_join_button.custom_minimum_size = Vector2(238.0, 42.0)
	lan_join_button.pressed.connect(_join_lan_match)
	lan_status_label = _label(private_column, "", Vector2.ZERO, Vector2(492.0, 24.0), 14, Color(0.72, 0.88, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	var create_button := _menu_button(private_column, "CREATE LOBBY")
	create_button.custom_minimum_size = Vector2(492.0, 48.0)
	create_button.pressed.connect(_create_private_lobby)
	lobby_code_label = _label(private_column, "", Vector2.ZERO, Vector2(492.0, 58.0), 34, Color(1.0, 0.82, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	lobby_status_label = _label(private_column, "", Vector2.ZERO, Vector2(492.0, 30.0), 16, Color(0.72, 0.88, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	var join_title := _label(private_column, "JOIN WITH CODE", Vector2.ZERO, Vector2(492.0, 26.0), 14, Color(0.72, 0.88, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	lobby_join_field = LineEdit.new()
	lobby_join_field.placeholder_text = "ABC234XY"
	lobby_join_field.max_length = 8
	lobby_join_field.custom_minimum_size = Vector2(492.0, 46.0)
	private_column.add_child(lobby_join_field)
	lobby_join_button = _menu_button(private_column, "JOIN")
	lobby_join_button.custom_minimum_size = Vector2(492.0, 46.0)
	lobby_join_button.pressed.connect(_join_private_lobby)
	lobby_start_button = _menu_button(private_column, "START MATCH")
	lobby_start_button.custom_minimum_size = Vector2(492.0, 46.0)
	lobby_start_button.disabled = true
	lobby_start_button.pressed.connect(_start_private_lobby_match)
	var private_back_button := _menu_button(private_column, "BACK")
	private_back_button.custom_minimum_size = Vector2(492.0, 46.0)
	private_back_button.pressed.connect(func():
		lan_mode = false
		lan_host = false
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		if lobby_relay != null:
			lobby_relay.leave_lobby()
		private_match_root.hide()
		play_modes_root.show()
		lobby_code_label.text = ""
		lobby_status_label.text = ""
		lobby_start_button.disabled = true)


func _show_play_modes() -> void:
	for page in menu_pages:
		page.hide()
	if private_match_root != null:
		private_match_root.hide()
	play_modes_root.show()
	for child in play_modes_root.get_children():
		if child is CenterContainer:
			for panel in child.get_children():
				for column in panel.get_children():
					for control in column.get_children():
						if control is Button:
							control.grab_focus()
							break


func _show_private_match() -> void:
	play_modes_root.hide()
	private_match_root.show()
	lobby_join_field.grab_focus()


func _start_queue() -> void:
	if lobby_relay == null or queue_active:
		return
	queue_active = true
	queue_button.disabled = true
	queue_button.text = tr("SEARCHING FOR 1V1...")
	queue_status_label.text = tr("WAITING FOR OPPONENT...")
	lobby_relay.configure(_relay_url())
	pending_lobby_action = "queue"
	lobby_relay.connect_relay()
	private_lobby_host = false
	lobby_status_label.text = tr("SEARCHING FOR 1V1...")


func _create_private_lobby() -> void:
	private_lobby_host = true
	lobby_code_label.text = ""
	lobby_status_label.text = tr("CONNECTING...")
	lobby_relay.configure(_relay_url())
	pending_lobby_action = "create"
	lobby_relay.connect_relay()


func _join_private_lobby() -> void:
	var code := lobby_join_field.text.strip_edges().to_upper()
	if code.length() != 8:
		lobby_status_label.text = tr("ENTER AN 8-CHARACTER CODE")
		return
	private_lobby_host = false
	lobby_status_label.text = tr("JOINING...")
	lobby_relay.configure(_relay_url())
	pending_lobby_action = "join"
	pending_lobby_code = code
	lobby_relay.connect_relay()


func _on_relay_connected() -> void:
	match pending_lobby_action:
		"create":
			lobby_relay.create_lobby()
		"join":
			lobby_relay.join_lobby(pending_lobby_code)
		"queue":
			lobby_relay.send_queue_request()
	pending_lobby_action = ""


func _cancel_queue() -> void:
	queue_active = false
	queue_button.disabled = false
	queue_button.text = tr("1V1 QUEUE")
	queue_status_label.text = ""
	if lobby_relay != null:
		lobby_relay.leave_lobby()


func _start_private_lobby_match() -> void:
	if lan_mode:
		if not lan_host or multiplayer.get_peers().is_empty():
			lan_status_label.text = tr("WAITING FOR PLAYER...")
			return
		_lan_begin_match.rpc()
		_start_match(true, true)
		return
	if lobby_relay != null:
		lobby_relay.start_match()


func _host_lan_match() -> void:
	lan_peer = ENetMultiplayerPeer.new()
	var error := lan_peer.create_server(27015, 1)
	if error != OK:
		lan_status_label.text = tr("LAN HOST FAILED")
		return
	multiplayer.multiplayer_peer = lan_peer
	lan_mode = true
	lan_host = true
	lobby_player_count = 1
	lobby_start_button.disabled = true
	lobby_status_label.text = tr("LAN • WAITING FOR PLAYER")
	var local_address := "127.0.0.1"
	for address in IP.get_local_addresses():
		if address.contains(".") and not address.begins_with("127."):
			local_address = address
			break
	lan_status_label.text = tr("LAN HOST READY • %s:27015") % local_address


func _join_lan_match() -> void:
	var address := lan_ip_field.text.strip_edges()
	if address.is_empty():
		lan_status_label.text = tr("ENTER HOST IP")
		return
	lan_peer = ENetMultiplayerPeer.new()
	var error := lan_peer.create_client(address, 27015)
	if error != OK:
		lan_status_label.text = tr("LAN JOIN FAILED")
		return
	multiplayer.multiplayer_peer = lan_peer
	lan_mode = true
	lan_host = false
	lan_status_label.text = tr("CONNECTING TO LAN...")


func _on_lan_peer_connected(_peer_id: int) -> void:
	if not lan_mode:
		return
	if lan_host:
		lobby_player_count = 2
		lobby_status_label.text = tr("PLAYERS: 2 / 2")
		lobby_start_button.disabled = false
		lan_status_label.text = tr("PLAYER CONNECTED • HOST CAN START")
	else:
		lan_status_label.text = tr("CONNECTED • WAITING FOR HOST")


func _on_lan_connected_to_server() -> void:
	if lan_mode:
		lan_status_label.text = tr("CONNECTED • WAITING FOR HOST")


func _on_lan_connection_failed() -> void:
	if lan_mode:
		lan_status_label.text = tr("LAN CONNECTION FAILED")
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		lan_peer = null
		lan_mode = false


func _on_lan_peer_disconnected(_peer_id: int) -> void:
	if lan_mode:
		if not game_started:
			lan_status_label.text = tr("PLAYER DISCONNECTED")
			lobby_start_button.disabled = true
			return
		_on_peer_left()


@rpc("authority", "call_remote", "reliable", 0)
func _lan_begin_match() -> void:
	_start_match(true, false)


func _on_lobby_created(code: String) -> void:
	lobby_code_label.text = code
	lobby_status_label.text = tr("WAITING FOR PLAYER...")
	lobby_start_button.disabled = true


func _on_lobby_joined(_code: String) -> void:
	lobby_status_label.text = tr("CONNECTED TO LOBBY")
	lobby_start_button.disabled = true


func _on_lobby_updated(player_count: int) -> void:
	lobby_player_count = player_count
	lobby_status_label.text = tr("PLAYERS: %d / 2") % player_count
	lobby_start_button.disabled = not private_lobby_host or player_count < 2
	if queue_active:
		queue_status_label.text = tr("WAITING FOR OPPONENT...") if player_count < 2 else tr("OPPONENT FOUND! CONNECTING...")


func _on_lobby_error(message: String) -> void:
	lobby_status_label.text = message
	lobby_start_button.disabled = true
	if queue_active:
		queue_active = false
		queue_button.disabled = false
		queue_button.text = tr("1V1 QUEUE")
		queue_status_label.text = message


func _on_private_match_started(is_host: bool) -> void:
	queue_active = false
	queue_button.disabled = false
	queue_button.text = tr("1V1 QUEUE")
	queue_status_label.text = ""
	play_modes_root.hide()
	private_match_root.hide()
	_start_match(true, is_host)


func _relay_url() -> String:
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	return str(config.get_value("relay", "url", lobby_relay.relay_url if lobby_relay != null else "wss://leaguerocket.onrender.com"))
