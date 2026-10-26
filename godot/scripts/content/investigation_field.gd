extends Node3D
## A real-world source caption, visible only at the active field destination.
var manager: RefCounted
var host: Node3D
var caption: Label3D
var result_papers: Array[MeshInstance3D] = []
var result_root: Node3D
var boundary_ink: Label3D
var replay_layer: CanvasLayer
var replay_mark: Label
var staged := ""
var staged_results: Dictionary = {}
var settlement_clock := 0.0
var settlement_phase := "before"
var archive_button: Button
var archive_screen: Rect2
var board_outcome: Label3D
var near_reading: Control
var hidden_interact := false
var archive_face: Sprite3D

func setup(world: Node3D, data: RefCounted) -> void:
	host = world
	manager = data
	name = "InvestigationField"
	replay_layer = CanvasLayer.new()
	replay_layer.layer = 41
	add_child(replay_layer)
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(.42,.25,.05,.28)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay_layer.add_child(tint)
	replay_mark = Label.new()
	replay_mark.text = "分支回放\n不改封存紀錄"
	replay_mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	replay_mark.offset_left = -172; replay_mark.offset_right = -12
	replay_mark.offset_top = 68; replay_mark.offset_bottom = 116
	replay_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	replay_mark.add_theme_font_override("font",load("res://assets/fonts/SevenDistrictSansTC-Regular.otf"))
	replay_mark.add_theme_font_size_override("font_size",16)
	replay_mark.add_theme_color_override("font_color",Color("f1e8d5"))
	var stamp := StyleBoxFlat.new(); stamp.bg_color = Color("16181d"); stamp.border_color = Color("c4271c"); stamp.set_border_width_all(4)
	replay_mark.add_theme_stylebox_override("normal",stamp)
	replay_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay_layer.add_child(replay_mark)
	result_root = Node3D.new()
	result_root.name = "RetainedOriginals"
	add_child(result_root)
	var board := MeshInstance3D.new()
	board.name = "WallMountedArchiveBoard"
	var backing := BoxMesh.new(); backing.size = Vector3(4.05,1.08,.18)
	board.mesh = backing
	var backing_material := StandardMaterial3D.new()
	backing_material.albedo_texture = load("res://assets/art/r4/case-paper.webp")
	backing_material.albedo_color = Color("a78a61")
	backing_material.roughness = 1
	board.material_override = backing_material
	result_root.add_child(board)
	var board_face := MeshInstance3D.new(); board_face.name = "ArchivePaintedFace"
	var face_mesh := QuadMesh.new(); face_mesh.size = Vector2(4.05,1.08); board_face.mesh = face_mesh; board_face.position.z = .102
	var face_mat := StandardMaterial3D.new(); face_mat.albedo_texture = load("res://assets/art/content-r16/archive-board.webp"); face_mat.roughness = 1; board_face.material_override = face_mat
	result_root.add_child(board_face)
	board_outcome = Label3D.new(); board_outcome.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf"); board_outcome.font_size = 60; board_outcome.pixel_size = .003; board_outcome.position = Vector3(0,.80,.15); board_outcome.outline_size = 3; result_root.add_child(board_outcome)
	var archive_layer := CanvasLayer.new(); archive_layer.layer = 42; add_child(archive_layer)
	archive_button = Button.new(); archive_button.text = "公告欄｜回看原件"; archive_button.size = Vector2(160,48)
	preload("res://scripts/ui/art_theme.gd").skin_button(archive_button,true)
	archive_button.add_theme_font_override("font",load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")); archive_button.add_theme_font_size_override("font_size",15)
	near_reading = preload("res://scripts/ui/archive_near_reading.gd").new()
	near_reading.theme = Theme.new(); near_reading.theme.default_font = caption_font()
	near_reading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	archive_layer.add_child(near_reading)
	archive_layer.add_child(archive_button); archive_button.pressed.connect(revisit_archive)
	# Joinery, projecting side rails, two floor posts and cross feet.
	for part: Array in [
		[Vector3(-2.08,0,.05),Vector3(.14,1.25,.3)], [Vector3(2.08,0,.05),Vector3(.14,1.25,.3)],
		[Vector3(0,.60,.05),Vector3(4.3,.14,.3)], [Vector3(0,-.60,.05),Vector3(4.3,.14,.3)],
		[Vector3(-1.8,-1.7,0),Vector3(.13,3.4,.2)], [Vector3(1.8,-1.7,0),Vector3(.13,3.4,.2)],
		[Vector3(-1.8,-3.35,.1),Vector3(.5,.12,.85)], [Vector3(1.8,-3.35,.1),Vector3(.5,.12,.85)]]:
		var support := MeshInstance3D.new(); support.name = "ArchiveJoinery"
		var timber := BoxMesh.new(); timber.size = part[1]; support.mesh = timber; support.position = part[0]
		var finish := StandardMaterial3D.new(); finish.albedo_texture = backing_material.albedo_texture
		finish.albedo_color = Color("745332"); finish.roughness = .9; support.material_override = finish
		result_root.add_child(support)
	boundary_ink = Label3D.new()
	boundary_ink.name = "BoundaryNotOriginal"
	boundary_ink.text = "18：00\n分界\n非原件"
	boundary_ink.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
	boundary_ink.font_size = 64; boundary_ink.pixel_size = .0032
	boundary_ink.position.z = .15; boundary_ink.outline_size = 0
	boundary_ink.modulate = Color("f1e8d5")
	result_root.add_child(boundary_ink)
	for i: int in 3:
		var original := MeshInstance3D.new()
		original.name = "RetainedOriginal"+str(i)
		var paper := QuadMesh.new(); paper.size = Vector2(1.18,.90); original.mesh = paper
		var paper_material := StandardMaterial3D.new()
		paper_material.albedo_texture = load("res://assets/art/r4/case-paper.webp")
		paper_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		paper_material.roughness = 1
		original.material_override = paper_material
		original.position = Vector3((i-1)*.65,0,0)
		var ink := Label3D.new()
		ink.name = "OriginalInk"
		ink.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
		ink.font_size = 64
		ink.pixel_size = .0032
		ink.modulate = Color("16181d")
		ink.outline_size = 0
		ink.position.z = .015
		ink.double_sided = true
		ink.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		original.add_child(ink)
		result_root.add_child(original)
		result_papers.append(original)
	caption = Label3D.new()
	caption.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
	caption.font_size = 26
	caption.pixel_size = 0.006
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.modulate = Color("f1e8d5")
	caption.outline_size = 7
	caption.visibility_range_end = 18
	add_child(caption)
	# Dedicated painted storefront surfaces sit in the existing 3D streets.
	# They are facade details, not replacement character or building models.
	for i: int in 3:
		var d: Dictionary = manager.definition("three_voices").documents[i]
		var center := Vector3(float(d.position[0]),0,float(d.position[1]))
		var front := MeshInstance3D.new()
		front.name = "InvestigationFront"+str(i)
		var plane := QuadMesh.new()
		plane.size = Vector2(6,4.5)
		front.mesh = plane
		front.position = center+Vector3(2.3,2.25,2.1)
		front.rotation.y = PI+atan2(2.0,1.8)
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://assets/art/content-r4/street-fronts.webp")
		material.uv1_scale = Vector3(1.0/3.0,1,1)
		material.uv1_offset = Vector3(float(i)/3.0,0,0)
		material.roughness = .96
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		front.material_override = material
		front.visibility_range_end = 70
		add_child(front)
		var sign := Label3D.new()
		sign.name = "SiteSign"+str(i)
		sign.text = ["晨光市場","街角便利店","橘盒取件站"][i]
		sign.font = caption.font
		sign.font_size = 60
		sign.pixel_size = .009
		sign.position = center+Vector3(2.26,4.08,2.06)
		sign.rotation.y = front.rotation.y
		sign.modulate = Color("16181d")
		sign.outline_size = 0
		sign.double_sided = true
		sign.visibility_range_end = 70
		add_child(sign)

func _process(delta: float) -> void:
	var index: int = manager.pending()
	var result: Dictionary = manager.street_result()
	replay_layer.visible = result.get("replay",false)
	replay_mark.visible = not near_reading.visible
	var at_source: bool = not result.is_empty() and host.player.global_position.distance_to(manager.result_position()) <= 6
	if manager.street_at_source != at_source:
		manager.street_at_source = at_source
		# Inspect nearby faces at native render scale; restore the selected
		# device budget when leaving. This changes actual gameplay rendering.
		get_viewport().scaling_3d_scale = 1.0 if at_source else float(host.device_profiles.get_settings().get("resolution_scale",1.0))
		host.hud._refresh_mission()
	result_root.visible = not result.is_empty()
	archive_button.visible = result_root.visible and at_source and manager.entry().complete and not host.get_tree().paused
	near_reading.visible = archive_button.visible and get_viewport().get_visible_rect().size.y >= 480
	# Only this source's close view uses the established painted head. The
	# original model, rig and all other world/dialogue views remain available.
	if not is_instance_valid(archive_face):
		archive_face = Sprite3D.new(); archive_face.name = "MeiqingArchiveFace"
		var head := AtlasTexture.new(); head.atlas = load("res://assets/art/r9/meiqing-waist.png"); head.region = Rect2(140,4,300,310)
		archive_face.texture = head; archive_face.pixel_size = .00115
		archive_face.billboard = BaseMaterial3D.BILLBOARD_ENABLED; archive_face.shaded = false
		archive_face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR; add_child(archive_face)
	archive_face.visible = near_reading.visible and manager.active == "second_help"
	if archive_face.visible and not host.contact_people.is_empty():
		var camera := get_viewport().get_camera_3d()
		var head_position: Vector3 = host.contact_people[0].global_position+Vector3(0,1.84,0)
		archive_face.global_position = head_position+(camera.global_position-head_position).normalized()*.20
	result["payment_reviewed"] = host.investigation_panel.payment_reviewed.size()
	if near_reading.visible: near_reading.refresh(result,manager.active,get_viewport().get_visible_rect().size)
	if near_reading.visible and manager.active == "second_help" and get_viewport().get_visible_rect().size.x < 360:
		for child: Node in host.contact_people[0].get_children():
			if child is Label3D: child.visible = false
	if host.hud.device_profile in ["phone","tablet"]:
		host.hud._mission_panel.visible = not near_reading.visible
	if host.touch_controls.enabled:
		for control: Button in host.touch_controls._action_buttons:
			if host.touch_controls._action_buttons[control] == "interact": control.visible = not archive_button.visible
	if archive_button.visible:
		var camera := get_viewport().get_camera_3d()
		var point := camera.unproject_position(result_root.global_position)
		archive_button.position = Vector2(clampf(point.x-80,4,get_viewport().get_visible_rect().size.x-164),clampf(point.y+35,100,get_viewport().get_visible_rect().size.y-210))
		if near_reading.visible:
			var width: float = get_viewport().get_visible_rect().size.x
			archive_button.position = Vector2(width-184,near_reading.position.y+10)
			replay_mark.visible = false
		archive_screen = archive_button.get_global_rect()
	if result_root.visible:
		var key: String = manager.active+str(manager.entry().complete)
		if key != staged:
			staged = key
			settlement_clock = 2.0 if staged_results.has(key) or result.get("replay",false) else 0.0
			staged_results[key] = true
		settlement_clock = minf(2.0,settlement_clock+delta)
		settlement_phase = "after" if settlement_clock >= 2 else "during" if settlement_clock > .25 else "before"
		var source_index: int = 2 if manager.active == "three_voices" else 0
		var pos: Array = manager.definition().documents[source_index].position
		# Fixed storefront display: never follows the player or rotates with the camera.
		result_root.position = Vector3(float(pos[0])+.8,1.3,float(pos[1])+.8)+Vector3(-2.73,0,-1.03)
		result_root.scale = Vector3.ONE*.38
		result_root.rotation.y = 4.02
		board_outcome.text = result.payment
		board_outcome.pixel_size = .0017
		board_outcome.position.y = .78
		boundary_ink.visible = manager.active == "three_voices"
		for i: int in 3:
			result_papers[i].visible = i < int(result.count)
			if result_papers[i].visible:
				var ink: Label3D = result_papers[i].get_node("OriginalInk")
				var x: float = (i-1)*1.3 if manager.active == "before_night" else (i-.5)*1.3
				if manager.active == "three_voices": x = -1.3 if i == 0 else 1.3
				var paper_y: float = [0.0,.12,-.12][i] if manager.active == "before_night" else -.04 if manager.active == "three_voices" else .08 if i == 0 else -.08
				result_papers[i].position = Vector3(x,paper_y,.15)
				result_papers[i].rotation.z = 0
				ink.font_size = 64
				ink.pixel_size = .0030
				var fee_labels: Array = ["甲承諾\n停付留證","乙要求\n停付留證"]
				if int(result.get("choice",0)) == 1: fee_labels = ["甲承諾\n待撤回","乙要求\n待撤回"]
				if int(result.get("choice",0)) == 2: fee_labels = ["甲承諾\n缺件","乙要求\n缺甲待補"]
				ink.text = (fee_labels[0 if result.papers[i] == "甲" else 1] if manager.active == "second_help" else ["甲 收據\n17：42","乙 摘要\n17：55","丙 輪值\n18：00"][i] if manager.active == "before_night" else ["17：50\n原件","18：10\n原件",""][i])
	if host.taiwan_world: host.taiwan_world.set_investigation_focus(index >= 0)
	# Source and person now live in the fixed dossier HUD. Floating captions
	# otherwise overlap each other and the character silhouette in portrait.
	caption.visible = false
	if not caption.visible: return
	var doc: Dictionary = manager.definition().documents[index]
	caption.global_position = manager.target_position()+Vector3.UP*2.4
	caption.text = "到現場｜"+doc.place+"\n"+doc.title+"・靠近互動留證"

func revisit_archive() -> void:
	if not manager.entry().complete or not manager.street_at_source: return
	var result: Dictionary = manager.street_result()
	var indices: Array = [1] if manager.active == "second_help" and int(result.count) == 1 else [0,1,2] if manager.active == "before_night" else [0,1]
	host.investigation_panel.open_archive(indices)

func result_diagnostics() -> Dictionary:
	var visible_papers := 0
	for original: MeshInstance3D in result_papers:
		if original.is_visible_in_tree(): visible_papers += 1
	return {"close_reading":near_reading.diagnostics(),"archive_visible":archive_button.visible,"archive_rect":[archive_button.position.x,archive_button.position.y,archive_button.size.x,archive_button.size.y],"objects":visible_papers,"at":result_root.position,"visible":result_root.visible,"replay_mark":replay_layer.visible,"settlement_phase":settlement_phase,"settlement_clock":settlement_clock,"paper_positions":result_papers.map(func(p: MeshInstance3D) -> Vector3: return p.position)}

func caption_font() -> Font:
	return load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
