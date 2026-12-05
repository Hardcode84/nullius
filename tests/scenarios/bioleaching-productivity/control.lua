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
local productivity = require("__nullius-star__/scenarios/infinite-productivity")
local CASE = "bioleaching-productivity"
local TECHNOLOGY = "nullius-bioleaching-productivity-1"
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

local function advance()
  local force = game.forces.player
  if not productivity.step(check, force.technologies[TECHNOLOGY], TARGETS, LEVELS) then return end
  for _, name in ipairs({"nullius-gleba-rock-leaching", "nullius-gleba-aluminum-leaching"}) do
    check(force.recipes[name].productivity_bonus == 0, name .. " gained productivity")
  end
  storage.reactors = productivity.bioreactors(check, CRAFTED)
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name == TECHNOLOGY then storage.advance_tick = event.tick + 1 end
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    productivity.check_pack(check, force.technologies[TECHNOLOGY], "nullius-biochemistry-pack")
    research.complete_with_prerequisites(force.technologies["nullius-tailings-bioleaching"])
    advance()
    return
  end
  if storage.advance_tick == event.tick then advance() return end
  if not storage.reactors then return end
  if productivity.pending(storage.reactors) and event.tick < 2350 then return end
  productivity.verify_bonus_craft(check, storage.reactors, function(name) return METALS[name] end)
  finish(event.tick)
end)
