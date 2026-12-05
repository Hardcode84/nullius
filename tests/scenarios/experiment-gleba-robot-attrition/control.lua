-- given: Gleba robots without energy draw in hangars without charging power; a supply
--   chest of iron plates, a demand chest for all of them and a storage chest.
-- place: the hangars and chests on cleared Gleba ground.
-- connect: one logistic network.
-- act: every ten ticks each busy robot fails with a fixed chance; a failed robot leaves
--   its cargo in a dropped-cargo container marked for deconstruction. Failures stop at
--   ATTRITION_END so construction robots can collect the last drops.
-- run: until FINISH.
-- expect: the result records each Nullius robot's speed, payload and battery; failures match the expected count within three standard deviations; one robot
--   list read per failure; every loaded failure leaves a container and construction robots
--   collect them all; no plate is lost; the network loses exactly the failed robots; flying
--   robots keep a full battery.
local CASE = "experiment-gleba-robot-attrition"
local HAZARD = 4e-5
local PERIOD = 10
local ATTRITION_END, FINISH = 6000, 7200
local ROBOTS = {["factorio-test-gleba-logistic-robot"] = 60, ["factorio-test-gleba-construction-robot"] = 10}
local STOCK = 1500

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  assert(ok, message)
end

local function create(name, position)
  return assert(storage.surface.create_entity{name = name, position = position, force = "player"}, name)
end

local function fail(robot)
  local cargo = robot.get_inventory(defines.inventory.robot_cargo)
  if not cargo.is_empty() then
    local drop = create("factorio-test-dropped-cargo", robot.position)
    check(drop.get_inventory(defines.inventory.chest)[1].transfer_stack(cargo[1]), "cargo moved to the drop")
    drop.order_deconstruction(robot.force)
    storage.drops = storage.drops + 1
  end
  storage.failed[robot.name] = storage.failed[robot.name] + 1
  robot.force.get_kill_count_statistics(robot.surface).on_flow(robot.name, -1)
  robot.force = "neutral"
  robot.die()
end

-- One network at a time: the robot counts set the expected failures; a list is read
-- only when one is due.
local function attrition(network)
  local logistic = network.all_logistic_robots - network.available_logistic_robots
  local construction = network.all_construction_robots - network.available_construction_robots
  storage.busy_ticks = storage.busy_ticks + PERIOD * (logistic + construction)
  local due = (storage.due[network.network_id] or 0) + HAZARD * PERIOD * (logistic + construction)
  local lists = {}
  while due >= 1 do
    local kind = storage.rng() * (logistic + construction) < logistic and "logistic_robots" or "construction_robots"
    if not lists[kind] then
      lists[kind] = network[kind]
      storage.reads = storage.reads + 1
    end
    local list = lists[kind]
    local start = math.floor(storage.rng() * #list)
    for offset = 1, #list do
      local robot = list[(start + offset - 1) % #list + 1]
      if robot.valid then fail(robot) break end
    end
    due = due - 1
  end
  storage.due[network.network_id] = due
end

local function plates()
  local total = 0
  for _, e in pairs(storage.surface.find_entities()) do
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

-- Speed, payload and battery of the robots that set the attrition scale.
local function robot_stats()
  local stats = {}
  for name, robot in pairs(prototypes.get_entity_filtered{{filter = "type", type = {"logistic-robot", "construction-robot"}}}) do
    if name:find("^nullius%-") or name:find("^factorio%-test%-gleba") then
      stats[name] = {speed = robot.speed, max_speed = robot.max_speed, payload = robot.max_payload_size,
        max_energy = robot.get_max_energy(), energy_per_move = robot.energy_per_move, energy_per_tick = robot.energy_per_tick}
    end
  end
  return stats
end

script.on_init(function()
  storage.assertions, storage.drops, storage.reads, storage.busy_ticks = 0, 0, 0, 0
  storage.due, storage.failed = {}, {}
  storage.rng = game.create_random_generator(12345)
  local surface = game.planets["nullius-gleba"].create_surface()
  storage.surface = surface
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{-40, -40}, {40, 40}}}) do e.destroy() end
  local tiles = {}
  for x = -40, 40 do for y = -40, 40 do tiles[#tiles + 1] = {name = "highland-dark-rock", position = {x, y}} end end
  surface.set_tiles(tiles)
  local x = 0
  local hangar = create("factorio-test-gleba-hangar", {x, 0})
  storage.hangar = hangar
  for name, count in pairs(ROBOTS) do
    storage.failed[name] = 0
    local loaded = 0
    while loaded < count do
      loaded = loaded + hangar.get_inventory(defines.inventory.roboport_robot).insert{name = name, count = count - loaded}
      if loaded < count then
        x = x + 4
        hangar = create("factorio-test-gleba-hangar", {x, 0})
      end
    end
  end
  storage.supply = create("nullius-small-supply-chest-1", {-12, 8})
  check(storage.supply.insert{name = "iron-plate", count = STOCK} == STOCK, "plate stock")
  storage.demand = create("nullius-small-demand-chest-1", {12, 8})
  storage.demand.get_requester_point().add_section().set_slot(1, {value = "iron-plate", min = STOCK})
  create("nullius-small-storage-chest-1", {0, -8})
end)

script.on_nth_tick(PERIOD, function(event)
  if event.tick == 0 then return end
  if event.tick <= ATTRITION_END then
    for _, network in pairs(game.forces.player.logistic_networks[storage.surface.name] or {}) do
      if not network.cells[1].mobile then attrition(network) end
    end
  end
  if event.tick < FINISH then return end
  script.on_nth_tick(PERIOD, nil)
  local network = storage.hangar.logistic_network
  local failures = storage.failed["factorio-test-gleba-logistic-robot"] + storage.failed["factorio-test-gleba-construction-robot"]
  local expected = HAZARD * storage.busy_ticks
  check(math.abs(failures - expected) <= 3 * math.sqrt(expected), failures .. " failures, expected " .. expected)
  check(failures > 0, "no failure happened")
  check(storage.reads <= failures, storage.reads .. " list reads for " .. failures .. " failures")
  check(storage.drops > 0, "no loaded robot failed")
  check(storage.surface.count_entities_filtered{name = "factorio-test-dropped-cargo"} == 0, "dropped cargo left on the ground")
  check(plates() == STOCK, "plates: " .. plates() .. " of " .. STOCK)
  check(network.all_logistic_robots == ROBOTS["factorio-test-gleba-logistic-robot"] - storage.failed["factorio-test-gleba-logistic-robot"],
    "logistic robots left: " .. network.all_logistic_robots)
  check(network.all_construction_robots == ROBOTS["factorio-test-gleba-construction-robot"] - storage.failed["factorio-test-gleba-construction-robot"],
    "construction robots left: " .. network.all_construction_robots)
  for _, robot in pairs(storage.surface.find_entities_filtered{type = {"logistic-robot", "construction-robot"}}) do
    check(robot.energy == robot.prototype.get_max_energy(), robot.name .. " battery " .. robot.energy)
  end
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = "pass", assertions = storage.assertions, failure_count = 0, tick = event.tick,
    factorio_version = script.active_mods.base,
    observations = {failures = failures, expected = expected, failed = storage.failed, drops = storage.drops,
      list_reads = storage.reads, delivered = storage.demand.get_item_count("iron-plate"), robots = robot_stats()}}, false)
end)
