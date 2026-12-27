extends RefCounted
# Четыре главы. Ось -Z ведёт вперёд.

const Models = preload("res://scripts/models.gd")

static func box(g, pos, size, color, kind = "wall"):
	var body = StaticBody3D.new()
	body.position = pos
	var shape = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	Models.part(body, Models.bx(size), Vector3.ZERO, color).material_override = Models.surface(color, kind)
	g.level.add_child(body)
	return body

static func ground(g, w, d, color):
	box(g, Vector3(0, -0.5, -d / 2.0 + 8.0), Vector3(w, 1, d), color, "ground")
	for x in [-w / 2.0, w / 2.0]:
		box(g, Vector3(x, 2, -d / 2.0 + 8.0), Vector3(1, 4, d), color.darkened(0.4))
	for z in [8.0, -d + 8.0]:
		box(g, Vector3(0, 2, z), Vector3(w, 4, 1), color.darkened(0.4))

static func lamp(g, pos, color, energy = 1.5):
	var l = OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 11.0
	g.level.add_child(l)

# Здание с дверным проёмом на стороне door (1 = справа по X, -1 = слева).
static func building(g, x, z, w, d, door, color, title):
	var h = 3.4
	box(g, Vector3(x, h / 2, z - d / 2), Vector3(w, h, 0.3), color)
	box(g, Vector3(x, h / 2, z + d / 2), Vector3(w, h, 0.3), color)
	box(g, Vector3(x - door * w / 2, h / 2, z), Vector3(0.3, h, d), color)
	var side = (d - 2.0) / 2.0
	for s in [-1, 1]:
		box(g, Vector3(x + door * w / 2, h / 2, z + s * (1.0 + side / 2)), Vector3(0.3, h, side), color)
	box(g, Vector3(x, h + 0.2, z), Vector3(w + 0.4, 0.4, d + 0.4), color.darkened(0.3))
	box(g, Vector3(x, h + 3.4, z), Vector3(w, 6, d), color.darkened(0.1))
	var label = Label3D.new()
	label.text = title
	label.font_size = 96
	label.position = Vector3(x + door * (w / 2 + 0.2), 2.9, z)
	label.rotation.y = door * PI / 2
	g.level.add_child(label)
	lamp(g, Vector3(x, 2.8, z), Color(1, 0.75, 0.45), 0.8)

static func prop(g, id, pos, rot = 0.0, solid = Vector3.ZERO):
	var n = Models.prop(id)
	n.position = pos
	n.rotation.y = rot
	g.level.add_child(n)
	if solid != Vector3.ZERO:
		var body = StaticBody3D.new()
		var shape = CollisionShape3D.new()
		var bs = BoxShape3D.new()
		bs.size = solid
		shape.shape = bs
		shape.position.y = solid.y / 2
		body.add_child(shape)
		n.add_child(body)
	return n

static func door(g, id, pos, width, prompt, can_open):
	if g.state.taken.has(id):
		return
	var body = box(g, pos + Vector3(0, 1.7, 0), Vector3(width, 3.4, 0.4), Color(0.35, 0.18, 0.08))
	g.interact(id, pos + Vector3(0, 1, 0.6), prompt, func():
		if not can_open.call():
			return false
		g.sfx("door")
		body.queue_free()
		return true)

static func walls_with_gap(g, z, w, color):
	var side = (w - 3.0) / 2.0
	for s in [-1, 1]:
		box(g, Vector3(s * (1.5 + side / 2), 1.7, z), Vector3(side, 3.4, 0.4), color)

static func build(g, chapter):
	match chapter:
		0: return street(g)
		1: return hospital(g)
		2: return underground(g)
		_: return forest(g)

static func street_details(g):
	Models.part(g.level, Models.bx(Vector3(9, 0.02, 96)), Vector3(0, 0.01, -42), Color.WHITE).material_override = Models.surface(Color(0.07, 0.07, 0.08), "ground")
	for i in 24:
		Models.part(g.level, Models.bx(Vector3(0.16, 0.02, 1.8)), Vector3(0, 0.03, 4.0 - i * 3.8), Color(0.55, 0.5, 0.32))
	for side in [-1, 1]:
		Models.part(g.level, Models.bx(Vector3(0.3, 0.16, 96)), Vector3(side * 4.65, 0.08, -42), Color(0.3, 0.3, 0.32))
		for z in [-6, -30, -54, -70]:
			Models.part(g.level, Models.cyl(0.08, 0.12, 5.2), Vector3(side * 5.2, 2.6, z), Color(0.1, 0.11, 0.12))
			Models.part(g.level, Models.ball(0.2), Vector3(side * 5.2, 5.25, z), Color(1.0, 0.72, 0.4), true)
	for z in [-12, -26, -42, -56]:
		var side = -1 if z in [-12, -42] else 1
		for i in 5:
			var lit = (i * 7 - z) % 3 == 0
			Models.part(g.level, Models.bx(Vector3(0.06, 1.1, 0.9)), Vector3(side * 7.95, 5.6, z - 3.2 + i * 1.6), Color(0.85, 0.62, 0.3) if lit else Color(0.04, 0.05, 0.08), lit)

static func street(g):
	g.environment(Color(0.09, 0.11, 0.14), 0.025, 0.55, true)
	ground(g, 40, 100, Color(0.12, 0.13, 0.13))
	street_details(g)
	building(g, -13, -12, 10, 9, 1, Color(0.3, 0.28, 0.25), "АПТЕКА")
	building(g, 13, -26, 10, 9, -1, Color(0.28, 0.22, 0.2), "ПОДЪЕЗД 2")
	building(g, -13, -42, 10, 9, 1, Color(0.22, 0.27, 0.3), "ГАСТРОНОМ")
	building(g, 13, -56, 10, 9, -1, Color(0.3, 0.26, 0.22), "ДОМ 17")
	for c in [Vector3(-3, 0, -18), Vector3(4, 0, -34), Vector3(-5, 0, -50), Vector3(6, 0, -8)]:
		var model = {-3: "car", 4: "police", -5: "van", 6: "taxi"}[int(c.x)]
		prop(g, model, c, c.x * 0.3, Vector3(2, 1.6, 4.2))
	for i in 10:
		for side in [-1, 1]:
			var house = ["house_a", "house_f", "house_k"][(i + side + 3) % 3]
			prop(g, house, Vector3(side * 26, 0, -i * 10), -side * PI / 2)
	for z in [-6, -30, -54, -70]:
		lamp(g, Vector3(0, 5, z), Color(1, 0.65, 0.35))
	walls_with_gap(g, -76, 40, Color(0.25, 0.25, 0.27))
	g.pickup("s_pistol", "weapon", "pistol", Vector3(-14, 0.8, -12))
	g.pickup("s_med1", "medkit", "", Vector3(-16, 0.8, -14))
	g.pickup("s_ammo1", "ammo", "pistol", Vector3(14, 0.8, -27))
	g.pickup("s_tape", "tape", "Запись 1. Вера: «Если слышишь мой голос по радио, не отвечай ему».", Vector3(16, 0.8, -24))
	g.pickup("s_ammo2", "ammo", "pistol", Vector3(-14, 0.8, -43))
	g.pickup("s_fuse", "key", "fuse", Vector3(15, 0.8, -57))
	g.note("s_note", Vector3(-11, 0.8, -40), "Объявление: ворота больницы обесточены. Предохранитель забрал завхоз из дома 17.")
	door(g, "s_gate", Vector3(0, 0, -76), 3.0, "Открыть ворота", func():
		if not g.state.flags.has("fuse"):
			g.say([["Илья", "Замок электрический. Нужен предохранитель."]])
			return false
		return true)
	g.enemy("s_e1", "walker", Vector3(-6, 0, -24))
	g.enemy("s_e2", "walker", Vector3(5, 0, -44))
	g.enemy("s_e3", "walker", Vector3(13, 0, -57))
	g.enemy("s_e4", "runner", Vector3(0, 0, -66))
	g.trigger("s_intro", Vector3(0, 0, 0), 6.0, [["Рация (Вера)", "Илюша... я в больнице. Пожалуйста, приходи."], ["Илья", "Полгода тишины, и вдруг рация. Вера, держись."]])
	g.exit_at(Vector3(0, 0, -81), 3.0)
	return Vector3(0, 0.1, 2)

static func hospital(g):
	g.environment(Color(0.05, 0.07, 0.07), 0.022, 1.35, false)
	ground(g, 24, 80, Color(0.22, 0.25, 0.23))
	var wall = Color(0.38, 0.45, 0.4)
	for z in [-14, -34, -54]:
		walls_with_gap(g, z, 24, wall)
	for z in [-4, -24, -44, -62]:
		lamp(g, Vector3(0, 3.0, z), Color(0.7, 0.85, 1.0), 2.4)
		for x in [-9, 9]:
			box(g, Vector3(x, 0.4, z), Vector3(2.2, 0.8, 1.0), Color(0.6, 0.6, 0.58))
	g.note("h_note1", Vector3(-9, 1.0, -4), "Журнал морга. Код двери: год основания института «Колос» минус пять.")
	g.note("h_note2", Vector3(9, 1.0, -24), "Табличка: институт «Колос» основан в 1979 году.")
	g.pickup("h_shotgun", "weapon", "shotgun", Vector3(9, 1.1, -4))
	g.pickup("h_tape", "tape", "Запись 2. Вера: «Они вырастили грибницу, которая запоминает голоса мёртвых».", Vector3(-9, 1.1, -24))
	g.pickup("h_med1", "medkit", "", Vector3(-9, 1.1, -44))
	g.pickup("h_ammo1", "ammo", "shotgun", Vector3(9, 1.1, -44))
	g.pickup("h_ammo2", "ammo", "pistol", Vector3(-9, 1.1, -62))
	g.pickup("h_tape2", "tape", "Запись 3. Врач: «Объект Вера копирует брата. Брата она помнит слишком хорошо».", Vector3(9, 1.1, -62))
	door(g, "h_morgue", Vector3(0, 0, -54), 3.0, "Ввести код морга", func():
		if g.state.flags.has("morgue"):
			return true
		g.keypad("Код морга", func(code):
			if code == "1974":
				g.state.flags["morgue"] = true
				g.message("Замок щёлкнул. Нажмите кнопку ещё раз.")
			else:
				g.message("Неверный код"))
		return false)
	g.enemy("h_e1", "walker", Vector3(-5, 0, -22))
	g.enemy("h_e2", "walker", Vector3(6, 0, -28))
	g.enemy("h_e3", "runner", Vector3(-4, 0, -42))
	g.enemy("h_e4", "walker", Vector3(5, 0, -50))
	g.enemy("h_e5", "runner", Vector3(0, 0, -66))
	g.trigger("h_in", Vector3(0, 0, 0), 6.0, [["Доктор Лаптев (по связи)", "Вы не спасатель. Спасатели сюда уже приходили. Некоторые ходят здесь до сих пор."], ["Илья", "Где моя сестра?"], ["Доктор Лаптев (по связи)", "Внизу. Под моргом."]])
	g.exit_at(Vector3(0, 0, -69), 3.0)
	return Vector3(0, 0.1, 3)

static func underground(g):
	g.environment(Color(0.07, 0.04, 0.035), 0.028, 1.2, false)
	ground(g, 30, 80, Color(0.17, 0.15, 0.13))
	for z in [-10, -22, -34]:
		for x in [-7, 7]:
			box(g, Vector3(x, 1.7, z), Vector3(2, 3.4, 5), Color(0.25, 0.2, 0.18))
		lamp(g, Vector3(0, 3, z), Color(1, 0.42, 0.28), 2.4)
	walls_with_gap(g, -44, 30, Color(0.3, 0.3, 0.33))
	lamp(g, Vector3(0, 3.5, -58), Color(0.4, 1.0, 0.7), 2.0)
	for x in [-10, -6, 6, 10]:
		Models.part(g.level, Models.cyl(0.8, 0.8, 2.6), Vector3(x, 1.3, -52), Color(0.1, 0.5, 0.35), true)
	g.note("u_note", Vector3(2, 0.8, -2), "Шлюз лаборатории открывают вентили: сначала СИНИЙ, затем КРАСНЫЙ, затем ЖЁЛТЫЙ.")
	var order = ["blue", "red", "yellow"]
	var progress = []
	var valves = {"red": [Vector3(-12, 0, -16), Color.RED, "Красный"], "yellow": [Vector3(12, 0, -28), Color.YELLOW, "Жёлтый"], "blue": [Vector3(-12, 0, -38), Color.BLUE, "Синий"]}
	for key in valves:
		var v = valves[key]
		Models.part(g.level, Models.cyl(0.4, 0.4, 0.15), v[0] + Vector3(0, 1.2, 0), v[1], true).rotation.x = PI / 2
		g.interact("", v[0] + Vector3(0, 1, 0), v[2] + " вентиль", func():
			if g.state.taken.has("u_gate"):
				return false
			g.sfx("door")
			if order[progress.size()] == key:
				progress.append(key)
				g.message("Давление растёт: %d/3" % progress.size())
			else:
				progress.clear()
				g.message("Давление сброшено")
			if progress.size() == 3:
				g.open_node("u_gate")
			return false)
	if not g.state.taken.has("u_gate"):
		var gate = box(g, Vector3(0, 1.7, -44), Vector3(3, 3.4, 0.4), Color(0.4, 0.35, 0.1))
		g.gates["u_gate"] = gate
	g.pickup("u_rifle", "weapon", "rifle", Vector3(12, 0.8, -6))
	g.pickup("u_ammo1", "ammo", "rifle", Vector3(-12, 0.8, -6))
	g.pickup("u_med1", "medkit", "", Vector3(12, 0.8, -16))
	g.pickup("u_med2", "medkit", "", Vector3(-12, 0.8, -28))
	g.pickup("u_ammo2", "ammo", "shotgun", Vector3(12, 0.8, -40))
	g.pickup("u_ammo3", "ammo", "rifle", Vector3(10, 0.8, -47))
	g.pickup("u_tape", "tape", "Запись 4. Лаптев: «Скорая разбилась на мосту в апреле. Водитель погиб. Фамилия Марков».", Vector3(-12, 0.8, -60))
	g.enemy("u_e1", "runner", Vector3(10, 0, -20))
	g.enemy("u_e2", "walker", Vector3(-10, 0, -30))
	g.enemy("u_e3", "runner", Vector3(0, 0, -38))
	g.enemy("u_boss", "orderly", Vector3(0, 0, -60))
	g.trigger("u_boss_talk", Vector3(0, 0, -47), 4.0, [["Санитар", "Пациент Марков. Вернитесь в палату."]])
	g.exit_at(Vector3(0, 0, -69), 3.0, "u_boss")
	return Vector3(0, 0.1, 3)

static func forest(g):
	g.environment(Color(0.07, 0.08, 0.13), 0.03, 0.55, true)
	ground(g, 50, 100, Color(0.07, 0.11, 0.08))
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	for i in 90:
		var p = Vector3(rng.randf_range(-23, 23), 0, rng.randf_range(-62, -4))
		if abs(p.x) > 3.0:
			prop(g, "tree" if i % 3 else "tree_small", p, rng.randf() * TAU, Vector3(0.5, 3, 0.5))
	for i in 4:
		box(g, Vector3(0, 3.0 + i * 3.0, -88), Vector3(3.0 - i * 0.6, 3, 3.0 - i * 0.6), Color(0.3, 0.12, 0.1))
	lamp(g, Vector3(0, 8, -84), Color.RED, 3.0)
	g.pickup("f_med1", "medkit", "", Vector3(2, 0.8, -20))
	g.pickup("f_ammo1", "ammo", "rifle", Vector3(-2, 0.8, -36))
	g.pickup("f_ammo2", "ammo", "shotgun", Vector3(2, 0.8, -54))
	g.pickup("f_med2", "medkit", "", Vector3(-2, 0.8, -62))
	g.pickup("f_ammo3", "ammo", "rifle", Vector3(14, 0.8, -72))
	g.pickup("f_tape", "tape", "Запись 5. Вера: «Ты не он. Но ты помнишь меня так же. Настрой передатчик на себя».", Vector3(-18, 0.8, -40))
	g.enemy("f_e1", "runner", Vector3(-8, 0, -26))
	g.enemy("f_e2", "runner", Vector3(9, 0, -44))
	g.enemy("f_e3", "walker", Vector3(0, 0, -52))
	g.enemy("f_boss", "choir", Vector3(0, 0, -76))
	g.trigger("f_boss_talk", Vector3(0, 0, -60), 8.0, [["Хор (голосом Веры)", "Илюша, не стреляй. Это же я. Это же мы все."]])
	g.interact("", Vector3(0, 1, -85), "Передатчик", func():
		if not g.state.taken.has("dead_f_boss"):
			g.message("Сначала уничтожьте Хор")
		else:
			g.choose_ending()
		return false)
	return Vector3(0, 0.1, 3)
