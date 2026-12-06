-- given: Gleba Radio Astronomy and Zoology 3 with their prerequisites; declared genomes,
--   engineered bacteria, nucleotides, canisters, astronomy, physics, chemical, climatology and
--   geology packs; gleba-genetic-archive-1.args proves every archive recipe closes on Gleba at
--   Genetic Archive 1 without electricity, and nauvis-genetic-archive-1.args proves it closes
--   on Nauvis from imported engineered bacteria without wild culture.
-- place: nanofabricators in nutrient mode on cleared Gleba ground.
-- act: research Genetic Archive 1; sequence each archive genome once.
-- run: until every batch finishes.
-- expect: every archive recipe is locked before the research and open after it; each makes
--   its declared genomes and wastewater from its parent genomes or engineered bacteria and
--   astronomy packs.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, NANO = lines.case, lines.NANO
local NUCLEOTIDES, WASTE = "nullius-nucleotides", "nullius-wastewater"
local GENOME, ASTRONOMY = "nullius-bacteria-genome", "nullius-astronomy-pack"

local CASES = {
  case(NANO, "bacteria-genome-2", {["nullius-physics-pack"] = 4, ["nullius-chemical-pack"] = 8, [ASTRONOMY] = 3,
    ["nullius-canister"] = 2}, {[NUCLEOTIDES] = 25, ["nullius-bacteria"] = 20}, {[GENOME] = 2}, {[WASTE] = 30}),
  -- Algae capture a cyanobacterial plastid in a protist, as in the first algae genome.
  case(NANO, "algae-genome-2", {["nullius-protist-genome"] = 1, ["nullius-cyanobacteria-genome"] = 1,
    ["nullius-climatology-pack"] = 15, [ASTRONOMY] = 1},
    {[NUCLEOTIDES] = 16}, {["nullius-algae-genome"] = 2}, {[WASTE] = 6}),
  case(NANO, "grass-genome-2", {["nullius-algae-genome"] = 1, ["nullius-geology-pack"] = 8, [ASTRONOMY] = 1},
    {[NUCLEOTIDES] = 20, ["nullius-bacteria"] = 2}, {["nullius-grass-genome"] = 2}, {[WASTE] = 8}),
}
for _, name in ipairs{"cyanobacteria", "protist"} do
  CASES[#CASES + 1] = case(NANO, name .. "-genome-2", {[GENOME] = 1, [ASTRONOMY] = 1}, {[NUCLEOTIDES] = 16},
    {["nullius-" .. name .. "-genome"] = 2}, {[WASTE] = 6})
end

lines.run{case = "gleba-genetic-archive-1", research = "nullius-genetic-archive-1", cases = CASES,
  verify_tick = 3000, prerequisites = {"nullius-gleba-radio-astronomy", "nullius-zoology-3"}, spoiling = {}}
