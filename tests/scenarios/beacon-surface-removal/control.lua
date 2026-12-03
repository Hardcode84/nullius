-- Given two surfaces with a large beacon on each, delete one surface.
-- Check that the other beacon keeps its four fields and can be removed normally.
local case = "beacon-surface-removal"
local fields = {"nullius-beacon-interference-horizontal", "nullius-beacon-interference-vertical"}
script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  if event.tick == 1 then
    for _, name in ipairs({"keep-beacon", "remove-beacon"}) do
      local surface = game.create_surface(name, {width=128, height=128})
      surface.request_to_generate_chunks({0, 0}, 1)
      surface.force_generate_chunk_requests()
      assert(surface.create_entity{name="nullius-large-beacon-1", position={0, 0}, force="player", raise_built=true})
      assert(surface.count_entities_filtered{name=fields} == 4, "large beacon needs four fields")
    end
    game.delete_surface("remove-beacon")
  elseif event.tick == 2 then
    local kept = game.surfaces["keep-beacon"]
    assert(kept.count_entities_filtered{name=fields} == 4, "deleting another surface removed the fields")
    kept.find_entities_filtered{name="nullius-large-beacon-1"}[1].destroy()
  elseif event.tick == 3 then
    assert(game.surfaces["keep-beacon"].count_entities_filtered{name=fields} == 0, "orphan beacon fields")
    helpers.write_file("factorio-tests/" .. case .. ".json", helpers.table_to_json{
      schema=1, case=case, status="pass", assertions=4, failure_count=0, tick=event.tick,
      factorio_version=script.active_mods.base}, false)
    script.on_nth_tick(1, nil)
  end
end)
