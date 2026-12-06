-- Builds a planet's tip contract: a title tip that opens with the planet's research
-- done before transfer, then a chain in which each tip activates once the preceding
-- tip has been read. Each chain row is {name, tag}.
return function(planet, category_order, technology, chain)
  local tips = {
    {
      name = "nullius-" .. planet .. "-briefing",
      tag = "[planet=nullius-" .. planet .. "]",
      order = "a",
      is_title = true,
      trigger = {type = "research", technology = technology},
    },
  }
  for index, row in ipairs(chain) do
    tips[#tips + 1] = {
      name = row[1],
      tag = row[2],
      order = string.char(string.byte("a") + index),
      indent = 1,
      trigger = {type = "dependencies-met"},
      dependencies = {tips[index].name},
    }
  end
  return {
    category = {name = "nullius-" .. planet, order = category_order},
    tips = tips,
  }
end
