-- given: Evolution 1 with its prerequisites; declared selected and evolved stock of the six
--   established lines, their feed, selection inputs and fluids; gleba-evolution-2.args through
--   gleba-evolution-7.args prove each evolved grade closes on Gleba at its Evolution research
--   without electricity.
-- place: hydro plant and flotation cell machines in Gleba modes on cleared Gleba ground; then
--   chests holding evolved stock.
-- act: research Evolution 2-7; screen each line's selected grade fifty times and propagate
--   each evolved grade ten times from partly spoiled stock; harvest each evolved grade once;
--   then age the evolved stock in the chests.
-- run: 25000 ticks of batches, refilling inputs and collecting outputs every second, then 90
--   ticks of spoilage.
-- expect: every evolved-grade recipe is locked before its research and open after it.
--   Screening gives evolved stock at least as spoiled as the selected stock; evolved
--   propagation passes on its parent's age as the line's selected propagation does, and any
--   drift back to selected stock comes in whole amounts. Each evolved grade comes at least
--   once and only in whole product amounts. Each harvest gives its declared outputs. Evolved
--   stock spoils into culture sludge.
local lines = require("__nullius-star__/scenarios/gleba-line-research")
local specs = require("__nullius-star__/scenarios/gleba-lines")
local case = lines.case
local FC1 = "nullius-flotation-cell-1"
local AMINO, OIL = "nullius-amino-acids", "nullius-oil"

local function evolved(name) return "nullius-evolved-" .. name end
local CASES = {}
local HARVESTS = {
  algae = case(FC1, "evolved-algae-oil-harvest", {[evolved("algae")] = 3}, {}, {["nullius-sugar"] = 6}, {[OIL] = 70}),
  grass = case(FC1, "evolved-grass-cellulose-harvest", {[evolved("grass")] = 3}, {}, {["nullius-cellulose"] = 14}, {}),
  worm = case(FC1, "evolved-worm-amino-harvest", {[evolved("worm")] = 3}, {}, {}, {[AMINO] = 100}),
  fish = case(FC1, "evolved-fish-oil-harvest", {[evolved("fish")] = 3}, {}, {}, {[OIL] = 100, [AMINO] = 20}),
  tree = case(FC1, "evolved-tree-wood-harvest", {[evolved("tree")] = 2}, {},
    {["nullius-wood"] = 40, ["nullius-wood-chip"] = 10}, {}),
  arthropod = case(FC1, "evolved-arthropod-amino-harvest", {[evolved("arthropod")] = 2}, {}, {}, {[AMINO] = 100}),
}
local ORDER = {"algae", "grass", "worm", "fish", "tree", "arthropod"}
local RESEARCH, SPOILING = {}, {}
for tier, name in ipairs(ORDER) do
  lines.evolved(CASES, specs[name], HARVESTS[name])
  RESEARCH[tier] = "nullius-evolution-" .. (tier + 1)
  SPOILING[tier] = evolved(name)
end

lines.run{case = "gleba-evolution", research = RESEARCH, cases = CASES, verify_tick = 25000,
  prerequisites = {"nullius-evolution-1", "nullius-bioreactor-engineering-3", "nullius-chemical-engineering-3"},
  spoiling = SPOILING}
