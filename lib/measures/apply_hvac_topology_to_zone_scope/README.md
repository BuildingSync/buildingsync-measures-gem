# Apply HVAC Topology To Zone Scope

Runs one split HVAC topology measure on thermal-zone names resolved from the model at run time.

OSW step arguments are fixed when a workflow is written, and a measure cannot change a later step's arguments. A consumer that knows the HVAC scope but not the model's zone names, such as BuildingSync premises linked to the whole building, uses this measure instead of calling the topology measure directly.

## Arguments

| Argument | Values |
|---|---|
| `topology_measure` | One of the 18 `hvac_*` topology measure directory names. |
| `operation` | `create` (default) or `replace`; passed to the topology measure. |
| `zone_scope` | `all_model_zones` (default): every thermal zone in the model, by exact name. `conditioned_model_zones`: every zone that is not a plenum and is heated or cooled according to openstudio-standards. `explicit_zone_names`: the names in `zone_names_json`. |
| `zone_names_json` | JSON array of exact thermal-zone names, e.g. `["Zone A", "Office, East"]`. Required for `explicit_zone_names`, ignored otherwise. Every name must exist in the model. |
| `standards_template` | `DOE Ref Pre-1980`, `DOE Ref 1980-2004`, `90.1-2004`, `90.1-2007`, `90.1-2010`, `90.1-2013`, `90.1-2016`, or `90.1-2019` (default). |
| `topology_arguments_json` | Optional JSON object of other topology-measure arguments with string values, e.g. `{"supplemental_heating_fuel": "NaturalGas"}`. Must not set `operation`, `target_zone_names`, or `standards_template`; every key must be an argument of the selected topology measure. |

The topology measure keeps its own checks: `create` fails on served zones, and `replace` receives an explicit, complete zone list. Zone names are passed to the topology measure's `target_zone_names` as a JSON array, so names containing commas bind exactly. The measure fails when the model has no thermal zones.

`conditioned_model_zones` uses the same filter as openstudio-standards `create_typical`: plenums are skipped first (`OpenstudioStandards::ThermalZone.thermal_zone_plenum?`), then zones that are neither heated (`thermal_zone_heated?`, max heating setpoint above 5 C) nor cooled (`thermal_zone_cooled?`, min cooling setpoint below about 32.8 C). Heated-only and cooled-only zones are kept. Zones are classified from the model before any equipment changes; each skipped zone is reported as info, and the measure fails when no zone remains.

- `replace` with `conditioned_model_zones` leaves equipment in skipped zones alone, and still fails if a shared air loop also serves a skipped zone.
- Ventilation-only systems that should serve unconditioned zones should keep `all_model_zones`.
- The scope does not make a topology suitable for heated-only zones; for example, `hvac_ptac` still adds cooling to every kept zone.

This measure loads the selected topology measure from a sibling directory, so the `hvac_*` measures from this gem must be installed in the same measures directory. It reports an error if the selected one is missing.

## Mapping results and exceptions

This measure resolves model zone names at run time; it does not classify BuildingSync records or choose a topology. The consumer selects `topology_measure` from the selected measure's README (its selection rules) and classifies each BuildingSync record as a match, missing input, conflicting input, mapping gap (the measure exists but the schema or measure cannot pin down the configuration), or **not mappeable in this gem**. Only a match runs a topology measure. Another result can be relaxed only through a named exception chosen by the consumer: **non-blocking by policy** (a deliberate departure) or **approximation** (a stand-in model). Report each as a warning with its name, the affected IDs and zones, the original result, and what was generated or omitted. Strict mode, the default, disables every exception. Never drop an unsupported constituent silently. `all_model_zones` is a statement about the model, not evidence that a BuildingSync record serves every zone.

## Workflow order

1. Prepare the model: standards building type, climate zone and design days (for example from `create_typical_building_from_model`).
2. Conditioning topology measures, each with its exact zone set.
3. `hvac_doas` / `hvac_ventilation_only`, last among topology steps.
4. Optional sizing inputs: design supply-air temperatures (`modify_existing_air_loop_controls`) or design loop exit temperatures (`modify_existing_plant_loop_temperatures`) meant to drive sizing.
5. `apply_standard_hvac_sizing_and_efficiency`, once for the whole model.
6. Post-sizing additions from outside this gem, such as ComStock's `upgrade_hvac_exhaust_air_energy_or_heat_recovery`. This gem does not create heat recovery.
7. Final audited overrides with `modify_existing_*`. Step 5 can overwrite values set before it. Apply the `comstock_erv` preset before audited effectiveness values.

Modifiers resolve their target objects when they run; a step with no matching object fails. Do not re-run topology or sizing after step 7 without rebuilding the plan.

## Tests

```bash
bundle exec ruby lib/measures/apply_hvac_topology_to_zone_scope/tests/apply_hvac_topology_to_zone_scope_test.rb
```
