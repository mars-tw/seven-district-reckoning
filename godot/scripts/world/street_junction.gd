extends Node3D
## 由 DistrictLife 每個物理步進一次。兩條主幹道各有雙向車流，沿內環回程。
## 只有靠近玩家的車才取得車模。其他車只記離下一個路口還有幾公尺。
const Cars = preload("res://scripts/world/street_cars.gd")
const Props = preload("res://scripts/world/street_props.gd")
const People = preload("res://scripts/world/people.gd")
const Art = preload("res://scripts/world/street_art.gd")
const Shade = preload("res://scripts/world/contact_shadow.gd")
const SIGNAL = preload("res://assets/shaders/junction_signal.gdshader")
const BUS = preload("res://assets/shaders/shuttle.gdshader")
const DIR := "res://assets/models/u14/transit/"
const HORNS := [
	preload("res://assets/audio/sfx/junction_horn_1.ogg"),
	preload("res://assets/audio/sfx/junction_horn_2.ogg"),
	preload("res://assets/audio/sfx/junction_horn_3.ogg")]
const RED := 0
const AMBER := 1
const GREEN := 2
const PHASE := 17.0
const PERIOD := PHASE * 2.0
const ROAD := 0.098
const THINK := 0.16
const PARK := Vector3(0,-999,0)
const STANDS := [Vector3(-29,0.14,11.6),Vector3(33,0.14,-11.6)]

var clock := 0.0
var walkers: Array[Dictionary] = []
var routes: Array[Dictionary] = []
var fleet: Array[Dictionary] = []
var lamps: Array[ShaderMaterial] = []
var _pool := {}
var _think := 0.0
var _horn: AudioStreamPlayer3D
var _horn_until := 0.0
var _calls := 0
var _budget := 7
var _detail := 2
var _far := 67.0
var _font: Font


static func light(pole: Node3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SIGNAL
	for part: MeshInstance3D in pole.find_children("*","MeshInstance3D",true,false):
		var original := part.mesh.surface_get_material(0) as BaseMaterial3D
		mat.set_shader_parameter("palette",original.albedo_texture)
		part.material_override = mat
	return mat


func setup(life: Node3D, font: Font) -> void:
	_font = font
	_horn = AudioStreamPlayer3D.new()
	_horn.name = "CautionHorn"
	_horn.max_distance = 24
	_horn.unit_size = 8.0
	_horn.max_db = -2.5
	add_child(_horn)
	for side: int in 4:
		var turn := Basis(Vector3.UP,-PI*0.5*side)
		var pole: Node3D = life._place("traffic_light",turn*Vector3(-16.6,.14,8.15),-PI*0.5*side,Vector3.ONE*1.17,86.0)
		var mat := light(pole)
		mat.set_shader_parameter("lit",_phase(side%2))
		lamps.append(mat)
		_route(side,turn,false)
		if side%2 == 1: _route(side,turn,true)
	for i: int in 2:
		var sign_side := 1.0 if i == 0 else -1.0
		var angle := PI if i == 0 else 0.0
		var stand: Vector3 = STANDS[i]
		var booth: Node3D = life._place("tw_food_stall" if i == 0 else "tw_breakfast_stall",stand,angle,Vector3.ONE,61.0)
		Art.dress_front(booth,1+i)
		life._place("r14/breakfast_sign",stand + sign_side*Vector3(-2.15,0,-1.18),angle+0.51,Vector3.ONE,48.0)
		life._place("tw_bus_shelter",Vector3(-48*sign_side,.14,10.9*sign_side),angle,Vector3.ONE,76.0)
		_walker("street_f" if i == 0 else "street_a",stand+sign_side*Vector3(0,0,1.15),Vector3.ZERO,-1,angle)
		for x: float in [-113,-93,-65,-56,-40,-23,23,43,57,65,94,119]:
			var spot := Vector3(x,.13,9.45*sign_side)
			var size := 0.91 + fposmod(x*0.38,0.33)
			life._place("tree",spot,Props.tree_yaw(spot),Vector3.ONE*size,70.0)
		for z: float in [-62,-45,-31,-15,15,30,47,60]:
			if (sign_side < 0 and z > 45): continue # 車店到西側街屋的步道
			var spot := Vector3(83.4*sign_side,.10,z)
			life._place("tree",spot,Props.tree_yaw(spot),Vector3.ONE*1.07,58.0)
	_walker("street_b",Vector3(-13,.14,8.85),Vector3(-13,.14,-8.85),1,PI)
	_walker("street_c",Vector3(13,.14,-8.85),Vector3(13,.14,8.85),1,0)
	_walker("street_d",Vector3(-8.85,.14,13),Vector3(8.85,.14,13),0,PI*0.5)
	_walker("street_e",Vector3(8.85,.14,-13),Vector3(-8.85,.14,-13),0,-PI*0.5)


func _walker(look: String, start: Vector3, finish: Vector3, axis: int, yaw: float) -> void:
	var body := Node3D.new()
	body.name = "Vendor" if axis < 0 else "Pedestrian"
	body.position = start
	add_child(body,true)
	body.add_to_group("ambient_citizens")
	var model := People.scene(look).instantiate() as Node3D
	People.fit_passer(model,look)
	body.add_child(model)
	model.rotation.y = yaw
	body.add_child(Shade.new())
	var motion := PeopleMotion.attach(model,body)
	motion.move(0,"idle")
	walkers.append({"body":body,"model":model,"motion":motion,"a":start,"b":finish,
		"axis":axis,"yaw":yaw,"walking":false,"crossed":0})


func _phase(axis: int) -> int:
	var progress := fposmod(clock + axis*PHASE,PERIOD)
	if progress < PHASE: return RED
	return GREEN if progress < PHASE+12.0 else AMBER if progress < PHASE+14.0 else RED


## 用同一個相位和行人狀態，過了停等線就不再提示煞車。
func driver_hint(car: CharacterBody3D) -> String:
	if car.parking:
		return "正在煞車，先放開搖桿" if absf(car.speed_mps) > 0.1 else "停好了，點下車"
	if car.speed_mps < -0.2: return ""
	var p := car.global_position
	var heading := car.global_basis.z
	var east_west := absf(heading.x) > 0.85
	if not east_west and absf(heading.z) <= 0.85: return ""
	var lateral := p.z if east_west else p.x
	var distance := -p.x * signf(heading.x) if east_west else -p.z * signf(heading.z)
	if absf(lateral) > 7.8 or distance < 14.0 or distance > 37.0: return ""
	var axis := 0 if east_west else 1
	for walker: Dictionary in walkers:
		if walker.walking and walker.axis == 1 - axis:
			var offset: Vector3 = walker.body.global_position - p
			if offset.dot(heading) < distance: return "有人過馬路，先讓他走"
	match _phase(axis):
		RED: return "紅燈，停在斑馬線前"
		AMBER: return "黃燈，準備停車"
	return ""


func _walk(delta: float, player: Node3D) -> void:
	for person: Dictionary in walkers:
		var body: Node3D = person.body
		var motion: PeopleMotion = person.motion
		var model: Node3D = person.model
		var axis := int(person.axis)
		if axis < 0:
			if not body.visible: continue
			var order := fposmod(clock+body.position.x,6.5)
			model.rotation.y = float(person.yaw) + 0.4*sin(order*0.95)
			if order < 1.5:
				if motion.current != "interact": motion.act("interact")
			else:
				motion.move(0,"talk" if order < 3.8 else "idle")
			continue
		var now := fposmod(clock + axis*PHASE,PERIOD)
		# 行人每次綠燈只走一趟。被玩家擋住時先退讓，車輛會等到行人走完。
		if now >= PHASE+0.42 and now <= PHASE+0.68:
			person.walking = true
		var offset: Vector3 = person.b - body.position
		var facing := offset.normalized()
		var pace := 0.0
		if person.walking:
			var away := body.position - player.global_position
			away.y = 0
			if away.length_squared() < 5.0 and away.dot(facing)<0:
				facing = (facing+away.normalized()*0.82).normalized()
			pace = 1.68 if axis == 1 else 1.58
			body.position += facing*minf(offset.length(),pace*delta)
			if body.position.distance_squared_to(person.b) < 0.01:
				body.position = person.b
				person.b = person.a
				person.a = body.position
				person.walking = false
				person.crossed += 1
		if body.visible:
			model.rotation.y = lerp_angle(model.rotation.y,atan2(facing.x,facing.z),minf(1,delta*6))
			motion.move(pace,"idle")


func _route(side: int, turn: Basis, bike: bool) -> void:
	var path := Curve3D.new()
	path.bake_interval = .42
	var lane := 5.65 if bike else 2.75
	# 先直行到對面路口，再依新方向的綠燈左轉。進入待轉區後才轉車頭。
	var points := [Vector2(-64,lane),Vector2(0,lane),Vector2(64,lane),Vector2(73.25,12),
		Vector2(73.25,64),Vector2(64,73.25),Vector2(-64,73.25),Vector2(-73.25,64),
		Vector2(-73.25,12),Vector2(-64,lane)]
	if bike:
		points = [Vector2(-64,lane),Vector2(0,lane),Vector2(5.75,6.6),Vector2(8.25,6.6),
			Vector2(8.25,4.4),Vector2(5.75,-8),Vector2(5.75,-64),Vector2(-3,-72),
			Vector2(-62,-72),Vector2(-72,-62),Vector2(-72,-3),Vector2(-64,lane)]
	for i: int in points.size():
		var p: Vector2 = points[i]
		var next: Vector2 = points[(i+1)%(points.size()-1)]
		var prev: Vector2 = points[posmod(i-1,points.size()-1)]
		var tangent := (next-prev).normalized()
		if absf(p.x)>=62 or absf(p.y)>=62:
			tangent = (next-p).normalized() if p.distance_to(next)>p.distance_to(prev) else (p-prev).normalized()
		var smooth := 4.5 if i!=1 else 0.0
		if bike and i>=2 and i<=5: smooth = 0.0
		var handle := turn*Vector3(tangent.x,0,tangent.y)*smooth
		path.add_point(turn*Vector3(p.x,ROAD,p.y),-handle,handle)
	var route := {"path":path,"length":path.get_baked_length(),"axis":side%2,
		"turn":path.get_closest_offset(turn*Vector3(8.25,ROAD,6.6)) if bike else 0.0}
	routes.append(route)
	if bike:
		_car(route,"scooter",64-17 if side==1 else 64-44,6.6)
		return
	var start: float = [30.0,28.0,39.0,12.0][side]
	for i: int in 7:
		var bus := (side == 1 and i == 0) or (side == 0 and i == 6) or (side == 2 and i == 2)
		var style: String = "bus" if bus else ["van","sedan","taxi","sedan"][(side+i)%4]
		_car(route,style,start+i*float(route.length)/7.0,6.2 if bus else 6.6+0.21*(i%3))


func _car(route: Dictionary, kind: String, at: float, cruise: float) -> void:
	var path: Curve3D = route.path
	var row := {"route":route,"s":at,"position":path.sample_baked(at),"kind":kind,"forward":Vector3.ZERO,
		"speed":cruise,"cruise":cruise,"target":cruise,"length":5.25 if kind=="bus" else 0.95 if kind=="scooter" else 2.10,
		"side":0.0,"swerve":0.0,"reason":"","flash":0.0,"braking":false,"held":0.0,
		"waited":false,"draw":{},"range":INF,"detail":false,"stops":0,"yielded":false,"warned":false,"depart":0.0}
	fleet.append(row)
	_follow(row,0)


func _follow(row: Dictionary, delta: float) -> void:
	var route: Dictionary = row.route
	var path: Curve3D = route.path
	var speed := move_toward(float(row.speed),float(row.target),(7.5 if row.braking else 2.75)*delta)
	var next := float(row.s)+speed*delta
	if row.kind=="scooter" and not row.waited and next >= float(route.turn):
		next = float(route.turn)
		speed = 0
		row.held += delta
		if row.held>=.7 and _phase(1-int(route.axis)) == GREEN:
			row.waited = true
	if next >= float(route.length):
		next -= float(route.length)
		row.waited = false
		row.held = 0.0
		row.depart = 0.0
	row.s = next
	row.speed = speed
	row.side = move_toward(float(row.side),float(row.swerve),delta*2.8)
	var p := path.sample_baked(next)
	var heading := (path.sample_baked(fposmod(next+0.48,float(route.length)))-p).normalized()
	row.position = p + heading.cross(Vector3.UP)*float(row.side)
	row.forward = heading
	if row.draw.is_empty(): return
	var draw: Dictionary = row.draw
	var model: Node3D = draw.model
	model.position = row.position
	model.rotation.y = lerp_angle(model.rotation.y,atan2(heading.x,heading.z),minf(1,delta*8))
	# 鏡頭倒退到後車的車廂內時，先隱藏該車。車流與碰撞預判仍照常更新。
	var lens := get_viewport().get_camera_3d()
	if lens and float(row.range) < 16.0:
		var offset := lens.global_position - model.global_position
		var longitudinal := offset.dot(heading)
		var side := offset.dot(heading.cross(Vector3.UP))
		var half_width := 2.75 if row.kind == "bus" else 0.8 if row.kind == "scooter" else 1.70
		model.visible = absf(longitudinal) > float(row.length) + 0.85 or absf(side) > half_width or offset.y > 4.2
	else:
		model.visible = true
	if row.detail:
		for wheel: Node3D in draw.wheels:
			wheel.rotation.x += speed*delta/float(draw.radius)
	if row.kind == "scooter":
		var foot: MeshInstance3D = draw.passenger
		foot.set_blend_shape_value(0,move_toward(foot.get_blend_shape_value(0),1.0-smoothstep(.1,1.9,speed),delta*5))
	var flashing := float(row.flash) > clock and fposmod(float(row.flash)-clock,.34) > .14
	for head: Node3D in draw.front: head.visible = flashing
	for tail: Node3D in draw.back: tail.visible = row.braking or speed<0.3
	if row.kind=="bus":
		draw.finish.set_shader_parameter("brake",1.0 if row.braking or speed<0.3 else 0.0)
		draw.finish.set_shader_parameter("flash",1.0 if flashing else 0.0)


func _constraints(row: Dictionary, focus: Vector3) -> void:
	var route: Dictionary = row.route
	var at := float(row.s)
	var pos: Vector3 = row.position
	var heading: Vector3 = row.forward
	var axis := int(route.axis)
	var nose := float(row.length)
	var limit := 99.0
	var why := ""
	var swerve := 0.0
	# 行穿線前停車，黃燈來不及安全煞停就先出清路口。
	var light_gap := 48.1-at-nose
	var state := _phase(axis)
	if light_gap > -0.5 and state != GREEN and (state==RED or light_gap>4.0):
		limit = light_gap
		why = "red"
	if row.kind == "scooter" and not row.waited and float(route.turn)-at<limit:
		limit = float(route.turn)-at+0.20
		why = "turn"
	if row.kind == "bus" and axis == 0 and at < 21:
		# 在兩座候車亭前靠站。避免路人或玩家擋道時提早開始計時。
		swerve = smoothstep(0,11,at)*(1.0-smoothstep(16,21,at))*2.40
		if at>=15.35 and row.depart==0.0:
			row.depart = clock + 3.6
			row.stops += 1
		if row.depart==0.0 or row.depart>clock:
			limit = minf(limit,15.9-at)
			why = "stop"
	# 卡在路中不能遮住新進玩家。未取模的遠車也遵守同一個號誌。
	if row.range < 100:
		for other: Dictionary in fleet:
			if other==row: continue
			var gap: Vector3 = other.position-pos
			if gap.length_squared()>225: continue
			var ahead := gap.dot(heading)
			var alignment := heading.dot(other.forward)
			if ahead<0.1 or alignment<-.45: continue
			if absf(gap.dot(heading.cross(Vector3.UP))) > (1.68 if row.kind=="scooter" or other.kind=="scooter" else 2.22): continue
			var buffer := ahead-nose-float(other.length)-1.3
			if alignment<0.45 and gap.dot(other.forward)>0: continue
			if buffer<limit:
				limit = buffer
				why = "queue"
		for person: Dictionary in walkers:
			if not person.walking: continue
			var gap: Vector3 = person.body.position-pos
			var ahead := gap.dot(heading)
			if ahead>0 and ahead-nose-1.75<limit and absf(gap.dot(heading.cross(Vector3.UP))) < 2.3:
				limit = ahead-nose-1.75
				why = "crosswalk"
	var to_player := focus-pos
	var ahead := to_player.dot(heading)
	var lateral := to_player.dot(heading.cross(Vector3.UP))
	var alert := ahead>0.0 and ahead<nose+10.0 and absf(lateral)<2.7 and absf(to_player.y)<2.5
	if alert:
		if absf(lateral)<1.9 or nose>4.0:
			limit = minf(limit,ahead-nose-2.75)
			why = "yield"
		if row.kind != "scooter" and at<130:
			swerve = 1.18 if lateral<0.0 else -1.12
		if not row.yielded and float(row.speed)>1.6:
			row.flash = clock + .68
		# 外圍先閃燈，逼近才鳴笛。同一次會車最多一聲。
		if not row.warned and float(row.speed)>1.6 and absf(lateral)<1.8 and ahead<nose+6.5:
			row.warned = true
			if clock>=_horn_until:
				_horn.position = pos+Vector3.UP
				_horn.stream = HORNS[_calls%HORNS.size()]
				_horn.play()
				_calls += 1
				_horn_until = clock+8.0
	else:
		row.warned = false
	row.yielded = alert
	row.swerve = swerve
	row.target = minf(float(row.cruise),sqrt(8.0*maxf(0,limit)))
	row.reason = why if float(row.target)<float(row.cruise) or why=="yield" else ""
	row.braking = float(row.target)<float(row.speed)


func _new_visual(kind: String) -> Dictionary:
	var model := Node3D.new()
	model.name = kind.capitalize()
	model.visible = false
	model.position = PARK
	add_child(model,true)
	var body: Node3D
	var front := Vector3(.67,.73,2.02)
	var tail := Vector3(.69,.76,-2.02)
	var parts := {"model":model,"wheels":[],"radius":0.31,"front":[],"back":[],"trim":[]}
	if kind=="bus":
		body = (load(DIR+"shuttle.glb") as PackedScene).instantiate() as Node3D
		var finish := ShaderMaterial.new()
		finish.shader = BUS
		finish.set_shader_parameter("brush",Art.BRUSH)
		parts.finish = finish
		for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = finish
			if mesh.name.begins_with("wheel_"): parts.wheels.append(mesh)
		parts.radius = .479
		for side: int in [-1,1]:
			var board := Label3D.new()
			board.font = _font
			board.font_size = 44
			board.pixel_size = .0044
			board.text = "207  東園" if side==1 else "207"
			board.modulate = Color("ffdb85")
			board.outline_modulate = Color("212f43")
			board.outline_size = 9
			board.double_sided = false
			board.position = Vector3(0,2.63,4.97*side)
			board.rotation.y = 0 if side==1 else PI
			board.visibility_range_end = 42
			body.add_child(board)
		front = Vector3(.96,.63,5.02)
		tail = Vector3(1.05,.85,-5.01)
	elif kind=="scooter":
		body = (load(DIR+"turning_scooter.glb") as PackedScene).instantiate() as Node3D
		for part: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			part.material_override = Props.scooter_coat(Vector3(3,0,1))
			if part.name.begins_with("Axle"): parts.wheels.append(part)
		parts.radius = .235
		var courier := (load(DIR+"courier.glb") as PackedScene).instantiate() as Node3D
		body.add_child(courier)
		parts.passenger = courier.find_children("*","MeshInstance3D",true,false)[0]
		var hat := (load("res://assets/models/u14/helmet.glb") as PackedScene).instantiate() as Node3D
		hat.position = Vector3(0,1.425,-.134)
		body.add_child(hat)
		front = Vector3(0,.78,.58)
		tail = Vector3(0,.67,-.88)
	elif kind=="sedan":
		body = (load("res://assets/models/car.glb") as PackedScene).instantiate() as Node3D
		body.scale = Vector3(.79,.78,1.0)
		for wheel: Node3D in body.find_children("wheel-*","Node3D",true,false): parts.wheels.append(wheel)
		parts.radius = .385
	else:
		body = Cars.scene("van:d99536" if kind=="taxi" else "van:287e83").instantiate() as Node3D
		for wheel: Node3D in body.get_children():
			if wheel.name.begins_with("wheel-"): parts.wheels.append(wheel)
			if wheel is MeshInstance3D: parts.trim.append(wheel)
	model.add_child(body)
	for mesh: GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: int in ([1] if kind=="scooter" else [-1,1]):
		var head := Cars._lamp(front*Vector3(side,1,1),0.0,Color("ffebbd"),1.48,5.8)
		var brake := Cars._lamp(tail*Vector3(side,1,1),PI,Color("ff3223"),.78,4.2)
		model.add_child(head)
		model.add_child(brake)
		parts.front.append(head)
		parts.back.append(brake)
	var shade := Shade.new()
	model.add_child(shade)
	shade.position.y = .028
	shade.scale = Vector3(2.6,1,12.0) if kind=="bus" else Vector3(.72,1,2.4) if kind=="scooter" else Vector3(2.2,1,5.2)
	return parts


func _present(focus: Vector3) -> void:
	var candidates: Array[Dictionary] = []
	for row: Dictionary in fleet:
		row.range = focus.distance_to(row.position)
		if float(row.range)<_far: candidates.append(row)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.range<b.range)
	if candidates.size()>_budget: candidates.resize(_budget)
	for row: Dictionary in fleet:
		if row.draw.is_empty() or candidates.has(row): continue
		row.draw.model.visible = false
		_pool[row.kind].append(row.draw)
		row.draw = {}
	for i: int in candidates.size():
		var row: Dictionary = candidates[i]
		var kind := str(row.kind)
		if row.draw.is_empty():
			if not _pool.has(kind): _pool[kind] = []
			row.draw = _new_visual(kind) if _pool[kind].is_empty() else _pool[kind].pop_back()
			row.draw.model.rotation.y = atan2(row.forward.x,row.forward.z)
			row.draw.model.visible = true
		row.detail = i<_detail and float(row.range)<34
		for lamp: Node3D in row.draw.trim: lamp.visible = row.detail
		_follow(row,0)


func step(delta: float, player: Node3D) -> void:
	if not is_instance_valid(player): return
	clock += delta
	_think += delta
	_walk(delta,player)
	var focus := player.global_position
	if _think>=THINK or clock<=delta:
		var config: Dictionary = get_parent().get_parent().get("_device_settings") if "_device_settings" in get_parent().get_parent() else {}
		_detail = clampi(int(config.get("max_traffic",2)),1,5)
		_budget = 4+_detail
		_far = minf(float(config.get("prop_distance",68)),89.0)
		for i: int in lamps.size(): lamps[i].set_shader_parameter("lit",_phase(i%2))
		for row: Dictionary in fleet:
			_constraints(row,focus)
			if row.draw.is_empty(): _follow(row,_think)
		_present(focus)
		_think = 0.0
	for row: Dictionary in fleet:
		if not row.draw.is_empty(): _follow(row,delta)


func snapshot() -> Dictionary:
	var vehicles := []
	var on_foot := []
	for row: Dictionary in fleet:
		if not row.draw.is_empty():
			vehicles.append({"kind":row.kind,"at":str(row.position),"speed":snappedf(row.speed,.01),
				"reason":row.reason,"detail":row.detail,"flash":row.flash>clock,"side":row.side,"stops":row.stops})
	for person: Dictionary in walkers:
		if person.body.visible:
			on_foot.append({"at":str(person.body.position),"vendor":person.axis<0,"walking":person.walking,
				"crossed":person.crossed,"motion":person.motion.current})
	return {"clock":clock,"vehicles":vehicles,"walkers":on_foot,"signals":[_phase(0),_phase(1)],
		"horn":_calls,"limit":_budget,"near":_detail,"range":_far}
