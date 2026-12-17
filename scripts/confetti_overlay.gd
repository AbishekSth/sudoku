class_name ConfettiOverlay
extends Control

var _particles: Array[Dictionary] = []
var _active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func burst() -> void:
	_particles.clear()
	_active = true
	visible = true

	var colors: Array[Color] = [
		ThemeManager.c("accent"),
		ThemeManager.c("secondary"),
		ThemeManager.c("success"),
		Color("#F2C14E"),
		Color("#E06D94"),
	]

	var w: float = maxf(size.x, 400.0)
	var h: float = maxf(size.y, 700.0)
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	for i in range(75):
		_particles.append({
			"pos": Vector2(rng.randf_range(w * 0.1, w * 0.9), rng.randf_range(-60.0, h * 0.25)),
			"vel": Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-340.0, 40.0)),
			"size": Vector2(rng.randf_range(10.0, 18.0), rng.randf_range(6.0, 11.0)),
			"rot": rng.randf_range(0.0, TAU),
			"rot_spd": rng.randf_range(-6.0, 6.0),
			"color": colors[i % colors.size()],
			"life": rng.randf_range(2.2, 3.6),
			"max_life": 3.6,
		})
	queue_redraw()


func stop() -> void:
	_active = false
	_particles.clear()
	visible = false


func _process(delta: float) -> void:
	if not _active:
		return
	var alive := false
	for p in _particles:
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) > 0.0:
			alive = true
			var vel: Vector2 = p["vel"]
			vel.y += 460.0 * delta
			vel.x *= (1.0 - 0.8 * delta)
			p["vel"] = vel
			p["pos"] = Vector2(p["pos"]) + vel * delta
			p["rot"] = float(p["rot"]) + float(p["rot_spd"]) * delta
	if not alive:
		stop()
	else:
		queue_redraw()


func _draw() -> void:
	if not _active:
		return
	for p in _particles:
		var life: float = float(p["life"])
		if life <= 0.0:
			continue
		var alpha: float = clampf(life / 0.8, 0.0, 1.0)
		var col: Color = p["color"]
		col.a = alpha
		var pos: Vector2 = p["pos"]
		var sz: Vector2 = p["size"]
		var rot: float = float(p["rot"])
		draw_set_transform(pos, rot, Vector2(1.0, absf(cos(rot * 1.5)) * 0.85 + 0.15))
		draw_rect(Rect2(-sz * 0.5, sz), col, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
