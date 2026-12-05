-- One eighth of crafts yield an average of two items on a successful roll.
local weight_item = "factorio-test-weight-product"
data:extend({
  {type="item", name=weight_item, order="nullius-test-weight", stack_size=100,
    icon="__base__/graphics/icons/copper-plate.png"},
  {type="recipe", name=weight_item, order="nullius-test-weight", enabled=false,
    categories={"basic-chemistry"}, ingredients={{type="fluid", name="water", amount=10}},
    results={{type="item", name=weight_item, amount_min=1, amount_max=2, extra_count_fraction=0.5,
      independent_probability=0.25, shared_probability={min=0.25, max=0.75}}}},
})

local category = "factorio-test-innate-productivity"
local input = "factorio-test-productivity-input"
local output = "factorio-test-productivity-output"
local family_primary = "factorio-test-family-primary"
local family_additional = "factorio-test-family-additional"

local machine = table.deepcopy(data.raw["assembling-machine"]["nullius-small-assembler-1"])
machine.name = "factorio-test-innate-productivity-machine"
machine.localised_name = "Innate productivity experiment machine"
machine.flags = {"placeable-off-grid", "not-on-map"}
machine.minable = nil
machine.fast_replaceable_group = nil
machine.next_upgrade = nil
machine.crafting_categories = {category}
machine.crafting_speed = 10
machine.energy_source = {type = "void"}
machine.energy_usage = "1W"
machine.module_slots = 1
machine.allowed_effects = {"productivity"}
machine.effect_receiver = {base_effect = {productivity = 0.5}}
machine.hidden_in_factoriopedia = true

local fixtures = {
  {
    type = "item",
    name = input,
    icon = "__base__/graphics/icons/iron-plate.png",
    icon_size = 64,
    hidden = true,
    stack_size = 1000,
  },
  {
    type = "item",
    name = output,
    icon = "__base__/graphics/icons/copper-plate.png",
    icon_size = 64,
    hidden = true,
    stack_size = 1000,
  },
  {type = "recipe-category", name = category},
  {type = "recipe-category", name = family_primary},
  {type = "recipe-category", name = family_additional},
  {
    type = "recipe",
    name = "factorio-test-productivity-rejected",
    enabled = false,
    hidden = true,
    category = category,
    energy_required = 0.1,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
    allow_productivity = false,
  },
  {
    type = "recipe",
    name = "factorio-test-productivity-allowed",
    enabled = false,
    hidden = true,
    category = category,
    energy_required = 0.1,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
    allow_productivity = true,
  },
  {
    type = "recipe",
    name = "factorio-test-productivity-capped",
    enabled = false,
    hidden = true,
    category = category,
    energy_required = 0.1,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
    allow_productivity = true,
    maximum_productivity = 0.52,
  },
  {
    type = "recipe",
    name = "factorio-test-productivity-disabled",
    enabled = false,
    hidden = true,
    category = category,
    energy_required = 0.1,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
    allow_productivity = false,
    maximum_productivity = 0,
  },
  {
    type = "recipe",
    name = "factorio-test-family-a-primary",
    enabled = false,
    hidden = true,
    category = family_primary,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
  },
  {
    type = "recipe",
    name = "factorio-test-family-b-additional",
    enabled = false,
    hidden = true,
    category = category,
    additional_categories = {family_additional},
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
  },
  {
    type = "recipe",
    name = "factorio-test-family-c-both",
    enabled = false,
    hidden = true,
    category = family_primary,
    additional_categories = {family_additional},
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
  },
  {
    type = "recipe",
    name = "factorio-test-family-d-zero-cap",
    enabled = false,
    hidden = true,
    category = family_primary,
    maximum_productivity = 0,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
  },
  {
    type = "recipe",
    name = "factorio-test-family-e-unrelated",
    enabled = false,
    hidden = true,
    category = category,
    ingredients = {{type = "item", name = input, amount = 1}},
    results = {{type = "item", name = output, amount = 1}},
  },
  machine,
  {
    type = "technology",
    name = "factorio-test-superlinear-cost-1",
    localised_name = "Superlinear cost experiment",
    icon = "__base__/graphics/technology/research-speed.png",
    icon_size = 256,
    enabled = false,
    visible_when_disabled = false,
    upgrade = true,
    max_level = "infinite",
    effects = {{
      type = "change-recipe-productivity",
      recipe = "factorio-test-productivity-allowed",
      change = 0.01,
    }},
    unit = {
      count_formula = "10*L^2",
      ingredients = {{"nullius-geology-pack", 1}},
      time = 1,
    },
  },
}
if string.match(mods.base, "^2%.1%.") then
  for _, prototype in ipairs(fixtures) do
    if prototype.type == "recipe" then
      prototype.categories = {prototype.category}
      for _, category_name in ipairs(prototype.additional_categories or {}) do
        prototype.categories[#prototype.categories + 1] = category_name
      end
      prototype.category = nil
      prototype.additional_categories = nil
    end
  end
end
data:extend(fixtures)

local family_generator =
  require("__nullius-star__/prototypes/recipe-productivity")
local family_effects = family_generator.effects(
  {family_additional, family_primary}, 0.01)
local expected_family_recipes = {
  "factorio-test-family-a-primary",
  "factorio-test-family-b-additional",
  "factorio-test-family-c-both",
}

assert(#family_effects == #expected_family_recipes,
  "recipe family generator selected an unexpected number of recipes")
for index, expected_recipe in ipairs(expected_family_recipes) do
  local effect = family_effects[index]
  assert(effect.type == "change-recipe-productivity",
    "recipe family generator emitted an unexpected effect type")
  assert(effect.recipe == expected_recipe,
    "recipe family generator order mismatch at index " .. index)
  assert(effect.change == 0.01,
    "recipe family generator emitted an unexpected change")
end

data:extend({{
  type = "technology",
  name = "factorio-test-recipe-productivity-family",
  localised_name = "Recipe productivity family test",
  icon = "__base__/graphics/technology/research-speed.png",
  icon_size = 256,
  enabled = false,
  visible_when_disabled = false,
  effects = family_effects,
  unit = {
    count = 1,
    ingredients = {{"nullius-geology-pack", 1}},
    time = 1,
  },
}})

-- Pneumatic roboport experiment fixtures.  The port's electric buffer cannot
-- accept grid power; the scenario supplies it from the colocated fluid store.
local pneumatic_roboport = table.deepcopy(data.raw.roboport["nullius-hangar-1"])
pneumatic_roboport.name = "factorio-test-pneumatic-roboport"
pneumatic_roboport.localised_name = "Pneumatic roboport experiment"
pneumatic_roboport.flags = {"placeable-off-grid", "not-on-map"}
pneumatic_roboport.minable = nil
pneumatic_roboport.fast_replaceable_group = nil
pneumatic_roboport.next_upgrade = nil
pneumatic_roboport.collision_mask = {layers = {}}
pneumatic_roboport.energy_source.input_flow_limit = "0W"
pneumatic_roboport.hidden_in_factoriopedia = true

local pneumatic_reservoir = table.deepcopy(data.raw["storage-tank"]["storage-tank"])
pneumatic_reservoir.name = "factorio-test-pneumatic-roboport-reservoir"
pneumatic_reservoir.localised_name = "Pneumatic roboport experiment reservoir"
pneumatic_reservoir.flags = {"placeable-off-grid", "not-on-map"}
pneumatic_reservoir.minable = nil
pneumatic_reservoir.fast_replaceable_group = nil
pneumatic_reservoir.next_upgrade = nil
pneumatic_reservoir.collision_box = {{0, 0}, {0, 0}}
pneumatic_reservoir.collision_mask = {layers = {}}
pneumatic_reservoir.selection_box = nil
pneumatic_reservoir.fluid_box.pipe_connections = {}
pneumatic_reservoir.hidden_in_factoriopedia = true

data:extend({pneumatic_roboport, pneumatic_reservoir})

-- Supply the declared external grid as generation. A tertiary accumulator
-- cannot supply tertiary surge machines.
local planner_grid = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
planner_grid.name = "factorio-test-planner-grid"
planner_grid.localised_name = "Planner external grid"
planner_grid.minable = nil
planner_grid.energy_source.usage_priority = "primary-output"
planner_grid.energy_source.input_flow_limit = "0W"
planner_grid.energy_usage = "0W"
data:extend({planner_grid})

require("lab-ingredients")
require("lightning-poles")
require("fulgora-storms")
require("storm-interference")
require("overcharged-fluids")
require("network-trip")
require("accumulator-meter")

require("fluid-preservation")

require("drone-mining")

require("gleba-robot-experiments")

require("recipe-filter")

require("fluid-resource-products")

require("turbine-generator")

require("vehicle-forces")

require("chest-doors")
require("void-products")
require("metallurgic-products")
require("extractor-pictures")
require("well-pictures")

require("pump-wagons")

require("reactor-neighbours")

require("turbine-recipes")

require("broken-recipes")

require("boxing-recipes")

require("module-recipes")

require("alignment-recipes")

require("terrain-drone-recipes")

require("drone-recipes")

require("weapon-recipes")

require("landfill-recipes")

require("general-recipes")

require("plumbing-recipes")

require("building-recipes")

require("equipment-recipes")

require("biology-recipes")

require("fluid-recipes")

require("intermediate-recipes")

require("primitive-recipes")

require("vulcanus-entity-recipes")

require("barrel-recipes")

require("car-key-recipe")

require('fulgora-reference')

if settings.startup["factorio-test-controlled-lightning"].value then
  data.raw.planet["nullius-fulgora"].lightning_properties.lightnings_per_chunk_per_tick=0
end

require('fulgora-power')
require("astronomy-effects")
