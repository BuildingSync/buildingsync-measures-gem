require_relative '../../../openstudio/buildingsync_measures/test_support/hvac_topology_tests'
require_relative '../measure'

class HvacPackagedRooftopVavHwReheatTest < HvacMeasureTest
  MEASURE_CLASS = HvacPackagedRooftopVavHwReheat
  TEST_DIR = __dir__
  include HvacTopologyTests

  def test_keyed_create_reuses_only_same_id
    require 'openstudio-standards'
    decoy = Standard.build('90.1-2019').model_add_hw_loop(@model, 'NaturalGas').handle.to_s
    fan = add_exhaust_fan('Zone One').handle.to_s
    # run_measure reloads the saved model between calls.
    ZONE_NAMES.zip(%w[A A B]).each do |name, id|
      run_measure('target_zone_names' => name, 'heating_plant_id' => id)
    end
    assert_exhaust_fan_kept(fan, 'Zone One')
    assert_equal(3, @model.getAirLoopHVACs.size)
    assert_equal(3, @model.getBoilerHotWaters.size)
    handles = ZONE_NAMES.map do |name|
      air = zone(name).airLoopHVAC.get
      central = air.supplyComponents.find { |item| item.to_CoilHeatingWater.is_initialized }.to_CoilHeatingWater.get
      terminal = air.demandComponents.find { |item| item.to_AirTerminalSingleDuctVAVReheat.is_initialized }.to_AirTerminalSingleDuctVAVReheat.get
      handle = central.plantLoop.get.handle.to_s
      assert_equal(handle, terminal.reheatCoil.to_CoilHeatingWater.get.plantLoop.get.handle.to_s)
      refute_equal(decoy, handle)
      handle
    end
    assert_equal(handles[0], handles[1])
    refute_equal(handles[0], handles[2])
    assert_translates_as_served(ZONE_NAMES)
  end

  def test_rejects_ambiguous_tags
    2.times do
      plant = OpenStudio::Model::PlantLoop.new(@model)
      plant.additionalProperties.setFeature(MEASURE_CLASS::HEATING_PLANT_FEATURE, 'A')
    end
    assert_rejected_without_changes({ 'heating_plant_id' => 'A' }, error: /Multiple plant loops/)
  end

  def test_rejects_incompatible_tagged_plant
    require 'openstudio-standards'
    plant = Standard.build('90.1-2019').model_add_hw_loop(@model, 'NaturalGas')
    plant.additionalProperties.setFeature(MEASURE_CLASS::HEATING_PLANT_FEATURE, 'A')
    @model.getBoilerHotWaters.first.setFuelType('Electricity')
    assert_rejected_without_changes({ 'heating_plant_id' => 'A' }, error: /Incompatible heating_plant_id/)
  end

  def test_rejects_tagged_service_water
    require 'openstudio-standards'
    plant = Standard.build('90.1-2019').model_add_hw_loop(@model, 'NaturalGas')
    plant.additionalProperties.setFeature(MEASURE_CLASS::HEATING_PLANT_FEATURE, 'A')
    plant.addDemandBranchForComponent(OpenStudio::Model::WaterUseConnections.new(@model))
    assert_rejected_without_changes({ 'heating_plant_id' => 'A' }, error: /Incompatible heating_plant_id/)
  end

  def test_rejects_keyed_replace_before_removing_equipment
    add_baseboard('Zone One')
    assert_rejected_without_changes({ 'operation' => 'replace', 'target_zone_names' => 'Zone One', 'heating_plant_id' => 'A' },
                                    error: /only for create/)
  end

  def assert_system(model, zone_names)
    assert_air_service(model, zone_names)
    terminals = model.getAirTerminalSingleDuctVAVReheats
    assert_equal(zone_names.size, terminals.size)
    terminals.each { |terminal| assert(terminal.reheatCoil.to_CoilHeatingWater.is_initialized) }
    refute_empty(model.getCoilCoolingDXTwoSpeeds)
    assert_water_coils_connected(model)
  end
end