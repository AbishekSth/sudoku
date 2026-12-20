extends Control

@onready var welcome_screen: WelcomeScreen = $WelcomeScreen
@onready var game_screen: GameScreen = $GameScreen
@onready var splash_screen: SplashScreen = $SplashScreen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	welcome_screen.visible = false
	game_screen.visible = false
	splash_screen.visible = true

	splash_screen.finished.connect(_on_splash_finished)
	welcome_screen.start_new_game.connect(_on_start_new_game)
	welcome_screen.start_daily_game.connect(_on_start_daily_game)
	welcome_screen.resume_saved_game.connect(_on_resume_saved_game)
	game_screen.request_home.connect(_on_request_home)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(splash_screen) and splash_screen.visible:
			get_tree().quit()
		elif game_screen.visible:
			if game_screen.is_paused or game_screen.is_finished:
				_on_request_home()
			else:
				game_screen._toggle_pause()
		elif welcome_screen.close_modal_if_open():
			return
		else:
			get_tree().quit()


func _on_splash_finished() -> void:
	welcome_screen.visible = true
	welcome_screen.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(splash_screen, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_cleanup_splash)


func _cleanup_splash() -> void:
	if is_instance_valid(splash_screen):
		splash_screen.visible = false
		splash_screen.queue_free()


func _on_start_new_game(difficulty: String, variant: String, mode: String) -> void:
	game_screen.start_new_puzzle(difficulty, variant, mode, false)
	_switch_to(game_screen, welcome_screen)


func _on_start_daily_game() -> void:
	game_screen.start_new_puzzle("medium", "classic", "standard", true)
	_switch_to(game_screen, welcome_screen)


func _on_resume_saved_game() -> void:
	var saved: Dictionary = SaveManager.load_game()
	if game_screen.load_saved_puzzle(saved):
		_switch_to(game_screen, welcome_screen)
	else:
		SaveManager.clear_saved_game()
		welcome_screen.refresh_cards()


func _on_request_home() -> void:
	welcome_screen.refresh_cards()
	_switch_to(welcome_screen, game_screen)


func _switch_to(show_node: Control, hide_node: Control) -> void:
	hide_node.visible = false
	show_node.visible = true
	show_node.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(show_node, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
