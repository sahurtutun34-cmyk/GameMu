extends Node3D

const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Hud = preload("res://scripts/hud.gd")
const Levels = preload("res://scripts/levels.gd")
const Models = preload("res://scripts/models.gd")
const Snd = preload("res://scripts/sound.gd")
const Voice = preload("res://scripts/voice.gd")
const Diag = preload("res://scripts/diag.gd")

const SAVE = "user://save.json"
const ADMIN_PASSWORD = "2741"
const TITLES = ["Глава 1. Улица Мира", "Глава 2. Больница", "Глава 3. Под моргом", "Глава 4. Лес и вышка"]

var hud
var level
var player
var state = {}
var interactables = []
var triggers = []
var gates = {}
var exit_info = null
var busy = true
var cheat_god = false
var cheat_ammo = false
var show_fps = false
var quality = 1
var talk = []
var talk_time = 0.0
var voice_player
var sensitivity = 1.0
var volume = 1.0
var menu_cam
var menu_time = 0.0
var beat = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	Diag.start()
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	var ambient = AudioStreamPlayer.new()
	ambient.stream = Snd.stream("drone")
	ambient.volume_db = -8.0
	add_child(ambient)
	ambient.play()
	voice_player = AudioStreamPlayer.new()
	voice_player.volume_db = 3.0
	add_child(voice_player)
	load_settings()
	main_menu()

func fresh_state():
	return {"chapter": 0, "hp": 100, "medkits": 0, "tapes": 0, "weapons": [], "weapon": "",
		"mags": {"pistol": 0, "shotgun": 0, "rifle": 0}, "ammo": {"pistol": 0, "shotgun": 0, "rifle": 0},
		"taken": {}, "flags": {}, "pos": null}

# ---------- меню и сохранения ----------

func main_menu():
	get_tree().paused = false
	if menu_cam == null:
		backdrop()
	var items = [["Новая игра", new_game]]
	if FileAccess.file_exists(SAVE):
		items.append(["Продолжить", load_game])
	items.append(["Настройки", settings_menu.bind(main_menu)])
	if Diag.report() != "":
		items.append(["Скопировать отчёт о вылете", copy_report])
	items.append(["Выход", quit_game])
	hud.title_screen(items)

# Живой фон главного меню: ночная улица.
func backdrop():
	clear_level()
	Diag.running(false)
	Diag.add("меню")
	state = fresh_state()
	level = Node3D.new()
	add_child(level)
	Levels.build(self, 0)
	for e in get_tree().get_nodes_in_group("enemies"):
		Models.animate(e.model, "idle", 0.0)
	menu_cam = Camera3D.new()
	menu_cam.fov = 65.0
	level.add_child(menu_cam)
	menu_cam.make_current()
	move_menu_camera(0.0)

func move_menu_camera(delta):
	menu_time += delta
	menu_cam.position = Vector3(sin(menu_time * 0.11) * 2.0, 2.4, -4.0 - 14.0 * (1.0 - cos(menu_time * 0.07)))
	menu_cam.look_at(menu_cam.position + Vector3(sin(menu_time * 0.13) * 0.25, -0.02, -1.0))

func new_game():
	state = fresh_state()
	start_chapter(0)

func copy_report():
	DisplayServer.clipboard_set(Diag.report())
	message("Отчёт скопирован. Вставьте его в чат.")

func quit_game():
	Diag.running(false)
	get_tree().quit()

func settings_menu(back):
	hud.menu("Настройки", [
		["Графика: " + ["низкая", "средняя", "высокая"][quality], change_setting.bind("quality", back)],
		["Чувствительность: %d%%" % int(round(sensitivity * 100)), change_setting.bind("sens", back)],
		["Громкость: %d%%" % int(round(volume * 100)), change_setting.bind("volume", back)],
		["Назад", back]])

func change_setting(what, back):
	match what:
		"quality": apply_quality((quality + 1) % 3)
		"sens": sensitivity = 0.5 if sensitivity > 1.7 else sensitivity + 0.25
		"volume": volume = 0.0 if volume > 0.9 else volume + 0.25
	AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))
	var file = ConfigFile.new()
	file.set_value("s", "quality", quality)
	file.set_value("s", "sens", sensitivity)
	file.set_value("s", "volume", volume)
	file.save("user://settings.cfg")
	settings_menu(back)

func load_settings():
	var file = ConfigFile.new()
	file.load("user://settings.cfg")
	sensitivity = file.get_value("s", "sens", 1.0)
	volume = file.get_value("s", "volume", 1.0)
	apply_quality(file.get_value("s", "quality", 1))
	AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))

func objective():
	match state.chapter:
		0:
			if state.weapons.is_empty():
				return "Цель: осмотрите аптеку и найдите оружие"
			if not state.flags.has("fuse"):
				return "Цель: найдите предохранитель в доме 17"
			return "Цель: откройте ворота больницы"
		1:
			return "Цель: найдите код от морга" if not state.flags.has("morgue") else "Цель: спуститесь в морг"
		2:
			if not state.taken.has("u_gate"):
				return "Цель: откройте шлюз тремя вентилями"
			return "Цель: победите Санитара и идите дальше" if not state.taken.has("dead_u_boss") else "Цель: выйдите из подземелья"
		_:
			return "Цель: уничтожьте Хор у вышки" if not state.taken.has("dead_f_boss") else "Цель: подойдите к передатчику"

func pause_menu():
	get_tree().paused = true
	hud.menu("Пауза", [["Продолжить", resume], ["Сохранить", save_and_resume],
		["Настройки", settings_menu.bind(pause_menu)], ["В главное меню", main_menu]])

func save_and_resume():
	save_game()
	resume()

func resume():
	hud.close_menu()
	get_tree().paused = false

func apply_quality(q):
	quality = q
	get_viewport().scaling_3d_scale = [0.55, 0.7, 0.9][q]
	Engine.max_fps = 30 if q == 0 else 60

func save_game():
	if player == null or state.hp <= 0:
		return
	var p = player.global_position
	state.pos = [p.x, p.y, p.z]
	var f = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))

func load_game():
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(data) != TYPE_DICTIONARY:
		message("Сохранение повреждено")
		return
	state = fresh_state()
	state.merge(data, true)
	for key in ["chapter", "hp", "medkits", "tapes"]:
		state[key] = int(state[key])
	for w in state.mags:
		state.mags[w] = int(state.mags[w])
		state.ammo[w] = int(state.ammo[w])
	start_chapter(state.chapter)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Diag.running(false)
		if player and not busy:
			save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED and player:
		Diag.running(true)

# ---------- уровни ----------

func clear_level():
	busy = true
	talk = []
	if voice_player:
		voice_player.stop()
	hud.sub_label.text = ""
	hud.release_all()
	menu_cam = null
	if level:
		level.queue_free()
	level = null
	player = null
	interactables = []
	triggers = []
	gates = {}
	exit_info = null

func start_chapter(i):
	clear_level()
	hud.close_menu()
	get_tree().paused = false
	state.chapter = i
	Diag.running(true)
	Diag.add("глава %d: строю уровень" % i)
	level = Node3D.new()
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
	var spawn = Levels.build(self, i)
	if state.pos != null:
		spawn = Vector3(state.pos[0], state.pos[1], state.pos[2])
	player = Player.new()
	player.game = self
	player.position = spawn
	level.add_child(player)
	busy = false
	Diag.add("глава %d: игрок создан" % i)
	hud.card(TITLES[i])
	add_rain(i)
	save_game()

func add_rain(chapter):
	if chapter == 1 or chapter == 2:
		return
	var rain = CPUParticles3D.new()
	rain.amount = 220
	rain.lifetime = 0.8
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(10, 0.2, 10)
	rain.position = Vector3(0, 7, 0)
	rain.direction = Vector3.DOWN
	rain.spread = 2.0
	rain.initial_velocity_min = 10.0
	rain.initial_velocity_max = 12.0
	var drop = BoxMesh.new()
	drop.size = Vector3(0.008, 0.28, 0.008)
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.45, 0.52, 0.65)
	drop.material = material
	rain.mesh = drop
	player.add_child(rain)

func next_chapter():
	state.chapter += 1
	state.pos = null
	start_chapter(state.chapter)

func environment(sky, fog, light, moon):
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var gradient = ProceduralSkyMaterial.new()
	gradient.sky_top_color = sky.darkened(0.5)
	gradient.sky_horizon_color = sky.lightened(0.12)
	gradient.ground_bottom_color = sky.darkened(0.7)
	gradient.ground_horizon_color = sky.lightened(0.12)
	env.sky = Sky.new()
	env.sky.sky_material = gradient
	env.fog_sky_affect = 0.25
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.6)
	env.ambient_light_energy = light
	env.fog_enabled = true
	env.fog_light_color = sky.lightened(0.15)
	env.fog_density = fog
	var we = WorldEnvironment.new()
	we.environment = env
	level.add_child(we)
	if moon:
		var sun = DirectionalLight3D.new()
		sun.rotation = Vector3(-0.9, 0.5, 0)
		sun.light_color = Color(0.6, 0.7, 1.0)
		sun.light_energy = 0.5
		sun.shadow_enabled = quality == 2
		level.add_child(sun)

# ---------- объекты уровня ----------

func interact(id, pos, prompt, action):
	interactables.append({"id": id, "pos": pos, "prompt": prompt, "action": action, "node": null})

func pickup(id, type, value, pos):
	if state.taken.has(id):
		return
	var model_id = {"weapon": value, "ammo": "ammo", "medkit": "medkit", "tape": "tape", "key": "ammo"}[type]
	var node = Models.prop(model_id)
	node.position = pos
	level.add_child(node)
	var titles = {"weapon": "Взять оружие", "ammo": "Патроны", "medkit": "Аптечка", "tape": "Кассета", "key": "Предохранитель"}
	interact(id, pos, titles[type], func():
		match type:
			"weapon":
				state.weapons.append(value)
				state.weapon = value
				state.mags[value] = Player.WEAPONS[value].mag
				state.ammo[value] += Player.WEAPONS[value].mag * 2
				player.show_weapon()
			"ammo": state.ammo[value] += {"pistol": 24, "shotgun": 12, "rifle": 60}[value]
			"medkit": state.medkits += 1
			"tape":
				state.tapes += 1
				say([["Кассета", value]])
			"key":
				state.flags[value] = true
				message("Получен предохранитель")
		sfx("pickup")
		node.queue_free()
		return true)

func note(id, pos, text):
	var node = Models.prop("note")
	node.position = pos
	level.add_child(node)
	interact("", pos, "Прочитать", func():
		message(text)
		hud.msg_time = 9.0
		return false)

func enemy(id, kind, pos):
	if id != "" and state.taken.has("dead_" + id):
		return
	var e = Enemy.new()
	e.game = self
	e.kind = kind
	e.id = id
	e.position = pos
	e.add_to_group("enemies")
	level.add_child(e)

func summon(pos):
	if get_tree().get_nodes_in_group("enemies").size() < 14:
		enemy("", "runner", pos)

func enemy_died(e):
	e.remove_from_group("enemies")
	if e.id != "":
		state.taken["dead_" + e.id] = true
	if e.is_boss():
		message("Босс повержен")
		save_game()

func noise(pos, radius = 28.0):
	get_tree().call_group("enemies", "hear", pos, radius)

func trigger(id, pos, radius, lines):
	triggers.append({"id": id, "pos": pos, "radius": radius, "lines": lines})

func exit_at(pos, radius, boss = ""):
	exit_info = {"pos": pos, "radius": radius, "boss": boss}
	var mark = OmniLight3D.new()
	mark.position = pos + Vector3(0, 2, 0)
	mark.light_color = Color(0.3, 1.0, 0.4)
	mark.light_energy = 2.0
	level.add_child(mark)

func open_node(id):
	if gates.has(id):
		gates[id].queue_free()
		gates.erase(id)
		state.taken[id] = true
		message("Шлюз открыт")
		save_game()

func nearest():
	var best = null
	var best_d = 2.4
	for it in interactables:
		var p = player.global_position + Vector3(0, 1, 0)
		var d = Vector2(it.pos.x - p.x, it.pos.z - p.z).length()
		if d < best_d:
			best = it
			best_d = d
	return best

func use():
	var it = nearest()
	if it and it.action.call():
		if it.id != "":
			state.taken[it.id] = true
		interactables.erase(it)
		save_game()

# ---------- диалоги и озвучка ----------

func sfx(kind):
	Snd.play(self, kind, -4.0)

func message(text):
	hud.message(text)

func speak(text):
	Diag.add("реплика: " + text.left(30))
	voice_player.stop()
	var recorded = Voice.find(text)
	if recorded:
		voice_player.stream = recorded
		voice_player.play()
		return recorded.get_length()
	var voices = DisplayServer.tts_get_voices_for_language("ru")
	if voices.size() > 0:
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(text, voices[0])
	return 0.0

func say(lines):
	sfx("static")
	talk.append_array(lines)

func keypad(title, done):
	get_tree().paused = true
	hud.keypad(title, done)

func _process(delta):
	if menu_cam and level:
		move_menu_camera(delta)
	if get_tree().paused:
		return
	if player == null or busy:
		return
	beat -= delta
	if beat <= 0.0:
		beat = 1.0
		var at = player.global_position
		Diag.add("fps %d, память %d МБ, позиция %d %d %d" % [Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576, at.x, at.y, at.z])
	talk_time -= delta
	if talk_time <= 0.0:
		if talk.size() > 0:
			var line = talk.pop_front()
			hud.sub_label.text = "%s: %s" % [line[0], line[1]]
			talk_time = 2.0 + line[1].length() * 0.065
			talk_time = max(talk_time, speak(line[1]) + 0.6)
		else:
			hud.sub_label.text = ""
	var p = player.global_position
	for tr in triggers:
		if not state.taken.has(tr.id) and Vector2(p.x - tr.pos.x, p.z - tr.pos.z).length() < tr.radius:
			state.taken[tr.id] = true
			say(tr.lines)
	if exit_info and Vector2(p.x - exit_info.pos.x, p.z - exit_info.pos.z).length() < exit_info.radius:
		if exit_info.boss == "" or state.taken.has("dead_" + exit_info.boss):
			next_chapter()
		else:
			message("Проход заблокирован: сначала победите босса")

func game_over():
	busy = true
	hud.release_all()
	get_tree().paused = true
	hud.menu("ВЫ ПОГИБЛИ", [["С начала главы", func():
		load_game()
		state.hp = 100
		state.pos = null
		start_chapter(state.chapter)], ["В главное меню", main_menu]])

# ---------- админ-панель ----------

func admin_login(code):
	if code == ADMIN_PASSWORD:
		admin_menu()
	else:
		message("Неверный пароль")

func admin_menu():
	if player == null:
		return
	get_tree().paused = true
	var items = [
		["Бессмертие: " + str(cheat_god), func():
			cheat_god = not cheat_god
			admin_menu()],
		["Беск. патроны: " + str(cheat_ammo), func():
			cheat_ammo = not cheat_ammo
			admin_menu()],
		["Всё оружие", func():
			for w in Player.WEAPONS:
				if not state.weapons.has(w):
					state.weapons.append(w)
				state.mags[w] = Player.WEAPONS[w].mag
				state.ammo[w] = 300
			state.weapon = "rifle"
			state.medkits = 9
			player.show_weapon()
			resume()],
		["Телепорт к выходу", func():
			player.global_position = exit_info.pos + Vector3(0, 0.2, 4) if exit_info else Vector3(0, 0.2, -80)
			resume()],
		["Убить врагов", func():
			for e in get_tree().get_nodes_in_group("enemies"):
				e.hit(99999.0, e.global_position)
			resume()],
		["Создать врага", func():
			enemy("", "walker", player.global_position - player.global_transform.basis.z * 6.0)
			resume()],
		["FPS: " + str(show_fps), func():
			show_fps = not show_fps
			admin_menu()],
		["Закрыть", resume],
	]
	for i in 4:
		items.append([TITLES[i], func():
			state.pos = null
			start_chapter(i)])
	for kind in ["bad", "good", "secret"]:
		items.append(["Концовка: " + kind, func(): play_ending(kind)])
	hud.menu("Панель разработчика", items, 3)

# ---------- концовки ----------

func choose_ending():
	get_tree().paused = true
	var items = [["Ответить голосу Веры", func(): play_ending("bad")],
		["Взорвать передатчик", func(): play_ending("good")]]
	if state.tapes >= 5:
		items.append(["Настроить на свою частоту", func(): play_ending("secret")])
	hud.menu("Передатчик гудит", items)

func actor(id, pos, skin, cloth, face = 0.0):
	var a = Models.humanoid(id, skin, cloth)
	a.position = pos
	a.rotation.y = face
	level.add_child(a)
	return a

func move_camera(pos, cam, target):
	cam.position = pos
	cam.look_at(target)

func play_ending(kind):
	clear_level()
	hud.close_menu()
	get_tree().paused = false
	level = Node3D.new()
	add_child(level)
	var mine = level
	environment(Color(0.04, 0.05, 0.09), 0.02, 0.7, true)
	Levels.box(self, Vector3(0, -0.5, 0), Vector3(80, 1, 80), Color(0.1, 0.12, 0.1))
	var tower = Node3D.new()
	tower.position = Vector3(0, 0, -12)
	level.add_child(tower)
	for i in 4:
		var s = 3.0 - i * 0.6
		Models.part(tower, Models.bx(Vector3(s, 3, s)), Vector3(0, 1.5 + i * 3.0, 0), Color(0.3, 0.12, 0.1))
	var hero = actor("hero", Vector3(-1, 0, -6), Color(0.8, 0.62, 0.5), Color(0.15, 0.2, 0.35))
	var vera = actor("vera", Vector3(2, 0, -8), Color(0.85, 0.7, 0.6), Color(0.6, 0.15, 0.15), PI)
	var cam = Camera3D.new()
	level.add_child(cam)
	cam.make_current()
	var light = OmniLight3D.new()
	light.position = Vector3(0, 6, -8)
	light.omni_range = 25.0
	light.light_energy = 2.0
	level.add_child(light)
	var shots
	if kind == "bad":
		shots = [
			[Vector3(5, 2, -2), Vector3(1, 1.8, -4), "Вера", "Ты ответил. Спасибо, Илюша. Теперь у нас есть твой голос."],
			[Vector3(-4, 1.6, -5), Vector3(-2, 1.6, -3), "Илья", "Подожди... почему тебя так много?"],
			[Vector3(0, 8, 8), Vector3(0, 14, 16), "Хор", "Из всех приёмников города: мы идём домой."]]
	elif kind == "good":
		shots = [
			[Vector3(4, 2, -3), Vector3(2, 1.7, -4), "Илья", "Прости, Вера. Настоящая ты просила не отвечать."],
			[Vector3(8, 5, 2), Vector3(10, 7, 4), "Илья", "Вышка падает. Голоса замолкают один за другим."],
			[Vector3(-3, 2, -2), Vector3(-5, 3, 2), "Вера", "Я была в бункере всё это время. Ты пришёл за мной."]]
	else:
		var wreck = Models.prop("ambulance")
		wreck.position = Vector3(7, 0, -5)
		wreck.rotation = Vector3(0, 0.6, 1.3)
		level.add_child(wreck)
		actor("hero", Vector3(6, 0.2, -3), Color(0.6, 0.55, 0.5), Color(0.15, 0.2, 0.35)).rotation.x = -PI / 2
		shots = [
			[Vector3(10, 3, 1), Vector3(8, 1.5, -1), "Илья", "Скорая. И за рулём... я."],
			[Vector3(-3, 1.7, -4), Vector3(-2, 1.7, -5), "Вера", "Грибница запомнила тебя по моим воспоминаниям. Ты эхо."],
			[Vector3(2, 2, -3), Vector3(0, 3, 0), "Илья", "Тогда эхо позовёт всех остальных за собой. И замолчит."],
			[Vector3(0, 6, 6), Vector3(0, 12, 12), "Вера", "Рассвет. В эфире тишина. Я буду помнить вас обоих."]]
	cam.position = shots[0][0]
	for i in shots.size():
		var shot = shots[i]
		cam.position = shot[0]
		var target = Vector3(0, 1.5, -8)
		cam.look_at(target)
		hud.sub_label.text = "%s: %s" % [shot[2], shot[3]]
		speak(shot[3])
		var tw = level.create_tween().set_parallel(true)
		tw.tween_method(move_camera.bind(cam, target), shot[0], shot[1], 6.0)
		Models.animate(hero, "walk" if i == 1 else "idle", 0.3)
		Models.animate(vera, "idle", 0.0)
		if kind == "bad":
			sfx("static" if i < 2 else "growl")
			light.light_color = Color(1, 0.15, 0.1)
			tw.tween_property(vera, "position", Vector3(0, 0, -6), 5.0)
			if i > 0:
				for j in 6:
					var copy = actor("vera", Vector3(-8 + j * 3.2, 0, -14 - i * 2), Color(0.85, 0.7, 0.6), Color(0.6, 0.15, 0.15), PI)
					tw.tween_property(copy, "position:z", -7.0, 6.0)
		elif kind == "good":
			if i == 1:
				sfx("boom")
				tw.tween_property(tower, "rotation:z", -1.5, 4.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			if i == 2:
				tw.tween_property(light, "light_color", Color(1.0, 0.75, 0.45), 4.0)
				tw.tween_property(vera, "position", Vector3(0, 0, -6), 4.0)
		else:
			light.light_color = Color(0.3, 0.9, 0.8)
			sfx("static" if i < 3 else "pickup")
			if i == 3:
				tw.tween_property(hero, "scale", Vector3(0.01, 0.01, 0.01), 5.0)
				tw.tween_property(light, "light_color", Color(1.0, 0.75, 0.45), 5.0)
		await get_tree().create_timer(6.5).timeout
		if level != mine:
			return
	DirAccess.remove_absolute(SAVE)
	var names = {"bad": "ПЛОХАЯ КОНЦОВКА: Ответ", "good": "ХОРОШАЯ КОНЦОВКА: Тишина", "secret": "СЕКРЕТНАЯ КОНЦОВКА: Эхо"}
	hud.sub_label.text = ""
	hud.menu(names[kind] + "\n\nИгру создал Владлен Карасов", [["В главное меню", main_menu]])
