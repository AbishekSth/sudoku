extends Control
@onready var home: WelcomeScreen = $WelcomeScreen
@onready var game: GameScreen = $GameScreen
@onready var splash: SplashScreen = $SplashScreen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home.visible = false
	game.visible = false
	Ads.hide_banner()
	splash.finished.connect(_on_splash_finished)
	home.start_new_game.connect(_on_start_new_game)
	home.resume_saved_game.connect(_on_resume_saved_game)
	game.request_home.connect(_go_home)


func _on_splash_finished() -> void:
	Ads.show_banner()
	home.refresh_cards()
	home.visible = true
	if is_instance_valid(splash):
		splash.queue_free()


func _on_start_new_game(l: String) -> void:
	_show(true)
	game.start(l)


func _on_resume_saved_game() -> void:
	_show(true)
	game.resume()


func _show(playing: bool) -> void:
	game.visible = playing
	home.visible = not playing


func _go_home() -> void:
	game._save()
	home.refresh_cards()
	_show(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if Ads.is_showing_ad():
			return
		if is_instance_valid(splash) and splash.visible:
			return
		if game.visible:
			_go_home()
		elif not home.close_modal_if_open():
			get_tree().quit()
