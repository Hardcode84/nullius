-- given: Biology 2, Bioreactor Engineering 3 and Chemical Engineering 3 with their
--   prerequisites; declared protists, domesticated culture, worms, selected worms, worm eggs,
--   genomes and progenitors, digestate, sand, sugar, geology packs and the fluids each recipe
--   takes; gleba-zoology-1.args proves every unlocked Gleba recipe closes at Zoology 1 without
--   electricity.
-- place: flotation cell and nanofabricator machines in Gleba modes on cleared Gleba ground; then
--   chests holding worm stock, eggs, a genome and a progenitor.
-- act: research Zoology 1; breed worms from partly spoiled protists on domesticated culture a
--   hundred times; screen worms fifty times and propagate worms and selected worms ten times
--   from partly spoiled stock; found worms, lay and hatch eggs, harvest worms and selected
--   worms, make the nematology pack and the worm genome and progenitor once; then age the
--   stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting breeding outputs every second,
--   then 90 ticks of spoilage.
-- expect: every Zoology 1 recipe is locked before the research and open after it. Bred and
--   founded worms are fresh; propagated, screened, laid and hatched stock at least as spoiled
--   as its living input. Each probabilistic product comes at least once and only in whole
--   product amounts; the protists a bred origin returns come every batch. Harvests, the pack,
--   the genome and the progenitor give their declared outputs. Worms, selected worms, eggs,
--   the genome and the progenitor spoil into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local SLUDGE, NANO = lines.SLUDGE, lines.NANO
local PROTIST, WORM, EGG = "nullius-protist", "nullius-worm", "nullius-worm-egg"
local AMINO = "nullius-amino-acids"
local FC1, FC3 = "nullius-flotation-cell-1", "nullius-flotation-cell-3"

local CASES = {
  bred(FC3, "worm", 100, {[PROTIST] = 4, ["nullius-domesticated-culture"] = 2},
    {["nullius-oxygen"] = 20, ["nullius-water"] = 20}, WORM, PROTIST, {[PROTIST] = 2, [SLUDGE] = 2}),
  breed(FC1, "worm-egg-laying", 1, {[WORM] = 4}, {}, {strain = EGG, aged = WORM, amount = 3}),
  breed(FC1, "worm-hatching", 1, {[EGG] = 2, ["nullius-digestate"] = 1}, {["nullius-oxygen"] = 10},
    {strain = WORM, aged = EGG, amount = 2}),
  case(FC1, "worm-amino-harvest", {[WORM] = 3}, {}, {}, {[AMINO] = 40}),
  case(FC1, "selected-worm-amino-harvest", {["nullius-selected-worm"] = 3}, {}, {}, {[AMINO] = 70}),
  case(FC1, "nematology-pack", {[WORM] = 4}, {[AMINO] = 20}, {["nullius-nematology-pack"] = 2}, {}),
  case(NANO, "worm-genome", {["nullius-protist-genome"] = 1, ["nullius-geology-pack"] = 8},
    {["nullius-nucleotides"] = 16, ["nullius-bacteria"] = 2}, {["nullius-worm-genome"] = 1},
    {["nullius-wastewater"] = 8}),
  case(NANO, "worm-progenitor", {["nullius-worm-genome"] = 1, ["nullius-sugar"] = 8},
    {["nullius-protocell"] = 15, [AMINO] = 20, ["nullius-bacteria"] = 1},
    {["nullius-worm-progenitor"] = 1}, {["nullius-wastewater"] = 10}),
}
lines.roles(CASES, {name = "worm", machine = FC1, screener = FC3,
  feed = {{["nullius-digestate"] = 2, ["nullius-sand"] = 1}, {["nullius-oxygen"] = 10}},
  selection = {{["nullius-digestate"] = 4}, {}},
  founding = {{["nullius-digestate"] = 2}, {["nullius-oxygen"] = 20, ["nullius-water"] = 20}}})

lines.run{case = "gleba-zoology-1", research = "nullius-zoology-1", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-biology-2", "nullius-bioreactor-engineering-3", "nullius-chemical-engineering-3"},
  spoiling = {WORM, "nullius-selected-worm", EGG, "nullius-worm-genome", "nullius-worm-progenitor"}}
