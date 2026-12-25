class_name MachineYard
extends RefCounted
## Builds big things for the exhibit on a worker thread, one at a time, so the picture keeps moving: a machine
## takes most of a second. Ask for one, collect it some frames later.

var _wanted: Variant = null
var _make: Callable
var _being_built: Variant = null
var _task := -1
var _built: Node


## `what` tells one request from another, and the last one is the one that counts. `make` returns the finished
## node, outside the tree. It runs on the worker, so it reads nothing that can change meanwhile, and a physics
## object it makes waits for the main thread's next physics tick.
func ask(what: Variant, make: Callable) -> void:
	_wanted = what
	_make = make
	if _task == -1:
		_being_built = what
		_task = WorkerThreadPool.add_task(_build.bind(make), false, "Machine yard")


func call_off() -> void:
	_wanted = null


## What was asked for, once, as soon as it is ready; null until then. It is the caller's from then on.
func collect() -> Node:
	if _task == -1 or not WorkerThreadPool.is_task_completed(_task):
		return null
	var is_wanted: bool = _being_built == _wanted
	var built := _finish()
	if is_wanted:
		_wanted = null
		return built
	built.free()
	if _wanted != null:
		ask(_wanted, _make)
	return null


## Calls off whatever is being built. Whoever owns the yard does this as it leaves the tree.
func close() -> void:
	call_off()
	if _task == -1:
		return
	# A node or mesh made on a worker waits for the main thread to serve the physics and rendering queues, so
	# only waiting for the task here would never end. A call to each server from this thread serves its queue.
	while not WorkerThreadPool.is_task_completed(_task):
		RenderingServer.force_sync()
		PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS)
		OS.delay_usec(200)
	_finish().free()


func _finish() -> Node:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var built := _built
	_built = null
	return built


func _build(make: Callable) -> void:
	_built = make.call()
