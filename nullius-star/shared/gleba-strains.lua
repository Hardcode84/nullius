-- Native Gleba strains and the living items an overgrowth strain can infect.
-- Data defines one item per strain; control converts infectable items in place.
local strains = {"sulfur-oxidizer", "iron-reducer", "sulfate-reducer", "purple-phototroph", "methanogen"}

-- Contaminants are living too, but they are the infection, not its target.
local infectable = {"nullius-wild-culture", "nullius-domesticated-culture"}
for _, strain in ipairs(strains) do
  infectable[#infectable + 1] = "nullius-" .. strain
end
-- Strain Selection's screened grade of the sulfur oxidizer.
local selected = "selected-sulfur-oxidizer"
infectable[#infectable + 1] = "nullius-" .. selected

return {
  strains = strains,
  selected = selected,
  infectable = infectable,
  overgrowth = "nullius-overgrowth-strain",
  -- The spoil trigger's script effect id.
  overgrowth_effect = "nullius-overgrowth-spoiled",
}
