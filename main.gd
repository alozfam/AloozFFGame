extends Node3D

const SPEED = 6.0
const STICK_RADIUS = 110.0
const FIRE_DELAY = 0.25

var player: CharacterBody3D
var pivot: Node3D
var camera: Camera3D
var info: Label
var fire_button: Panel
var move_id = -1
var look_id = -1
var fire_id = -1
var move_start = Vector2.ZERO
var move_dir = Vector2.ZERO
var cooldown = 0.0
var kills = 0

func _ready():
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.8, 0.9)
	env.fog_density = 0.008
	var world = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	make_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60), Color(0.35, 0.55, 0.3))
	for side in [-30.0, 30.0]:
		make_box(Vector3(side, 1.5, 0), Vector3(1, 3, 60), Color.DIM_GRAY)
		make_box(Vector3(0, 1.5, side), Vector3(60, 3, 1), Color.DIM_GRAY)
	for p in [Vector3(-8, 1, -6), Vector3(9, 1, -12), Vector3(14, 1, 8), Vector3(-15, 1, 10), Vector3(3, 1, -20)]:
		make_house(p)
	for i in 30:
		var a = i * TAU / 30.0
		make_tree(Vector3(cos(a), 0, sin(a)) * (23.0 + (i % 3) * 2.0))
	for p in [Vector3(0, 1, -12), Vector3(-12, 1, -15), Vector3(16, 1, -5), Vector3(-18, 1, 0), Vector3(10, 1, 18)]:
		var target = make_box(p, Vector3(1, 2, 1), Color.RED)
		target.set_meta("hp", 3)
		target.get_child(0).visible = false
		make_human(target, Color(0.75, 0.15, 0.12))
	make_player()
	make_ui()

func make_box(pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body = StaticBody3D.new()
	body.position = pos
	var mesh = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	mesh.mesh = box
	body.add_child(mesh)
	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body

func make_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1, 5)
	make_human(player, Color(0.15, 0.3, 0.6))
	var col = CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	player.add_child(col)
	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.2, 0)
	player.add_child(pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0.9, 0.4, 4)
	pivot.add_child(camera)
	add_child(player)

func make_ui():
	var ui = CanvasLayer.new()
	add_child(ui)
	info = Label.new()
	info.position = Vector2(40, 30)
	info.add_theme_font_size_override("font_size", 28)
	ui.add_child(info)
	var cross = Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 40)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ui.add_child(cross)
	fire_button = Panel.new()
	fire_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire_button.offset_left = -240
	fire_button.offset_top = -240
	fire_button.offset_right = -80
	fire_button.offset_bottom = -80
	ui.add_child(fire_button)
	var text = Label.new()
	text.text = "FIRE"
	text.add_theme_font_size_override("font_size", 36)
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	fire_button.add_child(text)

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			if fire_button.get_global_rect().has_point(event.position):
				fire_id = event.index
			elif event.position.x < get_viewport().get_visible_rect().size.x / 2:
				move_id = event.index
				move_start = event.position
			else:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				move_dir = Vector2.ZERO
			if event.index == look_id:
				look_id = -1
			if event.index == fire_id:
				fire_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_dir = ((event.position - move_start) / STICK_RADIUS).limit_length(1.0)
		elif event.index == look_id or event.index == fire_id:
			player.rotate_y(-event.relative.x * 0.005)
			pivot.rotation.x = clamp(pivot.rotation.x - event.relative.y * 0.004, -0.8, 0.5)

func _physics_process(delta):
	var dir = player.transform.basis * Vector3(move_dir.x, 0, move_dir.y)
	player.velocity.x = dir.x * SPEED
	player.velocity.z = dir.z * SPEED
	player.velocity.y -= 20.0 * delta
	player.move_and_slide()
	cooldown -= delta
	if fire_id != -1 and cooldown <= 0.0:
		shoot()
	info.text = "Kill: %d/5    FPS: %d" % [kills, Engine.get_frames_per_second()]

func shoot():
	cooldown = FIRE_DELAY
	var from = camera.global_position
	var to = from - camera.global_transform.basis.z * 100.0
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider.has_meta("hp"):
		var hp = hit.collider.get_meta("hp") - 1
		hit.collider.set_meta("hp", hp)
		if hp == 0:
			kills += 1
			hit.collider.queue_free()

func part(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, color: Color):
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)

func block(size: Vector3) -> BoxMesh:
	var mesh = BoxMesh.new()
	mesh.size = size
	return mesh

func make_human(parent: Node3D, shirt: Color):
	var skin = Color(0.85, 0.65, 0.5)
	var head = SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	part(parent, head, Vector3(0, 0.72, 0), skin)
	part(parent, block(Vector3(0.55, 0.7, 0.3)), Vector3(0, 0.15, 0), shirt)
	for x in [-0.15, 0.15]:
		part(parent, block(Vector3(0.22, 0.8, 0.24)), Vector3(x, -0.6, 0), Color(0.2, 0.2, 0.22))
	for x in [-0.38, 0.38]:
		part(parent, block(Vector3(0.16, 0.65, 0.18)), Vector3(x, 0.15, 0), shirt)
	part(parent, block(Vector3(0.1, 0.16, 0.9)), Vector3(0.38, 0.0, -0.4), Color(0.08, 0.08, 0.08))

func make_house(pos: Vector3):
	make_box(pos + Vector3(0, 0.5, 0), Vector3(5, 3, 4), Color(0.85, 0.75, 0.6))
	var roof = PrismMesh.new()
	roof.size = Vector3(5.6, 1.6, 4.6)
	part(self, roof, pos + Vector3(0, 2.8, 0), Color(0.65, 0.25, 0.2))
	part(self, block(Vector3(1, 1.8, 0.1)), pos + Vector3(0, -0.1, 2.03), Color(0.35, 0.2, 0.1))

func make_tree(pos: Vector3):
	make_box(pos + Vector3(0, 1, 0), Vector3(0.5, 2, 0.5), Color(0.4, 0.28, 0.16))
	var leaves = CylinderMesh.new()
	leaves.top_radius = 0.0
	leaves.bottom_radius = 1.6
	leaves.height = 3.0
	leaves.radial_segments = 8
	part(self, leaves, pos + Vector3(0, 3.2, 0), Color(0.15, 0.4, 0.18))
