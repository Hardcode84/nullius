-- given: Nutrient Technology researched; declared goop, crushed Gleba rock and wild culture.
-- place: three tier 1 chemical plants on Gleba, switched to bioreactor mode; one gets an
--   Efficiency Module 2 and one an Efficiency Module 3 in its module slot.
-- act: all run Gleba chemosynthesis for the same crafts.
-- run: until all finish.
-- expect: the modules stay in their bioreactors, all make the same goop, and each module
--   bioreactor burns a fifth of the plain goop energy: Efficiency Module 2 reaches the
--   engine floor for consumption, and Efficiency Module 3 stops at it.
local research = require("__nullius-star__/scripts/research")
local CASE = "gleba-efficiency-module"
local GOOP, DIGESTATE = "nullius-nutrient-goop", "nullius-digestate"
local MODULES = {"nullius-efficiency-module-2", "nullius-efficiency-module-3"}
local RECIPE = "nullius-gleba-chemosynthesis"
local CRAFTS, FUEL = 3, 5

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

local function bioreactor(surface, position)
  local plant = assert(surface.create_entity{name = "nullius-chemical-plant-1", position = position, force = "player"})
  check(remote.call("nullius-test-transitions", "execute", plant), "no bioreactor mode on Gleba")
  local reactor = surface.find_entity("nullius-chemical-plant-1-bioreactor", position)
  assert(reactor, "bioreactor missing after switching")
  reactor.set_recipe(RECIPE)
  reactor.get_fuel_inventory().insert{name = GOOP, count = FUEL}
  for _, ingredient in pairs(prototypes.recipe[RECIPE].ingredients) do
    local count = ingredient.amount * CRAFTS
    check(reactor.insert{name = ingredient.name, count = count} == count, "bioreactor refused " .. ingredient.name)
  end
  return reactor
end

-- Goop energy released so far: whole goop taken from the slot less what still burns.
local function burned(reactor)
  local taken = FUEL - reactor.get_fuel_inventory().get_item_count(GOOP)
  return prototypes.item[GOOP].fuel_value * taken - reactor.burner.remaining_burning_fuel
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  if event.tick == 1 then
    research.complete_with_prerequisites(game.forces.player.technologies["nullius-nutrient-technology"])
    local planet = game.planets["nullius-gleba"]
    local surface = planet.surface or planet.create_surface()
    surface.request_to_generate_chunks({0, 0}, 2)
    surface.force_generate_chunk_requests()
    for _, e in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do
      if e.type ~= "character" then e.destroy() end
    end
    local tiles = {}
    for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "landfill", position = {x, y}} end end
    surface.set_tiles(tiles)
    storage.plain = bioreactor(surface, {-10, 0})
    storage.modules = {}
    for index, name in ipairs(MODULES) do
      local reactor = bioreactor(surface, {10 * index - 10, 0})
      local slots = reactor.get_module_inventory()
      check(slots ~= nil and #slots == 1, "bioreactor has no single module slot")
      check(slots.insert{name = name, count = 1} == 1, "bioreactor refused " .. name)
      storage.modules[name] = reactor
    end
    return
  end
  local plain = storage.plain
  local pending = plain.products_finished < CRAFTS
  for _, reactor in pairs(storage.modules) do
    pending = pending or reactor.products_finished < CRAFTS
  end
  if pending then
    if event.tick >= 2300 then
      check(false, "crafts unfinished at tick " .. event.tick)
      finish(event.tick)
    end
    return
  end
  local made = plain.get_output_inventory().get_item_count(GOOP)
  local base = burned(plain)
  local expected = plain.prototype.energy_usage * 60 * prototypes.recipe[RECIPE].energy * CRAFTS
  check(made > 0, "plain bioreactor made no goop")
  check(math.abs(base - expected) < expected * 0.02, "plain bioreactor burned " .. base .. " J, expected " .. expected)
  for name, reactor in pairs(storage.modules) do
    check(reactor.get_module_inventory().get_item_count(name) == 1, name .. " left the bioreactor")
    check(reactor.get_output_inventory().get_item_count(GOOP) == made,
      "goop made with " .. name .. ": " .. reactor.get_output_inventory().get_item_count(GOOP) .. " of " .. made)
    local ratio = burned(reactor) / base
    check(math.abs(ratio - 0.2) < 0.01, "bioreactor with " .. name .. " burned " .. ratio .. " of the plain goop energy")
    check(reactor.get_burnt_result_inventory().get_item_count(DIGESTATE)
      <= plain.get_burnt_result_inventory().get_item_count(DIGESTATE), name .. " bioreactor returned more digestate")
  end
  finish(event.tick)
end)
