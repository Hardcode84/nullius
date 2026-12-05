-- The runner appends this interface to each version's mod control file.
remote.add_interface("release-upgrade", {
  seed = function()
    local force = game.forces.player
    for _, name in ipairs({"nullius-probe-vulcanus", "nullius-pneumatic-technology", "nullius-geology-2",
        "nullius-limestone-processing-1", "nullius-pressure-containment",
        "nullius-climatology-2", "nullius-air-separation-2", "nullius-mass-production-7", "nullius-primitive-robotics", "nullius-explosives-2", "nullius-mass-production-6",
        "nullius-plumbing-6"}) do
      force.technologies[name].researched = true
    end
    probe.on_probe_researched("nullius-probe-vulcanus", force)
    local body = probe.get_landing(force).android
    body.insert{name = "nullius-iron-plate", count = 17}
    local tag = force.add_chart_tag(body.surface, {
      position = body.position, text = "Upgrade body",
      icon = {type = "item", name = "character"},
    })
    assert(tag, "fixture map marker was not created")
    storage.nullius_android_tag = {[body.unit_number] = tag}
    storage.nullius_tag_android = {[force.index .. ":" .. tag.tag_number] = body}
    storage.release_upgrade_fixture = {body = body, unit = body.unit_number, tag = tag}
    probe.on_probe_researched("nullius-probe-fulgora", force)
    local fulgora = probe.get_landing(force, "nullius-fulgora")
    fulgora.android.insert{name="nullius-iron-plate",count=19}
    storage.release_upgrade_fixture.fulgora_body=fulgora.android
    local lost = game.create_force("lost-probe")
    probe.on_probe_researched("nullius-probe-vulcanus", lost)
    probe.get_landing(lost).android.destroy()
  end,
  verify = function()
    assert(script.active_mods["nullius-star"] == candidate_version, "candidate was not loaded")
    local fixture = storage.release_upgrade_fixture
    local body = fixture.body
    local force = body.force
    local landing = probe.get_landing(force)
    assert(landing and landing.android == body and landing.unit == fixture.unit,
      "upgrade replaced the probe body")
    assert(body.get_item_count("nullius-iron-plate") == 17, "body inventory changed")
    assert(storage.nullius_probe_androids == nil, "old probe storage remains")
    assert(fixture.tag.valid and fixture.tag.text == "Upgrade body", "marker changed")
    assert(storage.nullius_tag_android[force.index .. ":" .. fixture.tag.tag_number] == body,
      "marker reverse lookup was not converted")
    assert(storage.nullius_tag_android[fixture.tag.tag_number] == nil, "old marker key remains")
    for _, name in ipairs({"nullius-geology-pack-vulcanus-2",
        "nullius-climatology-pack-vulcanus-2", "nullius-vulcanus-residual-gas",
        "nullius-boxed-geology-pack-vulcanus-2", "nullius-boxed-climatology-pack-vulcanus-2", "nullius-anfo-explosive", "nullius-boxed-anfo-explosive"}) do
      assert(force.recipes[name].enabled, "researched recipe remains locked: " .. name)
    end
    assert(force.character_logistic_requests, "primitive robotics did not enable personal logistics")
    -- Plumbing 6 before the upstream progression keeps the legacy tank, also
    -- through the technology resets of later mod changes.
    assert(force.recipes["nullius-legacy-large-tank-3"].enabled, "upgrade lost the legacy tank")
    force.reset_technology_effects()
    assert(force.recipes["nullius-legacy-large-tank-3"].enabled, "technology reset lost the legacy tank")
    probe.on_probe_researched("nullius-probe-vulcanus", force)
    assert(body.surface.count_entities_filtered{name = "nullius-landing-main", force = force} == 1,
      "upgrade duplicated landing supplies")
    assert(probe.get_landing(force).android == body, "reactivation replaced the body")
    local lost = game.forces["lost-probe"]
    probe.on_probe_researched("nullius-probe-vulcanus", lost)
    assert(not probe.get_landing(lost).android.valid, "upgrade recreated the destroyed probe")
    assert(body.surface.count_entities_filtered{name = "nullius-landing-main", force = lost} == 1,
      "upgrade duplicated destroyed-probe supplies")
    probe.on_probe_researched("nullius-probe-fulgora", force)
    local fulgora = probe.get_landing(force, "nullius-fulgora")
    assert(fulgora and fulgora.android.valid and fulgora.android.surface.name == "nullius-fulgora",
      "upgraded force cannot activate Fulgora")
    assert(fulgora.android == fixture.fulgora_body, "upgrade replaced the Fulgora body")
    assert(fulgora.android.get_item_count("nullius-iron-plate") == 19, "Fulgora inventory changed")
    assert(fulgora.android.surface.count_entities_filtered{name="nullius-landing-main",force=force} == 1,
      "upgrade duplicated Fulgora supplies")
    assert(probe.get_landing(force).android == body, "Fulgora overwrote the upgraded Vulcanus body")
    helpers.write_file("upgrade-result.json", helpers.table_to_json{
      status = "pass", from = "0.0.5", to = script.active_mods["nullius-star"],
      factorio_version = script.active_mods.base, tick = game.tick,
    }, false)
  end,
})
