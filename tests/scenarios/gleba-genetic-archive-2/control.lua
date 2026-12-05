-- given: Genetic Archive 1 and Evolution 2 with their prerequisites; declared genomes,
--   engineered bacteria, nucleotides, astronomy, physics, mechanical and geology packs;
--   gleba-genetic-archive-2.args proves every archive recipe closes on Gleba at Genetic
--   Archive 2 without electricity, and nauvis-genetic-archive-2.args proves it closes on
--   Nauvis from imported engineered bacteria without wild culture.
-- place: nanofabricators in nutrient mode on cleared Gleba ground.
-- act: research Genetic Archive 2; sequence each archive genome once.
-- run: until every batch finishes.
-- expect: every archive recipe is locked before the research and open after it; each makes
--   its declared genomes and wastewater from astronomy packs.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, NANO = lines.case, lines.NANO
local NUCLEOTIDES, WASTE = "nullius-nucleotides", "nullius-wastewater"
local WORM, ASTRONOMY = "nullius-worm-genome", "nullius-astronomy-pack"
local MECHANICAL = "nullius-mechanical-pack"

local CASES = {
  case(NANO, "worm-genome-2", {["nullius-protist-genome"] = 1, ["nullius-geology-pack"] = 10, [ASTRONOMY] = 1},
    {[NUCLEOTIDES] = 25, ["nullius-bacteria"] = 3}, {[WORM] = 2}, {[WASTE] = 12}),
  case(NANO, "tree-genome-2", {["nullius-grass-genome"] = 1, [MECHANICAL] = 4, [ASTRONOMY] = 1},
    {[NUCLEOTIDES] = 5}, {["nullius-tree-genome"] = 1}, {[WASTE] = 2}),
  case(NANO, "fish-genome-2", {[WORM] = 1, [MECHANICAL] = 5, [ASTRONOMY] = 1}, {[NUCLEOTIDES] = 6},
    {["nullius-fish-genome"] = 1}, {[WASTE] = 3}),
  case(NANO, "arthropod-genome-2", {[WORM] = 1, ["nullius-physics-pack"] = 2, [ASTRONOMY] = 1},
    {[NUCLEOTIDES] = 10}, {["nullius-arthropod-genome"] = 1}, {[WASTE] = 5}),
}

lines.run{case = "gleba-genetic-archive-2", research = "nullius-genetic-archive-2", cases = CASES,
  verify_tick = 4200, prerequisites = {"nullius-genetic-archive-1", "nullius-evolution-2"}, spoiling = {}}
