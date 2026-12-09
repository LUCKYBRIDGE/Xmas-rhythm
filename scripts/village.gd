extends Node3D

const Chart = preload("res://scripts/rhythm_chart.gd")
const Grades = preload("res://scripts/delivery_grade.gd")
const TRAVEL_PER_BEAT := 2.65
const DELIVERY_DEPTH := 0.55
const NEAR_LIMIT := 7.3
const FAR_LIMIT := -49.0
const HOUSE_PROFILES := [Vector3(1.00, 1.08, 39.0), Vector3(0.88, 1.39, 45.0), Vector3(1.17, 0.88, 30.0)]

var houses: Dictionary = {}
var landing_grades: Dictionary = {}
var trees: Array[Node3D] = []
var camera: Camera3D
var atmosphere: Environment
var moon: DirectionalLight3D
var light_mood := INF
var chart: Chart
var current_target: int = -1
var last_target: int = -1
var palette: Dictionary = {}
var shutters: Array[Material] = []
var snow_material: Material
var bark: Material
var unit_box := BoxMesh.new()

func _ready() -> void:
	unit_box.size = Vector3.ONE
	palette["snow"] = material(Color("#dbe1fa"))
	palette["shade_snow"] = material(Color("#a2b1d5"))
	palette["wood"] = material(Color("#423047"))
	palette["trim"] = material(Color("#b18972"))
	palette["roof"] = material(Color("#50384f"))
	palette["mortar"] = material(Color("#d6aa9c"))
	palette["brick"] = material(Color("#8f5256"))
	palette["leaf"] = material(Color("#164750"))
	palette["wreath"] = material(Color("#3a6e52"))
	palette["berry"] = material(Color("#b14c62"))
	palette["dark"] = material(Color("#211d36"))
	snow_material = palette["snow"]
	bark = palette["wood"]
	shutters = [material(Color("#476f7e")), material(Color("#945269")), material(Color("#947254")), material(Color("#547264"))]

	var environment := WorldEnvironment.new()
	atmosphere = Environment.new()
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#a5afd7")
	atmosphere.ambient_light_energy = 0.88
	environment.environment = atmosphere
	add_child(environment)

	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38.0, -35.0, 0)
	moon.light_color = Color("#e3e1ff")
	moon.light_energy = 0.77
	add_child(moon)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-26.0, 150.0, 0)
	fill.light_color = Color("#ffcaba")
	fill.light_energy = 0.25
	add_child(fill)

	camera = Camera3D.new()
	camera.position = Vector3(0, 9.0, 16.0)
	camera.fov = 43.0
	camera.far = 105.0
	add_child(camera)
	camera.look_at(Vector3(0, 1.94, -8.0))
	camera.make_current()

	var random := RandomNumberGenerator.new()
	random.seed = 1983
	for i in range(24):
		var tree := make_tree()
		tree.scale *= random.randf_range(0.65, 1.5)
		tree.position.x = (-1 if i % 2 == 0 else 1) * random.randf_range(4.8, 8.9)
		tree.rotation.y = random.randf_range(0, TAU)
		trees.append(tree)

func update_lighting(mood: float) -> void:
	if is_equal_approx(light_mood, mood):
		return
	light_mood = mood
	var warm := maxf(0.0, mood)
	var cold := maxf(0.0, -mood)
	atmosphere.ambient_light_color = Color("#a5afd7").lerp(Color("#f3cdb7"), warm).lerp(Color("#8492ba"), cold)
	atmosphere.ambient_light_energy = 0.88 + warm * 0.28 - cold * 0.24
	moon.light_color = Color("#e3e1ff").lerp(Color("#fff0d0"), warm).lerp(Color("#a8b3cd"), cold)
	moon.light_energy = 0.77 + warm * 0.25 - cold * 0.23

func configure(song: Chart) -> void:
	chart = song
	for house in houses.values():
		remove_child(house["node"])
		house["node"].queue_free()
	houses.clear()
	landing_grades.clear()
	last_target = -1
	current_target = -1
	update_time(-chart.intro_seconds, -1)

func update_time(seconds: float, target_id: int) -> void:
	var beat := seconds / chart.beat_seconds if chart != null else 0.0
	for i in range(trees.size()):
		trees[i].position.z = 8.0 - fposmod(i * 2.24 - beat * TRAVEL_PER_BEAT, 54.0)

	if chart == null:
		return
	var nearest := seconds + (DELIVERY_DEPTH - NEAR_LIMIT) / TRAVEL_PER_BEAT * chart.beat_seconds
	var first := first_house_after(nearest)
	var farthest := seconds + (DELIVERY_DEPTH - FAR_LIMIT) / TRAVEL_PER_BEAT * chart.beat_seconds
	var visible_houses: Dictionary = {}
	for index in range(first, chart.notes.size()):
		var note := chart.notes[index]
		if note.start >= farthest:
			break
		if note.finish >= farthest or note.finish <= nearest:
			continue
		if not houses.has(note.id):
			houses[note.id] = make_house(note)
			refresh_house(note.id)
		var building: Node3D = houses[note.id]["node"]
		building.position.z = DELIVERY_DEPTH - (note.finish - seconds) / chart.beat_seconds * TRAVEL_PER_BEAT
		visible_houses[note.id] = true
	for id in houses.keys():
		if not visible_houses.has(id):
			var building: Node3D = houses[id]["node"]
			remove_child(building)
			building.queue_free()
			houses.erase(id)

	if target_id != current_target:
		last_target = current_target
		current_target = target_id
		refresh_house(last_target)
		refresh_house(current_target)

func first_house_after(time: float) -> int:
	var low := 0
	var high := chart.notes.size()
	while low < high:
		@warning_ignore("integer_division")
		var middle := (low + high) / 2
		# Notes are ordered by start; a note can only be gone once even the longest one would be.
		if chart.notes[middle].start + chart.longest_note <= time:
			low = middle + 1
		else:
			high = middle
	return low

func refresh_house(id: int) -> void:
	if not houses.has(id):
		return
	var house: Dictionary = houses[id]
	var pulse: Tween = house.get("pulse")
	if pulse != null:
		pulse.kill()
	var grade: String = landing_grades.get(id, "")
	var light: StandardMaterial3D = house["window"]
	if Grades.delivered(grade):
		var rank: int = Grades.FEEDBACK[grade]["rank"]
		light.albedo_color = Color("#efb274").lerp(Color("#fff0bb"), rank / 4.0)
		light.emission_energy_multiplier = 0.35 + rank * 0.15
	elif grade in ["bad", "miss"]:
		light.albedo_color = Color("#977664")
		light.emission_energy_multiplier = 0.11
	else:
		light.albedo_color = Color("#d6a377") if id == current_target else Color("#bc8d75")
		light.emission_energy_multiplier = 0.31 if id == current_target else 0.16
	house["rim"].visible = grade.is_empty() and id == current_target

func mark_landing(id: int, grade: String, fever := false) -> void:
	landing_grades[id] = grade
	refresh_house(id)
	if not houses.has(id) or not Grades.delivered(grade):
		return
	var house: Dictionary = houses[id]
	var light: StandardMaterial3D = house["window"]
	var steady := light.emission_energy_multiplier
	light.emission_energy_multiplier = 0.66 + int(Grades.FEEDBACK[grade]["rank"]) * 0.44 + (0.68 if fever else 0.0)
	var pulse: Tween = house["node"].create_tween()
	pulse.tween_property(light, "emission_energy_multiplier", steady, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	house["pulse"] = pulse

func reset_lights(result_history: Dictionary) -> void:
	current_target = -1
	last_target = -1
	landing_grades.clear()
	for id in result_history:
		landing_grades[id] = result_history[id]["grade"]
	for id in houses:
		refresh_house(id)

func target_point(id: int, grade: String, drawing_size: Vector2) -> Vector2:
	if not houses.has(id):
		return Vector2(drawing_size.x * 0.5, drawing_size.y * 0.81)
	var house: Dictionary = houses[id]
	var point: Node3D = house["chimney"]
	match grade:
		"okay": point = house["rim_point"]
		"bad": point = house["snow_point"]
	return project_point(point, drawing_size)

func window_point(id: int, drawing_size: Vector2) -> Vector2:
	if not houses.has(id):
		return Vector2(drawing_size.x * 0.5, drawing_size.y * 0.81)
	return project_point(houses[id]["welcome"], drawing_size)

func project_point(point: Node3D, drawing_size: Vector2) -> Vector2:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return Vector2(drawing_size.x * 0.5, drawing_size.y * 0.81)
	return camera.unproject_position(point.global_position) * drawing_size / viewport_size

func make_house(note: Chart.Entry) -> Dictionary:
	var home := Node3D.new()
	home.position.x = -2.08 if note.lane == 0 else 2.08
	home.position.x += sin(note.id * 2.6) * 0.12
	home.scale = Vector3.ONE * 0.65
	home.rotation.y = deg_to_rad(8.0 if note.lane == 0 else -8.0) + sin(note.id) * 0.08
	add_child(home)

	var form := note.id % HOUSE_PROFILES.size()
	var profile: Vector3 = HOUSE_PROFILES[form]
	var width := minf((1.48 + note.ticks * 0.17) * profile.x, 3.13)
	var height := profile.y + sin(note.id * 1.4) * 0.05
	var depth := 1.23 + note.ticks * 0.10
	var front := depth * 0.5
	var roof_angle := deg_to_rad(profile.z)
	var half_width := width * 0.60
	var slant := half_width / cos(roof_angle)
	var ridge := height + tan(roof_angle) * half_width
	var wall: Material = shutters[note.id % shutters.size()]
	var window := material(Color("#c5a078"))
	window.emission_enabled = true
	window.emission = Color("#ec873b")
	window.emission_energy_multiplier = 0.17

	box(home, Vector3(0, height * 0.5, 0), Vector3(width, height, depth), wall)
	box(home, Vector3(0, 0.085, 0), Vector3(width * 1.045, 0.19, depth * 1.05), palette["brick"])
	gable(home, width, height, ridge - 0.05, front, wall)
	for side in [-1, 1]:
		var siding := box(home, Vector3(side * half_width * 0.5, (ridge + height) * 0.5, 0), Vector3(slant, 0.16, depth + 0.29), palette["roof"])
		siding.rotation.z = -side * roof_angle
		var snow := box(home, siding.position + Vector3(0, 0.08, 0), Vector3(slant + 0.055, 0.13, depth + 0.31), snow_material)
		snow.rotation.z = siding.rotation.z
		box(home, Vector3(side * width * 0.478, height * 0.51, front + 0.018), Vector3(0.062, height, 0.051), palette["wood"])
		for i in range(4):
			var eave := box(home, Vector3(side * (0.13 + i * 0.17) * half_width, ridge - (0.16 + i * 0.15) * (ridge - height), front + 0.142),
				Vector3(0.20, 0.034, 0.035), palette["shade_snow"])
			eave.rotation.z = -side * roof_angle
		make_window(home, Vector3(side * width * 0.319, height * 0.58, front), window, minf(width * 0.20, 0.49), 0.39)

	make_window(home, Vector3(0.0, height + (ridge-height) * 0.41, front), window, 0.34, 0.30)
	box(home, Vector3(0, 0.365, front + 0.018), Vector3(0.40, 0.69, 0.068), palette["trim"])
	box(home, Vector3(0, 0.365, front + 0.062), Vector3(0.34, 0.62, 0.023), palette["wood"])
	box(home, Vector3(0.0, 0.731, front + 0.115), Vector3(0.51, 0.056, 0.27), snow_material)
	box(home, Vector3(0.115, 0.32, front + 0.086), Vector3(0.03, 0.03, 0.025), palette["trim"])
	if form == 1:
		box(home, Vector3(0.0, height * 0.88, front + 0.035), Vector3(width, 0.07, 0.09), palette["trim"])
	elif form == 2:
		for side in [-1, 1]:
			box(home, Vector3(side * width * 0.29, 0.14, front + 0.12), Vector3(width * 0.23, 0.13, 0.22), palette["trim"])
		box(home, Vector3(0, height * 0.92, front + 0.18), Vector3(width * 0.87, 0.07, 0.38), snow_material)
	var wreath := TorusMesh.new()
	wreath.inner_radius = 0.064
	wreath.outer_radius = 0.101
	wreath.rings = 12
	wreath.ring_segments = 8
	var wreath_node := mesh(home, wreath, Vector3(0, 0.51, front + 0.087), palette["wreath"])
	wreath_node.rotation.x = PI * 0.5
	box(home, Vector3(0.0, 0.443, front + 0.108), Vector3(0.06, 0.035, 0.025), palette["berry"])

	var chimney_x := width * 0.29
	var chimney_y := ridge - 0.08
	var chimney_z := front * 0.41
	box(home, Vector3(chimney_x, chimney_y, chimney_z), Vector3(0.35, 0.71, 0.35), palette["brick"])
	for i in range(4):
		box(home, Vector3(chimney_x, chimney_y - 0.28 + i * 0.16, chimney_z + 0.178), Vector3(0.35, 0.013, 0.014), palette["mortar"])
	box(home, Vector3(chimney_x, chimney_y + 0.34, chimney_z), Vector3(0.44, 0.085, 0.43), snow_material)
	box(home, Vector3(chimney_x, chimney_y + 0.385, chimney_z), Vector3(0.27, 0.009, 0.26), palette["dark"])
	var landing := point(home, Vector3(chimney_x, chimney_y + 0.395, chimney_z))
	var rim_point := point(home, Vector3(chimney_x + 0.16, chimney_y + 0.395, chimney_z + 0.12))
	var lo := palette["trim"].duplicate() as StandardMaterial3D
	lo.emission_enabled = true
	lo.emission = Color("#ffbd65")
	lo.emission_energy_multiplier = 0.83
	var rim := box(home, Vector3(chimney_x, chimney_y + 0.35, chimney_z), Vector3(0.45, 0.031, 0.44), lo)
	rim.visible = false
	var snow_point := point(home, Vector3(-width * 0.50, 0.32, front + 0.49))
	var welcome := point(home, Vector3(0.0, height * 0.80, front + 0.11))

	var ground := CylinderMesh.new()
	ground.top_radius = 1.0
	ground.bottom_radius = 1.0
	ground.height = 0.12
	ground.radial_segments = 18
	var ground_node := mesh(home, ground, Vector3(0, -0.024, 0), palette["shade_snow"])
	ground_node.scale = Vector3(width * 0.73, 1.0, depth * 0.81 + 0.25)
	box(home, Vector3(0, 0.040, front + 0.27), Vector3(0.53, 0.075, 0.55), snow_material)
	batch_boxes(home, rim)
	return {"node": home, "chimney": landing, "rim_point": rim_point, "snow_point": snow_point,
		"window": window, "welcome": welcome, "rim": rim}

func batch_boxes(home: Node3D, rim: MeshInstance3D) -> void:
	var batches: Dictionary = {}
	for child in home.get_children():
		if child is not MeshInstance3D or child == rim or child.mesh != unit_box:
			continue
		var surface: Material = child.material_override
		var transforms: Array = batches.get(surface, [])
		transforms.append(child.transform)
		batches[surface] = transforms
		child.free()

	for surface in batches:
		var transforms: Array = batches[surface]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = unit_box
		instances.instance_count = transforms.size()
		for i in range(transforms.size()):
			instances.set_instance_transform(i, transforms[i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = instances
		batch.material_override = surface
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		home.add_child(batch)

func gable(parent: Node3D, width: float, height: float, ridge: float, front: float, surface: Material) -> void:
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [-front, front]:
		var top := Vector3(0, ridge, z)
		var left := Vector3(-width * 0.5, height, z)
		var right := Vector3(width * 0.5, height, z)
		for v in ([left, top, right] if z > 0 else [right, top, left]):
			mesh_builder.add_vertex(v)
	mesh_builder.generate_normals()
	mesh(parent, mesh_builder.commit(), Vector3.ZERO, surface)

func make_window(parent: Node3D, where: Vector3, glow: Material, w: float, h: float) -> void:
	box(parent, where + Vector3(0, 0, 0.018), Vector3(w + 0.095, h + 0.09, 0.055), palette["wood"])
	box(parent, where + Vector3(0, 0, 0.052), Vector3(w, h, 0.016), glow)
	box(parent, where + Vector3(0, 0, 0.064), Vector3(0.027, h, 0.012), palette["trim"])
	box(parent, where + Vector3(0, 0, 0.064), Vector3(w, 0.026, 0.012), palette["trim"])
	box(parent, where + Vector3(0, h * 0.52, 0.056), Vector3(w + 0.11, 0.035, 0.11), snow_material)

func make_tree() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	box(root, Vector3(0,0.28,0), Vector3(0.16,0.56,0.16), bark)
	for i in range(3):
		var radius := 0.73 - i * 0.145
		var cone := CylinderMesh.new()
		cone.top_radius = 0.018
		cone.bottom_radius = radius
		cone.height = 0.91
		cone.radial_segments = 9
		mesh(root, cone, Vector3(0, 0.65 + i * 0.46, 0), palette["leaf"])
		var cap := cone.duplicate() as CylinderMesh
		cap.bottom_radius *= 0.66
		cap.height *= 0.73
		mesh(root, cap, Vector3(0, 0.84 + i * 0.46, 0), snow_material)
	return root

func point(parent: Node3D, where: Vector3) -> Node3D:
	var marker := Marker3D.new()
	marker.position = where
	parent.add_child(marker)
	return marker

func box(parent: Node3D, where: Vector3, dimensions: Vector3, surface: Material) -> MeshInstance3D:
	var part := mesh(parent, unit_box, where, surface)
	part.scale = dimensions
	return part

func mesh(parent: Node3D, shape: Mesh, where: Vector3, surface: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.material_override = surface
	model.position = where
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	return model

func material(tint: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.93
	return surface
