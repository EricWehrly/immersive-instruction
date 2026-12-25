class_name MachineClock
extends Node
## The one clock everything that moves runs on: eases between running and paused, and feeds the
## `machine_time` shader global.

const GLOBAL := &"machine_time"
## Seconds after which the time wraps, so that a float in a shader stays precise for any length of run.
## Every motion driven by it must repeat in this: see `looped`.
const LOOP_SECONDS := 600.0
const EASE_RATE := 9.0
const SETTLED := 0.002

var running := true
var rate := 1.0
var time := 0.0

var _ease := MotionEase.new()


## The nearest rate (cycles a second) that fits a whole number of cycles into the loop, never zero.
static func looped(per_second: float) -> float:
	var cycles := roundf(per_second * LOOP_SECONDS)
	if cycles == 0.0:
		cycles = 1.0 if per_second >= 0.0 else -1.0
	return cycles / LOOP_SECONDS


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.RunAsked, _on_run_asked)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.RunAsked, _on_run_asked)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set(GLOBAL, time)
	EventBus.emit(MachineEvents.RunChanged.new(running))


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var target := 1.0 if running else 0.0
	if rate != target:
		rate = _ease.toward(rate, target, EASE_RATE, delta)
		if absf(rate - target) < SETTLED:
			_ease.reset()
			rate = target
	if rate > 0.0:
		time = fposmod(time + rate * delta, LOOP_SECONDS)
		RenderingServer.global_shader_parameter_set(GLOBAL, time)


func _on_run_asked(event: MachineEvents.RunAsked) -> void:
	running = event.running
	EventBus.emit(MachineEvents.RunChanged.new(running))
