local launch_research = require("prototypes.planet.launch-research")
local variant_research = require("prototypes.planet.planet-variant-research")
local recipe_productivity = require("prototypes.recipe-productivity")
local thermal_tiers = require("thermal-machine-specs")

-- The thermal transitions script enables these modes from the same tier specs.
local function thermal_mode_effects(tier)
  local machines = {""}
  for index, machine in ipairs(thermal_tiers[tier].machines) do
    if index > 1 then machines[#machines + 1] = ", " end
    machines[#machines + 1] = {"entity-name." .. machine}
  end
  return {{type = "nothing", effect_description = {"technology-effect.nullius-thermal-modes", machines}}}
end

local function productivity_technology(name, order, icon, prerequisite,
    categories)
  return {
    type = "technology",
    name = name,
    order = order,
    icon = icon,
    icon_size = 256,
    effects = recipe_productivity.effects(categories, 0.01),
    unit = {
      count_formula = "100*L^2",
      ingredients = {{"nullius-metallurgic-pack", 1}},
      time = 30,
    },
    prerequisites = {"nullius-efficient-metallurgic-science", prerequisite},
    max_level = "infinite",
    upgrade = true,
  }
end

data:extend({
  {
    type = "technology",
    name = "nullius-efficient-metallurgic-science",
    order = "nullius-df-z",
    icon = "__base__/graphics/technology/advanced-material-processing-2.png",
    icon_size = 256,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-metallurgic-pack-efficient"},
      {type = "unlock-recipe", recipe = "nullius-chlorine-barrel"},
      {type = "unlock-recipe", recipe = "nullius-sulfur-dioxide-barrel"},
    },
    unit = {
      count = 5,
      ingredients = {
        {"nullius-metallurgic-pack", 2},
        {"nullius-geology-pack", 2},
        {"nullius-mechanical-pack", 1},
        {"nullius-electrical-pack", 1},
      },
      time = 30,
    },
    prerequisites = {"nullius-pneumatic-technology"},
  },
  {
    type = "technology",
    name = "nullius-primitive-robotics",
    order = "nullius-df-z0",
    icon = "__base__/graphics/technology/logistic-robotics.png",
    icon_size = 256,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-clockwork-roboport"},
      {type = "unlock-recipe", recipe = "nullius-clockwork-logistic-robot"},
      {type = "unlock-recipe", recipe = "nullius-primitive-storage-chest"},
      {type = "unlock-recipe", recipe = "nullius-primitive-supply-chest"},
      {type = "unlock-recipe", recipe = "nullius-primitive-demand-chest"},
      {type = "character-logistic-requests", modifier = true},
      require("factorio-version").is_2_1 and
        {type = "unlock-logistic-network", modifier = true} or nil,
    },
    unit = {
      count = 5,
      ingredients = {
        {"nullius-metallurgic-pack", 5},
        {"nullius-mechanical-pack", 2},
        {"nullius-electrical-pack", 2},
      },
      time = 30,
    },
    prerequisites = {
      "nullius-efficient-metallurgic-science",
      "nullius-weaving-1",
    },
  },
  {
    type = "technology",
    name = "nullius-hot-metalworking",
    order = "nullius-df-za",
    icon = "__base__/graphics/technology/advanced-material-processing-2.png",
    icon_size = 256,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-hot-iron-plate"},
      {type = "unlock-recipe", recipe = "nullius-hot-iron-rod"},
      {type = "unlock-recipe", recipe = "nullius-hot-aluminum-plate"},
      {type = "unlock-recipe", recipe = "nullius-hot-aluminum-rod"},
    },
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 10},
        {"nullius-mechanical-pack", 1},
      },
      time = 30,
    },
    prerequisites = {
      "nullius-efficient-metallurgic-science",
      "nullius-aluminum-working-1",
    },
  },
  {
    type = "technology",
    name = "nullius-water-quenching",
    order = "nullius-df-zab",
    icon = "__base__/graphics/technology/advanced-material-processing-2.png",
    icon_size = 256,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-quenched-iron-plate"},
      {type = "unlock-recipe", recipe = "nullius-quenched-iron-rod"},
      {type = "unlock-recipe", recipe = "nullius-quenched-aluminum-plate"},
      {type = "unlock-recipe", recipe = "nullius-quenched-aluminum-rod"},
    },
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 10},
        {"nullius-mechanical-pack", 1},
        {"nullius-chemical-pack", 1},
      },
      time = 30,
    },
    prerequisites = {"nullius-hot-metalworking", "nullius-experimental-chemistry"},
  },
  {
    type = "technology",
    name = "nullius-vulcanus-refractory-engineering",
    order = "nullius-df-zb",
    icon = "__angelssmeltinggraphics__/graphics/icons/brick-clay.png",
    icon_size = 32,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-refractory-mix-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-refractory-brick-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-heat-pipe-2-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-vulcanus-radiator-2-refractory"},
    },
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 40},
        {"nullius-geology-pack", 4},
        {"nullius-chemical-pack", 4},
      },
      time = 45,
    },
    prerequisites = {
      "nullius-hot-metalworking",
      "nullius-ceramics",
      "nullius-thermal-storage-2",
    },
  },
  {
    -- Boxed refractory substitutes need both bulk boxing and local refractory mix.
    type = "technology",
    name = "nullius-bulk-refractory-materials",
    order = "nullius-df-zb-bulk",
    icon = "__angelssmeltinggraphics__/graphics/icons/brick-clay.png",
    icon_size = 32,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-boxed-insulation-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-boxed-heat-pipe-2-vulcanus"},
    },
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 40},
        {"nullius-geology-pack", 4},
        {"nullius-climatology-pack", 4},
        {"nullius-mechanical-pack", 4},
        {"nullius-electrical-pack", 4},
        {"nullius-chemical-pack", 4},
      },
      time = 45,
    },
    prerequisites = {
      "nullius-vulcanus-refractory-engineering",
      "nullius-mass-production-6",
    },
  },
  {
    type = "technology",
    name = "nullius-volcanic-titanium-metallurgy",
    order = "nullius-df-zc",
    icon = "__angelssmeltinggraphics__/graphics/technology/smelting-titanium-tech.png",
    icon_size = 256,
    effects = {
      {type = "unlock-recipe", recipe = "nullius-titanium-ingot-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-aluminum-chloride-recovery"},
      {type = "unlock-recipe", recipe = "nullius-hydro-plant-2-vulcanus"},
      {type = "unlock-recipe", recipe = "nullius-foundry-2-vulcanus"},
    },
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 80},
        {"nullius-geology-pack", 8},
        {"nullius-chemical-pack", 8},
      },
      time = 60,
    },
    prerequisites = {
      "nullius-vulcanus-refractory-engineering",
      "nullius-titanium-production-2",
      "nullius-water-filtration-3",
      "nullius-metalworking-2",
    },
  },
  {
    type = "technology",
    name = "nullius-thermal-engineering-2",
    order = "nullius-dg-e",
    icon = "__base__/graphics/technology/advanced-material-processing-2.png",
    icon_size = 256,
    effects = thermal_mode_effects(2),
    unit = {
      count = 10,
      ingredients = {
        {"nullius-metallurgic-pack", 80},
        {"nullius-geology-pack", 8},
        {"nullius-mechanical-pack", 4},
        {"nullius-electrical-pack", 4},
        {"nullius-chemical-pack", 4},
      },
      time = 45,
    },
    prerequisites = {
      "nullius-efficient-metallurgic-science",
      "nullius-mineral-processing-2",
      "nullius-metallurgy-2",
      "nullius-metalworking-2",
      "nullius-thermal-storage-2",
      "nullius-solar-thermal-power-2",
    },
  },
  {
    type = "technology",
    name = "nullius-thermal-engineering-3",
    order = "nullius-dg-f",
    icon = "__base__/graphics/technology/advanced-material-processing-2.png",
    icon_size = 256,
    effects = thermal_mode_effects(3),
    unit = {
      count = 20,
      ingredients = {
        {"nullius-metallurgic-pack", 160},
        {"nullius-geology-pack", 16},
        {"nullius-climatology-pack", 8},
        {"nullius-mechanical-pack", 8},
        {"nullius-electrical-pack", 8},
        {"nullius-chemical-pack", 16},
      },
      time = 60,
    },
    prerequisites = {
      "nullius-thermal-engineering-2",
      "nullius-mineral-processing-3",
      "nullius-metallurgy-3",
      "nullius-metalworking-4",
      "nullius-thermal-storage-3",
      "nullius-nuclear-power-1",
    },
  },
  productivity_technology(
    "nullius-crushing-productivity-1",
    "nullius-dg-b",
    "__base__/graphics/technology/mining-productivity.png",
    "nullius-mineral-processing-1",
    {"ore-crushing"}),
  productivity_technology(
    "nullius-smelting-productivity-1",
    "nullius-dg-c",
    "__base__/graphics/technology/advanced-material-processing-2.png",
    "nullius-metallurgy-1",
    {"dry-smelting"}),
  productivity_technology(
    "nullius-casting-productivity-1",
    "nullius-dg-d",
    "__base__/graphics/technology/steel-processing.png",
    "nullius-metalworking-1",
    {"machine-casting"}),
})

-- Titanium rocket stages pay off only with Vulcanus titanium; with Nauvis
-- synthetic rutile they cost more ore than the default stage.
data:extend({{
  type = "technology",
  name = "nullius-titanium-rocket-structures",
  icons = {
    {icon = "__base__/graphics/technology/rocket-silo.png", icon_size = 256},
    {icon = "__angelssmeltinggraphics__/graphics/icons/roll-titanium.png", icon_size = 64,
      scale = 0.8, shift = {36, -36}},
  },
  order = "nullius-dg-tirs",
  prerequisites = {"nullius-rocket-science-2", "nullius-volcanic-titanium-metallurgy"},
  effects = {
    {type = "unlock-recipe", recipe = "nullius-titanium-rocket-stage"},
  },
  unit = launch_research("nullius-metallurgic-pack"),
}})

data:extend({{
  type = "technology", name = "nullius-aluminum-co2-propellant",
  icons = {
    {icon="__base__/graphics/technology/rocket-fuel.png", icon_size=256},
    {icon="__angelspetrochemgraphics__/graphics/icons/molecules/carbon-dioxide.png",
      icon_size=72, scale=0.8, shift={36,-36}},
  },
  order = "nullius-dg-co2",
  prerequisites = {"nullius-rocket-science-1", "nullius-pneumatic-technology"},
  effects = {
    {type="unlock-recipe", recipe="nullius-aluminum-co2-rocket-fuel"},
    {type="unlock-recipe", recipe="nullius-boxed-aluminum-co2-rocket-fuel"},
  },
  unit = launch_research("nullius-metallurgic-pack"),
}})

-- Vulcanus-only variants of ordinary recipes unlock with Vulcanus research after the
-- ordinary research, never with the ordinary research itself.
local VULCANUS = {research = "nullius-pneumatic-technology", pack = "nullius-metallurgic-pack"}
data:extend({
  variant_research("nullius-vulcanus-geology-2", "nullius-df-zs-1", VULCANUS,
    "nullius-limestone-processing-1", {"nullius-geology-pack-vulcanus-2"}),
  variant_research("nullius-vulcanus-climatology-2", "nullius-df-zs-2", VULCANUS,
    "nullius-pressure-containment", {"nullius-climatology-pack-vulcanus-2"}),
  variant_research("nullius-vulcanus-argon", "nullius-df-zg-argon", VULCANUS,
    "nullius-air-separation-2", {"nullius-vulcanus-residual-gas"}),
  variant_research("nullius-volcanic-gas-decompression", "nullius-df-zg-decompression", VULCANUS,
    "nullius-sulfur-processing-2", {"nullius-decompress-volcanic-gas"}),
  variant_research("nullius-high-temperature-resin", "nullius-df-zr-resin", VULCANUS,
    "nullius-organic-chemistry-5", {"nullius-high-temperature-resin"}),
})
-- The alignment startup setting decides whether alignment research exists.
if data.raw.technology["nullius-alignment-1"] then
  data:extend({variant_research("nullius-vulcanus-alignment", "nullius-yn-vulcanus", VULCANUS,
    "nullius-alignment-1", {"nullius-align-identification-card-vulcanus"})})
end

-- Boxed Vulcanus-only recipes unlock with Vulcanus research after the mass production
-- tier that boxes their ordinary counterparts, never with the Nauvis tier itself.
local function vulcanus_bulk(name, order, icon, prerequisites, recipes)
  local effects = {}
  for _, recipe in ipairs(recipes) do effects[#effects + 1] = {type = "unlock-recipe", recipe = recipe} end
  return {
    type = "technology", name = name, order = order, icon = icon, icon_size = icon:find("brick%-clay") and 32 or 256,
    effects = effects, prerequisites = prerequisites,
    unit = {count = 10, time = 45, ingredients = {
      {"nullius-metallurgic-pack", 40}, {"nullius-geology-pack", 4}, {"nullius-climatology-pack", 4},
      {"nullius-mechanical-pack", 4}, {"nullius-electrical-pack", 4}, {"nullius-chemical-pack", 4},
    }},
  }
end
local parts_icon = "__base__/graphics/technology/automation-2.png"
data:extend({
  vulcanus_bulk("nullius-bulk-water-quenching", "nullius-df-zab-bulk",
    "__base__/graphics/technology/advanced-material-processing-2.png",
    {"nullius-water-quenching", "nullius-mass-production-4"}, {
      "nullius-boxed-quenched-iron-plate", "nullius-boxed-quenched-iron-rod",
      "nullius-boxed-quenched-aluminum-plate", "nullius-boxed-quenched-aluminum-rod",
    }),
  vulcanus_bulk("nullius-bulk-polymer-free-parts-1", "nullius-df-zp-bulk-1", parts_icon,
    {"nullius-pneumatic-technology", "nullius-mass-production-5"}, {
      "nullius-boxed-motor-2-vulcanus", "nullius-boxed-barrel-vulcanus",
      "nullius-boxed-logic-circuit-vulcanus", "nullius-boxed-capacitor-vulcanus", "nullius-boxed-filter-1-vulcanus",
      "nullius-boxed-splitter-1-vulcanus", "nullius-boxed-insulated-wire-vulcanus",
      "nullius-boxed-one-way-valve-vulcanus", "nullius-boxed-pump-2-vulcanus", "nullius-boxed-display-panel-vulcanus",
      "nullius-boxed-repair-pack-vulcanus", "nullius-boxed-rail-vulcanus", "nullius-boxed-antenna-vulcanus",
      "nullius-boxed-inserter-3-vulcanus", "nullius-boxed-power-switch-vulcanus",
    }),
  -- Boxed optical cable and solar panels take local epoxy and argon.
  vulcanus_bulk("nullius-bulk-polymer-free-parts-2", "nullius-df-zp-bulk-2", parts_icon,
    {"nullius-bulk-polymer-free-parts-1", "nullius-mass-production-6", "nullius-high-temperature-resin",
      "nullius-vulcanus-argon"}, {
      "nullius-boxed-transformer-vulcanus", "nullius-boxed-belt-2-vulcanus", "nullius-boxed-battery-1-vulcanus",
      "nullius-boxed-optical-cable-vulcanus", "nullius-boxed-thermite-explosive",
    }),
  vulcanus_bulk("nullius-bulk-polymer-free-parts-3", "nullius-df-zp-bulk-3", parts_icon,
    {"nullius-bulk-polymer-free-parts-2", "nullius-mass-production-7"}, {
      "nullius-boxed-medium-tank-2-vulcanus", "nullius-boxed-levitation-field-1-vulcanus",
      "nullius-boxed-solar-panel-1-vulcanus",
    }),
  vulcanus_bulk("nullius-bulk-vulcanus-science", "nullius-df-zs-bulk",
    "__base__/graphics/technology/research-speed.png",
    {"nullius-vulcanus-geology-2", "nullius-vulcanus-climatology-2", "nullius-mass-production-7"}, {
      "nullius-boxed-geology-pack-vulcanus-2", "nullius-boxed-climatology-pack-vulcanus-2",
    }),
})
