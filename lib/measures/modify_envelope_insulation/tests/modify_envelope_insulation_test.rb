require 'openstudio'
require 'openstudio/measure/ShowRunnerOutput'
require 'minitest/autorun'
require_relative '../measure'

class ModifyEnvelopeInsulationTest < Minitest::Test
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
    measure = ModifyEnvelopeInsulation.new
    model = load_test_model
    arguments = measure.arguments(model)
    assert_equal(6, arguments.size)
  end

  def test_good_argument_values
    measure = ModifyEnvelopeInsulation.new
    osw = OpenStudio::WorkflowJSON.new
    runner = OpenStudio::Measure::OSRunner.new(osw)
    model = load_test_model
    arguments = measure.arguments(model)
    argument_map = OpenStudio::Measure.convertOSArgumentVectorToMap(arguments)
    args_hash = {}
    args_hash['wall_target_rvalue'] = 0.0
    args_hash['roof_target_rvalue'] = 0.0
    args_hash['floor_target_rvalue'] = 0.0
    args_hash['wall_target_uvalue'] = 0.0
    args_hash['roof_target_uvalue'] = 0.0
    args_hash['floor_target_uvalue'] = 0.0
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
    assert_includes(['Success', 'NA'], result.value.valueName)
  end

  # Layers are listed from outside to inside
  def make_construction(model, layers, surface_type = 'Wall')
    construction = OpenStudio::Model::Construction.new(model)
    construction.setLayers(layers)
    vertices = [[0, 0, 0], [1, 0, 0], [1, 0, 1]].map { |x, y, z| OpenStudio::Point3d.new(x, y, z) }
    surface = OpenStudio::Model::Surface.new(vertices, model)
    surface.setSurfaceType(surface_type)
    surface.setOutsideBoundaryCondition('Outdoors')
    surface.setConstruction(construction)
    construction
  end

  def make_material(model, name, thickness, conductivity)
    material = OpenStudio::Model::StandardOpaqueMaterial.new(model, 'Smooth', thickness, conductivity, 800, 830)
    material.setName(name)
    material
  end

  def make_massless(model, name, rvalue)
    material = OpenStudio::Model::MasslessOpaqueMaterial.new(model, 'Smooth', rvalue)
    material.setName(name)
    material
  end

  def run_measure(model, targets, expected_result = 'Success')
    measure = ModifyEnvelopeInsulation.new
    runner = OpenStudio::Measure::OSRunner.new(OpenStudio::WorkflowJSON.new)
    argument_map = OpenStudio::Measure.convertOSArgumentVectorToMap(measure.arguments(model))
    targets.each do |name, value|
      argument = argument_map[name].clone
      argument.setValue(value)
      argument_map[name] = argument
    end
    measure.run(model, runner, argument_map)
    assert_equal(expected_result, runner.result.value.valueName)
  end

  def layer_rvalues(construction)
    construction.layers.map { |layer| layer.to_OpaqueMaterial.get.thermalResistance.round(3) }
  end

  def test_massless_insulation_between_mass_layers
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    insulation = make_massless(model, 'Insulation', 1.0)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, insulation, gypsum])

    run_measure(model, 'wall_target_rvalue' => 3.0)

    # Only the insulation changes: 3.0 - 0.2 - 0.1 = 2.7
    assert_equal([0.2, 2.7, 0.1], layer_rvalues(wall))
    assert_equal(0.016, gypsum.thickness)
  end

  def test_standard_insulation_gets_thicker
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    insulation = make_material(model, 'Insulation', 0.04, 0.04)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, insulation, gypsum])

    run_measure(model, 'wall_target_uvalue' => 0.5)

    # U 0.5 is R 2.0: 2.0 - 0.2 - 0.1 = 1.7
    assert_equal([0.2, 1.7, 0.1], layer_rvalues(wall))
    assert_in_delta(1.7 * 0.04, wall.layers[1].to_StandardOpaqueMaterial.get.thickness, 0.0001)
  end

  def test_insulation_is_chosen_over_carpet_pad
    model = OpenStudio::Model::Model.new
    carpet_pad = make_massless(model, 'Carpet Pad', 0.2)
    concrete = make_material(model, 'Concrete', 0.1, 1.0)
    insulation = make_massless(model, 'Insulation', 1.0)
    floor = make_construction(model, [carpet_pad, concrete, insulation], 'Floor')

    run_measure(model, 'floor_target_rvalue' => 3.0)

    assert_equal([0.2, 0.1, 2.7], layer_rvalues(floor))
  end

  def test_weak_insulation_is_chosen_over_carpet_pad
    model = OpenStudio::Model::Model.new
    insulation = make_massless(model, 'Typical Insulation', 0.03)
    concrete = make_material(model, 'Concrete', 0.1, 1.0)
    carpet_pad = make_massless(model, 'Typical Carpet Pad', 0.2)
    floor = make_construction(model, [insulation, concrete, carpet_pad], 'Floor')

    run_measure(model, 'floor_target_rvalue' => 3.0)

    assert_equal([2.7, 0.1, 0.2], layer_rvalues(floor))
  end

  def test_carpeted_slab_gets_new_insulation_outside_the_slab
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.1, 1.0)
    carpet_pad = make_massless(model, 'Typical Carpet Pad', 0.2)
    floor = make_construction(model, [concrete, carpet_pad], 'Floor')

    run_measure(model, 'floor_target_rvalue' => 3.0)

    assert_equal([2.7, 0.1, 0.2], layer_rvalues(floor))
    assert(floor.layers[0].to_MasslessOpaqueMaterial.is_initialized)
  end

  def test_lower_target_does_not_remove_carpet_pad
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.1, 1.0)
    carpet_pad = make_massless(model, 'Typical Carpet Pad', 0.2)
    floor = make_construction(model, [concrete, carpet_pad], 'Floor')

    run_measure(model, { 'floor_target_rvalue' => 0.15 }, 'NA')

    assert_equal([0.1, 0.2], layer_rvalues(floor))
  end

  def test_acoustic_tile_is_not_thickened
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.1, 1.0)
    tile = make_material(model, 'F16 Acoustic tile', 0.018, 0.06)
    roof = make_construction(model, [concrete, tile], 'RoofCeiling')

    run_measure(model, 'roof_target_rvalue' => 3.0)

    assert_equal([0.1, 2.6, 0.3], layer_rvalues(roof))
    assert_equal(0.018, tile.thickness)
  end

  def test_shared_insulation_changes_only_in_the_target_construction
    model = OpenStudio::Model::Model.new
    insulation = make_massless(model, 'Insulation', 1.0)
    wall = make_construction(model, [insulation])
    roof = make_construction(model, [insulation], 'RoofCeiling')

    run_measure(model, 'wall_target_rvalue' => 3.0)

    assert_equal([3.0], layer_rvalues(wall))
    assert_equal([1.0], layer_rvalues(roof))
  end

  def test_lower_target_reduces_insulation
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    insulation = make_massless(model, 'Insulation', 2.0)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, insulation, gypsum])

    run_measure(model, 'wall_target_rvalue' => 1.0)

    # 1.0 - 0.2 - 0.1 = 0.7
    assert_equal([0.2, 0.7, 0.1], layer_rvalues(wall))
  end

  def test_insulation_is_removed_when_other_layers_exceed_target
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    insulation = make_massless(model, 'Insulation', 2.0)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, insulation, gypsum])

    run_measure(model, 'wall_target_rvalue' => 0.25)

    assert_equal([0.2, 0.1], layer_rvalues(wall))
  end

  def test_lower_target_leaves_uninsulated_construction_alone
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, gypsum])

    run_measure(model, { 'wall_target_rvalue' => 0.25 }, 'NA')

    assert_equal([0.2, 0.1], layer_rvalues(wall))
  end

  def test_uninsulated_construction_gets_a_new_massless_layer
    model = OpenStudio::Model::Model.new
    concrete = make_material(model, 'Concrete', 0.2, 1.0)
    gypsum = make_material(model, 'Gypsum', 0.016, 0.16)
    wall = make_construction(model, [concrete, gypsum])

    run_measure(model, 'wall_target_rvalue' => 3.0)

    # The new layer goes between the concrete and the gypsum
    assert_equal([0.2, 2.7, 0.1], layer_rvalues(wall))
    assert(wall.layers[1].to_MasslessOpaqueMaterial.is_initialized)
  end
end
