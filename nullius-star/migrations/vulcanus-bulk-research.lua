-- Boxed Vulcanus-only recipes moved from mass production research to Vulcanus bulk
-- research after it. Forces that already have every prerequisite keep those recipes;
-- the list follows prerequisite order.
for _, force in pairs(game.forces) do
  for _, name in ipairs({"nullius-bulk-water-quenching", "nullius-bulk-polymer-free-parts-1",
      "nullius-bulk-polymer-free-parts-2", "nullius-bulk-polymer-free-parts-3",
      "nullius-bulk-refractory-materials-2", "nullius-bulk-vulcanus-science"}) do
    local technology = force.technologies[name]
    local ready = true
    for _, prerequisite in pairs(technology.prerequisites) do
      ready = ready and prerequisite.researched
    end
    if ready then technology.researched = true end
  end
end
