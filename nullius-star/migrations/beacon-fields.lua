-- Retain the unit number of each beacon field after Factorio removes its surface.
if storage.nullius_beacons then
  storage.nullius_interference_fields = {}
  for unit, beacon in pairs(storage.nullius_beacons) do
    local fields = {}
    for _, field in pairs(beacon.interference) do
      if field.valid then
        fields[field.unit_number] = field
        storage.nullius_interference_fields[field.unit_number] = unit
      end
    end
    beacon.interference = fields
  end
end
