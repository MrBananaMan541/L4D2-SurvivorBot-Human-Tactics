::SurvivorBots_Human_Tactics.Events.OnGameEvent_round_start <- function (params)
{
	SurvivorBots_Human_Tactics.Survivors.clear();
	SurvivorBots_Human_Tactics.SurvivorsBeenInitialized = false;

	SurvivorBots_Human_Tactics.InitializeSurvivors();
}

::SurvivorBots_Human_Tactics.Events.OnGameEvent_player_hurt <- function (params)
{
	local player = g_MapScript.GetPlayerFromUserID(params["userid"]);
	//printl("[DEBUG] Player in game event player hurt is: " + player.GetPlayerName());
	local currentBotNavArea = NavMesh.GetNavArea(player.GetOrigin(), 120.0);
	//printl("[DEBUG] The current nav area " + player.GetPlayerName() + " is in in game event player hurt is: " + currentBotNavArea);

	if (IsPlayerABot(player))
	{
		local weapon = "";
		if ("weapon" in params)
			weapon = params["weapon"];

		if (currentBotNavArea != null && currentBotNavArea.IsDamaging())
			SurvivorBots_Human_Tactics.TryDodgeSpit(player);
		//If the damage came from spit or flame, continue below
		else if (weapon == "insect_swarm" || weapon == "inferno")
		{
			SurvivorBots_Human_Tactics.TryDodgeSpit(player);
		}
	}
}

//Taken from Left4Bots2, to help with the bot's pathfinding
::SurvivorBots_Human_Tactics.Events.OnGameEvent_spit_burst <- function (params)
{
	if (!SurvivorBots_Human_Tactics.SurvivorsBeenInitialized)
		SurvivorBots_Human_Tactics.InitializeSurvivors();

	local spitter = g_MapScript.GetPlayerFromUserID(params["userid"]);
	local spit = EntIndexToHScript(params["subject"]);

	if (!spitter || !spit || !spitter.IsValid() || !spit.IsValid())
		return;

	printl("SurvivorBots_Human_Tactics.OnGameEvent_spit_burst - spitter: " + spitter.GetPlayerName());

	foreach (bot in SurvivorBots_Human_Tactics.Bots)
	{
		if (bot.IsValid() && !SurvivorBots_Human_Tactics.SurvivorCantMove(bot, bot.GetScriptScope().Waiting))
			SurvivorBots_Human_Tactics.TryDodgeSpit(bot, spit);
	}

	Left4Timers.AddTimer(null, 3.8, ::SurvivorBots_Human_Tactics.SpitterSpitBlockNav.bindenv(::SurvivorBots_Human_Tactics), { spit_ent = spit });
}

//Taken from Left4Bots2 for now
// when "player_death" and "spitter_killed" events fire, can not find acid pool, but in "zombie_death" could
// https://github.com/smilz0/Left4Bots/issues/68
::SurvivorBots_Human_Tactics.Events.OnGameEvent_zombie_death <- function (params)
{
	switch (params["infected_id"]) //common = 0, Smoker = 1, Boomer = 2, Hunter = 3, Spitter = 4, Jockey = 5, Charger = 6, Witch = 7, Tank = 8
	{
		/*case 0: //common
		{
			if (params["victim"] in ::Left4Bots.CommonInfected)
				delete ::Left4Bots.CommonInfected[params["victim"]];

			//printl(Left4Bots.CommonInfected.len());
			break;
		}*/
		case 4: //spitter "spitter_killed"
		{
			SurvivorBots_Human_Tactics.FindSpitterDeathPool(EntIndexToHScript(params["victim"]).GetOrigin());
			break;
		}
		//case 1: //Smoker
		//case 2: //Boomer 	"boomer_exploded"
		//case 3: //Hunter
		//case 5: //Jockey 	"jockey_killed"
		//case 6: //Charger "charger_killed"
		//case 7: //Witch 	"witch_killed"
		//case 8: //Tank 	"player_incapacitated", "tank_killed"
	}
}

::SurvivorBots_Human_Tactics.Events.OnGameEvent_round_start <- function (params)
{
	if (SurvivorBots_Human_Tactics.Initialized)
		EntFire("worldspawn", "RunScriptFile", "weapon_boot", 0.2);
}