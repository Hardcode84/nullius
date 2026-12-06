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

-- Separated from Gleba air, or reduced from gypsum by the sulfate reducer in any
-- bioreactor. It has no barrel, so it leaves Gleba only as the strain that makes it,
-- and the recipes that take it need no surface condition.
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
  -- Without tech, the research that unlocks the recipe is defined in technology.lua.
  if tech then unlock(tech, id) end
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
-- The higher-yield pack takes three fluids, so it runs in a chemical plant. It runs only on
-- Gleba, so industrial biomolecules elsewhere still go through the industrial pack.
recipe(biochemistry, "biochemistry-pack-2", "basic-chemistry", 15,
  {{"sugar", 1}, {"amino-acids", 10}, {"fatty-acids", 10}, {"nucleotides", 5}},
  {{"biochemistry-pack", 2}}, gleba_only)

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
-- The same organic-acid leaching recovers metals from tailings on any planet. Wild culture
-- grows only from Gleba mats, so other planets keep importing it. Dust leaching burns more
-- goop per hydroxide than leach residue does, so it never cheapens Gleba aluminum.
local tailings = {
  type = "technology", name = "nullius-tailings-bioleaching", order = "nullius-gcc",
  icon = "__space-age__/graphics/technology/bacteria-cultivation.png", icon_size = 256,
  prerequisites = {biochemistry.name, "nullius-waste-reclamation"}, effects = {},
  unit = {count = 20, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}
data:extend({tailings})
-- Each recipe shows its tailing with the culture in the corner, since two share a main product.
-- Nullius gives a recipe that refuses productivity a zero productivity cap, which blocks
-- research productivity as well, so these allow it and take the bioreactor tier bonus and
-- productivity modules too. Productivity multiplies only the
-- recovered metal. Gravel leaches to ore and dust, dust disposes to sludge, sludge leaches to
-- ore and bauxite whose flotation returns sludge, and smelting the ore returns gravel; with
-- every other step at the best machine productivity, that loop gains material once the metal
-- multiplier passes 3.78. The cap keeps the multiplier at 2.5.
local recovered_metals = {["nullius-crushed-iron-ore"] = true, ["nullius-crushed-bauxite"] = true,
  ["nullius-aluminum-hydroxide"] = true}
local function bioleaching(name, time, tailing, ingredients, products)
  local prototype = recipe(tailings, name, "gleba-culture", time, ingredients, products)
  prototype.allow_productivity = true
  prototype.maximum_productivity = 1.5
  for _, product in pairs(prototype.results) do
    if not recovered_metals[product.name] then product.ignored_by_productivity = product.amount end
  end
  local source = assert(data.raw.fluid[tailing] or data.raw.item[tailing], "Unknown tailing: " .. tailing)
  prototype.icons = source.icons and table.deepcopy(source.icons)
    or {{icon = source.icon, icon_size = source.icon_size or 64}}
  table.insert(prototype.icons, {icon = icon_dir .. "iron-bacteria.png", icon_size = 64, scale = 0.25, shift = {8, -8}})
end
bioleaching("sludge-bioleaching", 30, "nullius-sludge",
  {{"sludge", 200}, {"nutrient-goop", 2}, {"wild-culture", 1}},
  {{"crushed-iron-ore", 6}, {"crushed-bauxite", 4}, {"wastewater", 150}})
bioleaching("gravel-bioleaching", 8, "nullius-gravel",
  {{"gravel", 10}, {"nutrient-goop", 2}, {"wild-culture", 1}, {"water", 20}},
  {{"crushed-iron-ore", 2}, {"mineral-dust", 7}})
bioleaching("mineral-dust-bioleaching", 10, "nullius-mineral-dust",
  {{"mineral-dust", 10}, {"nutrient-goop", 3}, {"wild-culture", 1}, {"water", 20}},
  {{"aluminum-hydroxide", 2}, {"sand", 6}})
-- Biochemistry packs sink into tailings bioleaching productivity on every planet, as the
-- Vulcanus and Fulgora packs sink into their recipe families. Rock leaching stays out, since
-- its residue carries the carbonate of Gleba's carbon budget, and so does leach-residue
-- aluminum, which allowing productivity would give the bioreactor tier bonus.
local leaching_productivity = {
  type = "technology", name = "nullius-bioleaching-productivity-1", order = "nullius-gcb-productivity",
  icons = util.technology_icon_constant_recipe_productivity("__space-age__/graphics/technology/bacteria-cultivation.png"),
  prerequisites = {tailings.name}, effects = {},
  unit = {count_formula = "100*L^2", ingredients = {{"nullius-biochemistry-pack", 1}}, time = 30},
  max_level = "infinite", upgrade = true,
}
for _, name in ipairs({"nullius-sludge-bioleaching", "nullius-gravel-bioleaching", "nullius-mineral-dust-bioleaching"}) do
  assert(data.raw.recipe[name].allow_productivity, "Bioleaching recipe refuses productivity: " .. name)
  table.insert(leaching_productivity.effects, {type = "change-recipe-productivity", recipe = name, change = 0.01})
end
data:extend({leaching_productivity})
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
-- Gleba vents its own air and hydrogen sulfide as other planets vent air. The air void is
-- already named and marked, so each copy is named and marked for its own fluid.
local function gas_void(fluid)
  local void = table.deepcopy(assert(data.raw.recipe["nullius-void-air"]))
  local prototype = assert(data.raw.fluid[fluid])
  void.name, void.icons = "nullius-void-" .. fluid:gsub("^nullius%-", ""), table.deepcopy(prototype.icons)
  void.crafting_machine_tint = {primary = prototype.flow_color}
  void.ingredients = {{type = "fluid", name = fluid, amount = 200}}
  require("prototypes.void-recipe")(void, "nullius-gas-void")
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

-- Radiogenic argon and helium collect in Gleba air from the decay of potassium and the
-- rock's trace uranium. Gleba Argon follows Air Separation 2, as Vulcanus Argon does, with a
-- second separation that draws them off as residual gas for the ordinary residual and trace
-- separation. Gleba has no ordinary air, so this is its only argon: Gleba research whose
-- local products take argon requires it.
local variant_research = require("prototypes.planet.planet-variant-research")
local separation_2 = table.deepcopy(data.raw.recipe["nullius-gleba-air-separation"])
separation_2.name = "nullius-gleba-air-separation-2"
separation_2.localised_name = {"recipe-name.nullius-gleba-air-separation-2"}
separation_2.enabled, separation_2.order = false, "nullius-bi"
table.insert(separation_2.results, {type = "fluid", name = "nullius-residual-gas", amount = 3})
local gleba_argon = variant_research("nullius-gleba-argon", "nullius-dgab-argon",
  {research = chemistry.name, pack = "nullius-biochemistry-pack"}, "nullius-air-separation-2", {separation_2.name})
data:extend({separation_2, gleba_argon})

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
-- feed would rejuvenate a line that passes its parent's age on. Another line's stock may
-- feed it: that freshness lasts only while the other line is bred.
local line_stock = {}
for _, line in ipairs(gleba_strains.lines) do line_stock["nullius-" .. line.name] = true end
local function assert_lasting(feed, own)
  for _, entry in ipairs(feed) do
    if not data.raw.fluid["nullius-" .. entry[1]] then
      local id = item_id(entry[1])
      assert(not data.raw.item[id].spoil_ticks or (line_stock[id] and id ~= item_id(own)),
        "propagation feed spoils: " .. entry[1])
    end
  end
end
local function propagate(strain, category, time, feed)
  assert_lasting(feed, strain)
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

-- Biology 2 breeds the first living lines from the native strains. A bred origin rolls
-- for fresh stock from its parents and returns part of them; the engineered origin of
-- genome, progenitor and founding is deterministic and bounds an unlucky streak.
-- Propagation passes its parent's age on, so a line ages out unless an origin keeps
-- running. Screening finds a selected grade that only its own recipes use. Until corrosive
-- biofilm exists, the lines' contaminant rolls give overgrowth strain.
local ICONPATH = "__nullius-star__/graphics/icons/"
local biology_2 = {
  type = "technology", name = "nullius-biology-2", order = "nullius-ge",
  icon = ICONPATH .. "algae.png", icon_size = 64,
  prerequisites = {"nullius-biology-1", strain_isolation.name, strain_selection.name}, effects = {},
  unit = {count = 20, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}
data:extend({biology_2})
-- Nauvis algae cultivation keeps its recipes. Bio-harvesting runs only in the third crusher,
-- so spore harvesting and disposal open with Biochemistry 2. The algae pack takes engineered
-- bacteria, which only propagation makes at a sane cost, so it opens there too.
for _, name in ipairs({"algae-genome", "algae-progenitor", "algae", "algae-2"}) do
  unlock(biology_2, "nullius-" .. name)
end

local BRED = {independent_probability = 0.05, always_fresh = true}
local SELECTED_BRED = {independent_probability = 0.15, always_fresh = true}
local SCREENED = {independent_probability = 0.1}
local KEPT = {independent_probability = 0.9}
local REVERTED = {independent_probability = 0.1}
local FOUNDED = {always_fresh = true}
local LINE_LIFETIME = 10 * minute
local GENOME_LIFETIME, PROGENITOR_LIFETIME = 60 * minute, 30 * minute

local function genome_icons(organism)
  return {{icon = organism.icons[1].icon, icon_size = 64, scale = 0.5, tint = organism.icons[1].tint},
    {icon = ICONPATH .. "genome.png", icon_size = 64, scale = 0.4}}
end
local function progenitor_icons(organism)
  return {{icon = ICONPATH .. "protocell.png", icon_size = 64},
    {icon = organism.icons[1].icon, icon_size = 64, scale = 0.3, shift = {9, -9}, tint = organism.icons[1].tint}}
end
-- A line's stock, its selected grade, and for the microbial lines its genome and progenitor.
local function line_items(name, image, tint, selected_tint)
  local stock = item(name, image, "nullius-culture-sludge", LINE_LIFETIME, tint)
  item("selected-" .. name, image, "nullius-culture-sludge", LINE_LIFETIME, selected_tint)
  for suffix, look in pairs({genome = {genome_icons, GENOME_LIFETIME}, progenitor = {progenitor_icons, PROGENITOR_LIFETIME}}) do
    data:extend({{
      type = "item", name = "nullius-" .. name .. "-" .. suffix, icons = look[1](stock),
      subgroup = "biology-material", order = "nullius-g-" .. name .. "-" .. suffix, stack_size = 5,
      spoil_result = "nullius-culture-sludge", spoil_ticks = look[2],
    }})
  end
end
line_items("cyanobacteria", "copper-bacteria-1", {r = 0.45, g = 1, b = 0.6}, {r = 0.2, g = 0.85, b = 0.85})
line_items("protist", "copper-bacteria-3", {r = 1, g = 0.6, b = 0.8}, {r = 1, g = 0.45, b = 0.45})
-- The algae genome, progenitor and spore are the Nauvis items; only the selected grade is new.
data:extend({{
  type = "item", name = "nullius-selected-algae",
  icons = {{icon = ICONPATH .. "algae.png", icon_size = 64, tint = {r = 1, g = 0.9, b = 0.4}}},
  subgroup = "biology-material", order = "nullius-g-selected-algae", stack_size = 100,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})

local function with(first, list)
  local result = {first}
  for _, entry in ipairs(list) do result[#result + 1] = entry end
  return result
end
-- Products of a line role followed by the fluids its line releases.
local function releasing(spec, list)
  for _, entry in ipairs(spec.releases) do list[#list + 1] = entry end
  return list
end
-- Line specs by name, for the evolved grades that Evolution adds to established lines.
local line_specs = {}
-- Every line role except the bred origin and the engineered origin; spec names the line,
-- its research, bioreactor category, propagation time, feed, the selection input and the
-- fluids that propagation and founding release.
local function line_roles(spec)
  local name, selected, technology = spec.name, "selected-" .. spec.name, spec.technology
  line_specs[name] = spec
  -- Screening passes on its stock's age too.
  assert_lasting(spec.feed, name)
  assert_lasting({spec.selection}, name)
  local function results(list) return releasing(spec, list) end
  recipe(technology, name .. "-propagation", spec.category, spec.time, with({name, 1}, spec.feed),
    results({{name, 3, PROPAGATED}, {"overgrowth-strain", 1, PROPAGATION_OVERGROWTH}}))
  recipe(technology, name .. "-screening", spec.category, 12, with({name, 4}, {spec.selection}),
    {{selected, 1, SCREENED}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
  recipe(technology, selected .. "-propagation", spec.category, spec.time, with({selected, 1}, spec.feed),
    results({{selected, 3, KEPT}, {name, 1, REVERTED}, {"overgrowth-strain", 1, CONTAMINATED}}))
  recipe(technology, name .. "-founding", spec.category, 10, with({name .. "-progenitor", 1}, spec.founding),
    results({{name, 4, FOUNDED}}))
end
-- The microbial lines descend from the bacteria genome; each progenitor takes engineered
-- bacteria as its living chassis. Genetic Archive 1 in technology.lua unlocks the archive
-- recipe, which spends an astronomy pack for a second genome.
local function engineered(name)
  recipe(biology_2, name .. "-genome", "nanotechnology", 20,
    {{"bacteria-genome", 1}, {"nucleotides", 10}}, {{name .. "-genome", 1}, {"wastewater", 4}})
  local archive = recipe(nil, name .. "-genome-2", "nanotechnology", 30,
    {{"bacteria-genome", 1}, {"nucleotides", 16}, {"astronomy-pack", 1}}, {{name .. "-genome", 2}, {"wastewater", 6}})
  archive.localised_name = {"", {"item-name.nullius-" .. name .. "-genome"}, " ", tostring(2)}
  recipe(biology_2, name .. "-progenitor", "nanotechnology", 60,
    {{name .. "-genome", 1}, {"bacteria", 1}, {"protocell", 4}, {"amino-acids", 2}, {"sugar", 1}},
    {{name .. "-progenitor", 1}})
end

-- Oxygen tolerance: cyanobacteria split water with light. Their oxygen selects them from
-- purple phototrophs and leaves as a product; aerobic sulfur oxidation is its sink.
recipe(biology_2, "cyanobacteria-breeding", "gleba-culture", 16,
  {{"purple-phototroph", 4}, {"oxygen", 20}, {"carbon-dioxide", 20}},
  {{"cyanobacteria", 1, BRED}, {"purple-phototroph", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
engineered("cyanobacteria")
line_roles{name = "cyanobacteria", technology = biology_2, category = "gleba-culture", time = 8,
  feed = {{"carbon-dioxide", 10}, {"water", 10}}, selection = {"oxygen", 20}, releases = {{"oxygen", 10}},
  founding = {{"carbon-dioxide", 20}, {"water", 20}}}

-- Endosymbiosis: a methanogen host engulfs a phototroph symbiont on goop. Protists then
-- graze organic matter; propagation and screening take digestate, since goop spoils and
-- would freshen the line.
recipe(biology_2, "protist-breeding", "gleba-culture", 16,
  {{"methanogen", 2}, {"purple-phototroph", 2}, {"nutrient-goop", 3}, {"water", 20}},
  {{"protist", 1, BRED}, {"methanogen", 1}, {"purple-phototroph", 1}, {"culture-sludge", 2},
    {"overgrowth-strain", 1, CONTAMINATED}})
engineered("protist")
line_roles{name = "protist", technology = biology_2, category = "gleba-culture", time = 8,
  feed = {{"digestate", 2}, {"water", 10}}, selection = {"digestate", 4}, releases = {},
  founding = {{"nutrient-goop", 2}, {"water", 20}}}

-- Plastid capture: a protist keeps a cyanobacterium. Algae grow in hydro plants on carbon
-- dioxide, aqueous ammonia and leach residue salts.
local algae_feed = {{"leach-residue", 1}, {"carbon-dioxide", 10}, {"ammonia", 5}}
recipe(biology_2, "algae-breeding", "nullius-water-treatment", 16,
  {{"protist", 2}, {"cyanobacteria", 2}, {"carbon-dioxide", 40}, {"water", 20}},
  {{"algae", 1, BRED}, {"protist", 1}, {"cyanobacteria", 1}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "algae", technology = biology_2, category = "nullius-water-treatment", time = 8,
  feed = algae_feed, selection = {"carbon-dioxide", 20}, releases = {{"oxygen", 10}},
  founding = {{"carbon-dioxide", 20}, {"water", 20}}}
-- Selected grades of both parents capture plastids more often.
recipe(biology_2, "selected-algae-breeding", "nullius-water-treatment", 16,
  {{"selected-protist", 2}, {"selected-cyanobacteria", 2}, {"carbon-dioxide", 40}, {"water", 20}},
  {{"algae", 1, SELECTED_BRED}, {"selected-protist", 1}, {"selected-cyanobacteria", 1}, {"culture-sludge", 2},
    {"overgrowth-strain", 1, CONTAMINATED}})
-- Dormancy and germination keep the age of their living input.
recipe(biology_2, "algae-dormancy", "gleba-culture", 4, {{"algae", 4}}, {{"algae-spore", 3}})
recipe(biology_2, "algae-germination", "nullius-water-treatment", 8,
  {{"algae-spore", 2}, {"carbon-dioxide", 10}, {"water", 10}}, {{"algae", 2}, {"oxygen", 5}})
recipe(biology_2, "algae-oil-harvest", "gleba-culture", 8, {{"algae", 3}}, {{"oil", 30}, {"sugar", 2}})
recipe(biology_2, "selected-algae-oil-harvest", "gleba-culture", 8, {{"selected-algae", 3}},
  {{"oil", 50}, {"sugar", 4}})

-- Open cultivation founds each microbial line from its progenitor at Nauvis scale, as
-- algae cultivation does.
recipe(biology_2, "cyanobacteria-cultivation", "ore-flotation", 20,
  {{"seawater", 600}, {"air", 1000}, {"cyanobacteria-progenitor", 1}},
  {{"cyanobacteria", 6, FOUNDED}, {"oxygen", 400}})
recipe(biology_2, "protist-cultivation", "ore-flotation", 20,
  {{"seawater", 600}, {"wastewater", 300}, {"protist-progenitor", 1}},
  {{"protist", 6, FOUNDED}, {"carbon-dioxide", 100}})

-- Botany 1 breeds grass from algae that tolerate drying on sand, as land plants came from
-- freshwater algae. Grass is harvested for cellulose and made into the botany pack;
-- its seed is the dormant form. Nauvis grows grass in the open from imported progenitors.
local botany_1 = {
  type = "technology", name = "nullius-botany-1", order = "nullius-gf",
  icon = ICONPATH .. "grass.png", icon_size = 64,
  prerequisites = {biology_2.name}, effects = {},
  unit = {count = 20, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}
data:extend({botany_1})
for _, name in ipairs({"grass-genome", "grass-progenitor", "grass", "botany-pack"}) do
  unlock(botany_1, "nullius-" .. name)
end
data:extend({{
  type = "item", name = "nullius-selected-grass",
  icons = {{icon = ICONPATH .. "grass.png", icon_size = 64, tint = {r = 0.6, g = 1, b = 0.4}}},
  subgroup = "biology-material", order = "nullius-g-selected-grass", stack_size = 100,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})
recipe(botany_1, "grass-breeding", "nullius-water-treatment", 16,
  {{"algae", 4}, {"sand", 4}, {"carbon-dioxide", 40}, {"water", 20}},
  {{"grass", 1, BRED}, {"algae", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "grass", technology = botany_1, category = "nullius-water-treatment", time = 8,
  feed = {{"sand", 1}, {"carbon-dioxide", 10}, {"ammonia", 5}}, selection = {"sand", 4}, releases = {{"oxygen", 10}},
  founding = {{"carbon-dioxide", 20}, {"water", 20}}}
recipe(botany_1, "grass-dormancy", "gleba-culture", 4, {{"grass", 4}}, {{"grass-seed", 3}})
recipe(botany_1, "grass-germination", "nullius-water-treatment", 8,
  {{"grass-seed", 2}, {"carbon-dioxide", 10}, {"water", 10}}, {{"grass", 2}, {"oxygen", 5}})
recipe(botany_1, "grass-cellulose-harvest", "gleba-culture", 8, {{"grass", 3}}, {{"cellulose", 6}})
-- Selected grass grows denser stems.
recipe(botany_1, "selected-grass-cellulose-harvest", "gleba-culture", 8, {{"selected-grass", 3}},
  {{"cellulose", 10}})

-- Zoology 1 breeds worms from protists that graze domesticated culture, as the first animals
-- grazed microbial mats. Worms burn oxygen, are harvested for amino acids and made into the
-- nematology pack; eggs are their dormant form. Propagation and screening take digestate,
-- since domesticated culture spoils and would freshen the line.
local zoology_1 = {
  type = "technology", name = "nullius-zoology-1", order = "nullius-gg",
  icon = "__base__/graphics/icons/small-worm.png", icon_size = 64,
  prerequisites = {biology_2.name}, effects = {},
  unit = {count = 20, time = 30, ingredients = {
    {"nullius-biochemistry-pack", 1}, {"nullius-microbiology-pack", 1},
  }},
}
data:extend({zoology_1})
for _, name in ipairs({"worm-genome", "worm-progenitor", "worm", "nematology-pack"}) do
  unlock(zoology_1, "nullius-" .. name)
end
data:extend({{
  type = "item", name = "nullius-selected-worm",
  icons = {{icon = "__base__/graphics/icons/small-worm.png", icon_size = 64, tint = {r = 1, g = 0.7, b = 0.5}}},
  subgroup = "biology-material", order = "nullius-g-selected-worm", stack_size = 50,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})
recipe(zoology_1, "worm-breeding", "gleba-culture", 16,
  {{"protist", 4}, {"domesticated-culture", 2}, {"oxygen", 20}, {"water", 20}},
  {{"worm", 1, BRED}, {"protist", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "worm", technology = zoology_1, category = "gleba-culture", time = 8,
  feed = {{"digestate", 2}, {"sand", 1}, {"oxygen", 10}}, selection = {"digestate", 4},
  releases = {{"carbon-dioxide", 10}}, founding = {{"digestate", 2}, {"oxygen", 20}, {"water", 20}}}
recipe(zoology_1, "worm-egg-laying", "gleba-culture", 4, {{"worm", 4}}, {{"worm-egg", 3}})
recipe(zoology_1, "worm-hatching", "gleba-culture", 8,
  {{"worm-egg", 2}, {"digestate", 1}, {"oxygen", 10}}, {{"worm", 2}, {"carbon-dioxide", 5}})
recipe(zoology_1, "worm-amino-harvest", "gleba-culture", 8, {{"worm", 3}}, {{"amino-acids", 40}})
-- Selected worms carry more muscle.
recipe(zoology_1, "selected-worm-amino-harvest", "gleba-culture", 8, {{"selected-worm", 3}},
  {{"amino-acids", 70}})

-- Botany 2 breeds trees from grass on stone after Physics, as lignin let plants grow tall.
-- Trees grow on digestate, the soil worms leave, so Botany 2 needs no worms. Trees are harvested for wood and wood chips and made into the dendrology pack;
-- seeds are their dormant form.
local botany_2 = {
  type = "technology", name = "nullius-botany-2", order = "nullius-gh",
  icon = "__base__/graphics/icons/tree-08.png", icon_size = 64,
  prerequisites = {botany_1.name, "nullius-physics"}, effects = {},
  unit = {count = 30, time = 40, ingredients = {
    {"nullius-microbiology-pack", 1}, {"nullius-botany-pack", 1},
  }},
}
data:extend({botany_2})
-- Open tree cultivation, wood boxing and chip burning stay. Wood milling and seed harvesting
-- need the third crusher and composting needs worms, so they open with Biochemistry 5.
for _, name in ipairs({"tree-genome", "tree-progenitor", "tree", "wood-chip-burning", "box-wood", "unbox-wood",
    "box-wood-chip", "unbox-wood-chip", "boxed-wood-chip-burning", "dendrology-pack"}) do
  unlock(botany_2, "nullius-" .. name)
end
data:extend({{
  type = "item", name = "nullius-selected-tree",
  icons = {{icon = "__base__/graphics/icons/tree-08.png", icon_size = 64, tint = {r = 0.8, g = 1, b = 0.6}}},
  subgroup = "biology-material", order = "nullius-g-selected-tree", stack_size = 20,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})
recipe(botany_2, "tree-breeding", "nullius-water-treatment", 16,
  {{"grass", 4}, {"stone", 4}, {"carbon-dioxide", 40}, {"water", 20}},
  {{"tree", 1, BRED}, {"grass", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "tree", technology = botany_2, category = "nullius-water-treatment", time = 8,
  feed = {{"digestate", 2}, {"carbon-dioxide", 10}, {"ammonia", 5}}, selection = {"stone", 4}, releases = {{"oxygen", 10}},
  founding = {{"carbon-dioxide", 20}, {"water", 20}}}
recipe(botany_2, "tree-dormancy", "gleba-culture", 4, {{"tree", 2}}, {{"tree-seed", 3}})
recipe(botany_2, "tree-germination", "nullius-water-treatment", 8,
  {{"tree-seed", 2}, {"carbon-dioxide", 10}, {"water", 10}}, {{"tree", 1}, {"oxygen", 5}})
recipe(botany_2, "tree-wood-harvest", "gleba-culture", 8, {{"tree", 2}}, {{"wood", 16}, {"wood-chip", 6}})
-- Selected trees grow denser wood.
recipe(botany_2, "selected-tree-wood-harvest", "gleba-culture", 8, {{"selected-tree", 2}},
  {{"wood", 28}, {"wood-chip", 8}})

-- Biochemistry 5, which follows both Botany 2 and Zoology 1, grows trees on soil that live
-- worms work. Trees yield more and stay as fresh as the worms that feed them, so the
-- worm line must be bred to keep the tree line young.
local worked_soil = {{"worm", 1}, {"carbon-dioxide", 10}, {"ammonia", 5}}
assert_lasting(worked_soil, "tree")
recipe(nil, "worked-soil-tree-propagation", "nullius-water-treatment", 8, with({"tree", 1}, worked_soil),
  {{"tree", 4, PROPAGATED}, {"overgrowth-strain", 1, PROPAGATION_OVERGROWTH}, {"oxygen", 10}})

-- Zoology 2 breeds fish from worms on limestone after Physics, as calcium carbonate built
-- the first bones. Fish swim in tank water that they return; they eat algae and worms, so
-- the fish line stays only as young as the lines that feed it. Fish are harvested for oil
-- and amino acids and made into the ichthyology pack; eggs are their dormant form.
local zoology_2 = {
  type = "technology", name = "nullius-zoology-2", order = "nullius-gha",
  icon = "__base__/graphics/icons/fish.png", icon_size = 64,
  prerequisites = {zoology_1.name, "nullius-physics"}, effects = {},
  unit = {count = 30, time = 40, ingredients = {
    {"nullius-microbiology-pack", 1}, {"nullius-nematology-pack", 1},
  }},
}
data:extend({zoology_2})
-- Fish and egg disposal need the third crusher, so they open with Biochemistry 6.
for _, name in ipairs({"fish-genome", "fish-progenitor", "fish", "fish-2", "ichthyology-pack"}) do
  unlock(zoology_2, "nullius-" .. name)
end
data:extend({{
  type = "item", name = "nullius-selected-fish",
  icons = {{icon = "__base__/graphics/icons/fish.png", icon_size = 64, tint = {r = 1, g = 0.85, b = 0.5}}},
  subgroup = "biology-material", order = "nullius-g-selected-fish", stack_size = 50,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})
recipe(zoology_2, "fish-breeding", "gleba-culture", 16,
  {{"worm", 4}, {"limestone", 4}, {"oxygen", 20}, {"water", 20}},
  {{"fish", 1, BRED}, {"worm", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "fish", technology = zoology_2, category = "gleba-culture", time = 8,
  feed = {{"algae", 1}, {"worm", 1}, {"oxygen", 10}, {"water", 20}}, selection = {"limestone", 4},
  releases = {{"carbon-dioxide", 10}, {"water", 15}}, founding = {{"oxygen", 20}, {"water", 20}}}
recipe(zoology_2, "fish-spawning", "gleba-culture", 4, {{"fish", 4}}, {{"fish-egg", 3}})
recipe(zoology_2, "fish-hatching", "gleba-culture", 8,
  {{"fish-egg", 2}, {"oxygen", 10}, {"water", 10}}, {{"fish", 2}, {"carbon-dioxide", 5}})
recipe(zoology_2, "fish-oil-harvest", "gleba-culture", 8, {{"fish", 3}}, {{"oil", 40}, {"amino-acids", 20}})
-- Selected fish store more fat.
recipe(zoology_2, "selected-fish-oil-harvest", "gleba-culture", 8, {{"selected-fish", 3}},
  {{"oil", 70}, {"amino-acids", 20}})

-- Zoology 3 breeds arthropods from worms on wood chips, as moulting animals took to land
-- after the plants. Arthropods graze grass and wood chips, so the arthropod line stays only
-- as young as the grass that feeds it. Arthropods are harvested for amino acids and made
-- into the zoology pack; eggs are their dormant form. The arthropod genome takes physics
-- packs, whose processors take argon on Gleba.
local zoology_3 = {
  type = "technology", name = "nullius-zoology-3", order = "nullius-gi",
  icon = "__base__/graphics/icons/small-biter.png", icon_size = 64,
  prerequisites = {botany_2.name, zoology_2.name, gleba_argon.name}, effects = {},
  unit = {count = 50, time = 40, ingredients = {
    {"nullius-botany-pack", 1}, {"nullius-dendrology-pack", 1}, {"nullius-nematology-pack", 1},
    {"nullius-ichthyology-pack", 1},
  }},
}
data:extend({zoology_3})
-- Arthropod and egg disposal need the third crusher, so they open with Biochemistry 8.
for _, name in ipairs({"arthropod-genome", "arthropod-progenitor", "arthropod", "arthropod-2", "zoology-pack"}) do
  unlock(zoology_3, "nullius-" .. name)
end
data:extend({{
  type = "item", name = "nullius-selected-arthropod",
  icons = {{icon = "__base__/graphics/icons/small-biter.png", icon_size = 64, tint = {r = 1, g = 0.8, b = 0.5}}},
  subgroup = "biology-material", order = "nullius-g-selected-arthropod", stack_size = 50,
  spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
}})
recipe(zoology_3, "arthropod-breeding", "nullius-water-treatment", 16,
  {{"worm", 4}, {"wood-chip", 4}, {"oxygen", 20}, {"water", 20}},
  {{"arthropod", 1, BRED}, {"worm", 2}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
line_roles{name = "arthropod", technology = zoology_3, category = "nullius-water-treatment", time = 8,
  feed = {{"grass", 1}, {"wood-chip", 2}, {"oxygen", 10}}, selection = {"wood-chip", 4},
  releases = {{"carbon-dioxide", 10}}, founding = {{"wood-chip", 2}, {"oxygen", 20}, {"water", 20}}}
recipe(zoology_3, "arthropod-egg-laying", "gleba-culture", 4, {{"arthropod", 4}}, {{"arthropod-egg", 3}})
recipe(zoology_3, "arthropod-hatching", "nullius-water-treatment", 8,
  {{"arthropod-egg", 2}, {"wood-chip", 1}, {"oxygen", 10}}, {{"arthropod", 2}, {"carbon-dioxide", 5}})
recipe(zoology_3, "arthropod-amino-harvest", "gleba-culture", 8, {{"arthropod", 2}}, {{"amino-acids", 40}})
-- Selected arthropods carry more muscle.
recipe(zoology_3, "selected-arthropod-amino-harvest", "gleba-culture", 8, {{"selected-arthropod", 2}},
  {{"amino-acids", 70}})

-- Evolution 2-7 in technology.lua screen each pack line's selected grade again for an
-- evolved grade. Evolved propagation keeps more stock per feed than selected propagation
-- and drifts back to selected stock, and the evolved harvest yields more again.
local EVOLVED_KEPT = {independent_probability = 0.95}
local EVOLVED_TINT = {r = 0.75, g = 0.55, b = 1}
local function evolved(name, harvest, count, products)
  local spec, selected, grade = line_specs[name], "selected-" .. name, "evolved-" .. name
  local base = data.raw.item["nullius-" .. selected]
  data:extend({{
    type = "item", name = "nullius-" .. grade,
    icons = {{icon = base.icons[1].icon, icon_size = base.icons[1].icon_size, tint = EVOLVED_TINT}},
    subgroup = "biology-material", order = "nullius-g-evolved-" .. name, stack_size = base.stack_size,
    spoil_result = "nullius-culture-sludge", spoil_ticks = LINE_LIFETIME,
  }})
  recipe(nil, selected .. "-screening", spec.category, 12, with({selected, 4}, {spec.selection}),
    {{grade, 1, SCREENED}, {"culture-sludge", 2}, {"overgrowth-strain", 1, CONTAMINATED}})
  recipe(nil, grade .. "-propagation", spec.category, spec.time, with({grade, 1}, spec.feed),
    releasing(spec, {{grade, 3, EVOLVED_KEPT}, {selected, 1, REVERTED}, {"overgrowth-strain", 1, CONTAMINATED}}))
  recipe(nil, grade .. "-" .. harvest, "gleba-culture", 8, {{grade, count}}, products)
end
evolved("algae", "oil-harvest", 3, {{"oil", 70}, {"sugar", 6}})
evolved("grass", "cellulose-harvest", 3, {{"cellulose", 14}})
evolved("worm", "amino-harvest", 3, {{"amino-acids", 100}})
evolved("fish", "oil-harvest", 3, {{"oil", 100}, {"amino-acids", 20}})
evolved("tree", "wood-harvest", 2, {{"wood", 40}, {"wood-chip", 10}})
evolved("arthropod", "amino-harvest", 2, {{"amino-acids", 100}})

-- Each line pack sinks into productivity research for its line's harvests on every planet.
-- Nullius gives a recipe that refuses productivity a zero productivity cap, which blocks
-- research productivity as well, so these harvests allow productivity and take the
-- bioreactor tier bonus and modules too. Every line's feed traces back to Gleba rock, so the
-- bonus lowers the rock per harvest but never closes a loop without it.
for _, spec in ipairs({
  {line = "grass", harvest = "cellulose-harvest", technology = botany_1, pack = "botany"},
  {line = "tree", harvest = "wood-harvest", technology = botany_2, pack = "dendrology"},
  {line = "worm", harvest = "amino-harvest", technology = zoology_1, pack = "nematology"},
  {line = "fish", harvest = "oil-harvest", technology = zoology_2, pack = "ichthyology"},
  {line = "arthropod", harvest = "amino-harvest", technology = zoology_3, pack = "zoology"},
}) do
  local technology = {
    type = "technology", name = "nullius-" .. spec.line .. "-harvest-productivity-1",
    order = spec.technology.order .. "-productivity",
    icons = util.technology_icon_constant_recipe_productivity(spec.technology.icon),
    prerequisites = {spec.technology.name}, effects = {},
    unit = {count_formula = "100*L^2", ingredients = {{"nullius-" .. spec.pack .. "-pack", 1}}, time = 30},
    max_level = "infinite", upgrade = true,
  }
  technology.icons[1].icon_size = spec.technology.icon_size
  for _, grade in ipairs({"", "selected-", "evolved-"}) do
    local name = "nullius-" .. grade .. spec.line .. "-" .. spec.harvest
    assert(data.raw.recipe[name], "Missing harvest recipe: " .. name).allow_productivity = true
    table.insert(technology.effects, {type = "change-recipe-productivity", recipe = name, change = 0.01})
  end
  data:extend({technology})
end

-- Release checks read the living set from the resolved prototypes.
data:extend({{type = "mod-data", name = "nullius-living", data = gleba_strains.living}})
