-- given: Strain Isolation, Nutrient Technology, Bioreactor Engineering 3 and Chemical
--   Engineering 3 with their prerequisites; declared goop, sulfur oxidizer, selected sulfur
--   oxidizer, iron sulfide, crushed Gleba rock, acid, water and overgrowth strain;
--   gleba-strain-selection.args proves every Strain Selection recipe closes on Gleba without
--   electricity.
-- place: flotation cell 3 and 1 bioreactors and a chemical plant 3 bioreactor on cleared Gleba
--   ground; then chests holding selected sulfur oxidizer.
-- act: research Strain Selection; screen partly spoiled sulfur oxidizer fifty times, propagate
--   partly spoiled selected sulfur oxidizer ten times and run one selected chemosynthesis; then
--   age the selected sulfur oxidizer and overgrowth strain in the chests.
-- run: 12000 ticks of batches, refilling fuel and inputs every second and checking each
--   breeding case when it finishes, then 90 ticks of spoilage.
-- expect: every Strain Selection recipe is locked before the research and open after it.
--   Screening and selected propagation give selected sulfur oxidizer at least once, only in
--   whole product amounts and at least as spoiled as its parent; their dead culture, drift
--   and overgrowth stay within one product amount per batch. Selected chemosynthesis on a
--   tier 3 bioreactor gives more goop than it burns. A spoiled selected sulfur oxidizer
--   becomes overgrowth strain, and a spoiled overgrowth strain infects it.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-strain-selection"
local GOOP = "nullius-nutrient-goop"
local OVERGROWTH = "nullius-overgrowth-strain"
local SO, SELECTED = "nullius-sulfur-oxidizer", "nullius-selected-sulfur-oxidizer"
local VERIFY_TICK, SPOIL_TICKS = 12000, 30
local DEADLINE = VERIFY_TICK + 90
-- Products keep at least this age and are checked when their case finishes, before they
-- spoil and before a fresh product could age past it.
local AGED, REFILL_TICKS = 0.4, 60
local ROW_WIDTH, HOLDER_Y = 40, 24
local GOOP_MADE = 30
local RECIPES = {"nullius-sulfur-oxidizer-screening", "nullius-selected-sulfur-oxidizer-propagation",
  "nullius-selected-chemosynthesis"}

local FC = "nullius-flotation-cell-1"
local CASES = {
  {machine = "nullius-flotation-cell-3", mode = "-bioreactor", recipe = RECIPES[1], crafts = 50,
    items = {[SO] = 4}, fluids = {["nullius-acid-sulfuric"] = 20},
    breed = {strain = SELECTED, aged = SO, amount = 1, caps = {[OVERGROWTH] = 1, ["nullius-culture-sludge"] = 2}}},
  {machine = FC, mode = "-bioreactor", recipe = RECIPES[2], crafts = 10,
    items = {[SELECTED] = 1, ["nullius-iron-sulfide"] = 1}, fluids = {["nullius-water"] = 10},
    breed = {strain = SELECTED, aged = SELECTED, amount = 3, caps = {[OVERGROWTH] = 1, [SO] = 1}}},
  {machine = "nullius-chemical-plant-3", mode = "-bioreactor", recipe = RECIPES[3],
    items = {["nullius-crushed-gleba-rock"] = 15, [SELECTED] = 1}, fluids = {},
    out_items = {[GOOP] = GOOP_MADE}, out_fluids = {}},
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
  if failed then error(helpers.table_to_json(storage.failures)) end
end

local function age(name, stack)
  check(stack ~= nil and stack.valid_for_read and stack.name == name, "no " .. name .. " stack to age")
  if stack and stack.valid_for_read then stack.spoil_tick = game.tick + SPOIL_TICKS end
end

local function chest(surface, x, contents, aged, expected)
  local box = assert(surface.create_entity{name = "iron-chest", position = {x, HOLDER_Y}, force = "player"})
  local inventory = box.get_inventory(defines.inventory.chest)
  for name, count in pairs(contents) do
    check(inventory.insert{name = name, count = count} == count, "chest at " .. x .. " refused " .. name)
  end
  age(aged, inventory.find_item_stack(aged))
  return {label = "chest at " .. x, inventory = inventory, expected = expected}
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local force = game.forces.player
  for _, name in ipairs({"nullius-strain-isolation", "nullius-nutrient-technology"}) do
    research.complete_with_prerequisites(force.technologies[name])
  end
  for _, name in ipairs(RECIPES) do check(not force.recipes[name].enabled, name .. " open before Strain Selection") end
  for _, name in ipairs({"nullius-strain-selection", "nullius-bioreactor-engineering-3",
      "nullius-chemical-engineering-3"}) do
    research.complete_with_prerequisites(force.technologies[name])
  end
  for _, name in ipairs(RECIPES) do check(force.recipes[name].enabled, name .. " locked at Strain Selection") end
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  batches.prepare(surface, ROW_WIDTH)
  storage.surface, storage.machines, storage.bred, storage.tallies = surface, {}, {}, {}
  for index, entry in ipairs(CASES) do
    local machine = batches.start(check, surface, entry, index * 8)
    if entry.breed then
      batches.age_input(check, entry, machine, AGED)
      storage.tallies[index] = batches.tally()
    end
    storage.machines[index] = machine
  end
  local chemosynthesis = storage.machines[#CASES]
  storage.fuel_loaded = chemosynthesis.get_fuel_inventory().get_item_count(GOOP)
end)

-- Breeding batches outrun their fuel and input slots and fluid boxes. Fresh refills merge into the
-- aged stack, so it is aged again.
script.on_nth_tick(REFILL_TICKS, function(event)
  if event.tick == 0 or not storage.machines or event.tick >= VERIFY_TICK then return end
  for index, entry in ipairs(CASES) do
    local machine = storage.machines[index]
    if entry.breed and not storage.bred[index] then
      batches.collect(entry, machine, storage.tallies[index])
      if batches.refill(check, entry, machine) > 0 then
        batches.age_input(check, entry, machine, AGED)
      elseif machine.products_finished == entry.crafts then
        batches.verify_breeding(check, entry, machine, AGED, storage.tallies[index])
        storage.bred[index] = true
      end
    end
  end
end)

script.on_nth_tick(VERIFY_TICK, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(VERIFY_TICK, nil)
  for index, entry in ipairs(CASES) do
    if entry.breed then check(storage.bred[index], entry.recipe .. " did not finish its batches")
    else batches.verify(check, entry, storage.machines[index]) end
  end
  -- Goop taken from the fuel slot, the item burning now included, is goop burned.
  local chemosynthesis = storage.machines[#CASES]
  local burned = storage.fuel_loaded - chemosynthesis.get_fuel_inventory().get_item_count(GOOP)
  local made = chemosynthesis.get_output_inventory().get_item_count(GOOP)
  check(burned < made, "selected chemosynthesis burned " .. burned .. " goop for " .. made)
  check(burned > made / 2, "selected chemosynthesis burned only " .. burned .. " goop")
  storage.holders = {
    chest(storage.surface, 4, {[SELECTED] = 1}, SELECTED, {[SELECTED] = 0, [OVERGROWTH] = 1}),
    chest(storage.surface, 10, {[OVERGROWTH] = 1, [SELECTED] = 2}, OVERGROWTH, {[SELECTED] = 1, [OVERGROWTH] = 3}),
  }
end)

script.on_nth_tick(DEADLINE, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(DEADLINE, nil)
  for _, holder in ipairs(storage.holders) do
    for name, count in pairs(holder.expected) do
      local found = holder.inventory.get_item_count(name)
      check(found == count, holder.label .. " holds " .. found .. " " .. name .. ", expected " .. count)
    end
  end
  finish(event.tick)
end)
