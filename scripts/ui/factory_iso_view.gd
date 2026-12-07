extends SubViewportContainer
## 3D orthographic isometric factory view. Reuses the same saved factory state as
## the 2D grid: modules become 3D blocks, belts show moving cargo, damage shows
## as red emergency lighting. Left-click places, right-click dismantles, mouse
## wheel zooms and middle-drag orbits the camera.

const ACCENT := Color("#4fd1ff")
const GOLD := Color("#ffcf6b")
const FactoryTooltipScript := preload("res://scripts/ui/factory_tooltip.gd")

var main
var station_ui
var system_id := "sol"

var _viewport: SubViewport
var _world: Node3D
var _camera: Camera3D
var _module_root: Node3D
var _cargo_root: Node3D
var _floor_root: Node3D
var _t := 0.0
var _signature := ""
var _cols := 16
var _rows := 9
var _orbit := -0.75
var _pitch := -0.9
var _zoom := 0.0
var preview_state: Dictionary = {}
var view_only := false
var _module_tip
var _touch_hold_time := 0.0
var _touch_cell := Vector2i(-1, -1)
var _touch_pos := Vector2.ZERO
var _touch_holding := false


func _cells() -> Dictionary:
	return preview_state.get("cells", {}) if not preview_state.is_empty() else Game.factory_cells(system_id)


func _belts() -> Dictionary:
	return preview_state.get("belts", {}) if not preview_state.is_empty() else Game.factory_belts(system_id)


func _cells_cols() -> int:
	return int(preview_state.get("cols", Game.factory_cols(system_id))) if not preview_state.is_empty() else Game.factory_cols(system_id)


func _cells_rows() -> int:
	return int(preview_state.get("rows", Game.factory_rows(system_id))) if not preview_state.is_empty() else Game.factory_rows(system_id)


func _damaged() -> Dictionary:
	return preview_state.get("damaged", {}) if not preview_state.is_empty() else Game.factory_for(system_id).get("damaged", {})


func _health(key: String) -> float:
	if not preview_state.is_empty():
		return float(preview_state.get("health", {}).get(key, 1.0))
	return Game.factory_cell_health(system_id, key)


func _module_at(at: Vector2i) -> String:
	if not preview_state.is_empty():
		return String(preview_state.get("cells", {}).get(Game.factory_key(at.x, at.y), ""))
	return Game.factory_module_at(system_id, at.x, at.y)


func _ready() -> void:
	custom_minimum_size = Vector2(820, 470)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(900, 520)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	add_child(_viewport)

	_world = Node3D.new()
	_viewport.add_child(_world)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.008, 0.018, 0.035)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.45, 0.60)
	environment.ambient_light_energy = 0.65
	env.environment = environment
	_world.add_child(env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-58, -32, 0)
	light.light_energy = 1.15
	light.light_color = Color(0.85, 0.92, 1.0)
	_world.add_child(light)

	var fill := OmniLight3D.new()
	fill.position = Vector3(8, 9, 4)
	fill.light_energy = 1.2
	fill.light_color = Color(0.3, 0.75, 1.0)
	fill.omni_range = 30.0
	_world.add_child(fill)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 26.0
	_camera.position = Vector3(16, 16, 16)
	_world.add_child(_camera)
	_orbit = float(Game.factory_view.get("orbit", -0.75))
	_pitch = float(Game.factory_view.get("pitch", -0.9))
	_zoom = float(Game.factory_view.get("zoom", 0.0))

	_module_root = Node3D.new()
	_world.add_child(_module_root)
	_cargo_root = Node3D.new()
	_world.add_child(_cargo_root)
	_floor_root = Node3D.new()
	_world.add_child(_floor_root)

	_sync_floor()
	_rebuild_modules()
	_update_camera()
	_module_tip = FactoryTooltipScript.new()
	add_child(_module_tip)


func _process(delta: float) -> void:
	_t += delta
	var cells := _cells()
	var damaged := _damaged()
	var sig := "%dx%d|%s|%s" % [_cells_cols(), _cells_rows(), str(cells), str(damaged)]
	if sig != _signature:
		_sync_floor()
		_rebuild_modules()
	if _touch_holding and _module_tip != null and not _module_tip.visible:
		_touch_hold_time += delta
		if _touch_hold_time >= 0.45:
			var name := module_name(_touch_cell)
			if not name.is_empty():
				_module_tip.show_name(name, _touch_pos)
	_animate_cargo()


func _sync_floor() -> void:
	_cols = _cells_cols()
	_rows = _cells_rows()
	for child in _floor_root.get_children():
		child.queue_free()

	var plane := PlaneMesh.new()
	plane.size = Vector2(float(_cols), float(_rows))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(float(_cols) * 0.5, -0.02, float(_rows) * 0.5)
	floor_mesh.material_override = _mat(Color(0.035, 0.065, 0.10), 0.1, 0.0)
	_floor_root.add_child(floor_mesh)

	var line_mat := _mat(Color(0.12, 0.24, 0.34), 0.0, 0.25)
	for x in range(_cols + 1):
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.035, 0.02, float(_rows))
		line.mesh = box
		line.material_override = line_mat
		line.position = Vector3(float(x), 0.0, float(_rows) * 0.5)
		_floor_root.add_child(line)
	for y in range(_rows + 1):
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(float(_cols), 0.02, 0.035)
		line.mesh = box
		line.material_override = line_mat
		line.position = Vector3(float(_cols) * 0.5, 0.0, float(y))
		_floor_root.add_child(line)

	# perimeter glow
	for i in range(4):
		var edge := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(float(_cols) if i < 2 else 0.06, 0.05, 0.06 if i < 2 else float(_rows))
		edge.mesh = box
		edge.material_override = _mat(ACCENT, 0.0, 1.4)
		edge.position = Vector3(float(_cols) * 0.5, 0.03, 0.0 if i == 0 else float(_rows))
		if i >= 2:
			edge.position = Vector3(0.0 if i == 2 else float(_cols), 0.03, float(_rows) * 0.5)
		_floor_root.add_child(edge)
	_camera.size = _zoom if _zoom > 0.0 else maxf(9.0, float(maxi(_cols, _rows)) * 0.75)
	_update_camera()


func _update_camera() -> void:
	var center := Vector3(float(_cols) * 0.5, 0.0, float(_rows) * 0.5)
	var radius := maxf(float(_cols), float(_rows))
	var dist := radius * 1.4 + 6.0
	_camera.position = center + Vector3(cos(_orbit) * dist, dist * 1.15, sin(_orbit) * dist)
	_camera.look_at(center, Vector3.UP)


func _rebuild_modules() -> void:
	_signature = "%dx%d|%s|%s" % [_cells_cols(), _cells_rows(), str(_cells()), str(_damaged())]
	for child in _module_root.get_children():
		child.queue_free()
	for child in _cargo_root.get_children():
		child.queue_free()
	var cells := _cells()
	var belts := _belts()
	var damaged := _damaged()
	for key in cells.keys():
		var pos := Game.factory_parse_key(key)
		var type := String(cells[key])
		var data := DB.factory_module_data(type)
		if data.is_empty():
			continue
		var is_belt := String(data.get("category", "")) == "belt"
		var node := Node3D.new()
		node.position = Vector3(float(pos.x) + 0.5, 0.0, float(pos.y) + 0.5)
		_module_root.add_child(node)
		var col := Color(String(data.get("color", "#6f8199")))
		if is_belt:
			var base := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.86, 0.08, 0.86)
			base.mesh = box
			base.material_override = _mat(Color(0.08, 0.12, 0.16), 0.1, 0.05)
			base.position.y = 0.05
			node.add_child(base)
			var arrow := MeshInstance3D.new()
			var abox := BoxMesh.new()
			abox.size = Vector3(0.36, 0.03, 0.10)
			arrow.mesh = abox
			arrow.material_override = _mat(Color(0.55, 0.66, 0.76), 0.0, 0.3)
			arrow.position = Vector3(0, 0.1, 0)
			var belt: Dictionary = belts.get(key, { "dir": 0 })
			arrow.rotation_degrees.y = -float(int(belt.get("dir", 0))) * 90.0
			node.add_child(arrow)
		else:
			var height := 0.55
			if String(data.get("category", "")) == "processor":
				height = 0.95
			elif String(data.get("category", "")) == "power":
				height = 1.15
			elif String(data.get("category", "")) == "defense":
				height = 0.8
			var body := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.78, height, 0.78)
			body.mesh = box
			var body_col := col.darkened(0.35) if is_belt else col.darkened(0.55)
			var health := _health(key)
			if health < 0.999:
				body_col = body_col.lerp(Color(0.35, 0.05, 0.05), 1.0 - health)
			if damaged.has(key):
				body_col = Color(0.35, 0.05, 0.05)
			body.material_override = _mat(body_col, 0.3, 0.15)
			body.position.y = height * 0.5 + 0.04
			node.add_child(body)
			var cap := MeshInstance3D.new()
			var cap_box := BoxMesh.new()
			cap_box.size = Vector3(0.66, 0.06, 0.66)
			cap.mesh = cap_box
			cap.material_override = _mat(col, 0.5, 0.55)
			cap.position.y = height + 0.07
			node.add_child(cap)
			if String(data.get("category", "")) == "power":
				var core := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 0.18
				sphere.height = 0.36
				core.mesh = sphere
				core.material_override = _mat(GOLD, 0.0, 2.0)
				core.position.y = height + 0.12
				node.add_child(core)
			elif String(data.get("category", "")) == "defense":
				var barrel := MeshInstance3D.new()
				var bbox := BoxMesh.new()
				bbox.size = Vector3(0.10, 0.10, 0.55)
				barrel.mesh = bbox
				barrel.material_override = _mat(GOLD, 0.0, 0.7)
				barrel.position = Vector3(0, height + 0.12, 0.22)
				node.add_child(barrel)
			var label := Label3D.new()
			label.text = _label_for(type, data)
			label.font_size = 44
			label.pixel_size = 0.006
			label.modulate = col.lightened(0.25)
			label.outline_modulate = Color(0.01, 0.02, 0.04, 0.9)
			label.outline_size = 12
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position = Vector3(0, height + 0.32, 0)
			node.add_child(label)
			if damaged.has(key):
				var warn := Label3D.new()
				warn.text = "!"
				warn.font_size = 64
				warn.pixel_size = 0.006
				warn.modulate = Color("#ff6b6b")
				warn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				warn.position = Vector3(0, height + 0.62, 0)
				node.add_child(warn)


func _animate_cargo() -> void:
	for child in _cargo_root.get_children():
		child.queue_free()
	var belts := _belts()
	for key in belts.keys():
		var belt: Dictionary = belts[key]
		var items: Dictionary = belt.get("items", {})
		if items.is_empty():
			continue
		var pos := Game.factory_parse_key(key)
		var dir := int(belt.get("dir", 0))
		var offset := _dir_offset(dir)
		var ids: Array = items.keys()
		var total := 0
		for id in ids:
			total += int(items[id])
		var shown := mini(total, Game.FACTORY_BELT_CAP)
		for i in range(shown):
			var phase := fmod(_t * 0.55 + float(i) / float(maxi(1, shown)), 1.0)
			var sphere := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = 0.09
			mesh.height = 0.18
			sphere.mesh = mesh
			var iid := String(ids[i % ids.size()])
			sphere.material_override = _mat(DB.item_color(iid), 0.0, 1.4)
			var start := Vector3(float(pos.x) + 0.14, 0.16, float(pos.y) + 0.5)
			var end := Vector3(float(pos.x) + 0.86, 0.16, float(pos.y) + 0.5)
			if dir == 1:
				start = Vector3(float(pos.x) + 0.5, 0.16, float(pos.y) + 0.14)
				end = Vector3(float(pos.x) + 0.5, 0.16, float(pos.y) + 0.86)
			elif dir == 2:
				start = Vector3(float(pos.x) + 0.86, 0.16, float(pos.y) + 0.5)
				end = Vector3(float(pos.x) + 0.14, 0.16, float(pos.y) + 0.5)
			elif dir == 3:
				start = Vector3(float(pos.x) + 0.5, 0.16, float(pos.y) + 0.86)
				end = Vector3(float(pos.x) + 0.5, 0.16, float(pos.y) + 0.14)
			sphere.position = start.lerp(end, phase)
			_cargo_root.add_child(sphere)


func module_name(at: Vector2i) -> String:
	if at.x < 0 or at.y < 0:
		return ""
	var id := _module_at(at)
	if id.is_empty():
		return ""
	var data := DB.factory_module_data(id)
	return String(data.get("name", id))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_cell = _cell_from_screen(event.position)
			_touch_pos = event.position
			_touch_hold_time = 0.0
			_touch_holding = not module_name(_touch_cell).is_empty()
			if _module_tip != null:
				_module_tip.hide_tip()
		else:
			_touch_holding = false
			if _module_tip != null:
				_module_tip.hide_tip()
		return
	if event is InputEventScreenDrag and _touch_holding:
		var drag_cell := _cell_from_screen(event.position)
		if drag_cell != _touch_cell:
			_touch_cell = drag_cell
			_touch_hold_time = 0.0
			if _module_tip != null:
				_module_tip.hide_tip()
		_touch_pos = event.position
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_camera.size = maxf(10.0, _camera.size * 0.9)
			_zoom = _camera.size
			Game.factory_view["zoom"] = _zoom
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_camera.size = minf(60.0, _camera.size * 1.1)
			_zoom = _camera.size
			Game.factory_view["zoom"] = _zoom
			accept_event()
		elif event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			if not event.pressed or view_only:
				return
			var at := _cell_from_screen(event.position)
			if at.x < 0:
				return
			var tool: String = station_ui._factory_tool if station_ui != null else "conveyor"
			var existing := _module_at(at)
			if Game.factory_starter_locked(system_id) and tool != "delivery_point" and tool != "remove" and tool != "configure":
				Game.toast.emit("Deploy the free Delivery Point first", Color("#ff6b6b"))
				return
			if event.button_index == MOUSE_BUTTON_RIGHT or tool == "remove":
				Game.remove_factory_module(system_id, at.x, at.y)
			elif tool == "configure":
				if station_ui != null:
					station_ui._select_factory_cell(at)
			elif tool == "conveyor" and existing == "conveyor":
				Game.rotate_factory_belt(system_id, at.x, at.y)
			else:
				Game.place_factory_module(system_id, at.x, at.y, tool)
			accept_event()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_orbit += event.relative.x * 0.008
			_pitch = clampf(_pitch + event.relative.y * 0.006, -1.35, -0.35)
			Game.factory_view["orbit"] = _orbit
			Game.factory_view["pitch"] = _pitch
			_update_camera()
		else:
			tooltip_text = module_name(_cell_from_screen(event.position))


func _cell_from_screen(point: Vector2) -> Vector2i:
	var view_size := Vector2(maxf(size.x, 1.0), maxf(size.y, 1.0))
	var view_scale := Vector2(_viewport.size) / view_size
	var mouse := point * view_scale
	var origin := _camera.project_ray_origin(mouse)
	var normal := _camera.project_ray_normal(mouse)
	if absf(normal.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -origin.y / normal.y
	var hit := origin + normal * t
	var x := int(floor(hit.x))
	var y := int(floor(hit.z))
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _dir_offset(dir: int) -> Vector2i:
	match dir % 4:
		0:
			return Vector2i(1, 0)
		1:
			return Vector2i(0, 1)
		2:
			return Vector2i(-1, 0)
		_:
			return Vector2i(0, -1)


func _label_for(type: String, data: Dictionary) -> String:
	match String(data.get("category", "")):
		"power":
			return "PWR"
		"processor":
			return "REF" if String(data.get("mode", "")) == "refine" else "FAB"
		"defense":
			return "TUR" if type == "turret" else "SHD"
		"storage":
			return "STO"
		"port":
			match String(data.get("mode", "")):
				"input":
					return "IN"
				"market":
					return "$"
				"ship":
					return "SHIP"
				_:
					return "OUT"
		_:
			return type.substr(0, 3).to_upper()


func _mat(color: Color, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.62
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat
