require("legacyAngels")
pipe_extents = {64, 144, 320, 672}

-- Planet definitions.
require("prototypes.planet.vulcanus")
require("prototypes.planet.fulgora")
require("prototypes.planet.gleba")
require("prototypes.planet.fulgora-collectors")
require("prototypes.planet.fulgora-overload")
require("prototypes.planet.fulgora-meter")
-- vulcanus-entities loaded after plumbing (needs seawater-intake-1 as template).

require("prototypes.reskin")
require("prototypes.category")
require("prototypes.item.fluid")
require("prototypes.planet.fulgora-materials")
require("prototypes.item.intermediate")
require("prototypes.planet.fulgora-copper-materials")
require("prototypes.item.buildings")
require("prototypes.item.plumbing")
require("prototypes.item.turbine")
require("prototypes.item.equipment")
require("prototypes.item.biology")
require("prototypes.item.drone")
require("prototypes.item.weapon")
require("prototypes.item.module")
require("prototypes.item.recipe")
require("prototypes.item.alignment")
require("prototypes.item.broken")
require("prototypes.item.void")
require("prototypes.item.landfill")
require("prototypes.planet.primitive-robotics-items")
require("prototypes.planet.grounding-coils")
require("prototypes.item.boxing")
require("prototypes.boxed_recipes")
require("prototypes.item.mineral-disposal")
require("prototypes.planet.fulgora-recipes")
require("prototypes.planet.fulgora-copper-recipes")
require("prototypes.planet.fulgora-science")

require("prototypes.entity.furnace") 
require("prototypes.planet.thermal-machines")
require("prototypes.entity.assembler")
require("prototypes.planet.thermal-nanofabricators")
require("prototypes.entity.miner")
require("prototypes.entity.plumbing")
require("prototypes.planet.vulcanus-entities")
require("prototypes.planet.vulcanus-recipes")
require("prototypes.entity.chemistry")
require("prototypes.entity.vent")
require("prototypes.entity.energy")
require("prototypes.entity.solar_thermal")
require("prototypes.entity.power_pole")
require("prototypes.entity.turbine")
require("prototypes.entity.wind")
require("prototypes.entity.chest")
require("prototypes.entity.train")
require("prototypes.entity.vehicle")
require("prototypes.entity.robot")
require("prototypes.planet.primitive-robotics-entities")
require("prototypes.entity.drone")
require("prototypes.entity.beacon")
require("prototypes.entity.logistics")
require("prototypes.entity.environment")
require("prototypes.entity.equipment")
require("prototypes.entity.alignment")
require("prototypes.entity.landing")
require("prototypes.resource")
require("prototypes.uranium-enrichment")
require("prototypes.antiproton-capture")
require("prototypes.technology")
require("prototypes.planet.vulcanus-technology")
require("prototypes.planet.fulgora-technology")
require("prototypes.planet.fulgora-organics")
require("prototypes.space-platform")
require("prototypes.planet.planet-tips")
require("prototypes.autocraft-tips")
require("prototypes.tips-and-tricks")
require("prototypes.checkpoint")
require("prototypes.upgrades")
require("prototypes.planet.vulcanus-mining-productivity")
require("prototypes.mods")
require("prototypes.yafc")
require("prototypes.inputs")
require("prototypes.achievements")

data.raw["map-settings"]["map-settings"].pollution.enabled = false


local valves = data.raw["mod-data"]["mod-configurable-valves"].data.valves
valves["nullius-togglable-pump-1"] = { name = "nullius-togglable-pump-1", gauge_name = "nullius-pump-gauge" }
valves["nullius-togglable-pump-2"] = { name = "nullius-togglable-pump-2", gauge_name = "nullius-pump-gauge" }
valves["nullius-togglable-pump-3"] = { name = "nullius-togglable-pump-3", gauge_name = "nullius-pump-gauge" }

valves["nullius-togglable-small-pump-1"] = { name = "nullius-togglable-small-pump-1" }
valves["nullius-togglable-small-pump-2"] = { name = "nullius-togglable-small-pump-2" }

-- Pneumatic valve variants for Vulcanus.
valves["nullius-togglable-pump-1-pneumatic"] = { name = "nullius-togglable-pump-1-pneumatic", gauge_name = "nullius-pump-gauge" }
valves["nullius-togglable-pump-2-pneumatic"] = { name = "nullius-togglable-pump-2-pneumatic", gauge_name = "nullius-pump-gauge" }
valves["nullius-togglable-pump-3-pneumatic"] = { name = "nullius-togglable-pump-3-pneumatic", gauge_name = "nullius-pump-gauge" }
valves["nullius-togglable-small-pump-1-pneumatic"] = { name = "nullius-togglable-small-pump-1-pneumatic" }
valves["nullius-togglable-small-pump-2-pneumatic"] = { name = "nullius-togglable-small-pump-2-pneumatic" }

-- Pneumatic machine variants (gas-powered alternates for Vulcanus).
require("prototypes.pneumatic")
require("prototypes.planet.gleba-cultivation")
require("prototypes.planet.gleba-robots")
require("prototypes.planet.bioreactor-research")
require("prototypes.planet.fulgora-atmosphere")

-- Prevent Recycler from generating recycling recipes for Nullius items.
-- Recycler data-updates.lua runs after all data.lua, so this takes effect
-- before recycling generation. Avoids broken icon errors on nullius items.
-- Only target nullius-prefixed items to avoid breaking other mods.
for type_name in pairs(defines.prototypes.item) do
  if data.raw[type_name] then
    for name, item in pairs(data.raw[type_name]) do
      if string.sub(name, 1, 8) == "nullius-" then
        item.auto_recycle = false
      end
    end
  end
end
for name, recipe in pairs(data.raw.recipe) do
  if string.sub(name, 1, 8) == "nullius-" then
    recipe.auto_recycle = false
  end
end
