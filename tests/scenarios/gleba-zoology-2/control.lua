-- given: Zoology 1, Physics, Bioreactor Engineering 3 and Chemical Engineering 3 with their
--   prerequisites; declared worms, algae, fish, selected fish, fish eggs, genomes and
--   progenitors, limestone, sugar, mechanical packs and the fluids each recipe takes;
--   gleba-zoology-2.args proves every unlocked Gleba recipe closes at Zoology 2 without
--   electricity.
-- place: flotation cell and nanofabricator machines in Gleba modes on cleared Gleba ground;
--   then chests holding fish stock, eggs, a genome and a progenitor.
-- act: research Zoology 2; breed fish from partly spoiled worms on limestone a hundred times;
--   screen fish fifty times and propagate fish and selected fish ten times from partly spoiled
--   stock on fresh algae and worms; found fish, spawn them, hatch their eggs, harvest fish and
--   selected fish, make the ichthyology pack and the fish genome and progenitor once; then age
--   the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting outputs every second, then 90
--   ticks of spoilage.
-- expect: every Zoology 2 recipe is locked before the research and open after it. Bred and
--   founded fish are fresh. One fish, one alga and one worm make each propagation batch, so
--   propagated stock is at least a third as spoiled as its aged parent and fresher than it;
--   screened, spawned and hatched stock is at least as spoiled as its living input. Each
--   probabilistic product comes at least once and only in whole product amounts; the worms a
--   bred origin returns come every batch. Harvests, the pack, the genome and the progenitor
--   give their declared outputs. Fish, selected fish, eggs, the genome and the progenitor
--   spoil into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local SLUDGE, NANO = lines.SLUDGE, lines.NANO
local WORM, FISH, EGG = "nullius-worm", "nullius-fish", "nullius-fish-egg"
local OIL, AMINO, LIMESTONE = "nullius-oil", "nullius-amino-acids", "nullius-limestone"
local OXYGEN, WATER = "nullius-oxygen", "nullius-water"
local FC1, FC3 = "nullius-flotation-cell-1", "nullius-flotation-cell-3"

local CASES = {
  bred(FC3, "fish", 100, {[WORM] = 4, [LIMESTONE] = 4}, {[OXYGEN] = 20, [WATER] = 20}, FISH, WORM,
    {[WORM] = 2, [SLUDGE] = 2}),
  breed(FC1, "fish-spawning", 1, {[FISH] = 4}, {}, {strain = EGG, aged = FISH, amount = 3}),
  breed(FC1, "fish-hatching", 1, {[EGG] = 2}, {[OXYGEN] = 10, [WATER] = 10}, {strain = FISH, aged = EGG, amount = 2}),
  case(FC1, "fish-oil-harvest", {[FISH] = 3}, {}, {}, {[OIL] = 40, [AMINO] = 20}),
  case(FC1, "selected-fish-oil-harvest", {["nullius-selected-fish"] = 3}, {}, {}, {[OIL] = 70, [AMINO] = 20}),
  case(FC1, "ichthyology-pack", {[FISH] = 4}, {[OIL] = 20}, {["nullius-ichthyology-pack"] = 2}, {}),
  case(NANO, "fish-genome", {["nullius-worm-genome"] = 2, ["nullius-mechanical-pack"] = 10},
    {["nullius-nucleotides"] = 8}, {["nullius-fish-genome"] = 1}, {["nullius-wastewater"] = 5}),
  case(NANO, "fish-progenitor", {["nullius-fish-genome"] = 1, [LIMESTONE] = 2, ["nullius-sugar"] = 10},
    {["nullius-protocell"] = 18, [AMINO] = 25, ["nullius-bacteria"] = 1},
    {["nullius-fish-progenitor"] = 1}, {["nullius-wastewater"] = 15}),
}
lines.roles(CASES, {name = "fish", machine = FC1, screener = FC3, share = 1 / 3,
  feed = {{["nullius-algae"] = 1, [WORM] = 1}, {[OXYGEN] = 10, [WATER] = 20}},
  selection = {{[LIMESTONE] = 4}, {}}, founding = {{}, {[OXYGEN] = 20, [WATER] = 20}}})

lines.run{case = "gleba-zoology-2", research = "nullius-zoology-2", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-zoology-1", "nullius-physics", "nullius-bioreactor-engineering-3",
    "nullius-chemical-engineering-3"},
  spoiling = {FISH, "nullius-selected-fish", EGG, "nullius-fish-genome", "nullius-fish-progenitor"}}
