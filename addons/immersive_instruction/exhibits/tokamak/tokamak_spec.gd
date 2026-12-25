class_name TokamakSpec
extends RefCounted
## The numbers for one tokamak design. Every entry is [value, source]; a source is a URL or ESTIMATED.
## Lengths are metres, angles degrees. A kind of part a design lacks has no entries here.
##
## Machine axis is +Y and the plasma's midplane is y = 0. A ring is Vector4(radius, height, half width,
## half height).

const ESTIMATED := "estimated"
const ITER_WIKI := "https://en.wikipedia.org/wiki/ITER"
const ITER_CURRENT := "https://www-pub.iaea.org/MTCD/Publications/PDF/Newsletters/ITER-NL-9-10.pdf"
const ITER_SOLENOID := "https://usiter.ornl.gov/wp-content/uploads/2026/04/CENTRAL_SOLENOID_fact_sheet_2025_December.pdf"
const SPARC_WIKI := "https://en.wikipedia.org/wiki/SPARC_(tokamak)"
const SPARC_PAPER := "https://doi.org/10.1017/S0022377820001257"
const NSTX_WIKI := "https://en.wikipedia.org/wiki/National_Spherical_Torus_Experiment"

const VARIANTS: Array[StringName] = [&"iter", &"sparc", &"spherical"]

var variant: StringName
var title: String
var entries: Dictionary = {}


static func for_variant(wanted: StringName) -> TokamakSpec:
	match wanted:
		&"sparc":
			return sparc()
		&"spherical":
			return spherical()
		_:
			return iter()


func has(key: String) -> bool:
	return entries.has(key)


func num(key: String) -> float:
	return float(entries[key][0])


func count(key: String) -> int:
	return int(entries[key][0])


func rings() -> Array:
	return entries["pf_rings"][0]


func source(key: String) -> String:
	return entries[key][1]


## What the panel shows: {label, value, estimated}.
func key_numbers() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Array in [["major_radius", "Major radius", "%.2f m"], ["minor_radius", "Minor radius", "%.2f m"],
			["toroidal_field", "Magnetic field", "%.1f T"], ["plasma_current", "Plasma current", "%.1f MA"],
			["plasma_volume", "Plasma volume", "%.0f m³"], ["fusion_power", "Fusion power", "%.0f MW"]]:
		if has(row[0]):
			rows.append({"label": row[1], "value": row[2] % num(row[0]), "estimated": source(row[0]) == ESTIMATED})
	return rows


static func iter() -> TokamakSpec:
	var spec := _new(&"iter", "ITER")
	spec._add(ITER_WIKI, {"major_radius": 6.2, "plasma_volume": 840.0, "toroidal_field": 5.3,
			"fusion_power": 500.0, "tf_count": 18, "vessel_sectors": 9, "divertor_cassettes": 54})
	spec._add(ITER_CURRENT, {"minor_radius": 2.0, "plasma_current": 15.0})
	# The stack of six windings. With its supports the solenoid stands 18 m (same source).
	spec._add(ITER_SOLENOID, {"solenoid_modules": 6, "solenoid_outer": 2.05})
	spec._add(ESTIMATED, {
		"elongation": 1.75, "triangularity": 0.35,
		"plasma_gap": 0.15, "blanket_thickness": 0.45, "vessel_gap": 0.05, "vessel_depth": 0.35,
		"vessel_shell": 0.07, "divertor_depth": 0.9,
		"inboard_columns": 18, "inboard_rows": 10, "outboard_columns": 36, "outboard_rows": 7,
		"solenoid_inner": 1.3, "solenoid_height": 12.0,
		"tf_inner_radius": 2.15, "tf_bore_radius": 3.1, "tf_bore_outer_radius": 10.35, "tf_outer_radius": 11.15,
		"tf_bore_half_height": 7.6, "tf_half_height": 8.5, "tf_width": 1.1,
		"pf_rings": [Vector4(4.1, 9.1, 0.45, 0.4), Vector4(8.9, 7.9, 0.45, 0.4), Vector4(12.0, 3.3, 0.5, 0.55),
				Vector4(12.0, -2.2, 0.5, 0.55), Vector4(8.9, -7.9, 0.5, 0.4), Vector4(4.3, -9.1, 0.55, 0.45)],
		"cryostat_radius": 14.5, "cryostat_half_height": 14.5, "cryostat_lid_height": 10.5,
		"cryostat_wall": 0.25,
	})
	return spec


static func sparc() -> TokamakSpec:
	var spec := _new(&"sparc", "SPARC")
	spec._add(SPARC_WIKI, {"plasma_current": 8.7, "fusion_power": 140.0})
	spec._add(SPARC_PAPER, {"major_radius": 1.85, "minor_radius": 0.57, "toroidal_field": 12.2,
			"triangularity": 0.54, "tf_count": 18, "solenoid_modules": 6})
	spec._add(ESTIMATED, {
		"elongation": 1.97, "plasma_volume": 20.0,
		"plasma_gap": 0.03, "blanket_thickness": 0.06, "vessel_gap": 0.03, "vessel_depth": 0.09,
		"vessel_shell": 0.025, "vessel_sectors": 9, "divertor_depth": 0.3, "divertor_cassettes": 36,
		"inboard_columns": 18, "inboard_rows": 8, "outboard_columns": 36, "outboard_rows": 6,
		"solenoid_inner": 0.28, "solenoid_outer": 0.58, "solenoid_height": 3.4,
		"tf_inner_radius": 0.62, "tf_bore_radius": 0.96, "tf_bore_outer_radius": 3.1, "tf_outer_radius": 3.65,
		"tf_bore_half_height": 2.1, "tf_half_height": 2.6, "tf_width": 0.34,
		"pf_rings": [Vector4(0.85, 2.87, 0.16, 0.16), Vector4(1.9, 2.86, 0.18, 0.16), Vector4(3.45, 2.2, 0.18, 0.18),
				Vector4(3.98, 0.8, 0.18, 0.2), Vector4(3.98, -0.8, 0.18, 0.2), Vector4(3.45, -2.2, 0.18, 0.18),
				Vector4(1.9, -2.86, 0.18, 0.16), Vector4(0.85, -2.87, 0.16, 0.16)],
		"cryostat_radius": 4.7, "cryostat_half_height": 4.6, "cryostat_lid_height": 3.4, "cryostat_wall": 0.09,
	})
	return spec


static func spherical() -> TokamakSpec:
	var spec := _new(&"spherical", "Spherical tokamak (NSTX-U)")
	spec._add(NSTX_WIKI, {"toroidal_field": 1.0, "plasma_current": 2.0})
	spec._add(ESTIMATED, {
		"major_radius": 0.94, "minor_radius": 0.94 / 1.7, "elongation": 2.5, "triangularity": 0.4,
		"plasma_volume": 13.0,
		"plasma_gap": 0.02, "blanket_thickness": 0.025, "vessel_gap": 0.008, "vessel_depth": 0.025,
		"vessel_shell": 0.008, "vessel_sectors": 9, "divertor_depth": 0.22, "divertor_cassettes": 36,
		"inboard_columns": 18, "inboard_rows": 14, "outboard_columns": 36, "outboard_rows": 8,
		# The real winding is wrapped outside the toroidal legs too, inside the vessel's waist.
		"solenoid_modules": 1, "solenoid_inner": 0.2, "solenoid_outer": 0.285, "solenoid_height": 3.8,
		"tf_count": 12, "tf_inner_radius": 0.06, "tf_bore_radius": 0.19, "tf_bore_outer_radius": 2.25,
		"tf_outer_radius": 2.42, "tf_bore_half_height": 2.15, "tf_half_height": 2.32, "tf_width": 0.16,
		"pf_rings": [Vector4(0.7, 2.55, 0.1, 0.1), Vector4(1.6, 2.5, 0.11, 0.11), Vector4(2.72, 1.0, 0.11, 0.12),
				Vector4(2.72, -1.0, 0.11, 0.12), Vector4(1.6, -2.5, 0.11, 0.11), Vector4(0.7, -2.55, 0.1, 0.1)],
	})
	return spec


static func _new(id: StringName, shown_as: String) -> TokamakSpec:
	var spec := TokamakSpec.new()
	spec.variant = id
	spec.title = shown_as
	return spec


func _add(from: String, values: Dictionary) -> void:
	for key: String in values:
		entries[key] = [values[key], from]
