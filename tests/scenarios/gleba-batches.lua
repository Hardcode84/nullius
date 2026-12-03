-- One Gleba-mode batch per case on cleared Gleba ground, without electricity.
-- A case names its machine, Gleba mode, recipe, item and fluid inputs, and expected item
-- and fluid outputs. A blueprint case builds the Gleba mode from a ghost that carries
-- its recipe, as a player would; script set_recipe skips recipe surface conditions.
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local inventory_api = require("__nullius-star__/scenarios/inventory-api")

local batches = {}
local GOOP = "nullius-nutrient-goop"
local ROW_HEIGHT = 30

-- Clears a row of ground from x 0 to width, Gleba rock unless another tile is named.
function batches.prepare(surface, width, tile)
  surface.request_to_generate_chunks({width / 2, ROW_HEIGHT / 2}, math.ceil(width / 64) + 1)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{0, 0}, {width, ROW_HEIGHT}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = 0, width do
    for y = 0, ROW_HEIGHT do tiles[#tiles + 1] = {name = tile or "highland-dark-rock", position = {x, y}} end
  end
  surface.set_tiles(tiles)
end

-- Sets one recipe input box to the declared fluid; the recipe filter names the box.
local function fill(check, machine, name, amount)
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

local function build(check, surface, case, position)
  if case.blueprint then
    local ghost = assert(surface.create_entity{name = "entity-ghost", inner_name = case.machine .. case.mode,
      position = position, force = "player", recipe = case.recipe})
    local _, built = ghost.revive()
    return assert(built, "could not build " .. case.machine .. case.mode)
  end
  local entity = assert(surface.create_entity{name = case.machine, position = position, force = "player"})
  local placed = entity.position
  check(remote.call("nullius-test-transitions", "execute", entity), "no Gleba mode for " .. case.machine)
  local machine = assert(surface.find_entity(case.machine .. case.mode, placed),
    "missing " .. case.machine .. case.mode)
  machine.set_recipe(case.recipe)
  return machine
end

-- Builds the case's machine at x on the cleared row and loads one batch and its fuel.
function batches.start(check, surface, case, x)
  local machine = build(check, surface, case, {x, 10})
  check(machine.get_recipe() and machine.get_recipe().name == case.recipe, machine.name .. " refused " .. case.recipe)
  machine.get_fuel_inventory().insert{name = GOOP, count = 5}
  local input = machine.get_inventory(inventory_api.crafting_input)
  for name, count in pairs(case.items) do
    check(input.insert{name = name, count = count} == count, machine.name .. " refused " .. name)
  end
  for name, amount in pairs(case.fluids) do fill(check, machine, name, amount) end
  return machine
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
