local astronomy = {
  planets = {"fulgora", "gleba", "nauvis", "vulcanus"},
  -- The ordinary dish, the Vulcanus dish and the ordinary dish's Gleba nutrient mode.
  dishes = {"nullius-radio-dish", "nullius-radio-dish-pneumatic", "nullius-radio-dish-nutrient"},
  field_prefix = "nullius-dish-collision-",
}
function astronomy.is_dish(name)
  return name == astronomy.dishes[1] or name == astronomy.dishes[2] or name == astronomy.dishes[3]
end
-- Each remote planet's research that unlocks its recording.
function astronomy.research(planet)
  return "nullius-" .. planet .. "-radio-astronomy"
end
function astronomy.recording(planet)
  return "nullius-" .. planet .. "-interferometric-recording"
end
function astronomy.sets()
  local sets = {}
  for mask = 1, 2 ^ #astronomy.planets - 1 do
    local set = {}
    for i, planet in ipairs(astronomy.planets) do
      if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then set[#set + 1] = planet end
    end
    sets[#sets + 1] = set
  end
  return sets
end
return astronomy
