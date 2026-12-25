extends GutTest

const ALL_IDS: Array[StringName] = [&"tokamak.cryostat", &"tokamak.magnets.poloidal", &"tokamak.magnets.toroidal",
		&"tokamak.magnets.solenoid", &"tokamak.vessel", &"tokamak.blanket", &"tokamak.divertor", &"tokamak.plasma"]


func _built(variant: StringName) -> Node3D:
	var machine := TokamakBuilder.build(TokamakSpec.for_variant(variant))
	add_child_autofree(machine)
	return machine


func _part(machine: Node3D, id: StringName) -> MachinePart:
	for child: MachinePart in machine.get_children():
		if child.id == id:
			return child
	return null


func test_each_design_has_its_parts() -> void:
	for variant in TokamakSpec.VARIANTS:
		var expected := ALL_IDS.duplicate()
		if variant == &"spherical":
			expected.erase(&"tokamak.cryostat")
		var found: Array[StringName] = []
		for child: MachinePart in _built(variant).get_children():
			found.append(child.id)
		found.sort()
		expected.sort()
		assert_eq(found, expected, String(variant))


func test_every_spec_number_names_its_source() -> void:
	for variant in TokamakSpec.VARIANTS:
		var spec := TokamakSpec.for_variant(variant)
		for key: String in spec.entries:
			var source := spec.source(key)
			assert_true(source == TokamakSpec.ESTIMATED or source.begins_with("https://"), "%s.%s" % [variant, key])


func test_iter_plasma_volume_matches_the_published_one() -> void:
	var machine := _built(&"iter")
	var plasma: MeshInstance3D = _part(machine, &"tokamak.plasma").mesh_instances()[0]
	var published := TokamakSpec.iter().num("plasma_volume")
	assert_almost_eq(MeshProbe.volume(plasma.mesh), published, published * 0.03)


func test_built_sizes_are_the_spec_sizes() -> void:
	for variant in TokamakSpec.VARIANTS:
		var spec := TokamakSpec.for_variant(variant)
		var machine := _built(variant)
		var coil: MeshInstance3D = _part(machine, &"tokamak.magnets.toroidal").mesh_instances()[0]
		var box := coil.mesh.get_aabb()
		assert_almost_eq(box.size.y, spec.num("tf_half_height") * 2.0, 0.02, "coil height")
		assert_almost_eq(box.position.z, spec.num("tf_inner_radius"), 0.02, "coil inner edge")
		assert_almost_eq(box.end.z, spec.num("tf_outer_radius"), 0.02, "coil outer edge")
		var coils := _part(machine, &"tokamak.magnets.toroidal").pieces()
		assert_eq(coils.size(), spec.count("tf_count"))
		assert_eq(_part(machine, &"tokamak.magnets.poloidal").pieces().size(), spec.rings().size())
		assert_eq(_part(machine, &"tokamak.magnets.solenoid").pieces().size(), spec.count("solenoid_modules"))


func test_every_mesh_is_closed_and_faces_outward() -> void:
	for variant in TokamakSpec.VARIANTS:
		var seen: Dictionary = {}
		for part: MachinePart in _built(variant).get_children():
			for instance in part.mesh_instances():
				if seen.has(instance.mesh):
					continue
				seen[instance.mesh] = true
				var label := "%s %s #%d" % [variant, part.id, seen.size()]
				assert_eq(MeshProbe.open_edges(instance.mesh), 0, label + " open edges")
				assert_eq(MeshProbe.inward_triangles(instance.mesh), 0, label + " inward faces")
				assert_gt(MeshProbe.volume(instance.mesh), 0.0, label + " volume")


func test_repeated_pieces_share_their_mesh() -> void:
	var machine := _built(&"iter")
	for id: StringName in [&"tokamak.magnets.toroidal", &"tokamak.vessel", &"tokamak.blanket", &"tokamak.divertor"]:
		var meshes: Dictionary = {}
		for instance in _part(machine, id).mesh_instances():
			meshes[instance.mesh] = true
		assert_lte(meshes.size(), 2, String(id))


# The smallest distance from any point of `points` to the closed outline `from`.
func _gap(points: PackedVector2Array, from: PackedVector2Array) -> float:
	var out := INF
	for point in points:
		for i in from.size():
			var near := Geometry2D.get_closest_point_to_segment(point, from[i], from[(i + 1) % from.size()])
			out = minf(out, point.distance_to(near))
	return out


func _count_inside(points: PackedVector2Array, outline: PackedVector2Array) -> int:
	var inside := 0
	for point in points:
		if Geometry2D.is_point_in_polygon(point, outline):
			inside += 1
	return inside


func test_nested_shells_clear_each_other() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var spec := section.spec
		var label := String(variant)
		var plasma := section.plasma_outline(240)
		var blanket := section.wall_outline(section.blanket_inner(), 240)
		assert_eq(_count_inside(blanket, plasma), 0, label + " blanket in plasma")
		assert_gt(_gap(blanket, plasma), spec.num("plasma_gap") * 0.8, label + " blanket/plasma")
		var divertor := section.divertor_profile()
		assert_eq(_count_inside(divertor, plasma), 0, label + " divertor in plasma")
		assert_gt(_gap(divertor, plasma), spec.num("plasma_gap") * 0.8, label + " divertor/plasma")
		var blanket_back := section.wall_outline(section.blanket_outer(), 240)
		var vessel := section.wall_outline(section.vessel_inner(), 240)
		assert_eq(_count_inside(vessel, blanket_back), 0, label + " vessel in blanket")
		# Offsets are taken along the plasma's normal, so the slopes of the divertor trench are narrower.
		assert_gt(_gap(vessel, blanket_back), spec.num("vessel_gap") * 0.6, label + " vessel/blanket")
		var skin := section.wall_outline(section.vessel_outer(), 240)
		var bore := section.coil_outline(true)
		assert_eq(_count_inside(skin, bore), skin.size(), label + " vessel outside the coil bore")
		assert_gt(_gap(skin, bore), 0.0, label + " vessel/coil")


func test_solenoid_clears_the_coils_and_the_vessel() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var spec := section.spec
		var limit := spec.num("tf_inner_radius")
		# A spherical tokamak's solenoid is wound round the centre column, inside the coil's bore.
		if spec.num("solenoid_inner") > limit:
			limit = INF
			for i in spec.count("solenoid_modules"):
				assert_gt(spec.num("solenoid_inner"), spec.num("tf_bore_radius"), "solenoid/coil leg")
				for point in section.solenoid_profile(i):
					assert_true(Geometry2D.is_point_in_polygon(point, section.coil_outline(true)), "solenoid/coil")
		assert_lt(spec.num("solenoid_outer"), limit, String(variant))
		var vessel_inboard := INF
		for point in section.wall_outline(section.vessel_outer(), 240):
			vessel_inboard = minf(vessel_inboard, point.x)
		assert_lt(spec.num("solenoid_outer"), vessel_inboard, String(variant) + " solenoid/vessel")


func test_neighbouring_coils_never_meet() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var spread := tan(PI / section.spec.count("tf_count"))
		for bore: bool in [true, false]:
			for point in section.coil_outline(bore):
				assert_lt(section.coil_half_width(point.x), point.x * spread, String(variant))


func test_rings_clear_the_coils_and_the_cryostat() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var spec := section.spec
		# The coil with its outer band.
		var coil := SolidSweep.inset(section.coil_outline(false), -spec.num("tf_width") * 0.06)
		var rings := spec.rings()
		for i in rings.size():
			var profile := TokamakSection.ring_profile(rings[i])
			var label := "%s ring %d" % [variant, i]
			assert_eq(Geometry2D.intersect_polygons(profile, coil).size(), 0, label + " cuts a coil")
			for j in i:
				assert_eq(Geometry2D.intersect_polygons(profile, TokamakSection.ring_profile(rings[j])).size(), 0,
						label + " cuts ring %d" % j)
			if not spec.has("cryostat_radius"):
				continue
			var ring: Vector4 = rings[i]
			var inside := spec.num("cryostat_radius") - spec.num("cryostat_wall")
			assert_lt(ring.x + ring.z * 1.1, inside, label + " cryostat wall")
			assert_lt(absf(ring.y) + ring.w, spec.num("cryostat_lid_height"), label + " cryostat lid")
		if spec.has("cryostat_radius"):
			assert_lt(spec.num("tf_outer_radius"), spec.num("cryostat_radius") - spec.num("cryostat_wall"))
			assert_lt(spec.num("tf_half_height"), spec.num("cryostat_half_height") - spec.num("cryostat_wall"))
