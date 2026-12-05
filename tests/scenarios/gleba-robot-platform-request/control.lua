-- given: Rocket Science 2, Nutrient Technology and Gleba Robotics with their prerequisites; one
--   rocket stage, declared goop, ten Gleba logistic robots, Gleba rock and five more Gleba
--   logistic robots in storage, and a platform above Gleba.
-- place: a silo switched to its nutrient mode, a Hangar 2 built through the build event and a
--   storage chest on cleared Gleba ground without electricity.
-- connect: the silo inside the Gleba hangar's logistic network.
-- act: the platform hub requests exactly ten Gleba rock and one Gleba logistic robot from
--   Gleba; the silo takes requests for platforms in orbit.
-- run: check every 60 ticks until the deadline.
-- expect: Gleba robots load the silo with the rock, the silo launches without a script launch
--   call, and the hub receives exactly the requested rock. The robot outweighs a rocket's lift:
--   none is loaded, its request stays open and it does not hold back the rock.
local research = require("__nullius-star__/scripts/research")
local CASE = "gleba-robot-platform-request"
local ROCK, ROBOT = "nullius-gleba-rock", "nullius-gleba-logistic-robot"
local REQUEST, STOCK, SPARE_ROBOTS = 10, 100, 5
local SILO_POSITION, HANGAR_POSITION, CHEST_POSITION = {0, 0}, {9, 0}, {12, 0}
local DEADLINE = 12000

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
  script.on_nth_tick(60, nil)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

local function hub_count(name)
  return storage.hub.get_inventory(defines.inventory.hub_main).get_item_count(name)
end

local function place()
  local force = game.forces.player
  for _, name in ipairs({"nullius-rocket-science-2", "nullius-nutrient-technology", "nullius-gleba-robotics"}) do
    research.complete_with_prerequisites(force.technologies[name])
  end
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  surface.request_to_generate_chunks({0, 0}, 2)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do entity.destroy() end
  local tiles = {}
  for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "highland-dark-rock", position = {x, y}} end end
  surface.set_tiles(tiles)

  local platform = assert(force.create_space_platform{
    name = CASE, planet = planet.name, starter_pack = "space-platform-starter-pack"})
  storage.hub = assert(platform.apply_starter_pack(true))
  local section = storage.hub.get_logistic_sections().add_section()
  section.set_slot(1, {value = {type = "item", name = ROCK, quality = "normal"},
    min = REQUEST, max = REQUEST, minimum_delivery_count = REQUEST, import_from = planet.name})
  section.set_slot(2, {value = {type = "item", name = ROBOT, quality = "normal"},
    min = 1, max = 1, import_from = planet.name})

  local silo = assert(surface.create_entity{name = "nullius-silo", position = SILO_POSITION, force = force})
  check(remote.call("nullius-test-transitions", "execute", silo), "no nutrient mode for the silo")
  silo = assert(surface.find_entity("nullius-silo-nutrient", SILO_POSITION), "missing nutrient silo")
  check(silo.prototype.electric_energy_source_prototype == nil, "nutrient silo uses electricity")
  check(silo.get_fuel_inventory().insert{name = "nullius-nutrient-goop", count = 20} == 20, "silo refused goop")
  check(silo.insert{name = "nullius-rocket-stage", count = 1} == 1, "silo refused the rocket stage")
  silo.use_transitional_requests = true
  check(silo.use_transitional_requests, "nutrient silo takes platform requests")
  storage.silo = silo

  surface.create_entity{name = "nullius-hangar-2", position = HANGAR_POSITION, force = force, raise_built = true}
  local hangar = surface.find_entity("nullius-hangar-2-gleba", HANGAR_POSITION)
  check(hangar ~= nil, "hangar did not take its Gleba mode")
  if hangar then check(hangar.insert{name = ROBOT, count = 10} == 10, "robots in hangar") end
  storage.chest = assert(surface.create_entity{
    name = "nullius-large-storage-chest-1", position = CHEST_POSITION, force = force})
  check(storage.chest.insert{name = ROCK, count = STOCK} == STOCK, "rock stock")
  check(storage.chest.insert{name = ROBOT, count = SPARE_ROBOTS} == SPARE_ROBOTS, "spare robot stock")
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(60, function(event)
  if event.tick == 0 then return end
  if not storage.silo then
    place()
    return
  end
  if hub_count(ROCK) >= REQUEST then
    check(hub_count(ROCK) == REQUEST, "hub received " .. hub_count(ROCK) .. " rock")
    check(hub_count(ROBOT) == 0, "hub received " .. hub_count(ROBOT) .. " Gleba robots")
    check(storage.silo.products_finished == 1, "one rocket built")
    check(storage.chest.get_item_count(ROCK) == STOCK - REQUEST, "rock came from the network")
    check(storage.chest.get_item_count(ROBOT) == SPARE_ROBOTS, "a spare robot left storage")
    finish(event.tick)
  elseif event.tick >= DEADLINE then
    local rocket = storage.silo.get_inventory(defines.inventory.rocket_silo_rocket)
    check(false, helpers.table_to_json{
      silo_status = storage.silo.rocket_silo_status, rockets = storage.silo.products_finished,
      rocket_cargo = rocket and rocket.get_contents() or "no rocket inventory",
      chest_rock = storage.chest.get_item_count(ROCK), hub_rock = hub_count(ROCK),
      platform_state = storage.hub.surface.platform.state})
    finish(event.tick)
  end
end)
