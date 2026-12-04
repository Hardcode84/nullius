-- given: Biology 1, Strain Selection, Bioreactor Engineering 3 and Chemical Engineering 3 with
--   their prerequisites; declared goop, native strains, cyanobacteria, protists, algae, their
--   selected grades, genomes, progenitors and spores, bacteria genomes, climatology packs,
--   leach residue, digestate, sugar and the fluids each recipe takes; gleba-biology-2.args
--   proves every unlocked recipe closes on Gleba without electricity.
-- place: flotation cell, hydro plant and nanofabricator machines in Gleba modes on cleared Gleba
--   ground; then chests holding line stock, a spore and a genome.
-- act: research Biology 2; breed cyanobacteria, protists and algae a hundred times each from
--   partly spoiled parents, and algae forty times from selected parents; screen each line fifty
--   times and propagate each line and its selected grade ten times from partly spoiled stock;
--   found each line, make algae dormant, germinate its spores, harvest algae and selected algae
--   and make each genome and progenitor once; then age the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting breeding outputs every second,
--   then 90 ticks of spoilage.
-- expect: every Biology 2 recipe is locked before the research and open after it. Bred and
--   founded stock is fresh; propagated, screened, dormant and germinated stock at least as
--   spoiled as its living input. Each probabilistic product comes at least once and only in
--   whole product amounts; the parents a bred origin returns come every batch. Harvests,
--   genomes and progenitors give their declared outputs. Line stock, spores and genomes spoil
--   into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local OVERGROWTH, SLUDGE, NANO = lines.OVERGROWTH, lines.SLUDGE, lines.NANO
local PP, MG = "nullius-purple-phototroph", "nullius-methanogen"
local CYANO, PROTIST, ALGAE = "nullius-cyanobacteria", "nullius-protist", "nullius-algae"
local SPORE = "nullius-algae-spore"
local FC1, FC3 = "nullius-flotation-cell-1", "nullius-flotation-cell-3"
local HP1, HP3 = "nullius-hydro-plant-1", "nullius-hydro-plant-3"

-- Each line: its stock's bioreactor and screener, and the {items, fluids} of its propagation
-- feed, screening selection and founding.
local LINES = {
  {name = "cyanobacteria", machine = FC1, screener = FC3,
    feed = {{}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10}}, selection = {{}, {["nullius-oxygen"] = 20}},
    founding = {{}, {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20}}},
  {name = "protist", machine = FC1, screener = FC3,
    feed = {{["nullius-digestate"] = 2}, {["nullius-water"] = 10}}, selection = {{["nullius-digestate"] = 4}, {}},
    founding = {{["nullius-nutrient-goop"] = 2}, {["nullius-water"] = 20}}},
  {name = "algae", machine = HP1, screener = HP3,
    feed = {{["nullius-leach-residue"] = 1}, {["nullius-carbon-dioxide"] = 10, ["nullius-ammonia"] = 5}},
    selection = {{}, {["nullius-carbon-dioxide"] = 20}},
    founding = {{}, {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20}}},
}

local CASES = {
  bred(FC3, "cyanobacteria", 100, {[PP] = 4}, {["nullius-oxygen"] = 20, ["nullius-carbon-dioxide"] = 20}, CYANO,
    PP, {[PP] = 2, [SLUDGE] = 2}),
  bred(FC3, "protist", 100, {[PP] = 2, [MG] = 2, ["nullius-nutrient-goop"] = 3}, {["nullius-water"] = 20}, PROTIST,
    PP, {[PP] = 1, [MG] = 1, [SLUDGE] = 2}),
  bred(HP3, "algae", 100, {[PROTIST] = 2, [CYANO] = 2}, {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20},
    ALGAE, PROTIST, {[PROTIST] = 1, [CYANO] = 1, [SLUDGE] = 2}),
  breed(HP3, "selected-algae-breeding", 40, {["nullius-selected-protist"] = 2, ["nullius-selected-cyanobacteria"] = 2},
    {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20}, {strain = ALGAE, aged = "nullius-selected-protist",
    fresh = true, amount = 1, caps = {[OVERGROWTH] = 1},
    exact = {["nullius-selected-protist"] = 1, ["nullius-selected-cyanobacteria"] = 1, [SLUDGE] = 2}}),
  breed(FC1, "algae-dormancy", 1, {[ALGAE] = 4}, {}, {strain = SPORE, aged = ALGAE, amount = 3}),
  breed(HP1, "algae-germination", 1, {[SPORE] = 2}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10},
    {strain = ALGAE, aged = SPORE, amount = 2}),
  case(FC1, "algae-oil-harvest", {[ALGAE] = 3}, {}, {["nullius-sugar"] = 2}, {["nullius-oil"] = 30}),
  case(FC1, "selected-algae-oil-harvest", {["nullius-selected-algae"] = 3}, {}, {["nullius-sugar"] = 4},
    {["nullius-oil"] = 50}),
  case(NANO, "algae-genome", {["nullius-protist-genome"] = 1, ["nullius-cyanobacteria-genome"] = 1,
    ["nullius-climatology-pack"] = 12}, {["nullius-nucleotides"] = 10}, {["nullius-algae-genome"] = 1},
    {["nullius-wastewater"] = 4}),
  case(NANO, "algae-progenitor", {["nullius-algae-genome"] = 1, ["nullius-sugar"] = 1},
    {["nullius-bacteria"] = 1, ["nullius-protocell"] = 8, ["nullius-amino-acids"] = 5},
    {["nullius-algae-progenitor"] = 1}, {["nullius-wastewater"] = 5}),
}
for _, line in ipairs(LINES) do
  lines.roles(CASES, line)
  local stock = "nullius-" .. line.name
  if line.name ~= "algae" then
    CASES[#CASES + 1] = case(NANO, line.name .. "-genome", {["nullius-bacteria-genome"] = 1},
      {["nullius-nucleotides"] = 10}, {[stock .. "-genome"] = 1}, {["nullius-wastewater"] = 4})
    CASES[#CASES + 1] = case(NANO, line.name .. "-progenitor", {[stock .. "-genome"] = 1, ["nullius-sugar"] = 1},
      {["nullius-bacteria"] = 1, ["nullius-protocell"] = 4, ["nullius-amino-acids"] = 2},
      {[stock .. "-progenitor"] = 1}, {})
  end
end

lines.run{case = "gleba-biology-2", research = "nullius-biology-2", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-biology-1", "nullius-strain-selection", "nullius-bioreactor-engineering-3",
    "nullius-chemical-engineering-3"},
  spoiling = {CYANO, "nullius-selected-protist", ALGAE, SPORE, "nullius-cyanobacteria-genome", "nullius-algae-progenitor"}}
