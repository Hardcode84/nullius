-- Names a fluid void recipe after the fluid it destroys and marks its icon with a cross.
local CROSS = {icon = "__nullius-star__/graphics/icons/red_cross.png", scale = 0.6, icon_size = 64,
  shift = {-10, 10}, tint = {0.8, 0.8, 0.8, 0.8}}

return function(recipe, category)
  recipe.localised_name = {"recipe-name." .. category, {"fluid-name." .. recipe.ingredients[1].name}}
  if recipe.icons ~= nil then
    local icons = table.deepcopy(recipe.icons)
    table.insert(icons, table.deepcopy(CROSS))
    recipe.icons = icons
  end
end
