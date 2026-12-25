extends GutTest


func _square() -> PackedVector2Array:
	return TokamakSection.rectangle(Vector2(2.0, -0.5), Vector2(3.0, 0.5))


func test_full_revolution_has_the_volume_of_its_ring() -> void:
	var mesh := SolidSweep.revolve(_square(), 0.0, TAU, 128)
	assert_almost_eq(MeshProbe.volume(mesh), PI * (9.0 - 4.0), 0.05)
	assert_eq(MeshProbe.open_edges(mesh), 0)


func test_bevelled_sector_is_closed_and_faces_outward() -> void:
	var mesh := SolidSweep.revolve(_square(), 0.0, PI / 3.0, 12, 0.05, 0.02)
	assert_eq(MeshProbe.open_edges(mesh), 0)
	assert_eq(MeshProbe.inward_triangles(mesh), 0)
	assert_between(MeshProbe.volume(mesh), 2.3, PI * 5.0 / 6.0)


func test_bevel_adds_faces_without_growing_the_solid() -> void:
	var sharp := SolidSweep.revolve(_square(), 0.0, 1.0, 8)
	var bevelled := SolidSweep.revolve(_square(), 0.0, 1.0, 8, 0.08)
	assert_gt(MeshProbe.triangles(bevelled), MeshProbe.triangles(sharp))
	assert_true(sharp.get_aabb().grow(0.001).encloses(bevelled.get_aabb()))


func test_swept_ring_is_closed_and_faces_outward() -> void:
	var section := TokamakSection.new(TokamakSpec.iter())
	var inner := section.coil_outline(true)
	var outer := section.coil_outline(false)
	var half := PackedFloat32Array()
	half.resize(inner.size())
	half.fill(0.4)
	var mesh := SolidSweep.swept_ring(inner, outer, half, half, 0.08)
	assert_eq(MeshProbe.open_edges(mesh), 0)
	assert_eq(MeshProbe.inward_triangles(mesh), 0)
