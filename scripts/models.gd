extends RefCounted
# Если есть res://models/<имя>.glb - берётся он, иначе временная фигура.

static func mat(color, glow = false):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow:
		m.emission_enabled = true
		m.emission = color
	return m

static var surfaces = {}

# Процедурные текстуры: кирпич для стен, зерно и пятна для земли.
static func surface(color, kind):
	var key = kind + color.to_html()
	if surfaces.has(key):
		return surfaces[key]
	if not surfaces.has("tex_" + kind):
		var noise = FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.06
		var img = Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			for x in 128:
				var v = 0.82 + noise.get_noise_2d(x, y) * 0.28 + noise.get_noise_2d(x * 6, y * 6) * 0.12
				if kind == "wall":
					var row = y / 16
					if y % 16 < 2 or (x + (row % 2) * 16) % 32 < 2:
						v *= 0.55
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		surfaces["tex_" + kind] = ImageTexture.create_from_image(img)
	var material = StandardMaterial3D.new()
	material.albedo_color = color.lightened(0.12)
	material.albedo_texture = surfaces["tex_" + kind]
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * (0.45 if kind == "wall" else 0.2)
	material.roughness = 0.95 if kind == "wall" else 0.55
	surfaces[key] = material
	return material

static func part(parent, mesh, pos, color, glow = false):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func bx(size):
	var m = BoxMesh.new()
	m.size = size
	return m

static func cyl(r_top, r_bottom, h):
	var m = CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = 8
	return m

static func ball(r):
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 6
	return m

static func external(id):
	var path = "res://models/%s.glb" % id
	if ResourceLoader.exists(path):
		return load(path).instantiate()
	return null

const CH = "res://models/character/"
# модель Kenney, нужный размер (м), по какой оси мерить, разворот
const PROPS = {
	"pistol": ["weapons/blaster-b", 0.25, 2, 0.0], "shotgun": ["weapons/blaster-d", 0.55, 2, 0.0],
	"rifle": ["weapons/blaster-p", 0.52, 2, 0.0], "ammo": ["weapons/clip-large", 0.35, 1, 0.0],
	"car": ["cars/sedan", 4.2, 2, 0.0], "van": ["cars/van", 4.4, 2, 0.0], "police": ["cars/police", 4.2, 2, 0.0],
	"taxi": ["cars/taxi", 4.2, 2, 0.0], "ambulance": ["cars/ambulance", 5.0, 2, 0.0],
	"tree": ["city/tree-large", 5.5, 1, 0.0], "tree_small": ["city/tree-small", 4.0, 1, 0.0],
	"house_a": ["city/building-type-a", 7.0, 1, 0.0], "house_f": ["city/building-type-f", 7.0, 1, 0.0],
	"house_k": ["city/building-type-k", 7.0, 1, 0.0],
}

static func bounds(node, xf = Transform3D.IDENTITY, acc = []):
	if node is MeshInstance3D and node.mesh:
		var box = xf * node.mesh.get_aabb()
		if acc.is_empty():
			acc.append(box)
		else:
			acc[0] = acc[0].merge(box)
	for c in node.get_children():
		if c is Node3D:
			bounds(c, xf * c.transform, acc)
	return acc

static func kit(id):
	var info = PROPS[id]
	var path = "res://models/%s.glb" % info[0]
	if not ResourceLoader.exists(path):
		return null
	var inst = load(path).instantiate()
	var root = Node3D.new()
	root.add_child(inst)
	var acc = bounds(inst, Transform3D.IDENTITY, [])
	if acc.is_empty():
		return root
	var box = acc[0]
	var k = info[1] / max(box.size[info[2]], 0.001)
	var center = box.get_center()
	if not id in ["pistol", "shotgun", "rifle", "ammo"]:
		center.y = box.position.y
	var basis = Basis(Vector3.UP, info[3]).scaled(Vector3.ONE * k)
	inst.transform = Transform3D(basis, -(basis * center))
	return root

static func find_skeleton(node):
	var list = node.find_children("*", "Skeleton3D", true, false)
	return list[0] if list.size() > 0 else null

static func clip(file, word):
	var scene = load(CH + file + ".fbx").instantiate()
	var best = null
	for ap in scene.find_children("*", "AnimationPlayer", true, false):
		for a in ap.get_animation_list():
			var anim = ap.get_animation(a)
			if word in a.to_lower():
				best = anim
				break
			if best == null or anim.length > best.length:
				best = anim
	scene.free()
	return best

static func survivor(skin_name):
	if not ResourceLoader.exists(CH + "characterMedium.fbx"):
		return null
	var inst = load(CH + "characterMedium.fbx").instantiate()
	var material = StandardMaterial3D.new()
	material.albedo_texture = load(CH + skin_name + ".png")
	for mesh in inst.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	for old in inst.find_children("*", "AnimationPlayer", true, false):
		old.free()
	var root = Node3D.new()
	root.add_child(inst)
	var skel = find_skeleton(inst)
	if skel == null:
		return root
	# рост считаем по костям и приводим к 1.75 м
	var xf = Transform3D.IDENTITY
	var n = skel
	while n != root:
		xf = n.transform * xf
		n = n.get_parent()
	var low = INF
	var high = -INF
	for i in skel.get_bone_count():
		var y = (xf * skel.get_bone_global_rest(i).origin).y
		low = min(low, y)
		high = max(high, y)
	if high - low > 0.001:
		var k = 1.75 / ((high - low) * 1.12)
		inst.scale *= k
		inst.position.y = -low * k
	inst.rotation.y = PI
	var player = AnimationPlayer.new()
	player.name = "Anim"
	inst.add_child(player)
	var library = AnimationLibrary.new()
	for word in ["idle", "run"]:
		var source = clip(word, word)
		if source == null:
			continue
		var anim = source.duplicate(true)
		anim.loop_mode = Animation.LOOP_LINEAR
		for t in anim.get_track_count():
			var bone = anim.track_get_path(t).get_concatenated_subnames()
			if bone != &"":
				anim.track_set_path(t, NodePath(str(inst.get_path_to(skel)) + ":" + str(bone)))
		library.add_animation(word, anim)
	player.add_animation_library("", library)
	root.set_meta("kenney", player)
	return root

static func humanoid(id, skin, cloth):
	if id in ["enemy", "boss", "hero", "vera"]:
		var skins = {"enemy": ["zombieA", "zombieC"].pick_random(), "boss": "zombieC", "hero": "survivorMaleB", "vera": "survivorFemaleA"}
		var model = survivor(skins[id])
		if model:
			return model
	var root = Node3D.new()
	var ext = external(id)
	if ext:
		ext.rotation.y = PI
		root.add_child(ext)
		return root
	part(root, cyl(0.22, 0.3, 0.75), Vector3(0, 1.1, 0), cloth)
	part(root, ball(0.17), Vector3(0, 1.65, 0), skin)
	for side in [-1, 1]:
		part(root, ball(0.025), Vector3(side * 0.06, 1.68, -0.16), Color(1, 0.8, 0.3), true)
		for limb in [["arm", 0.34, 1.4], ["leg", 0.13, 0.75]]:
			var pivot = Node3D.new()
			pivot.name = limb[0] + ("L" if side < 0 else "R")
			pivot.position = Vector3(side * limb[1], limb[2], 0)
			root.add_child(pivot)
			part(pivot, cyl(0.08, 0.07, 0.72), Vector3(0, -0.36, 0), skin if limb[0] == "arm" else cloth.darkened(0.3))
	return root

static func animate(root, state, t):
	if root.has_meta("kenney"):
		var player = root.get_meta("kenney")
		if state == "death":
			player.pause()
			root.rotation.x = move_toward(root.rotation.x, -PI / 2.0, 0.08)
			return
		var clip_name = "idle" if state == "idle" else "run"
		player.speed_scale = {"idle": 1.0, "walk": 0.6, "attack": 1.7}.get(state, 1.0)
		if player.has_animation(clip_name) and player.is_inside_tree() and player.current_animation != clip_name:
			player.play(clip_name, 0.2)
		return
	var players = root.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		var ap = players[0]
		for a in ap.get_animation_list():
			if state in a.to_lower():
				if ap.current_animation != a:
					ap.play(a, 0.2)
				return
		return
	var swing = sin(t * 6.0) * (0.6 if state == "walk" else 0.04)
	for limb in ["armL", "armR", "legL", "legR"]:
		var n = root.get_node_or_null(limb)
		if n:
			var dir = 1.0 if limb in ["armL", "legR"] else -1.0
			n.rotation.x = swing * dir
			if limb.begins_with("arm") and state == "attack":
				n.rotation.x = 1.6 + sin(t * 14.0) * 0.5
	if state == "death":
		root.rotation.x = move_toward(root.rotation.x, -PI / 2.0, 0.08)

static func prop(id):
	var ext = external(id)
	if ext:
		return ext
	if PROPS.has(id):
		var model = kit(id)
		if model:
			return model
	var root = Node3D.new()
	match id:
		"car":
			part(root, bx(Vector3(2, 0.7, 4.2)), Vector3(0, 0.75, 0), Color(0.3, 0.16, 0.12))
			part(root, bx(Vector3(1.8, 0.6, 2.0)), Vector3(0, 1.4, 0.3), Color(0.14, 0.17, 0.2))
			for x in [-1.0, 1.0]:
				for z in [-1.4, 1.4]:
					part(root, cyl(0.4, 0.4, 0.3), Vector3(x, 0.4, z), Color(0.03, 0.03, 0.03)).rotation.z = PI / 2.0
		"tree":
			part(root, cyl(0.18, 0.3, 3.0), Vector3(0, 1.5, 0), Color(0.18, 0.12, 0.08))
			for i in 3:
				part(root, cyl(0.0, 1.8 - i * 0.4, 2.0), Vector3(0, 3.0 + i * 1.1, 0), Color(0.05, 0.14, 0.09))
		"medkit":
			part(root, bx(Vector3(0.45, 0.25, 0.3)), Vector3.ZERO, Color(0.85, 0.85, 0.85))
			part(root, bx(Vector3(0.22, 0.27, 0.07)), Vector3.ZERO, Color(0.8, 0.05, 0.05), true)
		"ammo":
			part(root, bx(Vector3(0.35, 0.22, 0.25)), Vector3.ZERO, Color(0.45, 0.4, 0.1), true)
		"tape":
			part(root, bx(Vector3(0.3, 0.06, 0.2)), Vector3.ZERO, Color(0.1, 0.9, 0.8), true)
		"note":
			part(root, bx(Vector3(0.3, 0.02, 0.4)), Vector3.ZERO, Color(0.9, 0.85, 0.65), true)
		"pistol":
			part(root, bx(Vector3(0.06, 0.09, 0.28)), Vector3.ZERO, Color(0.12, 0.12, 0.13))
			part(root, bx(Vector3(0.05, 0.14, 0.07)), Vector3(0, -0.09, 0.09), Color(0.2, 0.12, 0.07))
		"shotgun":
			part(root, cyl(0.035, 0.035, 0.7), Vector3(0, 0.02, -0.15), Color(0.1, 0.1, 0.1)).rotation.x = PI / 2.0
			part(root, bx(Vector3(0.07, 0.1, 0.35)), Vector3(0, -0.04, 0.2), Color(0.25, 0.13, 0.06))
		"rifle":
			part(root, bx(Vector3(0.07, 0.11, 0.6)), Vector3.ZERO, Color(0.14, 0.15, 0.12))
			part(root, cyl(0.02, 0.02, 0.35), Vector3(0, 0.02, -0.45), Color(0.08, 0.08, 0.08)).rotation.x = PI / 2.0
			part(root, bx(Vector3(0.05, 0.22, 0.1)), Vector3(0, -0.14, -0.05), Color(0.1, 0.1, 0.1))
		_:
			part(root, bx(Vector3(0.5, 0.5, 0.5)), Vector3.ZERO, Color(0.4, 0.4, 0.4))
	return root
