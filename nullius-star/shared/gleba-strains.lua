-- Native Gleba strains, the organism lines, and which items are alive.
-- Data defines one item per strain and exports the living set for release checks; control
-- converts infectable items in place.
local strains = {"sulfur-oxidizer", "iron-reducer", "sulfate-reducer", "purple-phototroph", "methanogen"}
-- Strain Selection's screened grade of the sulfur oxidizer.
local selected = "selected-sulfur-oxidizer"
local overgrowth = "nullius-overgrowth-strain"

-- Each organism line has stock and a progenitor; a line with a dormant form, a selected
-- grade or an evolved grade names it.
local lines = {
  {name = "cyanobacteria", selected = true},
  {name = "protist", selected = true},
  {name = "algae", selected = true, evolved = true, dormant = "algae-spore"},
  {name = "grass", selected = true, evolved = true, dormant = "grass-seed"},
  {name = "worm", selected = true, evolved = true, dormant = "worm-egg"},
  {name = "tree", selected = true, evolved = true, dormant = "tree-seed"},
  {name = "fish", selected = true, evolved = true, dormant = "fish-egg"},
  {name = "arthropod", selected = true, evolved = true, dormant = "arthropod-egg"},
}

-- Active stock, which overgrowth infects. Contaminants are the infection, not its target;
-- dormant forms, progenitors and packaged life are not growing.
local infectable = {"nullius-wild-culture", "nullius-domesticated-culture"}
for _, strain in ipairs(strains) do infectable[#infectable + 1] = "nullius-" .. strain end
infectable[#infectable + 1] = "nullius-" .. selected
for _, line in ipairs(lines) do
  infectable[#infectable + 1] = "nullius-" .. line.name
  if line.selected then infectable[#infectable + 1] = "nullius-selected-" .. line.name end
  if line.evolved then infectable[#infectable + 1] = "nullius-evolved-" .. line.name end
end

-- Every living item: active stock, contaminants, progenitors, dormant forms and packaged life.
local living_items = {overgrowth, "nullius-bacteria-barrel", "nullius-box-grass-seed"}
for _, name in ipairs(infectable) do living_items[#living_items + 1] = name end
for _, line in ipairs(lines) do
  living_items[#living_items + 1] = "nullius-" .. line.name .. "-progenitor"
  if line.dormant then living_items[#living_items + 1] = "nullius-" .. line.dormant end
end

return {
  strains = strains,
  selected = selected,
  lines = lines,
  infectable = infectable,
  overgrowth = overgrowth,
  -- The life root: every recipe with a living product has a living ingredient, except
  -- these origins of life from non-living matter.
  living = {items = living_items, fluids = {"nullius-bacteria"}, origins = {"nullius-isolate-wild-culture"}},
  -- The spoil trigger's script effect id.
  overgrowth_effect = "nullius-overgrowth-spoiled",
}
