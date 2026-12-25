class_name FissionSpec
extends MachineSpec
## The numbers for the pressurised-water reactor, modelled on the AP1000 where a figure is published.
## Lengths are metres. The reactor's axis is +Y and the middle of the fuel is y = 0.

const NRC_AP1000 := "https://www.nrc.gov/docs/ML1117/ML11171A331.pdf"
const PWR_WIKI := "https://en.wikipedia.org/wiki/Pressurized_water_reactor"


static func pwr() -> FissionSpec:
	var spec := FissionSpec.new()
	spec.title = "Pressurised-water reactor"
	spec._add(NRC_AP1000, {
		"assemblies": 157, "rods_across": 17, "fuel_length": 4.267, "rod_diameter": 0.0095,
		"control_clusters": 69, "vessel_inner_radius": 4.039 / 2.0, "hot_nozzles": 2, "hot_nozzle_bore": 0.787,
		"cold_nozzles": 4, "cold_nozzle_bore": 0.559, "containment_radius": 39.6 / 2.0, "heat_power": 3400.0,
		"electric_power": 1000.0,
	})
	spec._add(PWR_WIKI, {"pressure_bar": 155.0, "water_in_c": 275.0, "water_out_c": 315.0})
	spec._add(ESTIMATED, {
		"assembly_pitch": 0.215, "rod_pitch": 0.0126, "control_rods": 24, "control_rod_diameter": 0.0098,
		"barrel_inner_radius": 1.70, "barrel_wall": 0.06,
		"vessel_wall": 0.2, "vessel_bottom": -4.6, "vessel_flange": 4.6, "bottom_dome": 2.0, "head_height": 1.8,
		"drive_housing_top": 7.4,
		"shield_inner_radius": 3.0, "shield_wall": 1.5,
		"containment_wall": 0.25, "containment_floor": -7.8, "containment_rim": 30.0, "containment_dome": 11.0,
		"coolant_pipe_radius": 0.55, "coolant_hot_height": -2.5, "coolant_cold_height": -5.4,
	})
	return spec


## What the panel shows: {label, value, estimated}.
func key_numbers() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Array in [["assemblies", "Fuel bundles", "%.0f"], ["fuel_length", "Fuel length", "%.2f m"],
			["pressure_bar", "Water pressure", "%.0f bar"], ["water_in_c", "Water in", "%.0f °C"],
			["water_out_c", "Water out", "%.0f °C"], ["heat_power", "Heat made", "%.0f MW"],
			["electric_power", "Electricity", "%.0f MW"]]:
		rows.append({"label": row[1], "value": row[2] % num(row[0]), "estimated": source(row[0]) == ESTIMATED})
	return rows
