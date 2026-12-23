require 'openstudio'
require 'openstudio/measure/ShowRunnerOutput'
require 'minitest/autorun'
require_relative '../measure'

class SetInfiltrationByAchTest < Minitest::Test
  def load_test_model
    test_model = File.join(File.dirname(__FILE__), 'test_model.osm')
    if File.exist?(test_model)
      vt = OpenStudio::OSVersion::VersionTranslator.new
      model = vt.loadModel(OpenStudio::Path.new(test_model))
      return model.get if model.is_initialized
    end
    OpenStudio::Model::Model.new
  end

  def test_number_of_arguments
    measure = SetInfiltrationByAch.new
    model = load_test_model
    arguments = measure.arguments(model)
    assert_equal(3, arguments.size)
  end

  def test_good_argument_values
    measure = SetInfiltrationByAch.new
    osw = OpenStudio::WorkflowJSON.new
    runner = OpenStudio::Measure::OSRunner.new(osw)
    model = load_test_model
    arguments = measure.arguments(model)
    argument_map = OpenStudio::Measure.convertOSArgumentVectorToMap(arguments)
    args_hash = {}
    args_hash['input_type'] = 'ACH50'
    args_hash['ach_value'] = 3.0
    args_hash['n_factor'] = 20.0
    arguments.each do |arg|
      temp_arg_var = arg.clone
      if args_hash.key?(arg.name)
        assert(temp_arg_var.setValue(args_hash[arg.name]))
      end
      argument_map[arg.name] = temp_arg_var
    end
    measure.run(model, runner, argument_map)
    result = runner.result
    show_output(result)
    assert_equal('Success', result.value.valueName)
  end

  # A 10 x 10 m space, 3 m high
  def add_space(model, x)
    points = OpenStudio::Point3dVector.new
    [[x, 0], [x, 10], [x + 10, 10], [x + 10, 0]].each { |px, py| points << OpenStudio::Point3d.new(px, py, 0) }
    space = OpenStudio::Model::Space.fromFloorPrint(points, 3, model).get
    space.setThermalZone(OpenStudio::Model::ThermalZone.new(model))
    space
  end

  def add_infiltration(model, space_or_type)
    infiltration = OpenStudio::Model::SpaceInfiltrationDesignFlowRate.new(model)
    infiltration.setFlowperExteriorSurfaceArea(0.0003)
    if space_or_type.is_a?(OpenStudio::Model::Space)
      infiltration.setSpace(space_or_type)
    else
      infiltration.setSpaceType(space_or_type)
    end
    infiltration
  end

  def run_with_natural_ach(model, ach)
    measure = SetInfiltrationByAch.new
    runner = OpenStudio::Measure::OSRunner.new(OpenStudio::WorkflowJSON.new)
    argument_map = OpenStudio::Measure.convertOSArgumentVectorToMap(measure.arguments(model))
    { 'input_type' => 'ACH_natural', 'ach_value' => ach }.each do |name, value|
      argument = argument_map[name].clone
      assert(argument.setValue(value))
      argument_map[name] = argument
    end
    measure.run(model, runner, argument_map)
    assert_equal('Success', runner.result.value.valueName)
  end

  def test_ach_is_unchanged_when_every_space_has_infiltration
    model = OpenStudio::Model::Model.new
    first = add_infiltration(model, add_space(model, 0))
    second = add_infiltration(model, add_space(model, 10))

    run_with_natural_ach(model, 0.5)

    assert_in_delta(0.5, first.airChangesperHour.get, 0.001)
    assert_in_delta(0.5, second.airChangesperHour.get, 0.001)
  end

  def test_ach_is_raised_when_a_core_space_has_no_infiltration
    model = OpenStudio::Model::Model.new
    perimeter = add_space(model, 0)
    add_space(model, 10) # core
    # HVAC-on and HVAC-off objects in one space, as create_typical makes them
    hvac_on = add_infiltration(model, perimeter)
    hvac_off = add_infiltration(model, perimeter)

    run_with_natural_ach(model, 0.5)

    assert_in_delta(1.0, hvac_on.airChangesperHour.get, 0.001)
    assert_in_delta(1.0, hvac_off.airChangesperHour.get, 0.001)
  end

  def test_zone_multiplier_counts_in_the_volume
    model = OpenStudio::Model::Model.new
    infiltration = add_infiltration(model, add_space(model, 0))
    core = add_space(model, 10)
    core.thermalZone.get.setMultiplier(3)

    run_with_natural_ach(model, 0.5)

    # 1 of 4 equal volumes has infiltration
    assert_in_delta(2.0, infiltration.airChangesperHour.get, 0.001)
  end

  def test_infiltration_on_a_space_type_covers_its_spaces
    model = OpenStudio::Model::Model.new
    space_type = OpenStudio::Model::SpaceType.new(model)
    add_space(model, 0).setSpaceType(space_type)
    add_space(model, 10).setSpaceType(space_type)
    infiltration = add_infiltration(model, space_type)

    run_with_natural_ach(model, 0.5)

    assert_in_delta(0.5, infiltration.airChangesperHour.get, 0.001)
  end

  def test_attic_is_not_counted
    model = OpenStudio::Model::Model.new
    infiltration = add_infiltration(model, add_space(model, 0))
    attic = add_space(model, 10)
    attic.setPartofTotalFloorArea(false)

    run_with_natural_ach(model, 0.5)

    assert_in_delta(0.5, infiltration.airChangesperHour.get, 0.001)
  end
end
