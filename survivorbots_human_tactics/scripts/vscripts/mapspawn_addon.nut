// L4D2 Last Stand+ autoload entry point.
// Each enabled add-on gets its own mapspawn_addon script.
// Run in the worldspawn scope once VScript has initialized.

EntFire("worldspawn", "RunScriptFile", "team15_weapon_boot", 0.2);