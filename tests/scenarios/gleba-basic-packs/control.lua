-- given: Biogeochemistry and Thermal Storage 1 with their prerequisites, then Experimental
--   Chemistry with its prerequisites, Mass Production 7 alone and then Bulk Biogeochemistry; declared stone, sand, gypsum,
--   silica motors, iron gears, decider combinators, lamps, insulated wire, capacitors, glass,
--   concrete, an ammonia barrel, sodium hydroxide, lubricant, the boxes, goop and the fluids
--   each recipe takes, including hydrogen sulfide.
-- place: a nutrient crusher, nutrient small assemblers, and hydro plant and chemical plant
--   bioreactors on cleared Gleba ground without electricity; a nutrient Lab 1 once the batches
--   finish.
-- act: run one batch of the Gleba geology and climatology assays, loose and boxed, and of the
--   ordinary mechanical, electrical and chemical packs; then research Metallurgy 3 in the lab
--   with one pack of each.
-- run: 3100 ticks of batches, then 1900 ticks of research.
-- expect: Biogeochemistry opens the geology and climatology assays, Experimental Chemistry the
--   chemical pack and Bulk Biogeochemistry, not Mass Production 7, the boxed assays. Each batch makes one pack or one box
--   of packs. The lab spends the five packs on exactly one research unit.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-basic-packs"
local GOOP = "nullius-nutrient-goop"
local NITROGEN = "nullius-nitrogen"
local SULFIDE = "nullius-hydrogen-sulfide"
local CHEMICAL = "nullius-experimental-chemistry"
local MASS_PRODUCTION = "nullius-mass-production-7"
local BULK = "nullius-bulk-biogeochemistry"
local RESEARCHED = "nullius-metallurgy-3"
local LOOSE = {"nullius-geology-pack-gleba", "nullius-climatology-pack-gleba"}
local CHEMICAL_RECIPES = {"nullius-chemical-pack"}
local BOXED = {"nullius-boxed-geology-pack-gleba", "nullius-boxed-climatology-pack-gleba"}
-- The boxed climatology assay, the longest batch, takes 50 seconds at crafting speed 1.
local CASE_TICKS = 3100
-- One Metallurgy 3 unit takes 30 seconds in Lab 1.
local RESEARCH_TICKS = 1900

local CRUSHER, HYDRO, ASSEMBLER = "nullius-crusher-1", "nullius-hydro-plant-1", "nullius-small-assembler-1"
local CASES = {
  {machine = CRUSHER, mode = "-nutrient", recipe = "nullius-geology-pack-gleba",
    items = {["stone"] = 2, ["nullius-sand"] = 2, ["nullius-gypsum"] = 1}, fluids = {},
    out_items = {["nullius-geology-pack"] = 1}, out_fluids = {}, pack = "nullius-geology-pack"},
  {machine = HYDRO, mode = "-bioreactor", recipe = "nullius-climatology-pack-gleba",
    items = {}, fluids = {[NITROGEN] = 180, [SULFIDE] = 60},
    out_items = {["nullius-climatology-pack"] = 1}, out_fluids = {}, pack = "nullius-climatology-pack"},
  {machine = ASSEMBLER, mode = "-nutrient", recipe = "nullius-mechanical-pack",
    items = {["nullius-motor-1"] = 1, ["nullius-iron-gear"] = 3}, fluids = {},
    out_items = {["nullius-mechanical-pack"] = 1}, out_fluids = {}, pack = "nullius-mechanical-pack"},
  {machine = ASSEMBLER, mode = "-nutrient", recipe = "nullius-electrical-pack",
    items = {["decider-combinator"] = 1, ["small-lamp"] = 1, ["copper-cable"] = 2, ["nullius-capacitor"] = 1},
    fluids = {}, out_items = {["nullius-electrical-pack"] = 1}, out_fluids = {}, pack = "nullius-electrical-pack"},
  {machine = "nullius-chemical-plant-1", mode = "-bioreactor", recipe = "nullius-chemical-pack",
    items = {["nullius-glass"] = 3, ["concrete"] = 6, ["nullius-ammonia-barrel"] = 1, ["nullius-sodium-hydroxide"] = 2},
    fluids = {["nullius-acid-sulfuric"] = 20, ["nullius-lubricant"] = 4},
    out_items = {["nullius-chemical-pack"] = 1}, out_fluids = {}, pack = "nullius-chemical-pack"},
  {machine = CRUSHER, mode = "-nutrient", recipe = "nullius-boxed-geology-pack-gleba",
    items = {["nullius-box-stone"] = 2, ["nullius-box-sand"] = 2, ["nullius-box-gypsum"] = 1}, fluids = {},
    out_items = {["nullius-box-geology-pack"] = 1}, out_fluids = {}},
  {machine = HYDRO, mode = "-bioreactor", recipe = "nullius-boxed-climatology-pack-gleba",
    items = {}, fluids = {[NITROGEN] = 900, [SULFIDE] = 300},
    out_items = {["nullius-box-climatology-pack"] = 1}, out_fluids = {}},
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

local function expect_enabled(force, names, enabled, stage)
  for _, name in ipairs(names) do
    check(force.recipes[name].enabled == enabled,
      name .. (enabled and " closed " or " open ") .. stage)
  end
end

-- Researches Metallurgy 3 in a nutrient Lab 1 with one pack from each loose batch.
local function start_research(force)
  local entity = assert(storage.surface.create_entity{name = "nullius-lab-1", position = {5, 25}, force = force})
  local position = entity.position
  check(remote.call("nullius-test-transitions", "execute", entity), "no Gleba mode for nullius-lab-1")
  local lab = assert(storage.surface.find_entity("nullius-lab-1-nutrient", position), "missing nutrient Lab 1")
  lab.get_fuel_inventory().insert{name = GOOP, count = 10}
  local input = lab.get_inventory(defines.inventory.lab_input)
  for index, case in ipairs(CASES) do
    if case.pack then
      local output = storage.machines[index].get_output_inventory()
      check(output.remove{name = case.pack, count = 1} == 1, case.recipe .. " left no pack for the lab")
      check(input.insert{name = case.pack, count = 1} == 1, "Lab 1 refused " .. case.pack)
    end
  end
  check(force.add_research(RESEARCHED), "Metallurgy 3 research refused")
  storage.lab = lab
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    research.complete_with_prerequisites(force.technologies["nullius-biogeochemistry"])
    research.complete_with_prerequisites(force.technologies["nullius-thermal-storage-1"])
    check(not force.technologies[CHEMICAL].researched, "Experimental Chemistry researched with its peers")
    expect_enabled(force, LOOSE, true, "after Biogeochemistry")
    expect_enabled(force, CHEMICAL_RECIPES, false, "before Experimental Chemistry")
    expect_enabled(force, BOXED, false, "before Bulk Biogeochemistry")
  elseif event.tick == 2 then
    research.complete_with_prerequisites(force.technologies[CHEMICAL])
    force.technologies[MASS_PRODUCTION].researched = true
    expect_enabled(force, CHEMICAL_RECIPES, true, "after Experimental Chemistry")
    expect_enabled(force, BOXED, false, "after Mass Production 7 alone")
    force.technologies[BULK].researched = true
    expect_enabled(force, BOXED, true, "after Bulk Biogeochemistry")
    storage.surface = game.planets["nullius-gleba"].surface
    batches.prepare(storage.surface, 10 * #CASES + 10)
    storage.machines = {}
    for index, case in ipairs(CASES) do
      storage.machines[index] = batches.start(check, storage.surface, case, index * 10)
    end
    storage.check_tick = event.tick + CASE_TICKS
  elseif event.tick == storage.check_tick then
    for index, case in ipairs(CASES) do batches.verify(check, case, storage.machines[index]) end
    start_research(force)
    storage.research_tick = event.tick + RESEARCH_TICKS
  elseif event.tick == storage.research_tick then
    check(storage.lab.get_inventory(defines.inventory.lab_input).is_empty(), "Lab 1 left packs unspent")
    local units = force.research_progress * force.technologies[RESEARCHED].research_unit_count
    check(math.abs(units - 1) < 1e-6, "Metallurgy 3 advanced " .. units .. " units")
    finish(event.tick)
  end
end)
