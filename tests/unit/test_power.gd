extends GutTest

const NODE_IDS: Array[StringName] = [&"power.generator", &"power.turbine", &"power.steam", &"power.coolant"]
const MAX_DRAW_CALLS := 40
const MAX_TRIANGLES := 400000


func _monitor(source_id: StringName) -> JouleMonitor:
	var monitor := JouleMonitor.new()
	add_child_autofree(monitor)
	monitor.show_source(EnergySource.by_id(source_id))
	return monitor


## Machine, plant and outlet as the hall would place them.
func _scene(variant: StringName) -> Dictionary:
	var machine := TokamakBuilder.build(TokamakSpec.for_variant(variant))
	add_child_autofree(machine)
	var bounds := AABB()
	for node in machine.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	var radius := maxf(bounds.size.x, bounds.size.z) * 0.5
	var wall := PowerPlantBuilder.tokamak_wall_radius(TokamakSpec.for_variant(variant))
	var plant := PowerPlantBuilder.build(PowerPlantSpec.new(), radius, bounds.position.y - 0.05, null, wall)
	add_child_autofree(plant)
	var outlet := DemoOutlet.new()
	add_child_autofree(outlet)
	outlet.position = plant.outlet_position
	return {"machine": machine, "plant": plant, "outlet": outlet, "radius": radius}


func test_makers_come_first_and_every_number_names_its_source() -> void:
	var ids: Array[StringName] = []
	for source in EnergySource.all():
		ids.append(source.id)
		assert_true(source.source == TokamakSpec.ESTIMATED or source.source.begins_with("https://"), String(source.id))
		assert_ne(source.line, "", String(source.id))
	assert_eq(ids, [&"socket", &"diesel", &"sparc", &"iter", &"arc", &"fission", &"hoover", &"aa",
			&"uranium_pellet", &"fusion_gram", &"spherical"] as Array[StringName])


func test_tokamak_outputs_follow_their_spec() -> void:
	var share := EnergySource.HEAT_TO_ELECTRIC_SHARE
	assert_almost_eq(EnergySource.by_id(&"iter").joules, TokamakSpec.iter().num("fusion_power") * 1.0e6 * share, 1.0)
	assert_almost_eq(EnergySource.by_id(&"sparc").joules, TokamakSpec.sparc().num("fusion_power") * 1.0e6 * share, 1.0)
	assert_eq(EnergySource.by_id(&"spherical").joules, 0.0)


func test_durations_read_as_words() -> void:
	assert_eq(EnergySource.plain_duration(0.000028), "28 millionths of a second")
	assert_eq(EnergySource.plain_duration(0.009), "9 thousandths of a second")
	assert_eq(EnergySource.plain_duration(1.0), "1 second")
	assert_eq(EnergySource.plain_duration(648.0), "11 minutes")
	assert_eq(EnergySource.plain_duration(3.0 * 31557600.0), "3 years")
	assert_eq(EnergySource.plain_duration(INF), "forever")


func test_a_gram_of_fuel_is_about_eleven_minutes_of_iter_heat() -> void:
	assert_string_contains(EnergySource.by_id(&"fusion_gram").match_line(), "11 minutes")
	assert_string_contains(EnergySource.by_id(&"aa").match_line(), "8 seconds")


func test_readings_fit_four_digits() -> void:
	assert_eq(JouleMonitor.reading(1800.0), ["1800", "J"])
	assert_eq(JouleMonitor.reading(14000.0), ["14", "kJ"])
	assert_eq(JouleMonitor.reading(1.65e8), ["165", "MJ"])
	assert_eq(JouleMonitor.reading(3.24e11), ["324", "GJ"])
	for source in EnergySource.all():
		assert_lt(String(JouleMonitor.reading(source.joules)[0]).length(), 5, String(source.id))


func test_a_held_total_is_counted_to_and_never_passed() -> void:
	var monitor := _monitor(&"aa")
	for i in 200:
		monitor.advance(0.1)
	assert_eq(monitor.count_joules, 14000.0)


func test_a_maker_counts_by_the_second_and_a_pause_changes_nothing() -> void:
	var monitor := _monitor(&"iter")
	monitor.advance(2.0)
	assert_almost_eq(monitor.count_joules, 3.3e8, 1.0)
	monitor.advance(0.0)
	assert_almost_eq(monitor.count_joules, 3.3e8, 1.0)
	monitor.reset_count()
	assert_eq(monitor.count_joules, 0.0)


func test_pulling_the_plug_stops_the_monitor() -> void:
	var outlet := DemoOutlet.new()
	add_child_autofree(outlet)
	outlet.monitor.show_source(EnergySource.by_id(&"iter"))
	outlet.set_plugged(false, true)
	assert_false(outlet.monitor.live)
	outlet.monitor.advance(1.0)
	assert_eq(outlet.monitor.count_joules, 0.0)
	outlet.set_plugged(true, true)
	assert_true(outlet.monitor.live)


func test_every_power_id_has_a_node_and_an_entry() -> void:
	var scene := _scene(&"iter")
	var plant: PowerPlant = scene.plant
	for id in NODE_IDS:
		assert_not_null(plant.part(id), String(id))
		assert_eq(plant.part(id).id, id)
		assert_not_null(KnowledgeEntry.load_entry(id), String(id))
	var outlet_part := scene.outlet.get_node("power_outlet") as InteractiveViewerPart
	assert_eq(outlet_part.id, DemoOutlet.ID)
	assert_not_null(KnowledgeEntry.load_entry(DemoOutlet.ID))


func test_the_plant_stands_clear_of_every_machine() -> void:
	for variant in TokamakSpec.VARIANTS:
		var scene := _scene(variant)
		var plant: PowerPlant = scene.plant
		var radius: float = scene.radius
		for id in NODE_IDS:
			for box: AABB in plant.boxes[id]:
				var near := Vector2(clampf(0.0, box.position.x, box.end.x), clampf(0.0, box.position.z, box.end.z))
				assert_gt(near.length(), radius, "%s %s %s" % [variant, id, box])
		for wall in plant.wall_boxes:
			var near := Vector2(clampf(0.0, wall.position.x, wall.end.x), clampf(0.0, wall.position.z, wall.end.z))
			assert_gt(near.length(), radius, "%s wall %s" % [variant, wall])


func test_flow_paths_join_end_to_end() -> void:
	var plant: PowerPlant = _scene(&"iter").plant
	var out := plant.flow_paths[&"coolant_out"]
	var back := plant.flow_paths[&"coolant_back"]
	var steam := plant.flow_paths[&"steam"]
	var cable := plant.flow_paths[&"cable"]
	var tank: AABB = plant.boxes[&"power.steam"][0]
	assert_true(tank.has_point(out[-1]), "the hot water ends in the cut steam generator")
	assert_true(tank.has_point(back[0]), "and comes back out of it")
	assert_true(tank.grow(0.5).has_point(steam[0]), "which is where the steam starts")
	assert_lt(Vector2(out[0].x, out[0].z).length(), plant.machine_radius, "the loop starts in the machine")
	assert_lt(Vector2(back[-1].x, back[-1].z).length(), plant.machine_radius, "and ends there")
	assert_true(plant.bounds_of(&"power.turbine").grow(0.1).has_point(steam[-1]), "steam ends in the turbine")
	assert_true(plant.bounds_of(&"power.generator").grow(1.0).has_point(cable[0]), "cable leaves the generator")
	var post := plant.outlet_position + Vector3(DemoOutlet.POST_X, 0.0, 0.0)
	assert_lt(Vector2(cable[-1].x - post.x, cable[-1].z - post.z).length(), 0.1, "cable ends at the post")


func test_the_coolant_pipes_meet_every_machine() -> void:
	for variant in TokamakSpec.VARIANTS:
		var scene := _scene(variant)
		var plant: PowerPlant = scene.plant
		var wall := PowerPlantBuilder.tokamak_wall_radius(TokamakSpec.for_variant(variant))
		for end: Vector3 in [plant.flow_paths[&"coolant_out"][0], plant.flow_paths[&"coolant_back"][-1]]:
			assert_between(Vector2(end.x, end.z).length(), wall - 0.5, wall, "%s reaches the wall" % variant)
			assert_lt(absf(end.y), -plant.floor_height, "%s within the machine's height" % variant)


func test_the_plant_is_cheap_to_draw() -> void:
	var scene := _scene(&"iter")
	var draw_calls := 0
	var triangles := 0
	for node in scene.plant.find_children("*", "GeometryInstance3D", true, false):
		draw_calls += 1
		if node is MultiMeshInstance3D:
			triangles += MeshProbe.triangles(node.multimesh.mesh) * node.multimesh.instance_count
		else:
			triangles += MeshProbe.triangles(node.mesh)
	gut.p("plant: %d draw calls, %d triangles, machine radius %.2f" % [draw_calls, triangles, scene.radius])
	assert_lt(draw_calls, MAX_DRAW_CALLS + 1)
	assert_lt(triangles, MAX_TRIANGLES + 1)


func test_the_shaft_turns_about_its_own_axis() -> void:
	var plant: PowerPlant = _scene(&"iter").plant
	assert_eq(plant.shaft.position.x, 0.0)
	assert_eq(plant.shaft.get_child_count(), 2, "the rotor and the blades")


func test_each_stop_sees_its_subject() -> void:
	for variant in TokamakSpec.VARIANTS:
		var scene := _scene(variant)
		var plant: PowerPlant = scene.plant
		var stations := PowerTrace.stations(plant, scene.outlet, scene.machine, MachineDesign.of(variant))
		var ids: Array[StringName] = []
		for station in stations:
			ids.append(station.id)
		assert_eq(ids, [&"power.outlet", &"power.generator", &"power.turbine", &"power.steam", &"power.coolant",
				&"tokamak.blanket", &"tokamak.plasma"] as Array[StringName])
		for station: PowerTraceStation in stations.slice(1, 5):
			var eye := station.camera_position()
			assert_gt(eye.y, plant.floor_height + 1.0, "%s %s above the floor" % [variant, station.id])
			for wall in plant.wall_boxes:
				assert_null(wall.intersects_segment(eye, station.focus), "%s %s behind a wall" % [variant, station.id])
			for other: StringName in plant.boxes:
				if other == station.id:
					continue
				for box: AABB in plant.boxes[other]:
					assert_null(box.intersects_segment(eye, station.focus), "%s %s behind %s" % [variant, station.id, other])
			# The machine, as a solid cylinder on its axis.
			for i in 100:
				var point := eye.lerp(station.focus, i / 100.0)
				assert_gt(Vector2(point.x, point.z).length(), scene.radius, "%s %s behind the machine" % [variant, station.id])
