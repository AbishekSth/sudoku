extends Control
@onready var home: WelcomeScreen = $WelcomeScreen
@onready var game: GameScreen = $GameScreen
@onready var splash: SplashScreen = $SplashScreen

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home.visible = false
	game.visible = false
	splash.finished.connect(func():
		home.visible = true
		splash.queue_free())
	home.start_new_game.connect(func(l):
		_show(true)
		game.start(l))
	home.resume_saved_game.connect(func():
		_show(true)
		game.resume())
	game.request_home.connect(_go_home)

func _show(playing: bool) -> void:
	game.visible = playing
	home.visible = not playing

func _go_home() -> void:
	game._save()
	home.refresh_cards()
	_show(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game.visible:
			_go_home()
		elif not home.close_modal_if_open():
			get_tree().quit()
