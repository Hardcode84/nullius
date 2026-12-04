-- given: Biology 2, Bioreactor Engineering 3 and Chemical Engineering 3 with their
--   prerequisites; declared algae, grass, selected grass, grass seeds, genomes and progenitors,
--   sand, cellulose, sugar, geology packs and the fluids each recipe takes;
--   gleba-botany-1.args proves every unlocked Gleba recipe closes at Botany 1 without
--   electricity.
-- place: flotation cell, hydro plant and nanofabricator machines in Gleba modes on cleared Gleba
--   ground; then chests holding grass stock, seeds, a boxed seed, a genome and a progenitor.
-- act: research Botany 1; breed grass from partly spoiled algae a hundred times; screen grass
--   fifty times and propagate grass and selected grass ten times from partly spoiled stock;
--   found grass, make it dormant, germinate its seeds, harvest grass and selected grass, make
--   the botany pack and the grass genome and progenitor once; then age the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting breeding outputs every second,
--   then 90 ticks of spoilage.
-- expect: every Botany 1 recipe is locked before the research and open after it. Bred and
--   founded grass is fresh; propagated, screened, dormant and germinated stock at least as
--   spoiled as its living input. Each probabilistic product comes at least once and only in
--   whole product amounts; the algae a bred origin returns come every batch. Harvests, the
--   pack, the genome and the progenitor give their declared outputs. Grass, selected grass,
--   seeds, boxed seeds, the genome and the progenitor spoil into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local SLUDGE, NANO = lines.SLUDGE, lines.NANO
local ALGAE, GRASS, SEED = "nullius-algae", "nullius-grass", "nullius-grass-seed"
local CELLULOSE = "nullius-cellulose"
local FC1 = "nullius-flotation-cell-1"
local HP1, HP3 = "nullius-hydro-plant-1", "nullius-hydro-plant-3"

local CASES = {
  bred(HP3, "grass", 100, {[ALGAE] = 4, ["nullius-sand"] = 4},
    {["nullius-carbon-dioxide"] = 40, ["nullius-water"] = 20}, GRASS, ALGAE,
    {[ALGAE] = 2, [SLUDGE] = 2}),
  breed(FC1, "grass-dormancy", 1, {[GRASS] = 4}, {}, {strain = SEED, aged = GRASS, amount = 3}),
  breed(HP1, "grass-germination", 1, {[SEED] = 2}, {["nullius-carbon-dioxide"] = 10, ["nullius-water"] = 10},
    {strain = GRASS, aged = SEED, amount = 2}),
  case(FC1, "grass-cellulose-harvest", {[GRASS] = 3}, {}, {[CELLULOSE] = 6}, {}),
  case(FC1, "selected-grass-cellulose-harvest", {["nullius-selected-grass"] = 3}, {}, {[CELLULOSE] = 10}, {}),
  case(FC1, "botany-pack", {[GRASS] = 4, [CELLULOSE] = 8}, {}, {["nullius-botany-pack"] = 2}, {}),
  case(NANO, "grass-genome", {["nullius-algae-genome"] = 1, ["nullius-geology-pack"] = 6},
    {["nullius-nucleotides"] = 12, ["nullius-bacteria"] = 1}, {["nullius-grass-genome"] = 1},
    {["nullius-wastewater"] = 5}),
  case(NANO, "grass-progenitor", {["nullius-grass-genome"] = 1, ["nullius-sugar"] = 3},
    {["nullius-protocell"] = 10, ["nullius-amino-acids"] = 8, ["nullius-bacteria"] = 1},
    {["nullius-grass-progenitor"] = 1}, {["nullius-wastewater"] = 8}),
}
lines.roles(CASES, {name = "grass", machine = HP1, screener = HP3,
  feed = {{["nullius-sand"] = 1}, {["nullius-carbon-dioxide"] = 10, ["nullius-ammonia"] = 5}},
  selection = {{["nullius-sand"] = 4}, {}}, founding = {{}, {["nullius-carbon-dioxide"] = 20, ["nullius-water"] = 20}}})

lines.run{case = "gleba-botany-1", research = "nullius-botany-1", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-biology-2", "nullius-bioreactor-engineering-3", "nullius-chemical-engineering-3"},
  spoiling = {GRASS, "nullius-selected-grass", SEED, "nullius-box-grass-seed", "nullius-grass-genome",
    "nullius-grass-progenitor"}}
