-- given: Strain Isolation and Nutrient Technology with their prerequisites; declared goop, wild
--   culture, strains, ferric concentrate, iron sulfide, gypsum, digestate, crushed ferric rock,
--   sulfur, glass, overgrowth strain and the fluids each recipe takes; gleba-strain-isolation.args
--   proves every unlocked recipe closes on Gleba without electricity.
-- place: flotation cell, chemical plant and hydro plant bioreactors and a nutrient furnace on
--   cleared Gleba ground; then chests, a belt, a character, a car and loose ground holding
--   overgrowth strain beside living and non-living items, and a chest holding one strain.
-- act: run ten batches of each enrichment from half-spoiled wild culture and of each
--   propagation from a half-spoiled strain, and one batch of every other Strain Isolation
--   recipe; then age every declared overgrowth strain and strain, and the overgrowth left in
--   an enrichment machine, to the end of its spoil time.
-- run: 9800 ticks of batches, refilling breeding fluids every second, then 90 ticks of
--   spoilage.
-- expect: enrichment and propagation give their strain and overgrowth strain only in whole
--   product amounts and at least one strain; enriched strain is fresh, propagated strain at
--   least as spoiled as its parent. The strain recipes and the strain panel give their declared
--   outputs; sterilization, the only recipe that accepts overgrowth strain, leaves nothing.
--   A spoiled strain becomes overgrowth strain. A spoiled overgrowth strain in a chest or on a
--   belt adds one copy and turns one wild or domesticated culture there into overgrowth
--   strain, never a non-living item; a full chest stops growth; in a character, a car, a
--   machine or on the ground it stays single.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")
local CASE = "gleba-strain-isolation"
local GOOP = "nullius-nutrient-goop"
local WILD, DOMESTICATED = "nullius-wild-culture", "nullius-domesticated-culture"
local OVERGROWTH = "nullius-overgrowth-strain"
local SO, IR, SR = "nullius-sulfur-oxidizer", "nullius-iron-reducer", "nullius-sulfate-reducer"
local PP, MG = "nullius-purple-phototroph", "nullius-methanogen"
local VERIFY_TICK, SPOIL_TICKS = 9800, 30
-- Breeding batches: enough crafts that every success chance shows, from inputs this spoiled.
local BREEDING_CRAFTS, AGED, REFILL_TICKS = 10, 0.5, 60
local STRAIN_AMOUNT = 3
local DEADLINE = VERIFY_TICK + 90
local ROW_WIDTH, HOLDER_Y = 160, 24

local FC, CP, HP = "nullius-flotation-cell-1", "nullius-chemical-plant-1", "nullius-hydro-plant-1"
local function case(machine, recipe, items, fluids, out_items, out_fluids)
  local mode = machine == "nullius-small-furnace-1" and "-nutrient" or "-bioreactor"
  return {machine = machine, mode = mode, recipe = "nullius-" .. recipe, items = items, fluids = fluids,
    out_items = out_items, out_fluids = out_fluids}
end
-- Enrichment starts from spoiled wild culture and must give fresh strain; propagation starts
-- from a spoiled strain and must pass its age on.
local function breed(machine, recipe, items, fluids, strain, enrichment)
  local entry = case(machine, recipe, items, fluids)
  entry.crafts = BREEDING_CRAFTS
  entry.breed = {strain = strain, aged = enrichment and WILD or strain, fresh = enrichment}
  return entry
end
local CASES = {
  breed(FC, "sulfur-oxidizer-enrichment", {[WILD] = 4, ["nullius-iron-sulfide"] = 2}, {["nullius-water"] = 20},
    SO, true),
  breed(FC, "sulfur-oxidizer-propagation", {[SO] = 1, ["nullius-iron-sulfide"] = 1}, {["nullius-water"] = 10}, SO),
  breed(FC, "iron-reducer-enrichment", {[WILD] = 4, ["nullius-ferric-concentrate"] = 2, [GOOP] = 1}, {}, IR, true),
  breed(FC, "iron-reducer-propagation", {[IR] = 1, ["nullius-ferric-concentrate"] = 1, ["nullius-digestate"] = 2},
    {}, IR),
  breed(FC, "sulfate-reducer-enrichment", {[WILD] = 4, ["nullius-gypsum"] = 2, [GOOP] = 1}, {}, SR, true),
  breed(FC, "sulfate-reducer-propagation", {[SR] = 1, ["nullius-gypsum"] = 1, ["nullius-digestate"] = 2}, {}, SR),
  breed(HP, "purple-phototroph-enrichment", {[WILD] = 4},
    {["nullius-hydrogen-sulfide"] = 20, ["nullius-carbon-dioxide"] = 20}, PP, true),
  breed(HP, "purple-phototroph-propagation", {[PP] = 1},
    {["nullius-hydrogen-sulfide"] = 10, ["nullius-carbon-dioxide"] = 10}, PP),
  breed(FC, "methanogen-enrichment", {[WILD] = 4}, {["nullius-hydrogen"] = 40, ["nullius-carbon-dioxide"] = 10},
    MG, true),
  breed(FC, "methanogen-propagation", {[MG] = 1}, {["nullius-hydrogen"] = 40, ["nullius-carbon-dioxide"] = 10}, MG),
  case(CP, "enriched-chemosynthesis", {["nullius-crushed-gleba-rock"] = 4, [SO] = 1}, {}, {[GOOP] = 3}, {}),
  case(FC, "aerobic-sulfur-oxidation", {["sulfur"] = 1, [SO] = 1},
    {["nullius-oxygen"] = 30, ["nullius-water"] = 20}, {}, {["nullius-acid-sulfuric"] = 40}),
  case(FC, "iron-biomineralization", {["nullius-ferric-concentrate"] = 4, [GOOP] = 1, [IR] = 1}, {},
    {["nullius-iron-oxide"] = 3}, {["nullius-carbon-dioxide"] = 10}),
  case(CP, "sulfate-reduction", {["nullius-gypsum"] = 4, [GOOP] = 2, [SR] = 1}, {},
    {["nullius-limestone"] = 4}, {["nullius-hydrogen-sulfide"] = 40, ["nullius-water"] = 20}),
  case(HP, "phototroph-goop", {[PP] = 1}, {["nullius-carbon-dioxide"] = 40, ["nullius-hydrogen-sulfide"] = 40},
    {[GOOP] = 3, ["sulfur"] = 1}, {}),
  case(CP, "methanogenesis", {[MG] = 1}, {["nullius-hydrogen"] = 80, ["nullius-carbon-dioxide"] = 20},
    {}, {["nullius-methane"] = 20, ["nullius-water"] = 40}),
  case(FC, "strain-microbiology", {[SO] = 1, [IR] = 1, [SR] = 1, [PP] = 1, [MG] = 1, ["nullius-glass"] = 1}, {},
    {["nullius-microbiology-pack"] = 3}, {}),
  case("nullius-small-furnace-1", "overgrowth-sterilization", {[OVERGROWTH] = 1}, {}, {}, {}),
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

local function verify_breeding(entry, machine)
  local crafts, strain = entry.crafts, entry.breed.strain
  check(machine.products_finished == crafts, entry.recipe .. " finished " .. machine.products_finished .. " batches")
  local output = machine.get_output_inventory()
  local strains, overgrowth = output.get_item_count(strain), output.get_item_count(OVERGROWTH)
  check(strains > 0 and strains % STRAIN_AMOUNT == 0 and strains <= crafts * STRAIN_AMOUNT,
    entry.recipe .. " made " .. strains .. " " .. strain)
  check(overgrowth <= crafts, entry.recipe .. " made " .. overgrowth .. " overgrowth strain")
  local stack = output.find_item_stack(strain)
  if not stack then return end
  if entry.breed.fresh then
    check(stack.spoil_percent < AGED, entry.recipe .. " strain is " .. stack.spoil_percent .. " spoiled")
  else
    check(stack.spoil_percent >= AGED, entry.recipe .. " strain is only " .. stack.spoil_percent .. " spoiled")
  end
end

local function belt_count(belt, name)
  local count = 0
  for index = 1, belt.get_max_transport_line_index() do
    count = count + belt.get_transport_line(index).get_item_count(name)
  end
  return count
end

-- Each holder is plain data, since storage cannot keep functions: an inventory, a belt or a
-- ground position, and the counts it must end with.
local function holder_count(holder, name)
  if holder.inventory then return holder.inventory.get_item_count(name) end
  if holder.belt then return belt_count(holder.belt, name) end
  local count = 0
  for _, item in pairs(storage.surface.find_entities_filtered{name = "item-on-ground", position = holder.ground,
      radius = 4}) do
    if item.stack.name == name then count = count + item.stack.count end
  end
  return count
end

local function place_holders(surface)
  local holders = {}
  local function chest(x, items, expected, bar)
    local entity = assert(surface.create_entity{name = "iron-chest", position = {x, HOLDER_Y}, force = "player"})
    local inventory = entity.get_inventory(defines.inventory.chest)
    if bar then inventory.set_bar(bar) end
    for _, stack in ipairs(items) do
      check(inventory.insert(stack) == stack.count, "chest at " .. x .. " refused " .. stack.name)
    end
    age(OVERGROWTH, inventory.find_item_stack(OVERGROWTH))
    holders[#holders + 1] = {label = "chest at " .. x, inventory = inventory, expected = expected}
    return inventory
  end
  chest(4, {{name = OVERGROWTH, count = 1}, {name = WILD, count = 1}, {name = DOMESTICATED, count = 3},
    {name = "nullius-iron-plate", count = 5}},
    {[OVERGROWTH] = 3, [WILD] = 0, [DOMESTICATED] = 3, ["nullius-iron-plate"] = 5})
  chest(10, {{name = OVERGROWTH, count = 1}, {name = DOMESTICATED, count = 3}},
    {[OVERGROWTH] = 3, [DOMESTICATED] = 2})
  -- Two slots: a full overgrowth stack and one wild culture. The spoiled stack converts the
  -- culture, then grows only into the room that leaves.
  chest(16, {{name = OVERGROWTH, count = 100}, {name = WILD, count = 1}}, {[OVERGROWTH] = 200, [WILD] = 0}, 3)
  holders[#holders].full = true
  -- A line nobody reseeds degenerates: the strain spoils into overgrowth strain.
  local line_end = assert(surface.create_entity{name = "iron-chest", position = {48, HOLDER_Y}, force = "player"})
  local line_stock = line_end.get_inventory(defines.inventory.chest)
  check(line_stock.insert{name = SO, count = 1} == 1, "chest refused the strain")
  age(SO, line_stock.find_item_stack(SO))
  holders[#holders + 1] = {label = "strain chest", inventory = line_stock, expected = {[SO] = 0, [OVERGROWTH] = 1}}

  local belt = assert(surface.create_entity{name = "transport-belt", position = {22, HOLDER_Y}, force = "player"})
  local line = belt.get_transport_line(1)
  -- Growth enters at the back of a lane, so both stacks start ahead of it.
  check(line.insert_at(0.9, {name = OVERGROWTH, count = 1}) and line.insert_at(0.6, {name = WILD, count = 1}),
    "belt refused its items")
  for position = 1, #line do
    if line[position].name == OVERGROWTH then age(OVERGROWTH, line[position]) end
  end
  holders[#holders + 1] = {label = "belt", belt = belt, expected = {[OVERGROWTH] = 3, [WILD] = 0}}

  local character = assert(surface.create_entity{name = "character", position = {28, HOLDER_Y}, force = "player"})
  local body = character.get_main_inventory()
  check(body.insert{name = OVERGROWTH, count = 1} == 1 and body.insert{name = WILD, count = 1} == 1,
    "character refused its items")
  age(OVERGROWTH, body.find_item_stack(OVERGROWTH))
  holders[#holders + 1] = {label = "character", inventory = body, expected = {[OVERGROWTH] = 1, [WILD] = 1}}

  local car = assert(surface.create_entity{name = "nullius-car-1", position = {34, HOLDER_Y}, force = "player"})
  local trunk = car.get_inventory(defines.inventory.car_trunk)
  check(trunk.insert{name = OVERGROWTH, count = 1} == 1 and trunk.insert{name = WILD, count = 1} == 1,
    "car refused its items")
  age(OVERGROWTH, trunk.find_item_stack(OVERGROWTH))
  holders[#holders + 1] = {label = "car", inventory = trunk, expected = {[OVERGROWTH] = 1, [WILD] = 1}}

  local ground = {42, HOLDER_Y}
  local spilled = surface.spill_item_stack{position = ground, stack = {name = OVERGROWTH, count = 1}}
  check(#spilled == 1, "spilled " .. #spilled .. " ground items")
  age(OVERGROWTH, spilled[1] and spilled[1].stack)
  holders[#holders + 1] = {label = "ground", ground = ground, expected = {[OVERGROWTH] = 1}}
  return holders
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local force = game.forces.player
  research.complete_with_prerequisites(force.technologies["nullius-strain-isolation"])
  research.complete_with_prerequisites(force.technologies["nullius-nutrient-technology"])
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  batches.prepare(surface, ROW_WIDTH)
  storage.surface, storage.machines = surface, {}
  for index, entry in ipairs(CASES) do
    check(force.recipes[entry.recipe].enabled, entry.recipe .. " locked at Strain Isolation")
    local machine = batches.start(check, surface, entry, index * 8)
    if entry.breed then
      local stack = machine.get_inventory(defines.inventory.crafter_input).find_item_stack(entry.breed.aged)
      check(stack ~= nil, entry.recipe .. " has no " .. entry.breed.aged .. " to age")
      if stack then stack.spoil_percent = AGED end
    end
    storage.machines[index] = machine
  end
end)

-- Breeding batches outrun their fluid boxes; top them up between batches.
script.on_nth_tick(REFILL_TICKS, function(event)
  if event.tick == 0 or not storage.machines or event.tick >= VERIFY_TICK then return end
  for index, entry in ipairs(CASES) do
    if entry.crafts then batches.refill(check, entry, storage.machines[index]) end
  end
end)

script.on_nth_tick(VERIFY_TICK, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(VERIFY_TICK, nil)
  for index, entry in ipairs(CASES) do
    if entry.breed then verify_breeding(entry, storage.machines[index])
    else batches.verify(check, entry, storage.machines[index]) end
  end
  -- Only sterilization accepts the overgrowth strain, and it has no product.
  local consumers = prototypes.get_recipe_filtered{{filter = "has-ingredient-item",
    elem_filters = {{filter = "name", name = OVERGROWTH}}}}
  local names = {}
  for name in pairs(consumers) do names[#names + 1] = name end
  check(#names == 1 and consumers["nullius-overgrowth-sterilization"] ~= nil,
    "overgrowth consumers: " .. table.concat(names, ", "))
  check(#prototypes.recipe["nullius-overgrowth-sterilization"].products == 0, "sterilization has a product")
  local sterilizer = storage.machines[#CASES]
  check(sterilizer.get_inventory(defines.inventory.crafter_input).is_empty(), "sterilization left its input")
  -- The first enrichment keeps its overgrowth strain in the machine output.
  local output = storage.machines[1].get_output_inventory()
  storage.enricher_output, storage.enricher_overgrowth = output, output.get_item_count(OVERGROWTH)
  check(storage.enricher_overgrowth > 0, "the first enrichment gave no overgrowth strain")
  age(OVERGROWTH, output.find_item_stack(OVERGROWTH))
  storage.holders = place_holders(storage.surface)
end)

script.on_nth_tick(DEADLINE, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(DEADLINE, nil)
  check(storage.enricher_output.get_item_count(OVERGROWTH) == storage.enricher_overgrowth,
    "machine output holds " .. storage.enricher_output.get_item_count(OVERGROWTH) .. " overgrowth strain, expected "
    .. storage.enricher_overgrowth)
  for _, holder in ipairs(storage.holders) do
    for name, count in pairs(holder.expected) do
      local found = holder_count(holder, name)
      check(found == count, holder.label .. " holds " .. found .. " " .. name .. ", expected " .. count)
    end
    if holder.full then check(holder.inventory.is_full(), holder.label .. " is not full") end
  end
  finish(event.tick)
end)
