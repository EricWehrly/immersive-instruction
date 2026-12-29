class_name WhisperServer
extends Node
## Speech to text: runs whisper.cpp's server from runtime/ beside the game (tools/fetch_runtime.sh), or
## uses one already running, and turns 16 kHz mono sound into words.

const HOST := "127.0.0.1"
const PORT := 8917
const URL := "http://127.0.0.1:8917"
const PROGRAM := "whisper/Release/whisper-server.exe"
const MODEL := "models/ggml-base.en-q5_1.bin"
const RATE := 16000
const TIMEOUT := 30.0
const BOUNDARY := "immersive-instruction-audio"

## Why the last call gave nothing.
var failure := ""

var _process_id := -1
var _http := HTTPRequest.new()


func _ready() -> void:
	_http.timeout = TIMEOUT
	add_child(_http)
	# Tests and imports run headless, and have no microphone to hear.
	if DisplayServer.get_name() != "headless":
		_start()


func _exit_tree() -> void:
	if _process_id > 0:
		OS.kill(_process_id)
		_process_id = -1


## Where the programs and models are: beside an exported game, else in the project.
static func runtime() -> String:
	var given := OS.get_environment("IMMERSIVE_RUNTIME")
	if given != "":
		return given
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("runtime")
	return ProjectSettings.globalize_path("res://runtime")


## False where voice questions cannot work: in a browser, or without the program and model.
static func available() -> bool:
	return not OS.has_feature("web") and FileAccess.file_exists(runtime().path_join(PROGRAM)) \
			and FileAccess.file_exists(runtime().path_join(MODEL))


## The words in `samples`, or "" with `failure` set when the server could not be asked. `expected` names
## things likely to be said, which the model would otherwise misspell.
func words_in(samples: PackedByteArray, expected: String) -> String:
	failure = ""
	var body := PackedByteArray()
	for field: Array in [["response_format", "json"], ["temperature", "0.0"], ["prompt", expected]]:
		body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n"
				% [BOUNDARY, field[0], field[1]]).to_utf8_buffer())
	body.append_array(("--" + BOUNDARY + "\r\nContent-Disposition: form-data; name=\"file\"; "
			+ "filename=\"q.wav\"\r\nContent-Type: audio/wav\r\n\r\n").to_utf8_buffer())
	body.append_array(wav(samples))
	body.append_array(("\r\n--%s--\r\n" % BOUNDARY).to_utf8_buffer())
	var sent := _http.request_raw(URL + "/inference",
			["Content-Type: multipart/form-data; boundary=" + BOUNDARY], HTTPClient.METHOD_POST, body)
	if sent != OK:
		failure = error_string(sent)
		return ""
	var result: Array = await _http.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		failure = "no speech-to-text at %s (%d, HTTP %d)" % [URL, result[0], result[1]]
		return ""
	var reply: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if not reply is Dictionary:
		failure = "speech-to-text at %s replied with something else" % URL
		return ""
	return heard(reply.get("text", ""))


## The transcript without the notes Whisper makes on noise, such as "[BLANK_AUDIO]" or "(wind)".
static func heard(transcript: String) -> String:
	var notes := RegEx.create_from_string("\\[[^\\]]*\\]|\\([^)]*\\)")
	return " ".join(notes.sub(transcript, " ", true).split(" ", false)).strip_edges()


## A wave file of 16-bit mono `samples` at RATE.
static func wav(samples: PackedByteArray) -> PackedByteArray:
	var header := StreamPeerBuffer.new()
	header.put_data("RIFF".to_ascii_buffer())
	header.put_u32(36 + samples.size())
	header.put_data("WAVEfmt ".to_ascii_buffer())
	header.put_u32(16)
	header.put_u16(1)
	header.put_u16(1)
	header.put_u32(RATE)
	header.put_u32(RATE * 2)
	header.put_u16(2)
	header.put_u16(16)
	header.put_data("data".to_ascii_buffer())
	header.put_u32(samples.size())
	return header.data_array + samples


func _start() -> void:
	if not available():
		return
	var program := runtime().path_join(PROGRAM)
	var model := runtime().path_join(MODEL)
	# A port already taken means one is running, perhaps left by a game that was ended by force.
	var taken := TCPServer.new()
	if taken.listen(PORT, HOST) != OK:
		return
	taken.stop()
	_process_id = OS.create_process(program,
			["-m", model, "--host", HOST, "--port", str(PORT), "-t", str(mini(OS.get_processor_count() / 2, 8))])
