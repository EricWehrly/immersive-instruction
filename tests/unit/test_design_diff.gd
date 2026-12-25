extends GutTest


func _built(design: StringName) -> Node3D:
	if design == DesignDiff.FISSION:
		return FissionBuilder.build(FissionSpec.pwr())
	return TokamakBuilder.build(TokamakSpec.for_variant(design))


func _swap(from: StringName, to: StringName) -> DesignSwap:
	var swap := DesignSwap.new()
	add_child_autofree(swap)
	swap.make(_built(from), _built(to), DesignDiff.between(from, to))
	return swap


func _pairs() -> Array:
	var out := []
	for from in DesignDiff.DESIGNS:
		for to in DesignDiff.DESIGNS:
			if from != to:
				out.append([from, to])
	return out


func _finish(swap: DesignSwap) -> void:
	for i in 1200:
		swap.advance(1.0 / 60.0)
		if swap.is_settled():
			return
	fail_test("did not settle")


# What is on show, as "0:id" from the first machine and "1:id" from the second.
func _shown(swap: DesignSwap) -> Array:
	var out := []
	for side in 2:
		for part: MachinePart in swap.get_child(side).get_children():
			if part.present and part.visible:
				out.append("%d:%s" % [side, part.id])
				assert_eq(part.position, Vector3.ZERO, "%s not home" % part.id)
	out.sort()
	return out


func _expected(from: StringName, to: StringName, done: int) -> Array:
	var steps := DesignDiff.between(from, to)
	var here := DesignDiff.parts_of(from)
	var out := []
	for i in done:
		here.erase(steps[i].leaves)
	for id in here:
		out.append("0:%s" % id)
	for i in done:
		if steps[i].arrives != &"":
			out.append("1:%s" % steps[i].arrives)
	out.sort()
	return out


func test_every_pair_takes_every_part_across_and_says_why() -> void:
	for pair: Array in _pairs():
		var label := "%s to %s" % pair
		var leaves := []
		var arrives := []
		for step in DesignDiff.between(pair[0], pair[1]):
			assert_ne(step.text, "", "%s %s/%s" % [label, step.leaves, step.arrives])
			assert_true(step.leaves != &"" or step.arrives != &"", label)
			if step.leaves != &"":
				leaves.append(step.leaves)
			if step.arrives != &"":
				arrives.append(step.arrives)
		for side: Array in [[leaves, pair[0]], [arrives, pair[1]]]:
			var found: Array = side[0]
			var wanted: Array = DesignDiff.parts_of(side[1])
			found.sort()
			wanted.sort()
			assert_eq(found, wanted, label)


func test_the_other_way_round_is_the_same_steps_backwards() -> void:
	for pair: Array in _pairs():
		var there := DesignDiff.between(pair[0], pair[1])
		var back := DesignDiff.between(pair[1], pair[0])
		assert_eq(back.size(), there.size())
		for i in there.size():
			var other := back[back.size() - 1 - i]
			assert_eq([other.leaves, other.arrives, other.text], [there[i].arrives, there[i].leaves, there[i].text])


func test_each_design_lists_the_parts_its_builder_makes() -> void:
	for design in DesignDiff.DESIGNS:
		var machine := _built(design)
		var made: Array = machine.get_children().map(func(part: MachinePart) -> StringName: return part.id)
		var listed: Array = DesignDiff.parts_of(design)
		made.sort()
		listed.sort()
		assert_eq(made, listed, String(design))
		machine.free()


func test_stepping_forward_and_back_shows_the_right_parts() -> void:
	for pair: Array in _pairs():
		var swap := _swap(pair[0], pair[1])
		var count := swap.steps().size()
		var order := range(count + 1)
		var down := range(count)
		down.reverse()
		order.append_array(down)
		for done: int in order:
			swap.set_step(done)
			_finish(swap)
			assert_eq(_shown(swap), _expected(pair[0], pair[1], done), "%s to %s at %d" % [pair[0], pair[1], done])
		swap.free()


func test_only_the_step_s_parts_move() -> void:
	var swap := _swap(&"iter", DesignDiff.FISSION)
	swap.set_step(1)
	for i in 20:
		swap.advance(1.0 / 60.0)
	assert_false(swap.is_settled())
	var moving: Array = [&"tokamak.plasma", &"fission.fuel"]
	for side in 2:
		for part: MachinePart in swap.get_child(side).get_children():
			if part.id in moving:
				continue
			assert_eq(part.present, side == 0, String(part.id))
			if not part.present:
				continue
			for piece in part.pieces():
				assert_eq(piece.position, Vector3.ZERO, String(part.id))


func test_tokamaks_are_matched_while_stepping_and_true_at_the_end() -> void:
	var swap := _swap(&"iter", &"spherical")
	var matched := 6.2 / 0.94
	assert_almost_eq(swap.shown_scale, matched, matched * 0.02)
	swap.settle_true_size()
	assert_almost_eq(swap.shown_scale, matched, matched * 0.02, "not before the last step")
	swap.set_step(swap.steps().size())
	_finish(swap)
	assert_almost_eq(swap.shown_scale, matched, matched * 0.02)
	swap.settle_true_size()
	assert_false(swap.is_settled())
	_finish(swap)
	assert_eq(swap.shown_scale, 1.0)
	swap.set_step(0)
	_finish(swap)
	assert_almost_eq(swap.shown_scale, matched, matched * 0.02, "matched again on the way back")


func test_every_pair_ends_at_true_size_and_fission_never_leaves_it() -> void:
	for pair: Array in _pairs():
		var swap := _swap(pair[0], pair[1])
		if pair.has(DesignDiff.FISSION):
			assert_eq(swap.shown_scale, 1.0)
		swap.set_step(swap.steps().size(), true)
		swap.settle_true_size()
		_finish(swap)
		assert_eq(swap.shown_scale, 1.0, "%s to %s" % pair)
		assert_eq((swap.get_child(1) as Node3D).scale, Vector3.ONE)
		swap.free()
