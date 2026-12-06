-- Probe reactivation system for Nullius*.
-- When a probe tech is researched, create the planet surface,
-- spawn a dormant android and probe wreckage, then offer body switch.

local probe = {}
local vulcanus_supplies = require("shared.vulcanus-starter")
local fulgora_supplies = require("shared.fulgora-starter")

local function place_wreck(surface, pos, force)
  local position = surface.find_non_colliding_position("nullius-landing-main", pos, 64, 1)
  if not position then error(surface.name .. " probe has no safe landing position") end
  local wreck = surface.create_entity{name = "nullius-landing-main", position = position, force = force}
  if not wreck then error(surface.name .. " probe could not create its wreck") end
  return wreck
end

local gleba_supplies = require("shared.gleba-starter")

local function gleba_landing_site(surface, pos, force)
  local wreck = place_wreck(surface, pos, force)
  for _, stack in ipairs(gleba_supplies) do
    assert(wreck.insert{name = stack[1], count = stack[2]} == stack[2], "Gleba wreck lacks room for " .. stack[1])
  end
end

local function fulgora_landing_site(surface, pos, force)
  local wreck = place_wreck(surface, pos, force)
  local position = wreck.position
  -- Cold landing path. Separate logistics keep the kit within the wreck's slots.
  local supplies = fulgora_supplies
  for index,items in ipairs(supplies) do
    local container = wreck
    if index > 1 then
      -- Check tile centers: create_entity snaps this one-tile chest to that grid.
      local chest_position = surface.find_non_colliding_position(
        "wooden-chest", {position.x+(index==2 and -6 or 6),position.y}, 64, 1, true)
      if not chest_position then error("Fulgora probe has no safe salvage chest position") end
      container = surface.create_entity{name="wooden-chest",position=chest_position,force=force}
      if not container then error("Fulgora probe could not create a salvage chest") end
    end
    for _,stack in ipairs(items) do
      if container.insert{name=stack[1],count=stack[2]} ~= stack[2] then
        error("Fulgora probe could not store all starter "..stack[1])
      end
    end
  end
end

-- Vulcanus probe landing site: spawn broken equipment.
local function vulcanus_landing_site(surface, pos, force)
  -- Clear area around landing position.
  for _, entity in pairs(surface.find_entities_filtered{
      area = {{pos.x - 16, pos.y - 16}, {pos.x + 16, pos.y + 16}},
      force = "neutral", collision_mask = "player"}) do
    if entity.valid then
      entity.destroy()
    end
  end

  -- Spawn probe wreck (container with starting supplies).
  local wreck_pos = surface.find_non_colliding_position(
      "nullius-landing-main", pos, 32, 2)
  if wreck_pos == nil then wreck_pos = pos end

  local wreck = surface.create_entity{
    name = "nullius-landing-main",
    position = wreck_pos,
    force = force,
  }
  if not wreck or not wreck.valid then
    error("Vulcanus probe could not create its supply wreck")
  end
  for _, stack in ipairs(vulcanus_supplies) do
    if wreck.insert{name = stack[1], count = stack[2]} ~= stack[2] then
      error("Vulcanus probe could not store all starter " .. stack[1])
    end
  end
end

local landing_sites = {
  ["nullius-vulcanus"] = vulcanus_landing_site,
  ["nullius-fulgora"] = fulgora_landing_site,
  ["nullius-gleba"] = gleba_landing_site,
}

-- Create a dormant android on the target surface.
local function spawn_android(surface, pos, force)
  local spawn_pos = surface.find_non_colliding_position(
      "character", pos, 32, 1)
  if not spawn_pos then error("Probe android has no safe landing position on " .. surface.name) end

  local android = surface.create_entity{
    name = "character",
    position = spawn_pos,
    force = force,
  }

  -- Equip android with starting armor and equipment (same as Nauvis android).
  if android and android.valid then
    local armor_inv = android.get_inventory(defines.inventory.character_armor)
    if armor_inv then
      armor_inv.insert({name = "nullius-chassis-1", count = 1})
      local body = armor_inv.find_item_stack("nullius-chassis-1")
      if body and body.grid then
        if script.active_mods["Companion_Drones"] then
          body.grid.put({name = "nullius-solar-panel-1"})
          body.grid.put({name = "nullius-battery-1"})
          body.grid.put({name = "nullius-battery-1"})
          body.grid.put({name = "nullius-battery-1"})
        else
          body.grid.put({name = "nullius-charger-1"})
          body.grid.put({name = "nullius-hangar-1"})
          body.grid.put({name = "nullius-solar-panel-1"})
          body.grid.put({name = "nullius-battery-1", position = {2, 4}})
          body.grid.put({name = "nullius-battery-1", position = {3, 4}})
          body.grid.put({name = "nullius-solar-panel-1"})
          body.grid.put({name = "nullius-battery-1"})
          body.grid.put({name = "nullius-battery-1"})
        end
        for _, eq in pairs(body.grid.equipment) do
          if eq.max_energy > eq.energy then
            eq.energy = eq.max_energy
          end
        end
      end
    end
    -- Starting inventory items.
    local main_inv = android.get_inventory(defines.inventory.character_main)
    if main_inv then
      if not script.active_mods["Companion_Drones"] then
        main_inv.insert({name = "nullius-construction-bot-1", count = 6})
      end
    end
  end

  return android
end

-- A merged force keeps each landing. Prefer the player's current body, then an idle body.
function probe.get_landing(force, planet_name, player)
  local planets = (storage.nullius_probe_landings or {})[force.index]
  local records = planets and planets[planet_name or "nullius-vulcanus"]
  if not records then return nil end
  local idle, occupied
  for _, record in ipairs(records) do
    local body = record.android
    if body and body.valid and body.force == force then
      if player and body.player == player then return record end
      if not body.player then idle = idle or record else occupied = occupied or record end
    end
  end
  return idle or occupied or records[1]
end

function probe.attach_player(player)
  local planets = (storage.nullius_probe_landings or {})[player.force.index]
  for _, records in pairs(planets or {}) do
    for _, record in ipairs(records) do
      local body = record.android
      if body and body.valid and body.force == player.force then
        add_body_to_queue(player, body)
        if not body.player then
          body.associated_player = nil
          add_chart_tag(player, body)
        end
      end
    end
  end
end

-- Keep probe names when the source force loses its chart tags.
function probe.release_tags(force)
  local planets = (storage.nullius_probe_landings or {})[force.index]
  local tags = storage.nullius_android_tag
  if not planets or not tags then return end
  for _, records in pairs(planets) do
    for _, record in ipairs(records) do
      local tag = tags[record.unit]
      if tag and tag.valid then
        local name = tag.text
        remove_body_tag(record.unit)
        storage.nullius_android_name = storage.nullius_android_name or {}
        storage.nullius_android_name[record.unit] = name
      end
    end
  end
end

local function append_landings(target, planet, records)
  if target[planet] then
    for _, record in ipairs(records) do table.insert(target[planet], record) end
  else
    target[planet] = records
  end
end

function probe.merge_landings(source_index, destination)
  local landings = storage.nullius_probe_landings
  if not landings then return end
  local target = landings[destination.index] or {}
  for planet, records in pairs(landings[source_index] or {}) do
    append_landings(target, planet, records)
  end
  landings[source_index] = nil
  if next(target) then
    landings[destination.index] = target
    for _, player in pairs(destination.players) do probe.attach_player(player) end
  end
end

local function find_body(unit)
  for _, planets in pairs(storage.nullius_probe_landings or {}) do
    for _, records in pairs(planets) do
      for _, record in ipairs(records) do
        if record.unit == unit then return record end
      end
    end
  end
end

function probe.is_body(unit)
  return find_body(unit) ~= nil
end

function probe.replace_body(oldunit, newchar)
  local record = find_body(oldunit)
  if record then
    record.android = newchar
    record.unit = newchar.unit_number
  end
end

-- Keep prior-release landings, including empty records for a lost probe.
function probe.migrate_landings()
  local landings = storage.nullius_probe_landings or {}
  local transferred = {}
  for index, planets in pairs(landings) do
    if planets.android or planets.unit or next(planets) == nil then
      planets = {["nullius-vulcanus"] = planets}
      landings[index] = planets
    end
    for planet, record in pairs(planets) do
      if not record[1] then
        local body = record.android
        if body and body.valid and body.force.index ~= index then
          -- A prior release kept the deleted force's index after a merge.
          local owner = body.force.index
          transferred[owner] = transferred[owner] or {}
          append_landings(transferred[owner], planet, {record})
          planets[planet] = nil
        else
          planets[planet] = {record}
        end
      end
    end
    if not game.forces[index] or not next(planets) then landings[index] = nil end
  end
  for index, planets in pairs(transferred) do
    local target = landings[index] or {}
    for planet, records in pairs(planets) do append_landings(target, planet, records) end
    landings[index] = target
    -- A single-player load raises no join event, so the owner's players take the bodies now.
    for _, player in pairs(game.forces[index].players) do probe.attach_player(player) end
  end
end

-- Research activation is idempotent, including after loss of the body or wreck.
-- The probe technology's own effect unlocks the planet as a space location.
function probe.on_probe_researched(tech_name, force)
  local planet_name = tech_name:gsub("^nullius%-probe%-", "nullius-")
  local place_landing = landing_sites[planet_name]
  if not place_landing then return end
  if not probe.get_landing(force, planet_name) then
    local planet = game.planets[planet_name]
    if not planet.surface then planet.create_surface() end
    local surface = planet.surface
    local pos = {x = 0, y = 0}
    surface.request_to_generate_chunks(pos, 2)
    surface.force_generate_chunk_requests()
    place_landing(surface, pos, force)
    local android = spawn_android(surface, {x = 5, y = 5}, force)
    if not android or not android.valid then
      error(planet_name .. " probe could not create its android")
    end
    storage.nullius_probe_landings = storage.nullius_probe_landings or {}
    storage.nullius_probe_landings[force.index] = storage.nullius_probe_landings[force.index] or {}
    storage.nullius_probe_landings[force.index][planet_name] = {{android = android, unit = android.unit_number}}
    force.chart(surface, {{-64, -64}, {64, 64}})
    force.print({"nullius-probe.activated", {"space-location-name." .. planet_name}})
  end
  for _, player in pairs(force.players) do probe.attach_player(player) end
end

return probe
