local icon_dir = "__space-age__/graphics/icons/"
local planet = data.raw.planet["nullius-gleba"]
local gleba_only = {{property = "nullius-hydrogen-sulfide", min = 1}}

local probe = {
  type = "technology", name = "nullius-probe-gleba", order = "nullius-dg",
  icon = planet.icon, icon_size = 64,
  prerequisites = {"nullius-interplanetary-signal-acquisition", "nullius-organic-chemistry-1"},
  effects = {{type = "unlock-space-location", space_location = planet.name}},
  unit = {count = 40, time = 20, ingredients = {
    {"nullius-geology-pack", 1}, {"nullius-climatology-pack", 1},
    {"nullius-mechanical-pack", 1}, {"nullius-electrical-pack", 1},
  }},
}
-- Researched on Nauvis before transfer, as Pneumatic Technology and Primitive
-- Filtration are. Geology 2 supplies the crushed-mineral assays it builds on;
-- Alkali Processing supplies causticization for Gleba sodium hydroxide, and its
-- Nitrogen Chemistry 1 the ammonia for single-cell protein off Gleba.
local nutrient = {
  type = "technology", name = "nullius-nutrient-technology", order = "nullius-dga",
  icon = icon_dir .. "nutrients.png", icon_size = 64,
  prerequisites = {probe.name, "nullius-geology-2", "nullius-alkali-processing"},
  effects = {
    {type = "nothing", effect_description = {"technology-description.nullius-bioreactor-1"}},
    {type = "unlock-recipe", recipe = "nullius-single-cell-protein"},
  },
  unit = {count = 20, time = 15, ingredients = {
    {"nullius-geology-pack", 1}, {"nullius-climatology-pack", 1},
    {"nullius-mechanical-pack", 1}, {"nullius-electrical-pack", 1},
  }},
}
-- Researched on Gleba from the first biochemistry packs, as Wild Strain Cultivation is.
-- The landing loop needs none of it; it opens the local water, acid, gas and polymer chemistry.
local chemistry = {
  type = "technology", name = "nullius-biogeochemistry", order = "nullius-dgab",
  icon = icon_dir .. "biosulfur.png", icon_size = 64,
  prerequisites = {nutrient.name}, effects = {},
  unit = {count = 10, time = 20, ingredients = {{"nullius-biochemistry-pack", 1}}},
}
local cultivation = {
  type = "technology", name = "nullius-wild-strain-cultivation", order = "nullius-dgb",
  icon = icon_dir .. "iron-bacteria-cultivation.png", icon_size = 64,
  prerequisites = {nutrient.name}, effects = {},
  unit = {count = 8, time = 20, ingredients = {{"nullius-biochemistry-pack", 1}}},
}
-- Researched in the biology lab from both Gleba packs. Culture recovers the building blocks
-- of life from its own biomass with Biogeochemistry water and acid; Organic Chemistry 6
-- synthesizes them from industrial feedstocks instead.
local biochemistry = {
  type = "technology", name = "nullius-biochemistry-1", order = "nullius-gc",
  icons = table.deepcopy(data.raw.fluid["nullius-nucleotides"].icons),
  prerequisites = {cultivation.name, chemistry.name}, effects = {},
  unit = {count = 12, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}

data:extend({
  probe, nutrient, chemistry, cultivation, biochemistry,
  {type = "fuel-category", name = "nullius-nutrient"},
  {type = "recipe-category", name = "gleba-hand-sampling"},
  {type = "recipe-category", name = "gleba-crushing"},
  {type = "recipe-category", name = "gleba-culture"},
  {type = "recipe-category", name = "gleba-chemosynthesis"},
  {type = "recipe-category", name = "gleba-roasting"},
})

local function item(name, image, spoil, lifetime, tint)
  local prototype = {
    type = "item", name = "nullius-" .. name,
    icons = {{icon = icon_dir .. image .. ".png", icon_size = 64, tint = tint}},
    subgroup = "biology-material", order = "nullius-g-" .. name, stack_size = 100,
    spoil_result = spoil, spoil_ticks = lifetime,
  }
  data:extend({prototype})
  return prototype
end

item("gleba-rock", "iron-stromatolite")
item("mat-sample", "iron-bacteria-2")
item("crushed-gleba-rock", "tungsten-ore-1")
item("leach-residue", "calcite-2")
item("ferric-concentrate", "tungsten-ore-3")
item("culture-sludge", "spoilage-2")
item("digestate", "burnt-spoilage")
item("iron-sulfide", "tungsten-ore-2")
item("wild-culture", "iron-bacteria", "nullius-culture-sludge", 10 * minute)
item("domesticated-culture", "copper-bacteria", "nullius-culture-sludge", 20 * minute)
local goop = item("nutrient-goop", "nutrients", "nullius-digestate", 15 * minute)
goop.fuel_categories, goop.fuel_value, goop.burnt_result = {"nullius-nutrient"}, "8MJ", "nullius-digestate"

-- Separated from Gleba air. It has no barrel, so it never leaves Gleba and the
-- recipes that take it need no surface condition.
local sulfide_color = {r = 200, g = 190, b = 60}
data:extend({{
  type = "fluid", name = "nullius-hydrogen-sulfide",
  icons = angelsLegacy.functions.create_gas_fluid_icon(nil,
    {element_tint["sulfur"], element_tint["hydrogen"], element_tint["hydrogen"]}),
  subgroup = "air-filtration", order = "nullius-bi", base_color = sulfide_color, flow_color = sulfide_color,
  heat_capacity = "0.04kJ", default_temperature = 25, max_temperature = 100, gas_temperature = 0,
  auto_barrel = false,
}})

-- A short name means the Nullius item when one exists, otherwise the base game item.
local function item_exists(id) return data.raw.item[id] or data.raw.tool[id] end
local function item_id(name)
  local id = item_exists("nullius-" .. name) and ("nullius-" .. name) or name
  assert(item_exists(id), "Unknown Gleba recipe item: " .. name)
  return id
end

-- A short name means a Nullius fluid when one exists, otherwise an item. An optional third
-- entry adds product fields such as a probability.
local function stacks(list)
  local result = {}
  for _, pair in ipairs(list) do
    local fluid = "nullius-" .. pair[1]
    local stack = data.raw.fluid[fluid] and {type = "fluid", name = fluid, amount = pair[2]}
      or {type = "item", name = item_id(pair[1]), amount = pair[2]}
    for key, value in pairs(pair[3] or {}) do stack[key] = value end
    result[#result + 1] = stack
  end
  return result
end

local function unlock(tech, recipe)
  table.insert(tech.effects, {type = "unlock-recipe", recipe = recipe})
end

local function recipe(tech, name, category, time, ingredients, products, conditions)
  local id = "nullius-" .. name
  local results = stacks(products)
  local prototype = {
    type = "recipe", name = id, categories = {category}, enabled = false, energy_required = time,
    ingredients = stacks(ingredients), results = results, main_product = results[1] and results[1].name,
    localised_name = {"recipe-name." .. id}, allow_productivity = false, allow_decomposition = false,
    surface_conditions = conditions and table.deepcopy(conditions) or nil,
  }
  data:extend({prototype})
  unlock(tech, id)
  return prototype
end

recipe(nutrient, "isolate-wild-culture", "gleba-hand-sampling", 12,
  {{"mat-sample", 3}}, {{"wild-culture", 2}, {"nutrient-goop", 4}}, gleba_only)
recipe(nutrient, "gleba-rock-crushing", "gleba-crushing", 2,
  {{"gleba-rock", 1}}, {{"crushed-gleba-rock", 4}})
recipe(nutrient, "gleba-stone", "gleba-crushing", 2,
  {{"gleba-rock", 2}}, {{"stone", 4}})
-- Leach residue is mostly silica sand.
recipe(nutrient, "gleba-sand", "gleba-crushing", 2,
  {{"leach-residue", 2}}, {{"sand", 2}})
-- Fresh mat samples carry the wild community, so the culture they grow is fresh; the
-- inoculum only starts it.
recipe(nutrient, "wild-culture-propagation", "gleba-culture", 6,
  {{"wild-culture", 1}, {"mat-sample", 2}}, {{"wild-culture", 4, {always_fresh = true}}}, gleba_only)
recipe(nutrient, "gleba-rock-leaching", "gleba-culture", 4,
  {{"crushed-gleba-rock", 2}, {"wild-culture", 1}}, {{"leach-residue", 2}, {"ferric-concentrate", 2}})
-- Fixation takes all its carbon from rock. Recycling returns spent goop with a
-- carbon loss, so it always consumes more digestate than its goop later leaves.
recipe(nutrient, "gleba-chemosynthesis", "gleba-chemosynthesis", 10,
  {{"crushed-gleba-rock", 4}, {"wild-culture", 1}}, {{"nutrient-goop", 2}})
recipe(nutrient, "gleba-digestate-recycling", "gleba-chemosynthesis", 10,
  {{"digestate", 5}, {"crushed-gleba-rock", 1}, {"wild-culture", 1}}, {{"nutrient-goop", 4}})
recipe(nutrient, "gleba-sludge-digestion", "gleba-culture", 4,
  {{"culture-sludge", 2}}, {{"digestate", 1}})
-- Assay packs cost bootstrap-grade time and materials, as the first metallurgic
-- and electromagnetic packs do.
recipe(nutrient, "gleba-biochemistry", "gleba-culture", 30,
  {{"wild-culture", 3}, {"leach-residue", 3}, {"ferric-concentrate", 2}}, {{"biochemistry-pack", 1}})
recipe(nutrient, "gleba-iron-reduction", "gleba-roasting", 4,
  {{"ferric-concentrate", 2}, {"nutrient-goop", 1}}, {{"iron-ingot", 3}})
recipe(nutrient, "gleba-silica", "gleba-roasting", 4,
  {{"leach-residue", 2}}, {{"silica", 3}})

-- Gleba chemistry takes its oxygen from the rock's ferric oxide, sulfate and carbonate.
-- Hydrogen sulfide separated from Gleba air supplies sulfur and hydrogen; reduced iron
-- ends as iron sulfide, which smelts back to iron.
recipe(chemistry, "gleba-sulfidation", "gleba-chemosynthesis", 8,
  {{"ferric-concentrate", 2}, {"hydrogen-sulfide", 30}}, {{"water", 30}, {"iron-sulfide", 1}})
recipe(chemistry, "gleba-acid-liquor", "gleba-culture", 8,
  {{"ferric-concentrate", 2}, {"water", 10}, {"hydrogen-sulfide", 10}, {"wild-culture", 1}},
  {{"acid-sulfuric", 20}, {"iron-sulfide", 1}})
-- Bacteria split hydrogen sulfide into Gleba's only hydrogen without electricity and
-- deposit the sulfur.
recipe(chemistry, "gleba-hydrogen-sulfide-splitting", "gleba-chemosynthesis", 4,
  {{"hydrogen-sulfide", 40}}, {{"hydrogen", 40}, {"sulfur", 1}})
-- Sulfur oxidizers turn the deposited sulfur into acid on ferric iron. Per ferric
-- concentrate this yields more acid than acid liquor; per hydrogen sulfide, less.
recipe(chemistry, "gleba-sulfur-oxidation", "gleba-culture", 8,
  {{"sulfur", 1}, {"ferric-concentrate", 2}, {"water", 20}, {"wild-culture", 1}}, {{"acid-sulfuric", 40}})
recipe(chemistry, "gleba-iron-sulfide-reduction", "gleba-roasting", 4,
  {{"iron-sulfide", 2}, {"nutrient-goop", 1}}, {{"iron-ingot", 3}})
-- Acid liquor neutralized on the rock's carbonate is Gleba's carbon dioxide.
recipe(chemistry, "gleba-neutralization", "gleba-chemosynthesis", 6,
  {{"crushed-gleba-rock", 4}, {"acid-sulfuric", 20}},
  {{"carbon-dioxide", 20}, {"gypsum", 2}, {"leach-residue", 2}})
-- Gypsum decomposition, the oxygen source, is common chemistry unlocked here too.
unlock(chemistry, "nullius-gypsum-decomposition")
-- Gleba cannot vent sulfur dioxide; hydrogen sulfide reduces it onto iron.
recipe(chemistry, "gleba-sulfur-dioxide-reduction", "gleba-chemosynthesis", 6,
  {{"sulfur-dioxide", 10}, {"hydrogen-sulfide", 20}, {"ferric-concentrate", 1}},
  {{"water", 20}, {"iron-sulfide", 1}})
-- Bacteria store fixed carbon as a polyester that serves as ordinary plastic, and in
-- small amounts as polyisoprene rubber. Like every polymer, neither can be made in a hot
-- environment.
local cool_only = {{property = "nullius-ambient-temperature", max = 50}}
recipe(chemistry, "gleba-bioplastic", "gleba-culture", 10,
  {{"wild-culture", 1}, {"nutrient-goop", 2}, {"carbon-dioxide", 20}}, {{"plastic", 2}}, cool_only)
recipe(chemistry, "gleba-rubber", "gleba-culture", 20,
  {{"wild-culture", 1}, {"nutrient-goop", 4}, {"carbon-dioxide", 30}}, {{"rubber", 1}}, cool_only)
-- Graphite from fixed carbon leaves the goop carbon loop.
recipe(chemistry, "gleba-digestate-pyrolysis", "gleba-chemosynthesis", 4,
  {{"digestate", 5}}, {{"graphite", 1}, {"carbon-dioxide", 10}})
recipe(cultivation, "domesticate-wild-culture", "gleba-culture", 8,
  {{"wild-culture", 2}}, {{"domesticated-culture", 1}})
recipe(cultivation, "gleba-microbiology", "gleba-culture", 30,
  {{"wild-culture", 2}, {"domesticated-culture", 2}, {"glass", 1}}, {{"microbiology-pack", 1}})
unlock(cultivation, "nullius-biology-lab")
-- Hydrolysis and autolysis of domesticated culture. A pack from these extracts takes less
-- wild culture and machine time than the assay.
recipe(biochemistry, "culture-sugar", "gleba-culture", 4,
  {{"domesticated-culture", 1}, {"acid-sulfuric", 5}}, {{"sugar", 3}})
recipe(biochemistry, "culture-amino-acids", "gleba-culture", 4,
  {{"domesticated-culture", 1}, {"acid-sulfuric", 10}}, {{"amino-acids", 20}})
recipe(biochemistry, "culture-fatty-acids", "gleba-culture", 4,
  {{"domesticated-culture", 1}, {"nutrient-goop", 1}}, {{"fatty-acids", 20}})
recipe(biochemistry, "culture-nucleotides", "gleba-culture", 6,
  {{"domesticated-culture", 1}, {"water", 10}}, {{"nucleotides", 10}})
-- The higher-yield pack takes three fluids, so it runs in a chemical plant.
recipe(biochemistry, "biochemistry-pack-2", "basic-chemistry", 15,
  {{"sugar", 1}, {"amino-acids", 10}, {"fatty-acids", 10}, {"nucleotides", 5}},
  {{"biochemistry-pack", 2}})

-- Diazotrophs fix nitrogen from Gleba air into ammonia on goop; no hydrogen or
-- compressor is involved.
recipe(chemistry, "gleba-nitrogen-fixation", "gleba-culture", 8,
  {{"nitrogen", 60}, {"water", 20}, {"nutrient-goop", 1}, {"wild-culture", 1}}, {{"ammonia", 40}})

-- Bacteria leach aluminum from the aluminosilicate in leach residue with organic acids
-- made from goop, so local aluminum costs fixed carbon. The ordinary recipes turn the
-- hydroxide into alumina, metal, capacitors, insulated wire and cement.
recipe(chemistry, "gleba-aluminum-leaching", "gleba-culture", 8,
  {{"leach-residue", 6}, {"nutrient-goop", 2}, {"wild-culture", 1}, {"water", 20}},
  {{"aluminum-hydroxide", 2}, {"sand", 3}})
-- Gleba has no electrolysis, so its salt, soda ash and hydrogen chloride come from
-- leach residue before Sodium Processing and Sulfur Processing 2 open them elsewhere.
for _, name in ipairs({"nullius-leach-residue-washing", "nullius-sodium-sulfate", "nullius-hydrochloric-stripping"}) do
  unlock(chemistry, name)
end

-- Gleba geology samples the rock fractions and climatology the separated air; the
-- ordinary recipes need ores, seawater or volcanic gas that Gleba lacks. Bulk
-- Biogeochemistry, after Mass Production 7, unlocks each boxed recipe.
local bulk_chemistry = {
  type = "technology", name = "nullius-bulk-biogeochemistry", order = "nullius-dgab-bulk",
  icon = icon_dir .. "biosulfur.png", icon_size = 64,
  prerequisites = {chemistry.name, "nullius-mass-production-7"}, effects = {},
  unit = {count = 10, time = 45, ingredients = {
    {"nullius-biochemistry-pack", 40}, {"nullius-geology-pack", 4}, {"nullius-climatology-pack", 4},
    {"nullius-mechanical-pack", 4}, {"nullius-electrical-pack", 4}, {"nullius-chemical-pack", 4},
  }},
}
data:extend({bulk_chemistry})
local make_boxed = require("prototypes.boxed_recipes").make_boxed
local function pack(name, category, time, ingredients)
  local pack_name = name:match("^(.-)%-gleba$")
  local loose = recipe(chemistry, name, category, time, ingredients, {{pack_name, 1}})
  local boxed = make_boxed(loose, {category = category, subgroup = "boxed-science"})
  data:extend({boxed})
  unlock(bulk_chemistry, boxed.name)
end
pack("geology-pack-gleba", "gleba-crushing", 8, {{"stone", 2}, {"sand", 2}, {"gypsum", 1}})
pack("climatology-pack-gleba", "nullius-water-treatment", 10, {{"nitrogen", 180}, {"hydrogen-sulfide", 60}})

-- Off Gleba, spent and spoiled goop dissolves into sludge. Gleba recycles its digestate
-- into goop instead; sludge filtration there would turn fuel waste into free minerals.
data:extend({{
  type = "recipe", name = "nullius-digestate-dissolution",
  localised_name = {"recipe-name.nullius-digestate-dissolution"},
  icon = icon_dir .. "burnt-spoilage.png", icon_size = 64,
  categories = {"nullius-water-treatment"}, subgroup = "biology-material", order = "nullius-gz-digestate",
  enabled = false, energy_required = 2,
  ingredients = {{type = "item", name = "nullius-digestate", amount = 5}, {type = "fluid", name = "nullius-water", amount = 50}},
  results = {{type = "fluid", name = "nullius-sludge", amount = 50}}, main_product = "nullius-sludge",
  allow_productivity = false, allow_decomposition = false,
  surface_conditions = {{property = "nullius-hydrogen-sulfide", max = 0}},
}})
unlock(nutrient, "nullius-digestate-dissolution")

-- Gleba air is nitrogen and hydrogen sulfide, without the carbon dioxide of
-- ordinary air, so it is its own fluid and ordinary air recipes never take it.
-- Nutrient air filters make it; a fixed recipe ignores recipe surface conditions.
local air_icons = angelsLegacy.functions.create_gas_fluid_icon(nil,
  {element_tint["nitrogen"], element_tint["sulfur"], element_tint["nitrogen"]})
local air_color = {r = 150, g = 170, b = 60}
-- Gleba vents its own air and hydrogen sulfide as other planets vent air.
local function gas_void(fluid)
  local void = table.deepcopy(assert(data.raw.recipe["nullius-void-air"]))
  local prototype = assert(data.raw.fluid[fluid])
  void.name, void.icons = "nullius-void-" .. fluid:gsub("^nullius%-", ""), table.deepcopy(prototype.icons)
  void.crafting_machine_tint = {primary = prototype.flow_color}
  void.ingredients = {{type = "fluid", name = fluid, amount = 200}}
  return void
end
data:extend({
  {
    type = "fluid", name = "nullius-gleba-air", icons = air_icons,
    subgroup = "air-filtration", order = "nullius-bg", base_color = air_color, flow_color = air_color,
    heat_capacity = "0.04kJ", default_temperature = 25, max_temperature = 100, gas_temperature = 0,
    -- Nothing ships Gleba air yet, so it has no barrel.
    auto_barrel = false,
  },
  {
    type = "recipe", name = "nullius-gleba-air", localised_name = {"fluid-name.nullius-gleba-air"},
    enabled = true, hide_from_player_crafting = true, categories = {"air-filtration"},
    subgroup = "air-filtration-recipe", order = "nullius-bg", energy_required = 3, ingredients = {},
    results = {{type = "fluid", name = "nullius-gleba-air", amount = 150}}, main_product = "nullius-gleba-air",
  },
  {
    type = "recipe", name = "nullius-gleba-air-separation",
    localised_name = {"recipe-name.nullius-gleba-air-separation"},
    icons = table.deepcopy(air_icons),
    enabled = true, allow_decomposition = false, categories = {"distillation"},
    subgroup = "air-filtration-recipe", order = "nullius-bh",
    crafting_machine_tint = {primary = air_color}, energy_required = 1,
    ingredients = {{type = "fluid", name = "nullius-gleba-air", amount = 150}},
    results = {
      {type = "fluid", name = "nullius-nitrogen", amount = 90},
      {type = "fluid", name = "nullius-hydrogen-sulfide", amount = 30},
    },
    surface_conditions = table.deepcopy(gleba_only),
  },
})
data:extend({gas_void("nullius-gleba-air"), gas_void("nullius-hydrogen-sulfide")})

-- Silica replaces plastic, as on Vulcanus, in the first motors and in the filters for the
-- air filter and distillery that precede Gleba plastic. Every other machine and
-- intermediate uses its ordinary recipe with local aluminum, plastic and silicon.
local silica_tech = {["nullius-motor-1-gleba"] = nutrient, ["nullius-filter-1-gleba"] = chemistry}
for _, substituted in ipairs(require("prototypes.planet.silica-substitutions")("-gleba", gleba_only, {})) do
  substituted.enabled = false
  data:extend({substituted})
  unlock(assert(silica_tech[substituted.name], "no Gleba research for " .. substituted.name), substituted.name)
end

-- Strain Isolation enriches the native strains out of wild culture on selective inputs.
-- Breeding is probabilistic: enrichment and propagation give their strain by chance and,
-- by chance, an overgrowth strain that only sterilization removes. Enrichment gives fresh
-- stock; propagated stock inherits its parent's age, so every line descended from one
-- enrichment shares its spoil clock and degenerates into overgrowth strain unless fresh
-- enriched stock keeps joining it.
local gleba_strains = require("shared.gleba-strains")
local strain_isolation = {
  type = "technology", name = "nullius-strain-isolation", order = "nullius-gca",
  icon = icon_dir .. "copper-bacteria-cultivation.png", icon_size = 64,
  prerequisites = {biochemistry.name}, effects = {},
  unit = {count = 10, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}
data:extend({strain_isolation})

local strain_icons = {
  ["sulfur-oxidizer"] = {"iron-bacteria-3", {r = 1, g = 0.95, b = 0.45}},
  ["iron-reducer"] = {"iron-bacteria-1", {r = 1, g = 0.7, b = 0.55}},
  ["sulfate-reducer"] = {"copper-bacteria-1", {r = 0.7, g = 0.85, b = 1}},
  ["purple-phototroph"] = {"copper-bacteria-2", {r = 0.85, g = 0.55, b = 1}},
  ["methanogen"] = {"copper-bacteria-3", {r = 0.75, g = 1, b = 0.75}},
}
for _, strain in ipairs(gleba_strains.strains) do
  local look = assert(strain_icons[strain], "no icon for strain " .. strain)
  item(strain, look[1], gleba_strains.overgrowth, 10 * minute, look[2])
end
-- Spoiling into itself, the overgrowth strain never leaves on its own; its spoil trigger
-- grows and spreads it in chests and on belts.
local overgrowth = item("overgrowth-strain", "copper-bacteria", gleba_strains.overgrowth, 10 * minute,
  {r = 1, g = 0.35, b = 0.3})
overgrowth.spoil_to_trigger_result = {items_per_trigger = 1, trigger = {type = "direct",
  action_delivery = {type = "instant", source_effects = {
    {type = "script", effect_id = gleba_strains.overgrowth_effect},
  }}}}
assert(overgrowth.name == gleba_strains.overgrowth)

local ENRICHED = {independent_probability = 0.6, always_fresh = true}
local ENRICHMENT_OVERGROWTH = {independent_probability = 0.5, always_fresh = true}
local PROPAGATED = {independent_probability = 0.8}
local PROPAGATION_OVERGROWTH = {independent_probability = 0.1}
local function enrich(strain, category, ingredients)
  table.insert(ingredients, 1, {"wild-culture", 4})
  recipe(strain_isolation, strain .. "-enrichment", category, 12, ingredients,
    {{strain, 3, ENRICHED}, {"overgrowth-strain", 1, ENRICHMENT_OVERGROWTH}})
end
-- A product's age is the count-weighted age of its spoiling ingredients, so a spoiling
-- feed would rejuvenate the line.
local function propagate(strain, category, time, feed)
  for _, entry in ipairs(feed) do
    if not data.raw.fluid["nullius-" .. entry[1]] then
      assert(not data.raw.item[item_id(entry[1])].spoil_ticks, "propagation feed spoils: " .. entry[1])
    end
  end
  table.insert(feed, 1, {strain, 1})
  recipe(strain_isolation, strain .. "-propagation", category, time, feed,
    {{strain, 3, PROPAGATED}, {"overgrowth-strain", 1, PROPAGATION_OVERGROWTH}})
end
-- Acidithiobacillus grows on the iron sulfide that sulfidation leaves.
enrich("sulfur-oxidizer", "gleba-culture", {{"iron-sulfide", 2}, {"water", 20}})
propagate("sulfur-oxidizer", "gleba-culture", 8, {{"iron-sulfide", 1}, {"water", 10}})
-- Geobacter respires ferric iron on organic carbon: goop to start, digestate to grow on.
enrich("iron-reducer", "gleba-culture", {{"ferric-concentrate", 2}, {"nutrient-goop", 1}})
propagate("iron-reducer", "gleba-culture", 8, {{"ferric-concentrate", 1}, {"digestate", 2}})
-- Desulfovibrio respires gypsum sulfate the same way.
enrich("sulfate-reducer", "gleba-culture", {{"gypsum", 2}, {"nutrient-goop", 1}})
propagate("sulfate-reducer", "gleba-culture", 8, {{"gypsum", 1}, {"digestate", 2}})
-- Purple bacteria fix carbon dioxide with light and hydrogen sulfide, so they grow in
-- hydro plants and make sulfur instead of oxygen.
enrich("purple-phototroph", "nullius-water-treatment", {{"hydrogen-sulfide", 20}, {"carbon-dioxide", 20}})
propagate("purple-phototroph", "nullius-water-treatment", 16, {{"hydrogen-sulfide", 10}, {"carbon-dioxide", 10}})
-- Methanogens live on hydrogen and carbon dioxide.
enrich("methanogen", "gleba-culture", {{"hydrogen", 40}, {"carbon-dioxide", 10}})
propagate("methanogen", "gleba-culture", 8, {{"hydrogen", 40}, {"carbon-dioxide", 10}})

-- The sulfur oxidizer fixes more goop per rock than wild culture.
recipe(strain_isolation, "enriched-chemosynthesis", "gleba-chemosynthesis", 10,
  {{"crushed-gleba-rock", 4}, {"sulfur-oxidizer", 1}}, {{"nutrient-goop", 3}})
-- Oxygen from gypsum decomposition and phototrophs has no void on Gleba; oxidizing
-- the sulfur from hydrogen sulfide splitting consumes any amount of it.
recipe(strain_isolation, "aerobic-sulfur-oxidation", "gleba-culture", 8,
  {{"sulfur", 1}, {"oxygen", 30}, {"water", 20}, {"sulfur-oxidizer", 1}}, {{"acid-sulfuric", 40}})
-- Iron reducers turn ferric oxide into magnetite, Gleba's iron oxide.
recipe(strain_isolation, "iron-biomineralization", "gleba-culture", 8,
  {{"ferric-concentrate", 4}, {"nutrient-goop", 1}, {"iron-reducer", 1}},
  {{"iron-oxide", 3}, {"carbon-dioxide", 10}})
-- Sulfate reduction returns gypsum to hydrogen sulfide and leaves its carbon as limestone.
recipe(strain_isolation, "sulfate-reduction", "gleba-chemosynthesis", 8,
  {{"gypsum", 4}, {"nutrient-goop", 2}, {"sulfate-reducer", 1}},
  {{"limestone", 4}, {"hydrogen-sulfide", 40}, {"water", 20}})
-- Light-limited goop from carbon dioxide, without ferric rock.
recipe(strain_isolation, "phototroph-goop", "nullius-water-treatment", 20,
  {{"carbon-dioxide", 40}, {"hydrogen-sulfide", 40}, {"purple-phototroph", 1}},
  {{"nutrient-goop", 3}, {"sulfur", 1}})
recipe(strain_isolation, "methanogenesis", "gleba-chemosynthesis", 8,
  {{"hydrogen", 80}, {"carbon-dioxide", 20}, {"methanogen", 1}}, {{"methane", 20}, {"water", 40}})
-- A panel of every strain gives more microbiology packs per machine second than the assay.
local panel = {{"glass", 1}}
for _, strain in ipairs(gleba_strains.strains) do panel[#panel + 1] = {strain, 1} end
recipe(strain_isolation, "strain-microbiology", "gleba-culture", 30, panel, {{"microbiology-pack", 3}})
-- Heat kills the overgrowth strain. Dead culture would digest back into goop and turn
-- growth into a carbon source, so nothing remains. Ordinary furnaces and their nutrient
-- mode both run it.
local sterilization = recipe(strain_isolation, "overgrowth-sterilization", "dry-smelting", 2,
  {{"overgrowth-strain", 1}}, {})
sterilization.icons = table.deepcopy(overgrowth.icons)
sterilization.subgroup, sterilization.order = "biology-material", "nullius-g-overgrowth-sterilization"

-- Strain Selection screens the sulfur oxidizer under acid for a selected grade. Selected
-- stock keeps its parent's age, drifts back to the base strain by chance and fixes enough
-- goop per batch to feed a tier 2 or 3 bioreactor.
local strain_selection = {
  type = "technology", name = "nullius-strain-selection", order = "nullius-gcb",
  icons = {{icon = icon_dir .. "copper-bacteria-cultivation.png", icon_size = 64, tint = {r = 1, g = 0.8, b = 0.3}}},
  prerequisites = {strain_isolation.name}, effects = {},
  unit = {count = 10, time = 30, ingredients = {{"nullius-microbiology-pack", 1}}},
}
data:extend({strain_selection})
local SELECTED = gleba_strains.selected
item(SELECTED, "iron-bacteria-3", gleba_strains.overgrowth, 10 * minute, {r = 1, g = 0.75, b = 0.2})
local CONTAMINATED = {independent_probability = 0.02}
recipe(strain_selection, "sulfur-oxidizer-screening", "gleba-culture", 12,
  {{"sulfur-oxidizer", 4}, {"acid-sulfuric", 20}},
  {{SELECTED, 1, {independent_probability = 0.1}}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
recipe(strain_selection, "selected-sulfur-oxidizer-propagation", "gleba-culture", 8,
  {{SELECTED, 1}, {"iron-sulfide", 1}, {"water", 10}},
  {{SELECTED, 3, {independent_probability = 0.9}}, {"sulfur-oxidizer", 1, {independent_probability = 0.1}},
    {"overgrowth-strain", 1, CONTAMINATED}})
recipe(strain_selection, "selected-chemosynthesis", "gleba-chemosynthesis", 10,
  {{"crushed-gleba-rock", 15}, {SELECTED, 1}}, {{"nutrient-goop", 30}})
