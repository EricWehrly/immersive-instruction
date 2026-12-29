class_name FeatureCheck
extends Node
## At start, tries each thing asking needs and raises AskEvents.FeatureChecked for it, so that a visitor
## knows what will work before trying it.

const MATCHING := "Answering questions"
const SPEECH := "Speech to text"
const MICROPHONE := "Microphone"
const VOICE := "Recorded voice"

const TRIES := 20
const WAIT := 0.5
const LISTEN := 0.5


func _ready() -> void:
	# Tests build the hall with no device and no server to try.
	if DisplayServer.get_name() == "headless":
		return
	# What cannot work here is left off the list, not shown as broken.
	if not OS.has_feature("web"):
		_matching()
	if WhisperServer.available():
		_speech()
		_microphone()
	_voice()


## How many reports `_ready` will raise.
static func expected() -> int:
	return 1 + int(not OS.has_feature("web")) + 2 * int(WhisperServer.available())


func _report(feature: String, works: bool, detail: String) -> void:
	print("[check] %s: %s %s" % [feature, "OK" if works else "NOT WORKING", detail])
	EventBus.emit(AskEvents.FeatureChecked.new(feature, works, detail))


func _matching() -> void:
	var vectors := SentenceVectors.new()
	add_child(vectors)
	var made := await vectors.of(PackedStringArray(["ready"]))
	_report(MATCHING, not made.is_empty(), "" if not made.is_empty() else "Matching by words only; start Ollama for more. " + vectors.failure)
	vectors.queue_free()


func _speech() -> void:
	var http := HTTPRequest.new()
	http.timeout = WAIT * 4.0
	add_child(http)
	# The server is still loading its model for a moment after the game starts it.
	var up := false
	for attempt in TRIES:
		if http.request(WhisperServer.URL + "/") == OK:
			var result: Array = await http.request_completed
			up = result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200
		if up:
			break
		await get_tree().create_timer(WAIT).timeout
	_report(SPEECH, up, "" if up else "The speech server did not start.")
	http.queue_free()


func _microphone() -> void:
	if not ProjectSettings.get_setting("audio/driver/enable_input", false):
		_report(MICROPHONE, false, "Audio input is off in the project.")
		return
	var microphone := AudioStreamPlayer.new()
	microphone.stream = AudioStreamMicrophone.new()
	var talk := AudioServer.get_bus_index(TalkInput.BUS)
	if talk == -1:
		_report(MICROPHONE, false, "No bus to record on.")
		return
	microphone.bus = TalkInput.BUS
	add_child(microphone)
	var capture := AudioServer.get_bus_effect(talk, 0) as AudioEffectCapture
	capture.clear_buffer()
	microphone.play()
	await get_tree().create_timer(LISTEN).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	microphone.queue_free()
	# A real microphone is never perfectly still, so all zeroes means it is muted or not allowed.
	var heard := TalkInput.loudest(frames) > 0.0
	_report(MICROPHONE, heard, AudioServer.get_input_device() if heard
			else "No sound from \"%s\". Check Windows microphone access." % AudioServer.get_input_device())


func _voice() -> void:
	var count := 0
	for entry in KnowledgeEntry.load_all():
		count += int(Narrator.line_for(entry)["audio"] != null)
	_report(VOICE, count > 0, "%d answers; the rest are silent" % count if count > 0
			else "No recordings; answers show without sound.")
