-- Runs a Gleba line research scenario: checks that the research's recipes are locked
-- before it and open after it, runs each case in its own machine on cleared Gleba ground
-- without electricity, checks breeding cases from partly spoiled inputs as they finish,
-- then ages the listed stock in chests and checks that it spoils into culture sludge.
local research = require("__nullius-star__/scripts/research")
local batches = require("__nullius-star__/scenarios/gleba-batches")

local lines = {}
local OVERGROWTH = "nullius-overgrowth-strain"
local SLUDGE = "nullius-culture-sludge"
local NANO = "nullius-nanofabricator-1"
local SPOIL_TICKS, SPOIL_RUN = 30, 90
local AGED, REFILL_TICKS = 0.4, 60
local ROW_WIDTH, HOLDER_Y = 240, 24
lines.OVERGROWTH, lines.SLUDGE, lines.NANO = OVERGROWTH, SLUDGE, NANO

-- A one-batch case with exact declared outputs; nanofabricators run in nutrient mode, every
-- other machine as a bioreactor.
function lines.case(machine, recipe, items, fluids, out_items, out_fluids)
  return {machine = machine, mode = machine == NANO and "-nutrient" or "-bioreactor", recipe = "nullius-" .. recipe,
    items = items, fluids = fluids, out_items = out_items, out_fluids = out_fluids}
end

-- A probabilistic or age-checked case: its product, the input it ages, that input's share of
-- the product's age, the product amount, and capped and exact by-products per batch.
function lines.breed(machine, recipe, crafts, items, fluids, product)
  local entry = lines.case(machine, recipe, items, fluids)
  entry.crafts, entry.breed = crafts, product
  return entry
end

-- A bred origin: fresh stock by chance from an aged parent; the returned parents and dead
-- culture come back every batch.
function lines.bred(machine, recipe, crafts, items, fluids, strain, aged, returned)
  return lines.breed(machine, recipe .. "-breeding", crafts, items, fluids, {strain = strain, aged = aged,
    share = 0, amount = 1, caps = {[OVERGROWTH] = 1}, exact = returned})
end

function lines.with(base, extra)
  local result = {}
  for name, count in pairs(base) do result[name] = count end
  for name, count in pairs(extra or {}) do result[name] = count end
  return result
end

-- Appends the roles every line shares: propagation and selected propagation in the line's
-- machine, screening in its screener, and founding from a progenitor. Feed, selection and
-- founding are {items, fluids} pairs; share is the stock's weight in propagated stock's age
-- when the feed holds other lines' fresh stock, 1 when the feed does not spoil.
function lines.roles(cases, line)
  local stock, selected = "nullius-" .. line.name, "nullius-selected-" .. line.name
  local feed_items, feed_fluids = line.feed[1], line.feed[2]
  cases[#cases + 1] = lines.breed(line.machine, line.name .. "-propagation", 10, lines.with({[stock] = 1}, feed_items),
    feed_fluids, {strain = stock, aged = stock, share = line.share, amount = 3, caps = {[OVERGROWTH] = 1}})
  cases[#cases + 1] = lines.breed(line.screener, line.name .. "-screening", 50,
    lines.with({[stock] = 4}, line.selection[1]), line.selection[2],
    {strain = selected, aged = stock, amount = 1, caps = {[OVERGROWTH] = 1}, exact = {[SLUDGE] = 2}})
  cases[#cases + 1] = lines.breed(line.machine, "selected-" .. line.name .. "-propagation", 10,
    lines.with({[selected] = 1}, feed_items), feed_fluids,
    {strain = selected, aged = selected, share = line.share, amount = 3, caps = {[OVERGROWTH] = 1, [stock] = 1}})
  cases[#cases + 1] = lines.breed(line.machine, line.name .. "-founding", 1,
    lines.with({[stock .. "-progenitor"] = 1}, line.founding[1]), line.founding[2],
    {strain = stock, aged = stock .. "-progenitor", share = 0, amount = 4})
end

-- Appends an established line's evolved grade: screening its selected grade fifty times in
-- the line's screener, evolved propagation ten times in its machine, and the evolved harvest.
function lines.evolved(cases, line, harvest)
  local selected, evolved = "nullius-selected-" .. line.name, "nullius-evolved-" .. line.name
  cases[#cases + 1] = lines.breed(line.screener, "selected-" .. line.name .. "-screening", 50,
    lines.with({[selected] = 4}, line.selection[1]), line.selection[2],
    {strain = evolved, aged = selected, amount = 1, caps = {[OVERGROWTH] = 1}, exact = {[SLUDGE] = 2}})
  cases[#cases + 1] = lines.breed(line.machine, "evolved-" .. line.name .. "-propagation", 10,
    lines.with({[evolved] = 1}, line.feed[1]), line.feed[2],
    {strain = evolved, aged = evolved, share = line.share, amount = 3, caps = {[OVERGROWTH] = 1, [selected] = 1}})
  cases[#cases + 1] = harvest
end

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

-- Places a chest holding two of one item and ages them to the end of their spoil time.
local function chest(surface, x, name)
  local box = assert(surface.create_entity{name = "iron-chest", position = {x, HOLDER_Y}, force = "player"})
  local inventory = box.get_inventory(defines.inventory.chest)
  check(inventory.insert{name = name, count = 2} == 2, "chest refused " .. name)
  local stack = inventory.find_item_stack(name)
  if stack then stack.spoil_tick = game.tick + SPOIL_TICKS end
  return {name = name, inventory = inventory}
end

-- spec: case name, the research or list of researches, the research completed first, cases,
-- the items aged in chests, and the tick that ends the batches. The scenario ends SPOIL_RUN
-- ticks later.
function lines.run(spec)
  local cases, verify_tick = spec.cases, spec.verify_tick

  local function finish(tick)
    local failed = #storage.failures > 0
    helpers.write_file("factorio-tests/" .. spec.case .. ".json", helpers.table_to_json{
      schema = 1, case = spec.case, status = failed and "fail" or "pass", failure_count = #storage.failures,
      failures = storage.failures, assertions = storage.assertions, tick = tick,
      factorio_version = script.active_mods.base}, false)
    if failed then error(helpers.table_to_json(storage.failures)) end
  end

  script.on_init(function() storage.assertions, storage.failures = 0, {} end)

  script.on_nth_tick(1, function(event)
    if event.tick == 0 then return end
    script.on_nth_tick(1, nil)
    local force = game.forces.player
    for _, name in ipairs(spec.prerequisites) do research.complete_with_prerequisites(force.technologies[name]) end
    local unlocks = {}
    for _, name in ipairs(type(spec.research) == "table" and spec.research or {spec.research}) do
      local technology = force.technologies[name]
      for _, recipe in ipairs(batches.unlocks(technology)) do unlocks[#unlocks + 1] = {recipe, technology} end
    end
    for _, unlock in ipairs(unlocks) do
      check(not force.recipes[unlock[1]].enabled, unlock[1] .. " open before " .. unlock[2].name)
    end
    for _, unlock in ipairs(unlocks) do
      research.complete_with_prerequisites(unlock[2])
      check(force.recipes[unlock[1]].enabled, unlock[1] .. " locked at " .. unlock[2].name)
    end
    local planet = game.planets["nullius-gleba"]
    local surface = planet.surface or planet.create_surface()
    batches.prepare(surface, ROW_WIDTH)
    storage.surface, storage.machines, storage.done, storage.tallies = surface, {}, {}, {}
    for index, entry in ipairs(cases) do
      local machine = batches.start(check, surface, entry, index * 8)
      if entry.breed then
        batches.age_input(check, entry, machine, AGED)
        storage.tallies[index] = batches.tally()
      end
      storage.machines[index] = machine
    end
  end)

  -- Breeding batches outrun their slots and fluid boxes. Fresh refills merge into the aged
  -- stack, so it is aged again; each breeding case is checked when it finishes.
  script.on_nth_tick(REFILL_TICKS, function(event)
    if event.tick == 0 or not storage.machines or event.tick >= verify_tick then return end
    for index, entry in ipairs(cases) do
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

  script.on_nth_tick(verify_tick, function(event)
    if event.tick == 0 then return end
    script.on_nth_tick(verify_tick, nil)
    for index, entry in ipairs(cases) do
      if entry.breed then check(storage.done[index], entry.recipe .. " did not finish its batches")
      else batches.verify(check, entry, storage.machines[index]) end
    end
    storage.holders = {}
    for index, name in ipairs(spec.spoiling) do storage.holders[index] = chest(storage.surface, index * 4, name) end
  end)

  script.on_nth_tick(verify_tick + SPOIL_RUN, function(event)
    if event.tick == 0 then return end
    script.on_nth_tick(verify_tick + SPOIL_RUN, nil)
    for _, holder in ipairs(storage.holders) do
      check(holder.inventory.get_item_count(holder.name) == 0, holder.name .. " did not spoil")
      check(holder.inventory.get_item_count(SLUDGE) == 2, holder.name .. " did not spoil into culture sludge")
    end
    finish(event.tick)
  end)
end

return lines
