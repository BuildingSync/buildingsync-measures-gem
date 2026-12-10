

###### (Automatically generated documentation)

# Apply Standard HVAC Sizing And Efficiency

## Description
Sizes existing HVAC with a sizing run and applies prototype assumptions and 90.1 efficiencies.

## Modeler Description
Mirrors the add_hvac tail of OpenstudioStandards::CreateTypical.create_typical_building_from_model (openstudio-standards 0.8.x): PRM sizing parameters, sizing run, multizone VAV outdoor-air sizing, prototype HVAC assumptions, HVAC efficiency standard, NIST infiltration schedules, and thermostat night-cycle control. Requires the building standards type and climate zone that create_typical_building_from_model sets.

## Workflow order

Run this measure **once**, after every topology and ventilation measure, on the whole model; not once per system or zone. It requires existing HVAC, a building standards type and a climate zone. It sizes and sets efficiencies on every HVAC object in the model, so values set before it can be overwritten; apply audited overrides after it.

1. Prepare the model: standards building type, climate zone and design days (for example from `create_typical_building_from_model`).
2. Conditioning topology measures, each with its exact zone set.
3. `hvac_doas` / `hvac_ventilation_only`, last among topology steps.
4. Optional sizing inputs: design supply-air temperatures (`modify_existing_air_loop_controls`) or design loop exit temperatures (`modify_existing_plant_loop_temperatures`) meant to drive sizing.
5. This measure, `apply_standard_hvac_sizing_and_efficiency`.
6. Post-sizing additions from outside this gem, such as ComStock's `upgrade_hvac_exhaust_air_energy_or_heat_recovery`, under their own requirements. This gem does not create heat recovery.
7. Final audited overrides with `modify_existing_*`. Apply the `comstock_erv` preset before audited effectiveness values.

Modifiers resolve their target objects when they run; a step with no matching object fails. Do not re-run topology or this measure after step 7 without rebuilding the plan.

## Measure Type
ModelMeasure

## Taxonomy


## Arguments


### Standards Template

**Name:** standards_template,
**Type:** Choice,
**Units:** ,
**Required:** true,
**Model Dependent:** false

### Apply NIST Infiltration Schedules

**Name:** add_infiltration_schedules,
**Type:** Boolean,
**Units:** ,
**Required:** true,
**Model Dependent:** false
