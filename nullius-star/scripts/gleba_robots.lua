-- Gleba robot attrition. Every busy robot in a Gleba hangar network fails with a
-- fixed chance per tile flown at Gleba robot speed. No event fires when a robot
-- docks or launches, so each period reads the networks' robot counts and adds
-- the expected failures to the network's due count. The robot list is read only
-- when a failure is due. Personal roboport networks are exempt.
local gleba_robots = {}

gleba_robots.PERIOD = 10
local HAZARD_PER_TILE = 1e-4
local SURFACE = "nullius-gleba"

function gleba_robots.init()
  storage.nullius_gleba_robot_due = storage.nullius_gleba_robot_due or {}
  storage.nullius_gleba_robot_rng = storage.nullius_gleba_robot_rng or game.create_random_generator()
end

-- Moves the cargo into a container marked for deconstruction, so construction
-- robots return it, then destroys the robot without counting it as a kill.
local function fail(robot)
  local force = robot.force
  local drop, slot = nil, 0
  for _, index in ipairs({defines.inventory.robot_cargo, defines.inventory.robot_repair}) do
    local inventory = robot.get_inventory(index)
    if inventory and not inventory.is_empty() then
      drop = drop or assert(robot.surface.create_entity{
        name = "nullius-dropped-cargo", position = robot.position, force = force},
        "Cannot place dropped cargo")
      slot = slot + 1
      assert(drop.get_inventory(defines.inventory.chest)[slot].transfer_stack(inventory[1]),
        "Dropped cargo does not fit")
    end
  end
  if drop then drop.order_deconstruction(force) end
  force.get_kill_count_statistics(robot.surface).on_flow(robot.name, -1)
  robot.force = "neutral"
  robot.die()
end

local function attrition(network, due, rng, tiles_per_tick)
  local logistic = network.all_logistic_robots - network.available_logistic_robots
  local construction = network.all_construction_robots - network.available_construction_robots
  local logistic_rate = logistic * tiles_per_tick.logistic
  local rate = logistic_rate + construction * tiles_per_tick.construction
  due = due + HAZARD_PER_TILE * gleba_robots.PERIOD * rate
  local lists = {}
  while due >= 1 do
    local kind = rng() * rate < logistic_rate and "logistic_robots" or "construction_robots"
    lists[kind] = lists[kind] or network[kind]
    local list = lists[kind]
    -- Counted robots without a flying entity, such as one being inserted, have
    -- nothing to fail yet; the due count carries to the next period.
    if #list == 0 then break end
    local start = rng(#list)
    for offset = 0, #list - 1 do
      local robot = list[(start + offset - 1) % #list + 1]
      if robot.valid then
        fail(robot)
        break
      end
    end
    due = due - 1
  end
  return due
end

function gleba_robots.update()
  local surface = game.surfaces[SURFACE]
  if not surface then return end
  local previous = storage.nullius_gleba_robot_due
  local due = {}
  local rng = storage.nullius_gleba_robot_rng
  local logistic = prototypes.entity["nullius-gleba-logistic-robot"].speed
  local construction = prototypes.entity["nullius-gleba-construction-robot"].speed
  for _, force in pairs(game.forces) do
    local networks = force.logistic_networks[SURFACE]
    if networks then
      local speed = 1 + force.worker_robots_speed_modifier
      local tiles_per_tick = {logistic = logistic * speed, construction = construction * speed}
      for _, network in pairs(networks) do
        if not network.cells[1].mobile then
          local id = network.network_id
          due[id] = attrition(network, previous[id] or 0, rng, tiles_per_tick)
        end
      end
    end
  end
  -- Removed and merged networks drop out with their partial due count.
  storage.nullius_gleba_robot_due = due
end

return gleba_robots
