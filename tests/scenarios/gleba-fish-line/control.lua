-- given: Zoology 2 with its prerequisites; fresh algae, worms and fish seeded into their
-- propagation machines; declared infinity sources: goop, leach residue, sand and digestate in
-- supply chests, and carbon dioxide, ammonia, oxygen and water through infinity pipes. No
-- electricity on Gleba.
-- place: the living-stock core of the ichthyology plan in bioreactor mode on cleared Gleba
-- ground: three algae propagation hydro plants, two worm and three fish propagation flotation
-- cells, one fish oil harvest and three ichthyology pack cells; nutrient inserters; a feed belt
-- with algae on one lane and worms on the other, a fish belt, and a sink chest at each belt end.
-- connect: filter inserters put stock on the belts and overgrowth and digestate into waste
-- chests; the harvest's oil reaches the pack cells through one pipe; product gases, water and
-- amino acids drain into infinity pipes.
-- run: 31800 ticks, within the runner tick cap and before the inserters' goop spoils.
-- expect: the line makes packs, and no step refreshes its stock: at every window the mean age
-- of the algae, worms and fish is the time since seeding over their spoil time, so the whole line
-- spoils one stock lifetime after its seed. Each window records packs, living stock, stock that
-- reached the sinks and crafts per machine; each machine records its sampled statuses.
local research = require("__nullius-star__/scripts/research")
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local inventory_api = require("__nullius-star__/scenarios/inventory-api")

local CASE = "gleba-fish-line"
local GOOP, DIGESTATE = "nullius-nutrient-goop", "nullius-digestate"
local OVERGROWTH, SLUDGE = "nullius-overgrowth-strain", "nullius-culture-sludge"
local ALGAE, WORM, FISH, PACK = "nullius-algae", "nullius-worm", "nullius-fish", "nullius-ichthyology-pack"
local LIVING = {ALGAE, WORM, FISH}
local FEED_Y, FISH_Y, OIL_Y = 30.5, 23.5, 17.5
local SEED, INSERTER_GOOP, AGE_TOLERANCE = 4, 5, 0.002
local SAMPLE_TICKS, WINDOW_TICKS, END_TICK = 60, 3600, 31800
local NORTH, EAST, SOUTH, WEST = defines.direction.north, defines.direction.east,
  defines.direction.south, defines.direction.west

-- Each kind: base machine, recipe, the side of each belt it uses (-1 north, 1 south) with the
-- stock it returns there, its supply items, and the filter of its east inserter (nil: all).
local PROPAGATION_WASTE = {OVERGROWTH, DIGESTATE}
local KINDS = {
  algae = {machine = "nullius-hydro-plant-1", recipe = "nullius-algae-propagation", y = FEED_Y - 4,
    centers = {5.5, 15.5, 25.5}, belts = {{side = 1, stock = ALGAE}},
    supply = {GOOP, "nullius-leach-residue"}, waste = PROPAGATION_WASTE, seed = ALGAE,
    fluids = {in_ = {"nullius-carbon-dioxide", "nullius-ammonia"}, out = {"nullius-oxygen"}}},
  worm = {machine = "nullius-flotation-cell-1", recipe = "nullius-worm-propagation", y = FEED_Y + 3.5,
    centers = {6, 16}, belts = {{side = -1, stock = WORM}},
    supply = {GOOP, DIGESTATE, "nullius-sand"}, waste = PROPAGATION_WASTE, seed = WORM,
    fluids = {in_ = {"nullius-oxygen"}, out = {"nullius-carbon-dioxide"}}},
  fish = {machine = "nullius-flotation-cell-1", recipe = "nullius-fish-propagation", y = FEED_Y - 3.5,
    centers = {36, 46, 56}, belts = {{side = 1}, {side = -1, stock = FISH}},
    supply = {GOOP}, waste = PROPAGATION_WASTE, seed = FISH,
    fluids = {in_ = {"nullius-oxygen", "nullius-water"}, out = {"nullius-carbon-dioxide", "nullius-water"}}},
  harvest = {machine = "nullius-flotation-cell-1", recipe = "nullius-fish-oil-harvest", y = FISH_Y - 3.5,
    centers = {66}, belts = {{side = 1}}, supply = {GOOP}, waste = {DIGESTATE},
    fluids = {in_ = {}, out = {"nullius-amino-acids"}}},
  pack = {machine = "nullius-flotation-cell-1", recipe = "nullius-ichthyology-pack", y = FISH_Y - 3.5,
    centers = {76, 86, 96}, direction = SOUTH, belts = {{side = 1}}, supply = {GOOP},
    fluids = {in_ = {}, out = {}}},
}
local ORDER = {"algae", "worm", "fish", "harvest", "pack"}

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

local function create(name, position, direction)
  return assert(storage.surface.create_entity{name = name, position = position, direction = direction,
    force = "player"}, "failed to place " .. name)
end

-- Places the electric entity and switches it to its Gleba mode, as a player build does.
local function gleba_mode(name, mode, position, direction)
  local placed = create(name, position, direction)
  local at = placed.position
  check(remote.call("nullius-test-transitions", "execute", placed), "no Gleba mode for " .. name)
  local entity = assert(storage.surface.find_entity(name .. mode, at), "missing " .. name .. mode)
  check(entity.direction == (direction or NORTH), name .. mode .. " lost its direction")
  return entity
end

-- A nutrient inserter with its own goop; direction names the side it picks up from.
local function inserter(x, y, direction, filters)
  local entity = gleba_mode(filters and "bob-turbo-inserter" or "inserter", "-nutrient", {x, y}, direction)
  check(entity.get_fuel_inventory().insert{name = GOOP, count = INSERTER_GOOP} == INSERTER_GOOP,
    entity.name .. " refused goop")
  if filters then
    entity.use_filters = true
    for index, name in ipairs(filters) do entity.set_filter(index, name) end
  end
  storage.inserters[#storage.inserters + 1] = entity
  return entity
end

local function opposite(direction) return (direction + 8) % 16 end
local function side_direction(side) return side < 0 and NORTH or SOUTH end

-- The target position of the machine port that carries the fluid in the given direction.
local function port(machine, fluid, wanted)
  for index = 1, fluid_api.count(machine) do
    local filter = fluid_api.filter(machine, index)
    if filter and filter.name == fluid and fluid_api.prototype(machine, index).production_type == wanted then
      return assert(fluid_api.connections(machine, index)[1], machine.name .. " has no port for " .. fluid)
        .target_position
    end
  end
  error(machine.name .. " has no " .. wanted .. " port for " .. fluid)
end

local function infinity_pipe(machine, fluid, wanted)
  local target = port(machine, fluid, wanted)
  local pipe = create("infinity-pipe", target)
  pipe.set_infinity_pipe_filter{name = fluid, percentage = wanted == "input" and 1 or 0,
    mode = wanted == "input" and "at-least" or "exactly", temperature = prototypes.fluid[fluid].default_temperature}
end

local function supply_chest(position, items)
  local chest = create("infinity-chest", position)
  for index, name in ipairs(items) do
    chest.set_infinity_container_filter(index, {name = name, count = 20, mode = "exactly"})
  end
end

-- Builds one machine with its belt inserters, supply on the west and waste or output on the east.
local function build(kind, cx)
  local machine = gleba_mode(kind.machine, "-bioreactor", {cx, kind.y}, kind.direction)
  machine.set_recipe(kind.recipe)
  check(machine.get_recipe() and machine.get_recipe().name == kind.recipe, machine.name .. " refused " .. kind.recipe)
  local half = machine.prototype.tile_width / 2
  local row, lane = half + 0.5, half - 0.5
  for _, belt in ipairs(kind.belts) do
    local y, toward = kind.y + belt.side * row, side_direction(belt.side)
    if belt.stock then
      -- Stock leaves upstream of the intake, so a machine refills itself before later ones.
      inserter(cx - lane, y, opposite(toward), {belt.stock})
      inserter(cx + lane, y, toward)
    else
      inserter(cx - lane, kind.y + belt.side * row, toward)
    end
  end
  inserter(cx - row, kind.y + lane, WEST)
  supply_chest({cx - row - 1, kind.y + lane}, kind.supply)
  inserter(cx + row, kind.y - lane, WEST, kind.waste)
  local east = create("iron-chest", {cx + row + 1, kind.y - lane})
  for _, fluid in ipairs(kind.fluids.in_) do infinity_pipe(machine, fluid, "input") end
  for _, fluid in ipairs(kind.fluids.out) do infinity_pipe(machine, fluid, "output") end
  if kind.seed then
    local input = machine.get_inventory(inventory_api.crafting_input)
    check(input.insert{name = kind.seed, count = SEED} == SEED, machine.name .. " refused seed " .. kind.seed)
  end
  return machine, east
end

-- An east-running belt from x0 to x1 that ends in a turbo inserter and a large sink chest.
local function belt(y, x0, x1)
  for x = x0, x1 do create("transport-belt", {x + 0.5, y}, EAST) end
  inserter(x1 + 1.5, y, WEST, {ALGAE, WORM, FISH, SLUDGE, OVERGROWTH})
  return create("nullius-large-chest-1", {x1 + 3, y + 0.5})
end

local function prepare()
  local planet = game.planets["nullius-gleba"]
  local surface = planet.surface or planet.create_surface()
  storage.surface = surface
  surface.request_to_generate_chunks({55, 25}, 3)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{-2, 10}, {110, 42}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = -2, 110 do for y = 10, 42 do tiles[#tiles + 1] = {name = "highland-dark-rock", position = {x, y}} end end
  surface.set_tiles(tiles)

  storage.inserters, storage.machines, storage.outputs = {}, {}, {}
  for _, name in ipairs(ORDER) do
    local kind = KINDS[name]
    for index, cx in ipairs(kind.centers) do
      local machine, east = build(kind, cx)
      storage.machines[#storage.machines + 1] = {name = name .. "-" .. index, entity = machine, statuses = {}}
      if name == "pack" then storage.outputs[#storage.outputs + 1] = east end
    end
  end
  -- One oil pipe joins the harvest's oil port to each pack cell's oil port.
  local harvest = storage.machines[#storage.machines - 3].entity
  local from = port(harvest, "nullius-oil", "output")
  check(from.y == OIL_Y, "harvest oil port is off the oil pipe row")
  local last = from.x
  for index = #storage.machines - 2, #storage.machines do
    local to = port(storage.machines[index].entity, "nullius-oil", "input")
    check(to.y == OIL_Y, "pack oil port is off the oil pipe row")
    last = math.max(last, to.x)
  end
  for x = from.x, last do create("pipe", {x, OIL_Y}) end
  storage.sinks = {feed = belt(FEED_Y, 0, 59), fish = belt(FISH_Y, 33, 99)}
  storage.windows, storage.seed_tick = {}, game.tick
end

local STATUS = {}
for name, value in pairs(defines.entity_status) do STATUS[value] = name end

local function add(census, stack)
  if not stack.valid_for_read then return end
  local entry = census[stack.name]
  if not entry then return end
  entry.count = entry.count + stack.count
  if stack.spoil_percent then entry.age = entry.age + stack.count * stack.spoil_percent end
end

local function add_inventory(census, inventory)
  if not inventory then return end
  for index = 1, #inventory do add(census, inventory[index]) end
end

-- Living stock, sludge and overgrowth everywhere in the line: belts, inserter hands, machines
-- and chests.
local function census()
  local result = {}
  for _, name in ipairs(LIVING) do result[name] = {count = 0, age = 0} end
  result[SLUDGE], result[OVERGROWTH] = {count = 0, age = 0}, {count = 0, age = 0}
  for _, e in pairs(storage.surface.find_entities_filtered{area = {{-2, 10}, {110, 42}}}) do
    if e.type == "transport-belt" then
      for line = 1, e.get_max_transport_line_index() do
        local contents = e.get_transport_line(line)
        for index = 1, #contents do add(result, contents[index]) end
      end
    elseif e.type == "inserter" then
      add(result, e.held_stack)
    elseif e.type == "assembling-machine" then
      add_inventory(result, e.get_inventory(inventory_api.crafting_input))
      add_inventory(result, e.get_output_inventory())
    elseif e.type == "container" then
      add_inventory(result, e.get_inventory(defines.inventory.chest))
    end
  end
  for _, entry in pairs(result) do
    entry.age = entry.count > 0 and entry.age / entry.count or 0
  end
  return result
end

local function packs()
  local total = 0
  for _, chest in ipairs(storage.outputs) do total = total + chest.get_item_count(PACK) end
  return total
end

local function sunk()
  local result = {}
  for name, chest in pairs(storage.sinks) do
    local contents = {}
    for _, item in ipairs(chest.get_inventory(defines.inventory.chest).get_contents()) do
      contents[item.name] = (contents[item.name] or 0) + item.count
    end
    result[name] = contents
  end
  return result
end

local function finish(tick)
  local failed = #storage.failures > 0
  local machines = {}
  for _, machine in ipairs(storage.machines) do
    machines[machine.name] = {recipe = machine.entity.get_recipe().name, position = machine.entity.position,
      statuses = machine.statuses, products_finished = machine.entity.products_finished}
  end
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = failed and "fail" or "pass", failure_count = #storage.failures,
    failures = storage.failures, assertions = storage.assertions, tick = tick,
    factorio_version = script.active_mods.base,
    observations = {sample_ticks = SAMPLE_TICKS, windows = storage.windows, machines = machines}}, false)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local force = game.forces.player
  research.complete_with_prerequisites(force.technologies["nullius-zoology-2"])
  for _, name in ipairs(ORDER) do
    check(force.recipes[KINDS[name].recipe].enabled, KINDS[name].recipe .. " locked at Zoology 2")
  end
  prepare()
end)

script.on_nth_tick(SAMPLE_TICKS, function(event)
  if event.tick == 0 or not storage.machines then return end
  for _, machine in ipairs(storage.machines) do
    local name = STATUS[machine.entity.status] or tostring(machine.entity.status)
    machine.statuses[name] = (machine.statuses[name] or 0) + 1
  end
end)

script.on_nth_tick(WINDOW_TICKS, function(event)
  if event.tick == 0 or not storage.machines then return end
  local finished = {}
  for _, machine in ipairs(storage.machines) do finished[machine.name] = machine.entity.products_finished end
  local stock = census()
  for _, name in ipairs(LIVING) do
    local expected = (event.tick - storage.seed_tick) / prototypes.item[name].get_spoil_ticks()
    check(stock[name].count > 0 and math.abs(stock[name].age - expected) < AGE_TOLERANCE,
      string.format("%s at tick %d: %d alive at age %.4f, expected %.4f", name, event.tick, stock[name].count,
        stock[name].age, expected))
  end
  storage.windows[#storage.windows + 1] = {tick = event.tick, packs = packs(), stock = stock, sunk = sunk(),
    products_finished = finished}
end)

script.on_nth_tick(END_TICK, function(event)
  if event.tick == 0 then return end
  local windows = storage.windows
  check(windows[#windows].packs > 0, "the line made no ichthyology packs")
  finish(event.tick)
end)
