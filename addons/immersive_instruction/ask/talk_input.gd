class_name TalkInput
extends Node
## Hold V to ask out loud. Records the microphone only while the key is down, has WhisperServer turn it
## into words and raises AskEvents.QuestionAsked with them.

const KEY := KEY_V
const BUS := &"Talk"
## A shorter hold is a slip of the finger.
const SHORTEST := 0.3
const LONGEST := 20.0
## Quieter than this all through is a microphone that is off or muted.
const SILENT := 0.002

const NOTHING := "I didn't catch that. Hold V while you speak."
const NO_SOUND := "The microphone gives no sound."
const NO_WORDS := "I can't turn speech into words just now."

var whisper := WhisperServer.new()

var _microphone := AudioStreamPlayer.new()
var _capture := AudioEffectCapture.new()
var _frames := PackedVector2Array()
var _held := false
var _expected := ""


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)


func _ready() -> void:
	add_child(whisper)
	_microphone.stream = AudioStreamMicrophone.new()
	_microphone.bus = _bus()
	add_child(_microphone)
	var titles := PackedStringArray()
	for entry in KnowledgeEntry.load_all():
		# Part names only: the model keeps no more than a short prompt.
		if String(entry.id).begins_with("tokamak.") and entry.title.length() < 30:
			titles.append(entry.title)
	_expected = "A question about a tokamak: " + ", ".join(titles.slice(0, 24)) + "."


func _process(_delta: float) -> void:
	if not _held:
		return
	_frames.append_array(_capture.get_buffer(_capture.get_frames_available()))
	if _frames.size() > LONGEST * AudioServer.get_mix_rate():
		_finish()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.physical_keycode != KEY or key.echo:
		return
	if key.pressed and not _held and not FreeFlyCamera.is_typing(get_viewport()):
		_start()
	elif not key.pressed and _held:
		_finish()


## 16-bit mono at WhisperServer.RATE from stereo frames at `rate`, each sample the mean of what it covers.
static func samples_from(frames: PackedVector2Array, rate: float) -> PackedByteArray:
	var step := rate / WhisperServer.RATE
	var count := int(frames.size() / step)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	for i in count:
		var from := int(i * step)
		var to := maxi(int((i + 1) * step), from + 1)
		var sum := 0.0
		for j in range(from, to):
			sum += frames[j].x + frames[j].y
		samples.encode_s16(i * 2, int(clampf(sum / ((to - from) * 2), -1.0, 1.0) * 32767.0))
	return samples


static func loudest(frames: PackedVector2Array) -> float:
	var out := 0.0
	for frame in frames:
		out = maxf(out, maxf(absf(frame.x), absf(frame.y)))
	return out


## The bus the microphone plays into: muted, so it is not heard, with the capture on it.
func _bus() -> StringName:
	var index := AudioServer.get_bus_index(BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_mute(index, true)
		AudioServer.add_bus_effect(index, _capture)
	else:
		_capture = AudioServer.get_bus_effect(index, 0)
	return BUS


func _start() -> void:
	_held = true
	_frames.clear()
	_capture.clear_buffer()
	_microphone.play()
	EventBus.emit(AskEvents.Listening.new(true))


func _finish() -> void:
	_held = false
	_microphone.stop()
	EventBus.emit(AskEvents.Listening.new(false))
	var rate := AudioServer.get_mix_rate()
	if _frames.size() < SHORTEST * rate:
		EventBus.emit(AskEvents.NothingHeard.new(NOTHING))
		return
	if loudest(_frames) < SILENT:
		EventBus.emit(AskEvents.NothingHeard.new(NO_SOUND))
		return
	var words := await whisper.words_in(samples_from(_frames, rate), _expected)
	if whisper.failure != "":
		push_warning(whisper.failure)
		EventBus.emit(AskEvents.NothingHeard.new(NO_WORDS))
	elif words == "":
		EventBus.emit(AskEvents.NothingHeard.new(NOTHING))
	else:
		EventBus.emit(AskEvents.QuestionAsked.new(words.left(QuestionBlock.LONGEST_QUESTION)))


func _on_exhibit_shown(_event: MachineEvents.ExhibitShown) -> void:
	# A key held over a change of exhibit would never be seen coming up.
	if _held:
		_finish()
