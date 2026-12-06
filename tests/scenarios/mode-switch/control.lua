-- given: Gleba unlocked with Nutrient Technology, which also unlocks the first bioreactor tier;
--   Pneumatic Technology for the thermal mode; Supercapacitors and the Grid Battery 3 recipe.
-- place: on Gleba, blueprint ghosts of a bioreactor chemical plant and a nutrient crusher with
--   Gleba-only recipes, of an ordinary crusher with an ordinary recipe, and of an ordinary air
--   filter; a nutrient air filter holding Gleba air and an ordinary air filter holding air. On
--   Nauvis, a nutrient crusher ghost with a Gleba-only recipe built through the build event; an
--   ordinary crusher on Gleba. On Gleba, a pump with a water filter and circuit settings, a pump
--   ghost and an inserter ghost with tags, and an inserter, each wired to a constant combinator.
--   On Nauvis, Grid Battery 3 counted as built.
-- act: switch each entity's mode through the Ctrl+R transition hook; cycle the crusher.
-- run: 200 ticks.
-- expect: no switch raises an error; a recipe the new mode cannot run is dropped, a fixed-recipe
--   mode keeps only its fixed recipe, and a compatible recipe is kept; an air filter keeps no
--   fluid of the recipe it left; the Nauvis ghost reverts to the ordinary crusher without the
--   Gleba recipe; the Gleba crusher cycles through its nutrient and thermal modes back to ordinary.
--   Every switched entity keeps its wires and ghost tags, the pump keeps its filter and circuit
--   settings, the pump's build count moves to its nutrient mode, and the grid battery checkpoint
--   counts the battery in supercapacitor mode.
local research = require("__nullius-star__/scripts/research")
local CASE = "mode-switch"

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

local function finish(tick)
  local failed = #storage.failures > 0
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = failed and "fail" or "pass", failure_count = #storage.failures,
    failures = storage.failures, assertions = storage.assertions, tick = tick,
    factorio_version = script.active_mods.base}, false)
  script.on_nth_tick(1, nil)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

local function clear(surface, center, tile)
  surface.request_to_generate_chunks(center, 2)
  surface.force_generate_chunk_requests()
  local area = {{center[1] - 20, center[2] - 20}, {center[1] + 20, center[2] + 20}}
  for _, e in pairs(surface.find_entities_filtered{area = area}) do e.destroy() end
  local tiles = {}
  for x = center[1] - 20, center[1] + 20 do
    for y = center[2] - 20, center[2] + 20 do tiles[#tiles + 1] = {name = tile, position = {x, y}} end
  end
  surface.set_tiles(tiles)
end

local function runs(entity_name, recipe)
  local categories = prototypes.entity[entity_name].crafting_categories
  for _, category in pairs(recipe.categories) do
    if categories[category] then return true end
  end
  return false
end

-- The first recipe, by name, that one entity runs and another does not.
local function recipe_for(accepting, rejecting)
  local names = {}
  for name, recipe in pairs(prototypes.recipe) do
    if runs(accepting, recipe) and not (rejecting and runs(rejecting, recipe)) then names[#names + 1] = name end
  end
  table.sort(names)
  return assert(names[1], "no recipe for " .. accepting .. " without " .. tostring(rejecting))
end

local function ghost(surface, name, position, recipe)
  local entity = assert(surface.create_entity{name = "entity-ghost", inner_name = name, position = position,
    force = "player", recipe = recipe})
  check(not recipe or (entity.get_recipe() and entity.get_recipe().name == recipe), name .. " ghost lost " .. tostring(recipe))
  return entity
end

-- Switches the entity at a position through the Ctrl+R hook and returns the result there.
local function switch(entity, expected)
  local surface, position = entity.surface, entity.position
  local ok, result = pcall(remote.call, "nullius-test-transitions", "execute", entity)
  check(ok and result, "switching " .. expected .. " failed: " .. tostring(result))
  local found = surface.find_entities_filtered{position = position, limit = 1}[1]
  local name = found and (found.type == "entity-ghost" and found.ghost_name or found.name)
  check(name == expected, "switch made " .. tostring(name) .. ", expected " .. expected)
  return found
end

local function combinator(surface, position)
  return assert(surface.create_entity{name = "constant-combinator", position = position, force = "player"})
end

local function wire(entity, source)
  local red = defines.wire_connector_id.circuit_red
  assert(source.get_wire_connector(red, true).connect_to(entity.get_wire_connector(red, true)))
end

local function wired(entity, source)
  local connector = entity and entity.valid and entity.get_wire_connector(defines.wire_connector_id.circuit_red, false)
  for _, connection in pairs(connector and connector.connections or {}) do
    if connection.target.owner == source then return true end
  end
  return false
end

local function recipe_name(entity)
  local recipe = entity and entity.valid and entity.get_recipe()
  return recipe and recipe.name
end

local function place()
  local force = game.forces.player
  research.complete_with_prerequisites(force.technologies["nullius-nutrient-technology"])
  local gleba = game.planets["nullius-gleba"].create_surface()
  clear(gleba, {0, 0}, "highland-dark-rock")
  local nauvis = game.surfaces.nauvis
  clear(nauvis, {0, 0}, "grass-1")

  local chemosynthesis = recipe_for("nullius-chemical-plant-1-bioreactor", "nullius-chemical-plant-1")
  local gleba_crushing = recipe_for("nullius-crusher-1-nutrient", "nullius-crusher-1")
  local crushing = recipe_for("nullius-crusher-1")

  local plant = switch(ghost(gleba, "nullius-chemical-plant-1-bioreactor", {-12, -12}, chemosynthesis),
    "nullius-chemical-plant-1")
  check(recipe_name(plant) == nil, "ordinary chemical plant ghost kept " .. tostring(recipe_name(plant)))

  local crusher = switch(ghost(gleba, "nullius-crusher-1-nutrient", {-6, -12}, gleba_crushing), "nullius-crusher-1")
  check(recipe_name(crusher) == nil, "ordinary crusher ghost kept " .. tostring(recipe_name(crusher)))

  local kept = switch(ghost(gleba, "nullius-crusher-1", {0, -12}, crushing), "nullius-crusher-1-nutrient")
  check(recipe_name(kept) == crushing, "nutrient crusher ghost lost " .. crushing)

  local filter_ghost = switch(ghost(gleba, "nullius-air-filter-1", {6, -12}), "nullius-air-filter-1-nutrient")
  local ghost_recipe = recipe_name(filter_ghost)
  check(ghost_recipe == nil or ghost_recipe == "nullius-gleba-air", "nutrient filter ghost runs " .. tostring(ghost_recipe))

  local nutrient_filter = assert(gleba.create_entity{name = "nullius-air-filter-1-nutrient", position = {-12, 0},
    force = force})
  check(nutrient_filter.insert_fluid{name = "nullius-gleba-air", amount = 50} > 0, "nutrient filter refused Gleba air")
  local ordinary_filter = switch(nutrient_filter, "nullius-air-filter-1")
  check(ordinary_filter and ordinary_filter.get_fluid_count("nullius-gleba-air") == 0,
    "ordinary filter kept Gleba air")
  check(recipe_name(ordinary_filter) == "nullius-air", "ordinary filter runs " .. tostring(recipe_name(ordinary_filter)))

  local air_filter = assert(gleba.create_entity{name = "nullius-air-filter-1", position = {0, 0}, force = force})
  check(air_filter.insert_fluid{name = "nullius-air", amount = 50} > 0, "ordinary filter refused air")
  local gleba_filter = switch(air_filter, "nullius-air-filter-1-nutrient")
  check(gleba_filter and gleba_filter.get_fluid_count("nullius-air") == 0, "nutrient filter kept air")
  check(recipe_name(gleba_filter) == "nullius-gleba-air", "nutrient filter runs " .. tostring(recipe_name(gleba_filter)))

  -- Solar collectors heat thermal machines on Gleba, so Ctrl+R reaches the thermal mode
  -- once it is unlocked.
  for _, name in ipairs({"nullius-solar-collector-1", "nullius-crusher-1-thermal"}) do
    check(gleba.can_place_entity{name = name, position = {12, 12}, force = force}, name .. " not placeable on Gleba")
  end
  research.complete_with_prerequisites(force.technologies["nullius-pneumatic-technology"])
  local cycle = assert(gleba.create_entity{name = "nullius-crusher-1", position = {12, 0}, force = force})
  for _, expected in ipairs({"nullius-crusher-1-nutrient", "nullius-crusher-1-thermal", "nullius-crusher-1"}) do
    cycle = switch(cycle, expected)
  end

  -- A switched entity keeps its wires and ghost tags; a pump also keeps its settings.
  local stats = force.get_entity_build_count_statistics(gleba)
  local removed, added = stats.get_output_count("nullius-pump-1"), stats.get_input_count("nullius-pump-1-nutrient")
  local pump = assert(gleba.create_entity{name = "nullius-pump-1", position = {-12, 8}, force = force})
  local pump_source = combinator(gleba, {-14, 8})
  wire(pump, pump_source)
  local behavior = pump.get_or_create_control_behavior()
  behavior.circuit_enable_disable = true
  behavior.circuit_condition = {first_signal = {type = "virtual", name = "signal-A"}, comparator = ">", constant = 3}
  assert(pump.set_fluid_filter(1, "nullius-water"))
  pump = switch(pump, "nullius-pump-1-nutrient")
  check(wired(pump, pump_source), "nutrient pump lost its wire")
  local control = pump.get_control_behavior()
  local condition = control and control.circuit_condition
  check(control and control.circuit_enable_disable and condition.first_signal.name == "signal-A"
    and condition.comparator == ">" and condition.constant == 3, "nutrient pump lost its circuit settings")
  local filter = pump.get_fluid_filter(1)
  check(filter and filter.name == "nullius-water", "nutrient pump lost its filter")
  storage.pump_counts = {removed = removed, added = added}

  for index, name in ipairs({"nullius-pump-1", "inserter"}) do
    local planned = ghost(gleba, name, {-6 + 6 * index, 8})
    local source = combinator(gleba, {-8 + 6 * index, 8})
    wire(planned, source)
    planned.tags = {plan = name}
    planned = switch(planned, name .. "-nutrient")
    check(wired(planned, source), name .. " ghost lost its wire")
    check(planned.tags and planned.tags.plan == name, name .. " ghost lost its tags")
  end
  local inserter = assert(gleba.create_entity{name = "inserter", position = {12, 14}, force = force})
  local inserter_source = combinator(gleba, {10, 14})
  wire(inserter, inserter_source)
  check(wired(switch(inserter, "inserter-nutrient"), inserter_source), "nutrient inserter lost its wire")

  -- A battery in supercapacitor mode still counts as built.
  research.complete_with_prerequisites(force.technologies["nullius-supercapacitors"])
  force.recipes["nullius-grid-battery-3"].enabled = true
  local battery = assert(nauvis.create_entity{name = "nullius-grid-battery-3", position = {10, 10}, force = force})
  remote.call("nullius-test-checkpoints", "adjust_build_statistics", battery, false)
  switch(battery, "nullius-grid-battery-3-supercapacitor")

  -- Off Gleba a nutrient blueprint builds the ordinary machine.
  local ok, built = pcall(nauvis.create_entity, {name = "entity-ghost", inner_name = "nullius-crusher-1-nutrient",
    position = {0, 0}, force = force, recipe = gleba_crushing, raise_built = true})
  check(ok, "building a nutrient ghost on Nauvis failed: " .. tostring(built))
  local reverted = nauvis.find_entities_filtered{position = {0, 0}, type = "entity-ghost", limit = 1}[1]
  check(reverted and reverted.ghost_name == "nullius-crusher-1", "Nauvis nutrient ghost became " ..
    tostring(reverted and reverted.ghost_name))
  check(recipe_name(reverted) == nil, "reverted Nauvis ghost kept " .. tostring(recipe_name(reverted)))
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

-- Flow statistics apply at the end of the tick, so build counts are read on the next one.
local function check_counts()
  local stats = game.forces.player.get_entity_build_count_statistics(game.planets["nullius-gleba"].surface)
  local counts = storage.pump_counts
  check(stats.get_output_count("nullius-pump-1") == counts.removed + 1 and
    stats.get_input_count("nullius-pump-1-nutrient") == counts.added + 1, "pump switch did not move its build count")
  local progress = remote.call("nullius-test-checkpoints", "progress", "player", "grid-battery")
  check(math.abs(progress - 1 / 500) < 1e-9, "grid battery checkpoint progress " .. progress .. " in supercapacitor mode")
end

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  if event.tick == 1 then return place() end
  check_counts()
  finish(event.tick)
end)
