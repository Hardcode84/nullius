local grid_meter = require("scripts.fulgora_meter")
local connector_offset = {
  [defines.direction.north] = {x = 0, y = -2.15},
  [defines.direction.east] = {x = 2.15, y = 0},
  [defines.direction.south] = {x = 0, y = 2.15},
  [defines.direction.west] = {x = -2.15, y = 0}
}

local function turbine_priority(name)
  local priority = string.sub(name, -9, -2)
  if (priority == "-backup-") then
    return "backup"
  elseif (priority == "tandard-") then
    return "standard"
  elseif (priority == "exhaust-") then
    return "exhaust"
  end
  return nil
end

local function turbine_type(name)
  local typestr = string.sub(name, 17, 21)
  if (typestr == "open-") then
    return "open"
  elseif (typestr == "close") then
    return "closed"
  end
  return nil
end


function build_turbine(entity)
  if (not (entity.valid and entity.supports_direction)) then return end

  local entry = { }
  if (storage.nullius_turbines == nil) then
    storage.nullius_turbines = { }
  elseif (storage.nullius_turbines[entity.unit_number] == entry) then
    return
  end

  local tier = (string.byte(entity.name, -1) - 48)
  if ((tier < 1) or (tier > 3)) then return end
  local dir = entity.direction
  local offs = connector_offset[dir]
  if (offs == nil) then return end

  local typestr = turbine_type(entity.name)
  local priority = turbine_priority(entity.name)
  if ((typestr == nil) or (priority == nil)) then return end

  script.register_on_object_destroyed(entity)
  storage.nullius_turbines[entity.unit_number] = entry

  local pos = entity.position
  local surface = entity.surface
  entry.connector = surface.create_entity{
      name = "nullius-turbine-connector",
	  force = entity.force, direction = dir,
	  position = {x = (pos.x + offs.x), y = (pos.y + offs.y)}}
  entry.generator = surface.create_entity{
      name = "nullius-turbine-generator-" .. typestr ..
	      "-" .. priority .. "-" .. tier,
	  force = entity.force, direction = dir, position = pos}
  if ((entry.connector == nil) or (entry.generator == nil)) then return end

  if (priority == "exhaust") then
    local revdir = rotate_right[rotate_right[dir]]
	  local roffs = connector_offset[revdir]
    entry.vent = surface.create_entity{
      name = "nullius-turbine-vent" .. "-" .. tier,
	    force = entity.force, direction = revdir,
	    position = {x = (pos.x + roffs.x), y = (pos.y + roffs.y)}}
  end
end

local function destroy_if_valid(entity, raise_destroy)
  if ((entity ~= nil) and entity.valid) then
    entity.destroy({ raise_destroy = raise_destroy })
  end
end

function remove_turbine(unit)
  if (storage.nullius_turbines == nil) then return false end
  local entry = storage.nullius_turbines[unit]
  if (entry == nil) then return false end
  storage.nullius_turbines[unit] = nil
  destroy_if_valid(entry.connector)
  destroy_if_valid(entry.generator)
  destroy_if_valid(entry.vent)
  return true
end


local function replace_turbine(entity, force, newname)
  local surface = entity.surface
  local furnace_contents = save_fluid_contents(entity)
  local connector_contents = nil
  local generator_contents = nil
  local entry = storage.nullius_turbines[entity.unit_number]
  if (entry ~= nil) then
    connector_contents = save_fluid_contents(entry.connector)
	  generator_contents = save_fluid_contents(entry.generator)
	  remove_turbine(entity.unit_number)
  end

  if (newname ~= nil) then
    update_build_statistics(entity, force, true)
    entity = surface.create_entity{
        name = newname, force = force, direction = entity.direction,
	    position = entity.position, spill = false, raise_built = true,
	    fast_replace = true, create_build_effect_smoke = false}
	if ((entity == nil) or (not entity.valid)) then return end
	update_build_statistics(entity, force, false)
  end

  build_turbine(entity)
  restore_fluid_contents(entity, furnace_contents)
  local newentry = storage.nullius_turbines[entity.unit_number]
  if (newentry ~= nil) then
    restore_fluid_contents(newentry.connector, connector_contents)
	restore_fluid_contents(newentry.generator, generator_contents)
  end
end

local function toggle_turbine(entity, entityname, force)
  local typestr = turbine_type(entityname)
  local priority = turbine_priority(entityname)
  if ((typestr == nil) or (priority == nil)) then return end

  if (priority == "backup") then
    priority = "standard"
  elseif (priority == "standard") then
    priority = "exhaust"
  elseif (priority == "exhaust") then
    priority = "backup"
  else
    return
  end

  local newname = "nullius-turbine-" .. typestr .. "-" ..
      priority .. string.sub(entityname, -2, -1)
  if (entity.type == "entity-ghost") then
    replace_fluid_entity(entity, newname, force, nil)
  else
    replace_turbine(entity, force, newname)
  end
end

local function scan_surge_priority(name)
  local offs = 9
  -- if (string.sub(name, 9, 15) == "mirror-") then
  --   offs = 16
  -- end
  local offs2 = offs + 5
  local priority = string.sub(name, offs, offs2)
  if (priority == "surge-") then
	priority = "surge"
  elseif (priority == "priori") then
	priority = "priority"
	offs2 = offs2 + 3
  else
    return nil
  end
  return { priority = priority, offs1 = offs, offs2 = offs2 }
end

local function toggle_surge(entity, entityname, force)
  local surge = scan_surge_priority(entityname)
  if (surge == nil) then return end
  local priority = surge.priority
  if (priority == "surge") then
    priority = "priority"
  else
    priority = "surge"
  end
  local newname = string.sub(entityname, 1, (surge.offs1 - 1)) ..
      priority .. string.sub(entityname, surge.offs2, -1)
  replace_fluid_entity(entity, newname, force, nil)
end


-- Hangar and relay names: nullius-<kind>[-construction]-<tier>[-gleba].
local function scan_hangar_name(name)
  local base, mode = string.match(name, "^(.-)(%-gleba)$")
  base = base or name
  local prefix, tier = string.match(base, "^(.-)%-construction%-(%d)$")
  if prefix then return {prefix = prefix, tier = tier, mode = mode or "", iscon = true} end
  prefix, tier = string.match(base, "^(.-)%-(%d)$")
  return {prefix = prefix, tier = tier, mode = mode or "", iscon = false}
end

local function toggle_hangar(entity, entityname, force)
  local hangar = scan_hangar_name(entityname)
  local midfix = hangar.iscon and "-" or "-construction-"
  replace_fluid_entity(entity, hangar.prefix .. midfix .. hangar.tier .. hangar.mode, force, nil)
end


local function valid_entity_name(entity, no_prefix)
  if ((entity == nil) or (not entity.valid)) then return nil end
  local name = entity.name
  if (entity.type == "entity-ghost") then
    name = entity.ghost_name
  end
  if not no_prefix and (string.sub(name, 1, 8) ~= "nullius-") then return nil end
  return name
end

local function is_surge_entity(name)
  local suffix = string.sub(name, -13, -2)
  return ((suffix == "lectrolyzer-") or (suffix == "-compressor-"))
end

local function is_hangar_entity(name)
  local suffix = string.sub(name, 9, 14)
  return ((suffix == "hangar") or (suffix == "relay-"))
end

local function is_pump_entity(name)
  local names = {"nullius-pump-1", "nullius-pump-2", "pump", "nullius-small-pump-1", "nullius-small-pump-2"}
  for _, n in ipairs(names) do
    if (n == name) then return true end
  end
  return false
end

local function is_conf_valve_entity(name)
  local names = {"nullius-togglable-pump-1", "nullius-togglable-pump-2", "nullius-togglable-pump-3", "nullius-togglable-small-pump-1", "nullius-togglable-small-pump-2"}
  for _, n in ipairs(names) do
    if (n == name) then return true end
  end
  return false
end

local function is_togglable_pump_entity(name)
  return is_pump_entity(name) or is_conf_valve_entity(name)
end

local function conf_valve_check_one_way(circuit_condition, unit_number)
  if circuit_condition == nil then return false end
  if circuit_condition.comparator == nil then return false end
  if circuit_condition.comparator == '>' then
    local signal_first = circuit_condition.first_signal
    if signal_first == nil then return false end
    if signal_first.type == "virtual" and signal_first.name == "signal-I" then
      local signal_second = circuit_condition.second_signal
      if signal_second == nil then return false end
      if  signal_second.type == "virtual" and signal_second.name == "signal-O" then
        storage.nullius_valves[unit_number] = true
      end
    end
  end
end

local function toggle_pump(entity, name, force, circuit_condition)
  if storage.nullius_valves == nil then
    storage.nullius_valves = { }
  end
  local position = entity.position
  local direction = entity.direction
  local surface = entity.surface
  local names = {["nullius-pump-1"]  = "nullius-togglable-pump-1", ["nullius-pump-2"] = "nullius-togglable-pump-2", ["pump"] = "nullius-togglable-pump-3", ["nullius-small-pump-1"] = "nullius-togglable-small-pump-1", ["nullius-small-pump-2"] = "nullius-togglable-small-pump-2"}

  --local fluid_contents = save_fluid_contents(entity)
  storage.nullius_valves[entity.unit_number] = nil
  local conf_valve = nil
  if (entity.type == "entity-ghost") then
    destroy_if_valid(entity, true)
    conf_valve = surface.create_entity({
        name = "entity-ghost",
        inner_name = names[name],
        position = position,
        force = force,
        direction = direction,
        raise_built = true,
        create_build_effect_smoke = false
    })
  else
    destroy_if_valid(entity, true)
    conf_valve = surface.create_entity({
        name = names[name],
        position = position,
        force = force,
        direction = direction,
        raise_built = true,
    })
  end
  if circuit_condition ~= nil then
    local control_behavior = conf_valve.get_or_create_control_behavior()
    control_behavior.circuit_condition = table.deepcopy(circuit_condition)
    conf_valve_check_one_way(control_behavior.circuit_condition, conf_valve.unit_number)
  end

  --restore_fluid_contents(conf_valve, fluid_contents)
end

local function toggle_conf_valve(entity, name, force, force_toggle)
  if storage.nullius_valves == nil then
    storage.nullius_valves = { }
  end
  if storage.nullius_valves[entity.unit_number] or force_toggle then
    storage.nullius_valves[entity.unit_number] = nil
    local position = entity.position
    local direction = entity.direction
    local surface = entity.surface
    local names = {["nullius-togglable-pump-1"]  = "nullius-pump-1", ["nullius-togglable-pump-2"] = "nullius-pump-2", ["nullius-togglable-pump-3"] = "pump", ["nullius-togglable-small-pump-1"] = "nullius-small-pump-1", ["nullius-togglable-small-pump-2"] = "nullius-small-pump-2"}

    --local fluid_contents = save_fluid_contents(entity) -- todo: use the fluidbox api to get the linked entity(internal gauge) and save fluid contents this way
    local pump = nil
    if (entity.type == "entity-ghost") then
      destroy_if_valid(entity, true)
      pump = surface.create_entity({
            name = "entity-ghost",
            inner_name = names[name],
            position = position,
            force = force,
            direction = direction,
            raise_built = true,
            create_build_effect_smoke = false
      })
    else
      destroy_if_valid(entity, true)
      pump = surface.create_entity({
            name = names[name],
            position = position,
            force = force,
            direction = direction,
            raise_built = true,
      })
    end

    --restore_fluid_contents(pump, fluid_contents)
    return
  end
  local control_behavior = entity.get_or_create_control_behavior()
  conf_valve_check_one_way(control_behavior.circuit_condition, entity.unit_number)
end

local transitions = require("scripts.transitions")

-- Pump settings that keep their meaning in another pump mode. A valve mode is its
-- circuit condition, so settings never cross between pumps and valves.
local PUMP_SETTINGS = {"circuit_enable_disable", "circuit_condition", "connect_to_logistic_network",
  "logistic_condition", "set_filter"}

-- Togglable pumps, including their pneumatic modes, are the valves.
local function same_pump_kind(name, newname)
  local function pump(n) return prototypes.entity[n].type == "pump" end
  local function valve(n) return string.find(n, "togglable-", 1, true) ~= nil end
  return pump(name) and pump(newname) and valve(name) == valve(newname)
end

-- Global helpers for pump/valve transitions (used by vulcanus_transitions.lua).
-- Replaces entity by destroy+create (pumps and valves cannot fast_replace), so
-- this moves the build count, wires, ghost tags and pump settings itself.
function replace_pump_valve(entity, newname, force)
  local position = entity.position
  local direction = entity.direction
  local surface = entity.surface
  local is_ghost = (entity.type == "entity-ghost")
  local tags = is_ghost and entity.tags
  local wires = entity_wires(entity)
  local same_kind = same_pump_kind(is_ghost and entity.ghost_name or entity.name, newname)
  local behavior = same_kind and entity.get_control_behavior()
  local settings = {}
  if behavior then
    for _, key in ipairs(PUMP_SETTINGS) do settings[key] = behavior[key] end
  end
  local filter = same_kind and not is_ghost and entity.get_fluid_filter(1)
  if not is_ghost then update_build_statistics(entity, force, true) end
  destroy_if_valid(entity, true)
  local replacement
  if is_ghost then
    replacement = surface.create_entity{
      name = "entity-ghost", inner_name = newname,
      position = position, force = force, direction = direction,
      raise_built = true, create_build_effect_smoke = false,
    }
  else
    replacement = surface.create_entity{
      name = newname, position = position,
      force = force, direction = direction, raise_built = true,
    }
  end
  if not (replacement and replacement.valid) then return replacement end
  if is_ghost then replacement.tags = tags else update_build_statistics(replacement, force, false) end
  restore_wires(replacement, wires)
  if behavior then
    local control = replacement.get_or_create_control_behavior()
    for key, value in pairs(settings) do control[key] = value end
  end
  if filter then
    assert(replacement.set_fluid_filter(1, filter.name), "Cannot restore the filter of " .. newname)
  end
  return replacement
end

-- Gate for valve transitions: returns true when valve is done cycling modes.
-- If not done, cycles mode as side-effect and blocks the transition.
function valve_gate(entity)
  if not storage.nullius_valves then
    storage.nullius_valves = {}
  end
  if storage.nullius_valves[entity.unit_number] then
    storage.nullius_valves[entity.unit_number] = nil
    return true
  end
  local control_behavior = entity.get_or_create_control_behavior()
  conf_valve_check_one_way(control_behavior.circuit_condition, entity.unit_number)
  return false
end

-- Planet-specific transitions are registered after this script is loaded.

local function prioritize(target, force)
  local name = valid_entity_name(target, true)
  if (name == nil) then return end
  if (string.sub(name, 9, 16) == "turbine-") then
    toggle_turbine(target, name, force)
  elseif transitions.has(name) and transitions.execute(target, name, force) then
    -- Planet-specific state cycles take precedence over their ordinary
    -- two-state toggle when their surface/technology condition applies.
  elseif (is_surge_entity(name)) then
    toggle_surge(target, name, force)
  elseif (is_hangar_entity(name)) then
    toggle_hangar(target, name, force)
  elseif transitions.execute(target, name, force) then
    -- Handled by transition table (pneumatic toggles, Vulcanus pump cycle).
  -- elseif (is_pump_entity(name)) then
  --   toggle_pump(target, name, force)
  -- elseif (is_conf_valve_entity(name)) then
  --   toggle_conf_valve(target, name, force)
  end
end

script.on_event("nullius-prioritize", function(event)
  local player = game.players[event.player_index]
  if ((player == nil) or (not player.valid)) then return end
  local target = player.selected
  prioritize(target, target and target.force or player.force)
end)

if script.active_mods["factorio-test-support"] then
  remote.add_interface("nullius-test-prioritize", {
    execute = function(entity) prioritize(entity, entity.force) end,
  })
end


script.on_event("configurable-valves-switch", function(event)
  local player = game.players[event.player_index]
  if ((player == nil) or (not player.valid)) then return end
  local target = player.selected
  local name = valid_entity_name(target, true)
  if (name == nil) then return end

  local force = (target.force or player.force)
  if (is_pump_entity(name)) then
    toggle_pump(target, name, force)
  elseif (is_conf_valve_entity(name)) then
    toggle_conf_valve(target, name, force)
  end
end)

local function handle_togglable_pump_paste(target, tname, sname, source, force)
  local t_is_pump = is_pump_entity(tname)
  local s_is_pump = is_pump_entity(sname)

  if storage.nullius_valves == nil then
    storage.nullius_valves = { }
  end
  storage.nullius_valves[target.unit_number] = nil
  if t_is_pump and not s_is_pump then
    toggle_pump(target, tname, force, source.get_or_create_control_behavior().circuit_condition)
  elseif not t_is_pump and s_is_pump then
    toggle_conf_valve(target, tname, force, true)
  elseif not t_is_pump and not s_is_pump then
    local control_behavior = target.get_or_create_control_behavior()
    control_behavior.circuit_condition = table.deepcopy(source.get_or_create_control_behavior().circuit_condition)
    conf_valve_check_one_way(control_behavior.circuit_condition, target.unit_number)
  end
end

function entity_paste_event(event)
  grid_meter.pasted(event)
  local player = game.players[event.player_index]
  if ((player == nil) or (not player.valid)) then return end
  local source = event.source
  local sname = valid_entity_name(source, true)
  if (sname == nil) then return end
  local target = event.destination
  local tname = valid_entity_name(target, true)
  if (tname == nil) then return end
  local force = (target.force or player.force)

  if (string.sub(tname, 9, 16) == "turbine-") then
    if (string.sub(sname, 9, 16) ~= "turbine-") then return end
	  local ttyp = turbine_type(tname)
    local tpri = turbine_priority(tname)
    if ((ttyp == nil) or (tpri == nil)) then return end
	  local spri = turbine_priority(sname)
    if ((spri == nil) or (spri == tpri)) then return end

    local newname = "nullius-turbine-" .. ttyp .. "-" ..
      spri .. string.sub(tname, -2, -1)
    if (target.type == "entity-ghost") then
      replace_fluid_entity(target, newname, force, nil)
    else
      replace_turbine(target, force, newname)
    end
  elseif (is_surge_entity(tname) and is_surge_entity(sname)) then
    local tsurge = scan_surge_priority(tname)
	  local ssurge = scan_surge_priority(sname)
    if ((tsurge == nil) or (ssurge == nil)) then return end
	  if (tsurge.priority == ssurge.priority) then return end
    toggle_surge(target, tname, force)
  elseif (is_hangar_entity(tname) and is_hangar_entity(sname)) then
    local thang = scan_hangar_name(tname)
	  local shang = scan_hangar_name(sname)
	  if (thang.iscon == shang.iscon) then return end
	  toggle_hangar(target, tname, force)
	elseif (is_togglable_pump_entity(tname) and is_togglable_pump_entity(sname)) then
    handle_togglable_pump_paste(target, tname, sname, source, force)
  end
end

script.on_event(defines.events.on_entity_settings_pasted, entity_paste_event)

function dolly_moved_entity(event)
  if (event == nil) then return end
  local entity = event.moved_entity
  if ((entity == nil) or (not entity.valid)) then return end
  fulgora_collectors.add(entity)
  if (storage.nullius_turbines == nil) then return end
  if (string.sub(entity.name, 1, 16) ~= "nullius-turbine-") then return end
  local entry = storage.nullius_turbines[entity.unit_number]
  if (entry == nil) then return end
  replace_turbine(entity, force, nil)
end


function convert_all_turbines()
  if (storage.nullius_turbines == nil) then
    storage.nullius_turbines = { }
  end
  for _,surface in pairs(game.surfaces) do
    local turbines = surface.find_entities_filtered{name=
	    {"nullius-turbine-open-backup-1", "nullius-turbine-open-backup-2",
         "nullius-turbine-open-backup-3", "nullius-turbine-open-standard-1",
         "nullius-turbine-open-standard-2", "nullius-turbine-open-standard-3",
         "nullius-turbine-open-exhaust-2", "nullius-turbine-open-exhaust-3"}}
	for _,turbine in pairs(turbines) do
	  if (turbine.valid) then
        local dir = turbine.direction
		local pos = turbine.position
		local name = turbine.name
		local force = turbine.force
		local surface = turbine.surface
	    turbine.destroy()

        local newturbine = surface.create_entity{
            name = name, force = force, direction = dir, position = pos,
		    spill = false, create_build_effect_smoke = false}
        if ((newturbine ~= nil) and newturbine.valid) then
          build_turbine(newturbine)
		end
	  end
	end
  end
end
