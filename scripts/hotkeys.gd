extends Node
# Runs even while paused.
var game: Node

func _unhandled_input(event: InputEvent) -> void:
	if not game.game_started:
		return
	var pause_pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
		pause_pressed = true
	if pause_pressed and not game.is_over():
		game.toggle_pause_menu()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and game.is_over() and not game.celebrating:
		game.rematch()
