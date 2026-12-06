local products = {}
products.probability = "independent_probability"

-- Use explicit integer bounds, so loot samples the same amounts as item products.
function products.loot(name, minimum, maximum, probability)
  minimum, maximum = math.floor(minimum), math.floor(maximum)
  return {type="item", name=name, amount_min=minimum, amount_max=maximum,
    independent_probability=probability or 1}
end

products.crystal = {
  mining = {
    {type="item", name="nullius-silica", amount=16},
    {type="item", name="nullius-alumina", amount=8},
  },
  loot = {
    products.loot("nullius-silica", 4, 12),
    products.loot("nullius-alumina", 2, 6),
  },
}
return products
