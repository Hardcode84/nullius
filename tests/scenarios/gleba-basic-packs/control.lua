-- given: Biogeochemistry and Thermal Storage 1 with their prerequisites, then Experimental
--   Chemistry with its prerequisites and Mass Production 7 alone; declared stone, sand, gypsum,
--   silica motors, iron gears and plates, decider combinators, graphite, glass, their boxes,
--   goop and the fluids each recipe takes, including hydrogen sulfide.
-- place: nutrient crushers, a nutrient small assembler, and hydro plant and chemical plant
--   bioreactors on cleared Gleba ground without electricity; the electrical and chemical
--   assays and their boxed recipes arrive through blueprint ghosts. The same ghosts on Nauvis.
--   A nutrient Lab 1 once the batches finish.
-- act: run one batch of each Gleba pack recipe, loose and boxed, and of the ordinary
--   mechanical pack; then research Metallurgy 3 in the lab with one pack of each.
-- run: 4600 ticks of batches, then 1900 ticks of research.
-- expect: Biogeochemistry opens the geology, climatology and electrical assays;
--   Experimental Chemistry opens the chemical assay and Mass Production 7 the boxed assays.
--   Each batch makes one pack or one box of packs. Nauvis ghosts lose the Gleba-only assays.
--   The lab spends the five packs on exactly one research unit.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-basic-packs"
local GOOP = "nullius-nutrient-goop"
local ACID = "nullius-acid-sulfuric"
local NITROGEN = "nullius-nitrogen"
local SULFIDE = "nullius-hydrogen-sulfide"
local CHEMICAL = "nullius-experimental-chemistry"
local BULK = "nullius-mass-production-7"
local RESEARCHED = "nullius-metallurgy-3"
local LOOSE = {"nullius-geology-pack-gleba", "nullius-climatology-pack-gleba", "nullius-electrical-pack-gleba"}
local CHEMICAL_RECIPES = {"nullius-chemical-pack-gleba"}
local BOXED = {"nullius-boxed-geology-pack-gleba", "nullius-boxed-climatology-pack-gleba",
  "nullius-boxed-electrical-pack-gleba", "nullius-boxed-chemical-pack-gleba"}
-- The boxed chemical assay, the longest batch, takes 75 seconds at crafting speed 1.
local CASE_TICKS = 4600
-- One Metallurgy 3 unit takes 30 seconds in Lab 1.
local RESEARCH_TICKS = 1900

local CRUSHER, HYDRO, CHEMISTRY = "nullius-crusher-1", "nullius-hydro-plant-1", "nullius-chemical-plant-1"
local CASES = {
  {machine = CRUSHER, mode = "-nutrient", recipe = "nullius-geology-pack-gleba",
    items = {["stone"] = 2, ["nullius-sand"] = 2, ["nullius-gypsum"] = 1}, fluids = {},
    out_items = {["nullius-geology-pack"] = 1}, out_fluids = {}, pack = "nullius-geology-pack"},
  {machine = HYDRO, mode = "-bioreactor", recipe = "nullius-climatology-pack-gleba",
    items = {}, fluids = {[NITROGEN] = 180, [SULFIDE] = 60},
    out_items = {["nullius-climatology-pack"] = 1}, out_fluids = {}, pack = "nullius-climatology-pack"},
  {machine = "nullius-small-assembler-1", mode = "-nutrient", recipe = "nullius-mechanical-pack",
    items = {["nullius-motor-1"] = 1, ["nullius-iron-gear"] = 3}, fluids = {},
    out_items = {["nullius-mechanical-pack"] = 1}, out_fluids = {}, pack = "nullius-mechanical-pack"},
  {machine = CHEMISTRY, mode = "-bioreactor", recipe = "nullius-electrical-pack-gleba", blueprint = true,
    items = {["decider-combinator"] = 1, ["nullius-iron-plate"] = 2, ["nullius-graphite"] = 2, ["nullius-glass"] = 1},
    fluids = {[ACID] = 20},
    out_items = {["nullius-electrical-pack"] = 1}, out_fluids = {}, pack = "nullius-electrical-pack"},
  {machine = CHEMISTRY, mode = "-bioreactor", recipe = "nullius-chemical-pack-gleba", blueprint = true,
    items = {["nullius-glass"] = 3, ["nullius-gypsum"] = 2},
    fluids = {[ACID] = 20, ["nullius-water"] = 20, ["nullius-ammonia"] = 10},
    out_items = {["nullius-chemical-pack"] = 1}, out_fluids = {}, pack = "nullius-chemical-pack"},
  {machine = CRUSHER, mode = "-nutrient", recipe = "nullius-boxed-geology-pack-gleba",
    items = {["nullius-box-stone"] = 2, ["nullius-box-sand"] = 2, ["nullius-box-gypsum"] = 1}, fluids = {},
    out_items = {["nullius-box-geology-pack"] = 1}, out_fluids = {}},
  {machine = HYDRO, mode = "-bioreactor", recipe = "nullius-boxed-climatology-pack-gleba",
    items = {}, fluids = {[NITROGEN] = 900, [SULFIDE] = 300},
    out_items = {["nullius-box-climatology-pack"] = 1}, out_fluids = {}},
  {machine = CHEMISTRY, mode = "-bioreactor", recipe = "nullius-boxed-electrical-pack-gleba", blueprint = true,
    items = {["nullius-box-logic-circuit"] = 1, ["nullius-box-iron-plate"] = 2, ["nullius-box-graphite"] = 2,
      ["nullius-box-glass"] = 1},
    fluids = {[ACID] = 100},
    out_items = {["nullius-box-electrical-pack"] = 1}, out_fluids = {}},
  {machine = CHEMISTRY, mode = "-bioreactor", recipe = "nullius-boxed-chemical-pack-gleba", blueprint = true,
    items = {["nullius-box-glass"] = 3, ["nullius-box-gypsum"] = 2},
    fluids = {[ACID] = 100, ["nullius-water"] = 100, ["nullius-ammonia"] = 50},
    out_items = {["nullius-box-chemical-pack"] = 1}, out_fluids = {}},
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

-- A player's blueprint of a Gleba-only assay builds on Nauvis without its recipe.
local function check_nauvis_ghosts(force)
  local nauvis = game.surfaces.nauvis
  batches.prepare(nauvis, 10 * #CASES + 10, "grass-1")
  for index, case in ipairs(CASES) do
    if case.blueprint then
      local ghost = assert(nauvis.create_entity{name = "entity-ghost", inner_name = case.machine,
        position = {index * 10, 10}, force = force, recipe = case.recipe})
      local _, built = ghost.revive()
      check(built ~= nil, "could not build Nauvis " .. case.machine .. " for " .. case.recipe)
      check(built == nil or built.get_recipe() == nil, "Nauvis " .. case.machine .. " kept " .. case.recipe)
    end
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
    expect_enabled(force, BOXED, false, "before Mass Production 7")
  elseif event.tick == 2 then
    research.complete_with_prerequisites(force.technologies[CHEMICAL])
    force.technologies[BULK].researched = true
    expect_enabled(force, CHEMICAL_RECIPES, true, "after Experimental Chemistry")
    expect_enabled(force, BOXED, true, "after Mass Production 7")
    check_nauvis_ghosts(force)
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
