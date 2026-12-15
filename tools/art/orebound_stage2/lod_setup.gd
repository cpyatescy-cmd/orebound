# UNTESTED in Godot 4.8 (authored without an editor available). Assign as the "Import Script" on each hull .glb.
# Reads the per-LOD "extras" written by the pipeline and sets visibility ranges on the *_LOD0/1/2 MeshInstance3D nodes.
@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	_walk(scene)
	return scene

func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		var ex = n.get_meta("extras", {})
		if ex is Dictionary and ex.has("visibility_range_end"):
			n.visibility_range_begin = float(ex.get("visibility_range_begin", 0.0))
			n.visibility_range_end = float(ex["visibility_range_end"])
			n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for c in n.get_children():
		_walk(c)
