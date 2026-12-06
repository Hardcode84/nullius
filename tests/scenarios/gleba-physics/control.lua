-- given: Bulk Alkali Processing, Nutrient Technology and every Physics prerequisite but the Lab 2
--   checkpoint, with their prerequisites; declared soda ash, graphite, refractory bricks, their
--   boxes and goop; the physics pack's machines and boxes; gleba-physics-production.args proves
--   each declared input closes on Gleba without electricity.
-- place: a nutrient medium furnace and a nutrient large furnace on cleared Gleba ground without
--   electricity; ten Lab 2s, each placement recorded as the engine records a player's build, then
--   switched to their nutrient mode; after Physics, a nutrient large assembler.
-- act: one carbothermic sodium batch, loose and boxed; once polling completes the Lab 2
--   checkpoint, research Physics and run one physics machine experiment.
-- run: 2600 ticks of checkpoint polling, then 13600 ticks of the experiment.
-- expect: each batch makes its sodium and carbon monoxide or its boxed physics packs. The mode
--   switch moves each build count to the nutrient Lab 2, and the Lab 2 checkpoint counts the ten
--   labs and completes.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-physics"
local CHECKPOINT = "nullius-checkpoint-lab-2"
local PHYSICS = "nullius-physics"
local LAB, NUTRIENT_LAB = "nullius-lab-2", "nullius-lab-2-nutrient"
local LABS = 10
local MONOXIDE = "nullius-carbon-monoxide"
-- The physics experiment, the longest batch, takes 900 seconds at crafting speed 4.
local CASE_TICKS = 13600
-- Polling visits one available checkpoint every 13 ticks.
local POLL_TICKS = 13 * 200

local CASES = {
  {machine = "nullius-medium-furnace-1", mode = "-nutrient", recipe = "nullius-carbothermic-sodium",
    items = {["nullius-soda-ash"] = 3, ["nullius-graphite"] = 6, ["nullius-refractory-brick"] = 1},
    fluids = {}, out_items = {["nullius-sodium"] = 2}, out_fluids = {[MONOXIDE] = 90}, x = 10},
  {machine = "nullius-large-furnace-1", mode = "-nutrient", recipe = "nullius-boxed-carbothermic-sodium",
    items = {["nullius-box-soda-ash"] = 6, ["nullius-box-graphite"] = 12, ["nullius-box-refractory-brick"] = 1},
    fluids = {}, out_items = {["nullius-box-sodium"] = 4}, out_fluids = {[MONOXIDE] = 900}, x = 20},
}
local EXPERIMENT = {machine = "nullius-large-assembler-1", mode = "-nutrient", recipe = "nullius-physics-pack",
    items = {["nullius-stirling-engine-2"] = 1, ["nullius-nanofabricator-1"] = 1,
      ["nullius-box-underground-belt-3"] = 1, [LAB] = 1, ["nullius-combustion-chamber-3"] = 1,
      ["nullius-substation-2"] = 1, ["nullius-drone-launcher-1"] = 1, ["nullius-box-missile-1"] = 3},
    fluids = {}, out_items = {["nullius-box-physics-pack"] = 25}, out_fluids = {}, x = 32}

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

local function net(statistics, name)
  return statistics.get_input_count(name) - statistics.get_output_count(name)
end

-- Places the Lab 2s and switches each to its nutrient mode, as Ctrl+R does.
local function place_labs(force)
  local surface = storage.surface
  local statistics = force.get_entity_build_count_statistics(surface)
  for index = 1, LABS do
    local lab = assert(surface.create_entity{name = LAB, position = {4 * index, 25}, force = force})
    local position = lab.position
    statistics.on_flow(LAB, 1)
    check(remote.call("nullius-test-transitions", "execute", lab), "no Gleba mode for " .. LAB)
    check(surface.find_entity(NUTRIENT_LAB, position) ~= nil, "missing nutrient Lab 2 " .. index)
  end
end

-- Statistics flows appear on the tick after they are recorded.
local function check_labs(force)
  local statistics = force.get_entity_build_count_statistics(storage.surface)
  check(statistics.get_input_count(LAB) == LABS, LAB .. " placements counted " .. statistics.get_input_count(LAB))
  check(net(statistics, LAB) == 0, LAB .. " kept " .. net(statistics, LAB) .. " builds after the mode switch")
  check(net(statistics, NUTRIENT_LAB) == LABS, NUTRIENT_LAB .. " counted " .. net(statistics, NUTRIENT_LAB))
  local progress = remote.call("nullius-test-checkpoints", "progress", force.name, "lab-2")
  check(math.abs(progress - 1) < 1e-9, "Lab 2 checkpoint progress " .. progress)
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    for _, name in ipairs({"nullius-bulk-alkali-processing", "nullius-nutrient-technology"}) do
      research.complete_with_prerequisites(force.technologies[name])
    end
    for name, prerequisite in pairs(force.technologies[PHYSICS].prerequisites) do
      if name ~= CHECKPOINT then research.complete_with_prerequisites(prerequisite) end
    end
    research.complete_prerequisites(force.technologies[CHECKPOINT])
    check(not force.technologies[CHECKPOINT].researched, "Lab 2 checkpoint completed before the labs")
  elseif event.tick == 2 then
    storage.surface = game.planets["nullius-gleba"].surface
    batches.prepare(storage.surface, 50)
    storage.machines = {}
    for index, case in ipairs(CASES) do
      storage.machines[index] = batches.start(check, storage.surface, case, case.x)
    end
    local progress = remote.call("nullius-test-checkpoints", "progress", force.name, "lab-2")
    check(progress == 0, "Lab 2 checkpoint progress " .. progress .. " before the labs")
    place_labs(force)
  elseif event.tick == 3 then
    check_labs(force)
  elseif event.tick == POLL_TICKS then
    check(force.technologies[CHECKPOINT].researched, "polling did not complete the Lab 2 checkpoint")
    force.technologies[PHYSICS].researched = true
    storage.experiment = batches.start(check, storage.surface, EXPERIMENT, EXPERIMENT.x)
    storage.check_tick = event.tick + CASE_TICKS
  elseif event.tick == storage.check_tick then
    for index, case in ipairs(CASES) do batches.verify(check, case, storage.machines[index]) end
    batches.verify(check, EXPERIMENT, storage.experiment)
    finish(event.tick)
  end
end)
