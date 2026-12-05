-- given: Tailings Bioleaching locked, then researched with its prerequisites; declared sludge,
--   gravel, mineral dust, water, goop and imported wild culture.
-- place: three tier 1 flotation cells on Nauvis, switched to bioreactor mode.
-- act: run one craft each of sludge, gravel and mineral dust bioleaching.
-- run: until the crafts finish.
-- expect: the research unlocks the recipes, they run off Gleba, and each craft returns its
--   ores, dust, hydroxide, sand and wastewater from its tailings, goop and culture.
local research = require("__nullius-star__/scripts/research")
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local CASE = "tailings-bioleaching"
local GOOP = "nullius-nutrient-goop"
local RECIPES = {"nullius-sludge-bioleaching", "nullius-gravel-bioleaching", "nullius-mineral-dust-bioleaching"}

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

-- Loads one craft of every ingredient: items into the machine, fluids into their boxes.
local function load(reactor, recipe)
  for _, ingredient in pairs(recipe.ingredients) do
    if ingredient.type == "fluid" then
      local filled = false
      for index = 1, fluid_api.count(reactor) do
        local filter = fluid_api.filter(reactor, index)
        if filter and filter.name == ingredient.name then
          fluid_api.set(reactor, index, {name = ingredient.name, amount = ingredient.amount})
          filled = true
        end
      end
      check(filled, recipe.name .. " bioreactor has no box for " .. ingredient.name)
    else
      check(reactor.insert{name = ingredient.name, count = ingredient.amount} == ingredient.amount,
        recipe.name .. " bioreactor refused " .. ingredient.name)
    end
  end
end

-- Counts a product in the output inventory or the output fluid boxes.
local function made(reactor, product)
  if product.type == "fluid" then return reactor.get_fluid_count(product.name) end
  return reactor.get_output_inventory().get_item_count(product.name)
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    for _, name in ipairs(RECIPES) do
      check(not force.recipes[name].enabled, name .. " enabled before Tailings Bioleaching")
    end
    research.complete_with_prerequisites(force.technologies["nullius-tailings-bioleaching"])
    for _, name in ipairs(RECIPES) do
      check(force.recipes[name].enabled, name .. " locked after Tailings Bioleaching")
    end
    local surface = game.surfaces.nauvis
    surface.request_to_generate_chunks({0, 0}, 2)
    surface.force_generate_chunk_requests()
    for _, e in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do
      if e.type ~= "character" then e.destroy() end
    end
    local tiles = {}
    for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "landfill", position = {x, y}} end end
    surface.set_tiles(tiles)
    storage.reactors = {}
    for index, name in ipairs(RECIPES) do
      local position = {10 * index - 20, 0}
      local cell = assert(surface.create_entity{name = "nullius-flotation-cell-1", position = position, force = force})
      check(remote.call("nullius-test-transitions", "execute", cell), "no bioreactor mode on Nauvis")
      local reactor = assert(surface.find_entity("nullius-flotation-cell-1-bioreactor", position), "bioreactor missing")
      reactor.set_recipe(name)
      check(reactor.get_recipe() and reactor.get_recipe().name == name, "bioreactor refused " .. name)
      reactor.get_fuel_inventory().insert{name = GOOP, count = 5}
      load(reactor, prototypes.recipe[name])
      storage.reactors[name] = reactor
    end
    return
  end
  local pending = false
  for _, reactor in pairs(storage.reactors) do pending = pending or reactor.products_finished < 1 end
  if pending and event.tick < 2300 then return end
  for name, reactor in pairs(storage.reactors) do
    check(reactor.products_finished == 1, name .. " finished " .. reactor.products_finished .. " crafts")
    for _, product in pairs(prototypes.recipe[name].products) do
      check(math.abs(made(reactor, product) - product.amount) < 1e-6,
        name .. " made " .. made(reactor, product) .. " " .. product.name .. ", expected " .. product.amount)
    end
  end
  finish(event.tick)
end)
