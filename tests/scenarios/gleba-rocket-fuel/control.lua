-- given: Rocket Science 1 and Composites 2 with their prerequisites; five declared rocket fuel;
--   gleba-rocket-science.args proves the cars and the fuel close on Gleba without electricity.
-- place: five Car 1s with drivers on cleared Gleba ground.
-- act: fuel each car with one rocket fuel and drive it until the fuel starts burning; after the
--   checkpoint completes, research Rocket Science 2.
-- run: 2600 ticks of checkpoint polling.
-- expect: Gleba statistics count five rocket fuel consumed; the rocket fuel checkpoint counts
--   them and polling completes it, which leaves Rocket Science 2 researchable.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-rocket-fuel"
local CAR, FUEL = "nullius-car-1", "rocket-fuel"
local CHECKPOINT = "nullius-checkpoint-rocket-fuel"
local ROCKET_SCIENCE_2 = "nullius-rocket-science-2"
local CARS = 5
local UNLOCKS = {"rocket-fuel", "nullius-boxed-rocket-fuel", "nullius-carbon-composite", "nullius-boxed-carbon-composite"}
-- Polling visits one available checkpoint every 13 ticks.
local POLL_TICKS = 13 * 200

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

local function progress(force)
  return remote.call("nullius-test-checkpoints", "progress", force.name, "rocket-fuel")
end

-- Each car pulls its rocket fuel into the burner once it accelerates.
local function drive_cars(surface)
  storage.cars = {}
  for index = 1, CARS do
    local car = assert(surface.create_entity{name = CAR, position = {10 * index, 15}, force = "player"})
    local driver = assert(surface.create_entity{name = "character", position = {10 * index + 3, 15}, force = "player"})
    car.set_driver(driver)
    check(car.get_fuel_inventory().insert{name = FUEL, count = 1} == 1, CAR .. " refused " .. FUEL)
    car.riding_state = {acceleration = defines.riding.acceleration.accelerating,
      direction = defines.riding.direction.straight}
    storage.cars[index] = car
  end
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    research.complete_with_prerequisites(force.technologies["nullius-rocket-science-1"])
    research.complete_with_prerequisites(force.technologies["nullius-composites-2"])
    for _, name in ipairs(UNLOCKS) do check(force.recipes[name].enabled, name .. " closed") end
    check(not force.technologies[CHECKPOINT].researched, CHECKPOINT .. " completed before any fuel burned")
    local planet = game.planets["nullius-gleba"]
    storage.surface = planet.surface or planet.create_surface()
    batches.prepare(storage.surface, 60)
    check(progress(force) == 0, "rocket fuel checkpoint progress " .. progress(force) .. " before the cars")
    drive_cars(storage.surface)
  elseif event.tick == 2 then
    for index, car in ipairs(storage.cars) do
      local burning = car.burner.currently_burning
      check(burning and burning.name.name == FUEL, CAR .. " " .. index .. " is not burning " .. FUEL)
      check(car.get_fuel_inventory().is_empty(), CAR .. " " .. index .. " kept its fuel")
      car.riding_state = {acceleration = defines.riding.acceleration.braking,
        direction = defines.riding.direction.straight}
    end
  -- Statistics flows appear on the tick after they are recorded.
  elseif event.tick == 3 then
    local consumed = force.get_item_production_statistics(storage.surface).get_output_count(FUEL)
    check(consumed == CARS, "Gleba counted " .. consumed .. " " .. FUEL .. " consumed")
    check(math.abs(progress(force) - 1) < 1e-9, "rocket fuel checkpoint progress " .. progress(force))
  elseif event.tick == POLL_TICKS then
    check(force.technologies[CHECKPOINT].researched, "polling did not complete " .. CHECKPOINT)
    for name, prerequisite in pairs(force.technologies[ROCKET_SCIENCE_2].prerequisites) do
      check(prerequisite.researched, ROCKET_SCIENCE_2 .. " still needs " .. name)
    end
    check(force.add_research(ROCKET_SCIENCE_2), ROCKET_SCIENCE_2 .. " cannot be researched")
    finish(event.tick)
  end
end)
