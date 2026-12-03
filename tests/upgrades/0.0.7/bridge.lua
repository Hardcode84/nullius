-- Alkali Processing, causticization and gravel leaching were renamed from their
-- volcanic names after this release. Medium furnaces gained an oxygen output for
-- gypsum decomposition.
local function assert_alkali(force)
  assert(force.technologies["nullius-alkali-processing"].researched, "lost Volcanic Alkali Processing research")
  for _, name in ipairs({"nullius-causticization", "nullius-gravel-leaching"}) do
    assert(force.recipes[name].enabled, "researched Alkali Processing lost " .. name)
  end
end

local function assert_control()
  local control = game.forces["alkali-control"]
  assert(not control.technologies["nullius-alkali-processing"].researched, "migration researched Alkali Processing")
  assert(not control.recipes["nullius-causticization"].enabled, "unresearched force has causticization")
end

remote.add_interface("release-upgrade", {
  seed = function()
    local force = game.forces.player
    force.technologies["nullius-volcanic-alkali-processing"].researched = true
    force.technologies["nullius-limestone-processing-2"].researched = true
    local surface = game.surfaces.nauvis
    surface.request_to_generate_chunks({64, 64}, 1)
    surface.force_generate_chunk_requests()
    for _, entity in pairs(surface.find_entities_filtered{area = {{56, 56}, {72, 72}}}) do entity.destroy() end
    local tiles = {}
    for x = 56, 72 do for y = 56, 72 do tiles[#tiles + 1] = {name = "concrete", position = {x, y}} end end
    surface.set_tiles(tiles)
    local plant = assert(surface.create_entity{name = "nullius-hydro-plant-1", position = {64, 64}, force = "player"})
    plant.set_recipe("nullius-volcanic-causticization")
    local leacher = assert(surface.create_entity{name = "nullius-chemical-plant-1", position = {60, 68}, force = "player"})
    leacher.set_recipe("nullius-volcanic-saline")
    local furnace = assert(surface.create_entity{name = "nullius-medium-furnace-1", position = {68, 60}, force = "player"})
    furnace.set_recipe("nullius-gypsum-decomposition")
    storage.alkali_machines = {{entity = plant, recipe = "nullius-causticization"},
      {entity = leacher, recipe = "nullius-gravel-leaching"}, {entity = furnace, recipe = "nullius-gypsum-decomposition"}}
    force.technologies["nullius-probe-vulcanus"].researched = true
    probe.on_probe_researched("nullius-probe-vulcanus", force)
    local body = assert(probe.get_landing(force)).android
    storage.upgrade_probe_unit = body.unit_number
    local beacon = assert(surface.create_entity{name="nullius-large-beacon-1",
      position={88, 88}, force=force})
    build_beacon(beacon)
    storage.upgrade_beacon_unit = beacon.unit_number
    assert(storage.nullius_beacons[beacon.unit_number], "released beacon was not registered")
    local source = game.create_force("probe-merged")
    probe.on_probe_researched("nullius-probe-fulgora", source)
    local inherited = assert(probe.get_landing(source, "nullius-fulgora")).android
    storage.upgrade_inherited_probe = inherited.unit_number
    -- Alignment transfers entities before it finishes absorbing the force.
    inherited.force = force
    game.merge_forces(source, force)
    game.create_force("alkali-control")
  end,
  verify = function()
    assert(script.active_mods["nullius-star"] == candidate_version, "candidate was not loaded")
    local force = game.forces.player
    local body = assert(probe.get_landing(force)).android
    assert(body.valid and body.unit_number == storage.upgrade_probe_unit, "upgrade replaced the probe")
    local inherited = assert(probe.get_landing(force, "nullius-fulgora")).android
    assert(inherited.valid and inherited.unit_number == storage.upgrade_inherited_probe,
      "upgrade lost the merged force's probe")
    assert(not probe.get_landing(game.forces["alkali-control"], "nullius-fulgora"),
      "upgrade assigned a probe to the wrong force")
    local unit = storage.upgrade_beacon_unit
    local fields = assert(storage.nullius_beacons[unit]).interference
    assert(table_size(fields) == 4, "upgrade lost beacon fields")
    for id, field in pairs(fields) do
      assert(field.valid and field.unit_number == id and storage.nullius_interference_fields[id] == unit,
        "upgrade lost beacon field ownership")
    end
    assert_alkali(force)
    for _, seeded in ipairs(storage.alkali_machines) do
      assert(seeded.entity.valid, "lost the machine set to " .. seeded.recipe)
      local recipe = seeded.entity.get_recipe()
      assert(recipe and recipe.name == seeded.recipe, seeded.entity.name .. " lost its recipe " .. seeded.recipe)
    end
    assert_control()
    force.reset_technology_effects()
    assert_alkali(force)
    assert_control()
    helpers.write_file("upgrade-result.json", helpers.table_to_json{status = "pass", alkali_research = true,
      machine_recipe = true, control_force = true}, false)
  end,
})
