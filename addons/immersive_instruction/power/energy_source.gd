class_name EnergySource
extends RefCounted
## What the joule monitor can show: how much each source of energy makes or holds, with the source of
## every number, and the arithmetic and plain words that compare one with another.

## A heat-to-electricity share for a steam plant: an assumption, not a figure for any of these machines.
const HEAT_TO_ELECTRIC_SHARE := 0.33
## The source that stands for what an ordinary socket can pass.
const SOCKET_ID := &"socket"

const DIESEL_URL := "https://www.cat.com/en_US/products/new/power-systems/electric-power/diesel-generator-sets/18500478.html"
const ARC_URL := "https://news.mit.edu/2024/commonwealth-fusion-systems-unveils-worlds-first-fusion-power-plant-1217"
const FISSION_URL := "https://www.energy.gov/ne/articles/infographic-how-much-power-does-nuclear-reactor-produce"
const HOOVER_URL := "https://www.usbr.gov/lc/hooverdam/faqs/powerfaq.html"
const AA_URL := "https://en.wikipedia.org/wiki/AA_battery"
const PELLET_URL := "https://css.umich.edu/sites/default/files/2026-08/CSS11-15_0.pdf"

var id: StringName
var title: String
## True: `joules` is the whole amount it holds. False: `joules` is what it makes each second.
var holds: bool
var joules: float
## A URL, or TokamakSpec.ESTIMATED.
var source: String
var is_heat: bool
## One plain line for the monitor.
var line: String


## Makers first, smallest to largest, then what holds energy, then the design that makes none.
static func all() -> Array[EnergySource]:
	var sparc := TokamakSpec.sparc()
	var iter := TokamakSpec.iter()
	return [
		_new(SOCKET_ID, "US wall socket", false, 15.0 * 120.0, TokamakSpec.ESTIMATED, false,
				"The most an ordinary American socket can pass."),
		_new(&"diesel", "Large diesel generator", false, 3.0e6, DIESEL_URL, false,
				"One big engine burning fuel oil."),
		_new(&"sparc", "SPARC, if it drove a steam plant", false, _electric(sparc), sparc.source("fusion_power"), false,
				"SPARC is a test machine still being built. It will make no electricity."),
		# 110 and 620: https://www.iter.org/node/2751, as cited in docs/plans/follow-the-power.md.
		_new(&"iter", "ITER, if it drove a steam plant", false, _electric(iter), iter.source("fusion_power"), false,
				"ITER will not make electricity. Its site draws 110 MW, up to 620 MW at peaks."),
		_new(&"arc", "ARC fusion plant, planned", false, 4.0e8, ARC_URL, false,
				"A company plans to build it. It does not exist yet."),
		_new(&"fission", "Fission power station", false, 1.0e9, FISSION_URL, false,
				"One typical reactor that splits uranium. These run today."),
		_new(&"hoover", "Hoover Dam, everything open", false, 2.08e9, HOOVER_URL, false,
				"Every generator at the dam running at once."),
		_new(&"aa", "One AA battery", true, 1.4e4, AA_URL, false,
				"A small household battery: all it holds."),
		_new(&"uranium_pellet", "One uranium fuel pellet", true, 2.1e10, PELLET_URL, true,
				"Counted as heat. About as much as a ton of coal."),
		_new(&"fusion_gram", "One gram of fusion fuel", true, 3.24e11, TokamakSpec.ITER_WIKI, true,
				"Counted as heat. The record shot, at JET, gave out less than was put in."),
		_new(&"spherical", "Spherical design", false, 0.0, TokamakSpec.NSTX_WIKI, false,
				"It runs on plain deuterium, which makes next to nothing. This outlet is dead."),
	]


static func by_id(wanted: StringName) -> EnergySource:
	for each in all():
		if each.id == wanted:
			return each
	return null


## Seconds for something making `watts` to put out what this holds. INF if it makes nothing.
func seconds_from(watts: float) -> float:
	return joules / watts if watts > 0.0 else INF


## How long another source needs to match what this one holds. Heat is matched against ITER's heat,
## anything else against what a socket can pass.
func match_line() -> String:
	if not holds:
		return ""
	if is_heat:
		var heat := TokamakSpec.iter().num("fusion_power") * 1.0e6
		return "ITER's heat would put this out in %s." % plain_duration(seconds_from(heat))
	return "A wall socket could pass this in %s." % plain_duration(seconds_from(by_id(SOCKET_ID).joules))


static func plain_duration(seconds: float) -> String:
	if is_inf(seconds):
		return "forever"
	for scale: Array in [[1.0e-6, "millionth"], [1.0e-3, "thousandth"]]:
		if seconds < float(scale[0]) * 999.5:
			var small := maxi(roundi(seconds / float(scale[0])), 1)
			return "%d %s%s of a second" % [small, scale[1], "" if small == 1 else "s"]
	var unit: Array = [1.0, "second"]
	for larger: Array in [[60.0, "minute"], [3600.0, "hour"], [86400.0, "day"], [31557600.0, "year"]]:
		if seconds >= float(larger[0]) * 1.5:
			unit = larger
	var amount := maxi(roundi(seconds / float(unit[0])), 1)
	return "%d %s%s" % [amount, unit[1], "" if amount == 1 else "s"]


static func _electric(spec: TokamakSpec) -> float:
	return spec.num("fusion_power") * 1.0e6 * HEAT_TO_ELECTRIC_SHARE


static func _new(p_id: StringName, p_title: String, p_holds: bool, p_joules: float, p_source: String,
		p_heat: bool, p_line: String) -> EnergySource:
	var made := EnergySource.new()
	made.id = p_id
	made.title = p_title
	made.holds = p_holds
	made.joules = p_joules
	made.source = p_source
	made.is_heat = p_heat
	made.line = p_line
	return made
