-- Gleba robots float on grown gas bladders, never draw energy and fail by chance
-- while working (scripts/gleba_robots.lua). Their recipes need Gleba air and their
-- items outweigh a rocket's lift (prototypes/item-weights.lua), so they stay on Gleba.
local gleba_only = {{property = "nullius-hydrogen-sulfide", min = 1}}
local tint = {r = 0.55, g = 0.85, b = 0.45}

local function tinted(icons)
  local result = table.deepcopy(icons)
  for _, layer in pairs(result) do layer.tint = tint end
  return result
end

-- Tints every sprite in a robot animation; shadows stay untinted.
local function tint_sprites(sprite)
  if type(sprite) ~= "table" then return end
  if sprite.filename or sprite.filenames or sprite.stripes then sprite.tint = tint end
  for _, child in pairs(sprite) do tint_sprites(child) end
end

local function recipe(name, category, time, ingredients)
  return {
    type = "recipe", name = name, enabled = false, always_show_made_in = true,
    categories = {category}, energy_required = time, ingredients = ingredients,
    results = {{type = "item", name = name, amount = 1}},
    surface_conditions = gleba_only,
  }
end

local bladder_recipe = recipe("nullius-gas-bladder", "gleba-culture", 10, {
  {type = "item", name = "nullius-rubber", amount = 1},
  {type = "item", name = "nullius-plastic", amount = 2},
  {type = "item", name = "nullius-wild-culture", amount = 1},
  {type = "fluid", name = "nullius-hydrogen", amount = 20},
})
-- Culture recipes take no bioreactor productivity unless they opt in (gleba-cultivation.lua).
bladder_recipe.allow_productivity = false
local frame_recipe = recipe("nullius-gleba-robot-frame", "tiny-crafting", 5, {
  {type = "item", name = "nullius-gas-bladder", amount = 1},
  {type = "item", name = "nullius-capacitor", amount = 1},
  {type = "item", name = "constant-combinator", amount = 1},
})

local function robot(kind, base, name, order, extra)
  local entity = table.deepcopy(data.raw[kind][base])
  local item = table.deepcopy(data.raw.item[base])
  entity.name, item.name, item.place_result = name, name, name
  entity.localised_name, item.localised_name = nil, nil
  entity.localised_description = {"entity-description.nullius-gleba-robot"}
  entity.minable.result = name
  entity.speed = entity.speed * 0.75
  entity.energy_per_move, entity.energy_per_tick = "0J", "0J"
  -- Robot surface conditions only stop placing the robot by hand.
  entity.surface_conditions = gleba_only
  item.icons = tinted(item.icons)
  entity.icons = item.icons
  item.order = order
  for _, field in ipairs({"idle", "idle_with_cargo", "in_motion", "in_motion_with_cargo", "working"}) do
    tint_sprites(entity[field])
  end
  local ingredients = {
    {type = "item", name = frame_recipe.name, amount = 1},
    {type = "item", name = "decider-combinator", amount = 1},
  }
  if extra then ingredients[#ingredients + 1] = {type = "item", name = extra, amount = 1} end
  data:extend({entity, item, recipe(name, "tiny-crafting", 5, ingredients)})
  return name
end

local logistic = robot("logistic-robot", "nullius-logistic-bot-1", "nullius-gleba-logistic-robot", "nullius-cbg")
local construction = robot("construction-robot", "nullius-construction-bot-1",
  "nullius-gleba-construction-robot", "nullius-bbg", "nullius-fabrication-tool-1")

local frame_item = table.deepcopy(data.raw.item["nullius-robot-frame-1"])
frame_item.name, frame_item.order = frame_recipe.name, "nullius-cbg"
frame_item.icons = tinted({{icon = frame_item.icon, icon_size = frame_item.icon_size}})
frame_item.icon, frame_item.icon_size = nil, nil

-- A failed robot leaves its cargo here; the order to deconstruct it brings it back.
local cargo = table.deepcopy(data.raw.container["wooden-chest"])
cargo.name, cargo.hidden, cargo.inventory_size = "nullius-dropped-cargo", true, 2
cargo.flags = {"placeable-neutral", "player-creation", "placeable-off-grid", "not-blueprintable"}
cargo.minable = {mining_time = 0.1}
cargo.collision_mask = {layers = {}}
cargo.collision_box, cargo.selection_box = {{-0.1, -0.1}, {0.1, 0.1}}, {{-0.3, -0.3}, {0.3, 0.3}}
cargo.next_upgrade, cargo.fast_replaceable_group, cargo.surface_conditions = nil, nil, nil

data:extend({
  {
    type = "item", name = bladder_recipe.name,
    icons = {{icon = "__space-age__/graphics/icons/jelly.png", icon_size = 64}},
    subgroup = "biology-material", order = "nullius-g-gas-bladder", stack_size = 50,
  },
  frame_item, bladder_recipe, frame_recipe, cargo,
  {
    type = "technology", name = "nullius-gleba-robotics", order = "nullius-dgac",
    icons = {{icon = "__base__/graphics/technology/robotics.png", icon_size = 256, tint = tint}},
    prerequisites = {"nullius-robotics-1", "nullius-biogeochemistry"},
    effects = {
      {type = "unlock-recipe", recipe = bladder_recipe.name},
      {type = "unlock-recipe", recipe = frame_recipe.name},
      {type = "unlock-recipe", recipe = logistic},
      {type = "unlock-recipe", recipe = construction},
    },
    unit = {count = 150, time = 30, ingredients = {
      {"nullius-geology-pack", 1}, {"nullius-climatology-pack", 1},
      {"nullius-mechanical-pack", 1}, {"nullius-electrical-pack", 1},
    }},
  },
})
