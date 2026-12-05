-- Experiment prototypes for the Gleba robot design: robots without energy draw, a hangar
-- without charging power, a dropped-cargo container and an item heavier than a rocket lifts.
local function robot(kind, source, name)
  local entity = table.deepcopy(data.raw[kind][source])
  entity.name, entity.surface_conditions = name, nil
  entity.minable = {mining_time = 0.1, result = name}
  entity.energy_per_move, entity.energy_per_tick = "0J", "0J"
  local item = table.deepcopy(data.raw.item[source])
  item.name, item.place_result = name, name
  data:extend({entity, item})
end
robot("logistic-robot", "nullius-logistic-bot-1", "factorio-test-gleba-logistic-robot")
robot("construction-robot", "nullius-construction-bot-1", "factorio-test-gleba-construction-robot")

-- Roboports must have charging points; one watt leaves them nothing to give.
local hangar = table.deepcopy(data.raw.roboport["nullius-hangar-1"])
hangar.name, hangar.surface_conditions = "factorio-test-gleba-hangar", nil
hangar.energy_source, hangar.charging_energy = {type = "void"}, "1W"
hangar.next_upgrade, hangar.fast_replaceable_group = nil, nil

local cargo = table.deepcopy(data.raw.container["wooden-chest"])
cargo.name, cargo.hidden, cargo.inventory_size = "factorio-test-dropped-cargo", true, 1
cargo.flags = {"placeable-neutral", "player-creation", "placeable-off-grid", "not-blueprintable"}
cargo.minable = {mining_time = 0.1}
cargo.collision_mask = {layers = {}}
cargo.collision_box, cargo.selection_box = {{-0.1, -0.1}, {0.1, 0.1}}, {{-0.3, -0.3}, {0.3, 0.3}}
cargo.next_upgrade, cargo.fast_replaceable_group, cargo.surface_conditions = nil, nil, nil

local heavy = table.deepcopy(data.raw.item["iron-plate"])
heavy.name = "factorio-test-heavy-cargo"
heavy.weight = data.raw["utility-constants"].default.default_rocket_lift_weight + 1

data:extend({hangar, cargo, heavy})
