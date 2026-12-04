-- given: Botany 2, Zoology 2, Bioreactor Engineering 3 and Chemical Engineering 3 with their
--   prerequisites; declared worms, grass, arthropods, selected arthropods, arthropod eggs,
--   genomes and progenitors, wood chips, sugar, cellulose, physics packs and the fluids each
--   recipe takes; gleba-zoology-3.args proves every unlocked Gleba recipe closes at Zoology 3
--   without electricity.
-- place: hydro plant, flotation cell and nanofabricator machines in Gleba modes on cleared
--   Gleba ground; then chests holding arthropod stock, eggs, a genome and a progenitor.
-- act: research Zoology 3; breed arthropods from partly spoiled worms on wood chips a hundred
--   times; screen arthropods fifty times and propagate arthropods and selected arthropods ten
--   times from partly spoiled stock on fresh grass and wood chips; found arthropods, lay eggs,
--   hatch them, harvest arthropods and selected arthropods, make the zoology pack and the
--   arthropod genome and progenitor once; then age the stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting outputs every second, then 90
--   ticks of spoilage.
-- expect: every Zoology 3 recipe is locked before the research and open after it. Bred and
--   founded arthropods are fresh. One arthropod and one grass make each propagation batch, so
--   propagated stock is at least half as spoiled as its aged parent and fresher than it;
--   screened, laid and hatched stock is at least as spoiled as its living input. Each
--   probabilistic product comes at least once and only in whole product amounts; the worms a
--   bred origin returns come every batch. Harvests, the pack, the genome and the progenitor
--   give their declared outputs. Arthropods, selected arthropods, eggs, the genome and the
--   progenitor spoil into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local case, breed, bred = lines.case, lines.breed, lines.bred
local SLUDGE, NANO = lines.SLUDGE, lines.NANO
local WORM, ARTHROPOD, EGG = "nullius-worm", "nullius-arthropod", "nullius-arthropod-egg"
local CHIP, AMINO = "nullius-wood-chip", "nullius-amino-acids"
local OXYGEN, WATER = "nullius-oxygen", "nullius-water"
local FC1, HP1, HP3 = "nullius-flotation-cell-1", "nullius-hydro-plant-1", "nullius-hydro-plant-3"

local CASES = {
  bred(HP3, "arthropod", 100, {[WORM] = 4, [CHIP] = 4}, {[OXYGEN] = 20, [WATER] = 20}, ARTHROPOD, WORM,
    {[WORM] = 2, [SLUDGE] = 2}),
  breed(FC1, "arthropod-egg-laying", 1, {[ARTHROPOD] = 4}, {}, {strain = EGG, aged = ARTHROPOD, amount = 3}),
  breed(HP1, "arthropod-hatching", 1, {[EGG] = 2, [CHIP] = 1}, {[OXYGEN] = 10},
    {strain = ARTHROPOD, aged = EGG, amount = 2}),
  case(FC1, "arthropod-amino-harvest", {[ARTHROPOD] = 2}, {}, {}, {[AMINO] = 40}),
  case(FC1, "selected-arthropod-amino-harvest", {["nullius-selected-arthropod"] = 2}, {}, {}, {[AMINO] = 70}),
  case(FC1, "zoology-pack", {[ARTHROPOD] = 3}, {[AMINO] = 30}, {["nullius-zoology-pack"] = 2}, {}),
  case(NANO, "arthropod-genome", {["nullius-worm-genome"] = 2, ["nullius-physics-pack"] = 4},
    {["nullius-nucleotides"] = 12}, {["nullius-arthropod-genome"] = 1}, {["nullius-wastewater"] = 10}),
  case(NANO, "arthropod-progenitor", {["nullius-arthropod-genome"] = 1, ["nullius-sugar"] = 8,
    ["nullius-cellulose"] = 12}, {["nullius-protocell"] = 25, [AMINO] = 30, ["nullius-bacteria"] = 1},
    {["nullius-arthropod-progenitor"] = 1}, {["nullius-sludge"] = 10}),
}
lines.roles(CASES, {name = "arthropod", machine = HP1, screener = HP3, share = 1 / 2,
  feed = {{["nullius-grass"] = 1, [CHIP] = 2}, {[OXYGEN] = 10}},
  selection = {{[CHIP] = 4}, {}}, founding = {{[CHIP] = 2}, {[OXYGEN] = 20, [WATER] = 20}}})

lines.run{case = "gleba-zoology-3", research = "nullius-zoology-3", cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-botany-2", "nullius-zoology-2", "nullius-bioreactor-engineering-3",
    "nullius-chemical-engineering-3"},
  spoiling = {ARTHROPOD, "nullius-selected-arthropod", EGG, "nullius-arthropod-genome", "nullius-arthropod-progenitor"}}
