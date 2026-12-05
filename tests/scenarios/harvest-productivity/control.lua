-- given: Zoology 3 researched with its prerequisites, which covers every line research; each
--   harvest productivity research researched level by level; declared grass and goop.
-- place: one tier 1 flotation cell on Nauvis, switched to bioreactor mode.
-- act: after enough grass levels for one bonus craft, run one grass cellulose harvest.
-- run: until the craft finishes.
-- expect: each research takes only its line's pack, each level costs its quadratic count and
--   adds productivity to the line's base, selected and evolved harvests; no other research
--   changes their productivity and algae harvests take none; one craft finishes one bonus craft.
local research = require("__nullius-star__/scripts/research")
local productivity = require("__nullius-star__/scenarios/infinite-productivity")
local CASE = "harvest-productivity"
local LINES = {
  {line = "grass", harvest = "cellulose-harvest", pack = "botany", levels = 90},
  {line = "tree", harvest = "wood-harvest", pack = "dendrology", levels = 2},
  {line = "worm", harvest = "amino-harvest", pack = "nematology", levels = 2},
  {line = "fish", harvest = "oil-harvest", pack = "ichthyology", levels = 2},
  {line = "arthropod", harvest = "amino-harvest", pack = "zoology", levels = 2},
}
-- Levels 1 to 90 add 0.9 productivity; with the tier 1 bioreactor's 0.2 one craft fills the
-- bar once and no more.
local CRAFTED = {"nullius-grass-cellulose-harvest"}
local GRADES = {"", "selected-", "evolved-"}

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

local function technology_name(spec) return "nullius-" .. spec.line .. "-harvest-productivity-1" end

local function harvests(spec)
  local names = {}
  for _, grade in ipairs(GRADES) do names[#names + 1] = "nullius-" .. grade .. spec.line .. "-" .. spec.harvest end
  return names
end

-- Only a line's own research changes its harvests' productivity.
local function check_exclusive()
  local owner = {}
  for _, spec in ipairs(LINES) do
    for _, name in ipairs(harvests(spec)) do owner[name] = technology_name(spec) end
  end
  for name, technology in pairs(prototypes.technology) do
    for _, effect in pairs(technology.effects) do
      if effect.type == "change-recipe-productivity" and owner[effect.recipe] then
        check(owner[effect.recipe] == name, name .. " changes the productivity of " .. effect.recipe)
      end
    end
  end
end

-- Checks the current line's level, then moves to the next line or places the machine.
local function advance()
  local force = game.forces.player
  local spec = LINES[storage.line]
  if not productivity.step(check, force.technologies[technology_name(spec)], harvests(spec), spec.levels) then return end
  storage.line = storage.line + 1
  if LINES[storage.line] then advance() return end
  for _, grade in ipairs(GRADES) do
    local name = "nullius-" .. grade .. "algae-oil-harvest"
    check(force.recipes[name].productivity_bonus == 0, name .. " gained productivity")
  end
  storage.reactors = productivity.bioreactors(check, CRAFTED)
end

script.on_init(function() storage.assertions, storage.failures, storage.line = 0, {}, 1 end)

script.on_event(defines.events.on_research_finished, function(event)
  local spec = LINES[storage.line]
  if spec and event.research.name == technology_name(spec) then storage.advance_tick = event.tick + 1 end
end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  local force = game.forces.player
  if event.tick == 1 then
    for _, spec in ipairs(LINES) do
      productivity.check_pack(check, force.technologies[technology_name(spec)], "nullius-" .. spec.pack .. "-pack")
    end
    check_exclusive()
    research.complete_with_prerequisites(force.technologies["nullius-zoology-3"])
    advance()
    return
  end
  if storage.advance_tick == event.tick then advance() return end
  if not storage.reactors then return end
  if productivity.pending(storage.reactors) and event.tick < 1750 then return end
  productivity.verify_bonus_craft(check, storage.reactors, function() return true end)
  finish(event.tick)
end)
