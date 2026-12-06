-- Planet-only recipes moved from ordinary and mass production research to planet research
-- after it. Forces that already have every prerequisite keep those recipes; passes repeat
-- until none completes, since planet research may follow other planet research.
-- Vulcanus identification exists only with alignment.
local names = {"nullius-bulk-water-quenching", "nullius-bulk-polymer-free-parts-1",
  "nullius-bulk-polymer-free-parts-2", "nullius-bulk-polymer-free-parts-3", "nullius-bulk-refractory-materials",
  "nullius-vulcanus-geology-2", "nullius-vulcanus-climatology-2", "nullius-bulk-vulcanus-science",
  "nullius-vulcanus-argon", "nullius-volcanic-gas-decompression", "nullius-high-temperature-resin",
  "nullius-vulcanus-alignment", "nullius-fulgora-air-separation-2",
  "nullius-fulgora-pressure-separation"}
for _, force in pairs(game.forces) do
  local changed = true
  while changed do
    changed = false
    for _, name in ipairs(names) do
      local technology = force.technologies[name]
      if technology and not technology.researched then
        local ready = true
        for _, prerequisite in pairs(technology.prerequisites) do
          ready = ready and prerequisite.researched
        end
        if ready then
          technology.researched = true
          changed = true
        end
      end
    end
  end
end
