-- given: Botany 2, Biochemistry 4, High Pressure Chemistry 2, Bioreactor Engineering 3 and
--   Chemical Engineering 3 with their prerequisites; declared trees, worms, carbon dioxide and
--   ammonia; nauvis-biochemistry-5.args and gleba-worked-soil.args prove the recipe closes at
--   Biochemistry 5.
-- place: a hydro plant in Gleba mode on cleared Gleba ground.
-- act: research Biochemistry 5; propagate trees on worked soil ten times from trees aged to 40%
--   of their spoil time and fresh worms.
-- run: 15000 ticks of batches, refilling inputs and collecting outputs every second.
-- expect: every Biochemistry 5 recipe is locked before the research and open after it. Trees
--   come at least once and only in fours; overgrowth within one per batch. One tree and one
--   worm make each batch, so the trees are at least half as spoiled as their aged parent and
--   fresher than it.
local lines = require("__nullius-star__/scenarios/gleba-line-research")

local CASES = {
  lines.breed("nullius-hydro-plant-1", "worked-soil-tree-propagation", 10,
    {["nullius-tree"] = 1, ["nullius-worm"] = 1}, {["nullius-carbon-dioxide"] = 10, ["nullius-ammonia"] = 5},
    {strain = "nullius-tree", aged = "nullius-tree", share = 0.5, amount = 4, caps = {[lines.OVERGROWTH] = 1}}),
}

lines.run{case = "gleba-worked-soil", research = "nullius-biochemistry-5", cases = CASES, verify_tick = 15000,
  prerequisites = {"nullius-botany-2", "nullius-biochemistry-4", "nullius-high-pressure-chemistry-2",
    "nullius-bioreactor-engineering-3", "nullius-chemical-engineering-3"},
  spoiling = {}}
