# Heating With Terminal Cooling HVAC

Creates a heating source and cooling-only PTACs together in unserved zones. Chaining a heating measure
with `hvac_ptac` fails because each create operation rejects zones the other already serves.

| `heating_source` | Heating | Outdoor air |
| --- | --- | --- |
| `central_gas_furnace` (default) | One shared constant-volume gas-furnace air loop, supply air reset to the coldest zone | Furnace loop; PTACs do not ventilate |
| `hot_water_baseboard` | Hot-water baseboard per zone on a new boiler loop | PTACs |
| `electric_baseboard` | Electric baseboard per zone | PTACs |
| `hot_water_ptac_coil` | Hot-water coil in each PTAC on a new boiler loop | PTACs |

Every PTAC cools with a single-speed DX coil. Except for `hot_water_ptac_coil`, its heating coil is a
zero-capacity, always-off electric placeholder, so the PTAC never heats. `boiler_fuel` applies only to
the hot-water options. A PTAC does not ventilate in a zone that a dedicated outdoor-air system already
serves; the PTACs in the other target zones do.

Zone equipment order: existing equipment (a dedicated outdoor-air terminal, a zone exhaust fan) stays first for
cooling and heating; an exhaust fan carries no load, so this doesn't change how the load is split.
Next, in both orders, comes the new unit that brings in outdoor air: the furnace diffuser, or the PTAC when
it ventilates. EnergyPlus gives each unit the load left by the units before it, so outdoor air delivered
after the zone load is met would leave the zone off setpoint. When the PTACs do not ventilate (a dedicated
outdoor-air system serves the zones), the PTAC cools first and the baseboard heats first.

Only `operation=create` is supported. The zones must be unserved, apart from dedicated outdoor-air
systems and zone exhaust fans (`Fan:ZoneExhaust`), which are kept. `central_gas_furnace` cannot be combined
with a dedicated outdoor-air system, so the measure rejects it on zones that one already serves.

## BuildingSync mapping

| Measure input | Candidate BuildingSync field(s) | Selection rule | Confidence/notes |
|---|---|---|---|
| Selection | Two `Delivery` records in one `HVACSystem` serving the same premises, in the explicit form: the heating `Delivery` references a `CoolingSource` with `CoolingSourceType/NoCooling`, and the PTAC `Delivery` (`DXSystemType = "Packaged terminal air conditioner (PTAC)"`) references a `HeatingSource` with `HeatingSourceType/NoHeating`. `hot_water_ptac_coil` is one `Delivery` whose PTAC is heated from a hot-water boiler plant | Use only when the heating and terminal cooling records serve the same zone scope | High when the IDREFs agree. Otherwise a resolution profile must confirm the pairing |
| `heating_source` | `HeatingSourceType/Furnace` with a `DeliveryType/CentralAirDistribution` `Delivery` → `central_gas_furnace`; `HeatingSourceType/SourceHeatingPlantID` → `HeatingPlant/Boiler/BoilerType = "Hot water"` with `Delivery/DeliveryType/ZoneEquipment/Convection/ConvectionType = "Perimeter baseboard"` → `hot_water_baseboard`; `HeatingSourceType/ElectricResistance` with the same baseboard `Delivery` → `electric_baseboard`; `HeatingSourceType/SourceHeatingPlantID` → hot-water boiler with the PTAC as its delivery → `hot_water_ptac_coil` | The heating delivery decides the option | Medium. Confirm the hot-water arrangement |
| `boiler_fuel` | `HeatingPlant/PrimaryFuel` on the boiler plant; exports may repeat it on `HeatingSource/PrimaryFuel` | The plant value wins, else the source value; a disagreement between them is conflicting input. Natural gas → `NaturalGas`, Electricity → `Electricity`, Fuel oil no 1 → `FuelOilNo1`, Fuel oil no 2 → `FuelOilNo2`, Propane and Liquid propane → `Propane` | High when present. A missing, `Unknown` or unsupported fuel is not defaulted (missing detailed fields are not permission to select measure defaults). District steam or district hot water is a district-heating configuration, not a boiler fuel |
| `target_zone_names` | `LinkedPremises` IDREFs on the HVAC system or its components | Resolve every IDREF to an exact model-zone name | The consumer resolves BuildingSync IDs to model names |
| `standards_template` | No direct BuildingSync field | Set by workflow or baseline policy | Not audit data |
