-- Planet-only recipes moved from ordinary and mass production research to planet research
-- after it. Forces that already have every prerequisite keep those recipes; the list
-- follows prerequisite order. Vulcanus identification exists only with alignment.
for _, force in pairs(game.forces) do
  for _, name in ipairs({"nullius-bulk-water-quenching", "nullius-bulk-polymer-free-parts-1",
      "nullius-bulk-polymer-free-parts-2", "nullius-bulk-polymer-free-parts-3",
      "nullius-vulcanus-geology-2", "nullius-vulcanus-climatology-2", "nullius-bulk-vulcanus-science",
      "nullius-vulcanus-argon", "nullius-volcanic-gas-decompression", "nullius-high-temperature-resin",
      "nullius-vulcanus-alignment", "nullius-fulgora-air-separation-2",
      "nullius-fulgora-pressure-separation"}) do
    local technology = force.technologies[name]
    if technology then
      local ready = true
      for _, prerequisite in pairs(technology.prerequisites) do
        ready = ready and prerequisite.researched
      end
      if ready then technology.researched = true end
    end
  end
end
