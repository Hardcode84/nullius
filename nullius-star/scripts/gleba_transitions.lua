local assemblers = require("scripts.overcharged_assemblers")
local burner_fuel = require("scripts.burner_fuel")
local silo_modes = require("scripts.silo_modes")
local thermal_transitions = require("scripts.thermal_transitions")
local transitions = require("scripts.transitions")

local gleba_transitions = {}
local by_variant = {}

local function is_pump(entity)
  local entity_type = entity.type == "entity-ghost" and entity.ghost_type or entity.type
  return entity_type == "pump"
end

local function replace_machine(entity, name, force)
  if is_pump(entity) then
    local health = entity.type ~= "entity-ghost" and entity.health or nil
    local replacement = assert(replace_pump_valve(entity, name, force), "Could not switch to " .. name)
    if health then replacement.health = health end
    if replacement.type ~= "entity-ghost" and replacement.prototype.electric_energy_source_prototype then
      replacement.energy = 0
    end
    return replacement
  end
  if entity.type == "assembling-machine" or entity.type == "entity-ghost" then
    return assemblers.replace(entity, name, force)
  end
  local health = entity.health
  local replacement = assert(replace_fluid_entity(entity, name, force), "Could not switch to " .. name)
  replacement.health = health
  if replacement.prototype.electric_energy_source_prototype then replacement.energy = 0 end
  return replacement
end

local function replace(entity, name, force)
  local entity_type = entity.type == "entity-ghost" and entity.ghost_type or entity.type
  if entity_type ~= "rocket-silo" then return replace_machine(entity, name, force) end
  return silo_modes.replace(entity, function() return replace_machine(entity, name, force) end)
end

local function unlocked(entity, force)
  return entity.surface.name == "nullius-gleba" and force.technologies["nullius-nutrient-technology"].researched
end

-- A built hangar takes its Gleba mode on Gleba and its ordinary mode anywhere
-- else, so the ordinary item and blueprints from either surface build the right
-- one. Ghosts keep their mode; the swap after building is an engine fast replace,
-- which keeps the wires and settings.
local gleba_hangar, ordinary_hangar = {}, {}
for tier = 1, 4 do
  for _, name in ipairs({"nullius-hangar-" .. tier, "nullius-hangar-construction-" .. tier}) do
    gleba_hangar[name] = name .. "-gleba"
    ordinary_hangar[name .. "-gleba"] = name
  end
end

function gleba_transitions.built(entity)
  if not entity or not entity.valid then return entity end
  local name = entity.type == "entity-ghost" and entity.ghost_name or entity.name
  local hangar = entity.type ~= "entity-ghost" and
    (entity.surface.name == "nullius-gleba" and gleba_hangar or ordinary_hangar)[name]
  if hangar then return replace_machine(entity, hangar, entity.force) end
  local base = by_variant[name]
  if base and not unlocked(entity, entity.force) then
    burner_fuel.release(entity)
    return replace(entity, base, entity.force)
  end
  return entity
end

for _, spec in ipairs(require("shared.gleba-machines")) do
  local ordinary, nutrient = spec.name, spec.name .. "-nutrient"
  local gate = spec.type == "rocket-silo" and silo_modes.gate or nil
  by_variant[nutrient] = ordinary
  transitions.register(ordinary, nutrient, {
    replace_fn = replace,
    condition = unlocked,
    gate = gate,
  })
  -- Heat reaches Gleba from solar collectors, so the nutrient mode moves on to the thermal
  -- mode, as the pneumatic mode does on Vulcanus. Electric modes cannot run on Gleba.
  if thermal_transitions.has(ordinary) then
    transitions.register(nutrient, ordinary .. "-thermal", {
      condition = function(_, force) return thermal_transitions.unlocked(force, ordinary) end,
      on_leave = burner_fuel.release,
      replace_fn = replace,
    })
  end
  transitions.register(nutrient, ordinary, {on_leave = burner_fuel.release, replace_fn = replace, gate = gate})
end

return gleba_transitions
