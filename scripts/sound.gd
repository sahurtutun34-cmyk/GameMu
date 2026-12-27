extends RefCounted
# Все звуки синтезируются в коде, внешние файлы не нужны.

const RATE = 22050
static var cache = {}

static func stream(kind):
	if cache.has(kind):
		return cache[kind]
	var dur = {"shot": 0.25, "shotgun": 0.45, "rifle": 0.15, "reload": 0.5, "empty": 0.08, "step": 0.09,
		"growl": 0.8, "hurt": 0.3, "pickup": 0.25, "door": 0.7, "static": 1.2, "drone": 4.0, "boom": 1.6}[kind]
	var n = int(RATE * dur)
	var data = PackedByteArray()
	data.resize(n * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var low = 0.0
	for i in n:
		var t = float(i) / RATE
		var k = 1.0 - float(i) / n
		var noise = rng.randf_range(-1.0, 1.0)
		low = lerp(low, noise, 0.08)
		var v = 0.0
		match kind:
			"shot": v = (noise * 0.6 + low * 2.0) * pow(k, 4)
			"shotgun": v = (noise * 0.5 + low * 3.0) * pow(k, 3)
			"rifle": v = noise * pow(k, 3) * 0.8
			"reload": v = noise * 0.5 if (t < 0.04 or (t > 0.3 and t < 0.36)) else 0.0
			"empty": v = noise * k * 0.3
			"step": v = low * 2.0 * k * k
			"growl": v = (sin(TAU * 70.0 * t + sin(TAU * 11.0 * t) * 4.0) * 0.6 + low) * sin(PI * t / dur)
			"hurt": v = sin(TAU * (220.0 - 300.0 * t) * t) * k
			"pickup": v = sin(TAU * (600.0 + 1600.0 * t) * t) * k * 0.4
			"door": v = (sin(TAU * 90.0 * t + sin(TAU * 7.0 * t) * 8.0) * 0.3 + low) * k
			"static": v = noise * 0.25 * (0.5 + 0.5 * sin(TAU * 5.0 * t))
			"drone": v = sin(TAU * 55.0 * t) * 0.18 + sin(TAU * 55.5 * t) * 0.18 + low * 0.25
			"boom": v = (low * 4.0 + noise * 0.2) * pow(k, 2)
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 30000.0))
	if kind == "drone":
		# Запас после конца петли: без него Android читал за пределами записи и вылетал.
		data.append_array(data.slice(0, 2048))
	var s = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if kind == "drone":
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	cache[kind] = s
	return s

static func play(parent, kind, db = 0.0):
	load("res://scripts/diag.gd").add("звук " + kind)
	var p = AudioStreamPlayer.new()
	p.stream = stream(kind)
	p.volume_db = db
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p
