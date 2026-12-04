-- given: Biology 1, Strain Selection, Bioreactor Engineering 3 and Chemical Engineering 3 with
--   their prerequisites; declared goop, native strains, cyanobacteria, protists, algae, their
--   selected grades, genomes, progenitors and spores, bacteria genomes, climatology packs,
--   leach residue, digestate, sugar and the fluids each recipe takes; gleba-biology-2.args
--   proves every unlocked recipe closes on Gleba without electricity.
-- place: flotation cell, hydro plant and nanofabricator machines in Gleba modes on cleared Gleba
--   ground; then chests holding line stock, a spore and a genome.
-- act: research Biology 2; breed cyanobacteria, protists and algae a hundred times each from
--   partly spoiled parents, and algae forty times from selected parents; screen each line fifty
--   times and propagate each line and its selected grade ten times from partly spoiled stock;
--   found each line, make algae dormant, germinate its spores, harvest algae and selected algae
--   and make each genome and progenitor once; then age the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting breeding outputs every second,
--   then 90 ticks of spoilage.
-- expect: every Biology 2 recipe is locked before the research and open after it. Bred and
--   founded stock is fresh; propagated, screened, dormant and germinated stock at least as
--   spoiled as its living input. Each probabilistic product comes at least once and only in
--   whole product amounts; the parents a bred origin returns come every batch. Harvests,
--   genomes and progenitors give their declared outputs. Line stock, spores and genomes spoil
--   into culture sludge.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-biology-2"
local BIOLOGY = "nullius-biology-2"
local OVERGROWTH, SLUDGE = "nullius-overgrowth-strain", "nullius-culture-sludge"
local PP, MG = "nullius-purple-phototroph", "nullius-methanogen"
local CYANO, PROTIST, ALGAE = "nullius-cyanobacteria", "nullius-protist", "nullius-algae"
local SPORE = "nullius-algae-spore"
local VERIFY_TICK, SPOIL_TICKS = 25000, 30
local DEADLINE = VERIFY_TICK + 90
local AGED, REFILL_TICKS = 0.4, 60
local ROW_WIDTH, HOLDER_Y = 240, 24
local FC1, FC3 = "nullius-flotation-cell-1", "nullius-flotation-cell-3"
local HP1, HP3 = "nullius-hydro-plant-1", "nullius-hydro-plant-3"
local NANO = "nullius-nanofabricator-1"

local function case(machine, recipe, items, fluids, out_items, out_fluids)
  return {machine = machine, mode = machine == NANO and "-nutrient" or "-bioreactor", recipe = "nullius-" .. recipe,
    items = items, fluids = fluids, out_items = out_items, out_fluids = out_fluids}
end
-- A probabilistic or age-checked case: its product, the input it ages, whether the product is
-- fresh, the product amount, and capped and exact by-products per batch.
local function breed(machine, recipe, crafts, items, fluids, product)
  local entry = case(machine, recipe, items, fluids)
  entry.crafts, entry.breed = crafts, product
  return entry
end
local function bred(machine, recipe, crafts, items, fluids, strain, parents)
  return breed(machine, recipe .. "-breeding", crafts, items, fluids, {strain = strain, aged = next(parents),
    fresh = true, amount = 1, caps = {[OVERGROWTH] = 1}, exact = parents})
end
-- Each line: its stock, bioreactor, propagation feed and the selection input its screening takes.
local LINES = {
  {name = "cyanobacteria", machine = FC1, feed = {{}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10}},
    selection = {{}, {["nullius-oxygen"] = 20}}, founding = {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20},
    screener = FC3},
  {name = "protist", machine = FC1, feed = {{["nullius-digestate"] = 2}, {["nullius-water"] = 10}},
    selection = {{["nullius-digestate"] = 4}, {}}, founding = {["nullius-water"] = 20},
    founding_items = {["nullius-nutrient-goop"] = 2}, screener = FC3},
  {name = "algae", machine = HP1, feed = {{["nullius-leach-residue"] = 1},
    {["nullius-carbon-dioxide"] = 10, ["nullius-ammonia"] = 5}},
    selection = {{}, {["nullius-carbon-dioxide"] = 20}}, founding = {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20},
    screener = HP3},
}
local function with(base, extra)
  local result = {}
  for name, count in pairs(base) do result[name] = count end
  for name, count in pairs(extra or {}) do result[name] = count end
  return result
end

local CASES = {
  bred(FC3, "cyanobacteria", 100, {[PP] = 4}, {["nullius-oxygen"] = 20, ["nullius-carbon-dioxide"] = 20}, CYANO,
    {[PP] = 2, [SLUDGE] = 2}),
  bred(FC3, "protist", 100, {[PP] = 2, [MG] = 2, ["nullius-nutrient-goop"] = 3}, {["nullius-water"] = 20}, PROTIST,
    {[PP] = 1, [MG] = 1, [SLUDGE] = 2}),
  bred(HP3, "algae", 100, {[PROTIST] = 2, [CYANO] = 2}, {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20},
    ALGAE, {[PROTIST] = 1, [CYANO] = 1, [SLUDGE] = 2}),
  breed(HP3, "selected-algae-breeding", 40, {["nullius-selected-protist"] = 2, ["nullius-selected-cyanobacteria"] = 2},
    {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20}, {strain = ALGAE, aged = "nullius-selected-protist",
    fresh = true, amount = 1, caps = {[OVERGROWTH] = 1},
    exact = {["nullius-selected-protist"] = 1, ["nullius-selected-cyanobacteria"] = 1, [SLUDGE] = 2}}),
  breed(FC1, "algae-dormancy", 1, {[ALGAE] = 4}, {}, {strain = SPORE, aged = ALGAE, amount = 3}),
  breed(HP1, "algae-germination", 1, {[SPORE] = 2}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10},
    {strain = ALGAE, aged = SPORE, amount = 2}),
  case(FC1, "algae-oil-harvest", {[ALGAE] = 3}, {}, {["nullius-sugar"] = 2}, {["nullius-oil"] = 30}),
  case(FC1, "selected-algae-oil-harvest", {["nullius-selected-algae"] = 3}, {}, {["nullius-sugar"] = 4},
    {["nullius-oil"] = 50}),
  case(NANO, "algae-genome", {["nullius-protist-genome"] = 1, ["nullius-cyanobacteria-genome"] = 1,
    ["nullius-climatology-pack"] = 12}, {["nullius-nucleotides"] = 10}, {["nullius-algae-genome"] = 1},
    {["nullius-wastewater"] = 4}),
  case(NANO, "algae-progenitor", {["nullius-algae-genome"] = 1, ["nullius-sugar"] = 1},
    {["nullius-bacteria"] = 1, ["nullius-protocell"] = 8, ["nullius-amino-acids"] = 5},
    {["nullius-algae-progenitor"] = 1}, {["nullius-wastewater"] = 5}),
}
for _, line in ipairs(LINES) do
  local stock, selected = "nullius-" .. line.name, "nullius-selected-" .. line.name
  local feed_items, feed_fluids = line.feed[1], line.feed[2]
  CASES[#CASES + 1] = breed(line.machine, line.name .. "-propagation", 10, with({[stock] = 1}, feed_items), feed_fluids,
    {strain = stock, aged = stock, amount = 3, caps = {[OVERGROWTH] = 1}})
  CASES[#CASES + 1] = breed(line.screener, line.name .. "-screening", 50, with({[stock] = 4}, line.selection[1]),
    line.selection[2], {strain = selected, aged = stock, amount = 1, caps = {[OVERGROWTH] = 1}, exact = {[SLUDGE] = 2}})
  CASES[#CASES + 1] = breed(line.machine, "selected-" .. line.name .. "-propagation", 10,
    with({[selected] = 1}, feed_items), feed_fluids,
    {strain = selected, aged = selected, amount = 3, caps = {[OVERGROWTH] = 1, [stock] = 1}})
  CASES[#CASES + 1] = breed(line.machine, line.name .. "-founding", 1,
    with({[stock .. "-progenitor"] = 1}, line.founding_items), line.founding,
    {strain = stock, aged = stock .. "-progenitor", fresh = true, amount = 4})
  if line.name ~= "algae" then
    CASES[#CASES + 1] = case(NANO, line.name .. "-genome", {["nullius-bacteria-genome"] = 1},
      {["nullius-nucleotides"] = 10}, {[stock .. "-genome"] = 1}, {["nullius-wastewater"] = 4})
    CASES[#CASES + 1] = case(NANO, line.name .. "-progenitor", {[stock .. "-genome"] = 1, ["nullius-sugar"] = 1},
      {["nullius-bacteria"] = 1, ["nullius-protocell"] = 4, ["nullius-amino-acids"] = 2},
      {[stock .. "-progenitor"] = 1}, {})
  end
end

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
  if failed then error(helpers.table_to_json(storage.failures)) end
end

-- Places a chest holding one stack and ages it to the end of its spoil time.
local function chest(surface, x, name)
  local box = assert(surface.create_entity{name = "iron-chest", position = {x, HOLDER_Y}, force = "player"})
  local inventory = box.get_inventory(defines.inventory.chest)
  check(inventory.insert{name = name, count = 2} == 2, "chest refused " .. name)
  local stack = inventory.find_item_stack(name)
  if stack then stack.spoil_tick = game.tick + SPOIL_TICKS end
  return {name = name, inventory = inventory}
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local force = game.forces.player
  for _, name in ipairs({"nullius-biology-1", "nullius-strain-selection", "nullius-bioreactor-engineering-3",
      "nullius-chemical-engineering-3"}) do
    research.complete_with_prerequisites(force.technologies[name])
  end
  local technology = force.technologies[BIOLOGY]
  local unlocks = batches.unlocks(technology)
  for _, name in ipairs(unlocks) do check(not force.recipes[name].enabled, name .. " open before Biology 2") end
  research.complete_with_prerequisites(technology)
  for _, name in ipairs(unlocks) do check(force.recipes[name].enabled, name .. " locked at Biology 2") end
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  batches.prepare(surface, ROW_WIDTH)
  storage.surface, storage.machines, storage.done, storage.tallies = surface, {}, {}, {}
  for index, entry in ipairs(CASES) do
    local machine = batches.start(check, surface, entry, index * 8)
    if entry.breed then
      batches.age_input(check, entry, machine, AGED)
      storage.tallies[index] = batches.tally()
    end
    storage.machines[index] = machine
  end
end)

-- Breeding batches outrun their slots and fluid boxes. Fresh refills merge into the aged stack,
-- so it is aged again; each breeding case is checked when it finishes.
script.on_nth_tick(REFILL_TICKS, function(event)
  if event.tick == 0 or not storage.machines or event.tick >= VERIFY_TICK then return end
  for index, entry in ipairs(CASES) do
    local machine = storage.machines[index]
    if entry.breed and not storage.done[index] then
      batches.collect(entry, machine, storage.tallies[index])
      if batches.refill(check, entry, machine) > 0 then
        batches.age_input(check, entry, machine, AGED)
      elseif machine.products_finished == entry.crafts then
        batches.verify_breeding(check, entry, machine, AGED, storage.tallies[index])
        storage.done[index] = true
      end
    end
  end
end)

script.on_nth_tick(VERIFY_TICK, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(VERIFY_TICK, nil)
  for index, entry in ipairs(CASES) do
    if entry.breed then check(storage.done[index], entry.recipe .. " did not finish its batches")
    else batches.verify(check, entry, storage.machines[index]) end
  end
  storage.holders = {}
  for index, name in ipairs({CYANO, "nullius-selected-protist", ALGAE, SPORE, "nullius-cyanobacteria-genome",
      "nullius-algae-progenitor"}) do
    storage.holders[index] = chest(storage.surface, index * 4, name)
  end
end)

script.on_nth_tick(DEADLINE, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(DEADLINE, nil)
  for _, holder in ipairs(storage.holders) do
    check(holder.inventory.get_item_count(holder.name) == 0, holder.name .. " did not spoil")
    check(holder.inventory.get_item_count(SLUDGE) == 2, holder.name .. " did not spoil into culture sludge")
  end
  finish(event.tick)
end)
