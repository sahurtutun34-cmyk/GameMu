extends CanvasLayer
# Сенсорное управление, подсказки, меню и цифровая клавиатура.

var game
var pad
var info_label
var sub_label
var msg_label
var hurt_rect
var panel
var move_id = -1
var look_id = -1
var fire_id = -1
var move_origin = Vector2.ZERO
var move_now = Vector2.ZERO
var corner_taps = 0
var corner_time = 0
var marker = 0.0
var msg_time = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	hurt_rect = ColorRect.new()
	hurt_rect.color = Color(0.6, 0, 0, 0)
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt_rect)
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	add_child(pad)
	info_label = make_label(24, Control.PRESET_TOP_WIDE, 14)
	msg_label = make_label(28, Control.PRESET_TOP_WIDE, 90)
	sub_label = make_label(30, Control.PRESET_BOTTOM_WIDE, -150)

func make_label(font_size, preset, y):
	var l = Label.new()
	l.set_anchors_preset(preset)
	l.offset_top = y
	l.offset_bottom = y + 80
	l.offset_left = 260
	l.offset_right = -260
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l

func message(text):
	msg_label.text = text
	msg_time = 5.0

func flash_damage():
	hurt_rect.color.a = 0.45

func hit_marker():
	marker = 0.12

func buttons():
	var s = pad.size
	return {
		"fire": [Vector2(s.x - 190, s.y - 210), 85.0, "ОГОНЬ"],
		"aim": [Vector2(s.x - 90, s.y - 390), 55.0, "ПРИЦ"],
		"reload": [Vector2(s.x - 370, s.y - 120), 55.0, "ПЕРЕЗ"],
		"crouch": [Vector2(s.x - 500, s.y - 80), 50.0, "ПРИСЕД"],
		"run": [Vector2(330, s.y - 330), 50.0, "БЕГ"],
		"use": [Vector2(s.x - 390, s.y - 280), 60.0, "ВЗЯТЬ"],
		"swap": [Vector2(s.x - 90, s.y - 510), 50.0, "ОРУЖ"],
		"heal": [Vector2(s.x - 210, s.y - 510), 50.0, "АПТ"],
		"menu": [Vector2(s.x - 70, 60), 40.0, "II"],
	}

func playing():
	return game.player != null and not game.busy and panel == null

func release_all():
	move_id = -1
	look_id = -1
	fire_id = -1
	if game.player:
		game.player.move_input = Vector2.ZERO
		game.player.firing = false

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and playing():
		match event.physical_keycode:
			KEY_E: game.use()
			KEY_R: game.player.reload()
			KEY_Q: game.player.next_weapon()
			KEY_ESCAPE: game.pause_menu()
			KEY_F1: game.keypad("Пароль разработчика", game.admin_login)
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event)
		else:
			release(event.index)
	elif event is InputEventScreenDrag and playing():
		if event.index == move_id:
			move_now = event.position
			game.player.move_input = ((move_now - move_origin) / 110.0).limit_length(1.0)
		elif event.index == look_id or event.index == fire_id:
			game.player.look(event.relative)

func press(event):
	var p = event.position
	if panel == null and p.x < 120 and p.y < 120:
		var now = Time.get_ticks_msec()
		corner_taps = corner_taps + 1 if now - corner_time < 700 else 1
		corner_time = now
		if corner_taps >= 5:
			corner_taps = 0
			game.keypad("Пароль разработчика", game.admin_login)
		return
	if not playing():
		return
	var pl = game.player
	var all = buttons()
	for key in all:
		if p.distance_to(all[key][0]) <= all[key][1]:
			match key:
				"fire":
					fire_id = event.index
					pl.firing = true
				"aim": pl.aiming = not pl.aiming
				"reload": pl.reload()
				"crouch": pl.crouching = not pl.crouching
				"run": pl.running = not pl.running
				"use": game.use()
				"swap": pl.next_weapon()
				"heal": pl.heal()
				"menu": game.pause_menu()
			return
	if p.x < pad.size.x * 0.4:
		move_id = event.index
		move_origin = p
		move_now = p
	else:
		look_id = event.index

func release(index):
	if index == move_id:
		move_id = -1
		if game.player:
			game.player.move_input = Vector2.ZERO
	elif index == look_id:
		look_id = -1
	elif index == fire_id:
		fire_id = -1
		if game.player:
			game.player.firing = false

func draw_pad():
	if not playing():
		return
	var font = ThemeDB.fallback_font
	var all = buttons()
	var pl = game.player
	for key in all:
		var b = all[key]
		var on = (key == "aim" and pl.aiming) or (key == "run" and pl.running) or (key == "crouch" and pl.crouching)
		pad.draw_circle(b[0], b[1], Color(0.9, 0.6, 0.2, 0.45) if on else Color(1, 1, 1, 0.13))
		pad.draw_string(font, b[0] + Vector2(-b[1], 7), b[2], HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2, 20, Color(1, 1, 1, 0.85))
	if move_id >= 0:
		pad.draw_circle(move_origin, 110, Color(1, 1, 1, 0.08))
		pad.draw_circle(move_origin + (move_now - move_origin).limit_length(110), 45, Color(1, 1, 1, 0.3))
	var c = pad.size / 2
	var col = Color.RED if marker > 0.0 else Color(1, 1, 1, 0.8)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		pad.draw_line(c + d * 6, c + d * 15, col, 2.0)

func _process(delta):
	pad.queue_redraw()
	marker -= delta
	msg_time -= delta
	if msg_time <= 0.0:
		msg_label.text = ""
	hurt_rect.color.a = move_toward(hurt_rect.color.a, 0.0, delta)
	info_label.text = ""
	if playing():
		var s = game.state
		var text = "HP %d   Аптечки %d   Кассеты %d/5" % [s.hp, s.medkits, s.tapes]
		if s.weapon != "":
			text += "   %s %d/%d" % [game.player.WEAPONS[s.weapon].title, s.mags[s.weapon], s.ammo[s.weapon]]
		if game.show_fps:
			text += "   FPS %d" % Engine.get_frames_per_second()
		var near = game.nearest()
		if near:
			text += "\n[ %s ]" % near.prompt
		info_label.text = text

# items: массив пар [название, Callable]
func menu(title, items, columns = 1):
	close_menu()
	release_all()
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.03, 0.93)
	panel.add_theme_stylebox_override("panel", style)
	var center = CenterContainer.new()
	panel.add_child(center)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var head = Label.new()
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 36)
	box.add_child(head)
	var grid = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for item in items:
		var b = Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(320 if columns < 3 else 200, 68)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(item[1])
		grid.add_child(b)
	add_child(panel)
	return head

func close_menu():
	if panel:
		panel.queue_free()
		panel = null

func keypad(title, done):
	var code = [""]
	var head = [null]
	var items = []
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Отмена", "0", "OK"]:
		items.append([key, func():
			if key == "Отмена":
				game.resume()
			elif key == "OK":
				game.resume()
				done.call(code[0])
			elif code[0].length() < 8:
				code[0] += key
				head[0].text = title + ": " + "*".repeat(code[0].length())])
	head[0] = menu(title, items, 3)
