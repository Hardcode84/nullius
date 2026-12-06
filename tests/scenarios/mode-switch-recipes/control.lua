-- given: Gleba unlocked with Nutrient Technology, which also unlocks the first bioreactor tier;
--   Pneumatic Technology for the thermal mode.
-- place: on Gleba, blueprint ghosts of a bioreactor chemical plant and a nutrient crusher with
--   Gleba-only recipes, of an ordinary crusher with an ordinary recipe, and of an ordinary air
--   filter; a nutrient air filter holding Gleba air and an ordinary air filter holding air. On
--   Nauvis, a nutrient crusher ghost with a Gleba-only recipe built through the build event; an
--   ordinary crusher on Gleba.
-- act: switch each Gleba entity's mode through the Ctrl+R transition hook; cycle the crusher.
-- run: 200 ticks.
-- expect: no switch raises an error; a recipe the new mode cannot run is dropped, a fixed-recipe
--   mode keeps only its fixed recipe, and a compatible recipe is kept; an air filter keeps no
--   fluid of the recipe it left; the Nauvis ghost reverts to the ordinary crusher without the
--   Gleba recipe; the Gleba crusher cycles through its nutrient and thermal modes back to ordinary.
local research = require("__nullius-star__/scripts/research")
local CASE = "mode-switch-recipes"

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

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  place()
  finish(event.tick)
end)
