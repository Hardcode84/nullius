-- given: Gleba unlocked, before and after Nutrient Technology, then Gleba Argon; declared goop,
--   gases and hand-craft ingredients.
-- place: test entities on cleared Gleba ground and on Nauvis; one character on each surface.
-- act: check forbidden entity placement, locked nutrient blueprint downgrade, mode switching,
--   fuel release and upgrade chains; then vent gases, filter air and hand-craft Gleba recipes
--   on both surfaces, and assemble one Gleba robot frame in a nutrient small assembler.
-- run: 900 ticks.
-- expect: Gleba blocks electricity generators, water intakes, normal logistic bots, chargers,
--   relays, pneumatic machines, oxygen venting and ordinary air, but not hangars; its filters
--   make Gleba air, which separates into nitrogen and hydrogen sulfide, and in the second
--   separation also residual gas; Gleba air, hydrogen sulfide and residual gas vent, and
--   hydrogen sulfide has no barrel; both Gleba air separations, Gleba robot recipes, Gleba
--   hand crafts, the biochemistry pack from biomolecules and nutrient machines fail on Nauvis,
--   and digestate dissolution fails on Gleba; the robotics checkpoint counts the Gleba frame.
local research = require("__nullius-star__/scripts/research")
local CASE = "gleba-surface-and-modes"
local SULFIDE = "nullius-hydrogen-sulfide"
local DISSOLUTION = "nullius-digestate-dissolution"
local PACK = "nullius-biochemistry-pack-2"
local RESIDUAL = "nullius-residual-gas"
local SEPARATIONS = {"nullius-gleba-air-separation", "nullius-gleba-air-separation-2"}

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
end

local function allowed(conditions, surface)
  for _, condition in pairs(conditions or {}) do
    local value = surface.get_property(condition.property)
    if value < condition.min or value > condition.max then return false end
  end
  return true
end

local function clear_pad(surface, center)
  surface.request_to_generate_chunks(center, 2)
  surface.force_generate_chunk_requests()
  local area = {{center.x - 20, center.y - 20}, {center.x + 20, center.y + 20}}
  for _, e in pairs(surface.find_entities_filtered{area = area}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  local tile_name = surface.name == "nullius-gleba" and "highland-dark-rock" or "grass-1"
  for x = center.x - 20, center.x + 20 do
    for y = center.y - 20, center.y + 20 do
      tiles[#tiles + 1] = {name = tile_name, position = {x, y}}
    end
  end
  surface.set_tiles(tiles)
end

local function finish(tick)
  local failed = #storage.failures > 0
  helpers.write_file("factorio-tests/" .. CASE .. ".json", helpers.table_to_json{
    schema = 1, case = CASE, status = failed and "fail" or "pass", failure_count = #storage.failures,
    failures = storage.failures, assertions = storage.assertions, tick = tick,
    factorio_version = script.active_mods.base}, false)
  script.on_nth_tick(1, nil)
  if failed then error(helpers.table_to_json(storage.failures)) end
end

local GOOP = "nullius-nutrient-goop"

-- A machine's Gleba mode: chemical plants, hydro plants and flotation cells use bioreactor mode.
local function gleba_mode(name)
  local nutrient, bioreactor = name .. "-nutrient", name .. "-bioreactor"
  assert((prototypes.entity[nutrient] ~= nil) ~= (prototypes.entity[bioreactor] ~= nil), "no single Gleba mode for " .. name)
  return prototypes.entity[nutrient] and nutrient or bioreactor
end

local function nutrient(surface, name, position, force)
  local entity = assert(surface.create_entity{name = name, position = position, force = force})
  position = entity.position
  check(remote.call("nullius-test-transitions", "execute", entity), "failed to enter Gleba mode: " .. name)
  local machine = assert(surface.find_entity(gleba_mode(name), position), "missing Gleba mode of " .. name)
  machine.get_fuel_inventory().insert{name = GOOP, count = 5}
  return machine
end

local function blueprinted(surface, name, position, force, recipe)
  recipe = recipe or "nullius-gleba-air-separation"
  local ghost = assert(surface.create_entity{name = "entity-ghost", inner_name = name, position = position,
    force = force, recipe = recipe})
  check(ghost.get_recipe() and ghost.get_recipe().name == recipe, "ghost lost " .. recipe)
  local _, built = ghost.revive()
  return assert(built, "could not build " .. name)
end

local function hand_craft(character, recipe)
  local ok, started = pcall(character.begin_crafting, {recipe = recipe, count = 1})
  return ok and started or 0
end

local function character(surface, position, force, items)
  local body = assert(surface.create_entity{name = "character", position =
    assert(surface.find_non_colliding_position("character", position, 20, 1)), force = force})
  for _, stack in ipairs(items) do
    check(body.insert(stack) == stack.count, "character refused " .. stack.name)
  end
  return body
end

-- Exactly one wild culture isolation, one silica motor and one Gleba robot frame.
local HAND_INPUTS = {
  {name = "nullius-mat-sample", count = 3}, {name = "nullius-iron-wire", count = 2},
  {name = "nullius-iron-plate", count = 1}, {name = "nullius-silica", count = 2},
  {name = "nullius-iron-rod", count = 1}, {name = "nullius-gas-bladder", count = 1},
  {name = "nullius-capacitor", count = 1}, {name = "constant-combinator", count = 1},
}
local HAND_CRAFTS = {
  ["nullius-isolate-wild-culture"] = "nullius-wild-culture",
  ["nullius-motor-1-gleba"] = "nullius-motor-1",
  ["nullius-gleba-robot-frame"] = "nullius-gleba-robot-frame",
}

function start_attempts(force)
  local gleba, nauvis = game.planets["nullius-gleba"].surface, game.surfaces.nauvis
  clear_pad(gleba, {x = 150, y = 80})
  clear_pad(nauvis, {x = 80, y = 80})
  local a = {}
  storage.attempts = a

  -- Gleba air and hydrogen sulfide vent on Gleba; oxygen stays in the same kind of chimney.
  a.air_chimney = nutrient(gleba, "nullius-chimney-3", {140, 70}, force)
  a.sulfide_chimney = nutrient(gleba, "nullius-chimney-3", {130, 70}, force)
  a.residual_chimney = nutrient(gleba, "nullius-chimney-3", {160, 65}, force)
  a.oxygen_chimney = nutrient(gleba, "nullius-chimney-3", {150, 70}, force)
  check(a.air_chimney.insert_fluid{name = "nullius-gleba-air", amount = 400} > 0, "chimney refused Gleba air")
  check(a.sulfide_chimney.insert_fluid{name = SULFIDE, amount = 400} > 0, "chimney refused hydrogen sulfide")
  check(a.residual_chimney.insert_fluid{name = RESIDUAL, amount = 400} > 0, "chimney refused residual gas")
  check(a.oxygen_chimney.insert_fluid{name = "nullius-oxygen", amount = 400} > 0, "chimney refused oxygen")
  a.air_before = a.air_chimney.get_fluid_count("nullius-gleba-air")
  a.sulfide_before = a.sulfide_chimney.get_fluid_count(SULFIDE)
  a.residual_before = a.residual_chimney.get_fluid_count(RESIDUAL)
  -- Each Gleba void is named after the gas it vents.
  for _, fluid in ipairs({"nullius-gleba-air", SULFIDE}) do
    local name = prototypes.recipe["nullius-void-" .. fluid:gsub("^nullius%-", "")].localised_name
    check(name[1] == "recipe-name.nullius-gas-void" and name[2][1] == "fluid-name." .. fluid,
      fluid .. " void is named " .. serpent.line(name))
  end
  -- Without a barrel, hydrogen sulfide cannot leave Gleba.
  check(prototypes.item[SULFIDE .. "-barrel"] == nil, "hydrogen sulfide has a barrel")
  a.oxygen_before = a.oxygen_chimney.get_fluid_count("nullius-oxygen")

  -- Nutrient filters draw Gleba air, and only on Gleba.
  a.gleba_filter = nutrient(gleba, "nullius-air-filter-1", {140, 85}, force)
  local recipe = a.gleba_filter.get_recipe()
  check(recipe and recipe.name == "nullius-gleba-air", "nutrient filter does not draw Gleba air")

  -- Blueprinted nutrient distilleries keep both Gleba air separations on Gleba and separate
  -- declared Gleba air. Script set_recipe skips surface conditions, so the recipe arrives
  -- through the blueprint ghost a player would build. The same blueprints built on Nauvis
  -- drop the recipe.
  a.separators = {}
  for i, recipe in ipairs(SEPARATIONS) do
    local separator = blueprinted(gleba, "nullius-distillery-1-nutrient", {140 + 10 * i, 85}, force, recipe)
    separator.get_fuel_inventory().insert{name = GOOP, count = 5}
    check(separator.insert_fluid{name = "nullius-gleba-air", amount = 300} > 0, "distillery refused Gleba air")
    a.separators[recipe] = separator
    local still = blueprinted(nauvis, "nullius-distillery-1", {90, 85 - 10 * i}, force, recipe)
    check(still.get_recipe() == nil, "blueprinted Nauvis distillery kept " .. recipe)
  end
  check(not nauvis.can_place_entity{name = "nullius-air-filter-1-nutrient", position = {80, 75}, force = force},
    "nutrient air filter placeable on Nauvis")

  -- Digestate dissolves into sludge only off Gleba, where no sludge filtration turns it into minerals.
  local dissolver = blueprinted(gleba, "nullius-hydro-plant-1-bioreactor", {162, 75}, force, DISSOLUTION)
  check(dissolver.get_recipe() == nil, "blueprinted Gleba hydro plant kept digestate dissolution")
  local nauvis_dissolver = blueprinted(nauvis, "nullius-hydro-plant-1", {68, 70}, force, DISSOLUTION)
  check(nauvis_dissolver.get_recipe() and nauvis_dissolver.get_recipe().name == DISSOLUTION,
    "blueprinted Nauvis hydro plant lost digestate dissolution")

  -- The cheap biochemistry pack runs only on Gleba, where its biomolecules come from culture.
  force.recipes[PACK].enabled = true
  local packer = blueprinted(gleba, "nullius-chemical-plant-1-bioreactor", {140, 95}, force, PACK)
  check(packer.get_recipe() and packer.get_recipe().name == PACK, "blueprinted Gleba chemical plant lost " .. PACK)
  local nauvis_packer = blueprinted(nauvis, "nullius-chemical-plant-1", {66, 92}, force, PACK)
  check(nauvis_packer.get_recipe() == nil, "blueprinted Nauvis chemical plant kept " .. PACK)

  -- Gleba hand crafts complete on Gleba and fail on Nauvis.
  a.gleba_hands = character(gleba, {150, 95}, force, HAND_INPUTS)
  a.nauvis_hands = character(nauvis, {80, 90}, force, HAND_INPUTS)
  force.recipes["nullius-gleba-robot-frame"].enabled = true
  for recipe in pairs(HAND_CRAFTS) do
    check(hand_craft(a.gleba_hands, recipe) == 1, "Gleba character could not hand-craft " .. recipe)
    hand_craft(a.nauvis_hands, recipe)
  end
  -- Hand crafts by a character without a player stay out of production statistics, so the
  -- frame the robotics checkpoint counts comes from a machine.
  a.framer = nutrient(gleba, "nullius-small-assembler-1", {130, 95}, force)
  a.framer.set_recipe("nullius-gleba-robot-frame")
  for _, item in ipairs({"nullius-gas-bladder", "nullius-capacitor", "constant-combinator"}) do
    a.framer.insert{name = item, count = 1}
  end
end

function check_attempts()
  local a = storage.attempts
  check(a.air_chimney.get_fluid_count("nullius-gleba-air") < a.air_before, "nutrient chimney did not vent Gleba air")
  check(a.sulfide_chimney.get_fluid_count(SULFIDE) < a.sulfide_before, "nutrient chimney did not vent hydrogen sulfide")
  check(a.oxygen_chimney.get_fluid_count("nullius-oxygen") == a.oxygen_before, "nutrient chimney vented oxygen on Gleba")
  check(a.gleba_filter.get_fluid_count("nullius-gleba-air") > 0, "Gleba filter made no Gleba air")
  check(a.gleba_filter.get_fluid_count("nullius-air") == 0, "Gleba filter made ordinary air")
  check(a.residual_chimney.get_fluid_count(RESIDUAL) < a.residual_before, "nutrient chimney did not vent residual gas")
  for recipe, separator in pairs(a.separators) do
    check(separator.get_recipe() and separator.get_recipe().name == recipe, "Gleba distillery lost " .. recipe)
    check(separator.get_fluid_count("nullius-nitrogen") > 0, recipe .. " made no nitrogen")
    check(separator.get_fluid_count(SULFIDE) > 0, recipe .. " made no hydrogen sulfide")
  end
  local residual = a.separators["nullius-gleba-air-separation-2"].get_fluid_count(RESIDUAL)
  check(residual > 0, "Gleba air separation 2 made no residual gas")
  check(a.separators["nullius-gleba-air-separation"].get_fluid_count(RESIDUAL) == 0,
    "plain Gleba air separation made residual gas")
  for _, product in pairs(HAND_CRAFTS) do
    check(a.gleba_hands.get_item_count(product) > 0, "Gleba hand craft made no " .. product)
    check(a.nauvis_hands.get_item_count(product) == 0, "Nauvis hand craft made " .. product)
  end
  -- The robotics checkpoint counts Gleba robot frames as it counts ordinary ones.
  check(a.framer.products_finished == 1, "Gleba assembler made " .. a.framer.products_finished .. " robot frames")
  local robotics = remote.call("nullius-test-checkpoints", "progress", "player", "robotics", 2)
  check(math.abs(robotics - 1 / 6) < 1e-9, "robotics checkpoint progress " .. robotics .. " from one Gleba frame")
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    research.complete_with_prerequisites(force.technologies["nullius-probe-gleba"])
  elseif event.tick == 2 then
    local gleba = assert(game.planets["nullius-gleba"].surface, "Gleba surface missing")
    local nauvis = game.surfaces.nauvis
    clear_pad(gleba, {x = 80, y = 80})

    -- Forbidden entities on Gleba.
    local forbidden_on_gleba = {
      "nullius-solar-panel-1", "nullius-solar-panel-4",
      "nullius-wind-build-1", "nullius-wind-base-1",
      "nullius-grid-battery-1", "nullius-grid-battery-1-supercapacitor",
      "nullius-stirling-engine-1", "nullius-stirling-engine-3",
      "nullius-turbine-open-standard-1", "nullius-turbine-closed-standard-1",
      "nullius-seawater-intake-1", "nullius-seawater-intake-2",
      "nullius-well-1", "nullius-well-2",
      "nullius-logistic-bot-1", "nullius-logistic-bot-4",
      "nullius-charger-1", "nullius-charger-4", "nullius-relay-1", "nullius-relay-4",
      "nullius-relay-construction-2",
      "nullius-air-filter-1-pneumatic", "nullius-small-assembler-1-pneumatic",
    }
    for _, name in ipairs(forbidden_on_gleba) do
      local proto = assert(prototypes.entity[name], "missing prototype " .. name)
      check(not allowed(proto.surface_conditions, gleba), name .. " allowed on Gleba")
      check(not gleba.can_place_entity{name = name, position = {80, 80}, force = force},
        name .. " placeable on Gleba")
    end

    -- Hangars stand on Gleba; a placed hangar becomes its Gleba mode.
    check(gleba.can_place_entity{name = "nullius-hangar-1", position = {80, 80}, force = force},
      "hangar not placeable on Gleba")

    -- Gleba robots and their parts are made only on Gleba.
    for _, name in ipairs({"nullius-gas-bladder", "nullius-gleba-robot-frame",
        "nullius-gleba-logistic-robot", "nullius-gleba-construction-robot"}) do
      local proto = assert(prototypes.recipe[name], "missing recipe " .. name)
      check(allowed(proto.surface_conditions, gleba), name .. " blocked on Gleba")
      check(not allowed(proto.surface_conditions, nauvis), name .. " allowed on Nauvis")
    end

    -- Compressed oxygen and sulfur dioxide share the oxygen void's rule; venting is run below.
    for _, name in ipairs({"nullius-void-oxygen", "nullius-void-compressed-oxygen", "nullius-void-sulfur-dioxide"}) do
      local proto = assert(prototypes.recipe[name], "missing recipe " .. name)
      check(not allowed(proto.surface_conditions, gleba), name .. " allowed on Gleba")
      check(allowed(proto.surface_conditions, nauvis), name .. " blocked on Nauvis")
    end

    -- Ordinary biology recipes keep no surface condition.
    for _, name in ipairs({"nullius-biochemistry-pack", "nullius-algae"}) do
      local proto = assert(prototypes.recipe[name], "missing recipe " .. name)
      check(#(proto.surface_conditions or {}) == 0, name .. " unexpectedly has surface conditions")
    end

    -- Locked nutrient ghost placed before Nutrient Technology reverts to ordinary entity.
    gleba.create_entity{
      name = "entity-ghost", inner_name = "inserter-nutrient", position = {75.5, 80.5}, force = force, raise_built = true,
    }
    local reverted = gleba.find_entity("entity-ghost", {75.5, 80.5})
    check(reverted ~= nil and reverted.ghost_name == "inserter", "locked nutrient ghost did not revert to inserter")
    if reverted then reverted.destroy() end

    -- Unlock Nutrient Technology for mode-switch and upgrade checks.
    research.complete_with_prerequisites(force.technologies["nullius-nutrient-technology"])
  elseif event.tick == 3 then
    local gleba = game.planets["nullius-gleba"].surface

    -- Mode switching across diverse machine families, health preservation, and fuel spill on exit.
    local switch_cases = {
      {name = "inserter", pos = {70, 75}},
      {name = "nullius-small-assembler-1", pos = {74, 75}},
      {name = "nullius-hydro-plant-1", pos = {80, 75}},
      {name = "nullius-pump-1", pos = {86, 75}},
      {name = "nullius-boxer", pos = {70, 82}},
      {name = "nullius-lab-1", pos = {76, 82}},
      {name = "nullius-biology-lab", pos = {82, 82}},
    }
    for _, case in ipairs(switch_cases) do
      local entity = assert(gleba.create_entity{name = case.name, position = case.pos, force = force})
      local pos = entity.position
      local half = math.floor(entity.max_health / 2)
      entity.health = half
      check(remote.call("nullius-test-transitions", "execute", entity), "failed to enter Gleba mode: " .. case.name)
      local nutrient = gleba.find_entity(gleba_mode(case.name), pos)
      check(nutrient ~= nil, "missing nutrient entity after switch: " .. case.name)
      if nutrient then
        check(math.abs(nutrient.health - half) < 1, "health changed entering Gleba mode: " .. case.name)
        nutrient.get_fuel_inventory().insert{name = "nullius-nutrient-goop", count = 2}
        check(remote.call("nullius-test-transitions", "execute", nutrient), "failed to leave Gleba mode: " .. case.name)
        local back = gleba.find_entity(case.name, pos)
        check(back ~= nil, "missing ordinary entity after return: " .. case.name)
        if back then
          check(math.abs(back.health - half) < 1, "health changed leaving Gleba mode: " .. case.name)
          if back.prototype.electric_energy_source_prototype then
            check(back.energy == 0, "returning to ordinary mode created electric energy: " .. case.name)
          end
          back.destroy()
        end
        local spilled = gleba.find_entities_filtered{name = "item-on-ground", position = pos, radius = 4}
        local goop = 0
        for _, drop in pairs(spilled) do
          if drop.stack.name == "nullius-nutrient-goop" then goop = goop + drop.stack.count end
          drop.destroy()
        end
        check(goop == 2, "leaving Gleba mode did not release fuel for " .. case.name .. " (got " .. goop .. ")")
      end
    end

    -- Released fuel lands on the ground, never on an adjacent belt.
    local ringed = assert(gleba.create_entity{name = "nullius-small-assembler-1", position = {92, 92}, force = force})
    local box, ring = ringed.bounding_box, {}
    for x = math.floor(box.left_top.x) - 1, math.ceil(box.right_bottom.x) do
      for y = math.floor(box.left_top.y) - 1, math.ceil(box.right_bottom.y) do
        if x < box.left_top.x or x > box.right_bottom.x or y < box.left_top.y or y > box.right_bottom.y then
          ring[#ring + 1] = assert(gleba.create_entity{name = "transport-belt", position = {x + 0.5, y + 0.5}, force = force})
        end
      end
    end
    check(remote.call("nullius-test-transitions", "execute", ringed), "failed to enter Gleba mode beside belts")
    local ringed_nutrient = assert(gleba.find_entity(gleba_mode("nullius-small-assembler-1"), {92, 92}))
    ringed_nutrient.get_fuel_inventory().insert{name = "nullius-nutrient-goop", count = 2}
    check(remote.call("nullius-test-transitions", "execute", ringed_nutrient), "failed to leave Gleba mode beside belts")
    local on_belts, on_ground = 0, 0
    for _, belt in ipairs(ring) do
      for line = 1, belt.get_max_transport_line_index() do
        on_belts = on_belts + belt.get_transport_line(line).get_item_count("nullius-nutrient-goop")
      end
      belt.destroy()
    end
    for _, drop in pairs(gleba.find_entities_filtered{name = "item-on-ground", position = {92, 92}, radius = 8}) do
      if drop.stack.name == "nullius-nutrient-goop" then on_ground = on_ground + drop.stack.count end
      drop.destroy()
    end
    check(on_belts == 0 and on_ground == 2, "released fuel: " .. on_belts .. " on belts, " .. on_ground .. " on the ground")
    gleba.find_entity("nullius-small-assembler-1", {92, 92}).destroy()

    -- Upgrade chains stay in their Gleba mode.
    local chains = {
      {"inserter-nutrient", "bob-turbo-inserter-nutrient"},
      {"bob-turbo-inserter-nutrient", "bulk-inserter-nutrient"},
      {"bulk-inserter-nutrient", "bob-express-bulk-inserter-nutrient"},
      {"nullius-small-assembler-1-nutrient", "nullius-small-assembler-2-nutrient"},
      {"nullius-small-assembler-2-nutrient", "nullius-small-assembler-3-nutrient"},
      {"nullius-crusher-1-nutrient", "nullius-crusher-2-nutrient"},
      {"nullius-chemical-plant-1-bioreactor", "nullius-chemical-plant-2-bioreactor"},
      {"nullius-small-furnace-1-nutrient", "nullius-small-furnace-2-nutrient"},
      {"nullius-foundry-1-nutrient", "nullius-foundry-2-nutrient"},
      {"nullius-lab-1-nutrient", "nullius-lab-2-nutrient"},
      {"nullius-pump-1-nutrient", "nullius-pump-2-nutrient"},
      {"nullius-pump-2-nutrient", "pump-nutrient"},
    }
    for _, edge in ipairs(chains) do
      local proto = assert(prototypes.entity[edge[1]], "missing variant " .. edge[1])
      local next_up = proto.next_upgrade
      check(next_up and next_up.name == edge[2],
        edge[1] .. " next_upgrade expected " .. edge[2] .. ", got " .. (next_up and next_up.name or "nil"))
    end

    -- Gleba modes stay out of Factoriopedia, which lists each machine once.
    for name, proto in pairs(prototypes.entity) do
      if name:find("%-nutrient$") or name:find("%-bioreactor$") then
        check(proto.hidden_in_factoriopedia, name .. " is listed in Factoriopedia")
      end
    end

    -- The second Gleba air separation stays locked until Gleba Argon.
    check(not force.recipes["nullius-gleba-air-separation-2"].enabled, "Gleba air separation 2 open before Gleba Argon")
    research.complete_with_prerequisites(force.technologies["nullius-gleba-argon"])
    start_attempts(force)
  elseif event.tick == 900 then
    check_attempts()
    finish(event.tick)
  end
end)
