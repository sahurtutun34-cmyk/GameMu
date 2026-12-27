extends CharacterBody3D

const Snd = preload("res://scripts/sound.gd")
const Models = preload("res://scripts/models.gd")

const WEAPONS = {
	"pistol": {"title": "Пистолет", "mag": 12, "dmg": 25.0, "rate": 0.3, "reload": 1.2, "pellets": 1, "spread": 0.015, "kick": 0.025, "auto": false, "sound": "shot"},
	"shotgun": {"title": "Дробовик", "mag": 6, "dmg": 16.0, "rate": 0.85, "reload": 2.0, "pellets": 8, "spread": 0.07, "kick": 0.08, "auto": false, "sound": "shotgun"},
	"rifle": {"title": "Автомат", "mag": 30, "dmg": 20.0, "rate": 0.11, "reload": 1.8, "pellets": 1, "spread": 0.025, "kick": 0.018, "auto": true, "sound": "rifle"},
}

var game
var cam
var shape
var gun_root
var flash
var torch
var move_input = Vector2.ZERO
var aiming = false
var running = false
var crouching = false
var firing = false
var trigger_used = false
var cooldown = 0.0
var reloading = 0.0
var recoil = 0.0
var step_dist = 0.0

func _ready():
	collision_layer = 2
	collision_mask = 1 | 4
	shape = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.85
	add_child(shape)
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 75.0
	cam.far = 120.0
	add_child(cam)
	torch = SpotLight3D.new()
	torch.spot_range = 24.0
	torch.spot_angle = 32.0
	torch.light_energy = 4.5
	cam.add_child(torch)
	gun_root = Node3D.new()
	cam.add_child(gun_root)
	flash = OmniLight3D.new()
	flash.light_color = Color(1, 0.7, 0.3)
	flash.light_energy = 4.0
	flash.position = Vector3(0.2, -0.1, -0.9)
	flash.visible = false
	cam.add_child(flash)
	cam.make_current()
	show_weapon()

func show_weapon():
	for c in gun_root.get_children():
		c.queue_free()
	var w = game.state.weapon
	if w != "":
		var gun = Models.prop(w)
		gun_root.add_child(gun)
		darken(gun)

func darken(node):
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var source = node.get_active_material(i)
			if source is BaseMaterial3D:
				var copy = source.duplicate()
				copy.albedo_color = Color(0.32, 0.34, 0.38)
				node.set_surface_override_material(i, copy)
	for child in node.get_children():
		darken(child)

func look(delta_px):
	var sens = 0.0022 if aiming else 0.0045
	rotation.y -= delta_px.x * sens
	cam.rotation.x = clamp(cam.rotation.x - delta_px.y * sens, -1.4, 1.4)

func reload():
	var w = game.state.weapon
	if w == "" or reloading > 0.0:
		return
	if game.state.mags[w] >= WEAPONS[w].mag or (game.state.ammo[w] <= 0 and not game.cheat_ammo):
		return
	reloading = WEAPONS[w].reload
	Snd.play(self, "reload", -6.0)

func next_weapon():
	var owned = game.state.weapons
	if owned.size() < 2:
		return
	game.state.weapon = owned[(owned.find(game.state.weapon) + 1) % owned.size()]
	reloading = 0.0
	show_weapon()

func heal():
	if game.state.medkits > 0 and game.state.hp < 100:
		game.state.medkits -= 1
		game.state.hp = min(100, game.state.hp + 50)
		Snd.play(self, "pickup")

func damage(amount):
	if game.cheat_god or game.busy:
		return
	game.state.hp -= amount
	Snd.play(self, "hurt", -4.0)
	game.hud.flash_damage()
	if game.state.hp <= 0:
		game.game_over()

func shoot():
	var id = game.state.weapon
	var w = WEAPONS[id]
	if game.state.mags[id] <= 0:
		Snd.play(self, "empty")
		cooldown = 0.3
		reload()
		return
	if not game.cheat_ammo:
		game.state.mags[id] -= 1
	cooldown = w.rate
	Snd.play(self, w.sound, -5.0)
	var spread = w.spread * (0.35 if aiming else 1.0) * (0.7 if crouching else 1.0)
	var space = get_world_3d().direct_space_state
	var from = cam.global_position
	for i in w.pellets:
		var dir = -cam.global_transform.basis.z
		dir += cam.global_transform.basis.x * randf_range(-spread, spread)
		dir += cam.global_transform.basis.y * randf_range(-spread, spread)
		var q = PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 70.0, 1 | 4, [get_rid()])
		var r = space.intersect_ray(q)
		if r and r.collider.has_method("hit"):
			r.collider.hit(w.dmg, r.position)
			game.hud.hit_marker()
	recoil += w.kick * (0.6 if aiming else 1.0)
	cam.rotation.x = min(1.4, cam.rotation.x + w.kick)
	rotation.y += randf_range(-w.kick, w.kick) * 0.4
	flash.visible = true
	get_tree().create_timer(0.05, false).timeout.connect(func(): flash.visible = false)
	game.noise(global_position)

func _physics_process(delta):
	if game.busy:
		return
	var id = game.state.weapon
	cooldown -= delta
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			var need = WEAPONS[id].mag - game.state.mags[id]
			if not game.cheat_ammo:
				need = min(need, game.state.ammo[id])
				game.state.ammo[id] -= need
			game.state.mags[id] += need
	var fire_now = firing or Input.is_physical_key_pressed(KEY_F)
	if not fire_now:
		trigger_used = false
	elif id != "" and cooldown <= 0.0 and reloading <= 0.0 and (WEAPONS[id].auto or not trigger_used):
		trigger_used = true
		shoot()
	var input = move_input
	input.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	input.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	input = input.limit_length(1.0)
	var speed = 4.0
	if crouching:
		speed = 2.0
	elif aiming:
		speed = 2.4
	elif running:
		speed = 6.5
	var dir = transform.basis * Vector3(input.x, 0, input.y)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	var flat = Vector2(velocity.x, velocity.z).length()
	step_dist += flat * delta
	if step_dist > 2.0:
		step_dist = 0.0
		Snd.play(self, "step", -20.0 if crouching else -10.0)
		if running and not crouching:
			game.noise(global_position, 9.0)
	cam.position.y = lerp(cam.position.y, 1.0 if crouching else 1.6, delta * 10.0)
	shape.shape.height = 1.1 if crouching else 1.7
	shape.position.y = shape.shape.height / 2.0
	cam.fov = lerp(cam.fov, 50.0 if aiming else 75.0, delta * 10.0)
	recoil = lerp(recoil, 0.0, delta * 9.0)
	var target = Vector3(0, -0.13, -0.45) if aiming else Vector3(0.14, -0.17, -0.52)
	if reloading > 0.0:
		target.y -= 0.25
	gun_root.position = gun_root.position.lerp(target + Vector3(0, 0, recoil * 2.0), delta * 14.0)
