-- given: Wild Strain Cultivation and Biogeochemistry; declared biochemistry and microbiology packs,
--   goop, domesticated culture, sugar and the fluids each recipe takes.
-- place: a nutrient biology lab, then flotation cell and chemical plant bioreactors on cleared
--   Gleba ground; no electricity.
-- act: research Biochemistry 1 in the biology lab, then run one batch of each recipe it unlocks.
-- run: until the research finishes, then 1200 ticks.
-- expect: the culture recipes stay locked until the lab spends the research's packs; then
--   domesticated culture yields sugar, amino acids, fatty acids and nucleotides, which make
--   biochemistry packs in a chemical plant bioreactor.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-biochemistry"
local GOOP = "nullius-nutrient-goop"
local CULTURE = "nullius-domesticated-culture"
local BIOCHEMISTRY = "nullius-biochemistry-1"
local TECHNOLOGIES = {"nullius-wild-strain-cultivation", "nullius-biogeochemistry"}
-- The pack recipe, the longest batch, takes 15 seconds at crafting speed 1.
local CASE_TICKS = 1200
local ROW_WIDTH = 60

local function case(machine, recipe, items, fluids, out_items, out_fluids)
  return {machine = machine, mode = "-bioreactor", recipe = recipe, items = items, fluids = fluids,
    out_items = out_items, out_fluids = out_fluids}
end
local CASES = {
  case("nullius-flotation-cell-1", "nullius-culture-sugar", {[CULTURE] = 1}, {["nullius-acid-sulfuric"] = 5},
    {["nullius-sugar"] = 3}, {}),
  case("nullius-flotation-cell-1", "nullius-culture-amino-acids", {[CULTURE] = 1}, {["nullius-acid-sulfuric"] = 10},
    {}, {["nullius-amino-acids"] = 20}),
  case("nullius-flotation-cell-1", "nullius-culture-fatty-acids", {[CULTURE] = 1, [GOOP] = 1}, {},
    {}, {["nullius-fatty-acids"] = 20}),
  case("nullius-flotation-cell-1", "nullius-culture-nucleotides", {[CULTURE] = 1}, {["nullius-water"] = 10},
    {}, {["nullius-nucleotides"] = 10}),
  case("nullius-chemical-plant-1", "nullius-biochemistry-pack-2", {["nullius-sugar"] = 1},
    {["nullius-amino-acids"] = 10, ["nullius-fatty-acids"] = 10, ["nullius-nucleotides"] = 5},
    {["nullius-biochemistry-pack"] = 2}, {}),
}

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

local function finish(tick)
  local failed = #storage.failures > 0
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = failed and "fail" or "pass", failure_count = #storage.failures,
    failures = storage.failures, assertions = storage.assertions, research_tick = storage.research_tick, tick = tick,
    factorio_version = script.active_mods.base}, false)
  script.on_nth_tick(1, nil)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name ~= BIOCHEMISTRY then return end
  batches.verify_research(check, event.research, storage.labs)
  storage.machines = {}
  for index, entry in ipairs(CASES) do storage.machines[index] = batches.start(check, storage.surface, entry, index * 10) end
  storage.research_tick, storage.check_tick = event.tick, event.tick + CASE_TICKS
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  if event.tick == 1 then
    for _, name in ipairs(TECHNOLOGIES) do
      research.complete_with_prerequisites(game.forces.player.technologies[name])
    end
  elseif event.tick == 2 then
    storage.surface = game.planets["nullius-gleba"].surface
    batches.prepare(storage.surface, ROW_WIDTH)
    storage.labs = batches.research(check, storage.surface, game.forces.player.technologies[BIOCHEMISTRY], 1)
  elseif event.tick == storage.check_tick then
    for index, entry in ipairs(CASES) do batches.verify(check, entry, storage.machines[index]) end
    finish(event.tick)
  end
end)
