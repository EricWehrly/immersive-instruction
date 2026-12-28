extends GutTest

const IDS: Array[StringName] = [&"fission.containment", &"fission.shield", &"fission.vessel", &"fission.water",
		&"fission.control", &"fission.fuel"]
## Parts that stand inside one another by design: rods in the fuel's guide tubes, water round the rods.
const NESTED := [[&"fission.control", &"fission.fuel"], [&"fission.water", &"fission.control"]]


func _built() -> Node3D:
	var machine := FissionBuilder.build(FissionSpec.pwr())
	add_child_autofree(machine)
	return machine


func _parts(machine: Node3D) -> Array[MachinePart]:
	var out: Array[MachinePart] = []
	out.assign(machine.get_children())
	return out


func _part(machine: Node3D, id: StringName) -> MachinePart:
	for part in _parts(machine):
		if part.id == id:
			return part
	return null


func _disassembly(machine: Node3D) -> MachineDisassembly:
	var disassembly := MachineDisassembly.new()
	add_child_autofree(disassembly)
	disassembly.set_machine(_parts(machine), MachineDisassembly.CUT_FRONT)
	return disassembly


func _finish(disassembly: MachineDisassembly) -> void:
	for i in 600:
		disassembly.step(1.0 / 60.0)
		if disassembly.is_settled():
			return
	fail_test("did not settle")


# Triangle corners of every mesh, each with its distance from the axis and its height, in world space.
func _extent(piece: Node3D) -> Dictionary:
	var out := {"near": INF, "far": 0.0, "low": INF, "high": -INF}
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		for point in MeshProbe.vertices(mesh.mesh):
			var at := mesh.global_transform * point
			var radius := Vector2(at.x, at.z).length()
			out.near = minf(out.near, radius)
			out.far = maxf(out.far, radius)
			out.low = minf(out.low, at.y)
			out.high = maxf(out.high, at.y)
	return out


func test_parts_come_outside_in() -> void:
	assert_eq(_parts(_built()).map(func(part: MachinePart) -> StringName: return part.id), IDS)


func test_build_order_holds_every_part() -> void:
	var order := FissionBuilder.BUILD_ORDER.duplicate()
	order.sort()
	var ids := IDS.duplicate()
	ids.sort()
	assert_eq(order, ids)


func test_every_part_has_its_knowledge() -> void:
	for id: StringName in IDS + [&"fission"]:
		var entry := KnowledgeEntry.load_entry(id)
		assert_not_null(entry, String(id))
		if entry == null:
			continue
		assert_eq(entry.id, id)
		assert_ne(entry.title, "", String(id))
		assert_ne(entry.text, "", String(id))
		assert_gt(entry.asks.size(), 0, String(id))
		assert_gt(entry.sources.size(), 0, String(id))
		if id != &"fission" and id != &"fission.fuel":
			assert_ne(entry.need, "", String(id))


func test_every_spec_number_names_its_source() -> void:
	var spec := FissionSpec.pwr()
	for key: String in spec.entries:
		var source := spec.source(key)
		assert_true(source == FissionSpec.ESTIMATED or source.begins_with("https://"), key)
	assert_gt(spec.key_numbers().size(), 0)


func test_the_core_holds_the_specs_bundles_and_control_clusters() -> void:
	var spec := FissionSpec.pwr()
	assert_eq(FissionBuilder.bundle_places(spec).size(), 157)
	assert_eq(FissionBuilder.control_places(spec).size(), 69)


func test_built_sizes_are_the_spec_sizes() -> void:
	var spec := FissionSpec.pwr()
	var machine := _built()
	var fuel := _extent(_part(machine, &"fission.fuel"))
	assert_almost_eq(fuel.high - fuel.low, spec.num("fuel_length"), 0.01)
	var vessel := _extent(_part(machine, &"fission.vessel"))
	assert_almost_eq(vessel.high - vessel.low, 12.0, 0.1)
	var shell := _extent(_part(machine, &"fission.containment"))
	assert_gt(shell.far, spec.num("containment_radius"))


func test_every_mesh_is_closed_and_faces_outward() -> void:
	for part in _parts(_built()):
		for instance in part.mesh_instances():
			var label := "%s %s" % [part.id, instance.name]
			assert_eq(MeshProbe.open_edges(instance.mesh), 0, label + " open edges")
			assert_eq(MeshProbe.inward_triangles(instance.mesh), 0, label + " inward faces")


func test_no_part_reaches_into_another_at_home() -> void:
	var machine := _built()
	var fuel := _extent(_part(machine, &"fission.fuel"))
	var water := _extent(_part(machine, &"fission.water"))
	var vessel := _part(machine, &"fission.vessel")
	var shield := _extent(_part(machine, &"fission.shield"))
	var containment := _extent(_part(machine, &"fission.containment"))
	var spec := FissionSpec.pwr()
	assert_lt(fuel.far, spec.num("barrel_inner_radius") - 0.02, "fuel inside the barrel")
	assert_lt(water.far, spec.num("vessel_inner_radius"), "water inside the vessel")
	assert_lt(_extent(vessel).far, spec.num("shield_inner_radius"), "pipes inside the shield")
	assert_lt(spec.num("shield_inner_radius") - 0.001, shield.far)
	assert_lt(shield.far, spec.num("containment_radius"), "shield inside the containment")
	assert_gt(_extent(vessel).low, shield.low + 1.0, "vessel above the shield's base")
	assert_gt(shield.low, containment.low + 1.0, "shield on the containment's floor")


func _boxes_by_part(machine: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for part in _parts(machine):
		var boxes: Array[AABB] = []
		for instance in part.mesh_instances():
			boxes.append(instance.global_transform * instance.get_aabb())
		out[part.id] = boxes
	return out


func _assert_apart(machine: Node3D, label: String) -> void:
	var boxes := _boxes_by_part(machine)
	# The containment is a hollow shell round everything, so its box says nothing.
	boxes.erase(&"fission.containment")
	var ids := boxes.keys()
	for i in ids.size():
		for j in i:
			if [ids[i], ids[j]] in NESTED or [ids[j], ids[i]] in NESTED:
				continue
			for a: AABB in boxes[ids[i]]:
				for b: AABB in boxes[ids[j]]:
					assert_false(a.intersects(b), "%s: %s in %s" % [label, ids[i], ids[j]])


func test_fully_apart_nothing_overlaps() -> void:
	var machine := _built()
	var disassembly := _disassembly(machine)
	disassembly.spread_asked = 1.0
	_finish(disassembly)
	_assert_apart(machine, "apart")
	var fuel := _extent(_part(machine, &"fission.fuel"))
	assert_gt(_extent(_part(machine, &"fission.control")).low, fuel.high, "rods drawn out of the fuel")
	assert_lt(_extent(_part(machine, &"fission.water")).high, fuel.low, "water down off the fuel")
	var shell := _part(machine, &"fission.containment")
	for piece in shell.pieces():
		if piece.name != "dome":
			assert_gt(absf(piece.position.x), 9.0, "containment out of the way")


func test_the_lid_lifts_before_the_pot_moves() -> void:
	var vessel := _part(_built(), &"fission.vessel")
	vessel.set_progress(FissionBuilder.HEAD_FIRST * 0.9)
	var pieces := vessel.pieces()
	assert_eq(pieces[0].position, Vector3.ZERO, "pot")
	assert_gt(pieces[1].position.y, 0.0, "head")
	vessel.set_progress(1.0)
	assert_eq(pieces[0].position, Vector3.DOWN * FissionBuilder.POT_DOWN)


func test_builds_up_one_part_at_a_time_from_the_fuel() -> void:
	var machine := _built()
	var disassembly := _disassembly(machine)
	var assembly := MachineAssembly.new(disassembly)
	add_child_autofree(assembly)
	assembly.mode = MachineEvents.Mode.BUILD
	assembly.set_machine(FissionBuilder.BUILD_ORDER)
	for step in FissionBuilder.BUILD_ORDER.size():
		assembly.step = step + 1
		assembly.set_machine(FissionBuilder.BUILD_ORDER)
		_finish(disassembly)
		var waiting := assembly.waiting()
		for part in _parts(machine):
			var index := FissionBuilder.BUILD_ORDER.find(part.id)
			assert_eq(part.present, index <= step or part.id == waiting, "step %d %s" % [step + 1, part.id])
			assert_eq(disassembly.progress_of(part.id) > 0.99, part.id == waiting and part.id != &"fission.fuel",
					"step %d %s out" % [step + 1, part.id])


func test_within_the_drawing_budget() -> void:
	var machine := _built()
	var draws := 0
	var triangles := 0
	for part in _parts(machine):
		part.set_cutaway(0.0)
		for instance in part.mesh_instances():
			if instance.visible:
				draws += 1
				triangles += MeshProbe.triangles(instance.mesh)
	gut.p("fission, cut away: %d draw calls, %d triangles" % [draws, triangles])
	assert_lte(draws, 60)
	assert_lte(triangles, 600000)
