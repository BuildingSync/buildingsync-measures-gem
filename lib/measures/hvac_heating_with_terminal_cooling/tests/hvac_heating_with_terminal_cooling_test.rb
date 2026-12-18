require_relative '../../../openstudio/buildingsync_measures/test_support/hvac_measure_test'
require_relative '../measure'

class HvacHeatingWithTerminalCoolingTest < HvacMeasureTest
  MEASURE_CLASS = HvacHeatingWithTerminalCooling
  TEST_DIR = __dir__

  def test_argument_contract
    arguments = @measure.arguments(@model)
    assert_equal(%w[operation target_zone_names standards_template heating_source boiler_fuel], arguments.map(&:name))
    assert_equal(%w[create], arguments[0].choiceValues.to_a)
    assert_equal(HvacHeatingWithTerminalCooling::HEATING_SOURCES, arguments[3].choiceValues.to_a)
    assert_equal('central_gas_furnace', arguments[3].defaultValueAsString)
  end

  def test_central_gas_furnace_with_cooling_only_ptacs
    run_measure
    ptacs = assert_cooling_only_ptacs(ZONE_NAMES)
    assert_air_service(@model, ZONE_NAMES)
    air_loop = @model.getAirLoopHVACs.first
    assert_equal(1, @model.getCoilHeatingGass.count { |coil| coil.airLoopHVAC.is_initialized })
    assert(air_loop.airLoopHVACOutdoorAirSystem.is_initialized)
    ptacs.each { |unit| assert_in_delta(0.0, unit.outdoorAirFlowRateDuringCoolingOperation.get, 1e-9) }
    assert_no_new_plants(@model)
    ZONE_NAMES.each do |zone_name|
      zone = zone(zone_name)
      assert(zone.equipmentInCoolingOrder.first.to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
      assert(zone.equipmentInHeatingOrder.first.to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
    end
    assert_translates_as_served(ZONE_NAMES)
  end

  def test_hot_water_baseboard_with_cooling_only_ptacs
    run_measure('heating_source' => 'hot_water_baseboard', 'target_zone_names' => 'Zone One, Zone Two')
    assert_cooling_only_ptacs(ZONE_NAMES.first(2))
    assert_zone_units(@model, :getZoneHVACBaseboardConvectiveWaters, ZONE_NAMES.first(2))
    assert_equal(1, @model.getBoilerHotWaters.size)
    assert_water_coils_connected_to_baseboards
    assert_empty(zone('Zone Three').equipment)
    assert_translates_as_served(ZONE_NAMES.first(2))
  end

  def test_electric_baseboard_with_cooling_only_ptacs
    run_measure('heating_source' => 'electric_baseboard', 'standards_template' => '90.1-2013')
    assert_cooling_only_ptacs(ZONE_NAMES)
    assert_zone_units(@model, :getZoneHVACBaseboardConvectiveElectrics, ZONE_NAMES)
    assert_no_new_plants(@model)
    assert_empty(@model.getAirLoopHVACs)
  end

  def test_ptacs_ventilate_where_no_doas_serves_the_zone
    add_doas(ZONE_NAMES.first(1))
    run_measure('heating_source' => 'electric_baseboard')
    ptacs = assert_cooling_only_ptacs(ZONE_NAMES)
    ptacs.each do |unit|
      doas_zone = unit.thermalZone.get.nameString == ZONE_NAMES.first
      assert_equal(!doas_zone, unit.isOutdoorAirFlowRateDuringHeatingOperationAutosized, unit.nameString)
    end
    first = zone(ZONE_NAMES.first)
    assert(first.equipmentInCoolingOrder[0].to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
    assert(first.equipmentInCoolingOrder[1].to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
    assert(first.equipmentInHeatingOrder[0].to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
    assert(first.equipmentInHeatingOrder[1].to_ZoneHVACBaseboardConvectiveElectric.is_initialized)
    ZONE_NAMES.drop(1).each do |zone_name|
      zone = zone(zone_name)
      assert(zone.equipmentInCoolingOrder.first.to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
      assert(zone.equipmentInHeatingOrder.first.to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
    end
  end

  def test_hot_water_ptac_coils
    run_measure('heating_source' => 'hot_water_ptac_coil', 'boiler_fuel' => 'Electricity')
    units = assert_zone_units(@model, :getZoneHVACPackagedTerminalAirConditioners, ZONE_NAMES)
    units.each { |unit| assert(unit.heatingCoil.to_CoilHeatingWater.is_initialized) }
    assert_water_coils_connected(@model)
    assert_equal('Electricity', @model.getBoilerHotWaters.first.fuelType)
    assert_empty(@model.getZoneHVACBaseboardConvectiveWaters)
  end

  def test_ventilating_ptac_goes_first_with_baseboard
    run_measure('heating_source' => 'electric_baseboard')
    ZONE_NAMES.each do |zone_name|
      zone = zone(zone_name)
      assert(zone.equipmentInCoolingOrder.first.to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
      assert(zone.equipmentInHeatingOrder.first.to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
    end
  end

  def test_existing_doas_stays_first_with_baseboard
    add_doas(ZONE_NAMES)
    run_measure('heating_source' => 'electric_baseboard')
    ZONE_NAMES.each do |zone_name|
      zone = zone(zone_name)
      cooling = zone.equipmentInCoolingOrder
      heating = zone.equipmentInHeatingOrder
      assert(cooling[0].to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
      assert(cooling[1].to_ZoneHVACPackagedTerminalAirConditioner.is_initialized)
      assert(heating[0].to_AirTerminalSingleDuctConstantVolumeNoReheat.is_initialized)
      assert(heating[1].to_ZoneHVACBaseboardConvectiveElectric.is_initialized)
    end
  end

  def test_rejects_central_gas_furnace_on_doas_zones
    add_doas(ZONE_NAMES)
    assert_rejected_without_changes({ 'heating_source' => 'central_gas_furnace' }, error: /central_gas_furnace cannot serve.*Existing DOAS/)
  end

  def test_fuel_oil_no_1_boiler
    run_measure('heating_source' => 'hot_water_baseboard', 'boiler_fuel' => 'FuelOilNo1')
    assert_equal('FuelOilNo1', @model.getBoilerHotWaters.first.fuelType)
  end

  def test_create_keeps_zone_exhaust_fans
    handle = add_exhaust_fan('Zone One').handle.to_s
    run_measure('heating_source' => 'electric_baseboard')
    assert_cooling_only_ptacs(ZONE_NAMES)
    assert_exhaust_fan_kept(handle, 'Zone One')
    # The existing exhaust fan stays first; the ventilating PTAC comes next in both orders, then the baseboard.
    zone = zone('Zone One')
    cooling = zone.equipmentInCoolingOrder.map { |equipment| equipment.handle.to_s }
    heating = zone.equipmentInHeatingOrder.map { |equipment| equipment.handle.to_s }
    ptac = zone.equipment.find { |equipment| equipment.to_ZoneHVACPackagedTerminalAirConditioner.is_initialized }.handle.to_s
    baseboard = zone.equipment.find { |equipment| equipment.to_ZoneHVACBaseboardConvectiveElectric.is_initialized }.handle.to_s
    [cooling, heating].each { |order| assert_equal([handle, ptac, baseboard], order) }
    assert_translates_as_served(ZONE_NAMES)
  end

  def test_rejects_create_on_served_zone
    add_baseboard('Zone Two')
    assert_rejected_without_changes({'target_zone_names' => 'Zone One, Zone Two'}, error: /requires unserved zones.*Zone Two/)
  end

  def test_rejects_missing_zone_before_changes
    assert_rejected_without_changes({'target_zone_names' => 'Zone One, Missing Zone'}, error: /not found.*Missing Zone/i)
  end

  private

  # Each PTAC cools with DX and keeps a zero-capacity, always-off electric heating placeholder.
  def assert_cooling_only_ptacs(zone_names)
    units = assert_zone_units(@model, :getZoneHVACPackagedTerminalAirConditioners, zone_names)
    units.each do |unit|
      assert(unit.coolingCoil.to_CoilCoolingDXSingleSpeed.is_initialized)
      coil = unit.heatingCoil.to_CoilHeatingElectric
      assert(coil.is_initialized)
      assert_in_delta(0.0, coil.get.nominalCapacity.get, 1e-9)
      assert_equal(@model.alwaysOffDiscreteSchedule.handle.to_s, coil.get.availabilitySchedule.handle.to_s)
    end
    units
  end

  # A minimal dedicated outdoor-air loop (sized on ventilation, constant-volume no-reheat terminals).
  def add_doas(zone_names)
    air_loop = OpenStudio::Model::AirLoopHVAC.new(@model)
    air_loop.setName('Existing DOAS')
    air_loop.sizingSystem.setTypeofLoadtoSizeOn('VentilationRequirement')
    zone_names.each do |zone_name|
      terminal = OpenStudio::Model::AirTerminalSingleDuctConstantVolumeNoReheat.new(@model, @model.alwaysOnDiscreteSchedule)
      air_loop.addBranchForZone(zone(zone_name), terminal.to_StraightComponent)
    end
    air_loop
  end

  def assert_water_coils_connected_to_baseboards
    coils = @model.getCoilHeatingWaterBaseboards
    refute_empty(coils)
    coils.each { |coil| assert(coil.plantLoop.is_initialized, "Unconnected coil: #{coil.nameString}") }
  end
end
