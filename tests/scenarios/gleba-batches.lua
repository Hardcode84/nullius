-- Gleba-mode batches per case on cleared Gleba ground, without electricity.
-- A case names its machine, Gleba mode, recipe, item and fluid inputs, and expected item
-- and fluid outputs; an optional crafts count loads that many batches. An input slot or
-- fluid box holds at least one batch; refill tops it up to what the unstarted batches still
-- need. A breeding case also names its bred strain and the input it ages.
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local inventory_api = require("__nullius-star__/scenarios/inventory-api")

local batches = {}
local GOOP = "nullius-nutrient-goop"
local ROW_HEIGHT = 30

-- Clears a row of Gleba ground from x 0 to width.
function batches.prepare(surface, width)
  surface.request_to_generate_chunks({width / 2, ROW_HEIGHT / 2}, math.ceil(width / 64) + 1)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{0, 0}, {width, ROW_HEIGHT}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = 0, width do
    for y = 0, ROW_HEIGHT do tiles[#tiles + 1] = {name = "highland-dark-rock", position = {x, y}} end
  end
  surface.set_tiles(tiles)
end

-- Sets one recipe input box to the declared fluid for the batches not yet started, as far as
-- the box holds; the recipe filter names the box.
local function fill(check, machine, name, amount, crafts, started)
  for index = 1, fluid_api.count(machine) do
    local filter = fluid_api.filter(machine, index)
    if filter and filter.name == name and fluid_api.prototype(machine, index).production_type == "input" then
      local capacity = fluid_api.capacity(machine, index)
      check(capacity >= amount, machine.name .. " " .. name .. " box too small")
      local need = math.min(capacity, (crafts - started) * amount)
      fluid_api.set(machine, index, need > 0 and {name = name, amount = need} or nil)
      return
    end
  end
  check(false, machine.name .. " has no " .. name .. " input box")
end

local function build(check, surface, case, position)
  local entity = assert(surface.create_entity{name = case.machine, position = position, force = "player"})
  local placed = entity.position
  check(remote.call("nullius-test-transitions", "execute", entity), "no Gleba mode for " .. case.machine)
  local machine = assert(surface.find_entity(case.machine .. case.mode, placed),
    "missing " .. case.machine .. case.mode)
  machine.set_recipe(case.recipe)
  return machine
end

-- Goop for the batches at full power, and one more for the partly burnt last item.
local function batch_fuel(machine, crafts)
  local ticks = crafts * machine.get_recipe().energy / machine.crafting_speed * 60
  local energy = machine.prototype.get_max_energy_usage(machine.quality) * ticks
  return math.ceil(energy / prototypes.item[GOOP].fuel_value) + 1
end

-- Builds the case's machine at x on the cleared row and loads one batch and its fuel.
function batches.start(check, surface, case, x)
  local machine = build(check, surface, case, {x, 10})
  check(machine.get_recipe() and machine.get_recipe().name == case.recipe, machine.name .. " refused " .. case.recipe)
  batches.refill(check, case, machine)
  return machine
end

-- Tops the fuel and inputs of a case up to what its unstarted batches still need, as far as
-- the slots hold, empties its digestate, and returns how many batches have not started.
function batches.refill(check, case, machine)
  local crafts = case.crafts or 1
  local started = machine.products_finished + (machine.is_crafting() and 1 or 0)
  local fuel, fuel_need = machine.get_fuel_inventory(), batch_fuel(machine, crafts - started)
  -- Long runs fill the burnt-result slot with digestate, which would stop the machine.
  machine.get_burnt_result_inventory().clear()
  local fuel_missing = fuel_need - fuel.get_item_count(GOOP)
  if fuel_missing > 0 then fuel.insert{name = GOOP, count = fuel_missing} end
  check(fuel.get_item_count(GOOP) >= math.min(fuel_need, batch_fuel(machine, 1)), machine.name .. " refused its goop")
  local input = machine.get_inventory(inventory_api.crafting_input)
  for name, count in pairs(case.items) do
    local need = (crafts - started) * count
    local missing = need - input.get_item_count(name)
    if missing > 0 then input.insert{name = name, count = missing} end
    check(input.get_item_count(name) >= math.min(need, count), machine.name .. " refused " .. name)
  end
  for name, amount in pairs(case.fluids) do fill(check, machine, name, amount, crafts, started) end
  return crafts - started
end

-- Sets a breeding case's aged input to the declared spoilage.
function batches.age_input(check, case, machine, spoiled)
  local stack = machine.get_inventory(inventory_api.crafting_input).find_item_stack(case.breed.aged)
  check(stack ~= nil, case.recipe .. " has no " .. case.breed.aged .. " to age")
  if stack then stack.spoil_percent = spoiled end
end

-- Checks a breeding case: every batch finished; the bred strain came at least once and only in
-- whole product amounts; each by-product at most its per-batch cap; the strain fresher than
-- its aged input for an origin, otherwise at least as spoiled.
function batches.verify_breeding(check, case, machine, spoiled)
  local crafts, breed = case.crafts, case.breed
  check(machine.products_finished == crafts, case.recipe .. " finished " .. machine.products_finished .. " batches")
  local output = machine.get_output_inventory()
  local strains = output.get_item_count(breed.strain)
  check(strains > 0 and strains % breed.amount == 0 and strains <= crafts * breed.amount,
    case.recipe .. " made " .. strains .. " " .. breed.strain)
  for name, cap in pairs(breed.caps) do
    local made = output.get_item_count(name)
    check(made % cap == 0 and made <= crafts * cap, case.recipe .. " made " .. made .. " " .. name)
  end
  local stack = output.find_item_stack(breed.strain)
  if not stack then return end
  if breed.fresh then
    check(stack.spoil_percent < spoiled, case.recipe .. " strain is " .. stack.spoil_percent .. " spoiled")
  else
    check(stack.spoil_percent >= spoiled, case.recipe .. " strain is only " .. stack.spoil_percent .. " spoiled")
  end
end

-- Checks that the machine finished exactly one batch with the expected outputs.
function batches.verify(check, case, machine)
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

return batches
