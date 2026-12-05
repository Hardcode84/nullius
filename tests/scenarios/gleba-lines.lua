-- The Gleba lines as the line research scenarios run them: each line's stock bioreactor and
-- screener, the stock's weight in propagated stock's age when the feed holds another line's
-- stock, and the {items, fluids} of its propagation feed, screening selection and founding.
local FC1, FC3 = "nullius-flotation-cell-1", "nullius-flotation-cell-3"
local HP1, HP3 = "nullius-hydro-plant-1", "nullius-hydro-plant-3"
local CO2, AMMONIA = "nullius-carbon-dioxide", "nullius-ammonia"
local OXYGEN, WATER = "nullius-oxygen", "nullius-water"
local DIGESTATE, CHIP = "nullius-digestate", "nullius-wood-chip"

return {
  cyanobacteria = {name = "cyanobacteria", machine = FC1, screener = FC3,
    feed = {{}, {[CO2] = 10, [WATER] = 10}}, selection = {{}, {[OXYGEN] = 20}},
    founding = {{}, {[CO2] = 20, [WATER] = 20}}},
  protist = {name = "protist", machine = FC1, screener = FC3,
    feed = {{[DIGESTATE] = 2}, {[WATER] = 10}}, selection = {{[DIGESTATE] = 4}, {}},
    founding = {{["nullius-nutrient-goop"] = 2}, {[WATER] = 20}}},
  algae = {name = "algae", machine = HP1, screener = HP3,
    feed = {{["nullius-leach-residue"] = 1}, {[CO2] = 10, [AMMONIA] = 5}}, selection = {{}, {[CO2] = 20}},
    founding = {{}, {[CO2] = 20, [WATER] = 20}}},
  grass = {name = "grass", machine = HP1, screener = HP3,
    feed = {{["nullius-sand"] = 1}, {[CO2] = 10, [AMMONIA] = 5}}, selection = {{["nullius-sand"] = 4}, {}},
    founding = {{}, {[CO2] = 20, [WATER] = 20}}},
  worm = {name = "worm", machine = FC1, screener = FC3,
    feed = {{[DIGESTATE] = 2, ["nullius-sand"] = 1}, {[OXYGEN] = 10}}, selection = {{[DIGESTATE] = 4}, {}},
    founding = {{[DIGESTATE] = 2}, {[OXYGEN] = 20, [WATER] = 20}}},
  tree = {name = "tree", machine = HP1, screener = HP3,
    feed = {{[DIGESTATE] = 2}, {[CO2] = 10, [AMMONIA] = 5}}, selection = {{stone = 4}, {}},
    founding = {{}, {[CO2] = 20, [WATER] = 20}}},
  fish = {name = "fish", machine = FC1, screener = FC3, share = 1 / 3,
    feed = {{["nullius-algae"] = 1, ["nullius-worm"] = 1}, {[OXYGEN] = 10, [WATER] = 20}},
    selection = {{["nullius-limestone"] = 4}, {}}, founding = {{}, {[OXYGEN] = 20, [WATER] = 20}}},
  arthropod = {name = "arthropod", machine = HP1, screener = HP3, share = 1 / 2,
    feed = {{["nullius-grass"] = 1, [CHIP] = 2}, {[OXYGEN] = 10}}, selection = {{[CHIP] = 4}, {}},
    founding = {{[CHIP] = 2}, {[OXYGEN] = 20, [WATER] = 20}}},
}
