class_name KnowledgeEntry
extends RefCounted
## One markdown file about one part: frontmatter (id, title, need, called, asks, sources), then plain paragraphs.
## The file for `tokamak.magnets.solenoid` is knowledge/tokamak/tokamak.magnets.solenoid.md.

const ROOT := "res://addons/immersive_instruction/knowledge"

var id: StringName
var title: String
## The problem that calls for this part, asked before it is put in. One line.
var need: String
## Other names for it, beside the title.
var called: PackedStringArray = []
var asks: PackedStringArray = []
var sources: PackedStringArray = []
var text: String


static func path_for(part_id: StringName) -> String:
	return "%s/%s/%s.md" % [ROOT, String(part_id).get_slice(".", 0), part_id]


## The text without the headings a comparison has between its parts.
func prose() -> String:
	var paragraphs := Array(text.split("\n\n", false))
	return "\n\n".join(paragraphs.filter(func(paragraph: String) -> bool: return not paragraph.begins_with("## ")))


## Null when there is no such file.
static func load_entry(part_id: StringName) -> KnowledgeEntry:
	var path := path_for(part_id)
	if not FileAccess.file_exists(path):
		return null
	return parse(FileAccess.get_file_as_string(path))


## Every entry there is, by id. A comparison of two designs is one entry, its sections in a row.
static func load_all() -> Array[KnowledgeEntry]:
	var all: Array[KnowledgeEntry] = []
	for folder in DirAccess.get_directories_at(ROOT):
		for file in DirAccess.get_files_at("%s/%s" % [ROOT, folder]):
			if file.ends_with(".md"):
				all.append(parse(FileAccess.get_file_as_string("%s/%s/%s" % [ROOT, folder, file])))
	return all


static func parse(source: String) -> KnowledgeEntry:
	var entry := KnowledgeEntry.new()
	var lines := source.replace("\r", "").split("\n")
	var body_from := 0
	if lines.size() > 0 and lines[0].strip_edges() == "---":
		var list := ""
		for i in range(1, lines.size()):
			var line := lines[i].strip_edges()
			if line == "---":
				body_from = i + 1
				break
			if line.begins_with("- "):
				var item := line.substr(2).strip_edges()
				if list == "asks":
					entry.asks.append(item)
				elif list == "called":
					entry.called.append(item)
				elif list == "sources":
					entry.sources.append(item)
				continue
			list = line.get_slice(":", 0)
			var value := line.substr(list.length() + 1).strip_edges()
			if list == "id":
				entry.id = StringName(value)
			elif list == "title":
				entry.title = value
			elif list == "need":
				entry.need = value
	var paragraphs := PackedStringArray()
	var current := PackedStringArray()
	for i in range(body_from, lines.size() + 1):
		var line := lines[i].strip_edges() if i < lines.size() else ""
		if line != "":
			current.append(line)
		elif not current.is_empty():
			paragraphs.append(" ".join(current))
			current.clear()
	entry.text = "\n\n".join(paragraphs)
	return entry
