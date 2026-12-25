class_name MachineSpec
extends RefCounted
## The numbers for one machine design. Every entry is [value, source]; a source is a URL or ESTIMATED.

const ESTIMATED := "estimated"

var title: String
var entries: Dictionary = {}


func has(key: String) -> bool:
	return entries.has(key)


func num(key: String) -> float:
	return float(entries[key][0])


func count(key: String) -> int:
	return int(entries[key][0])


func source(key: String) -> String:
	return entries[key][1]


func _add(from: String, values: Dictionary) -> void:
	for key: String in values:
		entries[key] = [values[key], from]
