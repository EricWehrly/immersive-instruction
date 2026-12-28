class_name PartCarousel
extends Control
## The build steps as cards on a turning stand: the front card is the last part put in. Clicking a card or
## dragging the stand asks for that step. Only raises MachineEvents.StepAsked.

## Radians of the stand between two cards.
const STEP_ANGLE := 0.62
## Cards further than this from the front are round the back.
const SHOWN_EACH_SIDE := 2.5
const TURN_SECONDS := 0.35
## Pixels the mouse moves, held down, before a click is a drag, and pixels of drag to the next card.
const DRAG_FROM := 6.0
const DRAG_PER_CARD := 90.0

## In building order.
var cards: Array[PartCard] = []
## The card at the front.
var front := 0
## Where the stand has turned to, in cards: between two of them while turning.
var turned := 0.0:
	set(value):
		turned = value
		_lay_out()

var _made_for: Array[int] = []
var _turn: Tween
var _pressed_at := Vector2.INF
var _pressed_turned := 0.0
var _dragging := false


func _init() -> void:
	custom_minimum_size = Vector2(0, PartCard.SIZE.y + 6.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(_lay_out)


## Shows `parts`, in building order, with `step` of them in.
func show_step(parts: Array[MachinePart], step: int, edge: Color) -> void:
	var ids: Array[int] = []
	for part in parts:
		ids.append(part.get_instance_id())
	var made := ids != _made_for
	if made:
		_made_for = ids
		for card in cards:
			remove_child(card)
			card.queue_free()
		cards.clear()
		for part in parts:
			var card := PartCard.new(part, edge)
			cards.append(card)
			add_child(card)
	front = clampi(step - 1, 0, maxi(cards.size() - 1, 0))
	if _turn != null:
		_turn.kill()
	if made or not is_visible_in_tree():
		turned = front
	elif not _dragging:
		_turn_to_front()
	_lay_out()


## Asks for the step that puts card `index` at the front.
func choose(index: int) -> void:
	if index != front and index >= 0 and index < cards.size():
		EventBus.emit(MachineEvents.StepAsked.new(index + 1))


## The nearest card under `point`, -1 for none.
func card_at(point: Vector2) -> int:
	for i in range(get_child_count() - 1, -1, -1):
		var card := get_child(i) as PartCard
		if card.visible and Rect2(Vector2.ZERO, card.size).has_point(card.get_transform().affine_inverse() * point):
			return cards.find(card)
	return -1


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			_pressed_at = button.position
			_pressed_turned = turned
			return
		if _pressed_at == Vector2.INF:
			return
		_pressed_at = Vector2.INF
		if _dragging:
			_dragging = false
			_turn_to_front()
		else:
			choose(card_at(button.position))
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _pressed_at == Vector2.INF:
		return
	if not _dragging and absf(motion.position.x - _pressed_at.x) <= DRAG_FROM:
		return
	_dragging = true
	if _turn != null:
		_turn.kill()
	turned = clampf(_pressed_turned - (motion.position.x - _pressed_at.x) / DRAG_PER_CARD, 0.0,
			cards.size() - 1.0)
	choose(roundi(turned))


func _turn_to_front() -> void:
	_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(self, "turned", float(front), TURN_SECONDS)


func _lay_out() -> void:
	var reach := (size.x - PartCard.SIZE.x * 0.7) / 2.0
	var order: Array[int] = []
	for i in cards.size():
		var card := cards[i]
		var off := i - turned
		var depth := clampf(cos(off * STEP_ANGLE), 0.0, 1.0)
		var grow := lerpf(0.55, 1.0, depth)
		card.visible = absf(off) <= SHOWN_EACH_SIDE
		card.position = Vector2(size.x / 2.0 + sin(off * STEP_ANGLE) * reach, size.y / 2.0) - PartCard.SIZE / 2.0
		card.scale = Vector2(grow, grow)
		var shade := lerpf(0.45, 1.0, depth)
		card.modulate = Color(shade, shade, shade)
		card.mark(i == front, i <= front)
		order.append(i)
	# The nearest card is drawn last, over the rest.
	order.sort_custom(func(a: int, b: int) -> bool: return absf(a - turned) > absf(b - turned))
	for i in order:
		move_child(cards[i], -1)
