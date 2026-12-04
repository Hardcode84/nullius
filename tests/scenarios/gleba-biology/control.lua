-- given: Biochemistry 1 and Nanotechnology 1 with their prerequisites; declared biochemistry and
--   microbiology packs, goop, wild culture, chemical packs, a canister, a bacteria genome, sugar,
--   mineral dust and the fluids each recipe takes; gleba-biology-1.args proves every unlocked
--   product closes on Gleba without electricity or further research.
-- place: three nutrient biology labs, then one nutrient nanofabricator per recipe on cleared
--   Gleba ground; no electricity.
-- act: research Biology 1 in the labs, then run one batch of each recipe it unlocks.
-- run: until the research finishes, then the longest batch and a margin.
-- expect: the recipes stay locked until the labs spend the research's packs; then sequencing
--   wild culture gives the bacteria genome, and the genome, wild culture and protocells give
--   engineered bacteria.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-biology"
local WILD = "nullius-wild-culture"
local BIOLOGY = "nullius-biology-1"
local TECHNOLOGIES = {"nullius-biochemistry-1", "nullius-nanotechnology-1"}
local LABS, ROW_WIDTH, POLL_TICKS = 3, 40, 60

local NANOFABRICATOR = "nullius-nanofabricator-1"
local function case(recipe, items, fluids, out_items, out_fluids)
  return {machine = NANOFABRICATOR, mode = "-nutrient", recipe = "nullius-" .. recipe, items = items,
    fluids = fluids, out_items = out_items, out_fluids = out_fluids}
end
local CASES = {
  case("bacteria-genome", {[WILD] = 2, ["nullius-chemical-pack"] = 12, ["nullius-canister"] = 1},
    {["nullius-nucleotides"] = 18}, {["nullius-bacteria-genome"] = 1}, {["nullius-wastewater"] = 12}),
  case("protocell", {["nullius-sugar"] = 1, ["nullius-mineral-dust"] = 1},
    {["nullius-amino-acids"] = 5, ["nullius-fatty-acids"] = 8, ["nullius-saline"] = 20},
    {["nullius-graphite"] = 1}, {["nullius-protocell"] = 2}),
  case("bacteria", {["nullius-bacteria-genome"] = 1, [WILD] = 1, ["nullius-sugar"] = 1},
    {["nullius-protocell"] = 2, ["nullius-amino-acids"] = 2, ["nullius-fatty-acids"] = 1},
    {["nullius-graphite"] = 1}, {["nullius-bacteria"] = 1}),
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
  if failed then error(helpers.table_to_json(storage.failures)) end
end

-- The longest batch at its machine's crafting speed, in ticks.
local function longest_batch()
  local ticks = 0
  for _, entry in ipairs(CASES) do
    local seconds = prototypes.recipe[entry.recipe].energy / prototypes.entity[entry.machine .. entry.mode]
      .get_crafting_speed()
    ticks = math.max(ticks, math.ceil(seconds * 60))
  end
  return ticks
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name ~= BIOLOGY then return end
  batches.verify_research(check, event.research, storage.labs)
  storage.machines = {}
  for index, entry in ipairs(CASES) do
    storage.machines[index] = batches.start(check, storage.surface, entry, index * 10)
  end
  storage.research_tick = event.tick
  storage.check_tick = event.tick + longest_batch() + POLL_TICKS
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  for _, name in ipairs(TECHNOLOGIES) do
    research.complete_with_prerequisites(game.forces.player.technologies[name])
  end
  storage.surface = game.planets["nullius-gleba"].surface
  batches.prepare(storage.surface, ROW_WIDTH)
  storage.labs = batches.research(check, storage.surface, game.forces.player.technologies[BIOLOGY], LABS)
end)

script.on_nth_tick(POLL_TICKS, function(event)
  if event.tick == 0 or not storage.check_tick or event.tick < storage.check_tick then return end
  script.on_nth_tick(POLL_TICKS, nil)
  for index, entry in ipairs(CASES) do batches.verify(check, entry, storage.machines[index]) end
  finish(event.tick)
end)
