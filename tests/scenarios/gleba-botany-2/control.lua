-- given: Botany 1, Physics, Bioreactor Engineering 3 and Chemical Engineering 3 with their
--   prerequisites; declared grass, trees, selected trees, tree seeds, genomes and progenitors,
--   stone, digestate, wood, cellulose, rubber, sugar, mechanical packs and the fluids each
--   recipe takes; gleba-botany-2.args proves every unlocked Gleba recipe closes at Botany 2
--   without electricity.
-- place: flotation cell, hydro plant and nanofabricator machines in Gleba modes on cleared Gleba
--   ground; then chests holding tree stock, seeds, a genome and a progenitor.
-- act: research Botany 2; breed trees from partly spoiled grass on stone a hundred times;
--   screen trees fifty times and propagate trees and selected trees ten times from partly
--   spoiled stock; found trees, make them dormant, germinate their seeds, harvest trees and
--   selected trees, make the dendrology pack and the tree genome and progenitor once; then age
--   the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting breeding outputs every second,
--   then 90 ticks of spoilage.
-- expect: every Botany 2 recipe is locked before the research and open after it. Bred and
--   founded trees are fresh; propagated, screened, dormant and germinated stock at least as
--   spoiled as its living input. Each probabilistic product comes at least once and only in
--   whole product amounts; the grass a bred origin returns comes every batch. Harvests, the
--   pack, the genome and the progenitor give their declared outputs. Trees, selected trees,
--   seeds, the genome and the progenitor spoil into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local SLUDGE, NANO = lines.SLUDGE, lines.NANO
local GRASS, TREE, SEED = "nullius-grass", "nullius-tree", "nullius-tree-seed"
local WOOD, CHIP = "nullius-wood", "nullius-wood-chip"
local FC1 = "nullius-flotation-cell-1"
local HP1, HP3 = "nullius-hydro-plant-1", "nullius-hydro-plant-3"

local CASES = {
  bred(HP3, "tree", 100, {[GRASS] = 4, stone = 4},
    {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20}, TREE, GRASS, {[GRASS] = 2, [SLUDGE] = 2}),
  breed(FC1, "tree-dormancy", 1, {[TREE] = 2}, {}, {strain = SEED, aged = TREE, amount = 3}),
  breed(HP1, "tree-germination", 1, {[SEED] = 2}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10},
    {strain = TREE, aged = SEED, amount = 1}),
  case(FC1, "tree-wood-harvest", {[TREE] = 2}, {}, {[WOOD] = 16, [CHIP] = 6}, {}),
  case(FC1, "selected-tree-wood-harvest", {["nullius-selected-tree"] = 2}, {}, {[WOOD] = 28, [CHIP] = 8}, {}),
  case(FC1, "dendrology-pack", {[TREE] = 2, [WOOD] = 10}, {}, {["nullius-dendrology-pack"] = 2}, {}),
  case(NANO, "tree-genome", {["nullius-grass-genome"] = 2, ["nullius-mechanical-pack"] = 8},
    {["nullius-nucleotides"] = 6}, {["nullius-tree-genome"] = 1}, {["nullius-wastewater"] = 3}),
  case(NANO, "tree-progenitor", {["nullius-tree-genome"] = 1, ["nullius-sugar"] = 5, ["nullius-rubber"] = 3,
    ["nullius-cellulose"] = 25}, {["nullius-protocell"] = 18, ["nullius-amino-acids"] = 12, ["nullius-bacteria"] = 1},
    {["nullius-tree-progenitor"] = 1}, {["nullius-wastewater"] = 12}),
}
lines.roles(CASES, {name = "tree", machine = HP1, screener = HP3,
  feed = {{["nullius-digestate"] = 2}, {["nullius-carbon-dioxide"] = 10, ["nullius-ammonia"] = 5}},
  selection = {{stone = 4}, {}}, founding = {{}, {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20}}})

lines.run{case = "gleba-botany-2", research = "nullius-botany-2", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-botany-1", "nullius-physics", "nullius-bioreactor-engineering-3",
    "nullius-chemical-engineering-3"},
  spoiling = {TREE, "nullius-selected-tree", SEED, "nullius-tree-genome", "nullius-tree-progenitor"}}
