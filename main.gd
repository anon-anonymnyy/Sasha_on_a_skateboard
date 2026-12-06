extends Node3D
# «Саша на борде» — сборка 2 «Первые деньги»

const WALK := 5.0
const RUN := 8.5
const SKATE_MAX := 14.0
const GRAVITY := 24.0
const JUMP_V := 8.0
const STICK_R := 90.0
const MODEL_SCALE := 1.05
const SKATE_LIFT := 0.12
const LOOPING := ["idle", "walk", "run", "jog", "fall", "skate_ride", "skate_push", "skate_stand"]
const SAVE_PATH := "user://save.json"
const TRICKS := [
	{"id": "kickflip", "name": "Кикфлип", "pts": 300},
	{"id": "shuvit", "name": "Шув-ит", "pts": 250},
	{"id": "heelflip", "name": "Хилфлип", "pts": 400},
	{"id": "flip360", "name": "360 флип", "pts": 700}]
const QUESTS := [
	{"t": "Собери 10 монет", "k": "coins_got", "n": 10, "r": 100, "u": ""},
	{"t": "Проедь 300 м на скейте", "k": "dist", "n": 300, "r": 150, "u": "shuvit"},
	{"t": "Сделай 5 трюков", "k": "tricks", "n": 5, "r": 200, "u": ""},
	{"t": "Собери 40 монет", "k": "coins_got", "n": 40, "r": 300, "u": ""},
	{"t": "Сделай 15 трюков", "k": "tricks", "n": 15, "r": 400, "u": "heelflip"},
	{"t": "Набери 3000 очков за трюки", "k": "score", "n": 3000, "r": 600, "u": "flip360"},
	{"t": "Проедь 2000 м на скейте", "k": "dist", "n": 2000, "r": 800, "u": ""},
	{"t": "Заедь в скейт-парк (справа по улице)", "k": "park", "n": 1, "r": 200, "u": ""},
	{"t": "Набери 8000 очков за трюки", "k": "score", "n": 8000, "r": 1000, "u": ""}]
const UPGRADES := [
	{"name": "Покрасить забор", "cost": 500, "inc": 30},
	{"name": "Клумбы у дома", "cost": 1200, "inc": 60},
	{"name": "Лавочка и фонарь", "cost": 2500, "inc": 120},
	{"name": "Мастерская во дворе", "cost": 5000, "inc": 250},
	{"name": "Своя лавка", "cost": 10000, "inc": 500}]
const MAX_OFFLINE_H := 8.0

var player: CharacterBody3D
var visual: Node3D
var model: Node3D
var board: Node3D
var anim: AnimationPlayer
var cam_pivot: Node3D
var cam: Camera3D
var hud: Control

var state := "select"   # select / play
var char_id := ""
var coins := 0
var streak := 0
var last_day := 0
var popup := false
var popup_reward := 0

var yaw := 0.0
var pitch := -0.2
var heading := 0.0
var skating := false
var skate_speed := 0.0
var mount_t := 0.0
var push_t := 0.0
var push_cd := 2.5
var boost := 0.0
var vel := Vector3.ZERO
var was_on_floor := true
var land_t := 0.0
var punch_t := 0.0
var punch_n := 0
var trick_t := 0.0
var cur_anim := ""
var prev_pos := Vector3.ZERO
var cur_pos := Vector3.ZERO

var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var stick_vec := Vector2.ZERO
var look_id := -1
var coin_nodes: Array = []
var coin_respawn: Array = []
var brake_id := -1
var tricks_open: Array = ["kickflip"]
var trick_sel := 0
var trick_active := false
var trick_dur := 0.6
var trick_def: Dictionary = {}
var stats: Dictionary = {"coins_got": 0, "dist": 0.0, "tricks": 0, "score": 0, "park": 0, "birds": 0}
var quest_i := 0
var owned: Array = []
var last_collect := 0
var panel := ""
var toast := ""
var toast_t := 0.0
var quest_timer := 0.0
var fence_mats: Array = []
var roof_mat: StandardMaterial3D
var upgrade_nodes: Dictionary = {}
var trick_pending := 0
var vis_h := 0.0
var vis_up := Vector3.UP
var font: Font

func _ready() -> void:
	font = ThemeDB.fallback_font
	_load_save()
	if last_collect == 0:
		last_collect = int(Time.get_unix_time_from_system())
	_build_env()
	_build_world()
	_build_skatepark()
	_build_player()
	_build_hud()
	_build_story()
	_build_dojo()
	_build_poles()
	_build_port()
	_build_garages()
	_build_fences()
	_build_audio()
	_build_stones()
	_build_birds()
	_set_step(story)
	_apply_upgrades()
	_check_daily()
	if char_id != "":
		_spawn_model(char_id)
		state = "play"

# ---------------- сохранение ----------------
func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) == TYPE_DICTIONARY:
		coins = int(data.get("coins", 0))
		streak = int(data.get("streak", 0))
		last_day = int(data.get("last_day", 0))
		char_id = str(data.get("char", ""))
		tricks_open = data.get("tricks_open", ["kickflip"])
		quest_i = int(data.get("quest_i", 0))
		owned = data.get("owned", [])
		last_collect = int(data.get("last_collect", 0))
		story = int(data.get("story", 0))
		snd_on = bool(data.get("snd", true))
		gear = data.get("gear", [])
		stones = int(data.get("stones", 3))
		balls = int(data.get("balls", 0))
		debt_paid = int(data.get("debt_paid", 0))
		shop_id = str(data.get("shop_id", ""))
		rival_shop = str(data.get("rival_shop", ""))
		memos = data.get("memos", [])
		debt_sum = int(data.get("debt_sum", 0))
		shop2 = str(data.get("shop2", ""))
		hero_t = int(data.get("hero_t", 0))
		var st = data.get("stats", {})
		if typeof(st) == TYPE_DICTIONARY:
			for k in stats.keys():
				stats[k] = st.get(k, stats[k])

var save_dirty := false
var save_wait := 0.0

func _save() -> void:
	save_dirty = true

func _save_tick(d: float) -> void:
	if not save_dirty:
		return
	save_wait += d
	if save_wait >= 4.0:
		_save_now()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if save_dirty:
			_save_now()

func _save_now() -> void:
	save_dirty = false
	save_wait = 0.0
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"coins": coins, "streak": streak, "last_day": last_day, "char": char_id, "tricks_open": tricks_open, "quest_i": quest_i, "owned": owned, "last_collect": last_collect, "story": story, "snd": snd_on, "gear": gear, "stones": stones, "balls": balls, "stats": stats, "debt_paid": debt_paid, "shop_id": shop_id, "rival_shop": rival_shop, "memos": memos, "debt_sum": debt_sum, "shop2": shop2, "hero_t": hero_t}))

func _check_daily() -> void:
	var today := int(Time.get_unix_time_from_system() / 86400.0)
	if last_day == today:
		return
	if last_day == today - 1:
		streak += 1
	else:
		streak = 1
	last_day = today
	popup_reward = 100 * mini(streak, 7)
	popup = true
	_save()

# ---------------- окружение ----------------
func _build_env() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.5, 0.85)
	sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_bottom_color = Color(0.5, 0.6, 0.5)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.86, 0.95)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	add_child(sun)

func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _box(pos: Vector3, size: Vector3, c: Color, collide := true, rot := Vector3.ZERO) -> Node3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	body.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
	add_child(body)
	return body

func _tree(x: float, z: float, h := 4.0) -> void:
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.25
	cm.height = h * 0.5
	trunk.mesh = cm
	trunk.material_override = _mat(Color(0.4, 0.27, 0.15))
	trunk.position = Vector3(x, h * 0.25, z)
	add_child(trunk)
	var gv := 0.9 + fposmod(x * 0.37 + z * 0.21, 0.2)
	for j in range(3):
		var c2 := MeshInstance3D.new()
		var s2 := SphereMesh.new()
		s2.radius = h * 0.27
		s2.height = h * 0.54
		s2.radial_segments = 12
		s2.rings = 6
		c2.mesh = s2
		c2.material_override = _mat(Color(0.18 * gv, 0.5 * gv + j * 0.03, 0.17 * gv))
		var aj := float(j) * 2.1 + x
		c2.position = Vector3(x + cos(aj) * h * 0.26, h * (0.68 + 0.07 * float(j)), z + sin(aj) * h * 0.26)
		add_child(c2)
	var crown := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = h * 0.4
	sm.height = h * 0.8
	sm.radial_segments = 14
	sm.rings = 7
	crown.mesh = sm
	crown.material_override = _mat(Color(0.2, 0.55, 0.2))
	crown.position = Vector3(x, h * 0.75, z)
	tree_tops.append(Vector3(x, h * 1.04, z))
	add_child(crown)
	var col := StaticBody3D.new()
	col.position = Vector3(x, h * 0.25, z)
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.25
	shp.height = h * 0.5
	cs.shape = shp
	col.add_child(cs)
	add_child(col)

func _house(x: float, z: float, w: float, d: float, h: float, wall: Color, roof: Color, face_z: float) -> MeshInstance3D:
	_box(Vector3(x, h * 0.5, z), Vector3(w, h, d), wall)
	var rm := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(w + 0.8, 2.2, d + 0.8)
	rm.mesh = pm
	rm.material_override = _mat(roof)
	rm.position = Vector3(x, h + 1.1, z)
	add_child(rm)
	# дверь и окна на стороне face_z (+1 или -1)
	var fz := z + face_z * (d * 0.5 + 0.03)
	_box(Vector3(x, 1.1, fz), Vector3(1.2, 2.2, 0.08), Color(0.45, 0.28, 0.15), false)
	_box(Vector3(x - w * 0.3, h * 0.55, fz), Vector3(1.3, 1.2, 0.08), Color(0.6, 0.8, 0.95), false)
	_box(Vector3(x + w * 0.3, h * 0.55, fz), Vector3(1.3, 1.2, 0.08), Color(0.6, 0.8, 0.95), false)
	return rm

func _build_world() -> void:
	# земля
	var ground := _box(Vector3(0, -0.5, 0), Vector3(400, 1, 400), Color(0.35, 0.62, 0.3))
	_skin(ground, "grass", 6.0)
	# дорожка во дворе, тротуар, дорога «Липовая»
	_skin(_box(Vector3(0, 0.02, 3), Vector3(3, 0.04, 14), Color.WHITE, false), "pave", 3.0)
	_skin(_box(Vector3(0, 0.02, 12), Vector3(200, 0.04, 4), Color.WHITE), "pave", 4.0)
	_skin(_box(Vector3(0, 0.02, 20), Vector3(200, 0.04, 10), Color.WHITE), "asphalt", 6.0)
	for i in range(-9, 10):
		_box(Vector3(i * 10.0, 0.05, 20), Vector3(4, 0.02, 0.25), Color(0.95, 0.95, 0.9), false)
	_skin(_box(Vector3(0, 0.02, 28), Vector3(200, 0.04, 4), Color.WHITE), "pave", 4.0)
	# дом бабушки и двор
	_grandma_house()
	# забор
	_yard_fence(Vector2(-15, -16.2), Vector2(15, -16.2))
	_yard_fence(Vector2(-15, -16.2), Vector2(-15, 10))
	_yard_fence(Vector2(15, -16.2), Vector2(15, 10))
	_yard_fence(Vector2(-15, 10), Vector2(-2.5, 10))
	_yard_fence(Vector2(2.5, 10), Vector2(15, 10))
	# деревья
	_tree_or("tree_linden", -12, 4, 4.5, 0.8)
	_tree_or("tree_maple", 11, -6, 5.0, 0.8)
	_tree_or("tree_linden", 12, 6, 4.0, 0.7)
	_tree_or("tree_spruce", -13.2, -13, 4.5, 0.7)
	for i in range(-6, 7):
		if i % 2 == 0:
			_tree_or("tree_maple" if (i / 2) % 2 == 0 else "tree_linden", i * 14.0, 14.5, 4.0, 0.75)
	# соседние дома
	var wc := [Color(0.85, 0.6, 0.55), Color(0.6, 0.75, 0.85), Color(0.9, 0.85, 0.5), Color(0.7, 0.85, 0.65)]
	for i in range(-4, 5):
		if i == 0:
			continue
		if i != 3 and i != 4 and i != -3:
			if _new_house(HM_LIST[(i + 8) % HM_LIST.size()], i * 22.0, -9.0, 1.0):
				pass
			elif not _house_tex(i * 22.0, -9.0, 7.5 + float(absi(i) % 2) * 1.5, 1.0, HUES[(i + 8) % HUES.size()]):
				_house(i * 22.0, -9.0, 10, 7, 4.2 + (i % 2) * 0.8, wc[absi(i) % 4], Color(0.35, 0.25, 0.25), 1.0)
		if i != -3 and i != -2:
			if _new_house(HM_LIST[(i + 11) % HM_LIST.size()], i * 22.0 + 6, 37.5, -1.0):
				pass
			elif not _house_tex(i * 22.0 + 6, 36.0, 8.0 + float(absi(i) % 3) * 0.6, -1.0, HUES[(i + 11) % HUES.size()]):
				_house(i * 22.0 + 6, 36.0, 10, 7, 5.0, wc[(absi(i) + 1) % 4], Color(0.3, 0.3, 0.38), -1.0)
	_build_market()
	_build_shop()
	_build_city()
	# скейт-элементы во дворе
	_box(Vector3(6, 0.45, 3), Vector3(3, 0.3, 4), Color(0.7, 0.55, 0.35), true, Vector3(0.26, 0, 0))
	_box(Vector3(-7, 0.3, 4), Vector3(4, 0.6, 3), Color(0.6, 0.6, 0.65))
	_box(Vector3(-7, 0.3, 7.2), Vector3(3, 0.3, 3), Color(0.7, 0.55, 0.35), true, Vector3(-0.2, 0, 0))
	_box(Vector3(2, 0.35, -4), Vector3(0.12, 0.7, 0.12), Color(0.8, 0.2, 0.2))
	_box(Vector3(6, 0.65, -4), Vector3(8, 0.1, 0.1), Color(0.8, 0.2, 0.2))
	# пандус на улице
	_box(Vector3(20, 0.45, 12), Vector3(4, 0.3, 4), Color(0.7, 0.55, 0.35), true, Vector3(0.26, 0, 0))
	_box(Vector3(30, 0.3, 12), Vector3(5, 0.6, 3), Color(0.6, 0.6, 0.65))
	# монеты
	var spots := [Vector3(3, 0.8, 6), Vector3(-3, 0.8, 6), Vector3(0, 0.8, 9), Vector3(10, 0.8, 0), Vector3(-10, 0.8, 0),
		Vector3(6, 2.2, 0.6), Vector3(-7, 1.2, 4), Vector3(8, 0.8, -4), Vector3(-9, 0.8, 8), Vector3(0, 0.8, -3),
		Vector3(5, 0.8, 12), Vector3(15, 0.8, 12), Vector3(25, 0.8, 12), Vector3(-10, 0.8, 12), Vector3(-20, 0.8, 12),
		Vector3(30, 1.5, 12), Vector3(0, 0.8, 18), Vector3(12, 0.8, 18), Vector3(-12, 0.8, 18), Vector3(24, 0.8, 18)]
	for s in spots:
		coin_respawn.append(0.0)
		var pivot := Node3D.new()
		pivot.position = s
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 0.06
		mi.mesh = cm
		mi.rotation.x = PI / 2.0
		var m := _mat(Color(1, 0.8, 0.1), 0.3)
		m.emission_enabled = true
		m.emission = Color(0.6, 0.45, 0.0)
		mi.material_override = m
		pivot.add_child(mi)
		add_child(pivot)
		coin_nodes.append(pivot)

func _grandma_house() -> void:
	var rn := _pack_node("lipovaya", "house_ranch")
	if rn != null:
		var o := Vector3(-2.7, 0, -9)
		rn.position = o
		add_child(rn)
		# корпус, гараж, крыльцо (пол 0.95) и пандус на ступеньки
		_col_boxr(o, 0.0, Vector3(0, 3.5, -1.5), Vector3(16.6, 7.0, 6.6), 0.0, 1.0)
		_col_boxr(o, 0.0, Vector3(-4.65, 3.5, 2.6), Vector3(7.3, 7.0, 1.6), 0.0, 1.0)
		_col_boxr(o, 0.0, Vector3(6.65, 3.5, 2.6), Vector3(3.3, 7.0, 1.6), 0.0, 1.0)
		_col_boxr(o, 0.0, Vector3(2.0, 0.475, 2.85), Vector3(5.0, 0.95, 2.1), 0.0, 1.0)
		_col_boxr(o, 0.0, Vector3(2.7, 0.4, 4.65), Vector3(2.4, 0.2, 1.8), atan2(0.95, 1.5), 1.0)
		return
	var path := "res://house_sasha.glb"
	var sc: PackedScene = null
	if ResourceLoader.exists(path):
		sc = load(path)
	if sc == null:
		var gr := _house(-4, -9, 11, 7, 4.5, Color(0.93, 0.85, 0.65), Color(0.6, 0.2, 0.15), 1.0)
		roof_mat = gr.material_override as StandardMaterial3D
		return
	var m: Node3D = sc.instantiate()
	m.scale = Vector3.ONE * 13.5
	m.rotation.y = PI / 2.0
	m.position = Vector3(-4, 0, -9.1)
	add_child(m)
	# корпус, пол крыльца и пандус на ступеньки (невидимые коллайдеры)
	_col_box(Vector3(-4, 6.0, -10.15), Vector3(12.4, 12.0, 10.1), 0.0)
	# пол крыльца на высоте 0.91 и пандус по реальным ступенькам (0.25 / 0.46 / 0.69 / 0.91)
	_col_box(Vector3(-1.4, 0.455, -4.7), Vector3(5.4, 0.91, 1.2), 0.0)
	_col_box(Vector3(-1.3, 0.367, -3.25), Vector3(2.8, 0.2, 1.93), atan2(0.91, 1.7))

func _col_box(pos: Vector3, size: Vector3, rot_x: float) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation.x = rot_x
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)

# ---------------- скейт-парк ----------------
func _in_park() -> bool:
	return player != null and player.global_position.x > 52.0 and player.global_position.x < 108.0 and player.global_position.z < 10.0

func _teleport(p: Vector3) -> void:
	player.global_position = p
	vel = Vector3.ZERO
	skate_speed = 0.0
	prev_pos = p
	cur_pos = p
	heading = PI if p.x > 50.0 else 0.0
	yaw = PI
	cam_pivot.global_position = p + Vector3(0, 1.7, 0)

func _add_coin(pos: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.28
	cm.height = 0.06
	mi.mesh = cm
	mi.rotation.x = PI / 2.0
	var m := _mat(Color(1, 0.8, 0.1), 0.3)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.45, 0.0)
	mi.material_override = m
	pivot.add_child(mi)
	add_child(pivot)
	coin_nodes.append(pivot)
	coin_respawn.append(0.0)

func _quarter(pos: Vector3, rot_y: float, width: float, r: float, c: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	for k in range(n):
		var a0 := (PI / 2.0) * float(k) / float(n)
		var a1 := (PI / 2.0) * float(k + 1) / float(n)
		var z0 := -r * sin(a0)
		var y0 := r * (1.0 - cos(a0))
		var z1 := -r * sin(a1)
		var y1 := r * (1.0 - cos(a1))
		var n0 := Vector3(0, cos(a0), sin(a0))
		var n1 := Vector3(0, cos(a1), sin(a1))
		var hw := width * 0.5
		var A0 := Vector3(-hw, y0, z0)
		var B0 := Vector3(hw, y0, z0)
		var A1 := Vector3(-hw, y1, z1)
		var B1 := Vector3(hw, y1, z1)
		for v in [[A0, n0], [A1, n1], [B0, n0], [B0, n0], [A1, n1], [B1, n1]]:
			st.set_normal(v[1])
			st.add_vertex(v[0])
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _mat(c)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	add_child(mi)
	mi.create_trimesh_collision()
	# боковые стенки и платформа сверху
	var plat := _box(Vector3(0, r, -r - 0.5), Vector3(width, 0.2, 1.0), Color(0.55, 0.55, 0.6))
	remove_child(plat)
	mi.add_child(plat)
	plat.position = Vector3(0, r - 0.1, -r - 0.5)

func _kicker(x: float, z: float, w: float, ry: float, c: Color, y := 0.3) -> void:
	_box(Vector3(x, y, z), Vector3(w, 0.3, 3.0), c, true, Vector3(0.26, ry, 0))

func _build_skatepark() -> void:
	var cx := 80.0
	var PM := _has_pack("skatepark")
	# площадка
	_box(Vector3(cx, 0.03, -10), Vector3(52, 0.06, 42), Color(0.68, 0.64, 0.58) if PM else Color(0.62, 0.62, 0.66))
	# низкая стенка по периметру, въезд со стороны улицы
	var wc := Color(0.58, 0.54, 0.5) if PM else Color(0.5, 0.5, 0.55)
	_box(Vector3(cx, 0.4, -31), Vector3(52, 0.8, 0.4), wc)
	_box(Vector3(cx - 26, 0.4, -10), Vector3(0.4, 0.8, 42), wc)
	_box(Vector3(cx + 26, 0.4, -10), Vector3(0.4, 0.8, 42), wc)
	_box(Vector3(cx - 17.5, 0.4, 11), Vector3(17, 0.8, 0.4), wc)
	_box(Vector3(cx + 17.5, 0.4, 11), Vector3(17, 0.8, 0.4), wc)
	# вывеска
	var lb := Label3D.new()
	lb.text = "СКЕЙТ-ПАРК"
	lb.font_size = 160
	lb.pixel_size = 0.012
	lb.position = Vector3(cx, 7.4 if _has_pack("skatepark") else 4.5, 11)
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.modulate = Color(1, 0.85, 0.2)
	lb.outline_modulate = Color(0.1, 0.1, 0.1)
	add_child(lb)
	if not _has_pack("skatepark"):
		_box(Vector3(cx - 4, 2.0, 11), Vector3(0.3, 4.0, 0.3), Color(0.3, 0.3, 0.35), false)
		_box(Vector3(cx + 4, 2.0, 11), Vector3(0.3, 4.0, 0.3), Color(0.3, 0.3, 0.35), false)
	# большие рампы-четвертьпайпы
	_quarter(Vector3(cx, 0.06, -26), 0.0, 16.0, 2.2, Color(0.66, 0.5, 0.4) if PM else Color(0.7, 0.45, 0.3))
	_quarter(Vector3(cx - 22, 0.06, -10), PI / 2.0, 14.0, 2.2, Color(0.62, 0.55, 0.48) if PM else Color(0.35, 0.5, 0.75))
	_quarter(Vector3(cx + 22, 0.06, -10), -PI / 2.0, 14.0, 2.2, Color(0.62, 0.55, 0.48) if PM else Color(0.35, 0.5, 0.75))
	# фанбокс по центру
	_box(Vector3(cx, 0.35, -10), Vector3(8, 0.7, 5), Color(0.72, 0.62, 0.48) if PM else Color(0.85, 0.7, 0.3))
	_kicker(cx, -6.05, 5.0, 0.0, Color(0.7, 0.55, 0.35), 0.17)
	_kicker(cx, -13.95, 5.0, PI, Color(0.7, 0.55, 0.35), 0.17)
	if not PM:
		# лесенка с перилами
		for i in range(4):
			_box(Vector3(cx + 12, 0.15 + i * 0.3, -18 - i * 1.2), Vector3(4, 0.3 + i * 0.3, 1.2), Color(0.55, 0.55, 0.6))
		_box(Vector3(cx + 14.3, 0.9, -19.8), Vector3(0.1, 0.1, 5.0), Color(0.8, 0.2, 0.2), true, Vector3(0.24, 0, 0))
		# рейлы
		_box(Vector3(cx - 12, 0.55, -18), Vector3(8, 0.1, 0.1), Color(0.8, 0.2, 0.2))
		_box(Vector3(cx - 15.5, 0.27, -18), Vector3(0.1, 0.55, 0.1), Color(0.3, 0.3, 0.35), false)
		_box(Vector3(cx - 8.5, 0.27, -18), Vector3(0.1, 0.55, 0.1), Color(0.3, 0.3, 0.35), false)
		# банк-рампа и мэнуал-пад
		_box(Vector3(cx - 14, 0.2, -2), Vector3(6, 0.4, 3), Color(0.6, 0.6, 0.65))
		_kicker(cx - 14, 0.95, 6.0, 0.0, Color(0.7, 0.55, 0.35), -0.13)
	# входные кикеры
	_kicker(cx + 12, 4.0, 4.0, 0.0, Color(0.7, 0.55, 0.35))
	# монеты
	var cp := [Vector3(cx, 1.4, -10), Vector3(cx, 0.8, -3), Vector3(cx - 8, 0.8, -8), Vector3(cx + 8, 0.8, -6),
		Vector3(cx - 12, 1.2, -18), Vector3(cx + 12, 2.2, -21), Vector3(cx - 14, 1.2, -2), Vector3(cx, 3.0, -24),
		Vector3(cx - 19, 1.8, -10), Vector3(cx + 19, 1.8, -10), Vector3(cx, 0.8, 5), Vector3(cx + 12, 0.8, 7),
		Vector3(cx - 20, 0.8, 4), Vector3(cx + 20, 0.8, 4)]
	for p in cp:
		_add_coin(p)
	# деревья вокруг
	for tp in [Vector2(cx - 32, -20), Vector2(cx + 32, -20), Vector2(cx - 32, 0), Vector2(cx + 32, 0), Vector2(cx, -36)]:
		_tree(tp.x, tp.y, 4.5)
	if _has_pack("skatepark"):
		_park_models(cx)

# ---------------- игрок ----------------
func _build_player() -> void:
	player = CharacterBody3D.new()
	player.floor_max_angle = deg_to_rad(50.0)
	player.position = Vector3(0, 0.1, 6)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 2.0
	cs.shape = cap
	cs.position = Vector3(0, 1.0, 0)
	player.add_child(cs)
	add_child(player)
	visual = Node3D.new()
	visual.top_level = true
	player.add_child(visual)
	prev_pos = player.position
	cur_pos = player.position
	var bscene: PackedScene = load("res://skateboard2.glb")
	if bscene != null:
		board = bscene.instantiate()
		board.scale = Vector3.ONE * 1.55
		board.visible = false
		visual.add_child(board)
	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.position = Vector3(0, 0, 2.7)
	cam.fov = 70
	cam.current = true
	cam_pivot.add_child(cam)
	cam_pivot.global_position = player.global_position + Vector3(0, 1.7, 0)
	yaw = PI

func _spawn_model(id: String) -> void:
	if model != null:
		model.queue_free()
		model = null
		anim = null
	char_id = id
	var path := "res://sasha_boy.glb" if id == "boy" else "res://sasha_girl.glb"
	var sc: PackedScene = load(path)
	if sc == null:
		return
	model = sc.instantiate()
	model.scale = Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)
	model.position = Vector3(0, MODEL_SCALE, 0)
	visual.add_child(model)
	_build_sling()
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:
		for n in anim.get_animation_list():
			var a: Animation = anim.get_animation(n)
			a.loop_mode = Animation.LOOP_LINEAR if (n in LOOPING) else Animation.LOOP_NONE
	_fix_run(model)
	cur_anim = ""
	_play("idle")
	if shop_id != "":
		_spawn_rival()
		_m_labels()
	_save()

# Циклы бега в духе GTA V (спринт) и The Last of Us (трусца), строятся кодом по скелету героя
const GAIT_RUN := {"T": 0.6, "hf": 48.0, "hb": 30.0, "kmin": 16.0, "kmax": 112.0, "kp": 1.35, "lean": 15.0, "af": 62.0, "ab": 34.0, "el": 96.0, "elv": 16.0, "pyaw": 9.0, "cyaw": 11.0, "bob": 0.05, "sway": 0.012, "arm_in": 7.0, "head": 4.0}
const GAIT_JOG := {"T": 0.74, "hf": 36.0, "hb": 24.0, "kmin": 14.0, "kmax": 84.0, "kp": 1.3, "lean": 8.0, "af": 40.0, "ab": 24.0, "el": 82.0, "elv": 10.0, "pyaw": 6.0, "cyaw": 7.0, "bob": 0.04, "sway": 0.016, "arm_in": 6.0, "head": 3.0}

func _gait_fill(a: Animation, sk: Skeleton3D, g: Dictionary) -> void:
	var N := 20
	a.length = float(g["T"])
	a.loop_mode = Animation.LOOP_LINEAR
	for ti in range(a.get_track_count()):
		var ty := a.track_get_type(ti)
		var bn := String(a.track_get_path(ti).get_concatenated_subnames())
		var bi := sk.find_bone(bn)
		if bi < 0:
			continue
		if ty == Animation.TYPE_POSITION_3D and bn == "Hips":
			var rp := sk.get_bone_rest(bi).origin
			while a.track_get_key_count(ti) > 0:
				a.track_remove_key(ti, 0)
			for k in range(N + 1):
				var w := TAU * float(k) / float(N)
				var off := Vector3(float(g["sway"]) * sin(w), -float(g["bob"]) * cos(2.0 * w) * 0.5 - float(g["bob"]) * 0.5, 0.0)
				a.position_track_insert_key(ti, a.length * float(k) / float(N), rp + off)
			continue
		if ty != Animation.TYPE_ROTATION_3D:
			continue
		var side := 1.0 if bn.ends_with("_L") else -1.0
		var base := bn.trim_suffix("_L").trim_suffix("_R")
		if not (base in ["UpperLeg", "LowerLeg", "Foot", "Toes", "UpperArm", "LowerArm", "Hand", "Shoulder", "Hips", "Spine", "Chest", "Neck", "Head"]):
			continue
		while a.track_get_key_count(ti) > 0:
			a.track_remove_key(ti, 0)
		var rest := sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		for k in range(N + 1):
			var w := TAU * float(k) / float(N)
			var s := sin(w)
			var c := cos(w)
			var S := s * side
			var C := c * side
			var hf: float = g["hf"]
			var hb: float = g["hb"]
			var thigh := (hf - hb) * 0.5 + (hf + hb) * 0.5 * S
			var hip := -thigh
			var knee: float = float(g["kmin"]) + (float(g["kmax"]) - float(g["kmin"])) * pow(maxf(0.0, C), float(g["kp"]))
			var af: float = g["af"]
			var ab: float = g["ab"]
			var arm_f := (af - ab) * 0.5 - (af + ab) * 0.5 * S
			var e := Vector3.ZERO
			match base:
				"UpperLeg": e = Vector3(hip, 0.0, 0.0)
				"LowerLeg": e = Vector3(knee, 0.0, 0.0)
				"Foot": e = Vector3(-(hip + knee) * 0.65 + 6.0, 0.0, 0.0)
				"Toes": e = Vector3(-8.0 * maxf(0.0, -S), 0.0, 0.0)
				"UpperArm": e = Vector3(-arm_f, 0.0, float(g["arm_in"]) * side)
				"LowerArm": e = Vector3(-(float(g["el"]) + float(g["elv"]) * maxf(0.0, arm_f) / maxf(1.0, af) - float(g["elv"]) * 0.4), 0.0, 0.0)
				"Hand": e = Vector3(-10.0, 0.0, 0.0)
				"Shoulder": e = Vector3(0.0, 0.0, 0.0)
				"Hips": e = Vector3(0.0, -float(g["pyaw"]) * s, 3.0 * s)
				"Spine": e = Vector3(float(g["lean"]) * 0.6, float(g["cyaw"]) * 0.5 * s, -2.0 * s)
				"Chest": e = Vector3(float(g["lean"]) * 0.4, float(g["cyaw"]) * 0.5 * s, 0.0)
				"Neck": e = Vector3(-float(g["lean"]) * 0.3, 0.0, 0.0)
				"Head": e = Vector3(-float(g["lean"]) * 0.5, -float(g["head"]) * s, 0.0)
			var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
			a.rotation_track_insert_key(ti, a.length * float(k) / float(N), rest * q)

func _fix_run(root: Node) -> void:
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if ap == null or sk == null or not ap.has_animation("run"):
		return
	var lib := ap.get_animation_library("")
	if lib == null:
		return
	var run: Animation = ap.get_animation("run")
	if not ap.has_animation("jog"):
		lib.add_animation("jog", run.duplicate() as Animation)
	_gait_fill(ap.get_animation("jog"), sk, GAIT_JOG)
	_gait_fill(run, sk, GAIT_RUN)
	# Mixamo-бег (запечён в res://mx_anims.res) заменяет мой, если файл есть
	if ResourceLoader.exists("res://mx_anims.res"):
		var mx = load("res://mx_anims.res")
		if mx is AnimationLibrary:
			if mx.has_animation("fast_run"):
				lib.remove_animation("run")
				lib.add_animation("run", (mx.get_animation("fast_run") as Animation).duplicate() as Animation)
			if mx.has_animation("standard_run"):
				lib.remove_animation("jog")
				lib.add_animation("jog", (mx.get_animation("standard_run") as Animation).duplicate() as Animation)
			var fmap := {"mx_punch0": "lead_jab", "mx_punch1": "jab_cross", "mx_punch2": "punch_combo", "mx_punch3": "lead_jab", "mx_kick0": "mma_kick", "mx_kick1": "mma_kick_2", "mx_kick2": "illegal_knee", "mx_kick3": "mma_kick_1", "fight_idle": "offensive_idle", "get_up": "standing_up", "kip_up": "kip_up", "hard_fall": "falling_to_landing", "side_step": "short_right_side_step", "run_back": "run_backward", "entry": "entry"}
			for k in fmap:
				if mx.has_animation(fmap[k]):
					lib.add_animation(k, (mx.get_animation(fmap[k]) as Animation).duplicate() as Animation)
	# во всех клипах должны быть дорожки всех костей, иначе плечи/кисти застревают в позе прошлого клипа
	for an_name in lib.get_animation_list():
		var ca: Animation = lib.get_animation(an_name)
		for bi in range(sk.get_bone_count()):
			var bn := sk.get_bone_name(bi)
			var pth := NodePath("Skeleton3D:" + bn)
			if ca.find_track(pth, Animation.TYPE_ROTATION_3D) < 0:
				var tr := ca.add_track(Animation.TYPE_ROTATION_3D)
				ca.track_set_path(tr, pth)
				ca.rotation_track_insert_key(tr, 0.0, sk.get_bone_rest(bi).basis.get_rotation_quaternion())
		var hp := NodePath("Skeleton3D:Hips")
		if ca.find_track(hp, Animation.TYPE_POSITION_3D) < 0:
			var tp := ca.add_track(Animation.TYPE_POSITION_3D)
			ca.track_set_path(tp, hp)
			ca.position_track_insert_key(tp, 0.0, sk.get_bone_rest(sk.find_bone("Hips")).origin)

func _attach_cap(id: String) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var bi := skel.find_bone("Head")
	if bi < 0:
		return
	var capscene: PackedScene = load("res://red_cap.glb")
	if capscene == null:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skel.add_child(att)
	var c: Node3D = capscene.instantiate()
	if id == "boy":
		c.position = Vector3(0.0, 0.12, -0.015)
		c.scale = Vector3(0.74, 0.70, 0.74)
	else:
		c.position = Vector3(0.0, 0.10, -0.015)
		c.scale = Vector3(0.72, 0.60, 0.72)
	c.rotation_degrees = Vector3(6.0, 0.0, 0.0)
	att.add_child(c)

func _play(n: String) -> void:
	if anim == null or cur_anim == n:
		return
	if not anim.has_animation(n):
		return
	anim.speed_scale = 1.0
	anim.play(n, 0.15)
	cur_anim = n

# ---------------- HUD ----------------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.draw.connect(_hud_draw)
	mini = Control.new()
	mini.size = Vector2(MM_SIZE, MM_SIZE)
	mini.clip_contents = true
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(mini)
	mini.draw.connect(_mini_draw)

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func _btn_jump() -> Vector2:
	return _vs() - Vector2(130, 130)
func _btn_board() -> Vector2:
	return _vs() - Vector2(290, 110)
func _btn_hit() -> Vector2:
	return _vs() - Vector2(130, 290)
func _btn_brake() -> Vector2:
	return _vs() - Vector2(460, 110)
func _btn_trick() -> Vector2:
	return _vs() - Vector2(300, 270)
func _btn_cycle() -> Vector2:
	return _vs() - Vector2(300, 375)
func _btn_menu() -> Rect2:
	return Rect2(_vs().x * 0.5 - 34, 20, 68, 46)
func _btn_house() -> Rect2:
	return Rect2(_vs().x * 0.5 - 130, 86, 260, 56)
func _pr() -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.5 - 400, s.y * 0.5 - 250, 800, 500)
func _pr_close() -> Rect2:
	return Rect2(_pr().end.x - 110, _pr().position.y + 12, 98, 50)
func _pr_collect() -> Rect2:
	return Rect2(_pr().end.x - 270, _pr().position.y + 80, 250, 56)
func _pr_row(i: int) -> Rect2:
	return Rect2(_pr().position.x + 20, _pr().position.y + 150 + i * 66, 760, 58)
func _pr_buy(i: int) -> Rect2:
	return Rect2(_pr_row(i).end.x - 170, _pr_row(i).position.y + 6, 160, 46)
func _btn_mem() -> Rect2:
	return Rect2(_vs().x * 0.5 - 350, 86, 200, 56)
func _btn_tp() -> Rect2:
	return Rect2(_vs().x * 0.5 + 150, 86, 200, 56)
func _btn_swap() -> Rect2:
	return Rect2(_vs().x - 190, 20, 170, 60)
func _btn_claim() -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.5 - 130, s.y * 0.5 + 90, 260, 70)
func _sel_rect(i: int) -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.5 - 420 + i * 440, s.y * 0.5 - 170, 400, 340)

func _text(t: String, p: Vector2, size: int, c := Color.WHITE) -> void:
	hud.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func _text_c(t: String, center: Vector2, size: int, c := Color.WHITE) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud.draw_string(font, center + Vector2(-w * 0.5, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func _btn_draw(p: Vector2, r: float, c: Color) -> void:
	hud.draw_circle(p, r, c)
	hud.draw_arc(p, r, 0, TAU, 32, Color(1, 1, 1, 0.8), 3.0)

func _hud_draw() -> void:
	var s := _vs()
	if state == "select":
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0.1, 0.12, 0.2, 0.92))
		_text_c("Саша на борде", Vector2(s.x * 0.5, s.y * 0.5 - 230), 52)
		_text_c("Выбери героя", Vector2(s.x * 0.5, s.y * 0.5 - 195), 26, Color(0.8, 0.85, 1))
		for i in range(2):
			var r := _sel_rect(i)
			hud.draw_rect(r, Color(0.25, 0.3, 0.5), true)
			hud.draw_rect(r, Color(1, 1, 1, 0.6), false, 3.0)
			_text_c("Саша", r.get_center() + Vector2(0, -30), 56)
			_text_c("парень" if i == 0 else "девушка", r.get_center() + Vector2(0, 40), 34, Color(0.9, 0.9, 0.5))
		return
	# монеты и место
	hud.draw_rect(Rect2(20, 20, 260, 56), Color(0, 0, 0, 0.45), true)
	_text("%d ₽" % coins, Vector2(36, 60), 34, Color(1, 0.9, 0.3))
	_text(_district(), Vector2(22, 100), 24, Color(1, 1, 1, 0.8))
	_text("FPS %d  пик %d мс" % [Engine.get_frames_per_second(), int(ft_show * 1000.0)], Vector2(22, 130), 20, Color(1, 1, 1, 0.6))
	if story >= 18:
		var dl := _debt_left()
		hud.draw_rect(Rect2(296, 20, 420, 56), Color(0, 0, 0, 0.45), true)
		_text("Долг по дому: %s ₽" % _fmt(dl), Vector2(308, 48), 24, Color(1.0, 0.65, 0.6))
		var frac := 1.0 - float(dl) / float(DEBT_TOTAL)
		hud.draw_rect(Rect2(308, 58, 396, 8), Color(1, 1, 1, 0.2), true)
		hud.draw_rect(Rect2(308, 58, 396.0 * frac, 8), Color(0.4, 0.9, 0.4), true)
	hud.draw_rect(_btn_swap(), Color(0, 0, 0, 0.45), true)
	_text_c("Сменить", _btn_swap().get_center(), 26)
	if fade_until > Time.get_ticks_msec():
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(float(fade_until - Time.get_ticks_msec()) / 500.0, 0.0, 1.0)))
	hud.draw_rect(_btn_snd(), Color(0, 0, 0, 0.45), true)
	_text_c("Звук" if snd_on else "Тихо", _btn_snd().get_center(), 24, Color.WHITE if snd_on else Color(1, 0.6, 0.6))
	var mb := _btn_menu()
	hud.draw_rect(mb, Color(0, 0, 0, 0.5), true)
	hud.draw_rect(mb, Color(1, 1, 1, 0.6), false, 2.0)
	var mc := mb.get_center()
	var dy := -7.0 if menu_open else 7.0
	hud.draw_colored_polygon(PackedVector2Array([mc + Vector2(-14, -dy * 0.6), mc + Vector2(14, -dy * 0.6), mc + Vector2(0, dy * 0.9)]), Color(1, 1, 1))
	if not menu_open and _pending_income() > 0:
		hud.draw_circle(mb.end - Vector2(6, 40), 7.0, Color(1, 0.6, 0.1))
	if menu_open:
		hud.draw_rect(_btn_house(), Color(0.45, 0.3, 0.1, 0.8), true)
		hud.draw_rect(_btn_house(), Color(1, 1, 1, 0.6), false, 2.0)
		_text_c("Дом  +%d ₽" % _pending_income(), _btn_house().get_center(), 24)
		hud.draw_rect(_btn_tp(), Color(0.15, 0.35, 0.3, 0.8), true)
		hud.draw_rect(_btn_tp(), Color(1, 1, 1, 0.6), false, 2.0)
		_text_c("→ " + str((TP[tp_i % TP.size()] as Array)[0]), _btn_tp().get_center(), 22)
		hud.draw_rect(_btn_mem(), Color(0.35, 0.2, 0.45, 0.8), true)
		hud.draw_rect(_btn_mem(), Color(1, 1, 1, 0.6), false, 2.0)
		_text_c("Память %d/5" % memos.size(), _btn_mem().get_center(), 22)
	hud.draw_rect(Rect2(20, 148, 340, 100), Color(0, 0, 0, 0.45), true)
	_text("ЗАДАНИЕ", Vector2(30, 170), 16, Color(1, 0.85, 0.3))
	hud.draw_multiline_string(font, Vector2(30, 194), _obj_text(), HORIZONTAL_ALIGNMENT_LEFT, 320.0, 20, 3, Color.WHITE)
	_text("Доп.: " + _quest_text().replace("Задание: ", ""), Vector2(22, 268), 16, Color(1, 0.95, 0.6, 0.8))
	if toast_t > 0.0:
		var tr := Rect2(s.x * 0.5 - 260, 160, 520, 64)
		hud.draw_rect(tr, Color(0.1, 0.4, 0.15, 0.88), true)
		_text_c(toast, tr.get_center(), 22)
	# джойстик
	if stick_id != -1:
		hud.draw_circle(stick_origin, STICK_R, Color(1, 1, 1, 0.15))
		hud.draw_circle(stick_origin + stick_vec * STICK_R, 40, Color(1, 1, 1, 0.45))
	# кнопки
	_btn_draw(_btn_jump(), 62, Color(0.15, 0.2, 0.35, 0.55))
	_text_c("Прыжок" if not (skating and not player.is_on_floor()) else "Трюк", _btn_jump(), 22)
	_btn_draw(_btn_board(), 52, Color(0.9, 0.65, 0.1, 0.7) if skating else Color(0.15, 0.2, 0.35, 0.55))
	_text_c("Скейт", _btn_board(), 22)
	_btn_draw(_btn_hit(), 52, Color(0.7, 0.15, 0.15, 0.6))
	_text_c("Огонь" if aiming else "Удар", _btn_hit(), 22)
	_draw_sling_hud(s)
	_draw_fight(s)
	_text("Птицы: %d" % int(stats["birds"]), Vector2(22, 288), 16, Color(1, 1, 1, 0.7))
	if skating:
		_btn_draw(_btn_brake(), 52, Color(0.8, 0.15, 0.15, 0.75) if brake_id != -1 else Color(0.15, 0.2, 0.35, 0.55))
		_text_c("Тормоз", _btn_brake(), 22)
		_btn_draw(_btn_trick(), 52, Color(0.35, 0.2, 0.55, 0.7))
		_text_c("Трюк", _btn_trick(), 24)
		_text_c("след.: " + _trick_name(), _btn_trick() + Vector2(0, 74), 16, Color(1, 1, 1, 0.8))
	if act_id != "":
		_btn_draw(_btn_act(), 56, Color(0.2, 0.6, 0.3, 0.8))
		_text_c(act_label, _btn_act(), 22)
	if panel == "house":
		_draw_house_panel(s)
	if panel == "shop":
		_draw_shop_panel(s)
	if panel == "mem":
		_draw_mem_panel(s)
	if dlg.size() > 0:
		_draw_dialog(s)
	# ежедневная награда
	if popup:
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
		var pr := Rect2(s.x * 0.5 - 300, s.y * 0.5 - 200, 600, 400)
		hud.draw_rect(pr, Color(0.18, 0.22, 0.38), true)
		hud.draw_rect(pr, Color(1, 0.85, 0.3), false, 4.0)
		_text_c("Ежедневная награда", Vector2(s.x * 0.5, pr.position.y + 45), 38)
		_text_c("Дней подряд: %d" % streak, Vector2(s.x * 0.5, pr.position.y + 85), 26, Color(0.8, 0.85, 1))
		for i in range(7):
			var cx := s.x * 0.5 - 240 + i * 80.0
			var on := i < mini(streak, 7)
			hud.draw_circle(Vector2(cx, pr.position.y + 145), 30, Color(1, 0.8, 0.2) if on else Color(0.35, 0.38, 0.5))
			_text_c(str(i + 1), Vector2(cx, pr.position.y + 145), 26, Color(0.1, 0.1, 0.1) if on else Color.WHITE)
		_text_c("+%d ₽" % popup_reward, Vector2(s.x * 0.5, pr.position.y + 220), 54, Color(1, 0.9, 0.3))
		var br := _btn_claim()
		hud.draw_rect(br, Color(0.3, 0.7, 0.3), true)
		_text_c("Забрать", br.get_center(), 36)

func _draw_house_panel(s: Vector2) -> void:
	hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
	var pr := _pr()
	hud.draw_rect(pr, Color(0.2, 0.22, 0.32), true)
	hud.draw_rect(pr, Color(1, 0.85, 0.3), false, 4.0)
	_text_c("Наш дом", Vector2(pr.get_center().x, pr.position.y + 40), 38)
	hud.draw_rect(_pr_close(), Color(0.7, 0.2, 0.2), true)
	_text_c("Закрыть", _pr_close().get_center(), 20)
	_text("Доход: %d ₽/час (копится до %d ч)" % [_income_h(), int(MAX_OFFLINE_H)], Vector2(pr.position.x + 24, pr.position.y + 100), 24, Color(0.85, 0.9, 1))
	_text("Накоплено: %d ₽" % _pending_income(), Vector2(pr.position.x + 24, pr.position.y + 130), 24, Color(1, 0.9, 0.3))
	hud.draw_rect(_pr_collect(), Color(0.3, 0.7, 0.3), true)
	_text_c("Забрать", _pr_collect().get_center(), 26)
	for i in range(UPGRADES.size()):
		var r := _pr_row(i)
		hud.draw_rect(r, Color(0.28, 0.3, 0.45), true)
		var u: Dictionary = UPGRADES[i]
		_text("%s  (+%d ₽/час)" % [u["name"], int(u["inc"])], Vector2(r.position.x + 14, r.position.y + 38), 24)
		var b := _pr_buy(i)
		if _has(i):
			hud.draw_rect(b, Color(0.25, 0.25, 0.3), true)
			_text_c("Есть", b.get_center(), 22)
		else:
			var can := coins >= int(u["cost"]) and (i == 0 or _has(i - 1))
			hud.draw_rect(b, Color(0.8, 0.6, 0.1) if can else Color(0.4, 0.35, 0.3), true)
			_text_c("%d ₽" % int(u["cost"]), b.get_center(), 24)

# ---------------- дом, доход, улучшения ----------------
func _has(i: int) -> bool:
	for o in owned:
		if int(o) == i:
			return true
	return false

func _income_h() -> int:
	var t := 0
	for i in range(UPGRADES.size()):
		if _has(i):
			t += int(UPGRADES[i]["inc"])
	if story >= 7:
		t += 50
	if shop_id != "" and story >= 22:
		t += 300
	return t

func _pending_income() -> int:
	var hrs := minf((Time.get_unix_time_from_system() - float(last_collect)) / 3600.0, MAX_OFFLINE_H)
	return int(maxf(hrs, 0.0) * float(_income_h()))

func _collect_income() -> void:
	var a := _pending_income()
	last_collect = int(Time.get_unix_time_from_system())
	if a > 0:
		coins += a
		_toast("Доход с дома: +%d ₽" % a)
	_save()

func _panel_press(p: Vector2) -> void:
	if _pr_close().has_point(p) or not _pr().has_point(p):
		panel = ""
		return
	if _pr_collect().has_point(p):
		_collect_income()
		return
	for i in range(UPGRADES.size()):
		if _pr_buy(i).has_point(p) and not _has(i):
			var cost := int(UPGRADES[i]["cost"])
			if coins >= cost and (i == 0 or _has(i - 1)):
				_collect_income()
				coins -= cost
				owned.append(i)
				_apply_upgrades()
				_toast("Куплено: %s" % UPGRADES[i]["name"])
				_sfx("good")
				_save()
			else:
				_toast("Не хватает ₽ или нужно предыдущее улучшение")

func _apply_upgrades() -> void:
	if _has(0):
		for m in fence_mats:
			var sm := m as StandardMaterial3D
			if sm != null:
				sm.albedo_color = Color(0.25, 0.5, 0.85)
	if _has(1) and roof_mat != null:
		roof_mat.albedo_color = Color(0.2, 0.45, 0.55)
	elif _has(1) and roof_mat == null and not upgrade_nodes.has(1):
		upgrade_nodes[1] = true
		var fc := [Color(0.9, 0.3, 0.35), Color(0.95, 0.8, 0.2), Color(0.85, 0.4, 0.8), Color(0.95, 0.6, 0.2)]
		for k in range(7):
			var bx := -10.0 + k * 1.3 if k < 4 else 2.2 + (k - 4) * 1.3
			_box(Vector3(bx, 0.15, -1.0), Vector3(1.0, 0.3, 0.6), fc[k % 4], false)
	if _has(2) and not upgrade_nodes.has(2):
		upgrade_nodes[2] = true
		var wood := Color(0.55, 0.36, 0.2)
		_box(Vector3(-9.0, 0.5, -3.4), Vector3(2.2, 0.12, 0.6), wood, false)
		_box(Vector3(-9.0, 0.85, -3.72), Vector3(2.2, 0.5, 0.1), wood, false)
		_box(Vector3(-9.9, 0.25, -3.4), Vector3(0.12, 0.5, 0.5), Color(0.3, 0.3, 0.33), false)
		_box(Vector3(-8.1, 0.25, -3.4), Vector3(0.12, 0.5, 0.5), Color(0.3, 0.3, 0.33), false)
		_box(Vector3(-6.4, 1.6, -3.2), Vector3(0.12, 3.2, 0.12), Color(0.2, 0.2, 0.24), false)
		_box(Vector3(-6.4, 3.3, -3.2), Vector3(0.5, 0.4, 0.5), Color(1.0, 0.9, 0.5), false)
	if _has(3) and not upgrade_nodes.has(3):
		upgrade_nodes[3] = _box(Vector3(10, 1.2, -9), Vector3(4, 2.4, 3), Color(0.55, 0.58, 0.62))
		_box(Vector3(10, 2.5, -9), Vector3(4.6, 0.2, 3.6), Color(0.3, 0.3, 0.35), false)
		_box(Vector3(10, 1.0, -7.45), Vector3(1.4, 2.0, 0.1), Color(0.35, 0.22, 0.12), false)
	if _has(4) and not upgrade_nodes.has(4):
		upgrade_nodes[4] = _box(Vector3(-10, 1.2, 8.0), Vector3(3.2, 2.4, 2.4), Color(0.95, 0.6, 0.2))
		_box(Vector3(-10, 2.3, 9.4), Vector3(3.6, 0.15, 1.0), Color(0.85, 0.15, 0.15), false)
		_box(Vector3(-10, 1.3, 9.25), Vector3(2.2, 0.9, 0.1), Color(0.95, 0.95, 0.7), false)

# ---------------- задания и трюки ----------------
func _toast(t: String) -> void:
	toast = t
	toast_t = 3.0

func _quest_text() -> String:
	if quest_i >= QUESTS.size():
		return "Все задания выполнены!"
	var q: Dictionary = QUESTS[quest_i]
	return "Задание: %s (%d/%d)" % [q["t"], mini(int(float(stats[q["k"]])), int(q["n"])), int(q["n"])]

func _check_quest() -> void:
	if quest_i >= QUESTS.size():
		return
	var q: Dictionary = QUESTS[quest_i]
	if float(stats[q["k"]]) >= float(q["n"]):
		coins += int(q["r"])
		var msg := "Задание выполнено! +%d ₽" % int(q["r"])
		var u: String = q["u"]
		if u != "" and not (u in tricks_open):
			tricks_open.append(u)
			msg += "  Новый трюк: %s" % _trick_of(u)["name"]
		quest_i += 1
		_toast(msg)
		_sfx("good")
		_save()

func _trick_of(id: String) -> Dictionary:
	for t in TRICKS:
		if t["id"] == id:
			return t
	return TRICKS[0]

func _trick_name() -> String:
	if trick_sel >= tricks_open.size():
		trick_sel = 0
	return str(_trick_of(str(tricks_open[trick_sel]))["name"])

func _do_trick() -> void:
	if not skating or player.is_on_floor() or trick_active or trick_pending > 0:
		return
	if trick_sel >= tricks_open.size():
		trick_sel = 0
	trick_def = _trick_of(str(tricks_open[trick_sel]))
	trick_sel = (trick_sel + 1) % tricks_open.size()
	trick_active = true
	trick_dur = 0.5
	trick_t = trick_dur

func _reset_trick() -> void:
	trick_active = false
	trick_pending = 0
	if board != null:
		board.rotation = Vector3.ZERO

func _on_land() -> void:
	_sfx("land")
	if trick_active and trick_t < 0.25:
		trick_pending = int(trick_def["pts"])
	if trick_pending > 0 and "grip" in gear:
		trick_pending = int(float(trick_pending) * 1.2)
	if trick_pending > 0:
		stats["tricks"] = int(stats["tricks"]) + 1
		stats["score"] = int(stats["score"]) + trick_pending
		var bonus := maxi(trick_pending / 50, 1)
		coins += bonus
		_toast("%s! +%d очков, +%d ₽" % [trick_def["name"], trick_pending, bonus])
		_sfx("good")
		_save()
	elif trick_active:
		_toast("Не докрутил трюк")
	_reset_trick()

# ---------------- сюжет, NPC, диалоги (сборка 2) ----------------
const LIGHT_COST := 700
const DOBOK_COST := 600
const MM_SIZE := 170.0
const MM_SCALE := 1.3
const L_PTS := [Vector3(-60, 0, 13), Vector3(-42, 0, 27), Vector3(-26, 0, 13), Vector3(-10, 0, 27), Vector3(8, 0, 13)]
const CAR_POS := Vector3(-60, 0, 35)
const DOOR_POS := Vector3(0.0, 0, -3.6)
const THUG_WP := [Vector3(-47, 0.04, 35.5), Vector3(-47, 0.04, 31.0), Vector3(-38, 0.04, 22.0), Vector3(0, 0.04, 22.0), Vector3(40, 0.04, 22.0), Vector3(40, 0.04, 17.0), Vector3(0, 0.04, 17.0), Vector3(-40, 0.04, 17.0), Vector3(-47, 0.04, 31.0)]
const TP := [["Двор", Vector3(0, 0.5, 6)], ["Рынок", Vector3(-50, 0.5, 31)], ["Скейт-парк", Vector3(80, 0.5, 6)], ["Зал Пака", Vector3(33, 0.5, 2)], ["Порт", Vector3(-5, 0.5, 66)], ["Сити", Vector3(-78, 0.5, -54)], ["Гаражи", Vector3(56, 0.5, -88)]]
const DOJO := Vector3(33, 0, -9)
const BAG_POS := Vector3(38.2, 0, -3.2)
const SPAR_START := Vector3(41, 0.04, 6)
const NPC_DEF := {
	"lyuda": {"file": "npc_granny", "name": "Тётя Люда", "pos": Vector3(-22, 0, -3), "ry": 0.0},
	"gosha": {"file": "npc_shopkeeper", "name": "Дядя Гоша", "pos": Vector3(-50, 0, 41.6), "ry": PI},
	"kesha": {"file": "npc_mechanic", "name": "Кеша", "pos": Vector3(-66, 0, -3), "ry": 0.0},
	"pak": {"file": "npc_sensei", "name": "Тренер Пак", "pos": Vector3(31, 0, -3.2), "ry": 0.0},
	"krohin": {"file": "npc_boss", "name": "Крохин", "pos": Vector3(-102, 0, -108.5), "ry": 0.0}}
const SHOP := [
	{"id": "wheels", "name": "Колёса", "desc": "+1 к максимальной скорости", "cost": 500},
	{"id": "bearings", "name": "Подшипники", "desc": "+1,5 к максимальной скорости", "cost": 1500},
	{"id": "grip", "name": "Грип-лента", "desc": "+20% очков за трюки", "cost": 1000},
	{"id": "pocket", "name": "Большой карман", "desc": "Камней в кармане до 10 (вместо 7)", "cost": 700},
	{"id": "balls", "name": "Пульки ×10", "desc": "Металлические шарики: летят дальше и точнее", "cost": 200, "kind": "ammo"}]
const OBJ := [
	"Поговори с тётей Людой (она стоит слева от двора)",
	"Найди дядю Гошу на рынке (кнопка «→ Рынок» вверху)",
	"Листовки: разнеси по адресам (%d/5)",
	"Вернись к дяде Гоше за новой работой",
	"Горячая доставка: отвези пирожки тёте Люде! Осталось %d с",
	"Помой машину дяди Гоши на рынке (%d/14)",
	"Заплати за свет: %d ₽ у двери нашего дома",
	"Сходи к Кеше в скейт-шоп (дом далеко слева)",
	"Купи колёса у Кеши (500 ₽)",
	"Беги к дяде Гоше: на рынке беда!",
	"Догони вора с кассой! Осталось %d с",
	"Вернись к дяде Гоше с кассой",
	"Найди тренера Пака: зал тайквондо справа по улице (кнопка «→ Зал Пака»)",
	"Тренировка: бей мешок кнопкой «Удар» рядом с ним (%d/10)",
	"Принеси тренеру Паку %d ₽ за форму и абонемент",
	"Спарринг! Победи подручного: бей «Ударом», отойди, когда он замахнулся",
	"Вернись к тренеру Паку",
	"Письмо: Крохин ждёт тебя в штабе Сити (кнопка «→ Сити»)",
	"Выбери лавку в Сити и открой своё дело за %d ₽: подойди к лавке и нажми кнопку",
	"К соседней лавке приехал новый арендатор. Поговори с ним",
	"Закупка",
	"Открытие: подойди к своей лавке и включи свет",
	"Крыша",
	"Вернись в штаб Крохина: там гости",
	"Внеси первый взнос Крохину: %d ₽ (подойди к нему)",
	"Акт 3 пройден! Долг по дому: %s ₽. Поговори с Крохиным",
	"Вторая точка: купи ещё одну лавку в Сити за 8000 ₽",
	"Команда: уговори Кешу и дядю Гошу помогать (%d/2)",
	"Реклама: устрой шоу на борде в Скейт-парке (кнопка «→ Скейт-парк»)",
	"Турнир на борде: проедь через все точки за %d с (%d/3)",
	"Тётя Люда зовёт обоих: нужно срочно поговорить",
	"Внеси второй взнос Крохину: 15000 ₽",
	"Склад отца в порту: найди его по метке (кнопка «→ Порт»)",
	"Разговор на причале: поговори с Сашей из Сити",
	"Битва за рынок: Ревизор закрыла его на проверку! Отбейся от охраны (%d/3)",
	"Последний трюк: успей к Крохину до полуночи, проедь все точки за %d с (%d/4)",
	"Погаси остаток долга: %s ₽ (подойди к Крохину, платить можно частями)",
	"Новый день: выйди на причал",
	"Сюжет пройден! Копи деньги, развивай бизнес и катайся. Спасибо за игру"]
const DLG := {
	"prolog": [
		["Саша", "Щёлк, щёлк… Света нет. Холодильник молчит, чайник молчит. Хоть кто-то в этом доме отдыхает."],
		["Тётя Люда", "Доброе утро, Саша! Свет вам отключили за долг, милый. Бабушка в санатории, так что разбираться тебе."],
		["Саша", "Значит, срочно нужны деньги. Хоть какая-нибудь подработка."],
		["Тётя Люда", "Иди на рынок к дяде Гоше. Мужик добрый, работу найдёт. Рынок слева по улице, или нажми кнопку «→ Рынок» вверху."],
		["Тётя Люда", "И бери скейт. На нём ты быстрее автобуса."]],
	"gosha1": [
		["Дядя Гоша", "О, Саша! Чего такой хмурый? Хмурый у нас другой, он по рынку ходит, лучше с ним не пересекаться."],
		["Саша", "Дядя Гоша, у нас свет отключили. Нужны деньги, любые честные."],
		["Дядя Гоша", "Честные у меня есть. Бери листовки моей лавки и разнеси по пяти адресам. Они отмечены на мини-карте жёлтым."],
		["Дядя Гоша", "На скейте быстрее. Только почтовые ящики не сбивай!"]],
	"gosha2": [
		["Дядя Гоша", "Ровно пять! Ни одной не выкинул в урну, уважаю. Деньги получил?"],
		["Дядя Гоша", "Теперь горячая работа, в прямом смысле. Отвези пирожки тёте Люде, пока не остыли. У тебя 90 секунд!"]],
	"deliver_ok": [
		["Тётя Люда", "Пирожки ещё горячие! Саша, ты быстрее любого курьера. Вот тебе за доставку."],
		["Тётя Люда", "А ещё у дяди Гоши на рынке машина вся в грязи. Он давно просит помыть. Сходи, заработаешь."]],
	"wash_ok": [
		["Саша", "Блестит как новая! Теперь можно думать про свет."],
		["Саша", "Нужно накопить на оплату и идти к двери нашего дома. Монеты на улице тоже помогут."]],
	"light_ok": [
		["Саша", "Щёлк! Свет! Чайник! Холодильник! Никогда так не радовался электричеству."],
		["Саша", "Дом теперь приносит немного денег. А скейт совсем облысел: колёса стёрты. Надо к Кеше."]],
	"kesha1": [
		["Кеша", "О, Саша! Это что у тебя? Колёса стёрлись, это не доска, а санки."],
		["Саша", "Денег мало, но колёса нужны."],
		["Кеша", "Колёса стоят 500 ₽. Подшипники и грип позже, когда разбогатеешь. Заходи, вот прайс."]],
	"kesha_hi": [
		["Кеша", "Заходи! Смотри, что есть."]],
	"kesha_ok": [
		["Кеша", "Другое дело! Теперь едет как по маслу. Только в рыночные лавки не врезайся."],
		["Саша", "Спасибо, Кеша! Как раз надо к дяде Гоше."]],
	"gosha3": [
		["Дядя Гоша", "Саша! Беда! Хмурый с подручным утащили мою кассу и бегут по улице!"],
		["Дядя Гоша", "Драться не надо, ты у нас интеллигент. Просто догони! Скейт у тебя теперь отличный."]],
	"thug_caught": [
		["Подручный", "Ай! Ладно-ладно, забирай свою кассу! Только Хмурому не говори!"],
		["Саша", "Передам привет. Кассу несу дяде Гоше."]],
	"gosha4": [
		["Дядя Гоша", "Касса на месте! Саша, ты настоящая находка. Вот премия."],
		["Дядя Гоша", "Хулиганов гонять хорошо, но надо уметь и постоять за себя. Тренер Пак как раз ищет учеников. Его зал справа по улице."]],
	"pak1": [
		["Тренер Пак", "О, новенький! Меня зовут Пак. Тайквондо — это не про драки, а про выдержку и уважение."],
		["Саша", "Мне бы просто научиться постоять за себя."],
		["Тренер Пак", "Тогда начнём с мешка. Десять ударов, и считай честно. Кнопка «Удар» у тебя справа, подойди к мешку во дворе."]],
	"pak2": [
		["Тренер Пак", "Неплохо! Руки есть, ноги тоже. Дальше нужна форма и абонемент. Это 600 ₽."],
		["Тренер Пак", "Не жадничай. Деньги на хорошее дело всегда возвращаются. Приходи, когда соберёшь."]],
	"pak_no": [
		["Тренер Пак", "Пока не хватает. Поработай, собери монеты и приходи. Я никуда не уйду."]],
	"pak3": [
		["Тренер Пак", "Вот так. Форма сидит отлично! Теперь спарринг. Слышишь шаги? Это подручный Хмурого, он пришёл за реваншем."],
		["Саша", "Только без травм, да?"],
		["Тренер Пак", "Это спорт, а не война. Не лезь на рожон: когда он замахнулся, отступи, а потом бей. Победа, когда он сел и сдался."]],
	"spar_win": [
		["Подручный", "Ладно-ладно! Сдаюсь! Ухожу, Хмурому скажу, что тут все сумасшедшие!"],
		["Тренер Пак", "Вот это выдержка! Подойди ко мне."]],
	"pak5": [
		["Тренер Пак", "Не злился, не паниковал, держал дистанцию. Вот это тайквондо. Держи награду за честный бой."],
		["Тренер Пак", "Дальше будут новые районы, соревнования и приёмы. А пока тренируйся и копи деньги."]],
	"hi_pak": [
		["Тренер Пак", "Спина прямая, дыхание ровное, и всё получится. Заходи, когда будет время."]],
	"hi_gosha": [
		["Дядя Гоша", "Заходи, Саша! Работы пока нет, но скоро будет. Рынок любит расторопных."]],
	"hi_lyuda": [
		["Тётя Люда", "Здравствуй, Саша! Кушать хочешь? Шучу, у тебя же скейт, ты на нём всё время едешь."]],
	"hi_krohin": [
		["Крохин", "Считаю проходимость. Не мешайте, пожалуйста. Договор есть договор."]],
	"hi_rival": [
		["Саша (Сити)", "Чего смотришь, деревня? Работай, не отвлекай."]],
	"krohin1": [
		["Крохин", "Саша Ветров? Проходите. Я Крохин. Считать умею, врать нет."],
		["Саша", "Здравствуйте. Мне передали, что вы меня искали."],
		["Крохин", "Не вас, а ваш дом на Липовой. Он под залогом, долг тянется пятнадцать лет. Остаток триста тысяч рублей."],
		["Саша", "Триста тысяч?! Мне только свет включили!"],
		["Крохин", "Погасите пятью взносами: пять тысяч, пятнадцать, сорок, сто и сто сорок. Договор есть договор."],
		["Крохин", "И ещё. Дом записан на двоих. Второго совладельца назвать не могу: тайна клиента. Я не лгу, но и не болтаю."],
		["Саша", "Какого ещё совладельца?.."],
		["Крохин", "Срок долга до дня вашего восемнадцатилетия. В конверте то, что вам оставили. Желаю успехов."]],
	"shop_ok": [
		["Саша", "Лавка моя. Ну, пока в аренду. Но зато на моём месте."],
		["Саша", "Вывеску повесить, дверь покрасить, товар найти. Работы много, а время идёт."]],
	"rival1": [
		["Саша (Сити)", "Эй, деревня. Это моя лавка по соседству. Не мешай."],
		["Саша", "Какая ещё деревня? Я тут всю жизнь живу. А ты вообще кто?"],
		["Саша (Сити)", "Саша. Не смотри так, имя как имя."],
		["Саша", "Ха. Я тоже Саша. Совпадение."],
		["Саша (Сити)", "Ладно, соседи. Только цены не сбивать. И за товаром едем в порт, ящик один на двоих."]],
	"port1": [
		["Саша", "Вот он, ящик. Ого, тяжёлый."],
		["Саша (Сити)", "Стоп. Это мой ящик. Я заказал первый."],
		["Саша", "На накладной моё имя. Саша."],
		["Саша (Сити)", "И на моей Саша. Тут два «Саши» в списке, кто-то что-то напутал."],
		["Саша", "Давай пополам, и без драки."],
		["Чайка Валера", "Кр-р-ра! (хватает пирожки у обоих и улетает)"],
		["Саша (Сити)", "Мои пирожки! Валера, вернись!"],
		["Саша", "Бесполезно. Несём ящик в Сити."]],
	"port2": [
		["Саша", "Ящик на месте. Половина товара моя, половина соседа. Зато без драки."],
		["Саша", "Теперь открываться. Включу свет, и можно торговать."]],
	"open1": [
		["Саша", "Ну что, включаем."],
		["Саша", "Щёлк!"],
		["Саша (Сити)", "Щёлк! ...Стоп. Ты тоже так делаешь?"],
		["Саша", "Что «так»?"],
		["Саша (Сити)", "Забудь. Совпадение. Привычка."],
		["Саша", "Первая выручка есть! А в коробке под прилавком нашёлся рисунок: дом и четыре фигуры."]],
	"roof1": [
		["Хмурый", "Хорошая лавка у вас. Стоила бы дороже, если б её охраняли. Мы с ребятами берём под защиту."],
		["Саша", "Мы не заказывали."],
		["Хмурый", "Все так говорят. Подручный, покажи, что такое защита."],
		["Саша (Сити)", "Деревня, слева. Я справа."],
		["Саша", "Договорились. Только без «деревни»."]],
	"roof_win": [
		["Хмурый", "Ладно-ладно, уходим. Слушайте, а откуда пирожки? Такие, как у тёти Люды?"],
		["Саша", "Это секрет."],
		["Саша (Сити)", "Секрет. Но расскажем, если отстанете."],
		["Саша", "Эй, а ты неплохо бьёшь."],
		["Саша (Сити)", "Ты тоже. Не привыкай."]],
	"revizor1": [
		["Маргарита Павловна", "Господин Крохин, «Север-Инвест» выкупил долг по дому на Липовой. Мне нужен отчёт."],
		["Крохин", "Маргарита Павловна, договор действует до восемнадцатилетия владельца. Раньше срока дом не взыскать."],
		["Маргарита Павловна", "Тогда я проверю рынок. Участок под торговый центр уже согласован."],
		["Саша", "Рынок?! Там дядя Гоша и вся улица!"],
		["Крохин", "Честно, молодой человек: срок ваше восемнадцатилетие. Либо долг закрыт, либо две подписи владельцев. Первый взнос можно внести сегодня."]],
	"pay1": [
		["Крохин", "Пять тысяч. Принято. Выписываю квитанцию."],
		["Саша", "Спасибо. Наверное."],
		["Крохин", "Не благодарите. Договор есть договор. Остаток запишу."],
		["Саша", "А в доме нашёл косяк с зарубками роста. Две колонки, и обе подписаны «Саша»."]],
	"act4_start": [
		["Крохин", "Первый взнос принят. Проходимость у вас растёт, я считал."],
		["Крохин", "Предлагаю вторую точку: ещё лавка в Сити за восемь тысяч. Дешёвый рост это не рост, но и не убыток."],
		["Саша", "Вы сами предлагаете мне расширяться?"],
		["Крохин", "Должник, который зарабатывает, лучше должника, который ждёт чуда. Договор есть договор."]],
	"shop2_ok": [
		["Саша", "Две лавки! Теперь нужна команда."]],
	"team_kesha": [
		["Кеша", "Бизнес без команды как доска без колёс: красиво, но не едет. Я в деле."],
		["Кеша", "Кстати, на оси твоей доски цифра «1». А где парная?"],
		["Саша", "Какая ещё парная?"],
		["Кеша", "Забудь, это я про своё."]],
	"team_gosha": [
		["Дядя Гоша", "Честная цена: помогу, если пирожки будешь привозить на рынок."],
		["Саша", "Договорились."],
		["Дядя Гоша", "И открытки с кораблями бери, пригодятся для рекламы."]],
	"show1": [
		["Саша", "Раз-два! Шоу на борде в честь наших лавок!"],
		["Саша (Сити)", "Я тоже здесь. Двое на бордах это двойная реклама."],
		["Зритель", "Вы одинаково катаетесь! Как отражение!"],
		["Саша", "Совпадение."],
		["Саша (Сити)", "Привычка. Мы оба стучим носком по доске."]],
	"tourney1": [
		["Судья", "Финал для пар! Нужна анкета с семейным фото."],
		["Саша", "У меня только половинка."],
		["Саша (Сити)", "У меня тоже половинка. Странно."],
		["Судья", "Разберётесь после финала. Победа ваша!"]],
	"reveal1": [
		["Тётя Люда", "Саша, Саша. Я должна была сказать раньше. Вы родные. Близнецы."],
		["Саша", "Что?!"],
		["Саша (Сити)", "Нас разлучили?.."],
		["Тётя Люда", "В два года. Бабушка не тянула двоих. Вот коробка с письмами родителей и ваши половинки."],
		["Саша", "«Берегите...»"],
		["Саша (Сити)", "«...друг друга». Вместе читается."],
		["Саша", "Щёлк. Так вот почему у тебя те же привычки."],
		["Саша (Сити)", "Выходит, ты мой родной. Деревня."],
		["Саша", "Это взаимно."]],
	"pay2": [
		["Крохин", "Пятнадцать тысяч. Принято. Остаток записал."],
		["Саша", "Вы очень спокойно это считаете."],
		["Крохин", "Договор есть договор. Хотя последний год я бы не торопился."]],
	"wh1": [
		["Саша", "Папина мастерская катеров. Журнал рейса, письма... и ключ!"],
		["Саша (Сити)", "Ключ от шкатулки. Люда всё это время её хранила."],
		["Саша", "Он оставил нам чертежи. Для двоих."]],
	"pier1": [
		["Саша (Сити)", "У тебя был дом, а у меня тётя Рита и её долги. Я приехал продать долю."],
		["Саша", "Я не знал. Прости."],
		["Саша (Сити)", "Не извиняйся. Я зря злился. Доля остаётся у меня."],
		["Саша", "И у меня. Пополам, как хотели родители."],
		["Саша (Сити)", "Тогда вместе. Но «деревня» остаётся."]],
	"market1": [
		["Маргарита Павловна", "Рынок закрыт на проверку. Прошу покинуть территорию."],
		["Саша", "Тут вся улица торгует! Дядя Гоша, собираемся!"],
		["Маргарита Павловна", "Охрана, выведите их."]],
	"market_win": [
		["Маргарита Павловна", "Так. Бумаги есть бумаги. Но срок по долгу остаётся."],
		["Дядя Гоша", "А пирожки у тёти Люды вкусные, да?"],
		["Маргарита Павловна", "...Вкусные. Проверка продлена. Не радуйтесь."]],
	"last1": [
		["Саша", "Крохин закрывается в полночь! Бегом!"],
		["Чайка Валера", "Кр-р-ра! (уносит папку с бумагами)"],
		["Саша (Сити)", "Валера, верни! ...Вернул. Герой."],
		["Саша", "Вперёд, к Крохину!"]],
	"final1": [
		["Крохин", "Долг закрыт. Договор есть договор. Рву залог."],
		["Крохин", "Скажу честно: пятнадцать лет я продлевал срок. Из уважения к Виктору."],
		["Саша", "Спасибо."],
		["Крохин", "Не благодарите. Выходите на причал, вас ждут."]],
	"final2": [
		["Бабушка Нина", "Дети, простите меня. Я молчала, и мне было стыдно."],
		["Саша (Сити)", "Бабушка, мы всё знаем. Мы вместе."],
		["Саша", "Слышишь? Гудок!"],
		["Саша (Сити)", "Корабль на горизонте."],
		["Саша", "В письме: «Берегите друг друга». Мы беречь будем."]],
	"krohin_wait": [
		["Крохин", "Следующий взнос будет не скоро: рынок ещё не пережил проверку. Приходите, когда будете готовы."]]}

var story := 0
var sp := 0
var step_t := 0.0
var gear: Array = []
var dlg: Array = []
var dlg_i := 0
var dlg_after: Callable = Callable()
var npcs: Dictionary = {}
var tgt_node: MeshInstance3D
var car_mat: StandardMaterial3D
var lamp_built := false
var act_id := ""
var act_label := ""
var mini: Control
var tp_i := 1
var menu_open := false
var thug: Node3D
var thug_wp := 1
var debt_paid := 0
var shop_id := ""
var rival_shop := ""
var memos: Array = []
var rival: Node3D
var roof_extra: Node3D
var m_prop: Node3D
var my_shop_lb: Label3D
var rival_lb: Label3D
var spar_home := Vector3(41, 0.04, 6)
var debt_sum := 0
var hero_t := 0
var fade_until := 0
var shop2 := ""
var shop2_lb: Label3D
var race_pts: Array = []
var race_t := 0.0
var race_lim := 120.0

func _smax() -> float:
	var m := SKATE_MAX
	if "wheels" in gear:
		m += 1.0
	if "bearings" in gear:
		m += 1.5
	return m

func _label(t: String, pos: Vector3, fs: int, c: Color, px := 0.012, vis := 0.0) -> Label3D:
	var lb := Label3D.new()
	if vis > 0.0:
		lb.visibility_range_end = vis
	lb.text = t
	lb.font_size = fs
	lb.pixel_size = px
	lb.position = pos
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.modulate = c
	lb.outline_modulate = Color(0.1, 0.1, 0.1)
	add_child(lb)
	return lb

func _glow_box(pos: Vector3, size: Vector3, c: Color) -> void:
	var b := _box(pos, size, c, false)
	var m := (b.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.2

func _build_market() -> void:
	_skin(_box(Vector3(-50, 0.03, 44), Vector3(40, 0.06, 28), Color.WHITE, false), "cobble", 4.0)
	_box(Vector3(-58, 2.0, 31.5), Vector3(0.3, 4.0, 0.3), Color(0.35, 0.25, 0.2), false)
	_box(Vector3(-42, 2.0, 31.5), Vector3(0.3, 4.0, 0.3), Color(0.35, 0.25, 0.2), false)
	_box(Vector3(-50, 4.0, 31.5), Vector3(16.6, 0.3, 0.3), Color(0.35, 0.25, 0.2), false)
	_label("РЫНОК", Vector3(-50, 5.2, 31.5), 160, Color(1, 0.85, 0.2))
	_market_extra()
	_label("ЛАВКА У ГОШИ", Vector3(-50, 3.6, 39.0), 80, Color(1, 1, 1), 0.008, 30.0)
	if _prop("market", "pallets_tarp", Vector3(-67.4, 0, 50.4), 0.3, 0.9, 70.0) != null:
		_prop("market", "tires", Vector3(-65.4, 0, 51.4), 0.6, 0.8, 70.0)
		_prop("market", "barrels_pallet", Vector3(-33.6, 0, 51.8), -0.3, 0.9, 70.0)
	else:
		for cp in [Vector3(-68, 0.4, 50), Vector3(-66.5, 0.4, 50.4), Vector3(-67.2, 1.2, 50.2), Vector3(-33, 0.4, 52), Vector3(-34.4, 0.4, 51.6)]:
			_box(cp, Vector3(1.0, 0.8, 1.0), Color(0.62, 0.48, 0.3))
	# машина дяди Гоши
	var cn := _prop("vehicles", "car_blue", CAR_POS, PI / 2.0, 0.9, 90.0)
	if cn != null and cn is MeshInstance3D:
		var cmi := cn as MeshInstance3D
		var sm0 := cmi.mesh.surface_get_material(0)
		if sm0 is StandardMaterial3D:
			car_mat = (sm0 as StandardMaterial3D).duplicate() as StandardMaterial3D
			cmi.material_override = car_mat
	if car_mat == null:
		car_mat = _mat(Color(0.38, 0.3, 0.22), 0.6)
		var body := _box(CAR_POS + Vector3(0, 0.65, 0), Vector3(4.2, 0.8, 1.9), Color(0.38, 0.3, 0.22))
		(body.get_child(0) as MeshInstance3D).material_override = car_mat
		var cab := _box(CAR_POS + Vector3(-0.2, 1.4, 0), Vector3(2.3, 0.7, 1.7), Color(0.4, 0.5, 0.6), false)
		(cab.get_child(0) as MeshInstance3D).material_override = car_mat
		for wx in [-1.3, 1.3]:
			for wz in [-0.95, 0.95]:
				_box(CAR_POS + Vector3(wx, 0.3, wz), Vector3(0.7, 0.6, 0.25), Color(0.1, 0.1, 0.1), false)

func _build_shop() -> void:
	var sz := -5.4
	if _new_house("house_modern2", -66, -9, 1.0):
		sz = -3.25
		# вывеска на двух столбах перед домом
		_box(Vector3(-69.2, 1.3, -1.6), Vector3(0.14, 2.6, 0.14), Color(0.35, 0.22, 0.12), false)
		_box(Vector3(-62.8, 1.3, -1.6), Vector3(0.14, 2.6, 0.14), Color(0.35, 0.22, 0.12), false)
		_box(Vector3(-66, 2.3, -1.6), Vector3(6.6, 0.9, 0.1), Color(0.15, 0.17, 0.22), false)
		var sl := Label3D.new()
		sl.text = "СКЕЙТ-ШОП КЕШИ"
		sl.font_size = 120
		sl.pixel_size = 0.009
		sl.position = Vector3(-66, 2.3, -1.46)
		sl.modulate = Color(1, 0.85, 0.2)
		sl.outline_modulate = Color(0.1, 0.1, 0.1)
		sl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		add_child(sl)
	else:
		if not _house_tex(-66, -9, 9.0, 1.0, 0.38):
			_house(-66, -9, 10, 7, 4.5, Color(0.3, 0.35, 0.5), Color(0.2, 0.2, 0.25), 1.0)
		_label("СКЕЙТ-ШОП КЕШИ", Vector3(-66, 3.7, -5.3), 120, Color(1, 0.85, 0.2), 0.009)
	var bc := [Color(0.85, 0.25, 0.2), Color(0.2, 0.6, 0.85), Color(0.9, 0.7, 0.15), Color(0.3, 0.7, 0.4)]
	for k in range(4):
		_box(Vector3(-70.2 + k * 1.1, 1.6, sz - 0.1), Vector3(0.45, 1.5, 0.06), bc[k], false)

func _build_story() -> void:
	for id in NPC_DEF.keys():
		var def: Dictionary = NPC_DEF[id]
		var n := _spawn_npc(str(def["file"]), str(def["name"]), def["pos"], float(def["ry"]), true)
		var an := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
		npcs[id] = {"node": n, "anim": an, "ry": float(def["ry"])}
	for p in L_PTS:
		if _prop("story", "mailbox_luda", p, 0.0 if p.z < 20.0 else PI, 0.0, 70.0) == null:
			_box(p + Vector3(0, 0.45, 0), Vector3(0.12, 0.9, 0.12), Color(0.3, 0.3, 0.35), false)
			_box(p + Vector3(0, 1.0, 0), Vector3(0.6, 0.4, 0.4), Color(0.2, 0.4, 0.85), false)
	tgt_node = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 12.0
	tgt_node.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0.85, 0.1, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tgt_node.material_override = bm
	tgt_node.visible = false
	add_child(tgt_node)

func _spawn_npc(file: String, nm: String, pos: Vector3, ry: float, solid: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = ry
	add_child(n)
	var path := "res://%s.glb" % file
	var sc: PackedScene = null
	if ResourceLoader.exists(path):
		sc = load(path)
	if sc != null:
		var m: Node3D = sc.instantiate()
		m.scale = Vector3.ONE * MODEL_SCALE
		m.position = Vector3(0, MODEL_SCALE, 0)
		n.add_child(m)
		var an := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if an != null:
			for a in an.get_animation_list():
				an.get_animation(a).loop_mode = Animation.LOOP_LINEAR if (a in LOOPING) else Animation.LOOP_NONE
			if an.has_animation("idle"):
				an.play("idle")
	else:
		var pm := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.35
		cap.height = 1.8
		pm.mesh = cap
		pm.material_override = _mat(Color(0.8, 0.5, 0.3))
		pm.position = Vector3(0, 0.9, 0)
		n.add_child(pm)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = 0.4
		sh.height = 1.9
		cs.shape = sh
		cs.position = Vector3(0, 0.95, 0)
		sb.add_child(cs)
		n.add_child(sb)
	var lb := Label3D.new()
	lb.text = nm
	lb.font_size = 64
	lb.pixel_size = 0.006
	lb.position = Vector3(0, 2.4, 0)
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.outline_modulate = Color(0.1, 0.1, 0.1)
	n.add_child(lb)
	return n

func _npc_pos(id: String) -> Vector3:
	return (NPC_DEF[id] as Dictionary)["pos"]

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _spawn_thug() -> void:
	if thug != null:
		thug.queue_free()
	thug = _spawn_npc("npc_thug", "Подручный", THUG_WP[0], 0.0, false)
	thug_wp = 1
	var an := thug.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if an != null and an.has_animation("run"):
		an.play("run")

func _thug_move(d: float) -> void:
	var wp: Vector3 = THUG_WP[thug_wp]
	var dv := wp - thug.position
	dv.y = 0.0
	if dv.length() < 0.6:
		thug_wp = (thug_wp + 1) % THUG_WP.size()
		if thug_wp == 0:
			thug_wp = 1
		return
	thug.position += dv.normalized() * 6.5 * d
	thug.rotation.y = lerp_angle(thug.rotation.y, atan2(dv.x, dv.z), minf(1.0, 10.0 * d))

func _set_step(i: int) -> void:
	story = i
	sp = 0
	step_t = 0.0
	if i == 4:
		step_t = 90.0
	if i == 10:
		step_t = 80.0
		_spawn_thug()
	elif thug != null:
		thug.queue_free()
		thug = null
	if i == 15:
		_spawn_spar()
	elif spar != null:
		spar.queue_free()
		spar = null
	_m_enter(i)
	_apply_story_vis()
	_save()

func _update_car() -> void:
	if car_mat == null:
		return
	var t := 0.0
	if story > 5:
		t = 1.0
	elif story == 5:
		t = clampf(float(sp) / 14.0, 0.0, 1.0)
	if car_mat.albedo_texture != null:
		car_mat.albedo_color = Color(0.5, 0.42, 0.34).lerp(Color.WHITE, t)
	else:
		car_mat.albedo_color = Color(0.38, 0.3, 0.22).lerp(Color(0.2, 0.5, 0.85), t)

func _apply_story_vis() -> void:
	_update_car()
	if story >= 7 and not lamp_built:
		lamp_built = true
		_box(Vector3(3.5, 1.4, -3.0), Vector3(0.12, 2.8, 0.12), Color(0.25, 0.25, 0.3), false)
		_glow_box(Vector3(3.5, 2.9, -3.0), Vector3(0.5, 0.4, 0.5), Color(1, 0.95, 0.6))

func _story_target() -> Variant:
	if story >= 17:
		return _m_target()
	match story:
		12, 14, 16:
			return _npc_pos("pak")
		13:
			return BAG_POS
		15:
			if spar != null:
				return spar.position
		0, 4:
			return _npc_pos("lyuda")
		1, 3, 9, 11:
			return _npc_pos("gosha")
		2:
			return L_PTS[mini(sp, L_PTS.size() - 1)]
		5:
			return CAR_POS
		6:
			return DOOR_POS
		7, 8:
			return _npc_pos("kesha")
		10:
			if thug != null:
				return thug.position
	return null

func _obj_text() -> String:
	if story >= 17:
		return _m_obj()
	var t: String = OBJ[mini(story, OBJ.size() - 1)]
	match story:
		2, 5:
			return t % [sp]
		13:
			return t % [sp]
		14:
			return t % [DOBOK_COST]
		4, 10:
			return t % [int(ceil(step_t))]
		6:
			return t % [LIGHT_COST]
	return t

func _reward(n: int, msg: String) -> void:
	coins += n
	_toast("%s +%d ₽" % [msg, n])
	_sfx("good")
	_save()

func _start_dlg(key: String, after := Callable()) -> void:
	dlg = (DLG[key] as Array).duplicate()
	dlg_i = 0
	dlg_after = after
	stick_id = -1
	stick_vec = Vector2.ZERO

func _dlg_next() -> void:
	dlg_i += 1
	if dlg_i >= dlg.size():
		dlg = []
		var cb := dlg_after
		dlg_after = Callable()
		if cb.is_valid():
			cb.call()

func _talk(id: String) -> void:
	if story >= 17 and _m_talk(id):
		return
	if story == 0 and id == "lyuda":
		_set_step(1)
		_start_dlg("prolog")
	elif story == 1 and id == "gosha":
		_set_step(2)
		_start_dlg("gosha1")
	elif story == 3 and id == "gosha":
		_set_step(4)
		_start_dlg("gosha2")
	elif story == 7 and id == "kesha":
		_set_step(8)
		_start_dlg("kesha1", func(): panel = "shop")
	elif story == 12 and id == "pak":
		_set_step(13)
		_start_dlg("pak1")
	elif story == 14 and id == "pak":
		if coins >= DOBOK_COST:
			coins -= DOBOK_COST
			_sfx("good")
			_set_step(15)
			_start_dlg("pak3")
		else:
			_start_dlg("pak_no")
	elif story == 16 and id == "pak":
		_reward(500, "Награда от тренера Пака!")
		_set_step(17)
		_start_dlg("pak5")
	elif story == 9 and id == "gosha":
		_set_step(10)
		_start_dlg("gosha3")
	elif story == 11 and id == "gosha":
		_reward(200, "Премия от дяди Гоши!")
		_set_step(12)
		_start_dlg("gosha4")
	elif id == "kesha":
		_start_dlg("kesha_hi", func(): panel = "shop")
	else:
		_start_dlg("hi_" + id)

func _act_update() -> void:
	act_id = ""
	act_label = ""
	if state != "play" or dlg.size() > 0 or panel != "" or popup or player == null or aiming:
		return
	var pp := player.global_position
	if story == 5 and _flat_dist(pp, CAR_POS) < 4.5:
		act_id = "wash"
		act_label = "Мыть"
	elif story == 6 and _flat_dist(pp, DOOR_POS) < 3.5:
		act_id = "pay"
		act_label = "Свет"
	elif story >= 17 and _m_act_update(pp):
		pass
	else:
		for id in npcs.keys():
			var n: Node3D = npcs[id]["node"]
			if _flat_dist(pp, n.global_position) < 4.0:
				act_id = "talk:" + str(id)
				act_label = "Говорить"
				break

func _act_press() -> void:
	if act_id == "wash":
		sp += 1
		_update_car()
		if sp >= 14:
			_reward(200, "Машина блестит!")
			_set_step(6)
			_start_dlg("wash_ok")
	elif act_id == "pay":
		if coins >= LIGHT_COST:
			coins -= LIGHT_COST
			_set_step(7)
			_start_dlg("light_ok")
		else:
			_toast("Не хватает: нужно %d ₽" % LIGHT_COST)
	elif act_id.begins_with("shop:") or act_id in ["open", "pay1", "shop2", "pay2", "payall"]:
		_m_act_press()
	elif act_id.begins_with("talk:"):
		_talk(act_id.substr(5))

func _story_process(d: float) -> void:
	if dlg.size() > 0 or player == null:
		return
	var pp := player.global_position
	if story >= 17:
		_m_process(d)
		return
	if story == 2:
		var tp: Vector3 = L_PTS[sp]
		if _flat_dist(pp, tp) < 3.0:
			sp += 1
			if sp >= L_PTS.size():
				_reward(100, "Листовки розданы!")
				_set_step(3)
			else:
				_toast("Листовка доставлена: %d/%d" % [sp, L_PTS.size()])
	elif story == 4:
		step_t -= d
		if _flat_dist(pp, _npc_pos("lyuda")) < 4.5:
			_reward(150, "Доставка выполнена!")
			_set_step(5)
			_start_dlg("deliver_ok")
		elif step_t <= 0.0:
			step_t = 90.0
			_toast("Пирожки остыли! Время вышло, попробуй ещё раз")
	elif story == 8 and "wheels" in gear:
		_set_step(9)
		_start_dlg("kesha_ok")
	elif story == 10 and thug != null:
		step_t -= d
		_thug_move(d)
		if _flat_dist(pp, thug.position) < 3.0:
			_reward(300, "Вор пойман!")
			_set_step(11)
			_start_dlg("thug_caught")
		elif step_t <= 0.0:
			step_t = 80.0
			thug.position = THUG_WP[0]
			thug_wp = 1
			_toast("Вор ушёл! Он вернулся к рынку, попробуй ещё раз")

func _npcs_update(d: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	for id in npcs.keys():
		var e: Dictionary = npcs[id]
		var n: Node3D = e["node"]
		var dist := _flat_dist(pp, n.global_position)
		var vis := dist < 90.0
		if n.visible != vis:
			n.visible = vis
			var an: AnimationPlayer = e["anim"]
			if an != null:
				an.active = vis
		if vis and dist < 7.0:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(pp.x - n.global_position.x, pp.z - n.global_position.z), minf(1.0, 5.0 * d))
		elif vis:
			n.rotation.y = lerp_angle(n.rotation.y, float(e["ry"]), minf(1.0, 3.0 * d))
	var t: Variant = _story_target()
	tgt_node.visible = t != null
	if t != null:
		tgt_node.global_position = (t as Vector3) + Vector3(0, 6.0, 0)

func _district() -> String:
	if player == null:
		return "Липовая"
	var p := player.global_position
	if p.z > 60.0 and p.x > -45.0 and p.x < 75.0:
		return "Порт"
	if p.z < -42.0 and p.x > 40.0:
		return "Гаражи"
	if p.x > 52.0:
		return "Ромашка"
	if p.x < -28.0 and p.z > 30.0:
		return "Рынок"
	if p.z < -45.0 and p.x < -28.0 and p.x > -125.0:
		return "Сити"
	return "Липовая"

# ---------------- мини-карта ----------------
func _mm(p: Vector3) -> Vector2:
	var rel := p - player.global_position
	var fw := Vector3(-sin(yaw), 0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	return Vector2(MM_SIZE * 0.5, MM_SIZE * 0.5) + Vector2(rel.dot(rt), -rel.dot(fw)) * MM_SCALE

func _mm_rect(x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
	mini.draw_colored_polygon(PackedVector2Array([_mm(Vector3(x0, 0, z0)), _mm(Vector3(x1, 0, z0)), _mm(Vector3(x1, 0, z1)), _mm(Vector3(x0, 0, z1))]), c)

func _mini_draw() -> void:
	if player == null or state != "play":
		return
	mini.draw_rect(Rect2(0, 0, MM_SIZE, MM_SIZE), Color(0.3, 0.5, 0.28))
	_mm_rect(-100, 10, 140, 14, Color(0.72, 0.72, 0.74))
	_mm_rect(-100, 26, 140, 30, Color(0.72, 0.72, 0.74))
	_mm_rect(-100, 15, 140, 25, Color(0.25, 0.25, 0.28))
	_mm_rect(-15, -13, 15, 10, Color(0.45, 0.62, 0.4))
	_mm_rect(-9.5, -12.5, 1.5, -5.5, Color(0.8, 0.45, 0.35))
	_mm_rect(-71, -12.5, -61, -5.5, Color(0.3, 0.35, 0.5))
	_mm_rect(29.3, -12.5, 36.7, -5.0, Color(0.8, 0.3, 0.3))
	_mm_rect(-70, 30, -30, 58, Color(0.85, 0.8, 0.65))
	_mm_rect(-120, 104, 160, 200, Color(0.2, 0.45, 0.7))
	_mm_rect(-8.5, 30, -1.5, 62, Color(0.25, 0.25, 0.28))
	_mm_rect(-40, 62, 70, 104, Color(0.62, 0.63, 0.65))
	_mm_rect(54, -31, 106, 11, Color(0.6, 0.6, 0.66))
	_mm_rect(-81, -50, -75, 12, Color(0.25, 0.25, 0.28))
	_mm_rect(-124, -126, -32, -50, Color(0.62, 0.6, 0.55))
	_mm_rect(-107, -121, -97, -112, Color(0.55, 0.3, 0.3))
	_mm_rect(-81, -121, -75, -115, Color(0.85, 0.75, 0.4))
	_mm_rect(-59, -121, -49, -111, Color(0.6, 0.45, 0.35))
	_mm_rect(-123, -95, -111, -81, Color(0.75, 0.4, 0.3))
	_mm_rect(-44, -98, -34, -86, Color(0.7, 0.45, 0.35))
	_mm_rect(-112, -50, -96, -40, Color(0.6, 0.55, 0.5))
	_mm_rect(-59, -50, -49, -42, Color(0.65, 0.4, 0.3))
	_mm_rect(-83, -93, -73, -83, Color(0.35, 0.55, 0.75))
	if true:
		_mm_rect(47, -88, 53, 11, Color(0.25, 0.25, 0.28))
		_mm_rect(50, -91, 110, -85, Color(0.25, 0.25, 0.28))
		_mm_rect(72, -105, 118, -71, Color(0.62, 0.63, 0.65))
		for gk in range(3):
			var gbx := 92.0 + float(gk) * 9.0
			_mm_rect(gbx - 4.0, -101.0, gbx + 4.0, -97.0, Color(0.7, 0.4, 0.3))
			_mm_rect(gbx - 4.0, -79.0, gbx + 4.0, -75.0, Color(0.7, 0.4, 0.3))
		_mm_rect(112, -92, 118, -84, Color(0.8, 0.7, 0.45))
	for id in npcs.keys():
		var n: Node3D = npcs[id]["node"]
		mini.draw_circle(_mm(n.global_position), 4.0, Color(1, 0.6, 0.2))
	var c := Vector2(MM_SIZE * 0.5, MM_SIZE * 0.5)
	var t: Variant = _story_target()
	if t != null:
		var tp := _mm(t as Vector3)
		var dv := tp - c
		var lim := MM_SIZE * 0.5 - 12.0
		var m := maxf(absf(dv.x), absf(dv.y))
		if m > lim:
			dv *= lim / m
		tp = c + dv
		mini.draw_circle(tp, 8.0, Color(0.1, 0.1, 0.1))
		mini.draw_circle(tp, 6.0, Color(1, 0.85, 0.1))
	mini.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(-7, 7), c + Vector2(0, 3), c + Vector2(7, 7)]), Color(1, 1, 1))
	mini.draw_rect(Rect2(0, 0, MM_SIZE, MM_SIZE), Color(1, 1, 1, 0.8), false, 3.0)

# ---------------- окна: диалог и магазин ----------------
func _draw_dialog(s: Vector2) -> void:
	var r := _dlg_rect()
	hud.draw_rect(r, Color(0.08, 0.1, 0.18, 0.92), true)
	hud.draw_rect(r, Color(1, 0.85, 0.3), false, 3.0)
	var line: Array = dlg[dlg_i]
	var who := str(line[0])
	var col := Color(0.6, 0.85, 1) if who == "Саша" else (Color(0.6, 1, 0.75) if who.begins_with("Саша (") else Color(1, 0.85, 0.35))
	if who != "":
		_text(who, Vector2(r.position.x + 24, r.position.y + 40), 30, col)
	hud.draw_multiline_string(font, Vector2(r.position.x + 24, r.position.y + 84), str(line[1]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 48, 26, 4, Color.WHITE)
	hud.draw_rect(_btn_dlg(), Color(0.25, 0.6, 0.3), true)
	hud.draw_rect(_btn_dlg(), Color(1, 1, 1, 0.7), false, 2.0)
	_text_c("Дальше" if dlg_i < dlg.size() - 1 else "Закрыть", _btn_dlg().get_center(), 26)

func _draw_shop_panel(s: Vector2) -> void:
	hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
	var pr := _pr()
	hud.draw_rect(pr, Color(0.2, 0.22, 0.32), true)
	hud.draw_rect(pr, Color(1, 0.85, 0.3), false, 4.0)
	_text_c("Скейт-шоп Кеши", Vector2(pr.get_center().x, pr.position.y + 40), 38)
	hud.draw_rect(_pr_close(), Color(0.7, 0.2, 0.2), true)
	_text_c("Закрыть", _pr_close().get_center(), 20)
	_text("У тебя: %d ₽   камней %d, пулек %d" % [coins, stones, balls], Vector2(pr.position.x + 24, pr.position.y + 110), 26, Color(1, 0.9, 0.3))
	for i in range(SHOP.size()):
		var r := _pr_row(i)
		hud.draw_rect(r, Color(0.28, 0.3, 0.45), true)
		var u: Dictionary = SHOP[i]
		_text(str(u["name"]), Vector2(r.position.x + 14, r.position.y + 26), 24)
		_text(str(u["desc"]), Vector2(r.position.x + 14, r.position.y + 50), 18, Color(0.8, 0.85, 1))
		var b := _pr_buy(i)
		if str(u["id"]) in gear and u.get("kind", "") != "ammo":
			hud.draw_rect(b, Color(0.25, 0.25, 0.3), true)
			_text_c("Куплено", b.get_center(), 22)
		else:
			hud.draw_rect(b, Color(0.8, 0.6, 0.1) if coins >= int(u["cost"]) else Color(0.4, 0.35, 0.3), true)
			_text_c("%d ₽" % int(u["cost"]), b.get_center(), 24)

func _shop_press(p: Vector2) -> void:
	if _pr_close().has_point(p) or not _pr().has_point(p):
		panel = ""
		return
	for i in range(SHOP.size()):
		if _pr_buy(i).has_point(p):
			var u: Dictionary = SHOP[i]
			if str(u["id"]) in gear and u.get("kind", "") != "ammo":
				return
			if u.get("kind", "") == "ammo":
				if balls >= 40:
					_toast("В кармане уже много пулек")
				elif coins >= int(u["cost"]):
					coins -= int(u["cost"])
					balls += 10
					_toast("Куплено: пульки ×10")
					_sfx("good")
					_save()
				else:
					_toast("Не хватает ₽")
					_sfx("bad")
				return
			if coins >= int(u["cost"]):
				coins -= int(u["cost"])
				gear.append(str(u["id"]))
				_toast("Куплено: %s" % u["name"])
				_sfx("good")
				_save()
			else:
				_toast("Не хватает ₽")
				_sfx("bad")

func _btn_act() -> Vector2:
	return _vs() - Vector2(130, 410)

# ---------------- звук (всё синтезируется кодом, файлов не нужно) ----------------
const SR := 22050
var snd: Dictionary = {}
var snd_on := true
var sfx_pl: Array = []
var sfx_i := 0
var roll_pl: AudioStreamPlayer
var music_pl: AudioStreamPlayer

func _wav(s: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	var b := PackedByteArray()
	b.resize(s.size() * 2)
	for i in range(s.size()):
		b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w

func _notes(freqs: Array, note_len: float, vol: float, sq: bool) -> PackedFloat32Array:
	var n := int(note_len * SR)
	var out := PackedFloat32Array()
	out.resize(n * freqs.size())
	for k in range(freqs.size()):
		var f: float = freqs[k]
		for i in range(n):
			var t := float(i) / float(SR)
			var ph := fposmod(f * t, 1.0)
			var w := (1.0 if ph < 0.5 else -1.0) if sq else sin(TAU * ph)
			var env := exp(-4.0 * float(i) / float(n)) * minf(1.0, float(i) / 80.0)
			out[k * n + i] = w * vol * env
	return out

func _sweep(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += lerpf(f0, f1, u) / float(SR)
		out[i] = sin(TAU * ph) * vol * (1.0 - u)
	return out

func _noise(dur: float, vol: float, decay: float, lp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in range(n):
		y += lp * (randf_range(-1.0, 1.0) - y)
		out[i] = y * vol * exp(-decay * float(i) / float(n))
	return out

func _mf(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

func _make_music() -> AudioStreamWAV:
	var rate := 11025
	var beat := 0.6
	var roots := [48.0, 45.0, 41.0, 43.0]
	var minor := [false, true, false, false]
	var pat := [0, 1, 2, 1, 2, 1, 0, 1]
	var total := int(16.0 * beat * float(rate))
	var out := PackedFloat32Array()
	out.resize(total)
	for ch in range(4):
		var r: float = roots[ch]
		var tri: Array = [0.0, 3.0 if minor[ch] else 4.0, 7.0]
		for b in range(4):
			var bf := _mf(r)
			var start := int((float(ch * 4 + b) * beat) * float(rate))
			var len := int(beat * float(rate))
			for i in range(len):
				var t := float(i) / float(rate)
				var ph := fposmod(bf * t, 1.0)
				var w := 4.0 * absf(ph - 0.5) - 1.0
				out[start + i] += w * 0.22 * exp(-2.5 * float(i) / float(len))
		for e in range(8):
			var mf := _mf(r + 24.0 + float(tri[pat[e]]))
			var start2 := int((float(ch * 4) * beat + float(e) * beat * 0.5) * float(rate))
			var len2 := int(beat * 0.5 * float(rate))
			for i in range(len2):
				var t2 := float(i) / float(rate)
				var w2 := 1.0 if fposmod(mf * t2, 1.0) < 0.5 else -1.0
				out[start2 + i] += w2 * 0.09 * exp(-5.0 * float(i) / float(len2))
	return _wav(out, rate, true)

func _build_audio() -> void:
	snd["coin"] = _wav(_notes([988.0, 1319.0], 0.09, 0.35, true), SR)
	snd["jump"] = _wav(_sweep(260.0, 620.0, 0.16, 0.4), SR)
	snd["land"] = _wav(_noise(0.14, 0.9, 6.0, 0.12), SR)
	snd["click"] = _wav(_notes([1100.0], 0.05, 0.35, true), SR)
	snd["blip"] = _wav(_notes([660.0], 0.06, 0.3, true), SR)
	snd["good"] = _wav(_notes([523.0, 659.0, 784.0, 1047.0], 0.11, 0.35, false), SR)
	snd["push"] = _wav(_noise(0.18, 0.7, 4.0, 0.3), SR)
	snd["bad"] = _wav(_notes([300.0, 220.0], 0.14, 0.35, true), SR)
	for i in range(5):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		sfx_pl.append(p)
	roll_pl = AudioStreamPlayer.new()
	roll_pl.stream = _wav(_noise(1.0, 0.7, 0.0, 0.12), SR, true)
	roll_pl.volume_db = -80.0
	add_child(roll_pl)
	roll_pl.play()
	_build_ambient()
	_build_bird_audio()
	_snd_apply()

func _snd_apply() -> void:
	if music_pl != null:
		music_pl.volume_db = -18.0 if snd_on else -80.0

func _sfx(n: String) -> void:
	if not snd_on or sfx_pl.is_empty() or not snd.has(n):
		return
	var p: AudioStreamPlayer = sfx_pl[sfx_i % sfx_pl.size()]
	sfx_i += 1
	p.stream = snd[n]
	p.play()

func _roll_update() -> void:
	if roll_pl == null:
		return
	var on := snd_on and state == "play" and skating and player != null and player.is_on_floor() and skate_speed > 0.8
	if on:
		roll_pl.volume_db = lerpf(-24.0, -8.0, clampf(skate_speed / _smax(), 0.0, 1.0))
		roll_pl.pitch_scale = 0.7 + skate_speed * 0.04
	else:
		roll_pl.volume_db = -80.0

func _btn_snd() -> Rect2:
	return Rect2(_vs().x - 190 - 120, 20, 100, 60)

func _dlg_rect() -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.5 - 520, s.y - 250, 1040, 200)

func _btn_dlg() -> Rect2:
	var r := _dlg_rect()
	return Rect2(r.end.x - 220, r.end.y - 66, 200, 50)

# ---------------- рогатка и птицы (сборка 3) ----------------
const STONE_SPOTS := [Vector3(-50, 0, 12), Vector3(-30, 0, 13), Vector3(-12, 0, 11), Vector3(6, 0, 13), Vector3(20, 0, 12), Vector3(40, 0, 13),
	Vector3(-40, 0, 27), Vector3(-20, 0, 28), Vector3(0, 0, 27), Vector3(18, 0, 28), Vector3(36, 0, 27),
	Vector3(-48, 0, 34.5), Vector3(-60, 0, 36.5), Vector3(-38, 0, 36), Vector3(-66, 0, 50), Vector3(-34, 0, 54), Vector3(-48, 0, 52),
	Vector3(-12, 0, 6), Vector3(12, 0, -9), Vector3(13, 0, 2), Vector3(-13, 0, -4), Vector3(60, 0, 12), Vector3(70, 0, 14)]
const CROW_SPOTS := [Vector3(-56, 0, 47), Vector3(-44, 0, 49), Vector3(-38, 0, 34), Vector3(-62, 0, 34), Vector3(-30, 0, 13),
	Vector3(20, 0, 13), Vector3(40, 0, 13), Vector3(60, 0, 12), Vector3(-66, 0, 50), Vector3(30, 0, 27), Vector3(-20, 0, 28)]
const BIRD_HOMES := [["crow", Vector3(-56, 0, 47)], ["crow", Vector3(20, 0, 13)], ["magpie", Vector3(-38, 0, 34)],
	["sparrow", Vector3(0, 0, 12)], ["sparrow", Vector3(-45, 0, 27)], ["sparrow", Vector3(-50, 0, 36)],
	["sparrow", Vector3(10, 0, 27)], ["sparrow", Vector3(-60, 0, 13)]]
var tree_tops: Array = []
var sling: Node3D
var sling_b1: MeshInstance3D
var sling_b2: MeshInstance3D
var sling_pouch: MeshInstance3D
var sling_pull := 0.0
var stones := 3
var balls := 0
var aiming := false
var use_balls := false
var fire_cd := 0.0
var projs: Array = []
var birds: Array = []
var stone_nodes: Array = []
var stone_respawn: Array = []
var bird_pl: Array = []
var bird_pi := 0
var bird_t := 0.0

func _cap() -> int:
	return 10 if "pocket" in gear else 7

func _btn_sling() -> Vector2:
	return _vs() - Vector2(300, 375)
func _btn_fire2() -> Vector2:
	return Vector2(130, 470)
func _btn_ammo() -> Vector2:
	return _vs() - Vector2(130, 410)

func _build_bird_audio() -> void:
	snd["whoosh"] = _wav(_whoosh(), SR)
	snd["chirp1"] = _wav(_chirp(3200.0, 4600.0, 3), SR)
	snd["chirp2"] = _wav(_chirp(4200.0, 3000.0, 2), SR)
	snd["chirp3"] = _wav(_chirp(3600.0, 5000.0, 4), SR)
	snd["caw"] = _wav(_caw(), SR)
	snd["pick"] = _wav(_notes([700.0, 900.0], 0.05, 0.3, false), SR)
	snd["shot"] = _wav(_sweep(900.0, 250.0, 0.12, 0.45), SR)
	for i in range(3):
		var p := AudioStreamPlayer.new()
		add_child(p)
		bird_pl.append(p)

func _whoosh() -> PackedFloat32Array:
	var n := int(0.55 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var env := pow(sin(PI * pow(u, 0.6)), 1.5)
		y += lerpf(0.03, 0.55, u) * (randf_range(-1.0, 1.0) - y)
		out[i] = y * env * 1.8
	return out

func _chirp(f0: float, f1: float, reps: int) -> PackedFloat32Array:
	var seg := int(0.07 * SR)
	var gap := int(0.035 * SR)
	var out := PackedFloat32Array()
	out.resize((seg + gap) * reps)
	for r in range(reps):
		var ph := 0.0
		for i in range(seg):
			var u := float(i) / float(seg)
			ph += (lerpf(f0, f1, u) + sin(u * 30.0) * 120.0) / float(SR)
			out[r * (seg + gap) + i] = sin(TAU * ph) * 0.55 * sin(PI * u)
	return out

func _caw() -> PackedFloat32Array:
	var n := int(0.3 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += lerpf(520.0, 300.0, u) / float(SR)
		var sq := 1.0 if fposmod(ph, 1.0) < 0.5 else -1.0
		out[i] = (sq * 0.22 + randf_range(-1.0, 1.0) * 0.15) * sqrt(sin(PI * u))
	return out

func _bird_snd(nm: String, pos: Vector3) -> void:
	if not snd_on or player == null or bird_pl.is_empty():
		return
	var dist := _flat_dist(player.global_position, pos)
	if dist > 36.0:
		return
	var p: AudioStreamPlayer = bird_pl[bird_pi % bird_pl.size()]
	bird_pi += 1
	p.stream = snd[nm]
	p.volume_db = 0.0 - dist * 0.6
	p.play()

# ---------- камни на земле ----------
func _build_stones() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 8
	sm.rings = 4
	var mat := _mat(Color(0.52, 0.5, 0.48), 0.9)
	for p in STONE_SPOTS:
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.scale = Vector3(1.0, 0.65, 0.85)
		mi.position = p + Vector3(0, 0.1, 0)
		add_child(mi)
		stone_nodes.append(mi)
		stone_respawn.append(0.0)

func _stones_update(d: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	for i in range(stone_nodes.size()):
		var s: Node3D = stone_nodes[i]
		if s.visible:
			if stones < _cap() and _flat_dist(pp, s.global_position) < 1.4:
				s.visible = false
				stone_respawn[i] = 40.0
				stones += 1
				_sfx("pick")
		else:
			stone_respawn[i] = float(stone_respawn[i]) - d
			if float(stone_respawn[i]) <= 0.0:
				s.visible = true

# ---------- птицы ----------
func _bpart(parent: Node3D, mesh: Mesh, pos: Vector3, sc: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, 0.9)
	mi.position = pos
	mi.scale = sc
	parent.add_child(mi)
	return mi

func _make_bird(kind: String, home: Vector3) -> Dictionary:
	var sz := 1.0
	var col := Color(0.08, 0.08, 0.1)
	var belly := col
	var beak := Color(0.15, 0.12, 0.1)
	if kind == "magpie":
		sz = 0.85
		col = Color(0.05, 0.05, 0.09)
		belly = Color(0.95, 0.95, 0.95)
	elif kind == "gull":
		sz = 1.25
		col = Color(0.6, 0.65, 0.72)
		belly = Color(0.97, 0.97, 0.97)
		beak = Color(0.95, 0.75, 0.2)
	elif kind == "sparrow":
		sz = 0.4
		col = Color(0.55, 0.4, 0.28)
		belly = Color(0.82, 0.76, 0.66)
		beak = Color(0.85, 0.65, 0.2)
	var root := Node3D.new()
	root.position = home + Vector3(0, 0.04, 0)
	add_child(root)
	var pv := Node3D.new()
	pv.scale = Vector3.ONE * sz
	root.add_child(pv)
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 10
	sph.rings = 5
	_bpart(pv, sph, Vector3(0, 0.3, 0), Vector3(0.3, 0.26, 0.5), col)
	_bpart(pv, sph, Vector3(0, 0.25, 0.05), Vector3(0.26, 0.2, 0.38), belly)
	var head := Node3D.new()
	head.position = Vector3(0, 0.44, 0.25)
	pv.add_child(head)
	_bpart(head, sph, Vector3.ZERO, Vector3(0.2, 0.2, 0.2), col)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.045
	cm.height = 0.17
	var bk := _bpart(head, cm, Vector3(0, -0.02, 0.13), Vector3.ONE, beak)
	bk.rotation.x = PI / 2.0
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	var tail := _bpart(pv, bm, Vector3(0, 0.3, -0.36), Vector3(0.1, 0.03, 0.32), col)
	tail.rotation.x = -0.25
	for sx in [-0.06, 0.06]:
		_bpart(pv, bm, Vector3(sx, 0.1, 0.02), Vector3(0.02, 0.2, 0.02), Color(0.15, 0.12, 0.1))
	var wl := Node3D.new()
	wl.position = Vector3(0.14, 0.36, 0.05)
	pv.add_child(wl)
	_bpart(wl, bm, Vector3(0.18, 0, 0), Vector3(0.36, 0.02, 0.22), col)
	var wr := Node3D.new()
	wr.position = Vector3(-0.14, 0.36, 0.05)
	pv.add_child(wr)
	_bpart(wr, bm, Vector3(-0.18, 0, 0), Vector3(0.36, 0.02, 0.22), col)
	return {"node": root, "pv": pv, "head": head, "wl": wl, "wr": wr, "kind": kind, "home": home, "sz": sz,
		"state": "idle", "t": randf_range(0.5, 3.0), "tgt": home, "from": home, "p": 0.0, "dur": 1.0, "alive": true,
		"respawn": 0.0, "die_t": 0.0, "chirp": randf_range(2.0, 6.0), "seed": randf() * 6.0}

func _build_birds() -> void:
	for h in BIRD_HOMES:
		var b := _make_bird(str(h[0]), h[1])
		b["gy"] = 0.04
		birds.append(b)
	var k := 0
	for tp in tree_tops:
		if k >= 8:
			break
		k += 1
		for j in range(2):
			var hp: Vector3 = tp + Vector3(-0.5 + j * 1.0, 0.0, randf_range(-0.4, 0.4))
			var b := _make_bird("sparrow", hp)
			b["gy"] = hp.y
			b["perch"] = true
			b["node"].position = hp
			b["chirp"] = randf_range(0.5, 3.0)
			birds.append(b)


func _bird_pick_target(b: Dictionary, r: float) -> Vector3:
	var home: Vector3 = b["home"]
	var a := randf() * TAU
	return home + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, r)

func _bird_fly_to(b: Dictionary, to: Vector3, speed: float, arc := 3.0) -> void:
	var n: Node3D = b["node"]
	b["state"] = "fly"
	b["from"] = n.position
	b["tgt"] = to
	b["arc"] = arc
	b["p"] = 0.0
	b["dur"] = maxf(0.8, to.distance_to(n.position) / speed)

func _flee(b: Dictionary, from_pos: Vector3) -> void:
	var n: Node3D = b["node"]
	var away := n.position - from_pos
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(randf() - 0.5, 0, randf() - 0.5)
	away = away.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
	var to := n.position + away * randf_range(20.0, 32.0)
	to.y = 0.04
	_bird_fly_to(b, to, 9.0, 6.0)
	b["away_t"] = randf_range(18.0, 30.0)
	_bird_snd("chirp" + str(1 + randi() % 3) if str(b["kind"]) == "sparrow" else "caw", n.position)

func _hit_bird(b: Dictionary) -> void:
	var n: Node3D = b["node"]
	b["alive"] = false
	b["die_t"] = 0.25
	b["respawn"] = randf_range(35.0, 60.0)
	_poof(n.global_position + Vector3(0, 0.35, 0))
	_sfx("whoosh")
	coins += 1
	stats["birds"] = int(stats["birds"]) + 1
	_toast("Вжух! +1 очко, +1 ₽")
	_save()

func _poof(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 40
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	p.mesh = sm
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3(1, 0.5, 0.2)
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(4.0, 2.5, 1.0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0.18, 0.18, 0.2, 1.0), Color(0.5, 0.5, 0.55, 0.7), Color(0.8, 0.8, 0.85, 0.0)])
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

func _birds_update(d: float) -> void:
	if player == null:
		return
	bird_t += d
	var pp := player.global_position
	var cf := -cam.global_transform.basis.z
	cf.y = 0.0
	cf = cf.normalized()
	for b in birds:
		var n: Node3D = b["node"]
		var kind := str(b["kind"])
		var perch := bool(b.get("perch", false))
		var dist := _flat_dist(pp, n.position)
		if not bool(b["alive"]):
			var pv0: Node3D = b["pv"]
			var dt := float(b["die_t"])
			if dt > 0.0:
				dt -= d
				b["die_t"] = dt
				pv0.scale = Vector3.ONE * float(b["sz"]) * clampf(dt / 0.25, 0.0, 1.0)
				if dt <= 0.0:
					n.visible = false
			else:
				b["respawn"] = float(b["respawn"]) - d
				if float(b["respawn"]) <= 0.0:
					var spots: Array = []
					for sp in CROW_SPOTS:
						var dd := _flat_dist(pp, sp)
						var dirp: Vector3 = sp - pp
						dirp.y = 0.0
						var infront := dirp.normalized().dot(cf) > 0.2
						if sp.distance_to(b["home"]) > 5.0 and (dd > 70.0 or (dd > 45.0 and not infront)):
							spots.append(sp)
					if spots.is_empty():
						b["respawn"] = 2.0
					else:
						var spot: Vector3 = spots[randi() % spots.size()]
						var away: Vector3 = spot - pp
						away.y = 0.0
						var startp: Vector3 = spot + away.normalized() * 25.0 + Vector3(0, 7.0, 0)
						b["alive"] = true
						b["home"] = spot
						b["gy"] = 0.04
						n.position = startp
						pv0.scale = Vector3.ONE * float(b["sz"])
						n.visible = true
						_bird_fly_to(b, spot + Vector3(0, 0.04, 0), 7.0, 2.0)
						b["away_t"] = 0.0
			continue
		if dist > 75.0:
			n.visible = false
			continue
		n.visible = true
		var wl: Node3D = b["wl"]
		var wr: Node3D = b["wr"]
		var head: Node3D = b["head"]
		var st := str(b["state"])
		var scare := 7.0 if perch else (7.0 if kind == "sparrow" else 11.0)
		if st != "fly" and dist < scare:
			_flee(b, pp)
			continue
		if st == "idle":
			wl.rotation.z = 0.0
			wr.rotation.z = 0.0
			head.rotation.x = maxf(0.0, sin(bird_t * 9.0 + float(b["seed"]))) * 0.6 if fmod(bird_t * 0.5 + float(b["seed"]), 2.0) < 0.7 else 0.0
			var at := float(b.get("away_t", 0.0))
			if at > 0.0:
				at -= d
				b["away_t"] = at
				if at <= 0.0:
					var hm: Vector3 = b["home"]
					if _flat_dist(pp, hm) > 16.0:
						_bird_fly_to(b, Vector3(hm.x, float(b["gy"]), hm.z), 7.0, 4.0)
					else:
						b["away_t"] = 4.0
			elif not perch:
				b["t"] = float(b["t"]) - d
				if float(b["t"]) <= 0.0:
					b["state"] = "hop"
					b["tgt"] = _bird_pick_target(b, 7.0)
		elif st == "hop":
			var tg: Vector3 = b["tgt"]
			var dv := tg - n.position
			dv.y = 0.0
			if dv.length() < 0.25:
				b["state"] = "idle"
				b["t"] = randf_range(1.5, 4.5)
				n.position.y = 0.04
			else:
				var sp2 := 1.2 if kind == "sparrow" else 1.7
				n.position += dv.normalized() * sp2 * d
				n.position.y = 0.04 + absf(sin(bird_t * 12.0 + float(b["seed"]))) * 0.07
				n.rotation.y = lerp_angle(n.rotation.y, atan2(dv.x, dv.z), minf(1.0, 8.0 * d))
		elif st == "fly":
			b["p"] = float(b["p"]) + d / float(b["dur"])
			var pr := minf(float(b["p"]), 1.0)
			var fr: Vector3 = b["from"]
			var to: Vector3 = b["tgt"]
			var np := fr.lerp(to, pr)
			np.y = lerpf(fr.y, to.y, pr) + sin(pr * PI) * float(b.get("arc", 3.0))
			var mv := np - n.position
			mv.y = 0.0
			if mv.length() > 0.01:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(mv.x, mv.z), minf(1.0, 10.0 * d))
			n.position = np
			var fl := sin(bird_t * 26.0) * 0.9
			wl.rotation.z = fl
			wr.rotation.z = -fl
			if pr >= 1.0:
				b["state"] = "idle"
				b["t"] = randf_range(1.5, 4.0)
				n.position = to
		b["chirp"] = float(b["chirp"]) - d
		if float(b["chirp"]) <= 0.0:
			if kind == "sparrow":
				b["chirp"] = randf_range(1.2, 3.5) if perch else randf_range(2.0, 5.0)
				if st != "fly" or randf() < 0.5:
					_bird_snd("chirp" + str(1 + randi() % 3), n.position)
			else:
				b["chirp"] = randf_range(5.0, 12.0)
				if randf() < 0.6:
					_bird_snd("caw", n.position)

# ---------- стрельба ----------
func _build_sling() -> void:
	if sling != null:
		sling.queue_free()
	sling = Node3D.new()
	sling.visible = false
	sling.position = Vector3(0.2, 1.3, 0.5)
	visual.add_child(sling)
	var wood := _mat(Color(0.45, 0.28, 0.14), 0.9)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.026
	cm.height = 0.16
	var st := MeshInstance3D.new()
	st.mesh = cm
	st.material_override = wood
	st.position = Vector3(0, -0.04, 0)
	sling.add_child(st)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.12, 0.03)
	for sx in [-1.0, 1.0]:
		var pr := MeshInstance3D.new()
		pr.mesh = bm
		pr.material_override = wood
		pr.position = Vector3(sx * 0.03, 0.08, 0)
		pr.rotation.z = -sx * 0.4
		sling.add_child(pr)
	var rb := BoxMesh.new()
	rb.size = Vector3(0.012, 0.012, 1.0)
	var rm := _mat(Color(0.12, 0.1, 0.1), 0.6)
	sling_b1 = MeshInstance3D.new()
	sling_b1.mesh = rb
	sling_b1.material_override = rm
	sling.add_child(sling_b1)
	sling_b2 = MeshInstance3D.new()
	sling_b2.mesh = rb
	sling_b2.material_override = rm
	sling.add_child(sling_b2)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.05, 0.04, 0.02)
	sling_pouch = MeshInstance3D.new()
	sling_pouch.mesh = pm
	sling_pouch.material_override = _mat(Color(0.35, 0.2, 0.1), 0.9)
	sling.add_child(sling_pouch)

func _band(n: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dv := b - a
	var l := dv.length()
	if l < 0.001:
		return
	var up := Vector3.UP if absf(dv.normalized().y) < 0.95 else Vector3.RIGHT
	n.transform = Transform3D(Basis.looking_at(dv, up) * Basis.from_scale(Vector3(1, 1, l)), (a + b) * 0.5)

func _sling_update(d: float) -> void:
	if sling == null:
		return
	var fp := aiming and not skating
	sling.visible = fp
	if model != null:
		model.visible = not (fp and cam.position.length() < 0.8)
	if not fp:
		if sling.get_parent() != visual:
			sling.reparent(visual, false)
			sling.position = Vector3(0.2, 1.3, 0.5)
			sling.rotation = Vector3.ZERO
		return
	if sling.get_parent() != cam:
		sling.reparent(cam, false)
		sling.position = Vector3(0.17, -0.2, -0.42)
		sling.rotation = Vector3(0.25, PI, 0.0)
	var want := 1.0 if fire_cd < 0.25 else 0.0
	sling_pull = move_toward(sling_pull, want, (4.0 if want > 0.5 else 30.0) * d)
	var p := Vector3(0, 0.13, -0.03 - sling_pull * 0.3)
	sling_pouch.position = p
	_band(sling_b1, Vector3(-0.065, 0.14, 0), p)
	_band(sling_b2, Vector3(0.065, 0.14, 0), p)

func _toggle_aim() -> void:
	if skating:
		return
	aiming = not aiming
	_sfx("click")

func _seg_dist(a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := 0.0
	if l2 > 0.0001:
		t = clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(c)

func _fire() -> void:
	if fire_cd > 0.0 or player == null:
		return
	var cnt := balls if use_balls else stones
	if cnt <= 0:
		_toast("Нет пулек" if use_balls else "Нет камней: подбери на земле")
		_sfx("bad")
		return
	if use_balls:
		balls -= 1
	else:
		stones -= 1
	fire_cd = 0.45
	sling_pull = 0.0
	var cf := -cam.global_transform.basis.z
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + cf * 60.0)
	q.exclude = [player.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var tgt: Vector3 = from + cf * 60.0
	if not h.is_empty():
		tgt = h["position"]
	var fw := Vector3(sin(heading), 0, cos(heading))
	var origin := cam.global_position + cf * 0.5 + Vector3(0, -0.12, 0)
	var dir := (tgt - origin).normalized()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06 if use_balls else 0.08
	sm.height = sm.radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _mat(Color(0.8, 0.82, 0.88), 0.2) if use_balls else _mat(Color(0.5, 0.48, 0.46), 0.9)
	mi.position = origin
	add_child(mi)
	projs.append({"node": mi, "vel": dir * (52.0 if use_balls else 38.0), "g": 3.0 if use_balls else 7.0, "life": 2.5, "r": 0.9 if use_balls else 0.55})
	_sfx("shot")
	_save()

func _proj_update(d: float) -> void:
	fire_cd = maxf(0.0, fire_cd - d)
	var space := get_world_3d().direct_space_state
	var i := projs.size() - 1
	while i >= 0:
		var pr: Dictionary = projs[i]
		var n: Node3D = pr["node"]
		var v: Vector3 = pr["vel"]
		v.y -= float(pr["g"]) * d
		pr["vel"] = v
		pr["life"] = float(pr["life"]) - d
		var a := n.global_position
		var b2 := a + v * d
		var done := float(pr["life"]) <= 0.0
		var q := PhysicsRayQueryParameters3D.create(a, b2)
		q.exclude = [player.get_rid()]
		var hh := space.intersect_ray(q)
		var seg_end := b2
		if not hh.is_empty():
			seg_end = hh["position"]
			done = true
		for bd in birds:
			var bn: Node3D = bd["node"]
			if not bool(bd["alive"]) or not bn.visible:
				continue
			var c := bn.global_position + Vector3(0, 0.3, 0)
			var dist := _seg_dist(a, seg_end, c)
			if str(bd["kind"]) == "sparrow":
				if dist < 2.2 and str(bd["state"]) != "fly":
					_flee(bd, a)
			elif dist < float(pr["r"]):
				_hit_bird(bd)
				done = true
				break
		n.global_position = seg_end
		if done:
			n.queue_free()
			projs.remove_at(i)
		i -= 1

func _draw_sling_hud(s: Vector2) -> void:
	if skating:
		return
	var bc := _btn_sling()
	_btn_draw(bc, 46, Color(0.2, 0.45, 0.25, 0.7) if not aiming else Color(0.7, 0.4, 0.1, 0.8))
	_text_c("Отбой" if aiming else "Рогатка", bc, 17)
	_text_c("К %d  П %d" % [stones, balls], bc + Vector2(0, 66), 17, Color(1, 1, 1, 0.9))
	if aiming:
		var c := s * 0.5
		hud.draw_arc(c, 18.0, 0.0, TAU, 28, Color(1, 1, 1, 0.9), 2.5)
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dv := Vector2(cos(a), sin(a))
			hud.draw_line(c + dv * 12.0, c + dv * 30.0, Color(1, 1, 1, 0.9), 2.5)
		hud.draw_circle(c, 2.5, Color(1, 0.3, 0.2))
		_btn_draw(_btn_fire2(), 52, Color(0.7, 0.15, 0.15, 0.6))
		_text_c("Огонь", _btn_fire2(), 22)
		var ac := _btn_ammo()
		_btn_draw(ac, 46, Color(0.25, 0.25, 0.4, 0.75))
		_text_c("Пулька" if use_balls else "Камень", ac, 17)


# ---------------- зал тайквондо и спарринг ----------------
var spar: Node3D
var spar_hp := 50.0
var php := 100.0
var spar_cd := 1.5
var spar_wind := 0.0
var spar_stun := 0.0
var bag_pivot: Node3D
var bag_sway := 0.0
var bag_t := 0.0

func _build_dojo() -> void:
	if _new_house("house_bungalow", DOJO.x, DOJO.z, 1.0):
		pass
	elif not _house_tex(DOJO.x, DOJO.z, 8.0, 1.0, -0.17):
		_house(DOJO.x, DOJO.z, 9, 7, 4.5, Color(0.93, 0.9, 0.82), Color(0.65, 0.15, 0.15), 1.0)
	_box(Vector3(DOJO.x - 3.8, 1.2, DOJO.z + 5.6), Vector3(0.14, 2.4, 0.14), Color(0.35, 0.22, 0.12), false)
	_box(Vector3(DOJO.x - 3.8, 2.5, DOJO.z + 5.6), Vector3(2.8, 0.8, 0.1), Color(0.55, 0.12, 0.12), false)
	_label("ТАЙКВОНДО", Vector3(DOJO.x - 3.8, 2.5, DOJO.z + 5.7), 48, Color(1, 0.9, 0.5))
	_box(Vector3(BAG_POS.x, 0.03, BAG_POS.z), Vector3(3.6, 0.06, 3.2), Color(0.6, 0.78, 0.5), false)
	_box(Vector3(BAG_POS.x + 1.8, 1.75, BAG_POS.z), Vector3(0.14, 3.5, 0.14), Color(0.35, 0.22, 0.12), false)
	_box(Vector3(BAG_POS.x + 0.6, 3.45, BAG_POS.z), Vector3(2.4, 0.14, 0.14), Color(0.35, 0.22, 0.12), false)
	bag_pivot = Node3D.new()
	bag_pivot.position = Vector3(BAG_POS.x, 3.4, BAG_POS.z)
	add_child(bag_pivot)
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.3
	var bm := MeshInstance3D.new()
	bm.mesh = cm
	bm.material_override = _mat(Color(0.75, 0.15, 0.15), 0.7)
	bm.position = Vector3(0, -1.5, 0)
	bag_pivot.add_child(bm)
	var ch := BoxMesh.new()
	ch.size = Vector3(0.03, 0.8, 0.03)
	var cmi := MeshInstance3D.new()
	cmi.mesh = ch
	cmi.material_override = _mat(Color(0.3, 0.3, 0.33))
	cmi.position = Vector3(0, -0.4, 0)
	bag_pivot.add_child(cmi)

func _npc_anim(n: Node3D, a: String) -> void:
	var an := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if an != null and an.has_animation(a) and an.current_animation != a:
		an.play(a)

func _spawn_spar() -> void:
	if spar != null:
		spar.queue_free()
	spar_home = SPAR_START
	spar = _spawn_npc("npc_thug", "Подручный", SPAR_START, PI, false)
	spar_hp = 50.0
	php = 100.0
	spar_cd = 2.0
	spar_wind = 0.0
	spar_stun = 0.0

func _fight_hit() -> void:
	if player == null:
		return
	var pp := player.global_position
	if story == 13 and _flat_dist(pp, BAG_POS) < 2.8:
		sp += 1
		bag_sway = 1.0
		_sfx("land")
		if sp >= 10:
			_reward(200, "Мешок побеждён!")
			_set_step(14)
			_start_dlg("pak2")
		else:
			_toast("Удар по мешку: %d/10" % sp)
	elif (story == 15 or _roof_fight()) and spar != null and dlg.size() == 0 and _flat_dist(pp, spar.position) < 2.7:
		var dv := spar.position - pp
		heading = atan2(dv.x, dv.z)
		spar_hp -= 10.0 if punch_n % 2 == 1 else 14.0
		spar_stun = 0.45
		spar.position += dv.normalized() * 0.7
		_sfx("whoosh")
		spar_wind = 0.0
		if spar_hp <= 0.0:
			_npc_anim(spar, "fall")
			if story == 15:
				_set_step(16)
				_start_dlg("spar_win")
			else:
				_roof_down()
		else:
			_npc_anim(spar, "land")

func _fight_update(d: float) -> void:
	bag_t += d
	if bag_pivot != null:
		bag_sway = maxf(0.0, bag_sway - d * 0.6)
		bag_pivot.rotation.z = sin(bag_t * 9.0) * bag_sway * 0.35
	if not (story == 15 or _roof_fight()) or spar == null or dlg.size() > 0 or player == null:
		return
	var pp := player.global_position
	var dv := pp - spar.position
	dv.y = 0.0
	var dist := dv.length()
	spar.rotation.y = lerp_angle(spar.rotation.y, atan2(dv.x, dv.z), minf(1.0, 8.0 * d))
	if spar_stun > 0.0:
		spar_stun -= d
		return
	if spar_wind > 0.0:
		spar_wind -= d
		if spar_wind <= 0.0:
			if dist < 2.4:
				php -= 8.0
				vel += dv.normalized() * 5.0
				_sfx("bad")
				_toast("Подручный попал! Береги дыхание")
			_npc_anim(spar, "idle")
			if php <= 0.0:
				php = 100.0
				spar_hp = 50.0
				spar.position = spar_home
				spar_cd = 2.5
				_toast("Не вышло! Тренер Пак: «Соберись и ещё раз!»")
		return
	if dist > 1.8:
		spar.position += dv.normalized() * 3.4 * d
		_npc_anim(spar, "run")
	else:
		_npc_anim(spar, "idle")
		spar_cd -= d
		if spar_cd <= 0.0:
			spar_cd = 1.6
			spar_wind = 0.55
			_npc_anim(spar, "punch" if randi() % 2 == 0 else "kick")

func _draw_fight(s: Vector2) -> void:
	if not (story == 15 or _roof_fight()) or spar == null or dlg.size() > 0:
		return
	var w := 360.0
	var x0 := s.x * 0.5 - w * 0.5
	_text("Подручный", Vector2(x0, 98), 18, Color(1, 0.85, 0.85))
	hud.draw_rect(Rect2(x0, 104, w, 16), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(x0, 104, w * clampf(spar_hp / 50.0, 0.0, 1.0), 16), Color(0.85, 0.2, 0.2))
	_text("Саша", Vector2(x0, 140), 18, Color(0.85, 1, 0.85))
	hud.draw_rect(Rect2(x0, 146, w, 16), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(x0, 146, w * clampf(php / 100.0, 0.0, 1.0), 16), Color(0.25, 0.75, 0.3))


# ---------------- дома из 3D-модели, столбы, деревья ----------------
const HUES := [0.38, -0.17, 0.2, -0.3, -0.08, 0.5, -0.22, 0.3]
const HOUSE_SHADER := """shader_type spatial;
uniform sampler2D tex : source_color;
uniform float hue_shift = 0.0;
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec3 h = rgb2hsv(c);
	if (h.x > 0.17 && h.x < 0.5 && h.y > 0.18) {
		h.x = fract(h.x + hue_shift + 1.0);
	}
	ALBEDO = hsv2rgb(h);
	ROUGHNESS = 0.9;
}
"""
var house_scene: PackedScene
var house_shader: Shader

func _col_boxr(origin: Vector3, rot_y: float, off: Vector3, size: Vector3, rot_x: float, k: float) -> void:
	var sb := StaticBody3D.new()
	var bs := Basis(Vector3.UP, rot_y)
	sb.position = origin + bs * (off * k)
	sb.basis = bs * Basis(Vector3.RIGHT, rot_x)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size * k
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)

const HM := {
	"house_ranch": [17.0, 7.33, 10.17, 2.7],
	"house_bungalow": [15.0, 7.02, 9.47, 2.0],
	"house_farm": [18.0, 8.05, 10.16, 2.0],
	"house_modern2": [15.0, 7.94, 11.31, 2.5],
	"house_capecod": [12.0, 7.66, 10.03, 0.9],
	"house_yellow2": [12.0, 13.71, 11.96, 0.0],
}
const HM_LIST := ["house_bungalow", "house_farm", "house_modern2", "house_capecod", "house_yellow2", "house_ranch"]
var pack_cache := {}

func _pack_node(pack: String, node_name: String) -> Node3D:
	if not pack_cache.has(pack):
		var path := "res://pack_%s.glb" % pack
		var root: Node = null
		if ResourceLoader.exists(path):
			var ps = load(path)
			if ps is PackedScene:
				root = (ps as PackedScene).instantiate()
		pack_cache[pack] = root
	var r = pack_cache[pack]
	if r == null:
		return null
	var n: Node = r.find_child(node_name, true, false)
	if n == null:
		return null
	var c := n.duplicate() as Node3D
	if c is MeshInstance3D:
		(c as MeshInstance3D).visibility_range_end = 130.0
	return c

func _new_house(model: String, x: float, z: float, face_z: float) -> bool:
	var n := _pack_node("lipovaya", model)
	if n == null:
		return false
	var hd: Array = HM[model]
	n.position = Vector3(x, 0, z)
	n.rotation.y = 0.0 if face_z > 0.0 else PI
	add_child(n)
	var sgn := 1.0 if face_z > 0.0 else -1.0
	house_doors.append(Vector3(x + float(hd[3]) * sgn, 0.0, z))
	var ry := 0.0 if face_z > 0.0 else PI
	_col_boxr(Vector3(x, 0, z), ry, Vector3(0, float(hd[1]) * 0.5, -0.5), Vector3(float(hd[0]) - 0.8, float(hd[1]), float(hd[2]) - 1.8), 0.0, 1.0)
	if face_z > 0.0:
		_mailbox(x + 4.6, 11.7, 0.0)
	else:
		_mailbox(x - 4.6, 28.4, PI)
	return true

func _house_tex(x: float, z: float, sc: float, face_z: float, hue: float) -> bool:
	if house_scene == null:
		if not ResourceLoader.exists("res://house_sasha.glb"):
			return false
		house_scene = load("res://house_sasha.glb")
		if house_scene == null:
			return false
		house_shader = Shader.new()
		house_shader.code = HOUSE_SHADER
	var m: Node3D = house_scene.instantiate()
	m.scale = Vector3.ONE * sc
	m.rotation.y = PI / 2.0 if face_z > 0.0 else -PI / 2.0
	m.position = Vector3(x, 0, z)
	add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi as MeshInstance3D
		mesh.visibility_range_end = 120.0
		if absf(hue) < 0.001:
			continue
		for si in range(mesh.mesh.get_surface_count()):
			var bm := mesh.get_active_material(si) as BaseMaterial3D
			if bm != null and bm.albedo_texture != null:
				var sm := ShaderMaterial.new()
				sm.shader = house_shader
				sm.set_shader_parameter("tex", bm.albedo_texture)
				sm.set_shader_parameter("hue_shift", hue)
				mesh.set_surface_override_material(si, sm)
	var k := sc / 13.5
	house_doors.append(Vector3(x + (2.7 * k if face_z > 0.0 else -2.7 * k), 0.0, z))
	var ry := 0.0 if face_z > 0.0 else PI
	var o := Vector3(x, 0, z)
	_col_boxr(o, ry, Vector3(0, 6.0, -1.05), Vector3(12.4, 12.0, 10.1), 0.0, k)
	_col_boxr(o, ry, Vector3(2.6, 0.455, 4.4), Vector3(5.4, 0.91, 1.2), 0.0, k)
	_col_boxr(o, ry, Vector3(2.7, 0.367, 5.85), Vector3(2.8, 0.2, 1.93), atan2(0.91, 1.7), k)
	return true

func _wire(a: Vector3, b: Vector3, rm: BoxMesh, mat: Material) -> void:
	var n := MeshInstance3D.new()
	n.mesh = rm
	n.material_override = mat
	add_child(n)
	_band(n, a, b)

func _build_poles() -> void:
	var rm := BoxMesh.new()
	rm.size = Vector3(0.035, 0.035, 1.0)
	var wm := _mat(Color(0.08, 0.08, 0.1), 0.6)
	var xs := [-84.0, -56.0, -28.0, 0.0, 28.0, 50.0]
	var pz := 10.7
	for x in xs:
		_box(Vector3(x, 4.2, pz), Vector3(0.26, 8.4, 0.26), Color(0.4, 0.3, 0.2))
		_box(Vector3(x, 7.6, pz), Vector3(0.14, 0.14, 2.4), Color(0.35, 0.26, 0.18), false)
		_box(Vector3(x, 7.0, pz), Vector3(0.14, 0.14, 1.8), Color(0.35, 0.26, 0.18), false)
	for i in range(xs.size() - 1):
		for dz in [-1.1, 0.0, 1.1]:
			_wire_sag(Vector3(xs[i], 7.7, pz + dz), Vector3(xs[i + 1], 7.7, pz + dz), 0.9, rm, wm)
		for dz2 in [-0.8, 0.8]:
			_wire_sag(Vector3(xs[i], 7.1, pz + dz2), Vector3(xs[i + 1], 7.1, pz + dz2), 0.7, rm, wm)

func _wire_sag(a: Vector3, b: Vector3, sag: float, rm: BoxMesh, mat: Material) -> void:
	var n := 8
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		_wire(prev, p, rm, mat)
		prev = p

# ---------------- текстуры, рынок, порт, заборы, звуки города ----------------
var tex_cache: Dictionary = {}
var house_doors: Array = []
var water_mat: StandardMaterial3D
var ship: Node3D
var gulls: Array = []
var world_t := 0.0
var amb_pl: Array = []
var amb_spot: AudioStreamPlayer
var amb_car_t := 8.0
var amb_horn_t := 25.0

func _tn(noise: FastNoiseLite, x: float, y: float, n: float) -> float:
	var a := noise.get_noise_2d(x, y)
	var b := noise.get_noise_2d(x - n, y)
	var c := noise.get_noise_2d(x, y - n)
	var e := noise.get_noise_2d(x - n, y - n)
	return ((a * (n - x) * (n - y) + b * x * (n - y) + c * (n - x) * y + e * x * y) / (n * n)) * 0.5 + 0.5

func _tex(kind: String) -> ImageTexture:
	if tex_cache.has(kind):
		return tex_cache[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var nz := FastNoiseLite.new()
	nz.seed = int(rng.randi() % 1000)
	nz.frequency = 0.05
	var nz2 := FastNoiseLite.new()
	nz2.seed = 7
	nz2.frequency = 0.22
	for y in range(n):
		for x in range(n):
			var fx := float(x)
			var fy := float(y)
			var c := Color.WHITE
			var n1 := _tn(nz, fx, fy, float(n))
			var n2 := _tn(nz2, fx, fy, float(n))
			match kind:
				"grass":
					var v := 0.82 + 0.3 * n1 + 0.12 * n2
					c = Color(0.28, 0.56, 0.24) * v
					var r := rng.randf()
					if r < 0.07:
						c *= 0.8
					elif r > 0.95:
						c *= 1.18
					c.a = 1.0
				"asphalt":
					var v2 := 0.85 + 0.25 * n1 + 0.15 * n2
					c = Color(0.2, 0.2, 0.23) * v2
					if rng.randf() > 0.9:
						c += Color(0.1, 0.1, 0.1)
					c.a = 1.0
				"pave":
					var tx := int(x / 32)
					var ty := int(y / 32)
					var tb := 0.94 + 0.06 * float((tx * 3 + ty * 5) % 3) * 0.5
					c = Color(0.74, 0.74, 0.76) * tb * (0.94 + 0.1 * n2)
					if x % 32 < 1 or y % 32 < 1:
						c = Color(0.48, 0.48, 0.5)
					c.a = 1.0
				"cobble":
					var tx2 := int(x / 16)
					var ty2 := int((y + (tx2 % 2) * 8) / 16)
					var tb2 := 0.88 + 0.12 * fposmod(float(tx2 * 7 + ty2 * 13) * 0.37, 1.0)
					c = Color(0.78, 0.72, 0.6) * tb2 * (0.92 + 0.12 * n2)
					if x % 16 < 1 or (y + (tx2 % 2) * 8) % 16 < 1:
						c = Color(0.5, 0.45, 0.36)
					c.a = 1.0
				"concrete":
					c = Color(0.62, 0.63, 0.65) * (0.9 + 0.2 * n1 + 0.06 * n2)
					if x % 32 < 1 or y % 32 < 1:
						c = Color(0.4, 0.41, 0.43)
					c.a = 1.0
				"wood":
					var pl := int(y / 16)
					var gr := _tn(nz2, fx * 0.2, fy * 3.0, float(n))
					c = Color(0.6, 0.42, 0.26) * (0.8 + 0.3 * gr + 0.03 * float(pl % 3))
					if y % 16 < 1:
						c = Color(0.3, 0.2, 0.12)
					c.a = 1.0
				"corr":
					var rib := 0.8 + 0.2 * sin(fx * TAU / 8.0)
					c = Color(0.82, 0.82, 0.84) * rib * (0.95 + 0.08 * n2)
					c.a = 1.0
				"water":
					var wv := 0.7 + 0.5 * n1 + 0.2 * n2
					c = Color(0.12, 0.42, 0.62) * wv
					c.a = 1.0
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	tex_cache[kind] = t
	return t

func _awning_tex(col: Color) -> ImageTexture:
	var key := "aw" + col.to_html()
	if tex_cache.has(key):
		return tex_cache[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in range(32):
		for x in range(32):
			img.set_pixel(x, y, col if (x / 8) % 2 == 0 else Color(0.96, 0.95, 0.9))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	tex_cache[key] = t
	return t

func _skin_tex(body: Node3D, tex: Texture2D, tile: float, tint := Color.WHITE) -> void:
	var mi := body.get_child(0) as MeshInstance3D
	var m := mi.material_override as StandardMaterial3D
	m.albedo_color = tint
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile

func _skin(body: Node3D, kind: String, tile: float, tint := Color.WHITE) -> void:
	_skin_tex(body, _tex(kind), tile, tint)

func _fruit(p: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.3
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _mat(c, 0.6)
	mi.position = p
	mi.visibility_range_end = 80.0
	add_child(mi)

func _stall(x: float, z: float, face: float, col: Color, nm: String, hue: float) -> void:
	_skin(_box(Vector3(x, 0.5, z), Vector3(3.2, 1.0, 1.2), Color.WHITE), "wood", 1.5)
	for sx in [-1.6, 1.6]:
		_skin(_box(Vector3(x + sx, 1.4, z + face * 1.8), Vector3(0.12, 2.8, 0.12), Color.WHITE, false), "wood", 1.0)
		_skin(_box(Vector3(x + sx, 1.6, z - face * 0.5), Vector3(0.12, 3.2, 0.12), Color.WHITE, false), "wood", 1.0)
	var aw := _box(Vector3(x, 3.1, z + face * 0.65), Vector3(3.8, 0.12, 2.9), Color.WHITE, false, Vector3(0.12 * face, 0, 0))
	_skin_tex(aw, _awning_tex(col), 2.0)
	for j in range(5):
		_fruit(Vector3(x - 1.2 + float(j) * 0.6, 1.16, z + face * 0.1), Color.from_hsv(fposmod(hue + 0.11 * float(j), 1.0), 0.65, 0.92))
	if nm != "":
		_label(nm, Vector3(x, 3.9, z + face * 1.2), 64, Color(1, 1, 1), 0.011)

func _bunting(a: Vector3, b: Vector3) -> void:
	var rm := BoxMesh.new()
	rm.size = Vector3(0.03, 0.03, 1.0)
	var wm := _mat(Color(0.15, 0.15, 0.15), 0.6)
	_wire_sag(a, b, 0.8, rm, wm)
	var fm := BoxMesh.new()
	fm.size = Vector3(0.28, 0.38, 0.02)
	var cols := [Color(0.9, 0.25, 0.2), Color(0.95, 0.8, 0.2), Color(0.25, 0.6, 0.85), Color(0.35, 0.7, 0.4), Color(0.85, 0.4, 0.75)]
	var cnt := int(a.distance_to(b))
	for i in range(1, cnt):
		var t := float(i) / float(cnt)
		var p := a.lerp(b, t)
		p.y -= 0.8 * 4.0 * t * (1.0 - t) + 0.2
		var mi := MeshInstance3D.new()
		mi.mesh = fm
		mi.material_override = _mat(cols[i % cols.size()], 0.8)
		mi.position = p
		mi.rotation.z = 0.12 * float((i % 3) - 1)
		add_child(mi)

func _market_extra() -> void:
	var awn := [Color(0.85, 0.25, 0.2), Color(0.2, 0.55, 0.8), Color(0.9, 0.7, 0.15), Color(0.3, 0.65, 0.35), Color(0.7, 0.3, 0.6)]
	var r1x := [-64.0, -57.0, -50.0, -43.0, -36.0]
	var r1n := ["ОДЕЖДА", "ФРУКТЫ", "", "ЦВЕТЫ", "ФРУКТЫ"]
	var r1m := ["stall_clothes", "stall_fruit", "", "stall_flowers", "stall_fruit"]
	for k in range(5):
		if str(r1m[k]) == "":
			_stall(float(r1x[k]), 40.0, 1.0, awn[k], str(r1n[k]), 0.12 * float(k))
		else:
			_stall_m(str(r1m[k]), float(r1x[k]), 40.0, 1.0, awn[k], str(r1n[k]), 0.12 * float(k))
	var r2x := [-64.0, -56.0, -48.0, -40.0]
	var r2n := ["РЫБА", "МОЛОКО", "ИГРУШКИ", "ЧАЙ"]
	var r2m := ["stall_fish", "stall_dairy", "stall_toys", "stall_tea"]
	for k in range(4):
		_stall_m(str(r2m[k]), float(r2x[k]), 54.0, -1.0, awn[(k + 2) % 5], str(r2n[k]), 0.3 + 0.1 * float(k))
	# сцена для собраний на восточном краю рынка и заграждение у входа
	_prop("market", "stage", Vector3(-32.6, 0, 47.0), -PI / 2.0, 0.9, 110.0)
	_prop("market", "market_barrier", Vector3(-69.5, 0, 36.5), PI / 2.0, 0.9, 90.0)
	_prop("market", "market_barrier", Vector3(-69.5, 0, 41.0), PI / 2.0, 0.9, 90.0)
	_bunting(Vector3(-69, 5.0, 46), Vector3(-31, 5.0, 46))
	for px in [-69.0, -31.0]:
		_skin(_box(Vector3(px, 2.6, 46), Vector3(0.2, 5.2, 0.2), Color.WHITE, false), "wood", 1.0)
	for bp in [Vector3(-70, 0.4, 36), Vector3(-30.5, 0.4, 38), Vector3(-30.8, 0.4, 47)]:
		var bar := CylinderMesh.new()
		bar.top_radius = 0.4
		bar.bottom_radius = 0.4
		bar.height = 0.8
		bar.radial_segments = 10
		var bi := MeshInstance3D.new()
		bi.mesh = bar
		bi.material_override = _mat(Color(0.2, 0.4, 0.7) if bp.x < -50.0 else Color(0.7, 0.25, 0.2), 0.6)
		bi.position = bp
		add_child(bi)

# ---------- модели из паков: Сити, рынок, деревья ----------
func _prop(pack: String, nm: String, pos: Vector3, ry := 0.0, solid := 1.0, vis := 130.0, sc := 1.0) -> Node3D:
	var n := _pack_node(pack, nm)
	if n == null:
		return null
	n.position = pos
	n.rotation.y = ry
	if sc != 1.0:
		n.scale = Vector3(sc, sc, sc)
	if n is MeshInstance3D:
		(n as MeshInstance3D).visibility_range_end = vis
	add_child(n)
	if solid > 0.0 and n is MeshInstance3D:
		var bb := (n as MeshInstance3D).get_aabb()
		var sz := bb.size * sc
		_col_boxr(pos, ry, bb.get_center() * sc, Vector3(sz.x * solid, sz.y, sz.z * solid), 0.0, 1.0)
	return n

func _tree_model(kind: String, x: float, z: float, sc := 1.0) -> bool:
	var n := _prop("lipovaya", kind, Vector3(x, 0, z), fposmod(x * 1.7 + z * 0.9, TAU), 0.0, 95.0, sc)
	if n == null:
		return false
	var h := 9.0 * sc
	if n is MeshInstance3D:
		h = (n as MeshInstance3D).get_aabb().size.y * sc
	_col_boxr(Vector3(x, 0, z), 0.0, Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.9), 0.0, 1.0)
	tree_tops.append(Vector3(x, h * 0.95, z))
	return true

func _tree_or(kind: String, x: float, z: float, h: float, sc := 1.0) -> void:
	if not _tree_model(kind, x, z, sc):
		_tree(x, z, h)

func _mailbox(x: float, z: float, ry: float) -> void:
	_prop("lipovaya", "mailbox_street", Vector3(x, 0, z), ry, 0.7, 45.0)

func _stall_m(model: String, x: float, z: float, face: float, col: Color, nm: String, hue: float) -> void:
	var n := _prop("market", model, Vector3(x, 0, z), 0.0 if face > 0.0 else PI, 0.9, 85.0)
	if n == null:
		_stall(x, z, face, col, nm, hue)
		return
	if nm != "":
		var hh := 3.0
		if n is MeshInstance3D:
			hh = (n as MeshInstance3D).get_aabb().size.y
		_label(nm, Vector3(x, hh + 0.4, z), 44, Color(1, 1, 1), 0.008, 18.0)

func _lamp_post(x: float, z: float) -> void:
	var pm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.1
	cm.height = 4.4
	cm.radial_segments = 8
	pm.mesh = cm
	pm.material_override = _mat(Color(0.16, 0.18, 0.2), 0.6)
	pm.position = Vector3(x, 2.2, z)
	pm.visibility_range_end = 90.0
	add_child(pm)
	var hm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 10
	sm.rings = 6
	hm.mesh = sm
	var em := _mat(Color(1.0, 0.9, 0.6), 0.5)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.88, 0.55)
	em.emission_energy_multiplier = 1.2
	hm.material_override = em
	hm.position = Vector3(x, 4.6, z)
	hm.visibility_range_end = 90.0
	add_child(hm)
	_col_boxr(Vector3(x, 2.2, z), 0.0, Vector3.ZERO, Vector3(0.3, 4.4, 0.3), 0.0, 1.0)

func _build_city() -> void:
	# дорога от Липовой и площадь Сити
	_skin(_box(Vector3(-78, 0.025, -19), Vector3(6, 0.04, 62), Color.WHITE), "asphalt", 6.0)
	_skin(_box(Vector3(-78, 0.03, -88), Vector3(92, 0.06, 76), Color.WHITE), "cobble", 4.0)
	# арка у въезда
	_box(Vector3(-82.5, 2.0, -50.5), Vector3(0.3, 4.0, 0.3), Color(0.3, 0.3, 0.34), false)
	_box(Vector3(-73.5, 2.0, -50.5), Vector3(0.3, 4.0, 0.3), Color(0.3, 0.3, 0.34), false)
	_box(Vector3(-78, 4.0, -50.5), Vector3(9.3, 0.3, 0.3), Color(0.3, 0.3, 0.34), false)
	_label("СИТИ", Vector3(-78, 5.2, -50.5), 160, Color(0.6, 0.85, 1.0))
	# север: штаб Крохина, часовая башня, библиотека
	_prop("city", "kroh_hq", Vector3(-102, 0, -116), 0.0)
	_prop("city", "clock_tower", Vector3(-78, 0, -118), 0.0, 1.0, 420.0)
	_prop("city", "library", Vector3(-54, 0, -116), 0.0)
	_label("ШТАБ КРОХИНА", Vector3(-102, 17.5, -113), 100, Color(1, 0.85, 0.2), 0.011)
	_label("БИБЛИОТЕКА", Vector3(-54, 16.5, -113), 100, Color(1, 0.85, 0.2), 0.011)
	# запад и восток
	_prop("city", "department_store", Vector3(-116.5, 0, -88), PI / 2.0)
	_prop("city", "shop_ulitsa", Vector3(-39.0, 0, -92), -PI / 2.0)
	_label("УНИВЕРМАГ", Vector3(-110.0, 11.0, -88), 100, Color(1, 0.85, 0.2), 0.011)
	_label("МАГАЗИН «УЛИЦА»", Vector3(-44.0, 14.8, -92), 100, Color(1, 0.85, 0.2), 0.011)
	# юг площади, лицом к фонтану
	_prop("city", "panel5", Vector3(-104, 0, -44.5), PI)
	_prop("city", "brick2", Vector3(-54, 0, -46.0), PI)
	# фонтан и скамейки вокруг
	_prop("city", "fountain", Vector3(-78, 0, -88), 0.0, 0.85)
	_prop("city", "bench_old", Vector3(-71.2, 0, -88), -PI / 2.0, 0.9, 60.0)
	_prop("city", "bench_old", Vector3(-84.8, 0, -88), PI / 2.0, 0.9, 90.0)
	_prop("city", "bench_old", Vector3(-78, 0, -94.8), 0.0, 0.9, 90.0)
	_prop("city", "bench_old", Vector3(-78, 0, -81.2), PI, 0.9, 90.0)
	for up in [Vector3(-108, 0, -104), Vector3(-62, 0, -72), Vector3(-96, 0, -72)]:
		_prop("city", "umbrella_table", up, fposmod(up.x, 3.0), 0.5, 90.0)
	# лавки героя (пока декорации до акта 3)
	_prop("heroshops", "bakery", Vector3(-35.6, 0, -66), -PI / 2.0)
	_prop("heroshops", "delivery_point", Vector3(-35.6, 0, -114), -PI / 2.0)
	_prop("heroshops", "skate_workshop", Vector3(-118.5, 0, -64), PI / 2.0)
	_label("ПИРОЖКОВАЯ", Vector3(-35.6, 5.3, -66), 90, Color(1, 0.85, 0.2), 0.01, 60.0)
	_label("ПУНКТ ДОСТАВКИ", Vector3(-35.6, 4.9, -114), 90, Color(1, 0.85, 0.2), 0.01, 60.0)
	_label("МАСТЕРСКАЯ СКЕЙТОВ", Vector3(-118.5, 5.6, -64), 90, Color(1, 0.85, 0.2), 0.01, 60.0)
	# деревья и фонари
	var ck := ["tree_linden", "tree_maple", "tree_maple", "tree_linden", "tree_linden", "tree_maple"]
	var cp := [Vector2(-92, -76), Vector2(-64, -76), Vector2(-92, -101), Vector2(-64, -101), Vector2(-92, -56), Vector2(-64, -56)]
	for k in range(6):
		_tree_or(str(ck[k]), (cp[k] as Vector2).x, (cp[k] as Vector2).y, 7.0, 0.85)
	for lp in [Vector2(-110, -70), Vector2(-46, -70), Vector2(-110, -106), Vector2(-46, -106), Vector2(-86, -58), Vector2(-70, -58), Vector2(-78, -110)]:
		_lamp_post((lp as Vector2).x, (lp as Vector2).y)
	# скамейка и ящик у въезда
	_prop("lipovaya", "bench_modern", Vector3(-85, 0, -40), PI / 2.0, 0.9, 80.0)

# ---------- Акт 3: долг, воспоминания, миссии 13-18 ----------
const DEBT_TOTAL := 300000
const INSTALL := [5000, 15000, 40000, 100000, 140000]
const SHOP_COST := 3000
const SHOP_SPOTS := {"food": Vector3(-35.6, 0, -66), "delivery": Vector3(-35.6, 0, -114), "skate": Vector3(-118.5, 0, -64)}
const SHOP_FRONT := {"food": Vector3(-41.5, 0, -66), "delivery": Vector3(-41.5, 0, -114), "skate": Vector3(-112.5, 0, -64)}
const SHOP_NAMES := {"food": "Пирожковая", "delivery": "Пункт доставки", "skate": "Мастерская скейтов"}
const PORT_CRATE := Vector3(6.0, 0, 74.0)
const MEMOS := [
	["Половинка фото", "Малыш и чьи-то руки. На обороте: «Берегите…»"],
	["Детский рисунок", "Дом и четыре фигуры: «папа, мама, Саша, Саша»."],
	["Зарубки роста", "На косяке две колонки, обе подписаны «Саша». Высоты почти совпадают."],
	["Модель корабля", "Название рейса выцвело. Папа собирал её сам."],
	["Ключ от шкатулки", "Маленький ключ. Что он открывает, пока неясно."]]

func _fmt(n: int) -> String:
	var t := str(absi(n))
	var o := ""
	for i in range(t.length()):
		if i > 0 and (t.length() - i) % 3 == 0:
			o += " "
		o += t[i]
	return o

func _debt_left() -> int:
	var sm := debt_sum
	if sm == 0:
		for i in range(mini(debt_paid, INSTALL.size())):
			sm += int(INSTALL[i])
	return maxi(0, DEBT_TOTAL - sm)

func _memo_unlock(n: int) -> void:
	if n in memos:
		return
	memos.append(n)
	_toast("Воспоминание: " + str((MEMOS[n - 1] as Array)[0]))
	_sfx("good")
	_save()

func _draw_mem_panel(s: Vector2) -> void:
	hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
	var pr := _pr()
	hud.draw_rect(pr, Color(0.2, 0.22, 0.32), true)
	hud.draw_rect(pr, Color(1, 0.85, 0.3), false, 4.0)
	_text_c("Воспоминания", Vector2(pr.get_center().x, pr.position.y + 40), 38)
	hud.draw_rect(_pr_close(), Color(0.7, 0.2, 0.2), true)
	_text_c("Закрыть", _pr_close().get_center(), 20)
	for i in range(MEMOS.size()):
		var r := Rect2(pr.position.x + 20, pr.position.y + 80 + i * 80, 760, 72)
		hud.draw_rect(r, Color(0.28, 0.3, 0.45), true)
		var m: Array = MEMOS[i]
		if (i + 1) in memos:
			_text(str(m[0]), Vector2(r.position.x + 14, r.position.y + 28), 24, Color(1, 0.9, 0.4))
			hud.draw_multiline_string(font, Vector2(r.position.x + 14, r.position.y + 54), str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, 730.0, 20, 2, Color.WHITE)
		else:
			_text("???", Vector2(r.position.x + 14, r.position.y + 42), 26, Color(1, 1, 1, 0.5))

func _my_shop_pos() -> Vector3:
	return SHOP_SPOTS.get(shop_id, SHOP_SPOTS["food"])

func _nearest_shop(pp: Vector3, maxd := 8.0) -> String:
	var best := ""
	var bd := maxd
	for k in SHOP_SPOTS.keys():
		var dd := _flat_dist(pp, SHOP_SPOTS[k])
		if dd < bd:
			bd = dd
			best = str(k)
	return best

func _spawn_rival() -> void:
	if rival != null:
		rival.queue_free()
		rival = null
	npcs.erase("rival")
	if shop_id == "" or rival_shop == "":
		return
	var f := "sasha_girl" if char_id == "boy" else "sasha_boy"
	var pos: Vector3 = SHOP_FRONT[rival_shop]
	var ry := PI / 2.0 if rival_shop == "skate" else -PI / 2.0
	rival = _spawn_npc(f, "Саша", pos, ry, true)
	var an := rival.find_child("AnimationPlayer", true, false) as AnimationPlayer
	npcs["rival"] = {"node": rival, "anim": an, "ry": ry}

func _m_labels() -> void:
	if shop2_lb == null and shop2 != "" and story >= 27:
		shop2_lb = _label("ВТОРАЯ ЛАВКА", (SHOP_SPOTS[shop2] as Vector3) + Vector3(0, 7.2, 0), 80, Color(0.5, 1, 0.6), 0.01, 70.0)
	if my_shop_lb == null and shop_id != "":
		my_shop_lb = _label("МОЯ ЛАВКА", _my_shop_pos() + Vector3(0, 7.2, 0), 80, Color(0.5, 1, 0.6), 0.01, 70.0)
	if rival_lb == null and rival_shop != "":
		rival_lb = _label("ЛАВКА САШИ", (SHOP_SPOTS[rival_shop] as Vector3) + Vector3(0, 7.2, 0), 80, Color(1, 0.7, 0.4), 0.01, 70.0)

func _m_enter(i: int) -> void:
	if m_prop != null and i != 20:
		m_prop.queue_free()
		m_prop = null
	if roof_extra != null and i != 22:
		roof_extra.queue_free()
		roof_extra = null
	if i == 29:
		race_pts = [Vector3(33, 0.5, 2), Vector3(80, 0.5, 6), Vector3(0, 0.5, 6)]
		race_lim = 120.0
		race_t = race_lim
	elif i == 35:
		race_pts = [Vector3(-50, 0.5, 31), Vector3(0, 0.5, 6), Vector3(-5, 0.5, 66), Vector3(-78, 0.5, -54)]
		race_lim = 150.0
		race_t = race_lim
	else:
		race_pts = []
	if i == 26 and shop2 == "":
		for k in SHOP_SPOTS.keys():
			if str(k) != shop_id and str(k) != rival_shop:
				shop2 = str(k)
	if i == 20 and m_prop == null:
		m_prop = _prop("market", "pallets_tarp", PORT_CRATE, 0.4, 0.0, 120.0)
		if m_prop == null:
			m_prop = Node3D.new()
			m_prop.position = PORT_CRATE
			var bm := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = Vector3(1.4, 1.2, 1.4)
			bm.mesh = bx
			bm.material_override = _mat(Color(0.6, 0.45, 0.25))
			bm.position = Vector3(0, 0.6, 0)
			m_prop.add_child(bm)
			add_child(m_prop)
		var lb := Label3D.new()
		lb.text = "ЯЩИК"
		lb.font_size = 56
		lb.pixel_size = 0.012
		lb.position = Vector3(0, 2.6, 0)
		lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lb.modulate = Color(1, 0.85, 0.3)
		lb.outline_modulate = Color(0.1, 0.1, 0.1)
		m_prop.add_child(lb)
	if shop_id != "" and i >= 19:
		if rival == null:
			_spawn_rival()
		_m_labels()

func _m_obj() -> String:
	var t: String = OBJ[mini(story, OBJ.size() - 1)]
	match story:
		18:
			return t % [SHOP_COST]
		20:
			return "Закупка: забери ящик в порту (кнопка «→ Порт»)" if sp == 0 else "Отнеси ящик в свою лавку в Сити"
		22:
			if sp == 0:
				return "Подойди к своей лавке: к ней идёт бригада Хмурого"
			return "Отбейся от бригады Хмурого! (%d/2)" % [clampi(sp - 1, 0, 2)]
		24:
			return t % [int(INSTALL[0])]
		25:
			return t % [_fmt(_debt_left())]
		27:
			return t % [_bits(sp)]
		29:
			return t % [int(maxf(race_t, 0.0)), sp]
		34:
			return t % [clampi(sp - 1, 0, 3)]
		35:
			return t % [int(maxf(race_t, 0.0)), sp]
		36:
			return t % [_fmt(_debt_left())]
	return t

func _m_target() -> Variant:
	match story:
		17, 23, 24:
			return _npc_pos("krohin")
		18:
			var pp := player.global_position if player != null else Vector3.ZERO
			var best := "food"
			var bd := 1e9
			for k in SHOP_SPOTS.keys():
				var dd := _flat_dist(pp, SHOP_SPOTS[k])
				if dd < bd:
					bd = dd
					best = str(k)
			return SHOP_SPOTS[best]
		19:
			if rival != null:
				return rival.position
		20:
			return PORT_CRATE if sp == 0 else _my_shop_pos()
		21:
			return _my_shop_pos()
		22:
			if sp == 0:
				return _my_shop_pos()
			if spar != null:
				return spar.position
		25, 31, 36:
			return _npc_pos("krohin")
		26:
			return SHOP_SPOTS.get(shop2, SHOP_SPOTS["food"])
		27:
			if sp & 1 == 0:
				return _npc_pos("kesha")
			return _npc_pos("gosha")
		28:
			return PARK_PT
		29, 35:
			if sp < race_pts.size():
				return race_pts[sp]
		30:
			return _npc_pos("lyuda")
		32:
			return WH_PT
		33, 37:
			return PIER_PT
		34:
			if sp == 0:
				return MARKET_PT
			if spar != null:
				return spar.position
	return null

func _m_talk(id: String) -> bool:
	if story == 17 and id == "krohin":
		_start_dlg("krohin1", func():
			_memo_unlock(1)
			_set_step(18))
		return true
	if story == 19 and id == "rival":
		_start_dlg("rival1", func(): _set_step(20))
		return true
	if story == 23 and id == "krohin":
		_start_dlg("revizor1", func(): _set_step(24))
		return true
	if story == 25 and id == "krohin":
		_start_dlg("act4_start", func(): _set_step(26))
		return true
	if story == 27:
		if id == "kesha" and sp & 1 == 0:
			sp |= 1
			_start_dlg("team_kesha", func(): _team_check())
			return true
		if id == "gosha" and sp & 2 == 0:
			sp |= 2
			_start_dlg("team_gosha", func(): _team_check())
			return true
	if story == 30 and id == "lyuda":
		_start_dlg("reveal1", func():
			_memo_unlock(4)
			_reward(1000, "Семья нашлась!")
			_set_step(31))
		return true
	if story > 25 and id == "krohin" and story != 31 and story != 36:
		_start_dlg("krohin_wait")
		return true
	return false

func _m_act_update(pp: Vector3) -> bool:
	if story == 18:
		var k := _nearest_shop(pp)
		if k != "":
			act_id = "shop:" + k
			act_label = "Открыть здесь"
			return true
	elif story == 21 and _flat_dist(pp, _my_shop_pos()) < 8.0:
		act_id = "open"
		act_label = "Включить"
		return true
	elif story == 26 and _flat_dist(pp, SHOP_SPOTS.get(shop2, SHOP_SPOTS["food"])) < 8.0:
		act_id = "shop2"
		act_label = "Купить"
		return true
	elif story == 31 and _flat_dist(pp, _npc_pos("krohin")) < 5.0:
		act_id = "pay2"
		act_label = "Взнос"
		return true
	elif story == 36 and _flat_dist(pp, _npc_pos("krohin")) < 5.0:
		act_id = "payall"
		act_label = "Платить"
		return true
	elif story == 24 and _flat_dist(pp, _npc_pos("krohin")) < 5.0:
		act_id = "pay1"
		act_label = "Взнос"
		return true
	return false

func _m_act_press() -> void:
	if act_id.begins_with("shop:"):
		if coins < SHOP_COST:
			_toast("Не хватает: нужно %d ₽" % SHOP_COST)
			return
		coins -= SHOP_COST
		shop_id = act_id.substr(5)
		rival_shop = "delivery" if shop_id != "delivery" else "food"
		_sfx("good")
		_set_step(19)
		_start_dlg("shop_ok")
	elif act_id == "open":
		_start_dlg("open1", func():
			_reward(800, "Первая выручка!")
			_memo_unlock(2)
			_set_step(22))
	elif act_id == "pay1":
		var c := int(INSTALL[0])
		if coins < c:
			_toast("Не хватает: нужно %d ₽" % c)
			return
		coins -= c
		debt_paid = 1
		debt_sum += c
		_sfx("good")
		_start_dlg("pay1", func():
			_memo_unlock(3)
			_set_step(25))
	elif act_id == "shop2":
		if coins < 8000:
			_toast("Не хватает: нужно 8000 ₽")
			return
		coins -= 8000
		_sfx("good")
		_m_labels()
		_start_dlg("shop2_ok", func(): _set_step(27))
	elif act_id == "pay2":
		var c2 := int(INSTALL[1])
		if coins < c2:
			_toast("Не хватает: нужно %d ₽" % c2)
			return
		coins -= c2
		debt_paid = 2
		debt_sum += c2
		_sfx("good")
		_start_dlg("pay2", func(): _set_step(32))
	elif act_id == "payall":
		var left := _debt_left()
		var pay := mini(coins, left)
		if pay <= 0:
			_toast("Нет денег. Копи и приходи ещё")
			return
		coins -= pay
		debt_sum += pay
		debt_paid = 5 if _debt_left() == 0 else 3
		_sfx("good")
		_toast("Внесено %s ₽. Остаток %s ₽" % [_fmt(pay), _fmt(_debt_left())])
		_save()
		if _debt_left() == 0:
			_start_dlg("final1", func(): _set_step(37))

func _m_process(d: float) -> void:
	if dlg.size() > 0:
		return
	var pp := player.global_position
	if story == 20:
		if sp == 0 and _flat_dist(pp, PORT_CRATE) < 3.2:
			sp = 1
			if m_prop != null:
				m_prop.queue_free()
				m_prop = null
			_start_dlg("port1")
		elif sp == 1 and _flat_dist(pp, _my_shop_pos()) < 8.0:
			_reward(500, "Товар доставлен!")
			_set_step(21)
			_start_dlg("port2")
	elif story == 22 and sp == 0 and _flat_dist(pp, _my_shop_pos()) < 10.0:
		sp = 1
		_spawn_roof_thug()
		_start_dlg("roof1")
	elif story == 28 and _flat_dist(pp, PARK_PT) < 8.0:
		_start_dlg("show1", func():
			_reward(1500, "Отличное шоу!")
			_set_step(29))
	elif story == 29 or story == 35:
		_race(d, pp)
	elif story == 32 and _flat_dist(pp, WH_PT) < 4.0:
		_start_dlg("wh1", func():
			_memo_unlock(5)
			_reward(1000, "Отцовский склад найден!")
			_set_step(33))
	elif story == 33 and _flat_dist(pp, PIER_PT) < 5.0:
		_start_dlg("pier1", func(): _set_step(34))
	elif story == 34 and sp == 0 and _flat_dist(pp, MARKET_PT) < 25.0:
		sp = 1
		_spawn_roof_thug()
		_start_dlg("market1")
	elif story == 37 and _flat_dist(pp, PIER_PT) < 5.0:
		_start_dlg("final2", func():
			_reward(5000, "Конец истории!")
			_set_step(38))

func _switch_hero() -> void:
	if dlg.size() > 0 or _roof_fight() or not race_pts.is_empty() or aiming:
		_toast("Сейчас нельзя меняться")
		return
	_collect_income()
	var now := int(Time.get_unix_time_from_system())
	if hero_t > 0 and story >= 22:
		var a := int(minf(float(now - hero_t) / 3600.0, MAX_OFFLINE_H) * 300.0)
		if a > 0:
			coins += a
			_toast("Лавка второго Саши: +%d ₽" % a)
	hero_t = now
	var t := shop_id
	shop_id = rival_shop
	rival_shop = t
	if my_shop_lb != null:
		my_shop_lb.queue_free()
		my_shop_lb = null
	if rival_lb != null:
		rival_lb.queue_free()
		rival_lb = null
	fade_until = Time.get_ticks_msec() + 700
	_spawn_model("girl" if char_id == "boy" else "boy")
	var fr: Vector3 = SHOP_FRONT[shop_id]
	_teleport(Vector3(fr.x + 2.0, 0.5, fr.z))
	_sfx("good")
	_toast("Ты играешь за второго Сашу. Твоя лавка: " + str(SHOP_NAMES.get(shop_id, "")))

const PARK_PT := Vector3(80, 0, 6)
const WH_PT := Vector3(52, 0, 88)
const PIER_PT := Vector3(2, 0, 96)
const MARKET_PT := Vector3(-50, 0, 31)

func _bits(v: int) -> int:
	return (v & 1) + ((v >> 1) & 1)

func _team_check() -> void:
	if sp & 3 == 3:
		_reward(1000, "Команда собрана!")
		_set_step(28)

func _race(d: float, pp: Vector3) -> void:
	if race_pts.is_empty() or sp >= race_pts.size():
		return
	race_t -= d
	if _flat_dist(pp, race_pts[sp]) < 5.0:
		sp += 1
		_sfx("good")
		if sp >= race_pts.size():
			race_pts = []
			if story == 29:
				_start_dlg("tourney1", func():
					_reward(2000, "Победа в турнире!")
					_set_step(30))
			else:
				_start_dlg("last1", func():
					_set_step(36))
		return
	if race_t <= 0.0:
		race_t = race_lim
		sp = 0
		_toast("Время вышло! Попробуй ещё раз")

func _roof_max() -> int:
	return 3 if story == 34 else 2

func _roof_fight() -> bool:
	return (story == 22 or story == 34) and sp >= 1 and sp <= _roof_max()

func _spawn_roof_thug() -> void:
	if story == 34:
		spar_home = player.global_position + Vector3(5, 0, 0)
		spar_home.y = 0.04
	else:
		var front: Vector3 = SHOP_FRONT.get(shop_id, SHOP_FRONT["food"])
		var dirc := (Vector3(-78, 0, -88) - front)
		dirc.y = 0.0
		dirc = dirc.normalized()
		spar_home = front + dirc * 6.0
		spar_home.y = 0.04
	if spar != null:
		spar.queue_free()
	spar = _spawn_npc("npc_thug", "Подручный", spar_home, PI, false)
	spar_hp = 50.0
	php = 100.0
	spar_cd = 2.0
	spar_wind = 0.0
	spar_stun = 0.0
	if story == 22 and roof_extra == null:
		roof_extra = _spawn_npc("npc_biker", "Хмурый", spar_home + Vector3(3, 0, 2), PI, false)

func _roof_down() -> void:
	if sp < _roof_max():
		sp += 1
		_toast("Один готов! Следующий рядом!")
		_spawn_roof_thug()
		return
	sp = 9
	if story == 22:
		_start_dlg("roof_win", func():
			_reward(700, "Крыша отбита!")
			_set_step(23))
	else:
		_start_dlg("market_win", func():
			_reward(1500, "Рынок спасён!")
			_set_step(35))

# ---------- порт, гаражи, скейт-парк на моделях ----------
func _has_pack(nm: String) -> bool:
	return ResourceLoader.exists("res://pack_%s.glb" % nm)

func _prop_tri(pack: String, nm: String, pos: Vector3, ry := 0.0, vis := 130.0) -> Node3D:
	var n := _prop(pack, nm, pos, ry, 0.0, vis)
	if n == null or not (n is MeshInstance3D):
		return n
	var mi := n as MeshInstance3D
	if mi.mesh == null:
		return n
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	sb.add_child(cs)
	sb.position = pos
	sb.rotation.y = ry
	add_child(sb)
	return n

func _port_models() -> void:
	_prop("port", "warehouse", Vector3(-27, 0, 72), PI / 2.0, 0.95, 150.0)
	_prop("port", "warehouse", Vector3(-27, 0, 92), PI / 2.0, 0.95, 150.0)
	_label("СКЛАД №1", Vector3(-17.0, 5.2, 72), 80, Color(1, 1, 1), 0.01)
	_label("СКЛАД №2", Vector3(-17.0, 5.2, 92), 80, Color(1, 1, 1), 0.01)
	_prop("port", "boat_workshop", Vector3(62, 0, 88), -PI / 2.0, 0.95, 150.0)
	_label("МАСТЕРСКАЯ КАТЕРОВ", Vector3(53.5, 6.2, 88), 70, Color(1, 0.9, 0.5), 0.01)
	_prop("port", "crane", Vector3(38, 0, 95), 0.0, 0.45, 170.0)
	_prop("port", "lighthouse", Vector3(66, 0, 100), 0.0, 0.9, 200.0)
	_prop("port", "barrels_blue", Vector3(53, 0, 99), 0.4, 0.9, 90.0)
	_prop("port", "forklift", Vector3(20, 0, 84), 0.5, 0.9, 90.0)
	_prop("port", "boat_slip", Vector3(-8, 0, 98), PI, 0.9, 110.0)
	_prop("port", "barrier", Vector3(-11.5, 0, 63), 0.0, 0.9, 80.0)
	_prop("port", "barrier", Vector3(1.5, 0, 63), 0.0, 0.9, 80.0)
	_prop("port", "floodlight", Vector3(50, 0, 80), 0.0, 0.9, 110.0)
	_prop("port", "floodlight", Vector3(-14, 0, 86), 0.0, 0.9, 110.0)
	for cp in [Vector3(-3, 0, 78), Vector3(1.5, 0, 90)]:
		_prop("port", "container", cp, 0.0, 0.95, 110.0)
	var sh := Node3D.new()
	sh.position = Vector3(8, 0, 126)
	add_child(sh)
	ship = sh
	var sm := _pack_node("port", "cargo_ship")
	if sm != null:
		sm.rotation.y = PI / 2.0
		sm.position = Vector3(0, -0.8, 0)
		sh.add_child(sm)

# ============ ПРОЦЕДУРНЫЙ МИР: сборщик мешей ============
class MB:
	var d: Dictionary = {}
	var xf: Transform3D = Transform3D.IDENTITY

	func _s(key: String) -> Dictionary:
		if not d.has(key):
			d[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		return d[key]

	func _add(key: String, p: Array, n: Vector3, uv: Array, col: Color) -> void:
		var s := _s(key)
		var b: int = s["v"].size()
		for k in range(4):
			s["v"].append(p[k])
			s["n"].append(n)
			s["u"].append(uv[k])
			s["c"].append(col)
		s["i"].append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))

	func box(key: String, c: Vector3, s: Vector3, rot := Vector3.ZERO, tile := 3.0, col := Color.WHITE) -> void:
		boxb(key, c, s, Basis.from_euler(rot), tile, col)

	func boxb(key: String, c: Vector3, s: Vector3, bs: Basis, tile: float, col: Color) -> void:
		var h := s * 0.5
		var faces := [
			[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
			[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
			[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
			[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
			[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
			[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
		for f in faces:
			var n: Vector3 = f[0]
			var r: Vector3 = f[1]
			var u: Vector3 = f[2]
			var hn := absf(n.dot(h))
			var hr := absf(r.dot(h))
			var hu := absf(u.dot(h))
			var pts: Array = []
			var uvs: Array = []
			var wn := (xf.basis * bs * n).normalized()
			for k in range(4):
				var sr := -1.0 if (k == 0 or k == 3) else 1.0
				var su := -1.0 if k < 2 else 1.0
				var wp := xf * (c + bs * (n * hn + r * (sr * hr) + u * (su * hu)))
				pts.append(wp)
				if absf(wn.x) > 0.6:
					uvs.append(Vector2(wp.z, -wp.y) / tile)
				elif absf(wn.z) > 0.6:
					uvs.append(Vector2(wp.x, -wp.y) / tile)
				else:
					uvs.append(Vector2(wp.x, wp.z) / tile)
			_add(key, pts, wn, uvs, col)

	# вертикальная панель, лицом к локальному +z (поворот ry)
	func panel(key: String, c: Vector3, w: float, h: float, ry := 0.0, col := Color.WHITE, rx := 0.0) -> void:
		var bs := Basis.from_euler(Vector3(rx, ry, 0.0))
		var loc := [Vector3(-w / 2, -h / 2, 0), Vector3(w / 2, -h / 2, 0), Vector3(w / 2, h / 2, 0), Vector3(-w / 2, h / 2, 0)]
		var pts: Array = []
		for p in loc:
			pts.append(xf * (c + bs * (p as Vector3)))
		_add(key, pts, (xf.basis * bs * Vector3(0, 0, 1)).normalized(), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], col)

	func beam(key: String, a: Vector3, b: Vector3, t: float, col := Color.WHITE, tile := 3.0) -> void:
		var dir := b - a
		var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT
		var bs := Basis.looking_at(dir, up)
		boxb(key, (a + b) * 0.5, Vector3(t, t, dir.length()), bs, tile, col)

	func cyl(key: String, c: Vector3, r: float, h: float, seg := 10, tile := 3.0, col := Color.WHITE, r2 := -1.0, cap := true) -> void:
		var rt := r if r2 < 0.0 else r2
		var circ := TAU * r
		for i in range(seg):
			var a0 := TAU * float(i) / float(seg)
			var a1 := TAU * float(i + 1) / float(seg)
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var pts := [xf * (c + d1 * r + Vector3(0, -h / 2, 0)), xf * (c + d0 * r + Vector3(0, -h / 2, 0)), xf * (c + d0 * rt + Vector3(0, h / 2, 0)), xf * (c + d1 * rt + Vector3(0, h / 2, 0))]
			var u0 := float(i) / float(seg) * circ / tile
			var u1 := float(i + 1) / float(seg) * circ / tile
			var vv := h / tile
			var nrm := (xf.basis * ((d0 + d1) * 0.5)).normalized()
			_add(key, pts, nrm, [Vector2(u1, vv), Vector2(u0, vv), Vector2(u0, 0), Vector2(u1, 0)], col)
		if cap:
			disc(key, c + Vector3(0, h / 2, 0), rt, rt, col, seg)

	# плоский эллипс, смотрит вверх
	func disc(key: String, c: Vector3, rx: float, rz: float, col := Color.WHITE, seg := 14, tile := 3.0) -> void:
		var s := _s(key)
		var b: int = s["v"].size()
		var nn := (xf.basis * Vector3.UP).normalized()
		var wc := xf * c
		s["v"].append(wc)
		s["n"].append(nn)
		s["u"].append(Vector2(wc.x, wc.z) / tile)
		s["c"].append(col)
		for i in range(seg):
			var a := TAU * float(i) / float(seg)
			var wp := xf * (c + Vector3(cos(a) * rx, 0, sin(a) * rz))
			s["v"].append(wp)
			s["n"].append(nn)
			s["u"].append(Vector2(wp.x, wp.z) / tile)
			s["c"].append(col)
		for i in range(seg):
			var i1 := (i + 1) % seg
			s["i"].append_array(PackedInt32Array([b, b + 1 + i, b + 1 + i1]))

	# неровная лужа: радиус плавает по углу
	func blob(key: String, c: Vector3, rx: float, rz: float, rot: float, sd: int, col := Color.WHITE, seg := 28) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
		var a2 := rng.randf_range(0.12, 0.3)
		var a3 := rng.randf_range(0.08, 0.22)
		var a5 := rng.randf_range(0.04, 0.12)
		var s := _s(key)
		var b: int = s["v"].size()
		var nn := (xf.basis * Vector3.UP).normalized()
		var wc := xf * c
		s["v"].append(wc)
		s["n"].append(nn)
		s["u"].append(Vector2(wc.x, wc.z) / 3.0)
		s["c"].append(col)
		var cr := cos(rot)
		var sr := sin(rot)
		for i in range(seg):
			var a := TAU * float(i) / float(seg)
			var k := 1.0 + a2 * sin(2.0 * a + ph[0]) + a3 * sin(3.0 * a + ph[1]) + a5 * sin(5.0 * a + ph[2])
			var lx := cos(a) * rx * k
			var lz := sin(a) * rz * k
			var wp := xf * (c + Vector3(lx * cr - lz * sr, 0, lx * sr + lz * cr))
			s["v"].append(wp)
			s["n"].append(nn)
			s["u"].append(Vector2(wp.x, wp.z) / 3.0)
			s["c"].append(col)
		for i in range(seg):
			var i1 := (i + 1) % seg
			s["i"].append_array(PackedInt32Array([b, b + 1 + i, b + 1 + i1]))

	func commit(parent: Node3D, mf: Callable, vis := 150.0) -> void:
		for key in d.keys():
			var s: Dictionary = d[key]
			if s["v"].size() == 0:
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = s["v"]
			arr[Mesh.ARRAY_NORMAL] = s["n"]
			arr[Mesh.ARRAY_TEX_UV] = s["u"]
			arr[Mesh.ARRAY_COLOR] = s["c"]
			arr[Mesh.ARRAY_INDEX] = s["i"]
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = mf.call(key)
			mi.visibility_range_end = vis
			if key in ["graf1", "graf2", "graf3", "chain", "puddle", "lamp", "win_l", "win_d", "shop_in", "apt", "stripe"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
		d.clear()

# ============ ПРОЦЕДУРНЫЕ ТЕКСТУРЫ (рисуются кодом, кэшируются на диск) ============
const PTV := "pt3"
var pmat_cache: Dictionary = {}

func _seam(sd: int, freq: float, n: int, oct := 3) -> PackedByteArray:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = freq
	nz.fractal_octaves = oct
	var im := nz.get_seamless_image(n, n)
	return im.get_data()

func _hh(a: int, b: int) -> float:
	return fposmod(sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453, 1.0)

func _disc_px(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := maxi(0, int(cx - r))
	var x1 := mini(img.get_width() - 1, int(cx + r))
	var y0 := maxi(0, int(cy - r))
	var y1 := mini(img.get_height() - 1, int(cy + r))
	for yy in range(y0, y1 + 1):
		for xx in range(x0, x1 + 1):
			var dx := float(xx) - cx
			var dy := float(yy) - cy
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(xx, yy, col)

func _ptex(kind: String) -> ImageTexture:
	var ck := "p_" + kind
	if tex_cache.has(ck):
		return tex_cache[ck]
	var path := "user://%s_%s.png" % [PTV, kind]
	var img: Image = null
	if not OS.has_environment("NOCACHE") and FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null:
		img = _ptex_draw(kind)
		if not OS.has_environment("NOCACHE"):
			img.save_png(path)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	tex_cache[ck] = t
	return t

func _ptex_draw(kind: String) -> Image:
	var n := 256
	if kind.begins_with("door") or kind in ["plank", "metal", "win_l", "win_d", "leaf", "shop_in", "apt"]:
		n = 128
	if kind == "chain":
		n = 64
	if kind == "stripe":
		n = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nb := _seam(3, 0.03, n)
	var nf := _seam(9, 0.2, n)
	var nm := _seam(21, 0.06, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y in range(n):
		for x in range(n):
			var v := float(nb[y * n + x]) / 255.0
			var f := float(nf[y * n + x]) / 255.0
			var m := float(nm[y * n + x]) / 255.0
			var c := Color(1, 1, 1, 1)
			match kind:
				"brick":
					var row := y / 16
					var xx := (x + (row % 2) * 16) % n
					var bx := xx % 32
					var by := y % 16
					var hb := _hh(row, xx / 32)
					c = Color(0.60 + 0.14 * hb, 0.26 + 0.07 * hb, 0.17 + 0.05 * hb) * (0.8 + 0.34 * v) * (0.9 + 0.2 * f)
					if bx < 2 or by < 2:
						c = Color(0.66, 0.63, 0.58) * (0.82 + 0.25 * f)
					elif bx == 2 or by == 2:
						c *= 0.86
					if hb > 0.92:
						c *= 0.72
					c.a = 1.0
				"gbrick":
					var row2 := y / 32
					var xx2 := (x + (row2 % 2) * 32) % n
					c = Color(0.72, 0.64, 0.54) * (0.78 + 0.42 * v) * (0.93 + 0.12 * f)
					if xx2 % 64 < 1 or y % 32 < 1:
						c = Color(0.5, 0.45, 0.4)
					if m > 0.68:
						c = c.lerp(Color(0.62, 0.52, 0.5), 0.55)
					if m < 0.22:
						c = c.lerp(Color(0.5, 0.55, 0.42), 0.35)
					if f > 0.93:
						c *= 0.8
					c.a = 1.0
				"asph":
					c = Color(0.27, 0.26, 0.29) * (0.78 + 0.35 * v + 0.14 * f)
					if m > 0.6:
						c *= 1.12
					if absf(v - 0.5) < 0.012:
						c = Color(0.1, 0.1, 0.12)
					if f > 0.9:
						c += Color(0.07, 0.07, 0.07)
					c.a = 1.0
				"slab":
					c = Color(0.62, 0.6, 0.6) * (0.82 + 0.3 * v) * (0.94 + 0.1 * f)
					if x % 128 < 2 or y % 128 < 2:
						c = Color(0.3, 0.3, 0.32)
					elif absf(m - 0.5) < 0.012:
						c = Color(0.28, 0.28, 0.3)
					if v < 0.25:
						c = c.lerp(Color(0.45, 0.5, 0.32), 0.4)
					c.a = 1.0
				"roof":
					var rib := 0.78 + 0.22 * sin(float(x) * TAU / 16.0)
					c = Color(0.46, 0.5, 0.48) * rib * (0.85 + 0.25 * f)
					if v > 0.6:
						c = c.lerp(Color(0.55, 0.3, 0.15), clampf((v - 0.6) * 3.0, 0.0, 0.8))
					c.a = 1.0
				"plank":
					var pw := x % 16
					c = Color(0.62, 0.42, 0.24) * (0.78 + 0.3 * f + 0.2 * v) * (0.9 + 0.1 * _hh(x / 16, 3))
					if pw < 1:
						c = Color(0.28, 0.18, 0.1)
					c.a = 1.0
				"metal":
					c = Color(0.55, 0.55, 0.58) * (0.8 + 0.3 * v)
					if m > 0.62:
						c = c.lerp(Color(0.55, 0.28, 0.12), 0.65)
					c *= 0.9 + 0.15 * f
					c.a = 1.0
				"door_r", "door_b", "door_g", "door_o":
					var base := {"door_r": Color(0.66, 0.22, 0.15), "door_b": Color(0.35, 0.47, 0.68), "door_g": Color(0.3, 0.5, 0.42), "door_o": Color(0.58, 0.36, 0.2)}[kind] as Color
					c = base * (0.8 + 0.3 * v) * (0.92 + 0.14 * f)
					if x % 8 == 0:
						c *= 0.72
					if m > 0.72:
						c = c.lerp(Color(0.42, 0.24, 0.12), 0.4)
					if x >= 63 and x <= 64:
						c = Color(0.12, 0.1, 0.1)
					if (y >= 20 and y <= 24) or (y >= 100 and y <= 104):
						c = Color(0.2, 0.2, 0.22) * (0.9 + 0.2 * f)
					if y < 3 or y > 124 or x < 3 or x > 124:
						c = Color(0.16, 0.14, 0.13)
					if y >= 58 and y <= 72 and ((x >= 54 and x <= 58) or (x >= 69 and x <= 73)):
						c = Color(0.55, 0.52, 0.46)
					c.a = 1.0
				"win_l", "win_d":
					var lit := kind == "win_l"
					var fr := 7
					var border := x < fr or x >= n - fr or y < fr or y >= n - fr or (x >= 62 and x <= 65) or (y >= 62 and y <= 65)
					if border:
						c = Color(0.93, 0.91, 0.86) * (0.92 + 0.12 * f)
					else:
						var g := float(y) / float(n)
						if lit:
							c = Color(1.0, 0.8, 0.45).lerp(Color(0.92, 0.55, 0.25), g)
							if (y > 70 and y < 76) or (y > 100 and y < 106):
								c *= 0.35
							if x > 80 and x < 100 and y > 76 and y < 100:
								c *= 0.4
						else:
							c = Color(0.5, 0.62, 0.85).lerp(Color(0.95, 0.62, 0.4), g)
							c *= 0.7
						if absi((x - y) - 20) < 6:
							c = c.lerp(Color.WHITE, 0.22)
					c.a = 1.0
				"shop_in":
					var g2 := float(y) / float(n)
					c = Color(1.0, 0.72, 0.38).lerp(Color(0.55, 0.3, 0.15), g2) * (0.8 + 0.3 * v)
					for sy in [30, 62, 94]:
						if y > sy and y < sy + 4:
							c = Color(0.2, 0.12, 0.08)
					if y < 120 and ((x * 7 + y * 3) % 23) < 6 and ((y / 4) % 8) != 7:
						c *= 0.55
					c.a = 1.0
				"apt":
					c = Color(0.7, 0.66, 0.6) * (0.9 + 0.15 * v)
					if (x % 32) >= 8 and (x % 32) <= 24 and (y % 32) >= 8 and (y % 32) <= 22:
						var litw := _hh(x / 32, y / 32) > 0.45
						c = Color(1.0, 0.78, 0.4) if litw else Color(0.35, 0.45, 0.6)
					c.a = 1.0
				"bark":
					c = Color(0.36, 0.24, 0.14) * (0.7 + 0.5 * _hh(x / 4, 1)) * (0.85 + 0.3 * f)
					c.a = 1.0
				"stripe":
					c = Color(0.82, 0.18, 0.14) if (y % 64) < 32 else Color(0.94, 0.92, 0.88)
					c *= 0.92 + 0.1 * f
					c.a = 1.0
				"chain":
					var dd := ((x + y) % 16) < 2 or ((x - y + 64) % 16) < 2
					c = Color(0.55, 0.57, 0.6, 1.0 if dd else 0.0)
				"leaf":
					c = Color(0, 0, 0, 0)
				"graf1", "graf2", "graf3":
					c = Color(0, 0, 0, 0)
			img.set_pixel(x, y, c)
	if kind == "leaf":
		_draw_leaf(img, rng)
	if kind.begins_with("graf"):
		_draw_graf(img, rng, int(kind.substr(4)))
	return img

func _draw_leaf(img: Image, rng: RandomNumberGenerator) -> void:
	for i in range(170):
		var a := rng.randf() * TAU
		var lobes := 1.0 + 0.28 * sin(a * 5.0)
		var rr := 54.0 * sqrt(rng.randf()) * lobes
		var cx := 64.0 + cos(a) * rr
		var cy := 64.0 + sin(a) * rr
		var ang := rng.randf() * PI
		var ca := cos(ang)
		var sa := sin(ang)
		var lum := 0.8 + 0.2 * rng.randf()
		lum *= 0.75 + 0.35 * clampf((64.0 - cy) / 64.0 * 0.5 + 0.5, 0.0, 1.0)
		var col := Color(lum, lum * 0.97, lum * 0.9, 1.0)
		for yy in range(int(cy) - 9, int(cy) + 10):
			for xx in range(int(cx) - 9, int(cx) + 10):
				if xx < 0 or yy < 0 or xx > 127 or yy > 127:
					continue
				var dx := float(xx) - cx
				var dy := float(yy) - cy
				var u := dx * ca + dy * sa
				var w := -dx * sa + dy * ca
				if (u * u) / 64.0 + (w * w) / 20.0 <= 1.0:
					var cc := col
					if absf(w) < 0.7:
						cc = col * 0.8
					cc.a = 1.0
					img.set_pixel(xx, yy, cc)

func _draw_graf(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	var pal := [[Color(0.55, 0.35, 0.75), Color(0.35, 0.85, 0.75)], [Color(0.95, 0.55, 0.15), Color(0.25, 0.5, 0.9)], [Color(0.9, 0.3, 0.4), Color(0.98, 0.86, 0.25)]]
	var cols: Array = pal[(variant - 1) % 3]
	var w := img.get_width()
	var h := img.get_height()
	for s in range(5):
		var p0 := Vector2(30.0 + float(s) * 42.0, 80.0 + rng.randf() * 90.0)
		var p1 := p0 + Vector2(rng.randf_range(-30, 60), rng.randf_range(-70, 20))
		var p2 := p0 + Vector2(rng.randf_range(10, 70), rng.randf_range(-90, 30))
		var p3 := p0 + Vector2(rng.randf_range(20, 60), rng.randf_range(-40, 60))
		for pass_i in range(3):
			var rad := 12.0 - float(pass_i) * 3.5
			var col: Color = [Color(0.08, 0.06, 0.12), cols[s % 2], (cols[(s + 1) % 2] as Color).lightened(0.2)][pass_i]
			var off := Vector2(0, 0) if pass_i < 2 else Vector2(-2, -2)
			for k in range(60):
				var t := float(k) / 59.0
				var q := p0 * pow(1 - t, 3) + p1 * 3 * t * pow(1 - t, 2) + p2 * 3 * t * t * (1 - t) + p3 * pow(t, 3)
				q += off
				if q.x > 6 and q.x < w - 6 and q.y > 6 and q.y < h - 6:
					_disc_px(img, q.x, q.y, rad + (3.0 if pass_i == 0 else 0.0), col)

func _pmat(key: String) -> StandardMaterial3D:
	if pmat_cache.has(key):
		return pmat_cache[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	match key:
		"plain":
			pass
		"lamp":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.82, 0.5)
			m.emission_energy_multiplier = 2.0
		"puddle":
			m.albedo_color = Color(0.3, 0.32, 0.36)
			m.roughness = 0.05
			m.metallic = 0.4
			m.emission_enabled = true
			m.emission = Color(0.7, 0.62, 0.55)
			m.emission_energy_multiplier = 0.22
		"win_l", "shop_in":
			m.albedo_texture = _ptex(key)
			m.emission_enabled = true
			m.emission_texture = _ptex(key)
			m.emission_energy_multiplier = 0.9
		"chain", "graf1", "graf2", "graf3":
			m.albedo_texture = _ptex(key)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"leaf0", "leaf1", "leaf2", "leaf3":
			m.albedo_texture = _ptex("leaf")
			var tints := [Color(1.0, 0.78, 0.25), Color(1.0, 0.5, 0.2), Color(0.55, 0.78, 0.25), Color(0.95, 0.9, 0.3)]
			m.albedo_color = tints[int(key.substr(4))]
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 0.22
		_:
			m.albedo_texture = _ptex(key)
			if key == "metal":
				m.metallic = 0.25
				m.roughness = 0.6
	pmat_cache[key] = m
	return m

# ============ ДЕРЕВЬЯ (крона из листовых карточек, один меш на крону) ============
var foliage_cache: Dictionary = {}

func _foliage_mesh(vs: int, cards := 56) -> ArrayMesh:
	var ckey := vs * 1000 + cards
	if foliage_cache.has(ckey):
		return foliage_cache[ckey]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + vs
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var uu := PackedVector2Array()
	var cc := PackedColorArray()
	var ii := PackedInt32Array()
	for i in range(cards):
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.75, 1), rng.randf_range(-1, 1))
		if dir.length() < 0.05:
			continue
		var cen := dir.normalized() * pow(rng.randf(), 0.45) * 0.95
		cen.y *= 0.85
		var bs := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf() * TAU)
		var sz := rng.randf_range(0.5, 0.78) if cards >= 50 else rng.randf_range(0.55, 0.8)
		var shade := lerpf(0.78, 1.0, clampf((cen.y + 1.0) * 0.5, 0.0, 1.0))
		var col := Color(shade, shade, shade, 1.0)
		var base := vv.size()
		var loc := [Vector3(-sz, -sz, 0), Vector3(sz, -sz, 0), Vector3(sz, sz, 0), Vector3(-sz, sz, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in range(4):
			vv.append(cen + bs * (loc[k] as Vector3))
			nn.append((cen + (loc[k] as Vector3) * 0.2).normalized() if cen.length() > 0.05 else Vector3.UP)
			uu.append(uvs[k])
			cc.append(col)
		ii.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uu
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = ii
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	foliage_cache[ckey] = am
	return am

var crown_batches: Dictionary = {}

func _add_crown(vs: int, cards: int, matkey: String, xf: Transform3D, vis: float) -> void:
	var k := "%d_%d_%s" % [vs, cards, matkey]
	if not crown_batches.has(k):
		crown_batches[k] = {"vs": vs, "cards": cards, "mat": matkey, "xf": [], "vis": vis}
	(crown_batches[k]["xf"] as Array).append(xf)

func _flush_crowns() -> void:
	for k in crown_batches.keys():
		var b: Dictionary = crown_batches[k]
		var xs: Array = b["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _foliage_mesh(int(b["vs"]), int(b["cards"]))
		mm.instance_count = xs.size()
		for i in range(xs.size()):
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _pmat(String(b["mat"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = float(b["vis"])
		add_child(mi)
	crown_batches.clear()

func _ptree(x: float, z: float, h := 6.5, variant := 0, solid := true, mbx: MB = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(x * 31.0 + z * 17.0)) + 7
	var mb: MB = mbx if mbx != null else MB.new()
	var th := h * 0.5
	mb.cyl("bark", Vector3(x, th * 0.5, z), 0.26 * h / 6.5, th, 8, 1.5, Color.WHITE, 0.17 * h / 6.5, false)
	for k in range(3):
		var a := rng.randf() * TAU
		var p0 := Vector3(x, th * 0.8, z)
		var p1 := Vector3(x + cos(a) * h * 0.2, h * 0.72, z + sin(a) * h * 0.2)
		mb.beam("bark", p0, p1, 0.12 * h / 6.5, Color.WHITE, 1.5)
	if mbx == null:
		mb.commit(self, Callable(self, "_pmat"), 110.0)
	var rs := h * (0.5 + rng.randf() * 0.08)
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rs, rs * 0.85, rs)), Vector3(x, h * 0.74, z))
	_add_crown(int(rng.randi() % 3), 56, "leaf%d" % variant, xf, 100.0)
	tree_tops.append(Vector3(x, h * 1.04, z))
	if solid:
		_col_boxr(Vector3(x, th * 0.5, z), 0.0, Vector3.ZERO, Vector3(0.5, th, 0.5), 0.0, 1.0)

func _p_bush(x: float, z: float, r := 0.9, variant := 2) -> void:
	var xf := Transform3D(Basis(Vector3.UP, x * 3.1).scaled(Vector3(r, r * 0.7, r)), Vector3(x, r * 0.55, z))
	_add_crown(1, 26, "leaf%d" % variant, xf, 55.0)

# ============ МЕЛОЧЬ ДЛЯ СЦЕН ============
func _p_barrel(mb: MB, p: Vector3, col: Color) -> void:
	mb.cyl("metal", p + Vector3(0, 0.45, 0), 0.3, 0.9, 12, 1.0, col)
	for yy in [0.12, 0.45, 0.78]:
		mb.cyl("plain", p + Vector3(0, yy, 0), 0.31, 0.04, 12, 1.0, col * 0.65, -1.0, false)
	_col_boxr(p, 0.0, Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6), 0.0, 1.0)

func _p_tires(mb: MB, p: Vector3, cnt: int) -> void:
	for k in range(cnt):
		mb.cyl("plain", p + Vector3(0.05 * float(k % 2), 0.12 + 0.24 * float(k), 0), 0.38, 0.22, 14, 1.0, Color(0.1, 0.1, 0.11))
		mb.cyl("plain", p + Vector3(0.05 * float(k % 2), 0.12 + 0.24 * float(k), 0), 0.2, 0.23, 10, 1.0, Color(0.22, 0.22, 0.24))
	_col_boxr(p, 0.0, Vector3(0, 0.12 * float(cnt), 0), Vector3(0.8, 0.24 * float(cnt), 0.8), 0.0, 1.0)

func _p_pallet(mb: MB, c: Vector3, ry: float, rx := 0.0) -> void:
	var old := mb.xf
	mb.xf = Transform3D(Basis.from_euler(Vector3(rx, ry, 0)), c)
	for i in range(5):
		mb.box("plank", Vector3(0, 0.14, -0.4 + 0.2 * float(i)), Vector3(1.2, 0.025, 0.14), Vector3.ZERO, 1.0)
	for sx in [-0.5, 0.0, 0.5]:
		mb.box("plank", Vector3(sx, 0.07, 0), Vector3(0.14, 0.09, 0.95), Vector3.ZERO, 1.0)
		mb.box("plank", Vector3(sx, 0.0, 0), Vector3(0.12, 0.025, 0.95), Vector3.ZERO, 1.0)
	mb.xf = old

func _p_puddle(mb: MB, p: Vector3, rx: float, rz: float) -> void:
	var sd := int(absf(p.x * 13.0 + p.z * 7.0)) + 3
	mb.blob("puddle", Vector3(p.x, 0.1, p.z), rx, rz, float(sd % 7) * 0.45, sd)

func _p_pole(mb: MB, p: Vector3) -> void:
	mb.box("plank", p + Vector3(0, 4.6, 0), Vector3(0.32, 9.2, 0.32), Vector3.ZERO, 1.0, Color(0.7, 0.62, 0.55))
	mb.box("plank", p + Vector3(0, 8.3, 0), Vector3(0.14, 0.14, 2.6), Vector3.ZERO, 1.0, Color(0.6, 0.52, 0.45))
	mb.box("plank", p + Vector3(0, 7.6, 0), Vector3(0.14, 0.14, 2.0), Vector3.ZERO, 1.0, Color(0.6, 0.52, 0.45))
	_col_boxr(p, 0.0, Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4), 0.0, 1.0)

func _p_wire(mb: MB, a: Vector3, b: Vector3) -> void:
	for k in range(6):
		var t0 := float(k) / 6.0
		var t1 := float(k + 1) / 6.0
		var p0 := a.lerp(b, t0)
		var p1 := a.lerp(b, t1)
		p0.y -= sin(t0 * PI) * 0.7
		p1.y -= sin(t1 * PI) * 0.7
		mb.beam("plain", p0, p1, 0.03, Color(0.08, 0.08, 0.1))

# ============ ГАРАЖИ ============
func _g_row(mb: MB, x0: float, x1: float, z: float, f: float, nbase: int) -> void:
	var ln := x1 - x0
	var cx := (x0 + x1) * 0.5
	var depth := 6.0
	var hg := 3.1
	var zf := z + f * depth * 0.5
	var fry := 0.0 if f > 0.0 else PI
	mb.box("gbrick", Vector3(cx, hg * 0.5, z), Vector3(ln, hg, depth), Vector3.ZERO, 3.0, Color(1.0, 0.9, 0.78))
	_col_boxr(Vector3(cx, hg * 0.5, z), 0.0, Vector3.ZERO, Vector3(ln, hg, depth), 0.0, 1.0)
	# крыша со скатом и свесом
	mb.box("roof", Vector3(cx, hg + 0.3, z - f * 0.1), Vector3(ln + 0.8, 0.12, depth + 1.4), Vector3(f * 0.09, 0, 0), 2.0)
	mb.box("plain", Vector3(cx, hg + 0.55, z - f * (depth * 0.5 + 0.5)), Vector3(ln + 0.8, 0.5, 0.1), Vector3.ZERO, 1.0, Color(0.4, 0.38, 0.36))
	# водосточный жёлоб и трубы
	mb.box("metal", Vector3(cx, hg + 0.05, zf + f * 0.55), Vector3(ln + 0.8, 0.14, 0.16), Vector3.ZERO, 1.0, Color(0.7, 0.7, 0.72))
	var nd := int(ln / 3.0)
	for i in range(0, nd + 1, 3):
		mb.box("metal", Vector3(x0 + float(i) * 3.0, hg * 0.5, zf + f * 0.5), Vector3(0.11, hg, 0.11), Vector3.ZERO, 1.0, Color(0.6, 0.6, 0.62))
	# пилястры и двери
	var keys := ["door_r", "door_b", "door_g", "door_o"]
	for i in range(nd + 1):
		mb.box("gbrick", Vector3(x0 + float(i) * 3.0, hg * 0.5, zf + f * 0.06), Vector3(0.34, hg, 0.14), Vector3.ZERO, 3.0, Color(0.95, 0.88, 0.78))
	for i in range(nd):
		var dx := x0 + 1.5 + float(i) * 3.0
		var key: String = keys[(i * 3 + int(absf(z))) % 4]
		mb.box("plain", Vector3(dx, 2.68, zf + f * 0.05), Vector3(2.85, 0.16, 0.1), Vector3.ZERO, 1.0, Color(0.16, 0.15, 0.15))
		mb.panel(key, Vector3(dx, 1.3, zf + f * 0.05), 2.7, 2.6, fry)
		mb.box("plain", Vector3(dx, 0.04, zf + f * 0.14), Vector3(2.9, 0.1, 0.3), Vector3.ZERO, 1.0, Color(0.55, 0.53, 0.5))
		var lb := _label(str(nbase + i), Vector3(dx, 2.95, zf + f * 0.1), 36, Color(1, 1, 1), 0.008, 28.0)
		lb.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lb.outline_size = 0
		lb.visibility_range_end = 30.0
		lb.rotation.y = fry
		if i % 2 == 0:
			mb.box("metal", Vector3(dx + 1.5, 3.0, zf + f * 0.35), Vector3(0.14, 0.14, 0.5), Vector3.ZERO, 1.0, Color(0.3, 0.3, 0.32))
			mb.box("lamp", Vector3(dx + 1.5, 2.88, zf + f * 0.55), Vector3(0.3, 0.12, 0.3), Vector3.ZERO, 1.0)
	# граффити на торце и на задней стене
	mb.panel("graf%d" % (1 + int(absf(z) + nbase) % 3), Vector3(x0 - 0.02, 1.6, z), 5.6, 2.8, -PI / 2.0)
	mb.panel("graf%d" % (1 + int(absf(z) + nbase + 1) % 3), Vector3(x1 + 0.02, 1.6, z), 5.6, 2.8, PI / 2.0)
	mb.panel("graf%d" % (1 + int(absf(z) + nbase + 2) % 3), Vector3(cx, 1.5, z - f * (depth * 0.5 + 0.02)), 9.0, 2.8, PI if f > 0.0 else 0.0)

func _g_workshop(mb: MB, gx: float, gz: float) -> void:
	var x0 := gx + 17.5
	var dp := 10.0
	var hh := 6.6
	var cx := x0 + dp * 0.5
	var op := 2.4
	# лево/право от проёма, перемычка, задняя часть
	for sg in [-1.0, 1.0]:
		var zc: float = gz + sg * (op + (8.0 - op) * 0.5)
		mb.box("gbrick", Vector3(cx, hh * 0.5, zc), Vector3(dp, hh, 8.0 - op), Vector3.ZERO, 3.0, Color(1.0, 0.9, 0.78))
		_col_boxr(Vector3(cx, hh * 0.5, zc), 0.0, Vector3.ZERO, Vector3(dp, hh, 8.0 - op), 0.0, 1.0)
		mb.box("plain", Vector3(x0 - 0.04, 0.6, zc), Vector3(0.08, 1.2, 8.0 - op), Vector3.ZERO, 1.0, Color(0.3, 0.45, 0.65))
	mb.box("gbrick", Vector3(cx, 3.4 + (hh - 3.4) * 0.5, gz), Vector3(dp, hh - 3.4, op * 2.0), Vector3.ZERO, 3.0)
	mb.box("gbrick", Vector3(x0 + 3.5 + (dp - 3.5) * 0.5, hh * 0.5, gz), Vector3(dp - 3.5, hh, op * 2.0), Vector3.ZERO, 3.0)
	_col_boxr(Vector3(x0 + 3.5 + (dp - 3.5) * 0.5, hh * 0.5, gz), 0.0, Vector3.ZERO, Vector3(dp - 3.5, hh, op * 2.0), 0.0, 1.0)
	# интерьер проёма
	mb.panel("shop_in", Vector3(x0 + 3.49, 1.7, gz), op * 2.0, 3.4, -PI / 2.0)
	mb.box("slab", Vector3(x0 + 1.75, 0.04, gz), Vector3(3.5, 0.08, op * 2.0), Vector3.ZERO, 2.0, Color(1.0, 0.85, 0.65))
	mb.box("lamp", Vector3(x0 + 1.8, 3.3, gz), Vector3(0.5, 0.08, 1.4), Vector3.ZERO, 1.0)
	# верхние окна и рамы
	for sg in [-1.0, 1.0]:
		mb.panel("win_l", Vector3(x0 - 0.03, 5.0, gz + sg * 4.8), 3.4, 1.9, -PI / 2.0)
		mb.box("plain", Vector3(x0 - 0.05, 3.95, gz + sg * 4.8), Vector3(0.14, 0.12, 3.7), Vector3.ZERO, 1.0, Color(0.85, 0.82, 0.76))
	for k in range(3):
		var zz := gz - 5.0 + float(k) * 5.0
		mb.panel("win_l" if k != 1 else "win_d", Vector3(cx - 1.0, 5.0, gz - 8.02), 3.0, 1.9, PI)
		mb.panel("win_l" if k != 1 else "win_d", Vector3(cx - 1.0, 5.0, gz + 8.02), 3.0, 1.9, 0.0)
		break
	# козырёк над проёмом
	mb.box("roof", Vector3(x0 - 1.1, 3.95, gz), Vector3(2.6, 0.08, 6.4), Vector3(0, 0, 0.2), 2.0)
	for sg in [-1.0, 1.0]:
		mb.beam("metal", Vector3(x0, 3.55, gz + sg * 3.0), Vector3(x0 - 1.9, 4.2, gz + sg * 3.0), 0.07, Color(0.3, 0.3, 0.32))
	# вывеска и крыша
	mb.box("plain", Vector3(x0 - 0.1, 4.55, gz), Vector3(0.14, 0.7, 6.0), Vector3.ZERO, 1.0, Color(0.18, 0.2, 0.28))
	mb.box("roof", Vector3(cx, hh + 0.1, gz), Vector3(dp + 0.6, 0.2, 16.6), Vector3.ZERO, 3.0)
	mb.box("plain", Vector3(x0 + 4.5, hh + 0.5, gz + 5.0), Vector3(1.2, 0.8, 1.2), Vector3.ZERO, 1.0, Color(0.5, 0.45, 0.4))
	# стальная лестница на южной стороне
	for i in range(12):
		mb.box("metal", Vector3(x0 + 3.0 + float(i) * 0.5, 0.3 + float(i) * 0.28, gz + 8.7), Vector3(0.5, 0.06, 1.0), Vector3.ZERO, 1.0)
		mb.box("metal", Vector3(x0 + 3.0 + float(i) * 0.5, 0.4 + float(i) * 0.28, gz + 9.2), Vector3(0.05, 0.9, 0.05), Vector3.ZERO, 1.0)
	mb.box("metal", Vector3(x0 + 6.0, 3.5, gz + 8.7), Vector3(1.4, 0.08, 1.0), Vector3.ZERO, 1.0)
	mb.beam("metal", Vector3(x0 + 3.0, 1.2, gz + 9.2), Vector3(x0 + 8.5, 4.3, gz + 9.2), 0.06, Color(0.25, 0.25, 0.28))
	mb.panel("door_g", Vector3(x0 + 6.0, 4.6, gz + 8.02), 1.1, 2.2, 0.0)
	# вывеска-текст и фонарь
	var lbl := _label("МАСТЕРСКАЯ КЕШИ", Vector3(x0 - 0.25, 4.55, gz), 56, Color(1, 0.85, 0.3), 0.008, 40.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.rotation.y = -PI / 2.0
	mb.box("lamp", Vector3(x0 - 0.3, 3.4, gz - 3.3), Vector3(0.2, 0.2, 0.2), Vector3.ZERO, 1.0)

func _build_garages_code() -> void:
	var gx := 95.0
	var gz := -88.0
	var mb := MB.new()
	# дороги и площадка
	mb.box("asph", Vector3(50, 0.04, -50), Vector3(6, 0.08, 76), Vector3.ZERO, 4.0)
	mb.box("asph", Vector3(80, 0.04, gz), Vector3(60, 0.08, 6), Vector3.ZERO, 4.0)
	mb.box("slab", Vector3(gx + 4, 0.045, gz), Vector3(46, 0.09, 34), Vector3.ZERO, 4.0, Color(0.74, 0.68, 0.62))
	for k in range(7):
		mb.box("plain", Vector3(50, 0.085, -14.0 - float(k) * 10.0), Vector3(0.2, 0.02, 4.0), Vector3.ZERO, 1.0, Color(0.95, 0.95, 0.9))
	# лужи (разной формы и размера)
	for pd in [Vector3(gx + 4, 3.6, 1.1), Vector3(gx + 12, 1.7, 0.7), Vector3(gx - 6, 1.3, 1.9), Vector3(gx + 9, 0.8, 0.5), Vector3(gx - 2, 2.4, 0.9), Vector3(gx + 15, 1.0, 1.4), Vector3(86, 2.0, 0.8), Vector3(60, 1.6, 1.2), Vector3(gx + 1, 0.6, 0.45)]:
		var pz := gz + fposmod(pd.x * 1.7, 5.0) - 2.5
		_p_puddle(mb, Vector3(pd.x, 0, pz), pd.y, pd.z)
	# две шеренги гаражей
	_g_row(mb, gx - 7.5, gx + 16.5, gz - 9.0, 1.0, 11)
	_g_row(mb, gx - 7.5, gx + 16.5, gz + 9.0, -1.0, 31)
	_g_workshop(mb, gx, gz)
	# задний забор
	for sg in [-1.0, 1.0]:
		mb.box("gbrick", Vector3(gx + 4, 1.2, gz + sg * 16.6), Vector3(46, 2.4, 0.3), Vector3.ZERO, 3.0, Color(0.9, 0.88, 0.85))
		_col_boxr(Vector3(gx + 4, 1.2, gz + sg * 16.6), 0.0, Vector3.ZERO, Vector3(46, 2.4, 0.3), 0.0, 1.0)
	# арка въезда
	mb.box("metal", Vector3(66, 3.2, gz - 4.0), Vector3(0.5, 6.4, 0.5), Vector3.ZERO, 1.0, Color(0.3, 0.3, 0.35))
	mb.box("metal", Vector3(66, 3.2, gz + 4.0), Vector3(0.5, 6.4, 0.5), Vector3.ZERO, 1.0, Color(0.3, 0.3, 0.35))
	mb.box("plain", Vector3(66, 6.6, gz), Vector3(0.4, 1.4, 9.0), Vector3.ZERO, 1.0, Color(0.2, 0.2, 0.25))
	var gl := _label("ГАРАЖИ", Vector3(65.7, 6.6, gz), 110, Color(1, 0.85, 0.3), 0.012)
	gl.rotation.y = -PI / 2.0
	var gl2 := _label("ГАРАЖИ", Vector3(66.3, 6.6, gz), 110, Color(1, 0.85, 0.3), 0.012)
	gl2.rotation.y = PI / 2.0
	gl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	gl2.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# сетчатые ворота и будка
	for sg in [-1.0, 1.0]:
		mb.panel("chain", Vector3(70, 1.1, gz + sg * 6.0), 4.0, 2.2, PI / 2.0)
		mb.box("metal", Vector3(70, 1.2, gz + sg * 4.0), Vector3(0.14, 2.4, 0.14), Vector3.ZERO, 1.0, Color(0.35, 0.35, 0.4))
		mb.box("metal", Vector3(70, 1.2, gz + sg * 8.0), Vector3(0.14, 2.4, 0.14), Vector3.ZERO, 1.0, Color(0.35, 0.35, 0.4))
		_col_boxr(Vector3(70, 1.1, gz + sg * 6.0), 0.0, Vector3.ZERO, Vector3(0.2, 2.2, 4.0), 0.0, 1.0)
	mb.box("gbrick", Vector3(70, 1.3, gz + 11.0), Vector3(2.4, 2.6, 2.4), Vector3.ZERO, 2.0)
	mb.box("roof", Vector3(70, 2.75, gz + 11.0), Vector3(3.0, 0.1, 3.0), Vector3.ZERO, 2.0)
	mb.panel("win_l", Vector3(69.28, 1.6, gz + 11.0), 1.4, 1.0, -PI / 2.0)
	_col_boxr(Vector3(70, 1.3, gz + 11.0), 0.0, Vector3.ZERO, Vector3(2.4, 2.6, 2.4), 0.0, 1.0)
	# бочки, шины, поддоны
	_p_barrel(mb, Vector3(gx - 9.5, 0, gz - 4.6), Color(0.75, 0.38, 0.2))
	_p_barrel(mb, Vector3(gx - 8.7, 0, gz - 4.4), Color(0.3, 0.42, 0.55))
	_p_tires(mb, Vector3(gx - 7.8, 0, gz - 4.5), 3)
	_p_pallet(mb, Vector3(gx - 5.8, 0.55, gz - 5.7), 0.0, -0.32)
	_p_pallet(mb, Vector3(gx - 5.0, 0.55, gz - 5.7), 0.0, -0.32)
	_p_pallet(mb, Vector3(gx + 14.5, 0.14, gz + 5.0), 0.3)
	_p_pallet(mb, Vector3(gx + 14.5, 0.28, gz + 5.0), 0.3)
	_p_barrel(mb, Vector3(gx + 15.6, 0, gz + 5.4), Color(0.28, 0.4, 0.5))
	_p_barrel(mb, Vector3(gx + 12.8, 0, gz - 4.2), Color(0.72, 0.36, 0.18))
	# столб с проводами
	_p_pole(mb, Vector3(gx - 18, 0, gz + 19))
	_p_pole(mb, Vector3(gx + 26, 0, gz + 19))
	_p_wire(mb, Vector3(gx - 18, 8.3, gz + 19.8), Vector3(gx + 26, 8.3, gz + 19.8))
	_p_wire(mb, Vector3(gx - 18, 8.3, gz + 18.2), Vector3(gx + 26, 8.3, gz + 18.2))
	_p_wire(mb, Vector3(gx - 18, 7.6, gz + 19.5), Vector3(gx + 26, 7.6, gz + 19.5))
	# труба-дымоход
	mb.cyl("stripe", Vector3(gx + 24, 11.0, gz - 22), 1.1, 22.0, 14, 4.0, Color.WHITE, 0.8)
	# дальние дома
	for k in range(3):
		var bx := gx - 8.0 + float(k) * 22.0
		mb.box("apt", Vector3(bx, 10.0, gz - 52.0 - float(k % 2) * 6.0), Vector3(16, 20, 12), Vector3.ZERO, 4.0, Color(0.8, 0.72, 0.66))
	# фонари
	for lp in [Vector2(76, gz - 4.0), Vector2(gx, gz + 1.0), Vector2(gx + 16.0, gz - 4.0)]:
		_lamp_post(lp.x, lp.y)
	for bp in [Vector2(gx - 8.2, gz - 6.4), Vector2(gx + 17.2, gz - 6.4), Vector2(gx - 8.2, gz + 6.4), Vector2(gx + 17.0, gz + 6.4), Vector2(gx + 5, gz - 6.3), Vector2(gx + 9, gz + 6.4), Vector2(gx - 18, gz - 13)]:
		_p_bush(bp.x, bp.y, 0.9 + fposmod(bp.x * 0.7, 0.5), 2 if int(bp.x) % 2 == 0 else 0)
	# деревья
	var tp := [Vector3(gx - 16, 0, gz - 19), Vector3(gx + 3, 0, gz - 21), Vector3(gx + 30, 0, gz - 17), Vector3(gx + 30, 0, gz + 15), Vector3(gx + 6, 0, gz + 21), Vector3(gx - 14, 0, gz + 17), Vector3(60, 0, gz - 12), Vector3(60, 0, gz + 12), Vector3(gx - 20, 0, gz - 6)]
	for i in range(tp.size()):
		var v: Vector3 = tp[i]
		_ptree(v.x, v.z, 6.0 + float(i % 3) * 0.8, i % 4, true, mb)
	mb.commit(self, Callable(self, "_pmat"), 220.0)
	_flush_crowns()
	for cpx in [Vector3(gx - 6, 0.8, gz), Vector3(gx + 4, 0.8, gz + 3), Vector3(gx + 12, 0.8, gz - 2), Vector3(gx, 0.8, gz - 4), Vector3(75, 0.8, gz)]:
		_add_coin(cpx)

func _build_garages() -> void:
	var t0 := Time.get_ticks_msec()
	var n0 := get_child_count()
	_build_garages_code()
	if OS.has_environment("DBGG"):
		var cnt := {}
		for ci in range(n0, get_child_count()):
			var nd := get_child(ci)
			var kk := nd.get_class()
			if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
				kk += ":" + str((nd as MeshInstance3D).mesh.get_surface_count())
			cnt[kk] = int(cnt.get(kk, 0)) + 1
		print("GARCNT ", cnt)
	print("garages built ms=", Time.get_ticks_msec() - t0)

func _build_garages_old() -> void:
	if not _has_pack("garages"):
		return
	var gx := 95.0
	var gz := -88.0
	# дорога и площадка
	_skin(_box(Vector3(50, 0.025, -50), Vector3(6, 0.05, 76), Color.WHITE, false), "asphalt", 6.0)
	_skin(_box(Vector3(80, 0.025, gz), Vector3(60, 0.05, 6), Color.WHITE, false), "asphalt", 6.0)
	_skin(_box(Vector3(gx + 4, 0.03, gz), Vector3(46, 0.06, 34), Color.WHITE, false), "concrete", 6.0)
	for k in range(7):
		_box(Vector3(50, 0.085, -14.0 - float(k) * 10.0), Vector3(0.2, 0.02, 4.0), Color(0.95, 0.95, 0.9), false)
	# вывеска-арка
	_box(Vector3(66, 3.2, gz - 4.0), Vector3(0.5, 6.4, 0.5), Color(0.3, 0.3, 0.35), false)
	_box(Vector3(66, 3.2, gz + 4.0), Vector3(0.5, 6.4, 0.5), Color(0.3, 0.3, 0.35), false)
	_box(Vector3(66, 6.6, gz), Vector3(0.4, 1.4, 9.0), Color(0.2, 0.2, 0.25), false)
	var gl := _label("ГАРАЖИ", Vector3(65.7, 6.6, gz), 110, Color(1, 0.85, 0.3), 0.012)
	gl.rotation.y = -PI / 2.0
	var gl2 := _label("ГАРАЖИ", Vector3(66.3, 6.6, gz), 110, Color(1, 0.85, 0.3), 0.012)
	gl2.rotation.y = PI / 2.0
	gl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	gl2.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# ворота-сетка по бокам въезда и будка охраны
	_prop("garages", "gate_chainlink", Vector3(70, 0, gz - 6.0), PI / 2.0, 0.95, 120.0)
	_prop("garages", "gate_chainlink", Vector3(70, 0, gz + 6.0), PI / 2.0, 0.95, 120.0)
	_prop("garages", "guard_booth", Vector3(70, 0, gz + 11.0), -PI / 2.0, 0.95, 120.0)
	# два ряда гаражей
	for k in range(3):
		var x := gx - 3.0 + float(k) * 9.0
		_prop("garages", "garage_block", Vector3(x, 0, gz - 9.0), 0.0, 0.97, 140.0)
		_prop("garages", "garage_block", Vector3(x, 0, gz + 9.0), PI, 0.97, 140.0)
	_prop("garages", "garage_workshop", Vector3(gx + 22.0, 0, gz), -PI / 2.0, 0.95, 140.0)
	_label("МАСТЕРСКАЯ КЕШИ", Vector3(gx + 17.5, 6.2, gz), 70, Color(1, 0.85, 0.2), 0.01)
	_prop("garages", "shed", Vector3(gx - 14.0, 0, gz - 9.0), 0.0, 0.95, 110.0)
	# задняя стена с граффити
	for k in range(4):
		_prop("garages", "graffiti_wall", Vector3(gx - 6.0 + float(k) * 6.2, 0, gz - 15.5), 0.0, 0.95, 120.0)
	# мелочь
	_prop("garages", "bench_graffiti", Vector3(gx - 8.0, 0, gz + 2.0), 0.0, 0.9, 90.0)
	_prop("garages", "bins", Vector3(gx + 12.0, 0, gz + 14.0), PI, 0.9, 90.0)
	_prop("garages", "trash_can", Vector3(gx - 11.0, 0, gz - 2.0), 0.0, 0.9, 70.0)
	_prop("garages", "trash_can", Vector3(gx + 8.0, 0, gz + 3.0), 0.0, 0.9, 70.0)
	for lp in [Vector2(76, gz - 4.0), Vector2(gx, gz + 1.0), Vector2(gx + 16.0, gz - 4.0)]:
		_lamp_post(lp.x, lp.y)
	for cpx in [Vector3(gx - 6, 0.8, gz), Vector3(gx + 4, 0.8, gz + 3), Vector3(gx + 12, 0.8, gz - 2), Vector3(gx, 0.8, gz - 4), Vector3(75, 0.8, gz)]:
		_add_coin(cpx)

func _park_models(cx: float) -> void:
	_prop("skatepark", "park_gate", Vector3(cx, 0, 11), 0.0, 0.0, 130.0)
	for p in [Vector3(cx - 24, 0, 9), Vector3(cx + 24, 0, 9), Vector3(cx - 24, 0, -29), Vector3(cx + 24, 0, -29)]:
		_prop("skatepark", "flowerbed", p, 0.0, 0.9, 100.0)
	_prop("skatepark", "ledge", Vector3(cx - 4, 0, 2), PI / 2.0, 0.95, 100.0)
	_prop("skatepark", "ledge", Vector3(cx + 6, 0, 2), PI / 2.0, 0.95, 100.0)
	_prop("skatepark", "rail", Vector3(cx + 3, 0, -26), 0.0, 0.9, 100.0)
	_prop("skatepark", "rail", Vector3(cx - 12, 0, -18), 0.0, 0.9, 100.0)
	_prop("skatepark", "funbox", Vector3(cx - 14, 0, -2), 0.0, 0.95, 100.0)
	_prop_tri("skatepark", "bowl", Vector3(cx + 13, 0, -6), 0.0, 120.0)
	_prop_tri("skatepark", "skate_stairs", Vector3(cx + 2, 0, -20), 0.0, 120.0)
	_prop_tri("skatepark", "kicker", Vector3(cx - 7, 0, -3), -PI / 2.0, 120.0)

# ---------- заборы и кусты ----------
var bush_mesh: SphereMesh
var bush_mats: Array = []

func _yard_fence(p0: Vector2, p1: Vector2) -> void:
	var along_z := absf(p1.x - p0.x) < 0.01
	var l := absf(p1.y - p0.y) if along_z else absf(p1.x - p0.x)
	var cnt := int(l / 0.3)
	var c := (p0 + p1) * 0.5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 1.0, 0.04)
	mm.mesh = bm
	mm.instance_count = cnt
	var bas := Basis(Vector3.UP, PI / 2.0) if along_z else Basis()
	for i in range(cnt):
		var t := (float(i) + 0.5) / float(cnt) - 0.5
		var pos := Vector3(c.x, 0.5, c.y + t * l) if along_z else Vector3(c.x + t * l, 0.5, c.y)
		mm.set_instance_transform(i, Transform3D(bas, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mt := _mat(Color(0.93, 0.89, 0.8))
	mmi.material_override = mt
	mmi.visibility_range_end = 110.0
	add_child(mmi)
	fence_mats.append(mt)
	var rc := Color(0.85, 0.8, 0.7)
	var rs := Vector3(0.05, 0.07, l) if along_z else Vector3(l, 0.07, 0.05)
	_box(Vector3(c.x, 0.3, c.y), rs, rc, false)
	_box(Vector3(c.x, 0.75, c.y), rs, rc, false)
	_col_boxr(Vector3(c.x, 0.6, c.y), PI / 2.0 if along_z else 0.0, Vector3.ZERO, Vector3(l, 1.2, 0.15), 0.0, 1.0)

func _picket(a: float, b: float, z: float) -> void:
	var l := b - a
	if l < 0.6:
		return
	var cnt := int(l / 0.3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.9, 0.04)
	mm.mesh = bm
	mm.instance_count = cnt
	for i in range(cnt):
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(a + (float(i) + 0.5) * l / float(cnt), 0.45, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat(Color(0.93, 0.89, 0.8))
	mmi.visibility_range_end = 110.0
	add_child(mmi)
	var rc := Color(0.85, 0.8, 0.7)
	_box(Vector3((a + b) * 0.5, 0.3, z + 0.04), Vector3(l, 0.07, 0.05), rc, false)
	_box(Vector3((a + b) * 0.5, 0.7, z + 0.04), Vector3(l, 0.07, 0.05), rc, false)
	var sb := StaticBody3D.new()
	sb.position = Vector3((a + b) * 0.5, 0.5, z)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(l, 1.0, 0.12)
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)

func _fence_line(z: float, x0: float, x1: float, gaps: Array) -> void:
	gaps.sort_custom(func(p, q): return p.x < q.x)
	var cur := x0
	for g in gaps:
		var ga: float = g.x - g.y
		var gb: float = g.x + g.y
		if gb < cur or ga > x1:
			continue
		if ga > cur:
			_picket(cur, minf(ga, x1), z)
		cur = maxf(cur, gb)
	if cur < x1:
		_picket(cur, x1, z)

func _bush(p: Vector3, r: float, seed_v: float) -> void:
	if bush_mesh == null:
		bush_mesh = SphereMesh.new()
		bush_mesh.radius = 0.5
		bush_mesh.height = 1.0
		bush_mesh.radial_segments = 10
		bush_mesh.rings = 5
		for g in [Color(0.2, 0.5, 0.2), Color(0.25, 0.58, 0.22), Color(0.17, 0.44, 0.2)]:
			bush_mats.append(_mat(g, 0.9))
	var root := Node3D.new()
	root.position = p
	add_child(root)
	for j in range(3):
		var mi := MeshInstance3D.new()
		mi.mesh = bush_mesh
		mi.material_override = bush_mats[(j + int(seed_v * 7.0)) % 3]
		mi.visibility_range_end = 85.0
		var a := seed_v * 6.0 + float(j) * 2.1
		mi.position = Vector3(cos(a) * r * 0.5, r * (0.35 + 0.1 * float(j % 2)), sin(a) * r * 0.5)
		mi.scale = Vector3.ONE * r * (1.1 - 0.15 * float(j))
		root.add_child(mi)
	if seed_v > 0.65:
		var fc := Color.from_hsv(fposmod(seed_v * 3.0, 1.0), 0.6, 0.95)
		for j in range(5):
			var f := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.07
			fm.height = 0.14
			fm.radial_segments = 6
			fm.rings = 3
			f.mesh = fm
			f.material_override = _mat(fc, 0.6)
			var b := seed_v * 9.0 + float(j) * 1.3
			f.position = Vector3(cos(b) * r * 0.75, r * (0.5 + 0.1 * float(j % 3)), sin(b) * r * 0.75)
			root.add_child(f)

func _rnd(x: float, z: float) -> float:
	return fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)

func _build_fences() -> void:
	var gn: Array = []
	var gs: Array = []
	for d in house_doors:
		var dd: Vector3 = d
		if dd.z < 0.0:
			gn.append(Vector2(dd.x, 2.2))
		else:
			gs.append(Vector2(dd.x, 2.2))
	gs.append(Vector2(-5.0, 4.5))
	var gcity := gn.duplicate()
	gcity.append(Vector2(-78.0, 3.4))
	_fence_line(10.0, -92.0, -15.0, gcity)
	_fence_line(10.0, 15.0, 52.0, gn.duplicate())
	_fence_line(30.7, -27.0, 100.0, gs.duplicate())
	for d in gn:
		var g: Vector2 = d
		_bush(Vector3(g.x - 3.1, 0.0, 8.6), 1.0 + 0.4 * _rnd(g.x, 1.0), _rnd(g.x, 2.0))
		_bush(Vector3(g.x + 3.1, 0.0, 8.6), 1.0 + 0.4 * _rnd(g.x, 3.0), _rnd(g.x, 4.0))
	for d in gs:
		var g2: Vector2 = d
		_bush(Vector3(g2.x - g2.y - 1.0, 0.0, 31.6), 1.0 + 0.4 * _rnd(g2.x, 5.0), _rnd(g2.x, 6.0))
		_bush(Vector3(g2.x + g2.y + 1.0, 0.0, 31.6), 1.0 + 0.4 * _rnd(g2.x, 7.0), _rnd(g2.x, 8.0))
	for xi in range(-88, 52, 7):
		var xf := float(xi)
		if absf(xf) < 16.0 or _rnd(xf, 9.0) < 0.35 or absf(xf + 78.0) < 5.0:
			continue
		_bush(Vector3(xf, 0.0, 8.8), 0.9 + 0.5 * _rnd(xf, 10.0), _rnd(xf, 11.0))
	for xi in range(-24, 98, 8):
		var xf2 := float(xi)
		if _rnd(xf2, 12.0) < 0.4 or absf(xf2 + 5.0) < 6.0:
			continue
		_bush(Vector3(xf2, 0.0, 31.4), 0.9 + 0.5 * _rnd(xf2, 13.0), _rnd(xf2, 14.0))

# ---------- порт ----------
func _crate(p: Vector3, s: Vector3, c: Color) -> void:
	_skin(_box(p, s, Color.WHITE), "wood", 1.5, c)

func _container(p: Vector3, along_x: bool, c: Color) -> void:
	var size := Vector3(6.0, 2.6, 2.5) if along_x else Vector3(2.5, 2.6, 6.0)
	_skin(_box(p, size, Color.WHITE), "corr", 3.0, c)

func _build_port() -> void:
	var PM := _has_pack("port")
	# дорога в порт
	_skin(_box(Vector3(-5, 0.025, 46.5), Vector3(7, 0.05, 33), Color.WHITE, false), "asphalt", 6.0)
	for k in range(6):
		_box(Vector3(-5, 0.06, 33.0 + float(k) * 5.5), Vector3(0.2, 0.02, 2.5), Color(0.95, 0.95, 0.9), false)
	for sx in [-9.5, -0.5]:
		_skin(_box(Vector3(sx, 0.03, 46.5), Vector3(2.0, 0.06, 33), Color.WHITE, false), "pave", 4.0)
	# причал
	_skin(_box(Vector3(15, 0.04, 83.5), Vector3(110, 0.08, 43), Color.WHITE, false), "concrete", 6.0)
	_box(Vector3(15, 0.2, 103.6), Vector3(110, 0.4, 1.0), Color(0.35, 0.36, 0.4), true)
	for wx in [-40.5, 70.5]:
		_box(Vector3(wx, 1.5, 83.5), Vector3(0.3, 3.0, 43), Color(0.5, 0.5, 0.5), true).visible = false
	_box(Vector3(15, 1.5, 104.2), Vector3(112, 3.0, 0.3), Color(0.5, 0.5, 0.5), true).visible = false
	# вода
	var wm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 110)
	wm.mesh = pm
	water_mat = StandardMaterial3D.new()
	water_mat.albedo_texture = _tex("water")
	water_mat.albedo_color = Color(1, 1, 1, 0.9)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.uv1_scale = Vector3(30, 11, 1)
	water_mat.roughness = 0.25
	water_mat.metallic_specular = 0.8
	wm.material_override = water_mat
	wm.position = Vector3(15, 0.03, 160)
	add_child(wm)
	# вход и вывеска
	for gx in [-9.2, -0.8]:
		_skin(_box(Vector3(gx, 3.2, 60.5), Vector3(0.5, 6.4, 0.5), Color.WHITE, false), "concrete", 3.0)
	_box(Vector3(-5, 6.5, 60.5), Vector3(10.2, 1.4, 0.4), Color(0.15, 0.3, 0.55), false)
	_label("ПОРТ", Vector3(-5, 6.5, 60.8), 110, Color(1, 0.95, 0.7), 0.012)
	if not PM:
		# склады
		var wh := [[Vector3(-27, 4.0, 72), Color(0.35, 0.5, 0.75), "СКЛАД №1"], [Vector3(-27, 4.0, 92), Color(0.75, 0.38, 0.3), "СКЛАД №2"]]
		for w in wh:
			var wp: Vector3 = w[0]
			_skin(_box(wp, Vector3(18, 8, 14), Color.WHITE), "corr", 3.0, w[1])
			var rf := MeshInstance3D.new()
			var rp := PrismMesh.new()
			rp.size = Vector3(18.8, 2.2, 14.8)
			rf.mesh = rp
			rf.material_override = _mat(Color(0.3, 0.3, 0.34))
			rf.position = wp + Vector3(0, 5.1, 0)
			add_child(rf)
			_box(wp + Vector3(9.05, -1.0, 0), Vector3(0.1, 5.0, 6.0), Color(0.22, 0.24, 0.28), false)
			_label(str(w[2]), wp + Vector3(9.6, 4.6, 0), 80, Color(1, 1, 1), 0.01)
	# контейнеры
	var cc := [Color(0.8, 0.25, 0.2), Color(0.2, 0.45, 0.75), Color(0.9, 0.7, 0.15), Color(0.25, 0.6, 0.4), Color(0.85, 0.5, 0.2), Color(0.5, 0.3, 0.65)]
	for r in range(3):
		for ci in range(6):
			var cx := 12.0 + float(ci) * 7.4
			var cz := 68.0 + float(r) * 3.2
			var col: Color = cc[(r * 2 + ci) % cc.size()]
			_container(Vector3(cx, 1.3, cz), true, col)
			if (r + ci) % 2 == 0:
				_container(Vector3(cx, 3.9, cz), true, cc[(r + ci * 3 + 1) % cc.size()])
	for r2 in range(2):
		for ci2 in range(4):
			var cx2 := 14.0 + float(ci2) * 3.2
			var cz2 := 92.0 + float(r2) * 6.6
			_container(Vector3(cx2, 1.3, cz2), false, cc[(ci2 + r2 * 2) % cc.size()])
	for k in range(5):
		_crate(Vector3(2.5 + float(k % 2) * 1.2, 0.6 + float(k / 2) * 1.2, 66.5 + float(k) * 0.3), Vector3(1.1, 1.1, 1.1), Color(0.95, 0.85, 0.75))
	if not PM:
		var barrel := CylinderMesh.new()
		barrel.top_radius = 0.4
		barrel.bottom_radius = 0.4
		barrel.height = 1.0
		barrel.radial_segments = 10
		for k2 in range(6):
			var bm := MeshInstance3D.new()
			bm.mesh = barrel
			bm.material_override = _mat(Color(0.2, 0.4, 0.7) if k2 % 2 == 0 else Color(0.75, 0.25, 0.2), 0.6)
			bm.position = Vector3(48.0 + float(k2 % 3) * 0.9, 0.5, 98.0 + float(k2 / 3) * 0.9)
			add_child(bm)
	if not PM:
		# кран
		var yc := Color(0.95, 0.75, 0.1)
		for lx in [30.0, 40.0]:
			for lz in [98.0, 102.0]:
				_box(Vector3(lx, 7.0, lz), Vector3(0.8, 14.0, 0.8), yc, true)
		_box(Vector3(35, 14.2, 100), Vector3(11, 1.0, 5), yc, false)
		_box(Vector3(35, 14.4, 109), Vector3(1.4, 1.0, 26), Color(0.8, 0.2, 0.15), false)
		_box(Vector3(35, 12.0, 106), Vector3(0.1, 4.0, 0.1), Color(0.15, 0.15, 0.15), false)
		_box(Vector3(35, 10.0, 106), Vector3(1.2, 0.8, 1.2), Color(0.85, 0.85, 0.85), false)
	# фонари
	for lp in [Vector3(-12, 0, 66), Vector3(2, 0, 80), Vector3(2, 0, 98), Vector3(60, 0, 80), Vector3(60, 0, 98), Vector3(-12, 0, 100)]:
		_box(lp + Vector3(0, 3.0, 0), Vector3(0.15, 6.0, 0.15), Color(0.25, 0.25, 0.3), false)
		_glow_box(lp + Vector3(0, 6.1, 0), Vector3(0.6, 0.3, 0.6), Color(1, 0.95, 0.65))
	for bp in range(8):
		var bo := CylinderMesh.new()
		bo.top_radius = 0.2
		bo.bottom_radius = 0.28
		bo.height = 0.7
		bo.radial_segments = 8
		var bmi := MeshInstance3D.new()
		bmi.mesh = bo
		bmi.material_override = _mat(Color(0.15, 0.15, 0.17))
		bmi.position = Vector3(-30.0 + float(bp) * 14.0, 0.6, 102.6)
		add_child(bmi)
	if not PM:
		# корабль
		ship = Node3D.new()
		ship.position = Vector3(8, 0, 126)
		add_child(ship)
		var hull := _box(Vector3(0, 1.2, 0), Vector3(14, 5.0, 46), Color(0.55, 0.12, 0.12), false)
		hull.reparent(ship, false)
		hull.position = Vector3(0, 1.2, 0)
		var parts := [[Vector3(0, 3.8, 16), Vector3(9, 5, 8), Color(0.95, 0.95, 0.95)], [Vector3(0, 7.2, 16), Vector3(6, 2.5, 6), Color(0.9, 0.9, 0.92)],
			[Vector3(0, 3.8, -12), Vector3(10, 0.4, 20), Color(0.3, 0.32, 0.36)]]
		for pt in parts:
			var nb := _box(pt[0], pt[1], pt[2], false)
			nb.reparent(ship, false)
			nb.position = pt[0]
		for ci3 in range(6):
			var cb := _box(Vector3(-2.6 + float(ci3 % 2) * 5.2, 5.4, -18.0 + float(ci3 / 2) * 6.5), Vector3(2.5, 2.6, 6.0), cc[ci3 % cc.size()], false)
			cb.reparent(ship, false)
			cb.position = Vector3(-2.6 + float(ci3 % 2) * 5.2, 5.4, -18.0 + float(ci3 / 2) * 6.5)
		var fn := CylinderMesh.new()
		fn.top_radius = 0.9
		fn.bottom_radius = 1.2
		fn.height = 3.5
		var fi := MeshInstance3D.new()
		fi.mesh = fn
		fi.material_override = _mat(Color(0.85, 0.2, 0.15))
		fi.position = Vector3(0, 10.2, 17)
		ship.add_child(fi)
	if PM:
		_port_models()
	# чайки
	for gi in range(5):
		var g := _make_bird("gull", Vector3(0, 0, 0))
		var gn2: Node3D = g["node"]
		g["a"] = randf() * TAU
		g["r"] = randf_range(14.0, 34.0)
		g["h"] = randf_range(11.0, 20.0)
		g["sp"] = randf_range(0.18, 0.32) * (1.0 if gi % 2 == 0 else -1.0)
		g["cry"] = randf_range(3.0, 9.0)
		g["c"] = Vector3(15.0 + randf_range(-8.0, 8.0), 0.0, 88.0 + randf_range(-6.0, 6.0))
		gulls.append(g)
		gn2.visible = false

func _world_update(d: float) -> void:
	world_t += d
	_amb_finish()
	if water_mat != null:
		water_mat.uv1_offset = Vector3(world_t * 0.015, world_t * 0.01, 0)
	if ship != null:
		ship.position.y = sin(world_t * 0.8) * 0.12
		ship.rotation.z = sin(world_t * 0.55) * 0.012
		ship.rotation.x = sin(world_t * 0.4) * 0.006
	if player == null:
		return
	var pp := player.global_position
	for g in gulls:
		var n: Node3D = g["node"]
		g["a"] = float(g["a"]) + float(g["sp"]) * d
		var a: float = g["a"]
		var c: Vector3 = g["c"]
		var r: float = g["r"]
		n.position = c + Vector3(cos(a) * r, float(g["h"]) + sin(world_t * 0.7 + a) * 1.2, sin(a) * r)
		var sgn := 1.0 if float(g["sp"]) > 0.0 else -1.0
		n.rotation.y = atan2(-sin(a) * sgn, cos(a) * sgn)
		var fl := sin(world_t * 5.0 + a * 3.0) * 0.45
		(g["wl"] as Node3D).rotation.z = fl
		(g["wr"] as Node3D).rotation.z = -fl
		n.visible = _flat_dist(pp, n.position) < 120.0
		g["cry"] = float(g["cry"]) - d
		if float(g["cry"]) <= 0.0:
			g["cry"] = randf_range(5.0, 13.0)
			if _flat_dist(pp, n.position) < 70.0:
				_amb_play("gull", -9.0 - _flat_dist(pp, n.position) * 0.2)
	_amb_update(d, pp)

func _amb_play(nm: String, vol: float) -> void:
	if not snd_on or amb_spot == null or not snd.has(nm):
		return
	amb_spot.stream = snd[nm]
	amb_spot.volume_db = vol
	amb_spot.play()

func _amb_update(d: float, pp: Vector3) -> void:
	if amb_pl.size() < 3:
		return
	var on := snd_on and state == "play"
	var wind: AudioStreamPlayer = amb_pl[0]
	var crowd: AudioStreamPlayer = amb_pl[1]
	var sea: AudioStreamPlayer = amb_pl[2]
	var dm := _flat_dist(pp, Vector3(-50, 0, 44))
	var qx := clampf(pp.x, -40.0, 70.0)
	var ds := _flat_dist(pp, Vector3(qx, 0, 104))
	wind.volume_db = (-26.0 + sin(world_t * 0.13) * 3.0) if on else -80.0
	crowd.volume_db = (-9.0 - maxf(0.0, dm - 12.0) * 0.9) if (on and dm < 70.0) else -80.0
	sea.volume_db = (-8.0 - maxf(0.0, ds - 6.0) * 0.5) if (on and ds < 85.0) else -80.0
	amb_car_t -= d
	if amb_car_t <= 0.0:
		amb_car_t = randf_range(14.0, 28.0)
		if pp.z > 3.0 and pp.z < 45.0 and absf(pp.x) < 95.0:
			_amb_play("car", -17.0)
	amb_horn_t -= d
	if amb_horn_t <= 0.0:
		amb_horn_t = randf_range(45.0, 90.0)
		if ds < 100.0:
			_amb_play("horn", -9.0 - ds * 0.12)

# ---------- звуки города ----------
func _lp_noise(n: int, lp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in range(n):
		y += lp * (randf_range(-1.0, 1.0) - y)
		out[i] = y
	return out

func _loopify(sig: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var m := sig.size() - n
	var o := PackedFloat32Array()
	o.resize(n)
	for i in range(n):
		if i < m:
			var u := float(i) / float(m)
			o[i] = sig[i] * sqrt(u) + sig[n + i] * sqrt(1.0 - u)
		else:
			o[i] = sig[i]
	return o

func _norm(o: PackedFloat32Array, peak: float) -> void:
	var mx := 0.0001
	for i in range(o.size()):
		mx = maxf(mx, absf(o[i]))
	var k := peak / mx
	for i in range(o.size()):
		o[i] *= k

func _amb_wind() -> PackedFloat32Array:
	var n := int(6.0 * float(SR))
	var m := int(1.0 * float(SR))
	var o := _lp_noise(n + m, 0.03)
	for i in range(n + m):
		var t := float(i) / float(SR)
		o[i] *= (0.7 + 0.3 * sin(TAU * t / 6.0) + 0.15 * sin(TAU * t / 3.0)) * 3.0
	var r := _loopify(o, n)
	_norm(r, 0.45)
	return r

func _amb_crowd() -> PackedFloat32Array:
	var n := int(4.0 * float(SR))
	var m := int(0.5 * float(SR))
	var a := _lp_noise(n + m, 0.22)
	var b := _lp_noise(n + m, 0.04)
	var o := PackedFloat32Array()
	o.resize(n + m)
	for i in range(n + m):
		var t := float(i) / float(SR)
		var am := 0.5 + 0.5 * absf(sin(TAU * t * 1.75)) * (0.65 + 0.35 * sin(TAU * t * 0.5 + 1.0))
		o[i] = (a[i] - b[i]) * am * 2.2
	var r := _loopify(o, n)
	_norm(r, 0.5)
	return r

# Море: волны накатывают и отступают, шум темнеет и светлеет вместе с волной
const SEA_R := 11025

func _amb_sea() -> PackedFloat32Array:
	var rate := float(SEA_R)
	var n := int(20.0 * rate)
	var m := int(2.0 * rate)
	var o := PackedFloat32Array()
	o.resize(n + m)
	var y1 := 0.0
	var y2 := 0.0
	var h1 := 0.0
	var rb := 0.0
	for i in range(n + m):
		var t := float(i) / rate
		var w1 := 0.5 + 0.5 * sin(TAU * t / (20.0 / 3.0) - 1.2)
		var w2 := 0.5 + 0.5 * sin(TAU * t / 10.0 + 0.7)
		var w3 := 0.5 + 0.5 * sin(TAU * t / 4.0 + 2.1)
		var e := clampf(0.5 * w1 * w1 + 0.38 * w2 * w2 + 0.12 * w3, 0.0, 1.0)
		var x := randf() * 2.0 - 1.0
		var lp := 0.07 + 0.33 * e
		y1 += lp * (x - y1)
		y2 += lp * (y1 - y2)
		var body := y2 * (1.0 / sqrt(lp)) * (0.12 + 0.88 * e)
		h1 += 0.25 * (x - h1)
		var foam := (x - h1) * e * e * 0.6
		rb += 0.03 * (x - rb)
		o[i] = body * 0.5 + foam * 0.35 + rb * 1.2
	var r := _loopify(o, n)
	_norm(r, 0.5)
	return r

func _amb_gull() -> PackedFloat32Array:
	var n := int(1.0 * float(SR))
	var o := PackedFloat32Array()
	o.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var seg := u * 3.0
		var f := 0.0
		var env := 0.0
		if seg < 1.0:
			f = lerpf(1700.0, 2500.0, seg)
			env = sin(PI * seg)
		elif seg < 2.0:
			f = lerpf(2600.0, 1900.0, seg - 1.0)
			env = sin(PI * (seg - 1.0))
		else:
			f = lerpf(2000.0, 1300.0, seg - 2.0)
			env = sin(PI * (seg - 2.0)) * 0.8
		ph += (f + sin(u * 120.0) * 90.0) / float(SR)
		o[i] = (sin(TAU * ph) + 0.4 * sin(TAU * ph * 2.0)) * 0.25 * env
	return o

func _amb_horn() -> PackedFloat32Array:
	var n := int(2.6 * float(SR))
	var o := PackedFloat32Array()
	o.resize(n)
	for i in range(n):
		var t := float(i) / float(SR)
		var u := t / 2.6
		var env := minf(1.0, t / 0.25) * clampf((2.6 - t) / 0.8, 0.0, 1.0)
		o[i] = (sin(TAU * 98.0 * t) + 0.7 * sin(TAU * 147.0 * t) + 0.4 * sin(TAU * 196.0 * t) + 0.2 * sin(TAU * 294.0 * t)) * 0.2 * env
	return o

func _amb_car() -> PackedFloat32Array:
	var n := int(3.6 * float(SR))
	var a := _lp_noise(n, 0.05)
	var o := PackedFloat32Array()
	o.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var env := pow(sin(PI * u), 2.0)
		ph += lerpf(95.0, 70.0, u) / float(SR)
		o[i] = (a[i] * 2.5 + sin(TAU * ph) * 0.25 + sin(TAU * ph * 2.0) * 0.1) * env * 0.5
	return o

func _make_chill() -> AudioStreamWAV:
	var rate := 8000
	var seg := 6.0
	var total := int(seg * 4.0 * float(rate))
	var out := PackedFloat32Array()
	out.resize(total)
	var chords := [[48, 55, 59, 64], [45, 52, 55, 60], [41, 48, 52, 57], [43, 50, 55, 59]]
	var off := int(1.5 * float(rate))
	var span := int((seg + 3.0) * float(rate))
	for ci in range(4):
		var ch: Array = chords[ci]
		var t0 := int(float(ci) * seg * float(rate))
		var notes: Array = ch.duplicate()
		notes.append(int(ch[0]) - 12)
		for ni in range(notes.size()):
			var f := _mf(float(notes[ni]))
			var amp := 0.085 if ni == 4 else 0.04
			var parts := [[1.0, 1.0], [0.28, 2.0], [0.55, 1.004]] if ni < 4 else [[1.0, 1.0]]
			for pr in parts:
				var w := TAU * f * float(pr[1]) / float(rate)
				var c2 := 2.0 * cos(w)
				var y0 := 0.0
				var y1 := sin(w)
				var pa: float = float(pr[0]) * amp
				for i in range(span):
					var u := float(i) / float(span)
					var e := 4.0 * u * (1.0 - u)
					var idx := (t0 - off + i + total) % total
					out[idx] += y1 * pa * e
					var y2 := c2 * y1 - y0
					y0 = y1
					y1 = y2
		var pat := [0, 2, 3, 2, 1, 3, 2, 1]
		for st in range(8):
			if st == 5 or st == 7:
				continue
			var pf := _mf(float(ch[pat[st]]) + 12.0)
			var plen := int(1.3 * float(rate))
			var s0 := t0 + int(float(st) * 0.75 * float(rate))
			for i in range(plen):
				var t := float(i) / float(rate)
				var v := sin(TAU * pf * t) * exp(-3.4 * t) + 0.25 * sin(TAU * pf * 2.0 * t) * exp(-7.0 * t)
				out[(s0 + i) % total] += v * 0.09 * minf(1.0, float(i) / 40.0)
	return _wav(out, rate, true)

var amb_thread: Thread

func _gen_audio() -> Dictionary:
	return {"gull": _wav(_amb_gull(), SR), "horn": _wav(_amb_horn(), SR), "car": _wav(_amb_car(), SR),
		"wind": _wav(_amb_wind(), SR, true), "crowd": _wav(_amb_crowd(), SR, true), "sea": _wav(_amb_sea(), SEA_R, true),
		"music": _make_chill()}

func _build_ambient() -> void:
	amb_spot = AudioStreamPlayer.new()
	add_child(amb_spot)
	music_pl = AudioStreamPlayer.new()
	music_pl.volume_db = -18.0
	add_child(music_pl)
	for i in range(3):
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		amb_pl.append(p)
	amb_thread = Thread.new()
	amb_thread.start(_gen_audio)

func _amb_finish() -> void:
	if amb_thread == null or amb_thread.is_alive():
		return
	var r: Dictionary = amb_thread.wait_to_finish()
	amb_thread = null
	for k in ["gull", "horn", "car"]:
		snd[k] = r[k]
	var names := ["wind", "crowd", "sea"]
	for i in range(3):
		(amb_pl[i] as AudioStreamPlayer).stream = r[names[i]]
		(amb_pl[i] as AudioStreamPlayer).play()
	music_pl.stream = r["music"]
	music_pl.play()

# ---------------- ввод ----------------
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			_on_press(e.index, e.position)
		else:
			if e.index == brake_id:
				brake_id = -1
			if e.index == stick_id:
				stick_id = -1
				stick_vec = Vector2.ZERO
			if e.index == look_id:
				look_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == stick_id:
			stick_pos = d.position
			var v := (stick_pos - stick_origin) / STICK_R
			stick_vec = v.limit_length(1.0)
		elif d.index == look_id:
			yaw -= d.relative.x * 0.005
			pitch = clampf(pitch - d.relative.y * 0.005, -1.2, 0.9 if aiming else 0.4)

func _on_press(idx: int, p: Vector2) -> void:
	if state == "select":
		for i in range(2):
			if _sel_rect(i).has_point(p):
				_spawn_model("boy" if i == 0 else "girl")
				state = "play"
		return
	if popup:
		if _btn_claim().has_point(p):
			coins += popup_reward
			popup = false
			_sfx("good")
			_save()
		return
	if dlg.size() > 0:
		if _btn_dlg().has_point(p):
			_sfx("blip")
			_dlg_next()
		return
	if panel == "house":
		_panel_press(p)
		return
	if panel == "shop":
		_shop_press(p)
		return
	if panel == "mem":
		if _pr_close().has_point(p) or not _pr().has_point(p):
			panel = ""
		return
	if _btn_snd().has_point(p):
		snd_on = not snd_on
		_snd_apply()
		_save()
		_sfx("click")
		return
	if _btn_menu().has_point(p):
		menu_open = not menu_open
		_sfx("click")
		return
	if menu_open and _btn_house().has_point(p):
		panel = "house"
		menu_open = false
		return
	if menu_open and _btn_mem().has_point(p):
		panel = "mem"
		menu_open = false
		return
	if menu_open and _btn_tp().has_point(p):
		var dest: Array = TP[tp_i % TP.size()]
		_teleport(dest[1])
		tp_i += 1
		menu_open = false
		return
	if _btn_swap().has_point(p):
		if story >= 23 and shop_id != "":
			_switch_hero()
		else:
			state = "select"
		return
	if act_id != "" and p.distance_to(_btn_act()) < 70:
		_sfx("click")
		_act_press()
		return
	if not skating and p.distance_to(_btn_sling()) < 60:
		_toggle_aim()
		return
	if aiming and (p.distance_to(_btn_hit()) < 75 or p.distance_to(_btn_fire2()) < 75):
		_fire()
		return
	if aiming and p.distance_to(_btn_ammo()) < 60:
		use_balls = not use_balls
		_sfx("click")
		return
	if skating and p.distance_to(_btn_brake()) < 75:
		brake_id = idx
		return
	if skating and p.distance_to(_btn_trick()) < 75:
		_do_trick()
		return
	if p.distance_to(_btn_jump()) < 85:
		_do_jump()
		return
	if p.distance_to(_btn_board()) < 75:
		_toggle_skate()
		return
	if p.distance_to(_btn_hit()) < 75:
		_do_hit()
		return
	if p.x < _vs().x * 0.5 and stick_id == -1:
		stick_id = idx
		stick_origin = p
		stick_pos = p
		stick_vec = Vector2.ZERO
	elif look_id == -1:
		look_id = idx

func _toggle_skate() -> void:
	aiming = false
	skating = not skating
	skate_speed = 0.0
	brake_id = -1
	_reset_trick()
	player.floor_stop_on_slope = not skating
	player.floor_max_angle = deg_to_rad(88.0 if skating else 50.0)
	player.floor_snap_length = 0.6 if skating else 0.1
	if board != null:
		board.visible = skating
	mount_t = 0.8 if skating else 0.0
	push_t = 0.0
	push_cd = 2.5
	boost = 0.0
	cur_anim = ""

func _do_jump() -> void:
	if player.is_on_floor():
		vel.y = JUMP_V * (1.15 if skating else 1.0)
		_sfx("jump")
		_play("jump_start")

func _do_hit() -> void:
	if skating or punch_t > 0.0:
		return
	punch_n += 1
	var is_p := punch_n % 2 == 1
	var vn := "mx_punch%d" % ((punch_n / 2) % 4) if is_p else "mx_kick%d" % ((punch_n / 2) % 4)
	cur_anim = ""
	if anim != null and anim.has_animation(vn):
		var al := anim.get_animation(vn).length
		var sp := clampf(al / 1.0, 1.0, 1.6)
		_play(vn)
		anim.speed_scale = sp
		punch_t = al / sp
	elif is_p:
		punch_t = 0.5
		_play("punch")
	else:
		punch_t = 0.7
		_play("kick")
	_fight_hit()

# ---------------- игровой цикл ----------------
func _physics_process(d: float) -> void:
	if state != "play" or model == null:
		return
	_proj_update(d)
	if dlg.size() > 0:
		stick_vec = Vector2.ZERO
		stick_id = -1
	var mag := stick_vec.length()
	if skating and mount_t > 0.0:
		mount_t = maxf(0.0, mount_t - d)
		mag = 0.0
	var dir := Vector3(stick_vec.x, 0, stick_vec.y).rotated(Vector3.UP, yaw)
	var on_floor := player.is_on_floor()
	if not skating:
		var tgt := (RUN if mag > 0.9 else WALK) * minf(mag * 1.2, 1.0)
		if punch_t > 0.0:
			tgt *= 0.25
		vel.x = move_toward(vel.x, dir.x * tgt, 45.0 * d)
		vel.z = move_toward(vel.z, dir.z * tgt, 45.0 * d)
		if mag > 0.1 and punch_t <= 0.0 and not aiming:
			heading = lerp_angle(heading, atan2(dir.x, dir.z), minf(1.0, 14.0 * d))
	else:
		if on_floor:
			var n := player.get_floor_normal()
			var hv := Vector3(vel.x, 0, vel.z)
			if mag > 0.15:
				heading = lerp_angle(heading, atan2(dir.x, dir.z), minf(1.0, 3.0 * d))
			elif hv.length() > 1.5:
				heading = lerp_angle(heading, atan2(hv.x, hv.z), minf(1.0, 4.0 * d))
			var fwd := Vector3(sin(heading), 0, cos(heading))
			var along := hv.dot(fwd)
			var lat := hv - fwd * along
			lat = lat.move_toward(Vector3.ZERO, 14.0 * d)
			var tspd := _smax() * mag * (0.8 + 0.2 * boost)
			if mag > 0.15:
				if along < tspd:
					along = move_toward(along, tspd, 6.0 * d)
				else:
					along = move_toward(along, tspd, 0.7 * d)
			else:
				along = move_toward(along, 0.0, 1.2 * d)
			if brake_id != -1 or dlg.size() > 0:
				along = move_toward(along, 0.0, 18.0 * d)
				lat = lat.move_toward(Vector3.ZERO, 18.0 * d)
			hv = fwd * along + lat
			vel.x = hv.x
			vel.z = hv.z
			if n.y > 0.99:
				if vel.y <= 0.0:
					vel.y = -1.0 if hv.length() > 0.8 else 0.0
			else:
				var g := Vector3(0, -15.0, 0)
				vel += (g - n * g.dot(n)) * d
		else:
			vel.y -= GRAVITY * d
			if mag > 0.15:
				var hv2 := Vector3(vel.x, 0, vel.z)
				var want := dir * minf(_smax() * mag, 8.0)
				if hv2.length() < want.length():
					hv2 = hv2.move_toward(want, 20.0 * d)
					vel.x = hv2.x
					vel.z = hv2.z
	if not skating:
		if not on_floor:
			vel.y -= GRAVITY * d
		elif vel.y < 0.0:
			vel.y = -1.0
	player.velocity = vel
	player.move_and_slide()
	vel = player.velocity
	prev_pos = cur_pos
	cur_pos = player.global_position
	if skating:
		skate_speed = Vector2(vel.x, vel.z).length()
		boost = maxf(0.0, boost - d / 3.5)
		if player.is_on_floor() and mag > 0.15 and mount_t <= 0.0 and not trick_active:
			if push_t > 0.0:
				push_t = maxf(0.0, push_t - d)
			elif skate_speed > 3.0 and skate_speed >= _smax() * mag * 0.7:
				push_cd -= d
				if push_cd <= 0.0:
					push_t = 1.1
					_sfx("push")
					push_cd = randf_range(3.0, 5.0)
					boost = 1.0
		else:
			push_t = 0.0
	if skating and player.is_on_floor():
		stats["dist"] = float(stats["dist"]) + Vector2(vel.x, vel.z).length() * d
	if player.is_on_floor() and not was_on_floor:
		land_t = 0.25
		_on_land()
	was_on_floor = player.is_on_floor()
	if player.position.y < -20.0:
		player.position = Vector3(0, 0.5, 6)
		vel = Vector3.ZERO
		prev_pos = player.position
		cur_pos = player.position
	# анимация
	punch_t = maxf(0.0, punch_t - d)
	land_t = maxf(0.0, land_t - d)
	var hs := Vector2(vel.x, vel.z).length()
	if punch_t > 0.0:
		pass
	elif not player.is_on_floor():
		if vel.y > 0.5:
			_play("jump_start")
		else:
			_play("fall")
	elif land_t > 0.0 and not skating:
		_play("land")
	elif skating:
		if mount_t > 0.0:
			_play("skate_mount")
		elif push_t > 0.0:
			_play("skate_kick")
		elif mag > 0.25 and skate_speed < _smax() * mag * 0.7:
			_play("skate_push")
		elif mag <= 0.25 and skate_speed < 1.2:
			_play("skate_stand")
		else:
			_play("skate_ride")
	elif hs > 5.6:
		_play("run")
		anim.speed_scale = clampf(hs / 5.5, 0.8, 1.5)
	elif hs > 3.6:
		_play("jog" if anim.has_animation("jog") else "run")
		anim.speed_scale = clampf(hs / 4.1, 0.8, 1.4)
	elif hs > 0.5:
		_play("walk")
		anim.speed_scale = 1.0
	else:
		var fs := (story == 15 or _roof_fight()) and spar != null and dlg.size() == 0 and anim.has_animation("fight_idle")
		_play("fight_idle" if fs else "idle")
		anim.speed_scale = 1.0

var ft_max := 0.0
var ft_show := 0.0
var ft_acc := 0.0

func _process(d: float) -> void:
	_save_tick(d)
	ft_max = maxf(ft_max, d)
	ft_acc += d
	if ft_acc >= 5.0:
		ft_show = ft_max
		ft_max = 0.0
		ft_acc = 0.0
	toast_t = maxf(0.0, toast_t - d)
	_roll_update()
	for i in range(coin_nodes.size()):
		var c: Node3D = coin_nodes[i]
		if c.visible:
			c.rotation.y += 2.5 * d
			if state == "play" and player != null and c.global_position.distance_to(player.global_position + Vector3(0, 0.9, 0)) < 1.1:
				c.visible = false
				coin_respawn[i] = 45.0
				_sfx("coin")
				coins += 10
				stats["coins_got"] = int(stats["coins_got"]) + 1
				_save()
		else:
			coin_respawn[i] = float(coin_respawn[i]) - d
			if float(coin_respawn[i]) <= 0.0:
				c.visible = true
	if state == "play":
		if int(stats["park"]) == 0 and _in_park():
			stats["park"] = 1
		_check_quest()
		_story_process(d)
		_npcs_update(d)
		_stones_update(d)
		_birds_update(d)
		_fight_update(d)
		_world_update(d)
		_act_update()
	mini.visible = state == "play"
	mini.position = Vector2(_vs().x - MM_SIZE - 20, 84)
	mini.queue_redraw()
	if player == null or model == null:
		return
	if aiming:
		heading = lerp_angle(heading, yaw + PI, minf(1.0, 14.0 * d))
	vis_h = lerp_angle(vis_h, heading, minf(1.0, 18.0 * d))
	_sling_update(d)
	var tgt_up := player.get_floor_normal() if (skating and player.is_on_floor()) else Vector3.UP
	vis_up = vis_up.lerp(tgt_up, minf(1.0, 12.0 * d)).normalized()
	var vf := Vector3(sin(vis_h), 0, cos(vis_h))
	var vz := (vf - vis_up * vf.dot(vis_up)).normalized()
	var vx := vis_up.cross(vz).normalized()
	visual.basis = Basis(vx, vis_up, vz)
	var lift := SKATE_LIFT if skating else 0.0
	var lk := 7.0 if mount_t > 0.0 else 15.0
	model.position.y = lerpf(model.position.y, MODEL_SCALE + lift, minf(1.0, lk * d))
	model.position.x = lerpf(model.position.x, 0.25 if skating else 0.0, minf(1.0, lk * d))
	model.position.z = lerpf(model.position.z, 0.0 if skating else 0.0, minf(1.0, 15.0 * d))
	if board != null and skating:
		if trick_active:
			trick_t = maxf(0.0, trick_t - d)
			var pr := (1.0 - trick_t / trick_dur) * TAU
			board.rotation = Vector3.ZERO
			match str(trick_def["id"]):
				"kickflip":
					board.rotation.z = pr
				"heelflip":
					board.rotation.z = -pr
				"shuvit":
					board.rotation.y = pr
				"flip360":
					board.rotation.z = pr
					board.rotation.y = pr
			if trick_t <= 0.0:
				trick_active = false
				trick_pending = int(trick_def["pts"])
				board.rotation = Vector3.ZERO
		else:
			board.rotation = Vector3.ZERO
	var cam_tp := Vector3(0.0, -0.05, 0.0) if aiming else Vector3(0, 0, 3.4 if skating else 2.7)
	cam.position = cam.position.lerp(cam_tp, minf(1.0, 10.0 * d))
	cam.fov = lerpf(cam.fov, 62.0 if aiming else 70.0, minf(1.0, 10.0 * d))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	var ip: Vector3 = prev_pos.lerp(cur_pos, Engine.get_physics_interpolation_fraction())
	visual.global_position = ip
	var target: Vector3 = ip + Vector3(0, 1.7, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, minf(1.0, 12.0 * d))
	hud.queue_redraw()
