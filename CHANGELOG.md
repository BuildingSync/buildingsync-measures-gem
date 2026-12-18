# Changelog

## 0.1.0

First tagged release of `buildingsync-measures`: OpenStudio measures that turn BuildingSync-derived audit data into baseline energy models. It is the measure library used by the [BuildingSync-to-OpenStudio Simulator (BOSS)](https://github.com/BuildingSync/BOSS) for ASHRAE Standard 211 Level 2 (L200) baselines. The release targets BuildingSync 2.7.0, OpenStudio 3.10.0, Ruby 3.2.2 and openstudio-standards 0.8.2.

The measures edit OpenStudio models; they do not parse BuildingSync XML. Selecting a measure from BuildingSync records, resolving IDs to model object names and assembling the workflow remain the caller's responsibility (for example BOSS). See the [HVAC mapping and migration guide](https://github.com/BuildingSync/buildingsync-measures-gem/blob/v0.1.0/docs/HVAC_MAPPING_AND_MIGRATION.md) for the mapping contract and workflow order.

### Measures in this release (31)

- 18 HVAC topology measures (`hvac_*`). Seventeen support `operation = create` and `operation = replace`; `hvac_heating_with_terminal_cooling` is create-only.
- 5 focused modifiers for existing equipment (`modify_existing_*`).
- 2 scope dispatchers: `apply_hvac_topology_to_zone_scope` and `apply_hvac_modifier_to_object_scope`.
- 1 whole-model sizing step: `apply_standard_hvac_sizing_and_efficiency`.
- 4 general model measures: `disable_sizing_runs`, `modify_envelope_insulation`, `modify_schedules` and `set_infiltration_by_ach`.
- 1 deprecated legacy measure: `modify_hvac`, kept for backward compatibility.

### Added

- Initial migrated measures for weather-file run periods without sizing runs, envelope insulation targets, BuildingSync-aligned schedule payloads, and natural ACH or ACH50-based infiltration on existing infiltration objects, plus the legacy `modify_hvac` measure ([#1](https://github.com/BuildingSync/buildingsync-measures-gem/pull/1)). Documentation and ASHRAE 211 mapping tables for these measures ([#2](https://github.com/BuildingSync/buildingsync-measures-gem/pull/2)).
- Independent HVAC measures replacing the monolithic `modify_hvac`: 17 exact topology measures with explicit zone scope and shared-system safeguards, and 5 focused modifiers for air-loop controls, equipment efficiencies, plant equipment, heat recovery and plant-loop temperatures ([#3](https://github.com/BuildingSync/buildingsync-measures-gem/pull/3)). Separate, unconditioned DOAS or supply-only ventilation is layered direct to zone after the conditioning systems.
- Runtime scope dispatchers that apply one topology to all model zones or an explicit zone list, or one modifier to all matching objects or an explicit object list, using JSON name arrays so names may contain commas. Added the once-per-model `apply_standard_hvac_sizing_and_efficiency` step ([#5](https://github.com/BuildingSync/buildingsync-measures-gem/pull/5)).
- Older standards templates (`DOE Ref Pre-1980`, `DOE Ref 1980-2004`, `90.1-2004`, `90.1-2007`, `90.1-2010`) alongside `90.1-2013`, `90.1-2016` and `90.1-2019`. Added gas or electric backup heat for packaged rooftop heat pumps (`supplemental_heating_fuel`) and relaxed the DX condenser mapping rules ([#6](https://github.com/BuildingSync/buildingsync-measures-gem/pull/6)).
- `comstock_erv` preset and `*` targeting for all existing air-to-air heat exchangers in `modify_existing_heat_recovery` ([#8](https://github.com/BuildingSync/buildingsync-measures-gem/pull/8)). This modifies existing exchangers only; creating heat recovery remains an external ComStock step.
- `hvac_heating_with_terminal_cooling` (create-only): cooling-only PTACs with a central gas furnace, electric or hot-water baseboards, or hot-water PTAC heating coils, with a selectable boiler fuel including `FuelOilNo1` ([#9](https://github.com/BuildingSync/buildingsync-measures-gem/pull/9)).
- `conditioned_model_zones` option for `apply_hvac_topology_to_zone_scope`, which skips plenums and unconditioned zones using the openstudio-standards filter. `all_model_zones` remains the default ([#22](https://github.com/BuildingSync/buildingsync-measures-gem/pull/22), [#16](https://github.com/BuildingSync/buildingsync-measures-gem/issues/16)).
- `heating_plant_id` for `hvac_packaged_rooftop_vav_hw_reheat` create calls, so several packaged VAV systems serving disjoint zones can share one tagged, compatible gas-boiler hot-water loop ([#24](https://github.com/BuildingSync/buildingsync-measures-gem/pull/24)). This does not add general plant matching or apply to `replace`.

### Fixed

- `modify_existing_heat_recovery` now writes the correct 75%-airflow effectiveness values to existing `Table:Lookup` curves ([#8](https://github.com/BuildingSync/buildingsync-measures-gem/pull/8), [#11](https://github.com/BuildingSync/buildingsync-measures-gem/issues/11)).
- In `hvac_heating_with_terminal_cooling`, the outdoor-air source (DOAS or ventilating PTAC) is placed first in the zone equipment order ([#9](https://github.com/BuildingSync/buildingsync-measures-gem/pull/9), [#12](https://github.com/BuildingSync/buildingsync-measures-gem/issues/12)).
- Topology measures keep existing `Fan:ZoneExhaust` objects and no longer treat them as conflicting zone HVAC service ([#15](https://github.com/BuildingSync/buildingsync-measures-gem/pull/15), [#14](https://github.com/BuildingSync/buildingsync-measures-gem/issues/14)).
- Both scope dispatchers no longer log a duplicate "Step already started" message ([#23](https://github.com/BuildingSync/buildingsync-measures-gem/pull/23), [#17](https://github.com/BuildingSync/buildingsync-measures-gem/issues/17)).

### Documentation

- Four-column BuildingSync HVAC mapping with strict mapping gaps, configurations not mappeable in this gem, named policy and approximation exceptions, and the required workflow step order. Measure READMEs are self-contained so they remain usable when only `lib/measures` is copied ([#20](https://github.com/BuildingSync/buildingsync-measures-gem/pull/20), [#13](https://github.com/BuildingSync/buildingsync-measures-gem/issues/13)).
- Release documentation: installation through a Git tag or OSW `measure_paths`, corrected measure inventory and counts, gas or electric rooftop heat pump backup in the README summary, and fixed relative links in the four general-measure READMEs.

### Packaging

- Version set to 0.1.0. The gemspec now has a distinct summary and description, project and changelog links, the custom license marked `Nonstandard`, and an explicit file list containing the library, all 31 measure directories (with tests and input models) and the top-level documentation. Generated test outputs are excluded.
- The Gemfile uses the HTTPS RubyGems source.
- The gem is not yet published to RubyGems; use the `v0.1.0` Git tag.

### Known limitations

- Baseboards created by `hvac_heating_with_terminal_cooling` may be undersized when a ventilating PTAC serves the zone, because the PTAC's outdoor-air load is not included in baseboard sizing ([#19](https://github.com/BuildingSync/buildingsync-measures-gem/issues/19)).
- Audited exhaust-only ventilation cannot yet be created ([#21](https://github.com/BuildingSync/buildingsync-measures-gem/issues/21)).
- Tests are model-editing unit tests with EnergyPlus forward-translation checks. End-to-end OpenStudio CLI and annual EnergyPlus tests are not yet part of this repository ([#4](https://github.com/BuildingSync/buildingsync-measures-gem/issues/4)).
- Zone-equipment helper code is intentionally duplicated across independently packaged measures; consolidation is tracked in [#18](https://github.com/BuildingSync/buildingsync-measures-gem/issues/18).
- Configurations listed as mapping gaps or not mappeable in the [mapping guide](https://github.com/BuildingSync/buildingsync-measures-gem/blob/v0.1.0/docs/HVAC_MAPPING_AND_MIGRATION.md#buildingsync-hvac-mapping) are not resolved by this release.
- `modify_hvac` is deprecated and will be removed in a later pre-1.0 release once consumers have migrated.
