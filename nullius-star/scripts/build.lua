local meter = require("scripts.fulgora_meter")
local reinjection = require("scripts.fulgora_reinjection")
local supercapacitors = require("scripts.supercapacitors")
local overcharged_assemblers = require("scripts.overcharged_assemblers")
local gleba_transitions = require("scripts.gleba_transitions")
local bioreactors = require("scripts.bioreactors")

local VARIANT_CHECKS = {reinjection.built, overcharged_assemblers.built, supercapacitors.built,
  gleba_transitions.built, bioreactors.built}

-- A mode variant built where it is locked or invalid reverts; returns what remains.
function settle_variant(entity)
  for _, built in ipairs(VARIANT_CHECKS) do
    local result = built(entity)
    if result ~= entity then return result end
  end
  return entity
end

function entity_added(entity, handbuilt, tags)
  meter.built(entity,tags)
  if settle_variant(entity) ~= entity then return end
  fulgora_collectors.add(entity)
  grounding_coils.built(entity)
  astronomy.built(entity)
  antiproton.built(entity)
  if (entity.type == "spider-vehicle") then
	  mecha_added(entity)
    return
  end
  -- Spawn heat interface for bot-placed pneumatic machines.
  if string.sub(entity.name, -10) == "-pneumatic" then
    vulcanus_heat.add_heat_interface(entity)
  end
  -- Restore the surface share when a gas vent is built.
  if string.sub(entity.name, -8) == "-gasvent" then
    vulcanus_gasvent.register(entity)
  end
  if (string.sub(entity.name, 1, 8) ~= "nullius-") then
    if (entity.name == "entity-ghost") then
      local result = check_pipette(handbuilt)
      if (result ~= nil) then entity = result end
      --check_mirror(entity)
    elseif (entity.type == "constant-combinator" and
            string.sub(entity.name, 1, 12) == "cargo-drone-") then
      build_wind_mod_entity(entity)
    end
    return
  end

  local suffix = string.sub(entity.name, 9, -2)
  if (string.sub(suffix, 1, 5) == "wind-") then
    if (string.sub(suffix, 6, -1) == "build-") then
      build_wind_turbine(entity, (string.byte(entity.name, 20) - 48))
    elseif (string.sub(suffix, 6, -1) == "base-") then
      build_wind_turbine(entity, (string.byte(entity.name, 19) - 48))
    end
  elseif (string.sub(suffix, 1, 11) == "geothermal-") then
    if (string.sub(suffix, 12, -1) == "build-") then
      build_geothermal_plant(entity, (string.byte(entity.name, 26) - 48))
    elseif (string.sub(suffix, 12, -1) == "reactor-") then
      build_geothermal_plant(entity, (string.byte(entity.name, 28) - 48))
    end
  elseif (string.sub(suffix, 1, 8) == "turbine-") then
    local new_entity = check_pipette(handbuilt)
	if (new_entity ~= nil) then entity = new_entity end
    build_turbine(entity)
  elseif (suffix == "stirling-engine-") then
    build_stirling_engine(entity, (string.byte(entity.name, 25) - 48))
  elseif (suffix == "solar-collector-") then
    build_solar_collector(entity, (string.byte(entity.name, 25) - 48))
  elseif (suffix == "thermal-tank-build-") then
    build_thermal_tank(entity, (string.byte(entity.name, 28) - 48))
  elseif (suffix == "align-concordance-transmitte") then
    build_transmitter(entity)
  elseif (string.sub(entity.name, 9, 24) == "seawater-intake-") then
    local surface = entity.surface
    if surface and surface.planet and surface.planet.name == "nullius-vulcanus" then
      local tier = string.sub(entity.name, 25)
      replace_fluid_entity(entity, "nullius-lava-intake-" .. tier, entity.force, nil)
    end
  elseif (entity.type == "beacon") then
    build_beacon(entity)
  else
    check_pipette(handbuilt)
  end
end

function entity_removed(entity, died)
  meter.remove(entity)
  astronomy.remove(entity.unit_number)
  if grounding_coils.is_coil(entity.name) then remove_wind_mod_entity(entity) end
  if entity.type=="electric-pole" then fulgora_collectors.remove(entity.unit_number) end
  -- Clean up heat interface for any pneumatic machine (before prefix check).
  if string.sub(entity.name, -10) == "-pneumatic" then
    vulcanus_heat.remove_heat_interface(entity.unit_number, entity)
  end
  if string.sub(entity.name, -8) == "-gasvent" then
    vulcanus_gasvent.remove(entity.unit_number)
  end
  if (string.sub(entity.name, 1, 8) ~= "nullius-") then
    if (entity.type == "constant-combinator" and
        string.sub(entity.name, 1, 12) == "cargo-drone-") then
      remove_wind_mod_entity(entity)
    else
      return
    end
  end
  local suffix = string.sub(entity.name, 9, -2)
  if (suffix == "wind-base-") then
    remove_wind_turbine(entity, died, (string.byte(entity.name, 19) - 48))
  elseif (suffix == "stirling-engine-") then
    remove_stirling_engine(entity, died, (string.byte(entity.name, 25) - 48))
  elseif (suffix == "solar-collector-") then
    remove_solar_collector(entity, died, (string.byte(entity.name, 25) - 48))
  elseif (entity.type == "beacon") then
    remove_beacon(entity.unit_number)
  elseif (string.sub(suffix, 1, 8) == "turbine-") then
    remove_turbine(entity.unit_number)
  elseif (suffix == "align-concordance-transmitte") then
    remove_transmitter(entity.unit_number)
  end
end


function entity_hand_built(event)
  entity_added(event.entity, event, event.tags)
end
function entity_bot_built(event)
  entity_added(event.entity, nil, event.tags)
end
function entity_raised(event)
  entity_added(event.entity, nil, event.tags)
end
function entity_cloned(event)
  if meter.cloned(event) then return end
  if astronomy.cloned(event.destination) then return end
  if grounding_coils.cloned(event.destination) then return end
  if fulgora_overload.cloned(event.destination) then return end
  antiproton.built(event.destination)
  local destination = reinjection.built(event.destination)
  if not destination then return end
  local entity = bioreactors.built(gleba_transitions.built(supercapacitors.built(
    overcharged_assemblers.built(destination))))
  fulgora_collectors.cloned(entity)
  local solar_level = entity and entity.valid and
    string.match(entity.name, "^nullius%-solar%-collector%-(%d)$")
  if solar_level then build_solar_collector(entity, tonumber(solar_level)) end
  if entity and entity.valid and
      string.sub(entity.name, -10) == "-pneumatic" then
    vulcanus_heat.add_heat_interface(entity)
  end
end
local refundable_burnt_results = {
  ["nullius-uncharged-battery-1"] = true,
  ["nullius-uncharged-battery-2"] = true,
  ["nullius-uncharged-battery-3"] = true,
  ["nullius-canister"] = true,
  ["nullius-water-canister"] = true,
}

function entity_mined(event)
  local burner = event.entity.burner
  local fuel = burner and burner.currently_burning
  if fuel then
    local result = fuel.name.burnt_result
    if result and refundable_burnt_results[result.name] then
      local stack = {name = result.name, quality = fuel.quality, count = 1}
      if not event.buffer.can_insert(stack) then
        event.buffer.resize(#event.buffer + 1)
      end
      assert(event.buffer.insert(stack) == 1, "Cannot return mined entity's spent fuel")
    end
  end
  entity_removed(event.entity, false)
end
function entity_died(event)
  if script_kill then return end
  entity_removed(event.entity, true)
end
function entity_destroyed(event)
  if meter.destroyed(event) then return end
  if fulgora_collectors.destroyed(event) then return end
  if (script_kill or (event.type ~= defines.target_type.entity)) then return end
  local unit_number = event.useful_id
  remove_body_tag(unit_number)
  astronomy.remove(unit_number)
  if (vulcanus_gasvent.destroyed(event)) then return end
  if (vulcanus_heat.remove_heat_interface(unit_number)) then return end
  if (destroyed_stirling_engine(unit_number)) then return end
  if (destroyed_wind_turbine(unit_number)) then return end
  if (destroyed_wind_mod_entity(unit_number)) then return end
  if (remove_beacon(unit_number)) then return end
  if (remove_turbine(unit_number)) then return end
  if (remove_transmitter(unit_number)) then return end
end

script.on_event(defines.events.on_built_entity, entity_hand_built)
script.on_event(defines.events.on_robot_built_entity, entity_bot_built)
-- Platform construction raises its own events with the robot event payloads.
script.on_event(defines.events.on_space_platform_built_entity, entity_bot_built)
script.on_event(defines.events.script_raised_built, entity_raised)
script.on_event(defines.events.script_raised_revive, entity_raised)
script.on_event(defines.events.on_entity_cloned, entity_cloned)

script.on_event(defines.events.on_player_mined_entity, entity_mined)
script.on_event(defines.events.on_robot_mined_entity, entity_mined)
script.on_event(defines.events.on_space_platform_mined_entity, entity_mined)
script.on_event(defines.events.on_entity_died, entity_died)
script.on_event(defines.events.on_object_destroyed, entity_destroyed)
-- One handler: a second registration of this event would replace the first.
script.on_event(defines.events.script_raised_teleported, function(event)
  local entity = event.entity
  fulgora_collectors.add(entity)
  grounding_coils.built(entity)
  astronomy.built(entity)
  antiproton.built(entity)
end)


function update_tick()
  autocraft.update_tick()
  update_wind()
  update_geothermal()
  update_solar()

  -- Update Vulcanus pneumatic heat interfaces (bucketed, one bucket per tick).
  vulcanus_heat.update()

  local tickmod1 = (game.tick % 13)
  if (tickmod1 == 2) then
    update_mechas()
  elseif (tickmod1 == 5) then
    update_checkpoints()
  elseif (tickmod1 == 7) then
    update_grass()
  elseif (tickmod1 == 9) then
    update_align()
  elseif (tickmod1 == 10) then
    --check_fixing_machines()
  elseif (tickmod1 == 11) then
    local tickmod2 = (game.tick % 15)
    if (tickmod2 == 2) then
      update_oxygen()
    elseif (tickmod2 == 9) then
      update_generators()
	end
  end
end

script.on_event(defines.events.on_tick, update_tick)
