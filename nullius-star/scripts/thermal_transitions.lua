local transitions = require("scripts.transitions")
local tier_specs = require("thermal-machine-specs")

local thermal_transitions = {}
local technology_by_base = {}
for _, tier in ipairs(tier_specs) do
  for _, base in ipairs(tier.machines) do technology_by_base[base] = tier.technology end
end

function thermal_transitions.has(base)
  return technology_by_base[base] ~= nil
end

function thermal_transitions.unlocked(force, base)
  local technology = force.technologies[assert(technology_by_base[base], "No thermal mode for " .. base)]
  return technology.researched and force.recipes[base].enabled
end

-- Registered after the planet modes, so an ordinary machine enters those first.
function thermal_transitions.register()
  for _, tier in ipairs(tier_specs) do
    for _, base in ipairs(tier.machines) do
      transitions.register(base, base .. "-thermal", {
        condition = function(_, force) return thermal_transitions.unlocked(force, base) end,
      })
      transitions.register(base .. "-thermal", base)
    end
  end
end

return thermal_transitions
