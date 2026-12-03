-- given: Rocket Science 2 and Nutrient Technology with their prerequisites; one declared rocket
--   stage and declared goop; gleba-rocket-silo.args proves the silo, the stage and the rocket
--   close on Gleba without electricity.
-- place: a silo on cleared Gleba ground without electricity, switched to its nutrient mode.
-- act: fuel the silo with goop and load the rocket stage; once the rocket stands, switch modes,
--   launch it, then switch the silo back to its ordinary mode.
-- run: until the launch, polled every 60 ticks, at most 12000 ticks.
-- expect: the nutrient silo burns goop to build and launch the rocket. Switching is blocked
--   while the rocket stands; after the launch the switch keeps the finished rocket count and
--   automatic orbit sending and spills the remaining goop.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-rocket-silo"
local SILO, NUTRIENT_SILO = "nullius-silo", "nullius-silo-nutrient"
local GOOP, GOOP_STOCK = "nullius-nutrient-goop", 20
local POSITION = {15, 15}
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

local function goop_left(silo)
  return silo.get_fuel_inventory().get_item_count(GOOP)
end

local function spilled_goop(surface)
  local count = 0
  for _, item in pairs(surface.find_entities_filtered{name = "item-on-ground", position = POSITION, radius = 10}) do
    if item.stack.name == GOOP then count = count + item.stack.count end
  end
  return count
end

local function place(force)
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  batches.prepare(surface, 30)
  local silo = assert(surface.create_entity{name = SILO, position = POSITION, force = force})
  check(remote.call("nullius-test-transitions", "execute", silo), "no Gleba mode for " .. SILO)
  silo = surface.find_entity(NUTRIENT_SILO, POSITION)
  check(silo ~= nil, "missing " .. NUTRIENT_SILO)
  check(silo.prototype.electric_energy_source_prototype == nil, NUTRIENT_SILO .. " uses electricity")
  check(silo.get_fuel_inventory().insert{name = GOOP, count = GOOP_STOCK} == GOOP_STOCK, NUTRIENT_SILO .. " refused goop")
  check(silo.insert{name = "nullius-rocket-stage", count = 1} == 1, NUTRIENT_SILO .. " refused the rocket stage")
  silo.send_to_orbit_automatically = true
  storage.surface, storage.silo = surface, silo
end

-- The rocket stands: the mode switch is blocked and the launch burns goop.
local function launch()
  local silo = storage.silo
  check(silo.products_finished == 1, NUTRIENT_SILO .. " finished " .. silo.products_finished .. " rockets")
  check(remote.call("nullius-test-transitions", "execute", silo), "no transition from " .. NUTRIENT_SILO)
  check(silo.valid and silo.name == NUTRIENT_SILO, "mode switch replaced a silo with a standing rocket")
  check(goop_left(silo) < GOOP_STOCK, NUTRIENT_SILO .. " built the rocket without burning goop")
  check(silo.launch_rocket(), NUTRIENT_SILO .. " refused to launch")
end

-- After the launch the switch keeps the silo state and releases the goop.
local function switch_back()
  local silo = storage.silo
  local left = goop_left(silo)
  check(remote.call("nullius-test-transitions", "execute", silo), "no transition from " .. NUTRIENT_SILO)
  local ordinary = storage.surface.find_entity(SILO, POSITION)
  check(ordinary ~= nil, NUTRIENT_SILO .. " did not switch back after the launch")
  if not ordinary then return end
  check(ordinary.products_finished == 1, SILO .. " kept " .. ordinary.products_finished .. " finished rockets")
  check(ordinary.send_to_orbit_automatically, SILO .. " lost automatic orbit sending")
  check(spilled_goop(storage.surface) == left, "spilled " .. spilled_goop(storage.surface) .. " of " .. left .. " goop")
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_rocket_launched, function(event)
  if event.rocket_silo == storage.silo then storage.launched = true end
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local force = game.forces.player
  research.complete_with_prerequisites(force.technologies["nullius-rocket-science-2"])
  research.complete_with_prerequisites(force.technologies["nullius-nutrient-technology"])
  place(force)
end)

script.on_nth_tick(60, function(event)
  if event.tick == 0 then return end
  local silo = storage.silo
  if not storage.launch_tick and silo.rocket_silo_status == defines.rocket_silo_status.rocket_ready then
    storage.launch_tick = event.tick
    launch()
  elseif storage.launched and silo.rocket_silo_status == defines.rocket_silo_status.building_rocket
      and silo.rocket == nil then
    switch_back()
    finish(event.tick)
  elseif event.tick >= DEADLINE then
    check(false, "deadline: status " .. silo.rocket_silo_status .. ", launched " .. tostring(storage.launched)
      .. ", goop " .. goop_left(silo) .. ", rockets " .. silo.products_finished)
    finish(event.tick)
  end
end)
