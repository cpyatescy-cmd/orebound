extends Node3D
class_name MiningVoxelAsteroid
## Destructible 3D-pixel asteroid rendered only inside the 3D mining view.
## Built from a deterministic cube grid; ore patches are coloured from the
## asteroid's patch data. Mining removes front ore voxels and outer rock voxels.

const GRID := 19
const ROCK_BASE := Color("#8a8276")

var _asteroid
var _instance: MultiMeshInstance3D
var _multimesh: MultiMesh
var _voxels: Array = []
var _patch_groups: Dictionary = {}
var _rock_group: Array = []
var _patch_centers: Dictionary = {}
var _radius_world := 1.0
var _rock_carved := 0
var _last_key := ""
var _imploded := false


func build(asteroid) -> void:
	_asteroid = asteroid
	if _asteroid == null:
		return
	var radius := maxf(0.7, float(_asteroid.radius) * 0.035)
	_radius_world = radius
	var step := 2.0 * radius / float(GRID)
	var half := GRID / 2
	var seed_value := int(_asteroid.asteroid_id)
	var patches: Array = _asteroid.patches
	for patch_index in range(patches.size()):
		_patch_groups[patch_index] = []
		var patch_pos: Vector2 = patches[patch_index].get("pos", Vector2.ZERO)
		_patch_centers[patch_index] = Vector3(patch_pos.x * 0.74 * radius,
			-patch_pos.y * 0.74 * radius, radius * 0.35)
	for ix in range(-half, half):
		for iy in range(-half, half):
			for iz in range(-half, half):
				var nx := (float(ix) + 0.5) / float(half)
				var ny := (float(iy) + 0.5) / float(half)
				var nz := (float(iz) + 0.5) / float(half)
				var noise := _noise(ix, iy, iz, seed_value)
				var ellipsoid := nx * nx + ny * ny + nz * nz * 1.85
				if ellipsoid > 1.0 + (noise - 0.5) * 0.20:
					continue
				var patch_index := _patch_at(patches, nx, ny)
				var voxel := {
					"pos": Vector3((float(ix) + 0.5) * step, (float(iy) + 0.5) * step,
						(float(iz) + 0.5) * step),
					"patch": patch_index,
					"shade": noise,
					"nz": nz,
					"rad": ellipsoid,
				}
				var index := _voxels.size()
				_voxels.append(voxel)
				if patch_index >= 0:
					_patch_groups[patch_index].append(index)
				else:
					_rock_group.append(index)
	for patch_index in _patch_groups.keys():
		var group: Array = _patch_groups[patch_index]
		group.sort_custom(func(a, b):
			return float(_voxels[a]["nz"]) > float(_voxels[b]["nz"]))
	_rock_group.sort_custom(func(a, b):
		return float(_voxels[a]["rad"]) > float(_voxels[b]["rad"]))
	var box := BoxMesh.new()
	box.size = Vector3(step * 0.94, step * 0.94, step * 0.94)
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.82
	material.metallic = 0.08
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_instance = MultiMeshInstance3D.new()
	_instance.name = "VoxelInstances"
	_instance.multimesh = _multimesh
	_instance.material_override = material
	add_child(_instance)
	_rebuild()


func sync(asteroid, stone_carved: int) -> void:
	if asteroid == null or asteroid != _asteroid:
		return
	_rock_carved = maxi(0, stone_carved)
	_rebuild()


func implode() -> void:
	_imploded = true
	if _instance != null and is_instance_valid(_instance):
		_instance.visible = false


func patch_center_local(patch_index: int) -> Vector3:
	return _patch_centers.get(patch_index, Vector3.ZERO)


func _patch_at(patches: Array, nx: float, ny: float) -> int:
	for patch_index in range(patches.size()):
		var patch: Dictionary = patches[patch_index]
		var pos: Vector2 = patch.get("pos", Vector2.ZERO)
		var center_x := pos.x * 0.74
		var center_y := -pos.y * 0.74
		var patch_radius := clampf(float(patch.get("radius", 0.35)) * 0.52, 0.16, 0.38)
		var dx := nx - center_x
		var dy := ny - center_y
		if dx * dx + dy * dy <= patch_radius * patch_radius:
			return patch_index
	return -1


func _noise(ix: int, iy: int, iz: int, seed_value: int) -> float:
	var value := sin(float(ix) * 12.9898 + float(iy) * 78.233 + float(iz) * 37.719
		+ float(seed_value) * 0.137) * 43758.5453
	return value - floor(value)


func _rebuild() -> void:
	if _multimesh == null or _instance == null:
		return
	if _imploded or _asteroid == null:
		_instance.visible = false
		return
	var scanned := bool(_asteroid.scanned)
	var patches: Array = _asteroid.patches
	var visible: Array = []
	var rock_hidden := mini(_rock_carved, _rock_group.size())
	for i in range(rock_hidden, _rock_group.size()):
		visible.append(_rock_group[i])
	var patch_hidden: Array = []
	for patch_index in range(patches.size()):
		var patch: Dictionary = patches[patch_index]
		var total := maxf(1.0, float(patch.get("amount", 1.0)))
		var remaining := maxf(0.0, float(patch.get("remaining", 0.0)))
		total = maxf(total, remaining)
		var group: Array = _patch_groups.get(patch_index, [])
		var keep := int(ceil(float(group.size()) * clampf(remaining / total, 0.0, 1.0)))
		keep = clampi(keep, 0, group.size())
		var hidden := group.size() - keep
		patch_hidden.append(hidden)
		for i in range(hidden, group.size()):
			visible.append(group[i])
	var key := "%s|%d|%s" % [str(scanned), _rock_carved, str(patch_hidden)]
	if key == _last_key:
		return
	_last_key = key
	var sums: Dictionary = {}
	var counts: Dictionary = {}
	for index in visible:
		var voxel: Dictionary = _voxels[index]
		var patch_index := int(voxel["patch"])
		if patch_index >= 0:
			sums[patch_index] = sums.get(patch_index, Vector3.ZERO) + voxel["pos"]
			counts[patch_index] = int(counts.get(patch_index, 0)) + 1
	for patch_index in range(patches.size()):
		if int(counts.get(patch_index, 0)) > 0:
			_patch_centers[patch_index] = sums[patch_index] / float(counts[patch_index])
		else:
			var patch_pos: Vector2 = patches[patch_index].get("pos", Vector2.ZERO)
			_patch_centers[patch_index] = Vector3(patch_pos.x * 0.74 * _radius_world,
				-patch_pos.y * 0.74 * _radius_world, _radius_world * 0.35)
	_instance.visible = true
	var count := visible.size()
	_multimesh.instance_count = count
	for out_index in range(count):
		var voxel: Dictionary = _voxels[visible[out_index]]
		_multimesh.set_instance_transform(out_index,
			Transform3D(Basis.IDENTITY, voxel["pos"]))
		_multimesh.set_instance_color(out_index, _voxel_color(voxel, scanned))


func _voxel_color(voxel: Dictionary, scanned: bool) -> Color:
	var shade := float(voxel["shade"])
	var variation := (shade - 0.5) * 0.16
	var patch_index := int(voxel["patch"])
	if patch_index >= 0 and scanned:
		var patch: Dictionary = _asteroid.patches[patch_index]
		var ore := String(patch.get("ore", "hematite"))
		var color: Color = DB.item_color(ore)
		if not DB.item_volatile(ore).is_empty():
			color = color.lerp(Color("#ffb36b"), 0.20)
		if variation >= 0.0:
			color = color.lightened(variation)
		else:
			color = color.darkened(-variation)
		return color
	var rock := ROCK_BASE
	if variation >= 0.0:
		rock = rock.lightened(variation)
	else:
		rock = rock.darkened(-variation)
	if patch_index >= 0:
		rock = rock.darkened(0.08)
	return rock
