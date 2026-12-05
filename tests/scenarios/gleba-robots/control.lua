-- given: Gleba Robotics with its prerequisites; a declared robot speed bonus of 4; 100 Gleba
--   logistic and 20 Gleba construction robots; 20 idle Gleba logistic robots; iron plates, one
--   Hangar 2 item and a constant combinator.
-- place: Hangar 2s built through the build event on cleared Gleba ground, a supply chest, a
--   demand chest for all plates, a storage chest with the Hangar 2 item, and a Hangar 2 ghost
--   wired to the combinator and set to read robot statistics; one idle Hangar 2 out of range;
--   one Gleba-mode Hangar 1 built through the build event on Nauvis.
-- act: every 60 ticks the demand chest's plates return to the supply chest, so robots stay
--   busy. The idle hangar switches to construction mode with its robots docked.
-- run: until FINISH; the expected failures are integrated every PERIOD ticks from the
--   network's busy robot counts.
-- expect: hangars become Gleba hangars on Gleba and ordinary hangars on Nauvis; the ghost is
--   built as a Gleba hangar and keeps its wire and setting; the mode switch keeps the Gleba mode
--   and the docked robots; a mined Gleba hangar returns the Hangar 2 item; robot losses match
--   the expected count within three standard deviations and the network loses exactly those
--   robots; idle robots never fail; dropped cargo is marked for deconstruction and
--   construction robots return it; no plate is lost; flying robots keep a full battery.
local research = require("__nullius-star__/scripts/research")
local CASE = "gleba-robots"
local HAZARD_PER_TILE = 1e-4
local PERIOD = 10
local SPEED_BONUS = 4
local FINISH = 12000
local LOGISTIC, CONSTRUCTION = "nullius-gleba-logistic-robot", "nullius-gleba-construction-robot"
local ROBOTS = {[LOGISTIC] = 100, [CONSTRUCTION] = 20}
local IDLE_ROBOTS = 20
local STOCK = 2000
local GHOST_POSITION, COMBINATOR_POSITION = {0, -10}, {3, -10}
local IDLE_POSITION = {300, 0}

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

local function finish(tick)
  local failed = #storage.failures > 0
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = failed and "fail" or "pass", failure_count = #storage.failures,
    failures = storage.failures, assertions = storage.assertions, tick = tick,
    expected_failures = storage.expected, failed_robots = storage.lost, dropped_piles = storage.dropped, collected_piles = storage.collected,
    factorio_version = script.active_mods.base}, false)
  script.on_nth_tick(PERIOD, nil)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

local function clear(surface, center, radius, tile)
  surface.request_to_generate_chunks(center, math.ceil(radius / 32) + 1)
  surface.force_generate_chunk_requests()
  local area = {{center[1] - radius, center[2] - radius}, {center[1] + radius, center[2] + radius}}
  for _, e in pairs(surface.find_entities_filtered{area = area}) do e.destroy() end
  local tiles = {}
  for x = center[1] - radius, center[1] + radius do
    for y = center[2] - radius, center[2] + radius do tiles[#tiles + 1] = {name = tile, position = {x, y}} end
  end
  surface.set_tiles(tiles)
end

local function create(surface, name, position)
  return assert(surface.create_entity{name = name, position = position, force = "player"}, name)
end

-- Builds through the build event, as a player or robot build does, and returns the result.
local function raise_build(surface, name, position)
  -- The build handler replaces the entity, so create_entity returns nothing.
  local entity = surface.create_entity{name = name, position = position, force = "player", raise_built = true}
  check(not (entity and entity.valid), name .. " kept its mode on " .. surface.name)
  return assert(surface.find_entities_filtered{position = position, type = "roboport"}[1],
    "nothing built at " .. serpent.line(position))
end

-- Loads robots into hangars built along a row, adding hangars until all fit.
local function load(surface, robots, x)
  local hangars = {}
  local hangar = raise_build(surface, "nullius-hangar-2", {x, 0})
  hangars[1] = hangar
  for name, count in pairs(robots) do
    local loaded = 0
    while loaded < count do
      loaded = loaded + hangar.get_inventory(defines.inventory.roboport_robot).insert{name = name, count = count - loaded}
      if loaded < count then
        x = x + 4
        hangar = raise_build(surface, "nullius-hangar-2", {x, 0})
        hangars[#hangars + 1] = hangar
      end
    end
  end
  return hangars
end

local function plates(surface)
  local total = 0
  for _, e in pairs(surface.find_entities()) do
    if e.type == "logistic-robot" or e.type == "construction-robot" then
      total = total + e.get_inventory(defines.inventory.robot_cargo).get_item_count("iron-plate")
    elseif e.type == "container" or e.type == "logistic-container" then
      total = total + e.get_item_count("iron-plate")
    elseif e.type == "item-entity" and e.stack.name == "iron-plate" then
      total = total + e.stack.count
    end
  end
  return total
end

local function robots(network)
  return network.all_logistic_robots + network.all_construction_robots
end

local function place()
  local force = game.forces.player
  research.complete_with_prerequisites(force.technologies["nullius-gleba-robotics"])
  force.worker_robots_speed_modifier = SPEED_BONUS
  local surface = game.planets["nullius-gleba"].create_surface()
  storage.surface = surface
  clear(surface, {0, 0}, 40, "highland-dark-rock")
  clear(surface, IDLE_POSITION, 10, "highland-dark-rock")

  -- A Gleba hangar uses no electricity and keeps no charging power.
  local hangars = load(surface, ROBOTS, 0)
  for _, hangar in ipairs(hangars) do
    check(hangar.name == "nullius-hangar-2-gleba", "hangar built as " .. hangar.name .. " on Gleba")
  end
  check(hangars[1].prototype.electric_energy_source_prototype == nil, "Gleba hangar uses electricity")
  storage.hangar = hangars[1]
  storage.initial = robots(hangars[1].logistic_network)

  storage.supply = create(surface, "nullius-small-supply-chest-1", {-15, 15})
  check(storage.supply.insert{name = "iron-plate", count = STOCK} == STOCK, "plate stock")
  storage.demand = create(surface, "nullius-small-demand-chest-1", {15, 15})
  storage.demand.get_requester_point().add_section().set_slot(1, {value = "iron-plate", min = STOCK})
  local store = create(surface, "nullius-small-storage-chest-1", {-6, -6})
  check(store.insert{name = "nullius-hangar-2", count = 1} == 1, "hangar item stock")

  -- A blueprinted hangar with a wire and a setting, built by construction robots.
  storage.combinator = create(surface, "constant-combinator", COMBINATOR_POSITION)
  local ghost = assert(surface.create_entity{name = "entity-ghost", inner_name = "nullius-hangar-2",
    position = GHOST_POSITION, force = "player"})
  ghost.get_or_create_control_behavior().read_robot_stats = true
  check(ghost.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
    storage.combinator.get_wire_connector(defines.wire_connector_id.circuit_red, true)), "ghost wire")

  -- An idle network: docked robots are never busy.
  local idle = load(surface, {[LOGISTIC] = IDLE_ROBOTS}, IDLE_POSITION[1])
  check(#idle == 1, "idle robots need " .. #idle .. " hangars")
  storage.idle_position = idle[1].position
  remote.call("nullius-test-prioritize", "execute", idle[1])
  local switched = surface.find_entities_filtered{position = storage.idle_position, type = "roboport"}[1]
  check(switched and switched.name == "nullius-hangar-construction-2-gleba",
    "mode switch made " .. (switched and switched.name or "nothing"))
  storage.idle = switched

  -- Off Gleba the same build leaves the Gleba mode.
  local nauvis = game.surfaces.nauvis
  clear(nauvis, {0, 0}, 10, "grass-1")
  local ordinary = raise_build(nauvis, "nullius-hangar-1-gleba", {0, 0})
  check(ordinary.name == "nullius-hangar-1", "Gleba hangar built as " .. ordinary.name .. " on Nauvis")
end

local function integrate()
  local network = storage.hangar.valid and storage.hangar.logistic_network
  if not network then return end
  local force = game.forces.player
  local speed = 1 + force.worker_robots_speed_modifier
  local logistic = (network.all_logistic_robots - network.available_logistic_robots) * prototypes.entity[LOGISTIC].speed
  local construction = (network.all_construction_robots - network.available_construction_robots)
    * prototypes.entity[CONSTRUCTION].speed
  storage.expected = storage.expected + HAZARD_PER_TILE * PERIOD * speed * (logistic + construction)
end

local function restock()
  local delivered = storage.demand.get_item_count("iron-plate")
  if delivered > 0 then
    check(storage.demand.remove_item{name = "iron-plate", count = delivered} == delivered, "plates taken")
    check(storage.supply.insert{name = "iron-plate", count = delivered} == delivered, "plates returned")
  end
end

local function expect(tick)
  local surface = storage.surface
  local stats = game.forces.player.get_kill_count_statistics(surface)
  storage.lost = stats.get_output_count(LOGISTIC) + stats.get_output_count(CONSTRUCTION)
  check(math.abs(storage.lost - storage.expected) <= 3 * math.sqrt(storage.expected),
    storage.lost .. " robots failed, expected " .. storage.expected)
  check(storage.lost > 0, "no robot failed")
  local network = storage.hangar.logistic_network
  check(robots(network) == storage.initial - storage.lost,
    robots(network) .. " robots left of " .. storage.initial .. " with " .. storage.lost .. " failed")
  check(storage.idle.valid and storage.idle.get_inventory(defines.inventory.roboport_robot).get_item_count(LOGISTIC)
    == IDLE_ROBOTS, "idle robots lost")
  check(storage.collected > 0, "construction robots returned no dropped cargo")
  for _, drop in pairs(surface.find_entities_filtered{name = "item-on-ground"}) do
    check(drop.to_be_deconstructed(), "dropped cargo not marked for deconstruction")
  end
  check(plates(surface) == STOCK, plates(surface) .. " plates of " .. STOCK)
  for _, robot in pairs(network.logistic_robots) do
    check(robot.energy == robot.prototype.get_max_energy(), "flying robot drained to " .. robot.energy)
  end

  local built = surface.find_entities_filtered{position = GHOST_POSITION, type = "roboport"}[1]
  check(built and built.name == "nullius-hangar-2-gleba", "ghost built as " .. (built and built.name or "nothing"))
  if built then
    check(built.get_control_behavior().read_robot_stats, "built hangar lost its setting")
    local wire = built.get_wire_connector(defines.wire_connector_id.circuit_red, false)
    check(wire and wire.is_connected_to(
      storage.combinator.get_wire_connector(defines.wire_connector_id.circuit_red, false)), "built hangar lost its wire")
    local returned = game.create_inventory(4)
    check(built.mine{inventory = returned, force = true}, "Gleba hangar not mined")
    check(returned.get_item_count("nullius-hangar-2") == 1, "mined Gleba hangar returned " ..
      serpent.line(returned.get_contents()))
    returned.destroy()
  end
  finish(tick)
end

script.on_init(function()
  storage.assertions, storage.failures, storage.expected, storage.collected = 0, {}, 0, 0
  storage.piles, storage.dropped = {}, 0
end)

-- Picking up a pile raises no mining event, so each new pile is registered and its
-- removal counted.
local function watch_piles()
  for _, pile in pairs(storage.surface.find_entities_filtered{name = "item-on-ground"}) do
    local id = script.register_on_object_destroyed(pile)
    if not storage.piles[id] then
      storage.piles[id] = true
      storage.dropped = storage.dropped + 1
    end
  end
end

script.on_event(defines.events.on_object_destroyed, function(event)
  if storage.piles[event.registration_number] then storage.collected = storage.collected + 1 end
end)

script.on_nth_tick(PERIOD, function(event)
  if event.tick == 0 then return end
  if not storage.surface then
    place()
    return
  end
  integrate()
  watch_piles()
  if event.tick % 60 == 0 then restock() end
  if event.tick >= FINISH then expect(event.tick) end
end)
