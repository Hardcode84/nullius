-- given: one rocket stage, ten logistic bots, a storage chest holding iron plates and
--   items one gram heavier than a rocket lifts, a declared external grid, and a platform
--   above Nauvis.
-- place: production silo, hangar, storage chest, and substation on Nauvis.
-- connect: the silo inside the hangar's logistic network; one powered grid.
-- act: the platform hub requests ten plates and one heavy item from Nauvis; the silo
--   requests items for platforms in orbit; once a rocket exists, a script tries to load
--   one heavy item into it directly.
-- run: check every 60 ticks until the plates arrive.
-- expect: the rocket launches the plates; the heavy request never loads, and the direct
--   insert loads nothing.
local CASE = "experiment-heavy-cargo"
local HEAVY = "factorio-test-heavy-cargo"
local REQUEST, STOCK, HEAVY_STOCK = 10, 100, 5
local DEADLINE = 8940

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  assert(ok, message)
end

local function hub_count(name)
  return storage.hub.get_inventory(defines.inventory.hub_main).get_item_count(name)
end

script.on_init(function()
  storage.assertions = 0
  local surface = game.surfaces.nauvis
  surface.request_to_generate_chunks({0, 0}, 2)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do entity.destroy() end
  local tiles = {}
  for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "grass-1", position = {x, y}} end end
  surface.set_tiles(tiles)
  local force = game.forces.player
  force.technologies["nullius-rocket-science-2"].researched = true
  check(prototypes.item[HEAVY].weight > prototypes.utility_constants.default_rocket_lift_weight, "heavy item outweighs the lift")

  local platform = assert(force.create_space_platform{
    name = CASE, planet = "nauvis", starter_pack = "space-platform-starter-pack"})
  storage.hub = assert(platform.apply_starter_pack(true))
  local section = storage.hub.get_logistic_sections().add_section()
  section.set_slot(1, {value = {type = "item", name = "iron-plate", quality = "normal"},
    min = REQUEST, max = REQUEST, minimum_delivery_count = REQUEST, import_from = "nauvis"})
  section.set_slot(2, {value = {type = "item", name = HEAVY, quality = "normal"},
    min = 1, max = 1, minimum_delivery_count = 1, import_from = "nauvis"})

  local grid = assert(surface.create_entity{name = "factorio-test-planner-grid", position = {12, 10}, force = force})
  grid.power_production = 1e9
  grid.electric_buffer_size = 1e9
  assert(surface.create_entity{name = "substation", position = {7, 5}, force = force})
  storage.silo = assert(surface.create_entity{name = "nullius-silo", position = {0, 0}, force = force})
  storage.hangar = assert(surface.create_entity{name = "nullius-hangar-2", position = {8, 0}, force = force})
  storage.chest = assert(surface.create_entity{name = "nullius-large-storage-chest-1", position = {11, 0}, force = force})
  check(storage.hangar.insert{name = "nullius-logistic-bot-1", count = 10} == 10, "bots in hangar")
  check(storage.chest.insert{name = "iron-plate", count = STOCK} == STOCK, "plate stock")
  check(storage.chest.insert{name = HEAVY, count = HEAVY_STOCK} == HEAVY_STOCK, "heavy stock")
  storage.silo.use_transitional_requests = true
  check(storage.silo.insert{name = "nullius-rocket-stage", count = 1} == 1, "rocket stage")
end)

script.on_nth_tick(60, function()
  if game.tick == 0 then return end
  local rocket = storage.silo.get_inventory(defines.inventory.rocket_silo_rocket)
  if rocket and storage.direct_insert == nil then
    storage.direct_insert = rocket.insert{name = HEAVY, count = 1}
    check(storage.direct_insert == 0, "script loaded " .. storage.direct_insert .. " heavy items")
  end
  if hub_count("iron-plate") >= REQUEST then
    check(hub_count("iron-plate") == REQUEST, "hub received " .. hub_count("iron-plate") .. " plates")
    check(hub_count(HEAVY) == 0, "hub received a heavy item")
    check(storage.chest.get_item_count(HEAVY) == HEAVY_STOCK, "heavy items left the network")
    check(storage.direct_insert == 0, "no rocket existed before the launch")
    helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
      schema = 1, case = CASE, status = "pass", assertions = storage.assertions, failure_count = 0,
      tick = game.tick, factorio_version = script.active_mods.base}, false)
    script.on_nth_tick(60, nil)
  elseif game.tick >= DEADLINE then
    error(helpers.table_to_json{silo_status = storage.silo.rocket_silo_status, rockets = storage.silo.products_finished,
      rocket_cargo = rocket and rocket.get_contents() or "no rocket inventory",
      chest_plates = storage.chest.get_item_count("iron-plate"), hub_plates = hub_count("iron-plate")})
  end
end)
