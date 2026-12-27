extends CanvasLayer
# Интерфейс: сенсорное управление, полоса здоровья, меню, настройки.

const AMBER = Color(0.95, 0.68, 0.25)
const AUTHOR = "Автор: Владлен Карасов"

var game
var pad
var sub_label
var msg_label
var card_box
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

static func flat(color, border = Color(0, 0, 0, 0), radius = 14):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func make_theme():
	var t = Theme.new()
	t.set_stylebox("normal", "Button", flat(Color(0.07, 0.08, 0.1, 0.85), Color(1, 1, 1, 0.16)))
	t.set_stylebox("hover", "Button", flat(Color(0.14, 0.12, 0.09, 0.95), AMBER))
	t.set_stylebox("pressed", "Button", flat(Color(0.35, 0.22, 0.06, 0.95), AMBER))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.93, 0.9, 0.84))
	t.set_font_size("font_size", "Button", 26)
	return t

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	hurt_rect = ColorRect.new()
	hurt_rect.color = Color(0.55, 0, 0, 0)
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt_rect)
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	add_child(pad)
	msg_label = make_label(26, Control.PRESET_TOP_WIDE, 92, 150, 380)
	sub_label = make_label(28, Control.PRESET_BOTTOM_WIDE, -128, -20, 300)
	sub_label.offset_right = -620
	sub_label.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0.62), Color(0.95, 0.68, 0.25, 0.35)))
	sub_label.visible = false
	card_box = make_label(58, Control.PRESET_TOP_WIDE, 190, 290, 100)
	card_box.add_theme_color_override("font_color", AMBER)
	card_box.modulate.a = 0.0

func make_label(font_size, preset, top, bottom, side):
	var l = Label.new()
	l.set_anchors_preset(preset)
	l.offset_top = top
	l.offset_bottom = bottom
	l.offset_left = side
	l.offset_right = -side
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l

func card(text):
	card_box.text = text
	card_box.modulate.a = 0.0
	var tw = create_tween()
	tw.tween_property(card_box, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.0)
	tw.tween_property(card_box, "modulate:a", 0.0, 1.0)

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
		"fire": [Vector2(s.x - 190, s.y - 200), 88.0],
		"aim": [Vector2(s.x - 85, s.y - 370), 55.0],
		"reload": [Vector2(s.x - 370, s.y - 105), 55.0],
		"crouch": [Vector2(s.x - 505, s.y - 75), 50.0],
		"run": [Vector2(345, s.y - 300), 52.0],
		"use": [Vector2(s.x - 380, s.y - 265), 62.0],
		"swap": [Vector2(s.x - 85, s.y - 500), 50.0],
		"heal": [Vector2(s.x - 210, s.y - 480), 50.0],
		"menu": [Vector2(s.x - 62, 58), 38.0],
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
			game.player.look(event.relative * game.sensitivity)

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

func text_at(pos, text, size, color, width = -1.0, align = HORIZONTAL_ALIGNMENT_LEFT):
	var font = ThemeDB.fallback_font
	pad.draw_string_outline(font, pos, text, align, width, size, 6, Color(0, 0, 0, 0.8))
	pad.draw_string(font, pos, text, align, width, size, color)

# Значки кнопок рисуются линиями.
func icon(key, c, r, col):
	var u = r * 0.45
	match key:
		"fire":
			pad.draw_arc(c, u, 0, TAU, 32, col, 4.0)
			pad.draw_circle(c, u * 0.3, col)
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				pad.draw_line(c + d * u * 0.7, c + d * u * 1.35, col, 4.0)
		"aim":
			pad.draw_arc(c, u, 0, TAU, 32, col, 3.0)
			pad.draw_line(c - Vector2(u * 1.3, 0), c + Vector2(u * 1.3, 0), col, 2.0)
			pad.draw_line(c - Vector2(0, u * 1.3), c + Vector2(0, u * 1.3), col, 2.0)
		"reload":
			pad.draw_arc(c, u, 0.4, TAU - 0.6, 28, col, 4.0)
			var tip = c + Vector2.from_angle(TAU - 0.6) * u
			pad.draw_colored_polygon([tip + Vector2(10, -2), tip + Vector2(-4, -10), tip + Vector2(-2, 10)], col)
		"crouch":
			pad.draw_polyline([c + Vector2(-u, -u * 0.4), c + Vector2(0, u * 0.5), c + Vector2(u, -u * 0.4)], col, 5.0)
		"run":
			for x in [-u * 0.5, u * 0.3]:
				pad.draw_polyline([c + Vector2(x - u * 0.3, -u * 0.7), c + Vector2(x + u * 0.3, 0), c + Vector2(x - u * 0.3, u * 0.7)], col, 5.0)
		"use":
			pad.draw_circle(c + Vector2(0, u * 0.25), u * 0.55, col)
			for i in 4:
				var x = -u * 0.45 + i * u * 0.3
				pad.draw_line(c + Vector2(x, u * 0.1), c + Vector2(x, -u * 0.8), col, 6.0)
		"swap":
			pad.draw_line(c + Vector2(-u, -u * 0.4), c + Vector2(u, -u * 0.4), col, 4.0)
			pad.draw_line(c + Vector2(u, -u * 0.4), c + Vector2(u * 0.5, -u * 0.8), col, 4.0)
			pad.draw_line(c + Vector2(u, u * 0.4), c + Vector2(-u, u * 0.4), col, 4.0)
			pad.draw_line(c + Vector2(-u, u * 0.4), c + Vector2(-u * 0.5, u * 0.8), col, 4.0)
		"heal":
			pad.draw_rect(Rect2(c - Vector2(u * 0.25, u * 0.8), Vector2(u * 0.5, u * 1.6)), col)
			pad.draw_rect(Rect2(c - Vector2(u * 0.8, u * 0.25), Vector2(u * 1.6, u * 0.5)), col)
		"menu":
			for x in [-u * 0.45, u * 0.45]:
				pad.draw_line(c + Vector2(x, -u * 0.7), c + Vector2(x, u * 0.7), col, 6.0)

func draw_pad():
	if not playing():
		return
	var s = game.state
	var pl = game.player
	var near = game.nearest()
	var all = buttons()
	for key in all:
		var b = all[key]
		var on = (key == "aim" and pl.aiming) or (key == "run" and pl.running) or (key == "crouch" and pl.crouching) or (key == "use" and near != null)
		var col = AMBER if on else Color(1, 1, 1, 0.82)
		if key == "heal" and s.medkits == 0:
			col.a = 0.3
		pad.draw_circle(b[0], b[1], Color(0.02, 0.03, 0.05, 0.42))
		pad.draw_arc(b[0], b[1], 0, TAU, 48, Color(col.r, col.g, col.b, 0.55), 2.5)
		icon(key, b[0], b[1], col)
	text_at(all.heal[0] + Vector2(24, 44), str(s.medkits), 24, AMBER)
	if move_id >= 0:
		pad.draw_circle(move_origin, 110, Color(0, 0, 0, 0.25))
		pad.draw_arc(move_origin, 110, 0, TAU, 48, Color(1, 1, 1, 0.3), 2.0)
		pad.draw_circle(move_origin + (move_now - move_origin).limit_length(110), 44, Color(1, 1, 1, 0.35))
	else:
		pad.draw_arc(Vector2(200, pad.size.y - 160), 90, 0, TAU, 48, Color(1, 1, 1, 0.14), 2.0)
	# здоровье
	var ratio = clamp(s.hp / 100.0, 0.0, 1.0)
	text_at(Vector2(34, 40), "ЗДОРОВЬЕ  %d" % s.hp, 20, Color.WHITE)
	pad.draw_rect(Rect2(32, 50, 304, 18), Color(0, 0, 0, 0.6))
	pad.draw_rect(Rect2(34, 52, 300 * ratio, 14), Color(0.8, 0.14, 0.1).lerp(Color(0.35, 0.75, 0.35), ratio))
	text_at(Vector2(34, 96), "Кассеты %d/5" % s.tapes, 20, Color(0.4, 0.9, 0.85))
	text_at(Vector2(0, 36), game.objective(), 22, Color(0.95, 0.9, 0.8), pad.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if game.show_fps:
		text_at(Vector2(34, 130), "FPS %d" % Engine.get_frames_per_second(), 20, Color.GREEN)
	# оружие и патроны
	if s.weapon != "":
		var x = pad.size.x - 440
		pad.draw_style_box(flat(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15)), Rect2(x, 20, 300, 78))
		text_at(Vector2(x + 18, 50), pl.WEAPONS[s.weapon].title.to_upper(), 19, AMBER)
		var reserve = "∞" if game.cheat_ammo else str(s.ammo[s.weapon])
		text_at(Vector2(x + 18, 86), "%d / %s" % [s.mags[s.weapon], reserve], 32, Color.WHITE)
		if pl.reloading > 0.0:
			text_at(Vector2(x + 160, 84), "заряжаю", 18, AMBER)
	var c = pad.size / 2
	var cross = Color.RED if marker > 0.0 else Color(1, 1, 1, 0.8)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		pad.draw_line(c + d * 6, c + d * 15, cross, 2.0)
	if near:
		var w = 320.0
		pad.draw_style_box(flat(Color(0, 0, 0, 0.6), AMBER), Rect2(c.x - w / 2, c.y + 70, w, 46))
		text_at(Vector2(c.x - w / 2, c.y + 101), near.prompt, 24, Color.WHITE, w, HORIZONTAL_ALIGNMENT_CENTER)

func _process(delta):
	pad.queue_redraw()
	marker -= delta
	msg_time -= delta
	if msg_time <= 0.0:
		msg_label.text = ""
	hurt_rect.color.a = move_toward(hurt_rect.color.a, 0.0, delta)
	sub_label.visible = sub_label.text != ""

func text_line(box, text, size, color, align):
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	box.add_child(l)
	return l

func new_panel(dim):
	close_menu()
	release_all()
	card_box.text = ""
	msg_label.text = ""
	panel = Control.new()
	panel.theme = make_theme()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var back = ColorRect.new()
	back.color = Color(0.01, 0.01, 0.02, dim)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(back)
	add_child(panel)

func button(parent, item, size):
	var b = Button.new()
	b.text = item[0]
	b.custom_minimum_size = size
	b.pressed.connect(item[1])
	parent.add_child(b)
	return b

# items: массив пар [название, Callable]
func menu(title, items, columns = 1):
	new_panel(0.82)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var head = text_line(box, title, 38, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	var grid = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for item in items:
		button(grid, item, Vector2(360 if columns < 3 else 220, 62))
	return head

# Главное меню: колонка слева поверх живой сцены города.
func title_screen(items):
	new_panel(0.25)
	var side = ColorRect.new()
	side.color = Color(0.01, 0.01, 0.02, 0.72)
	side.anchor_bottom = 1.0
	side.offset_right = 620
	panel.add_child(side)
	var box = VBoxContainer.new()
	box.position = Vector2(80, 60)
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	text_line(box, "ЭХО", 104, AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	text_line(box, "ВЕРХНЕГО ЯРА", 46, Color(0.93, 0.9, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
	text_line(box, "город, который отвечает голосами мёртвых", 20, Color(0.6, 0.62, 0.68), HORIZONTAL_ALIGNMENT_LEFT)
	for item in items:
		button(box, item, Vector2(440, 64))
	var author = text_line(panel, AUTHOR, 24, AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	author.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	author.offset_top = -60
	author.offset_bottom = -20
	author.offset_right = -40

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
