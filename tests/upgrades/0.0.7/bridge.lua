-- Alkali Processing, causticization and gravel leaching were renamed from their
-- volcanic names after this release. Medium furnaces gained an oxygen output for
-- gypsum decomposition.
local function assert_alkali(force)
  assert(force.technologies["nullius-alkali-processing"].researched, "lost Volcanic Alkali Processing research")
  for _, name in ipairs({"nullius-causticization", "nullius-gravel-leaching"}) do
    assert(force.recipes[name].enabled, "researched Alkali Processing lost " .. name)
  end
end

-- Planet-only recipes left ordinary and mass production research for planet research.
local PLANET = {
  ["nullius-bulk-water-quenching"] = {"nullius-boxed-quenched-iron-plate", "nullius-boxed-quenched-aluminum-rod"},
  ["nullius-bulk-polymer-free-parts-1"] = {"nullius-boxed-motor-2-vulcanus"},
  ["nullius-bulk-polymer-free-parts-2"] = {"nullius-boxed-transformer-vulcanus", "nullius-boxed-thermite-explosive"},
  ["nullius-bulk-polymer-free-parts-3"] = {"nullius-boxed-medium-tank-2-vulcanus", "nullius-boxed-solar-panel-1-vulcanus"},
  ["nullius-bulk-refractory-materials"] = {"nullius-boxed-heat-pipe-2-vulcanus"},
  ["nullius-vulcanus-geology-2"] = {"nullius-geology-pack-vulcanus-2"},
  ["nullius-vulcanus-climatology-2"] = {"nullius-climatology-pack-vulcanus-2"},
  ["nullius-bulk-vulcanus-science"] = {"nullius-boxed-geology-pack-vulcanus-2", "nullius-boxed-climatology-pack-vulcanus-2"},
  ["nullius-vulcanus-argon"] = {"nullius-vulcanus-residual-gas"},
  ["nullius-volcanic-gas-decompression"] = {"nullius-decompress-volcanic-gas"},
  ["nullius-high-temperature-resin"] = {"nullius-high-temperature-resin"},
  ["nullius-vulcanus-alignment"] = {"nullius-align-identification-card-vulcanus"},
  ["nullius-fulgora-air-separation-2"] = {"nullius-air-separation-fulgora-2", "nullius-residual-separation-fulgora"},
  ["nullius-fulgora-pressure-separation"] = {"nullius-pressure-air-separation-fulgora"},
}
local ORDINARY_RESEARCH = {"nullius-mass-production-4", "nullius-mass-production-5", "nullius-mass-production-6",
  "nullius-mass-production-7", "nullius-air-separation-2", "nullius-high-pressure-chemistry",
  "nullius-sulfur-processing-2", "nullius-organic-chemistry-5", "nullius-limestone-processing-1",
  "nullius-pressure-containment", "nullius-alignment-1"}
local PLANET_RESEARCH = {"nullius-pneumatic-technology", "nullius-water-quenching",
  "nullius-vulcanus-refractory-engineering", "nullius-bulk-refractory-materials", "nullius-primitive-filtration"}

local function assert_planet(force, kept)
  for technology, recipes in pairs(PLANET) do
    assert(force.technologies[technology].researched == kept,
      force.name .. (kept and " lost " or " gained ") .. technology)
    for _, recipe in ipairs(recipes) do
      assert(force.recipes[recipe].enabled == kept, force.name .. (kept and " lost " or " kept ") .. recipe)
    end
  end
end

-- Biology 2, Botany 1, Zoology 1, Botany 2, Biochemistry 5, Zoology 2 and Zoology 3 gained the
-- Gleba line recipes. The engine applies new unlocks of researched technology on load, so a
-- force that researched them has them without a migration.
local BIOLOGY_LINES = {"nullius-cyanobacteria-breeding", "nullius-protist-propagation", "nullius-algae-screening",
  "nullius-selected-algae-oil-harvest", "nullius-grass-breeding", "nullius-selected-grass-cellulose-harvest",
  "nullius-worm-breeding", "nullius-selected-worm-amino-harvest", "nullius-tree-breeding",
  "nullius-selected-tree-wood-harvest", "nullius-worked-soil-tree-propagation", "nullius-fish-breeding",
  "nullius-selected-fish-oil-harvest", "nullius-arthropod-breeding", "nullius-selected-arthropod-amino-harvest"}
local function assert_biology(force, kept)
  for _, recipe in ipairs(BIOLOGY_LINES) do
    assert(force.recipes[recipe].enabled == kept, force.name .. (kept and " lacks " or " has ") .. recipe)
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
    force.technologies["nullius-biology-2"].researched = true
    force.technologies["nullius-botany-1"].researched = true
    force.technologies["nullius-zoology-1"].researched = true
    force.technologies["nullius-botany-2"].researched = true
    force.technologies["nullius-biochemistry-5"].researched = true
    force.technologies["nullius-zoology-2"].researched = true
    force.technologies["nullius-zoology-3"].researched = true
    -- Both forces had every moved recipe from the ordinary research; only one has the
    -- planet research the new research now follows.
    local planet_control = game.create_force("planet-control")
    for _, name in ipairs(ORDINARY_RESEARCH) do
      force.technologies[name].researched = true
      planet_control.technologies[name].researched = true
    end
    for _, name in ipairs(PLANET_RESEARCH) do force.technologies[name].researched = true end
    for _, recipes in pairs(PLANET) do
      for _, recipe in ipairs(recipes) do
        assert(force.recipes[recipe].enabled, "released research lacks " .. recipe)
      end
    end
    assert(planet_control.recipes["nullius-boxed-motor-2-vulcanus"].enabled, "released mass production lacks Vulcanus boxes")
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
    assert_planet(force, true)
    assert_planet(game.forces["planet-control"], false)
    assert_biology(force, true)
    assert_biology(game.forces["alkali-control"], false)
    force.reset_technology_effects()
    game.forces["planet-control"].reset_technology_effects()
    assert_alkali(force)
    assert_control()
    assert_planet(force, true)
    assert_planet(game.forces["planet-control"], false)
    assert_biology(force, true)
    helpers.write_file("upgrade-result.json", helpers.table_to_json{status = "pass", alkali_research = true,
      machine_recipe = true, control_force = true, planet_research = true, biology_lines = true}, false)
  end,
})
