rotate_right = {
  [defines.direction.north] = defines.direction.east,
  [defines.direction.east] = defines.direction.south,
  [defines.direction.south] = defines.direction.west,
  [defines.direction.west] = defines.direction.north
}


function update_build_statistics(entity, force, deconstruct)
  force.get_entity_build_count_statistics(entity.surface).on_flow(entity.name,
      ((deconstruct and -1) or 1))
end

-- Script replacement creates a new entity, so its wires must be reconnected.
function entity_wires(entity)
  local wires = {}
  for id, connector in pairs(entity.get_wire_connectors(false)) do
    for _, connection in pairs(connector.connections) do
      wires[#wires + 1] = {id = id, target = connection.target, origin = connection.origin}
    end
  end
  return wires
end

function restore_wires(entity, wires)
  for _, wire in ipairs(wires) do
    assert(entity.get_wire_connector(wire.id, true).connect_to(wire.target, false, wire.origin),
      "Cannot restore a wire of " .. entity.name)
  end
end

-- Cold path: preserve indexed fluid stores across entity replacement.
local fluid_count, read_fluid, write_fluid, fluid_prototypes
if require("factorio-version").is_2_1 then
  fluid_count = function(entity) return entity.fluids_count end
  read_fluid = function(entity, index) return entity.get_fluid(index) end
  write_fluid = function(entity, index, fluid)
    if fluid then entity.set_fluid(index, fluid) else entity.clear_fluid(index) end
  end
  fluid_prototypes = function(entity, index)
    local prototype = entity.get_fluid_box_prototype(index)
    return prototype.object_name and {prototype} or prototype
  end
else
  fluid_count = function(entity) return #entity.fluidbox end
  read_fluid = function(entity, index) return entity.fluidbox[index] end
  write_fluid = function(entity, index, fluid) entity.fluidbox[index] = fluid end
  fluid_prototypes = function(entity, index)
    return {entity.fluidbox.get_prototype(index)}
  end
end

function save_fluid_contents(entity)
  local contents = {count = 0}
  if entity and entity.valid then
    contents.count = fluid_count(entity)
    for index = 1, contents.count do
      contents[index] = read_fluid(entity, index)
    end
  end
  return contents
end

function restore_fluid_contents(entity, contents)
  if not (entity and entity.valid and contents) then return end
  local count = fluid_count(entity)
  for index = count + 1, contents.count do
    assert(contents[index] == nil, "replacement has no fluid slot " .. index)
  end
  for index = 1, math.min(contents.count, count) do
    write_fluid(entity, index, contents[index])
  end
end


function replace_fluid_entity(entity, newname, force, dir)
  if (prototypes.entity[newname] == nil) then return nil end
  if (dir == nil) then dir = entity.direction end
  local mirrored = entity.mirroring
  if (entity.type == "entity-ghost") then
    local pos = entity.position
	  local surface = entity.surface
	  local requests = entity.insert_plan
	  local recipe = nil
	  if (entity.ghost_type == "assembling-machine") then
	    recipe = entity.get_recipe()
	  end
	  local tags, wires = entity.tags, entity_wires(entity)
	  entity.destroy()
    entity = surface.create_entity{
        name = "entity-ghost", force = force, direction = dir, mirror = mirrored,
	      position = pos, inner_name = newname,
	      fast_replace = true, create_build_effect_smoke = false}
    if ((entity ~= nil) and entity.valid) then
	    entity.insert_plan = requests
	    entity.tags = tags
	    restore_wires(entity, wires)
	    if (recipe ~= nil) then entity.set_recipe(recipe) end
	  end
  else
    local contents = save_fluid_contents(entity)
    local recipe_fluids
    local source_fuel = entity.prototype.fluid_energy_source_prototype ~= nil
    local target_fuel = prototypes.entity[newname].fluid_energy_source_prototype ~= nil
    if source_fuel ~= target_fuel then
      -- Fuel occupies a separate runtime slot (first in 2.1). Recipe and fuel
      -- prototypes can both have index 1. Map recipe stores by their prototype,
      -- not their runtime slot. Removing the engine releases its residual fuel.
      recipe_fluids = {}
      for index = 1, contents.count do
        local prototype = fluid_prototypes(entity, index)[1]
        if prototype.production_type ~= "none" then
          recipe_fluids[prototype.index] = {fluid = contents[index]}
        end
      end
    end
    update_build_statistics(entity, force, true)
    entity = entity.surface.create_entity{
      name = newname, force = force, direction = dir, mirror = mirrored,
	    position = entity.position, spill = false, raise_built = true,
	    fast_replace = true, create_build_effect_smoke = false}
    if ((entity ~= nil) and entity.valid) then
      if recipe_fluids then
        for index = 1, fluid_count(entity) do
          local prototype = fluid_prototypes(entity, index)[1]
          if prototype.production_type ~= "none" then
            local saved = assert(recipe_fluids[prototype.index],
              "Missing recipe fluid store " .. prototype.index)
            write_fluid(entity, index, saved.fluid)
            recipe_fluids[prototype.index] = nil
          end
        end
        for index, saved in pairs(recipe_fluids) do
          assert(saved.fluid == nil, "replacement has no recipe fluid store " .. index)
        end
      else
        restore_fluid_contents(entity, contents)
      end
	    update_build_statistics(entity, force, false)
    end
  end
  if ((entity ~= nil) and entity.valid and (dir ~= entity.direction)) then
    entity.direction = dir
  end
  return entity
end


-- local function mirror_tier(suffix)
--   if ((suffix == "combustion-chamber") or (suffix == "heat-exchanger") or
-- 	  (suffix == "boiler") or (suffix == "chimney")) then
-- 	return 1
--   elseif ((suffix == "priority-electrolyzer") or
--       (suffix == "flotation-cell") or
--       (suffix == "surge-electrolyzer") or (suffix == "hydro-plant")) then
-- 	return 2
--   elseif ((suffix == "distillery") or (suffix == "chemical-plant") or
--       (suffix == "nanofabricator")) then
--     return 3
--   end
--   return 0
-- end

-- local function mirror_event(event)
--   local player = game.players[event.player_index]
--   if ((player == nil) or (not player.valid)) then return end
--   local target = player.selected
--   if ((target == nil) or (not target.valid)) then return end

--   local name = target.name
--   local local_name = target.localised_name
--   if (target.type == "entity-ghost") then
--     name = target.ghost_name
-- 	local_name = target.ghost_localised_name
--   end

--   if (string.sub(name, 1, 8) ~= "nullius-") then return end
--   local ismirror = (string.sub(name, 9, 15) == "mirror-")
--   local offs = ((ismirror and 16) or 9)
--   local suffix = string.sub(name, offs, -3)

--   local dir = nil
--   local tier = mirror_tier(suffix)
--   if (tier == 0) then
--     return
--   elseif ((tier == 2) and (suffix == "flotation-cell")) then
-- 	dir = rotate_right[target.direction]
--   end

--   local force = (target.force or player.force)
--   if ((force == nil) or (not force.valid)) then return end
--   local tech = force.technologies["nullius-chirality-" .. tier]
--   if ((tech == nil) or (not tech.valid)) then return end
--   if (not tech.researched) then
--     player.print({"technology-description.nullius-mirror-requirement",
-- 	    tech.localised_name, local_name})
--     return
--   end

--   local newname = ("nullius-" .. ((ismirror and "") or "mirror-") ..
--       string.sub(name, offs, -1))
--   replace_fluid_entity(target, newname, force, dir)
-- end

-- script.on_event("nullius-mirror", function(event)
--   mirror_event(event)
-- end)


local function mineable_result(proto)
  if (proto == nil) then return nil end
  local mineable = proto.mineable_properties
  if ((mineable == nil) or (not mineable.minable)) then return nil end
  if (mineable.products == nil) then return nil end
  local result = mineable.products[1]
  if ((result == nil) or (result.type ~= "item")) then return nil end
  return result.name
end

local function match_pipette(pipette, player, event)
  if (event.tick > (pipette.tick + 7200)) then return nil end
  if (not (pipette.entity.valid and pipette.item.valid)) then return nil end
  local iname = pipette.item.name
  local ename = pipette.entity.name
  local entity = event.entity

  if (player.is_cursor_empty()) then return nil end
  if (player.is_cursor_blueprint()) then return nil end
  if ((player.cursor_stack ~= nil) and
      player.cursor_stack.valid_for_read) then
    if (player.cursor_stack.name ~= iname) then return nil end
  else
    if (player.cursor_ghost == nil) then return nil end
	if (player.cursor_ghost.name ~= iname) then return nil end
  end

  if (entity.type == "entity-ghost") then
    if (entity.ghost_name == ename) then return nil end
	local result = mineable_result(entity.ghost_prototype)
	if ((result == nil) or (result ~= iname)) then return nil end
  else
    if (entity.name == ename) then return nil end
    local item = event.item
    if ((item == nil) or (item.name ~= iname)) then return nil end
  end

  pipette.tick = event.tick
  -- The pipetted variant passes the same lock checks as a built one.
  local replacement = replace_fluid_entity(entity, ename, player.force, nil)
  if replacement and replacement.valid then return settle_variant(replacement) end
  return replacement
end
  
function check_pipette(event)
  if ((event == nil) or (storage.nullius_pipette == nil)) then return nil end
  local player = game.players[event.player_index]
  if ((player == nil) or (not player.valid)) then return nil end
  local pipette = storage.nullius_pipette[player.index]
  if (pipette == nil) then return nil end
  local ret = match_pipette(pipette, player, event)
  if (ret ~= nil) then return ret end
  storage.nullius_pipette[player.index] = nil
  return nil
end

function pipette_event(event)
  local player = game.players[event.player_index]
  if ((player == nil) or (not player.valid)) then return end
  if (storage.nullius_pipette == nil) then
    storage.nullius_pipette = { }
  end
  storage.nullius_pipette[player.index] = nil

  local target = player.selected
  if ((target == nil) or (not target.valid)) then return end
  local item = event.item
  if ((item == nil) or (item.place_result == nil)) then return end
  if (string.sub(item.name, 1, 8) ~= "nullius-") then return end
  if (item.place_result.name == target.name) then return end
  if (string.sub(item.name, 9, 19) == "geothermal-") then return end
  local proto = target.prototype
  if (target.type == "entity-ghost") then
	proto = target.ghost_prototype
  end
  local result = mineable_result(proto)
  if ((result == nil) or (item.name ~= result)) then return end
  if (item.place_result.name == proto.name) then return end
  if (string.sub(proto.name, 1, 8) ~= "nullius-") then return end

  storage.nullius_pipette[player.index] = {
    item = item,
	entity = proto,
	tick = event.tick
  }
end

script.on_event(defines.events.on_player_pipette, pipette_event)


-- function check_mirror(entity)
--   if ((entity == nil) or (not entity.valid)) then return end
--   if (entity.type ~= "entity-ghost") then return end
--   local name = entity.ghost_name
--   if (string.sub(name, 1, 15) ~= "nullius-mirror-") then return end
--   local suffix = string.sub(name, 16, -3)
--   local tier = mirror_tier(suffix)
--   if (tier == 0) then return end

--   local force = entity.force
--   if ((force == nil) or (not force.valid)) then return end
--   local tech = force.technologies["nullius-chirality-" .. tier]
--   if ((tech == nil) or (not tech.valid)) then return end
--   if (tech.researched) then return end

--   local newname = ("nullius-" .. string.sub(name, 16, -1))
--   replace_fluid_entity(entity, newname, force, nil)
-- end
