extends Node
# Runs even while paused.
var game: Node

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or not game.game_started:
		return
	if event.keycode == KEY_ESCAPE and not game.is_over():
		get_tree().paused = not get_tree().paused
		game.status_label.text = "PAUSED  •  ESC TO RESUME" if get_tree().paused else ""
		if get_tree().paused:
			for key in ["engine", "boost"]:
				game.sfx.loop(key, false)
	elif event.keycode == KEY_C:
		game.ball_cam = not game.ball_cam
	elif event.keycode == KEY_R and game.is_over() and not game.celebrating:
		game.rematch()
