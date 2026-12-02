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
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local CASE = "gleba-biochemistry"
local GOOP = "nullius-nutrient-goop"
local CULTURE = "nullius-domesticated-culture"
local BIOCHEMISTRY = "nullius-biochemistry-1"
local TECHNOLOGIES = {"nullius-wild-strain-cultivation", "nullius-biogeochemistry"}
-- The pack recipe, the longest batch, takes 15 seconds at crafting speed 1.
local CASE_TICKS = 1200

-- Each case: machine, recipe, item and fluid inputs, expected item and fluid outputs.
local CASES = {
  {machine = "nullius-flotation-cell-1", recipe = "nullius-culture-sugar",
    items = {[CULTURE] = 1}, fluids = {["nullius-acid-sulfuric"] = 5},
    out_items = {["nullius-sugar"] = 3}, out_fluids = {}},
  {machine = "nullius-flotation-cell-1", recipe = "nullius-culture-amino-acids",
    items = {[CULTURE] = 1}, fluids = {["nullius-acid-sulfuric"] = 10},
    out_items = {}, out_fluids = {["nullius-amino-acids"] = 20}},
  {machine = "nullius-flotation-cell-1", recipe = "nullius-culture-fatty-acids",
    items = {[CULTURE] = 1, [GOOP] = 1}, fluids = {},
    out_items = {}, out_fluids = {["nullius-fatty-acids"] = 20}},
  {machine = "nullius-flotation-cell-1", recipe = "nullius-culture-nucleotides",
    items = {[CULTURE] = 1}, fluids = {["nullius-water"] = 10},
    out_items = {}, out_fluids = {["nullius-nucleotides"] = 10}},
  {machine = "nullius-chemical-plant-1", recipe = "nullius-biochemistry-pack-2",
    items = {["nullius-sugar"] = 1},
    fluids = {["nullius-amino-acids"] = 10, ["nullius-fatty-acids"] = 10, ["nullius-nucleotides"] = 5},
    out_items = {["nullius-biochemistry-pack"] = 2}, out_fluids = {}},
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

local function prepare(surface)
  surface.request_to_generate_chunks({30, 15}, 2)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{0, 0}, {60, 30}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = 0, 60 do for y = 0, 30 do tiles[#tiles + 1] = {name = "highland-dark-rock", position = {x, y}} end end
  surface.set_tiles(tiles)
end

-- Places a machine and switches it to its Gleba mode.
local function gleba_machine(name, mode, position)
  local entity = assert(storage.surface.create_entity{name = name, position = position, force = "player"}, name)
  local placed = entity.position
  check(remote.call("nullius-test-transitions", "execute", entity), "no Gleba mode for " .. name)
  return assert(storage.surface.find_entity(name .. mode, placed), "missing " .. name .. mode)
end

-- Sets one recipe input box to the declared fluid; the recipe filter names the box.
local function fill(machine, name, amount)
  for index = 1, fluid_api.count(machine) do
    local filter = fluid_api.filter(machine, index)
    if filter and filter.name == name and fluid_api.prototype(machine, index).production_type == "input" then
      check(fluid_api.capacity(machine, index) >= amount, machine.name .. " " .. name .. " box too small")
      fluid_api.set(machine, index, {name = name, amount = amount})
      return
    end
  end
  check(false, machine.name .. " has no " .. name .. " input box")
end

local function start(case, x)
  local machine = gleba_machine(case.machine, "-bioreactor", {x, 10})
  machine.set_recipe(case.recipe)
  check(machine.get_recipe() and machine.get_recipe().name == case.recipe, machine.name .. " refused " .. case.recipe)
  machine.get_fuel_inventory().insert{name = GOOP, count = 5}
  for name, count in pairs(case.items) do
    check(machine.insert{name = name, count = count} == count, machine.name .. " refused " .. name)
  end
  for name, amount in pairs(case.fluids) do fill(machine, name, amount) end
  return machine
end

local function unlocks(force)
  local names = {}
  for _, effect in pairs(force.technologies[BIOCHEMISTRY].prototype.effects) do
    if effect.type == "unlock-recipe" then names[#names + 1] = effect.recipe end
  end
  return names
end

-- Researches Biochemistry 1 in a nutrient biology lab holding exactly its pack bill.
local function start_research(force)
  local technology = force.technologies[BIOCHEMISTRY]
  check(not technology.researched, "Biochemistry 1 researched with its prerequisites")
  for _, name in ipairs(unlocks(force)) do
    check(not force.recipes[name].enabled, name .. " open before Biochemistry 1")
  end
  local lab = gleba_machine("nullius-biology-lab", "-nutrient", {5, 25})
  lab.get_fuel_inventory().insert{name = GOOP, count = 10}
  local units = technology.research_unit_count
  for _, ingredient in ipairs(technology.research_unit_ingredients) do
    local count = units * ingredient.amount
    check(lab.get_inventory(defines.inventory.lab_input).insert{name = ingredient.name, count = count} == count,
      "biology lab refused " .. ingredient.name)
  end
  check(force.add_research(technology), "Biochemistry 1 research refused")
  storage.lab = lab
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name ~= BIOCHEMISTRY then return end
  local force = event.research.force
  check(storage.lab.get_inventory(defines.inventory.lab_input).is_empty(), "biology lab left packs unspent")
  for _, name in ipairs(unlocks(force)) do
    check(force.recipes[name].enabled, "Biochemistry 1 did not unlock " .. name)
  end
  storage.machines = {}
  for index, case in ipairs(CASES) do storage.machines[index] = start(case, index * 10) end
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
    prepare(storage.surface)
    start_research(game.forces.player)
  elseif event.tick == storage.check_tick then
    for index, case in ipairs(CASES) do
      local machine = storage.machines[index]
      check(machine.products_finished == 1, case.recipe .. " finished " .. machine.products_finished .. " batches")
      local output = machine.get_output_inventory()
      for name, count in pairs(case.out_items) do
        check(output.get_item_count(name) == count, case.recipe .. " made " .. output.get_item_count(name) .. " " .. name)
      end
      for name, amount in pairs(case.out_fluids) do
        check(math.abs(machine.get_fluid_count(name) - amount) < 1e-6,
          case.recipe .. " made " .. machine.get_fluid_count(name) .. " " .. name)
      end
    end
    finish(event.tick)
  end
end)
