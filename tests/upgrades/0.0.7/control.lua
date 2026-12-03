-- given: released Volcanic Alkali Processing research, a hydro plant set to volcanic
-- causticization, a chemical plant set to volcanic saline and a medium furnace set to
-- gypsum decomposition, a large beacon, two probe landings, a force without alkali research,
-- and mass production research with and without the Vulcanus research before Vulcanus bulk research.
-- act: save, then load and reload with the candidate mod; reset technology effects.
-- expect: the research and recipes carry over under their common names, every machine
-- keeps its recipe, beacon fields keep their owners, both probe bodies survive the upgrade,
-- and the unresearched force gains nothing. Vulcanus bulk research follows the Vulcanus research:
-- the force with it keeps every boxed Vulcanus recipe, the force without it loses them.
script.on_init(function() remote.call("release-upgrade", "seed") end)
script.on_nth_tick(1, function()
  remote.call("release-upgrade", "verify")
  if game.tick == 1 then game.auto_save("release-upgraded") end
end)
