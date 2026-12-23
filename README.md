# BuildingSync Measures Gem

OpenStudio measures for building energy models derived from [BuildingSync](https://buildingsync.net/) audit data. They are the measure library of the BuildingSync to OpenStudio Simulator ([BOSS](https://github.com/BuildingSync/BOSS)) workflow, including its ASHRAE Standard 211 Level 2 (L200) baselines.

The gem sits in this chain:

1. **BuildingSync** — the schema, [data dictionary](https://buildingsync.net/dictionary) and [validator](https://buildingsync.net/validator) describe the audit data.
2. **BOSS** (or another workflow) — reads the XML, resolves linked records and IDs, applies its fallback/approximation policy, and writes an OpenStudio Workflow (OSW) that calls these measures with exact OpenStudio names.
3. **This gem** — edits the OpenStudio model: HVAC systems, sizing, envelope, infiltration and schedules.
4. **OpenStudio / EnergyPlus** — runs the workflow and simulation.

The measures do not parse BuildingSync XML. For example, an L200 record of packaged terminal heat pumps with a dedicated outdoor air system becomes `hvac_pthp`, then `hvac_doas`, then `apply_standard_hvac_sizing_and_efficiency`; choosing those steps and their zone lists happens upstream. A configuration being mapped in the [HVAC mapping guide](docs/HVAC_MAPPING_AND_MIGRATION.md) does not mean every downstream workflow supports it yet; check the consuming workflow's own documentation.

Release notes are in the [changelog](CHANGELOG.md). The tested baseline is BuildingSync 2.7.0, OpenStudio 3.10.0, Ruby 3.2.2 and openstudio-standards 0.8.2.

## Installation

The gem is not yet published to RubyGems. Use a Git tag of this repository.

With Bundler:

```ruby
gem 'buildingsync-measures', github: 'BuildingSync/buildingsync-measures-gem', tag: 'v0.1.0'
```

Then run `bundle install`.

Without Bundler, clone or download the tagged source:

```bash
git clone --branch v0.1.0 https://github.com/BuildingSync/buildingsync-measures-gem.git
```

BOSS installs this repository as an external measure repository and reads `lib/measures`; see the [BOSS installation instructions](https://github.com/BuildingSync/BOSS#installation).

## Usage

Each measure is a standard OpenStudio measure directory under `lib/measures`. Point an OSW at that directory with `measure_paths`:

```json
{
  "measure_paths": ["/path/to/buildingsync-measures-gem/lib/measures"],
  "steps": [
    {"measure_dir_name": "hvac_pthp", "arguments": {"target_zone_names": "Zone One, Zone Two"}},
    {"measure_dir_name": "apply_standard_hvac_sizing_and_efficiency", "arguments": {}}
  ]
}
```

This sketch omits model preparation (standards building type, climate zone and design days), which must come first; see the step order below.

In Ruby, the installed gem reports its measure directory through the OpenStudio extension interface:

```ruby
require 'openstudio/buildingsync_measures'

OpenStudio::BuildingsyncMeasures::BuildingsyncMeasures.new.measures_dir
```

Each measure README lists its arguments, BuildingSync mapping notes and limitations.

## Measure inventory

The gem contains 31 measures.

General model measures:

- `disable_sizing_runs` - disables sizing-period simulation and keeps weather-file run periods enabled.
- `modify_envelope_insulation` - adjusts exterior wall, roof, and floor construction insulation to target R-values or U-values.
- `modify_schedules` - creates or replaces OpenStudio schedules from BuildingSync-aligned schedule payloads.
- `set_infiltration_by_ach` - updates existing infiltration objects to match a whole-building natural ACH value, with optional ACH50 conversion.

HVAC configuration uses 26 independent measures:

- 18 neutral topology measures (`hvac_*`). Seventeen support `operation = create` and `operation = replace`; `hvac_heating_with_terminal_cooling` is create-only.
- 5 modifiers for existing equipment:
  - `modify_existing_air_loop_controls`
  - `modify_existing_hvac_equipment_efficiencies`
  - `modify_existing_plant_equipment`
  - `modify_existing_heat_recovery`
  - `modify_existing_plant_loop_temperatures`
- 2 scope dispatchers: `apply_hvac_topology_to_zone_scope` applies one topology to all, conditioned or listed zones; `apply_hvac_modifier_to_object_scope` applies one modifier to all matching or listed objects.
- `apply_standard_hvac_sizing_and_efficiency` - runs standards sizing and efficiency assignment once per model.

See the [HVAC mapping and migration guide](docs/HVAC_MAPPING_AND_MIGRATION.md) for the full BuildingSync predicates, legacy `modify_hvac` mappings, workflow responsibilities, and known limitations. The monolithic `modify_hvac` measure is retained temporarily for backward compatibility but is deprecated for new workflows.

## BuildingSync HVAC mapping overview

For **L100 / family-level data**, `PrincipalHVACSystemType` locates a system family. For **L200 / detailed data**, use the linked sources, deliveries, plants, and ventilation records to identify the actual configuration. These are intended audit uses, not schema-enforced field restrictions; a principal label alone does not establish a detailed match.

This is a **short overview**, not the complete selection contract. Field names and conditions are abbreviated below. Use the [full four-column mapping](docs/HVAC_MAPPING_AND_MIGRATION.md#buildingsync-hvac-mapping) for exact paths/values, required ID references, guards, zone grouping, and call arguments. The baseline is BuildingSync 2.7.0 and openstudio-standards 0.8.2; the measures do not parse BuildingSync themselves.

**Mapping gaps** identify schema or measure enhancements needed for an exact match; the listed measures still exist and produce the stated output. **Not mappeable in this gem** identifies configurations with no current matching gem measure, not a limitation of BuildingSync or OpenStudio. Missing/unknown data is a separate issue.

| HVAC type / configuration | BuildingSync configuration — summary only | Measure / fixed output | Notes / development gaps |
|---|---|---|---|
| Packaged Terminal Air Conditioner | `ZoneEquipment`; PTAC DX source, electric resistance, air-cooled condenser | [hvac_ptac](lib/measures/hvac_ptac/README.md): DX cooling + electric heat, one unit/zone | Hot-water PTAC coils: see the next row. |
| Separate heating + cooling-only PTAC | PTAC DX source without heating, plus a furnace, boiler, or electric heating source on the same premises | [hvac_heating_with_terminal_cooling](lib/measures/hvac_heating_with_terminal_cooling/README.md): central gas furnace, hot-water or electric baseboard, or hot-water PTAC coil, with cooling-only PTACs | Create only. |
| Four Pipe Fan Coil Unit | `FanCoilType = "Fan coil 4 pipe"`; hot-water boiler + chilled-water plant | [hvac_four_pipe_fan_coil](lib/measures/hvac_four_pipe_fan_coil/README.md): four-pipe units, gas boiler, water-cooled electric chiller | Exact plant IDs/grouping matter; no two-pipe changeover. |
| Packaged Terminal Heat Pump | `ZoneEquipment`; packaged-terminal HP + PTHP DX source, electric backup, air-cooled condenser | [hvac_pthp](lib/measures/hvac_pthp/README.md): DX heating/cooling + electric backup, one unit/zone | Backup is electric, not gas. |
| Packaged Rooftop Air Conditioner | Single-zone central air, CAV no-reheat terminal; packaged DX + gas furnace | [hvac_packaged_rooftop_ac](lib/measures/hvac_packaged_rooftop_ac/README.md): one packaged AC loop/zone | Gas heat + electric supplemental heat. |
| Packaged Rooftop Heat Pump | Single-zone central air, CAV no-reheat terminal; packaged-unitary HP + electric or natural-gas backup | [hvac_packaged_rooftop_heat_pump](lib/measures/hvac_packaged_rooftop_heat_pump/README.md): one packaged HP loop/zone; backup fuel set by `supplemental_heating_fuel` | No multizone packaged-HP option. |
| Packaged Rooftop VAV with Hot Water Reheat | Multizone central air; non-fan-powered VAV, packaged DX, shared hot-water central heat/reheat | [hvac_packaged_rooftop_vav_hw_reheat](lib/measures/hvac_packaged_rooftop_vav_hw_reheat/README.md): packaged VAV + gas boiler | Central heat/reheat must use the same boiler. On `create`, reuse it across air systems with `heating_plant_id`. |
| Packaged Rooftop VAV with Electric Reheat | Multizone central air; fan-powered VAV, packaged DX, electric central heat/reheat | [hvac_packaged_rooftop_vav_electric_reheat](lib/measures/hvac_packaged_rooftop_vav_electric_reheat/README.md): parallel fan-powered electric-reheat boxes | **Mapping gap:** distinguish parallel/series boxes in the schema; add series support to the measure if needed. |
| VAV with Hot Water Reheat | Multizone central air; non-fan-powered VAV, chilled water, shared hot-water central heat/reheat | [hvac_vav_hw_reheat](lib/measures/hvac_vav_hw_reheat/README.md): VAV + gas boiler/water-cooled electric chiller | Central heat/reheat must use the same boiler. |
| VAV with Electric Reheat | Multizone central air; fan-powered VAV, chilled water, electric central heat/reheat | [hvac_vav_electric_reheat](lib/measures/hvac_vav_electric_reheat/README.md): parallel fan-powered electric-reheat boxes | **Mapping gap:** distinguish parallel/series boxes in the schema; add series support to the measure if needed. |
| Warm Air Furnace | Single-zone central air; warm-air gas furnace + explicit `NoCooling` | [hvac_warm_air_furnace](lib/measures/hvac_warm_air_furnace/README.md): gas heating-only loop/zone | No split cooling or alternative-fuel option. |
| Ventilation Only | `VentilationType = "Supply only"`; stand-alone, separately linked deliveries with `NoHeating` + `NoCooling` | [hvac_ventilation_only](lib/measures/hvac_ventilation_only/README.md): unconditioned direct-to-zone supply loop | Run after compatible zone equipment; no coils/recovery/exhaust-only service. |
| Dedicated Outdoor Air System | `VentilationType = "Dedicated outdoor air system"`; stand-alone, separately linked deliveries with `NoHeating` + `NoCooling` | [hvac_doas](lib/measures/hvac_doas/README.md): unconditioned direct-to-zone DOAS | The DOAS label alone does not imply unconditioned air; run after zone equipment. |
| Water Loop Heat Pump | Zone heat-pump/DX sources linked to a water-cooled condenser record | [hvac_water_loop_heat_pump](lib/measures/hvac_water_loop_heat_pump/README.md): water-to-air HPs, gas boiler + evaporative fluid cooler | **Mapping gap:** add explicit terminal/shared-loop/fluid-cooler distinctions and corresponding measure options. |
| Ground Source Heat Pump | Zone heat-pump/DX sources linked to `GroundSource`; open-/closed-loop type | [hvac_ground_source_heat_pump](lib/measures/hvac_ground_source_heat_pump/README.md): temperature-source loop approximation | **Mapping gap:** implement physical open-/closed-loop options or explicitly expose/document the approximation mode. |
| VRF Terminal Unit | `FanCoilType = "VRF terminal units"`; VRF DX, linked heating HP, air-cooled condenser | [hvac_vrf](lib/measures/hvac_vrf/README.md): one outdoor unit/source group, zone terminals | `Multi-split` is not the VRF terminal enum; preserve outdoor-unit identity. |
| Chilled Beam | `ConvectionType = "Chilled beam"`; hot/chilled-water sources | [hvac_chilled_beam](lib/measures/hvac_chilled_beam/README.md): active four-pipe beams + conditioned primary air | **Mapping gap:** add active/passive and pipe-arrangement selectors/options. Do not append separate DOAS. |
| Hydronic radiant floor / ceiling | `RadiantType = "Radiant floor or ceiling"`; hot/chilled-water sources | [hvac_radiant](lib/measures/hvac_radiant/README.md): hydronic heating/cooling floors | **Mapping gap:** distinguish floor/ceiling in the schema and add surface-selection options. No named radiant principal enum. |
| Split AC / conventional mini-split HP; two-pipe fan coil; baseboard/radiator | Detailed DX, fan-coil, convection, or radiant subtype | **not mappeable in this gem** | No matching topology builder; do not substitute packaged equipment or four-pipe/radiant-floor systems. |
| Other central-air / plant variants | Conditioned multizone CAV, VAV-no-reheat, dual ducts, steam/district plants, absorption or air-cooled chillers | **not mappeable in this gem** | See the full table for exact unsupported configurations, including terminal/reheat combinations. |
| Conditioned DOAS; HRV/ERV; exhaust; humidity control; natural ventilation | Detailed `OtherHVACSystems` type and linked conditioning sources | **not mappeable in this gem** for equipment creation | Existing heat-recovery equipment can be modified; modifiers do not create it or add DOAS coils. |
| Explicitly no HVAC | Explicit `NoHeating`, `NoCooling`, no delivery mechanism, linked ventilation `None` | **No measure call** | Missing HVAC data is not an explicit no-system declaration. |
| Other / Unknown | Principal label alone supplies no configuration | **not mappeable in this gem from the label alone** | Missing configuration data, not proof that a measure is unavailable; evaluate detailed records. |

For multiple measures, keep each call's exact zone set; central-air systems cannot share zones with a separate DOAS. Hydronic mappings have a conservative single-plant-generating-call constraint because the wrappers cannot bind arbitrary plant IDs; the exception is `hvac_packaged_rooftop_vav_hw_reheat` on `create`, which can reuse one keyed gas boiler through `heating_plant_id`. Consult the [complete mapping and grouping requirements](docs/HVAC_MAPPING_AND_MIGRATION.md#applying-one-or-multiple-mappings) before assembling a workflow; an unresolved gap must not silently become a default subtype unless the workflow applies a named, reported policy or approximation exception. Run the steps in this order (full detail in [Workflow step order](docs/HVAC_MAPPING_AND_MIGRATION.md#workflow-step-order)):

1. Prepare the model (standards building type, climate zone, design days).
2. Conditioning topology measures.
3. `hvac_doas` / `hvac_ventilation_only`, last among topology steps.
4. Optional design temperatures meant to drive sizing.
5. `apply_standard_hvac_sizing_and_efficiency`, once.
6. Post-sizing additions from outside this gem, such as ComStock heat recovery.
7. Final audited `modify_existing_*` overrides.

The topology, scope-wrapper, sizing and `modify_existing_*` measure READMEs carry the selection rules and workflow order they need, so they remain usable when only `lib/measures` is copied (for example by BuildingSync-to-OpenStudio workflows).

## Testing

Run gem-level tests with:

```bash
bundle exec rake spec
```

Run the focused independent-HVAC integration suite with:

```bash
bundle exec rspec spec/tests/independent_hvac_measures_spec.rb
```

Run individual non-HVAC measure tests directly with OpenStudio available:

```bash
bundle exec ruby lib/measures/disable_sizing_runs/tests/disable_sizing_runs_test.rb
bundle exec ruby lib/measures/modify_envelope_insulation/tests/modify_envelope_insulation_test.rb
bundle exec ruby lib/measures/modify_schedules/tests/modify_schedules_test.rb
bundle exec ruby lib/measures/set_infiltration_by_ach/tests/set_infiltration_by_ach_test.rb
```

All 26 independent HVAC measures also have local Minitest suites and checked-in OSM inputs. For example, see [the DOAS tests](lib/measures/hvac_doas/tests/hvac_doas_test.rb) and [their model](lib/measures/hvac_doas/tests/test_model.osm).

Run all independent HVAC unit tests, or one measure:

```bash
bundle exec rake test_hvac
bundle exec ruby lib/measures/hvac_doas/tests/hvac_doas_test.rb
```

Each measure invocation saves input/output models and runner diagnostics under that measure's test output directory, including intentional failures. Assertions inspect the saved-and-reloaded output rather than just checking the runner status. See [Per-measure unit tests](docs/HVAC_MAPPING_AND_MIGRATION.md#per-measure-unit-tests) in the HVAC migration guide for scenarios, artifact locations, fixture maintenance, and test selection.

The legacy `modify_hvac` direct test remains unchanged with the deprecated measure during its compatibility window. The gem-level RSpec suite continues to provide cross-measure integration coverage; `rake spec` and the default Rake task retain their existing behavior.

## Migration Status

All 17 exact legacy HVAC topologies now have one independent operation-aware measure, and all five focused modifiers are implemented. A create-only `hvac_heating_with_terminal_cooling` measure, two scope dispatchers and a whole-model sizing measure complete the HVAC set. The unit tests run against OpenStudio 3.10 and openstudio-standards 0.8.2. Small local duplication is intentional: each topology and modifier measure is independently packaged and does not invoke another measure. Only the two scope dispatchers load a sibling measure from the same `lib/measures` directory at runtime.

The remaining migration step is to remove deprecated `modify_hvac` after consumers switch to the exact-type measures. That removal and the associated version change will be handled as a breaking pre-1.0 release. The BuildingSync mapping gaps above track schema/measure enhancements separately from this measure-splitting migration.

## TODO

- [ ] Remove measures from OpenStudio-Measures to standardize on this location
- [ ] Update measures to code standards
- [ ] Remove deprecated `modify_hvac` after the consumer migration window
- [ ] Validate release candidates against representative multi-zone models and OSW workflows ([#4](https://github.com/BuildingSync/buildingsync-measures-gem/issues/4))

## Releasing

1. On a `release/vX.Y.Z` branch from `develop`, set `VERSION` in [lib/openstudio/buildingsync_measures/version.rb](lib/openstudio/buildingsync_measures/version.rb). In [CHANGELOG.md](CHANGELOG.md), move the `[Unreleased]` entries under a new `## [X.Y.Z] - YYYY-MM-DD` heading, leave an empty `## [Unreleased]` above it, and update the comparison links at the bottom.
2. Run `bundle exec rake spec`, `bundle exec rake test_hvac` and `gem build buildingsync-measures.gemspec`, then inspect the built gem's file list.
3. Open a pull request into `main` and merge it with a merge commit after CI passes.
4. Tag the merge commit on `main` as `vX.Y.Z` and publish a GitHub Release with the changelog section.
5. Merge `main` back into `develop`.
6. Optionally, from a clean checkout of the tag, rebuild the gem and have an authorized maintainer run `gem push buildingsync-measures-X.Y.Z.gem`.

Changelog conventions and the release-section template are in [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md#changelog-entries).
