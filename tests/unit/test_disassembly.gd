extends GutTest

var _disassembly: MachineDisassembly
var _machine: Node3D


func _build(variant: StringName) -> void:
	_machine = TokamakBuilder.build(TokamakSpec.for_variant(variant))
	add_child_autofree(_machine)
	_disassembly = MachineDisassembly.new()
	add_child_autofree(_disassembly)
	var parts: Array[MachinePart] = []
	for child in _machine.get_children():
		parts.append(child)
	_disassembly.set_machine(parts, false)


func _settle(step: float = 1.0 / 60.0) -> void:
	for i in 2000:
		_disassembly.step(step)
		if _disassembly.is_settled():
			return
	fail_test("never settled")


func _positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for instance in _machine.find_children("*", "MeshInstance3D", true, false):
		out.append((instance as MeshInstance3D).global_position)
	return out


# Each piece of each part as the (radius, height) rectangle its solid of revolution occupies.
func _sections() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part in _disassembly.parts():
		var solids := part.pieces()
		if solids.is_empty():
			solids = [part]
		for piece in solids:
			var least := Vector2(INF, INF)
			var most := Vector2(-INF, -INF)
			for instance in piece.mesh_instances():
				for vertex in MeshProbe.vertices(instance.mesh):
					var at := instance.global_transform * vertex
					var flat := Vector2(Vector2(at.x, at.z).length(), at.y)
					least = least.min(flat)
					most = most.max(flat)
			out.append({"id": part.id, "rect": Rect2(least, most - least)})
	return out


func test_taking_apart_and_putting_back_returns_exactly_to_the_start() -> void:
	_build(&"iter")
	var home := _positions()
	EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
	_settle()
	assert_ne(_positions(), home)
	EventBus.emit(MachineEvents.PutBackAsked.new())
	_settle()
	assert_eq(_positions(), home)


func test_frame_rate_does_not_change_where_a_part_is() -> void:
	_build(&"sparc")
	EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
	for i in 30:
		_disassembly.step(1.0 / 30.0)
	var slow := _disassembly.progress_of(&"tokamak.magnets.toroidal")
	EventBus.emit(MachineEvents.PutBackAsked.new())
	_settle()
	EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
	for i in 90:
		_disassembly.step(1.0 / 90.0)
	assert_almost_eq(_disassembly.progress_of(&"tokamak.magnets.toroidal"), slow, 0.03)


func test_parts_come_apart_from_the_outside_in() -> void:
	_build(&"iter")
	EventBus.emit(MachineEvents.SpreadAsked.new(0.2))
	_settle()
	assert_gt(_disassembly.progress_of(&"tokamak.cryostat"), 0.5)
	assert_eq(_disassembly.progress_of(&"tokamak.divertor"), 0.0)
	assert_eq(_disassembly.progress_of(&"tokamak.plasma"), 0.0)


func test_no_two_parts_overlap_when_fully_apart() -> void:
	for variant in TokamakSpec.VARIANTS:
		_build(variant)
		EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
		_settle()
		var sections := _sections()
		var clashes: Dictionary = {}
		for i in sections.size():
			for j in i:
				var a: Dictionary = sections[i]
				var b: Dictionary = sections[j]
				if a.id != b.id and (a.rect as Rect2).intersects(b.rect):
					clashes["%s / %s" % [a.id, b.id]] = [a.rect, b.rect]
		assert_eq(clashes, {}, String(variant))
		_disassembly.free()
		_machine.free()


func test_clicking_a_part_toggles_only_that_part() -> void:
	_build(&"iter")
	var vessel: MachinePart
	for part in _disassembly.parts():
		if part.id == &"tokamak.vessel":
			vessel = part
	vessel.pieces()[0].activate()
	_settle()
	assert_eq(_disassembly.selected, &"tokamak.vessel")
	assert_eq(_disassembly.progress_of(&"tokamak.vessel"), 1.0)
	assert_eq(_disassembly.progress_of(&"tokamak.blanket"), 0.0)
	vessel.activate()
	_settle()
	assert_eq(_disassembly.progress_of(&"tokamak.vessel"), 0.0)


func _ghosts() -> Array[StringName]:
	var out: Array[StringName] = []
	for part in _disassembly.parts():
		var clear := 0
		for mesh in part.mesh_instances():
			clear += int(mesh.transparency > 0.5)
		if clear > 0:
			assert_eq(clear, part.mesh_instances().size(), "%s is clear as a whole" % part.id)
			for piece in part.pieces():
				assert_eq(piece.collision_layer, 0, "clicks pass a ghost")
			out.append(part.id)
	return out


func _click(id: StringName) -> void:
	for part in _disassembly.parts():
		if part.id == id:
			part.activate()
	_settle()


func test_a_part_pulled_out_alone_ghosts_what_it_passes_through() -> void:
	_build(&"iter")
	_click(&"tokamak.vessel")
	assert_eq(_ghosts(), [&"tokamak.cryostat", &"tokamak.magnets.poloidal", &"tokamak.magnets.toroidal"]
			as Array[StringName])
	_click(&"tokamak.vessel")
	assert_eq(_ghosts(), [] as Array[StringName])
	for part in _disassembly.parts():
		for piece in part.pieces():
			assert_eq(piece.collision_layer, 1, "solid again, so clickable again")


func test_nothing_is_ghosted_once_it_is_out_of_the_way() -> void:
	_build(&"iter")
	EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
	_settle()
	_click(&"tokamak.blanket")
	assert_eq(_ghosts(), [] as Array[StringName])


func test_every_part_a_part_passes_through_exists_and_moves_out_first() -> void:
	_build(&"iter")
	var earlier: Array[StringName] = []
	for part in _disassembly.parts():
		for id in part.passes_through:
			assert_has(earlier, id, "%s passes %s" % [part.id, id])
		earlier.append(part.id)


func test_a_ray_through_a_ring_hole_hits_no_ring() -> void:
	_machine = TokamakBuilder.build(TokamakSpec.iter())
	add_child_autofree(_machine)
	for part: MachinePart in _machine.get_children():
		if part.id != &"tokamak.magnets.poloidal":
			part.free()
	await wait_physics_frames(3)
	var space := _machine.get_world_3d().direct_space_state
	var down := func(radius: float) -> Dictionary:
		var query := PhysicsRayQueryParameters3D.create(Vector3(0, 40, -radius), Vector3(0, -40, -radius))
		query.collide_with_areas = true
		return space.intersect_ray(query)
	assert_true(down.call(2.5).is_empty(), "through the hole")
	assert_false(down.call(4.1).is_empty(), "on the ring")
