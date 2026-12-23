class ModifyEnvelopeInsulation < OpenStudio::Measure::ModelMeasure
  def name
    return "Set Envelope Construction R-Values and U-Values"
  end

  def description
    return "Sets target R-values (or U-values) for exterior walls, roofs, and floors by changing the insulation layer in construction assemblies. Accepts either R-value targets or U-value targets, which are automatically converted (R = 1/U)."
  end

  def modeler_description
    return "Raises or lowers the R-value of the insulation layer to achieve target overall R-values for exterior opaque surfaces. Supports both R-value and U-value inputs. When U-values are provided, they are converted to R-values. The insulation layer is the massless or low-conductivity layer with the highest R-value, not counting finishes such as carpet, tile, and shingles. If a construction has none, a massless insulation layer is added. If the other layers already reach the target, the insulation is removed."
  end

  def arguments(model)
    args = OpenStudio::Measure::OSArgumentVector.new
    wall_target_rvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("wall_target_rvalue", false)
    wall_target_rvalue.setDisplayName("Exterior Wall Target R-value")
    wall_target_rvalue.setDescription("Target overall R-value for exterior walls (m²K/W). Leave 0 to skip walls.")
    wall_target_rvalue.setDefaultValue(0.0)
    args << wall_target_rvalue
    wall_target_uvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("wall_target_uvalue", false)
    wall_target_uvalue.setDisplayName("Exterior Wall Target U-value (Alternative)")
    wall_target_uvalue.setDescription("Target overall U-value for exterior walls (W/m²K). Automatically converted to R-value (R = 1/U). Leave 0 to use R-value target instead.")
    wall_target_uvalue.setDefaultValue(0.0)
    args << wall_target_uvalue
    roof_target_rvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("roof_target_rvalue", false)
    roof_target_rvalue.setDisplayName("Roof/Ceiling Target R-value")
    roof_target_rvalue.setDescription("Target overall R-value for roofs and ceilings (m²K/W). Leave 0 to skip roofs.")
    roof_target_rvalue.setDefaultValue(0.0)
    args << roof_target_rvalue
    roof_target_uvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("roof_target_uvalue", false)
    roof_target_uvalue.setDisplayName("Roof/Ceiling Target U-value (Alternative)")
    roof_target_uvalue.setDescription("Target overall U-value for roofs and ceilings (W/m²K). Automatically converted to R-value (R = 1/U). Leave 0 to use R-value target instead.")
    roof_target_uvalue.setDefaultValue(0.0)
    args << roof_target_uvalue
    floor_target_rvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("floor_target_rvalue", false)
    floor_target_rvalue.setDisplayName("Floor/Foundation Target R-value")
    floor_target_rvalue.setDescription("Target overall R-value for floors and foundations (m²K/W). Leave 0 to skip floors.")
    floor_target_rvalue.setDefaultValue(0.0)
    args << floor_target_rvalue
    floor_target_uvalue = OpenStudio::Measure::OSArgument.makeDoubleArgument("floor_target_uvalue", false)
    floor_target_uvalue.setDisplayName("Floor/Foundation Target U-value (Alternative)")
    floor_target_uvalue.setDescription("Target overall U-value for floors and foundations (W/m²K). Automatically converted to R-value (R = 1/U). Leave 0 to use R-value target instead.")
    floor_target_uvalue.setDefaultValue(0.0)
    args << floor_target_uvalue
    return args
  end

  # Returns the position of the insulation layer, or nil if there is none.
  # Massless layers and low-conductivity standard materials count as insulation,
  # except finishes such as carpet pads and acoustic tile, which are matched by name.
  # If there are several, the one with the highest R-value wins.
  def find_insulation_index(layers)
    max_conductivity = 0.06 # W/m-K; insulation is about 0.02-0.05, wood and gypsum are 0.09 or more
    finish_names = /carpet|acoustic|\btiles?\b|shingle/i
    insulation_index = nil
    highest_r = 0.0

    layers.each_with_index do |layer, index|
      next if layer.name.to_s.match?(finish_names)

      standard = layer.to_StandardOpaqueMaterial
      is_insulation = layer.to_MasslessOpaqueMaterial.is_initialized ||
                      (standard.is_initialized && standard.get.thermalConductivity <= max_conductivity)
      next unless is_insulation

      layer_r = layer.to_OpaqueMaterial.get.thermalResistance
      if layer_r > highest_r
        highest_r = layer_r
        insulation_index = index
      end
    end

    insulation_index
  end

  def run(model, runner, user_arguments)
    super(model, runner, user_arguments)
    if !runner.validateUserArguments(arguments(model), user_arguments)
      return false
    end
    wall_target_rvalue = runner.getDoubleArgumentValue("wall_target_rvalue", user_arguments)
    roof_target_rvalue = runner.getDoubleArgumentValue("roof_target_rvalue", user_arguments)
    floor_target_rvalue = runner.getDoubleArgumentValue("floor_target_rvalue", user_arguments)
    wall_target_uvalue = runner.getDoubleArgumentValue("wall_target_uvalue", user_arguments)
    roof_target_uvalue = runner.getDoubleArgumentValue("roof_target_uvalue", user_arguments)
    floor_target_uvalue = runner.getDoubleArgumentValue("floor_target_uvalue", user_arguments)
    # --- begin user logic ---
    # Utility: find and modify insulation material in construction
    set_insulation_layer = lambda do |construction, target_rvalue, surface_type|
      # Cast to proper Construction type
      opt_const = construction.to_Construction
      unless opt_const.is_initialized
        runner.registerWarning("Construction '#{construction.name}' is not a standard Construction, skipping.")
        next false
      end
      construction_obj = opt_const.get

      mat_layers = construction_obj.layers
      if mat_layers.empty?
        runner.registerWarning("Construction '#{construction.name}' has no layers, skipping.")
        next false
      end

      # Calculate current R-value of the construction (all layers, all material types)
      current_rvalue = 0
      mat_layers.each do |mat|
        if mat.to_StandardOpaqueMaterial.is_initialized
          std_mat = mat.to_StandardOpaqueMaterial.get
          if std_mat.thermalConductivity > 0
            current_rvalue += std_mat.thickness / std_mat.thermalConductivity
          end
        elsif mat.to_MasslessOpaqueMaterial.is_initialized
          mml = mat.to_MasslessOpaqueMaterial.get
          # thermalResistance is the R-value for massless materials
          current_rvalue += mml.thermalResistance
        elsif mat.to_AirGap.is_initialized
          current_rvalue += mat.to_AirGap.get.thermalResistance
        end
      end

      runner.registerInfo("#{surface_type}: '#{construction.name}' current R-value = #{current_rvalue.round(4)} m²K/W, target = #{target_rvalue} m²K/W")

      r_change = target_rvalue - current_rvalue
      if r_change.abs < 0.001
        runner.registerInfo("  -> Already at target R-value, skipping.")
        next false
      end

      unless construction_obj.isOpaque
        runner.registerWarning("Construction '#{construction.name}' is not opaque, skipping.")
        next false
      end

      insulation_index = find_insulation_index(mat_layers)

      if insulation_index.nil? && r_change < 0
        runner.registerWarning("Construction '#{construction.name}' has no insulation to reduce. Its R-value stays at #{current_rvalue.round(3)} m²K/W, above the target of #{target_rvalue.round(3)}.")
        next false
      end

      if insulation_index.nil?
        # No insulation to change, so add a massless layer. In walls and roofs it goes just outside
        # the interior finish. In floors it goes on the outside, so the slab stays exposed to the zone.
        new_insulation = OpenStudio::Model::MasslessOpaqueMaterial.new(model, 'MediumRough', r_change)
        new_insulation.setName("#{construction.name} Added Insulation")
        new_index = surface_type == 'Floor' ? 0 : [mat_layers.size - 1, 1].max
        construction_obj.insertLayer(new_index, new_insulation)
        runner.registerInfo("  -> No insulation layer found, added '#{new_insulation.name}': R #{r_change.round(3)} m²K/W")
        next true
      end

      old_insulation = mat_layers[insulation_index].to_OpaqueMaterial.get
      old_r = old_insulation.thermalResistance
      new_r = old_r + r_change

      if new_r < 0.001
        # The other layers already reach the target, so no insulation is needed
        construction_obj.eraseLayer(insulation_index)
        runner.registerWarning("Removed insulation '#{old_insulation.name}' from '#{construction.name}'. The other layers have R #{(current_rvalue - old_r).round(3)} m²K/W; the target is #{target_rvalue.round(3)}.")
      else
        # Change a copy, because another construction may use the same material
        new_insulation = old_insulation.clone(model).to_OpaqueMaterial.get
        # This changes the thickness of standard materials and the R-value of massless ones
        new_insulation.setThermalResistance(new_r)
        construction_obj.setLayer(insulation_index, new_insulation)
        runner.registerInfo("  -> Updated insulation '#{old_insulation.name}' (now '#{new_insulation.name}'): R #{old_r.round(3)} → #{new_r.round(3)} m²K/W")
      end
      old_insulation.remove if old_insulation.directUseCount == 0

      true
    end

    # Validate raw inputs
    if [wall_target_rvalue, roof_target_rvalue, floor_target_rvalue, wall_target_uvalue, roof_target_uvalue, floor_target_uvalue].any? { |v| v < 0 }
      runner.registerError('R-value and U-value inputs must be >= 0. Use 0 to skip a surface type.')
      return false
    end

    # Resolve target with explicit priority: R-value first, then U-value if R is 0.
    resolve_target_rvalue = lambda do |label, target_r, target_u|
      if target_r > 0 && target_u > 0
        runner.registerWarning("#{label}: both R-value and U-value were provided. Using R-value and ignoring U-value.")
      end

      next target_r if target_r > 0
      next (1.0 / target_u) if target_u > 0

      0.0
    end

    wall_rvalue = resolve_target_rvalue.call('Wall', wall_target_rvalue, wall_target_uvalue)
    roof_rvalue = resolve_target_rvalue.call('Roof', roof_target_rvalue, roof_target_uvalue)
    floor_rvalue = resolve_target_rvalue.call('Floor', floor_target_rvalue, floor_target_uvalue)

    # Validate inputs
    if [wall_rvalue, roof_rvalue, floor_rvalue].all? { |v| v == 0 }
      runner.registerAsNotApplicable('No target R-values or U-values specified.')
      return true
    end

    unless model.is_a?(OpenStudio::Model::Model)
      runner.registerError('No model found.')
      return false
    end

    # Collect unique constructions by surface type
    wall_constructions = {}
    roof_constructions = {}
    floor_constructions = {}

    model.getSurfaces.each do |surface|
      next unless surface.outsideBoundaryCondition == 'Outdoors'

      surface_type = surface.surfaceType

      opt_construction = surface.construction
      next unless opt_construction.is_initialized
      construction = opt_construction.get
      handle = construction.handle.to_s

      if surface_type == 'Wall'
        wall_constructions[handle] = construction
      elsif surface_type == 'RoofCeiling'
        roof_constructions[handle] = construction
      elsif surface_type == 'Floor'
        floor_constructions[handle] = construction
      end
    end

    # Apply modifications
    changes_made = 0

    wall_constructions.each_value do |construction|
      if wall_rvalue > 0 && set_insulation_layer.call(construction, wall_rvalue, 'Wall')
        changes_made += 1
      end
    end

    roof_constructions.each_value do |construction|
      if roof_rvalue > 0 && set_insulation_layer.call(construction, roof_rvalue, 'Roof')
        changes_made += 1
      end
    end

    floor_constructions.each_value do |construction|
      if floor_rvalue > 0 && set_insulation_layer.call(construction, floor_rvalue, 'Floor')
        changes_made += 1
      end
    end

    if changes_made > 0
      runner.registerInitialCondition("Found #{wall_constructions.size} wall, #{roof_constructions.size} roof, and #{floor_constructions.size} floor constructions.")
      runner.registerFinalCondition("Successfully modified #{changes_made} constructions to adjust insulation.")
    else
      runner.registerAsNotApplicable('No constructions were modified (all are already at their target R-values or have no insulation to reduce).')
      return true
    end

    return true
# --- end user logic ---
  end
end

ModifyEnvelopeInsulation.new.registerWithApplication
