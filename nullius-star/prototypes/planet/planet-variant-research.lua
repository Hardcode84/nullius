-- Research for one planet's variants of an ordinary research's recipes. It follows the
-- planet's own research and the ordinary research, keeps the ordinary icon, packs and
-- availability, and adds ten planet packs to each unit.
return function(name, order, planet, ordinary_name, recipes, prerequisites)
  local ordinary = data.raw.technology[ordinary_name]
  local ingredients = {{planet.pack, 10}}
  for _, ingredient in ipairs(ordinary.unit.ingredients) do ingredients[#ingredients + 1] = table.deepcopy(ingredient) end
  local effects = {}
  for _, recipe in ipairs(recipes) do effects[#effects + 1] = {type = "unlock-recipe", recipe = recipe} end
  local required = {planet.research, ordinary_name}
  for _, prerequisite in ipairs(prerequisites or {}) do required[#required + 1] = prerequisite end
  return {
    type = "technology", name = name, order = order,
    icon = ordinary.icon, icon_size = ordinary.icon_size, icons = table.deepcopy(ordinary.icons),
    prerequisites = required, effects = effects,
    unit = {count = 10, time = 30, ingredients = ingredients},
    ignore_tech_cost_multiplier = ordinary.ignore_tech_cost_multiplier,
    enabled = ordinary.enabled,
  }
end
