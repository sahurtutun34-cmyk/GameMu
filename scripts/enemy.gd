extends CharacterBody3D

const Snd = preload("res://scripts/sound.gd")
const Models = preload("res://scripts/models.gd")

const KINDS = {
	"walker": {"hp": 70.0, "speed": 2.2, "dmg": 10, "scale": 1.0, "skin": Color(0.55, 0.6, 0.5), "cloth": Color(0.2, 0.22, 0.25)},
	"runner": {"hp": 50.0, "speed": 4.6, "dmg": 8, "scale": 0.9, "skin": Color(0.6, 0.35, 0.3), "cloth": Color(0.25, 0.08, 0.08)},
	"orderly": {"hp": 650.0, "speed": 2.6, "dmg": 25, "scale": 1.7, "skin": Color(0.5, 0.5, 0.45), "cloth": Color(0.75, 0.75, 0.7)},
	"choir": {"hp": 1100.0, "speed": 2.0, "dmg": 30, "scale": 2.4, "skin": Color(0.15, 0.1, 0.18), "cloth": Color(0.06, 0.02, 0.08)},
}

var game
var kind = "walker"
var id = ""
var info
var hp = 1.0
var model
var state = "idle"
var goal = Vector3.ZERO
var home = Vector3.ZERO
var t = 0.0
var think = 0.0
var attack_wait = 0.6
var stuck = 0.0
var sidestep = 0.0
var summon_wait = 9.0

func _ready():
	info = KINDS[kind]
	hp = info.hp
	home = position
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var shape = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.35 * info.scale
	cap.height = 1.8 * info.scale
	shape.shape = cap
	shape.position.y = cap.height / 2.0
	add_child(shape)
	model = Models.humanoid("boss" if is_boss() else "enemy", info.skin, info.cloth)
	model.scale = Vector3.ONE * info.scale
	add_child(model)
	t = randf() * 10.0

func is_boss():
	return kind in ["orderly", "choir"]

func hear(pos, radius):
	if state != "death" and global_position.distance_to(pos) < radius:
		goal = pos
		state = "chase"

func sees_player():
	var p = game.player
	var eye = global_position + Vector3(0, 1.5 * info.scale, 0)
	var target = p.cam.global_position
	var dist = eye.distance_to(target)
	if dist > (9.0 if p.crouching else 22.0):
		return false
	var forward = -global_transform.basis.z
	if state == "idle" and dist > 3.0 and forward.dot((target - eye).normalized()) < 0.2:
		return false
	var q = PhysicsRayQueryParameters3D.create(eye, target, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func hit(amount, point):
	if state == "death":
		return
	if point.y - global_position.y > 1.45 * info.scale:
		amount *= 2.0
	hp -= amount
	splash(point)
	goal = game.player.global_position
	state = "chase"
	if hp <= 0.0:
		state = "death"
		collision_layer = 0
		collision_mask = 1
		Snd.play(self, "growl", -6.0)
		game.enemy_died(self)

func splash(point):
	var fx = CPUParticles3D.new()
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 14
	fx.lifetime = 0.4
	fx.spread = 180.0
	fx.initial_velocity_min = 1.0
	fx.initial_velocity_max = 3.0
	var bit = BoxMesh.new()
	bit.size = Vector3.ONE * 0.05
	bit.material = Models.mat(Color(0.35, 0.02, 0.02))
	fx.mesh = bit
	get_parent().add_child(fx)
	fx.global_position = point
	fx.emitting = true
	get_tree().create_timer(1.0).timeout.connect(fx.queue_free)

func _physics_process(delta):
	if game.busy:
		return
	t += delta
	if state == "death":
		Models.animate(model, "death", t)
		return
	think -= delta
	var player_pos = game.player.global_position
	var dist = global_position.distance_to(player_pos)
	if think <= 0.0:
		think = 0.25
		if sees_player() or (is_boss() and dist < 30.0):
			if state == "idle":
				Snd.play(self, "growl", -8.0)
			state = "chase"
			goal = player_pos
		elif state == "idle" and randf() < 0.05:
			goal = home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	var to = goal - global_position
	to.y = 0.0
	var reach = 1.3 + 0.35 * info.scale
	var anim = "idle"
	velocity.x = 0.0
	velocity.z = 0.0
	if dist < reach and state == "chase":
		anim = "attack"
		rotation.y = atan2(-(player_pos.x - global_position.x), -(player_pos.z - global_position.z))
		attack_wait -= delta
		if attack_wait <= 0.0:
			attack_wait = 1.2
			game.player.damage(info.dmg)
	elif to.length() > 0.6:
		attack_wait = 0.6
		var dir = to.normalized()
		if sidestep > 0.0:
			sidestep -= delta
			dir = dir.rotated(Vector3.UP, 1.4)
		rotation.y = atan2(-dir.x, -dir.z)
		var speed = info.speed if state == "chase" else 0.9
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		anim = "walk"
		var before = global_position
		move_and_slide()
		if global_position.distance_to(before) < speed * delta * 0.3:
			stuck += delta
			if stuck > 0.4:
				stuck = 0.0
				sidestep = 0.8
		else:
			stuck = 0.0
	else:
		state = "idle"
	velocity.y = 0.0 if is_on_floor() else -6.0
	if anim != "walk":
		move_and_slide()
	Models.animate(model, anim, t)
	if kind == "choir" and state == "chase":
		summon_wait -= delta
		if summon_wait <= 0.0:
			summon_wait = 11.0
			game.summon(global_position + Vector3(randf_range(-6, 6), 0, randf_range(3, 7)))
