class_name DesignDiff
extends RefCounted
## The ordered steps that turn one design into another, and the reason for each, read from
## knowledge/differences/<pair>.md (one "## key" section per step). Pure.

const FISSION := &"fission"
## Also the direction a pair's steps are written in: the earlier design turns into the later. The other way
## round is the same steps backwards.
const DESIGNS: Array[StringName] = [&"iter", &"sparc", &"spherical", &"fission"]
## Tokamak to fission: [section, tokamak part, fission part], with an empty id where nothing stands in.
const TO_FISSION: Array[Array] = [
	["plasma", &"tokamak.plasma", &"fission.fuel"],
	["magnets.toroidal", &"tokamak.magnets.toroidal", &""],
	["magnets.solenoid", &"tokamak.magnets.solenoid", &""],
	["magnets.poloidal", &"tokamak.magnets.poloidal", &""],
	["control", &"", &"fission.control"],
	["blanket", &"tokamak.blanket", &"fission.water"],
	["vessel", &"tokamak.vessel", &"fission.vessel"],
	["divertor", &"tokamak.divertor", &""],
	["shield", &"", &"fission.shield"],
	["cryostat", &"tokamak.cryostat", &"fission.containment"],
]


static func between(from: StringName, to: StringName) -> Array[DesignDiffStep]:
	var out: Array[DesignDiffStep] = []
	if from == to:
		return out
	var backwards := DESIGNS.find(from) > DESIGNS.find(to)
	var first := to if backwards else from
	var second := from if backwards else to
	out = _to_fission(first) if second == FISSION else _between_tokamaks(first, second)
	if backwards:
		out.reverse()
		for step in out:
			var leaves := step.leaves
			step.leaves = step.arrives
			step.arrives = leaves
	return out


## The part ids a design is made of, in the order it is built up.
static func parts_of(design: StringName) -> Array[StringName]:
	if design == FISSION:
		return FissionBuilder.BUILD_ORDER.duplicate()
	var out := TokamakBuilder.BUILD_ORDER.duplicate()
	if not TokamakSpec.for_variant(design).has("cryostat_radius"):
		out.erase(&"tokamak.cryostat")
	return out


static func _between_tokamaks(from: StringName, to: StringName) -> Array[DesignDiffStep]:
	var texts := _sections("%s-%s" % [from, to])
	var leaving := parts_of(from)
	var arriving := parts_of(to)
	var out: Array[DesignDiffStep] = []
	for id in TokamakBuilder.BUILD_ORDER:
		if id in leaving or id in arriving:
			out.append(DesignDiffStep.make(id if id in leaving else &"", id if id in arriving else &"",
					texts.get(String(id).trim_prefix("tokamak."), "")))
	return out


static func _to_fission(from: StringName) -> Array[DesignDiffStep]:
	var texts := _sections("tokamak-fission")
	var here := parts_of(from)
	var out: Array[DesignDiffStep] = []
	for row in TO_FISSION:
		var section: String = row[0]
		var leaves: StringName = row[1] if row[1] in here else &""
		var arrives: StringName = row[2]
		# With no cryostat to compare it with, the containment has words of its own.
		if section == "cryostat" and leaves == &"":
			section = "containment"
		out.append(DesignDiffStep.make(leaves, arrives, texts.get(section, "")))
	return out


static func _sections(pair: String) -> Dictionary:
	var source := FileAccess.get_file_as_string("%s/differences/%s.md" % [KnowledgeEntry.ROOT, pair])
	var out: Dictionary = {}
	var chunks := source.replace("\r", "").split("\n## ")
	for i in range(1, chunks.size()):
		var key := chunks[i].get_slice("\n", 0).strip_edges()
		out[key] = KnowledgeEntry.parse(chunks[i].substr(chunks[i].find("\n") + 1)).text
	return out
