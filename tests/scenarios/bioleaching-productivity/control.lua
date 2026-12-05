-- given: Tailings Bioleaching researched with its prerequisites; Bioleaching Productivity
--   researched level by level; declared gravel, mineral dust, water, goop and wild culture.
-- place: two tier 1 flotation cells on Nauvis, switched to bioreactor mode.
-- act: after enough levels for one bonus craft, run one craft each of gravel and mineral
--   dust bioleaching.
-- run: until both crafts finish.
-- expect: each level costs its quadratic count of biochemistry packs and adds productivity to
--   the tailings recipes but not to rock or leach-residue leaching; in machines the bonus stops
--   at the recipe cap, so one craft finishes one bonus craft that repeats only its metal.
local research = require("__nullius-star__/scripts/research")
local CASE = "bioleaching-productivity"
local TECHNOLOGY = "nullius-bioleaching-productivity-1"
local GOOP = "nullius-nutrient-goop"
local TARGETS = {"nullius-sludge-bioleaching", "nullius-gravel-bioleaching", "nullius-mineral-dust-bioleaching"}
local CRAFTED = {"nullius-gravel-bioleaching", "nullius-mineral-dust-bioleaching"}
-- Levels 1 to 180 add 1.8 productivity; with the tier 1 bioreactor's 0.2 one craft would fill
-- the bar twice, but the 1.5 cap fills it once.
local LEVELS = 180
local METALS = {["nullius-crushed-iron-ore"] = true, ["nullius-aluminum-hydroxide"] = true}

local function check(ok, message)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = message end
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

local function load(reactor, recipe)
  for _, ingredient in pairs(recipe.ingredients) do
    if ingredient.type == "fluid" then
      check(reactor.insert_fluid{name = ingredient.name, amount = ingredient.amount} == ingredient.amount,
        recipe.name .. " bioreactor refused " .. ingredient.name)
    else
      check(reactor.insert{name = ingredient.name, count = ingredient.amount} == ingredient.amount,
        recipe.name .. " bioreactor refused " .. ingredient.name)
    end
  end
end

local function place_reactors()
  local surface = game.surfaces.nauvis
  surface.request_to_generate_chunks({0, 0}, 2)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "landfill", position = {x, y}} end end
  surface.set_tiles(tiles)
  storage.reactors = {}
  for index, name in ipairs(CRAFTED) do
    local position = {10 * index - 15, 0}
    local cell = assert(surface.create_entity{name = "nullius-flotation-cell-1", position = position, force = "player"})
    check(remote.call("nullius-test-transitions", "execute", cell), "no bioreactor mode on Nauvis")
    local reactor = assert(surface.find_entity("nullius-flotation-cell-1-bioreactor", position), "bioreactor missing")
    reactor.set_recipe(name)
    reactor.get_fuel_inventory().insert{name = GOOP, count = 5}
    load(reactor, prototypes.recipe[name])
    storage.reactors[name] = reactor
  end
end

-- Checks the level just reached, then queues the next one or places the machines.
local function advance()
  local force = game.forces.player
  local technology = force.technologies[TECHNOLOGY]
  local done = technology.level - 1
  if done <= 3 then
    check(technology.research_unit_count == 100 * technology.level ^ 2,
      "level " .. technology.level .. " costs " .. technology.research_unit_count)
    for _, name in ipairs(TARGETS) do
      check(math.abs(force.recipes[name].productivity_bonus - 0.01 * done) < 1e-9,
        name .. " has productivity " .. force.recipes[name].productivity_bonus .. " after " .. done .. " levels")
    end
  end
  if done == LEVELS then
    for _, name in ipairs({"nullius-gleba-rock-leaching", "nullius-gleba-aluminum-leaching"}) do
      check(force.recipes[name].productivity_bonus == 0, name .. " gained productivity")
    end
    place_reactors()
    return
  end
  check(force.add_research(technology), "refused Bioleaching Productivity level " .. technology.level)
  force.research_progress = 1
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name == TECHNOLOGY then storage.advance_tick = event.tick + 1 end
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    local technology = force.technologies[TECHNOLOGY]
    check(technology.prototype.research_unit_ingredients[1].name == "nullius-biochemistry-pack"
      and #technology.prototype.research_unit_ingredients == 1, "Bioleaching Productivity takes other packs")
    research.complete_with_prerequisites(force.technologies["nullius-tailings-bioleaching"])
    advance()
    return
  end
  if storage.advance_tick == event.tick then advance() return end
  if not storage.reactors then return end
  local pending = false
  for _, reactor in pairs(storage.reactors) do pending = pending or reactor.products_finished < 2 end
  if pending and event.tick < 2350 then return end
  for name, reactor in pairs(storage.reactors) do
    -- One craft plus one capped bonus craft, which repeats only the metal.
    check(reactor.products_finished == 2, name .. " finished " .. reactor.products_finished .. " crafts")
    for _, product in pairs(prototypes.recipe[name].products) do
      local made = reactor.get_output_inventory().get_item_count(product.name)
      local expected = (METALS[product.name] and 2 or 1) * product.amount
      check(made == expected, name .. " made " .. made .. " " .. product.name .. ", expected " .. expected)
    end
  end
  finish(event.tick)
end)
