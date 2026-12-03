local CASE = "checkpoint-multisurface"
local RESULT = "factorio-tests/" .. CASE .. ".json"
local INTERFACE = "nullius-test-checkpoints"

local assertions = 0
local failures = {}

local function check(condition, message)
  assertions = assertions + 1
  if not condition then failures[#failures + 1] = message end
end

local function close(actual, expected)
  return math.abs(actual - expected) < 0.000001
end

local function finish(observations)
  local result = {
    schema = 1,
    case = CASE,
    status = (#failures == 0) and "pass" or "fail",
    factorio_version = script.active_mods.base,
    tick = game.tick,
    assertions = assertions,
    failure_count = #failures,
    failures = failures,
    observations = observations,
  }
  helpers.write_file(RESULT, helpers.table_to_json(result), false)
  if #failures > 0 then error(helpers.table_to_json(result)) end
end

local function split_statistic(statistics, name, input, output)
  statistics.set_input_count(name, input)
  statistics.set_output_count(name, output)
end

local function progress(force, checkpoint, requirement)
  return remote.call(INTERFACE, "progress", force.name, checkpoint, requirement)
end

local function research_prerequisites(technology)
  for _, prerequisite in pairs(technology.prerequisites) do
    if not prerequisite.researched then
      research_prerequisites(prerequisite)
      prerequisite.researched = true
    end
  end
end

local function check_replacement_statistics()
  script.on_nth_tick(1, nil)
  local entity = storage.replacement_entity
  local force = entity.force
  local nauvis = game.surfaces.nauvis
  local vulcanus = entity.surface
  local nauvis_builds = force.get_entity_build_count_statistics(nauvis)
  local vulcanus_builds = force.get_entity_build_count_statistics(vulcanus)
  check(game.tick == storage.adjustment_tick + 1,
    "replacement statistics were not checked on the next tick")
  check(close(nauvis_builds.get_input_count(entity.name), 0),
    "replacement build was attributed to Nauvis")
  check(close(vulcanus_builds.get_input_count(entity.name), 1),
    "replacement build was not attributed to Vulcanus")
  check(close(nauvis_builds.get_output_count(entity.name), 0),
    "replacement removal was attributed to Nauvis")
  check(close(vulcanus_builds.get_output_count(entity.name), 1),
    "replacement removal was not attributed to Vulcanus")

  -- Allow the production checkpoint scheduler to scan the available checkpoints.
  script.on_nth_tick(2000, function()
    script.on_nth_tick(2000, nil)
    check(force.technologies["nullius-checkpoint-furnace"].researched,
      "scheduled checkpoint polling did not complete the furnace checkpoint")
    for _, name in ipairs({"iron-ore","bauxite","volcanic-gas","mining"}) do
      check(force.technologies["nullius-checkpoint-"..name].researched,
        "scheduled local-resource checkpoint did not complete: "..name)
    end
    finish({surfaces = {nauvis.name, vulcanus.name, "nullius-fulgora"},
      adjustment_tick = storage.adjustment_tick,
      statistics_tick = storage.adjustment_tick + 1,
      checkpoint_poll_tick = game.tick})
  end)
end

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  check(remote.interfaces[INTERFACE] ~= nil, "missing checkpoint test interface")
  if not remote.interfaces[INTERFACE] then finish({}) return end

  local force = game.forces.player
  local nauvis = game.surfaces.nauvis
  local planet = game.planets["nullius-vulcanus"]
  check(nauvis ~= nil, "missing Nauvis surface")
  check(planet ~= nil, "missing Nullius Vulcanus planet")
  if not nauvis or not planet then finish({}) return end
  local vulcanus = planet.surface or planet.create_surface()
  check(vulcanus ~= nil, "failed to create Nullius Vulcanus surface")
  if not vulcanus then finish({}) return end

  local nauvis_items = force.get_item_production_statistics(nauvis)
  local vulcanus_items = force.get_item_production_statistics(vulcanus)
  split_statistic(nauvis_items, "nullius-iron-ingot", 6, 600)
  split_statistic(vulcanus_items, "nullius-iron-ingot", 10, 900)
  check(close(progress(force, "iron-ingot"), 1),
    "item production checkpoint did not aggregate surfaces")
  check(close(progress(force, "iron-ingot-2"), 1),
    "item consumption checkpoint did not aggregate surfaces")

  split_statistic(nauvis_items, "iron-ore", 0, 0)
  split_statistic(nauvis_items, "nullius-molten-iron-bloom", 159, 0)
  check(progress(force, "iron-ore") < 1,
    "iron ore assay completed before 160 molten iron blooms")
  split_statistic(nauvis_items, "nullius-molten-iron-bloom", 160, 0)
  check(close(progress(force, "iron-ore"), 1),
    "iron ore assay did not accept 160 molten iron blooms")

  split_statistic(nauvis_items, "iron-ore", 400, 0)
  split_statistic(nauvis_items, "nullius-molten-iron-bloom", 0, 0)
  check(close(progress(force, "iron-ore"), 1),
    "iron ore assay did not accept 400 iron ore")

  split_statistic(nauvis_items, "iron-ore", 200, 0)
  split_statistic(vulcanus_items, "nullius-molten-iron-bloom", 80, 0)
  check(close(progress(force, "iron-ore"), 1),
    "iron ore assay did not combine proportional alternatives across surfaces")
  split_statistic(vulcanus_items, "nullius-molten-iron-bloom", 0, 0)

  -- Crushing turns ore into crushed ore on the same surface; count it once.
  split_statistic(nauvis_items, "iron-ore", 300, 0)
  split_statistic(nauvis_items, "nullius-crushed-iron-ore", 250, 0)
  check(close(progress(force, "iron-ore"), 300 / 400),
    "iron ore assay counted ore and its crushed form twice on one surface")
  split_statistic(nauvis_items, "nullius-crushed-iron-ore", 0, 0)

  local nauvis_fluids = force.get_fluid_production_statistics(nauvis)
  local vulcanus_fluids = force.get_fluid_production_statistics(vulcanus)
  split_statistic(nauvis_fluids, "nullius-hydrogen", 400, 0)
  split_statistic(vulcanus_fluids, "nullius-hydrogen", 600, 0)
  split_statistic(nauvis_fluids, "nullius-water", 0, 4000)
  split_statistic(vulcanus_fluids, "nullius-water", 0, 6000)
  check(close(progress(force, "hydrogen"), 1),
    "fluid production checkpoint did not aggregate surfaces")
  check(close(progress(force, "water"), 1),
    "fluid consumption checkpoint did not aggregate surfaces")

  local fulgora = game.planets["nullius-fulgora"].surface or
    game.planets["nullius-fulgora"].create_surface()
  local fulgora_fluids = force.get_fluid_production_statistics(fulgora)
  local gas = "nullius-volcanic-gas"
  local compressed = "nullius-compressed-volcanic-gas"
  split_statistic(nauvis_fluids, gas, 0, 0)
  split_statistic(vulcanus_fluids, gas, 0, 0)
  split_statistic(nauvis_fluids, compressed, 0, 9000)
  split_statistic(vulcanus_fluids, compressed, 0, 9000)
  check(close(progress(force, "volcanic-gas"), 0),
    "volcanic gas analysis counted consumption as production")
  split_statistic(vulcanus_fluids, compressed, 1249, 9000)
  check(close(progress(force, "volcanic-gas"), 4996 / 5000),
    "volcanic gas analysis has the wrong compressed-gas weight")
  split_statistic(vulcanus_fluids, compressed, 1250, 9000)
  check(close(progress(force, "volcanic-gas"), 1),
    "volcanic gas analysis did not accept 1250 compressed gas")
  split_statistic(vulcanus_fluids, compressed, 0, 0)
  split_statistic(nauvis_fluids, gas, 4999, 0)
  check(progress(force, "volcanic-gas") < 1,
    "volcanic gas analysis completed before 5000 ordinary gas")
  split_statistic(nauvis_fluids, gas, 5000, 0)
  check(close(progress(force, "volcanic-gas"), 1),
    "volcanic gas analysis rejected 5000 ordinary gas")
  split_statistic(nauvis_fluids, gas, 2500, 0)
  split_statistic(vulcanus_fluids, compressed, 625, 0)
  check(close(progress(force, "volcanic-gas"), 1),
    "volcanic gas analysis did not combine gas forms across surfaces")
  split_statistic(nauvis_fluids, gas, 0, 0)
  split_statistic(nauvis_fluids, compressed, 500, 0)
  split_statistic(vulcanus_fluids, compressed, 750, 0)
  check(close(progress(force, "volcanic-gas"), 1),
    "volcanic gas analysis did not aggregate compressed gas across surfaces")

  -- given: slurry production on Fulgora, with no gas production elsewhere.
  split_statistic(nauvis_fluids, compressed, 0, 0)
  split_statistic(vulcanus_fluids, compressed, 0, 0)
  local slurry = "nullius-hydrocarbon-slurry"
  split_statistic(fulgora_fluids, slurry, 0, 9000)
  check(close(progress(force, "volcanic-gas"), 0),
    "subsurface extraction counted slurry consumption")
  split_statistic(fulgora_fluids, slurry, 4999, 9000)
  check(close(progress(force, "volcanic-gas"), 4999 / 5000),
    "subsurface extraction has the wrong slurry weight below threshold")
  split_statistic(fulgora_fluids, slurry, 5000, 9000)
  check(close(progress(force, "volcanic-gas"), 1),
    "subsurface extraction rejected 5000 slurry")
  split_statistic(fulgora_fluids, slurry, 2000, 9000)
  split_statistic(nauvis_fluids, gas, 1000, 0)
  split_statistic(vulcanus_fluids, compressed, 500, 0)
  check(close(progress(force, "volcanic-gas"), 1),
    "subsurface extraction did not combine all three alternatives across surfaces")
  -- given: hydrogen sulfide separated from Gleba air, with no other gas production.
  split_statistic(nauvis_fluids, gas, 0, 0)
  split_statistic(vulcanus_fluids, compressed, 0, 0)
  split_statistic(fulgora_fluids, slurry, 0, 0)
  local gleba = game.planets["nullius-gleba"].surface or game.planets["nullius-gleba"].create_surface()
  local gleba_fluids = force.get_fluid_production_statistics(gleba)
  local sulfide = "nullius-hydrogen-sulfide"
  split_statistic(gleba_fluids, sulfide, 0, 9000)
  check(close(progress(force, "volcanic-gas"), 0), "gas analysis counted hydrogen sulfide consumption")
  split_statistic(gleba_fluids, sulfide, 4999, 9000)
  check(close(progress(force, "volcanic-gas"), 4999 / 5000),
    "gas analysis has the wrong hydrogen sulfide weight below threshold")
  split_statistic(gleba_fluids, sulfide, 2500, 9000)
  split_statistic(fulgora_fluids, slurry, 2500, 0)
  check(close(progress(force, "volcanic-gas"), 1),
    "gas analysis did not combine Gleba hydrogen sulfide with Fulgora slurry")
  split_statistic(gleba_fluids, sulfide, 0, 0)

  -- given: Stirling engines placed but not made, then made on Gleba, where they cannot be placed.
  -- expect: the Stirling engine checkpoint counts production only.
  local stirling = "nullius-stirling-engine-2"
  split_statistic(force.get_entity_build_count_statistics(nauvis), stirling, 20, 0)
  check(close(progress(force, "stirling-engine"), 0), "Stirling engine checkpoint counted placements")
  local gleba_items = force.get_item_production_statistics(gleba)
  split_statistic(gleba_items, stirling, 19, 0)
  check(close(progress(force, "stirling-engine"), 19 / 20), "Stirling engine checkpoint has the wrong weight")
  split_statistic(gleba_items, stirling, 20, 20)
  check(close(progress(force, "stirling-engine"), 1), "Stirling engine checkpoint rejected 20 made engines")

  -- act/run/expect: let normal polling complete the slurry-only checkpoint.
  split_statistic(fulgora_fluids, slurry, 5000, 9000)
  research_prerequisites(force.technologies["nullius-checkpoint-volcanic-gas"])

  split_statistic(nauvis_items, "nullius-limestone", 0, 0)
  split_statistic(nauvis_items, "nullius-crushed-limestone", 319, 0)
  check(progress(force, "limestone") < 1,
    "calcite checkpoint completed before 320 crushed calcite")
  split_statistic(nauvis_items, "nullius-crushed-limestone", 320, 0)
  check(close(progress(force, "limestone"), 1),
    "calcite checkpoint did not accept 320 crushed calcite")

  split_statistic(nauvis_items, "nullius-limestone", 500, 0)
  split_statistic(nauvis_items, "nullius-crushed-limestone", 0, 0)
  check(close(progress(force, "limestone"), 1),
    "calcite checkpoint did not accept 500 calcite")

  split_statistic(nauvis_items, "nullius-limestone", 250, 0)
  split_statistic(vulcanus_items, "nullius-crushed-limestone", 160, 0)
  check(close(progress(force, "limestone"), 1),
    "calcite checkpoint did not combine proportional alternatives across surfaces")
  split_statistic(vulcanus_items, "nullius-crushed-limestone", 0, 0)

  split_statistic(nauvis_items, "nullius-sandstone", 0, 0)
  split_statistic(vulcanus_items, "nullius-sand", 799, 0)
  check(progress(force, "sandstone") < 1,
    "sandstone assay completed before 800 sand")
  split_statistic(vulcanus_items, "nullius-sand", 800, 0)
  check(close(progress(force, "sandstone"), 1),
    "sandstone assay did not accept 800 sand")

  split_statistic(nauvis_items, "nullius-sandstone", 1000, 0)
  split_statistic(vulcanus_items, "nullius-sand", 0, 0)
  check(close(progress(force, "sandstone"), 1),
    "sandstone assay did not accept 1000 sandstone")

  split_statistic(nauvis_items, "nullius-sandstone", 500, 0)
  split_statistic(vulcanus_items, "nullius-sand", 400, 0)
  check(close(progress(force, "sandstone"), 1),
    "sandstone assay did not combine proportional alternatives")

  split_statistic(nauvis_items, "nullius-bauxite", 0, 0)
  split_statistic(vulcanus_items, "nullius-molten-aluminum-bloom", 799, 0)
  check(progress(force, "bauxite") < 1,
    "bauxite assay completed before 800 molten aluminum blooms")
  split_statistic(vulcanus_items, "nullius-molten-aluminum-bloom", 800, 0)
  check(close(progress(force, "bauxite"), 1),
    "bauxite assay did not accept 800 molten aluminum blooms")

  split_statistic(nauvis_items, "nullius-bauxite", 2000, 0)
  split_statistic(vulcanus_items, "nullius-molten-aluminum-bloom", 0, 0)
  check(close(progress(force, "bauxite"), 1),
    "bauxite assay did not accept 2000 bauxite")

  split_statistic(nauvis_items, "nullius-bauxite", 1000, 0)
  split_statistic(vulcanus_items, "nullius-molten-aluminum-bloom", 400, 0)
  check(close(progress(force, "bauxite"), 1),
    "bauxite assay did not combine proportional alternatives")

  -- given: declared production/consumption histories on Nauvis and Fulgora.
  -- act/expect: crushed-only thresholds, mixed resources, and consumption exclusion.
  local fulgora_items = force.get_item_production_statistics(fulgora)
  for _, row in ipairs({
    {checkpoint="iron-ore", raw="iron-ore", crushed="nullius-crushed-iron-ore",
      bloom="nullius-molten-iron-bloom", goal=400, below=333, weight=6/5,
      raw_mix=100, crushed_mix=250, recipe="nullius-crushed-iron-ore", ore_input=6},
    {checkpoint="bauxite", raw="nullius-bauxite", crushed="nullius-crushed-bauxite",
      bloom="nullius-molten-aluminum-bloom", goal=2000, below=1428, weight=7/5,
      raw_mix=600, crushed_mix=1000, recipe="nullius-crushed-bauxite", ore_input=7},
  }) do
    local recipe = prototypes.recipe[row.recipe]
    check(recipe.ingredients[1].name==row.raw and recipe.ingredients[1].amount==row.ore_input,
      row.checkpoint.." crushing input ratio changed")
    local output
    for _, product in ipairs(recipe.products) do
      if product.name==row.crushed then output=product.amount end
    end
    check(output==5, row.checkpoint.." crushing output ratio changed")
    for _, stats in ipairs({nauvis_items,vulcanus_items,fulgora_items}) do
      for _, name in ipairs({row.raw,row.crushed,row.bloom}) do
        split_statistic(stats,name,0,9000)
      end
    end
    check(close(progress(force,row.checkpoint),0),row.checkpoint.." counted consumption")
    split_statistic(fulgora_items,row.crushed,row.below,9000)
    check(close(progress(force,row.checkpoint),row.below*row.weight/row.goal),
      row.checkpoint.." incorrect crushed weight below threshold")
    split_statistic(fulgora_items,row.crushed,row.below+1,9000)
    check(close(progress(force,row.checkpoint),1),row.checkpoint.." rejects crushed-only completion")
    split_statistic(fulgora_items,row.crushed,row.crushed_mix,9000)
    split_statistic(nauvis_items,row.raw,row.raw_mix,9000)
    check(close(progress(force,row.checkpoint),1),row.checkpoint.." mixed forms/surfaces failed")
    split_statistic(nauvis_items,row.raw,0,0)
    split_statistic(fulgora_items,row.crushed,row.below+1,9000)
    research_prerequisites(force.technologies["nullius-checkpoint-"..row.checkpoint])
  end

  -- given: consumed iron ore forms on three surfaces.
  -- expect: the mining checkpoint counts each surface's largest form once.
  for _, stats in ipairs({nauvis_items, vulcanus_items, fulgora_items}) do
    for _, name in ipairs({"iron-ore", "nullius-box-iron-ore", "nullius-crushed-iron-ore",
        "nullius-box-crushed-iron-ore", "nullius-molten-iron-bloom"}) do
      -- Production stays: the iron ore assay below still completes from it.
      stats.set_output_count(name, 0)
    end
  end
  nauvis_items.set_output_count("iron-ore", 600000)
  nauvis_items.set_output_count("nullius-crushed-iron-ore", 400000)
  check(close(progress(force, "mining", 1), 0.5),
    "mining checkpoint counted ore crushed on Nauvis twice")
  fulgora_items.set_output_count("nullius-box-crushed-iron-ore", 100000)
  check(close(progress(force, "mining", 1), 1),
    "mining checkpoint did not add boxed crushed ore consumed on Fulgora")

  -- Replace the iron history above and the bauxite assay's consumption history.
  fulgora_items.set_output_count("nullius-box-crushed-iron-ore", 0)
  for _, row in ipairs({
    {requirement=1, ore="iron-ore", crushed="nullius-crushed-iron-ore",
      bloom="nullius-molten-iron-bloom", goal=1200000, blooms=480000},
    {requirement=3, ore="nullius-bauxite", crushed="nullius-crushed-bauxite",
      bloom="nullius-molten-aluminum-bloom", goal=600000, blooms=240000},
  }) do
    for _, stats in ipairs({nauvis_items, vulcanus_items, fulgora_items}) do
      for _, item in ipairs({row.ore, row.crushed, row.bloom}) do
        stats.set_output_count(item, 0)
      end
    end
    vulcanus_items.set_input_count(row.bloom, row.blooms)
    check(close(progress(force, "mining", row.requirement), 0),
      "mining counted production of " .. row.bloom)
    vulcanus_items.set_input_count(row.bloom, 0)
    vulcanus_items.set_output_count(row.bloom, row.blooms - 1)
    vulcanus_items.set_output_count(row.ore, 10)
    check(close(progress(force, "mining", row.requirement), 1 - 2.5 / row.goal),
      "incorrect mining credit one bloom below the target for " .. row.ore)
    vulcanus_items.set_output_count(row.ore, 0)
    vulcanus_items.set_output_count(row.bloom, row.blooms)
    check(close(progress(force, "mining", row.requirement), 1),
      "mining rejected bloom-only consumption of " .. row.bloom)
    vulcanus_items.set_output_count(row.bloom, row.blooms / 2)
    nauvis_items.set_output_count(row.ore, row.goal / 2)
    check(close(progress(force, "mining", row.requirement), 1),
      "mining did not combine Vulcanus blooms with Nauvis " .. row.ore)
  end

  nauvis_items.set_output_count("nullius-sandstone", 900000)
  nauvis_items.set_output_count("nullius-limestone", 300000)
  research_prerequisites(force.technologies["nullius-checkpoint-mining"])

  check(force.technologies["nullius-checkpoint-freshwater"] == nil,
    "obsolete freshwater checkpoint still exists")

  local nauvis_builds = force.get_entity_build_count_statistics(nauvis)
  local vulcanus_builds = force.get_entity_build_count_statistics(vulcanus)
  split_statistic(nauvis_builds, "nullius-small-furnace-1", 2, 0)
  split_statistic(vulcanus_builds, "nullius-small-furnace-1", 3, 1)
  check(close(progress(force, "furnace"), 1),
    "building net-count checkpoint did not aggregate surfaces")

  split_statistic(nauvis_fluids, "nullius-carbon-dioxide", 0, 600000000)
  split_statistic(vulcanus_fluids, "nullius-carbon-dioxide", 0, 900000000)
  check(close(progress(force, "carbon-sequestration", 1), 1),
    "carbon sequestration checkpoint did not aggregate surfaces")

  vulcanus.request_to_generate_chunks({100, 100}, 1)
  vulcanus.force_generate_chunk_requests()
  local tiles = {}
  for x = 98, 102 do
    for y = 98, 102 do
      tiles[#tiles + 1] = {name = "volcanic-soil-dark", position = {x, y}}
    end
  end
  vulcanus.set_tiles(tiles, true, false, false, false)
  local entity = vulcanus.create_entity{
    name = "nullius-small-furnace-1-thermal",
    position = {100, 100},
    force = force,
  }
  check(entity ~= nil, "failed to create replacement-statistics fixture")
  if not entity then finish({}) return end
  split_statistic(nauvis_builds, entity.name, 0, 0)
  split_statistic(vulcanus_builds, entity.name, 0, 0)
  local checkpoint = force.technologies["nullius-checkpoint-furnace"]
  research_prerequisites(checkpoint)
  -- given: prerequisites are researched, but each tested checkpoint is pending.
  for _, name in ipairs({"furnace", "iron-ore", "bauxite", "volcanic-gas", "mining"}) do
    local pending = force.technologies["nullius-checkpoint-"..name]
    pending.researched = false
    check(not pending.researched, name.." checkpoint completed before polling")
  end
  storage.replacement_entity = entity
  storage.adjustment_tick = game.tick
  remote.call(INTERFACE, "adjust_build_statistics", entity, false)
  remote.call(INTERFACE, "adjust_build_statistics", entity, true)
  script.on_nth_tick(1, check_replacement_statistics)
end)
