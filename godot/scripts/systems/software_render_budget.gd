extends RefCounted
## CPU rasterizers need a bounded render cost. Geometry, textures and physics stay real.
static func detected() -> bool:
	if DisplayServer.get_name() == "headless": return false
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	return "software" in adapter or "llvmpipe" in adapter or "swiftshader" in adapter
static func apply_material(material: Material) -> void:
	if not material is BaseMaterial3D: return
	var standard := material as BaseMaterial3D
	standard.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	standard.normal_enabled = false
	standard.ao_enabled = false
	standard.rim_enabled = false
	standard.clearcoat_enabled = false
static func apply_geometry(node: Node) -> void:
	if not is_instance_valid(node): return
	if node is GeometryInstance3D: apply_material((node as GeometryInstance3D).material_override)
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh:
			for surface in instance.mesh.get_surface_count(): apply_material(instance.get_active_material(surface))
	elif node is MultiMeshInstance3D:
		var instance := node as MultiMeshInstance3D
		if instance.multimesh and instance.multimesh.mesh:
			for surface in instance.multimesh.mesh.get_surface_count(): apply_material(instance.multimesh.mesh.surface_get_material(surface))
static func apply_subtree(node: Node) -> void:
	apply_geometry(node)
	for child: Node in node.get_children(): apply_subtree(child)
