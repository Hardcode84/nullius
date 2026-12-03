-- given: Bulk Alkali Processing with its prerequisites; declared boxed soda ash, graphite and
--   refractory bricks; vulcanus-boxed-carbothermic-sodium.args proves the batch needs no other
--   research or electricity.
-- place: a high-temperature radiator on cleared Vulcanus ground, with a heat interface at
--   500 degrees on its heat connection for the whole batch.
-- act: one boxed carbothermic sodium batch.
-- run: 12200 ticks.
-- expect: the batch makes four boxes of sodium and 900 carbon monoxide.
local research = require("__nullius-star__/scripts/research")
local inventory_api = require("__nullius-star__/scenarios/inventory-api")
local CASE = "vulcanus-boxed-carbothermic-sodium"
local RADIATOR = "nullius-vulcanus-radiator-2"
local RECIPE = "nullius-boxed-carbothermic-sodium"
local INPUTS = {["nullius-box-soda-ash"] = 6, ["nullius-box-graphite"] = 12, ["nullius-box-refractory-brick"] = 1}
-- One 200-second batch at crafting speed 1.
local CHECK_TICK = 12200
local OUTWARD = {
  [defines.direction.north] = {0, -1}, [defines.direction.east] = {1, 0},
  [defines.direction.south] = {0, 1}, [defines.direction.west] = {-1, 0},
}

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

local function prepare()
  local planet = game.planets["nullius-vulcanus"]
  local surface = planet.surface or planet.create_surface()
  surface.request_to_generate_chunks({0, 0}, 1)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{-10, -10}, {10, 10}}}) do e.destroy() end
  local tiles = {}
  for x = -10, 10 do
    for y = -10, 10 do tiles[#tiles + 1] = {name = "volcanic-soil-dark", position = {x, y}} end
  end
  surface.set_tiles(tiles)
  return surface
end

-- Places the radiator and keeps its heat connection at 500 degrees.
local function place(surface)
  local radiator = assert(surface.create_entity{name = RADIATOR, position = {0, 0}, force = "player"})
  local connection = radiator.prototype.heat_energy_source_prototype.connections[1]
  local outward = OUTWARD[connection.direction]
  local target = {radiator.position.x + connection.position[1] + outward[1],
    radiator.position.y + connection.position[2] + outward[2]}
  local interface = assert(surface.create_entity{name = "heat-interface", position = target, force = "player"})
  interface.set_heat_setting{temperature = 500, mode = "at-least"}
  check(radiator.set_recipe(RECIPE) ~= nil and radiator.get_recipe().name == RECIPE, RADIATOR .. " refused " .. RECIPE)
  local input = radiator.get_inventory(inventory_api.crafting_input)
  for name, count in pairs(INPUTS) do check(input.insert{name = name, count = count} == count, RADIATOR .. " refused " .. name) end
  return radiator
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  if event.tick == 1 then
    research.complete_with_prerequisites(game.forces.player.technologies["nullius-bulk-alkali-processing"])
    check(game.forces.player.recipes[RECIPE].enabled, RECIPE .. " closed after Bulk Alkali Processing")
    storage.radiator = place(prepare())
  elseif event.tick == CHECK_TICK then
    local radiator = storage.radiator
    check(radiator.products_finished == 1, RECIPE .. " finished " .. radiator.products_finished .. " batches")
    local boxes = radiator.get_output_inventory().get_item_count("nullius-box-sodium")
    check(boxes == 4, RECIPE .. " made " .. boxes .. " boxes of sodium")
    local monoxide = radiator.get_fluid_count("nullius-carbon-monoxide")
    check(math.abs(monoxide - 900) < 1e-6, RECIPE .. " made " .. monoxide .. " carbon monoxide")
    finish(event.tick)
  end
end)
