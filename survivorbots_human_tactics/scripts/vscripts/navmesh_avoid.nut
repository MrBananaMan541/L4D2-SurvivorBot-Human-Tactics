//Taken from Left4Bots2, to help with the bot's pathfinding
// 'bot' will try to dodge the 'spit'
::SurvivorBots_Human_Tactics.TryDodgeSpit <- function (bot, spit = null) // TODO: Improve (maybe just move to the position of a teammate who is not in spit radius)
{
	local dodge_spit_radius = 150;
	local p2 = bot.GetOrigin();
	local p1 = p2;
	if (spit)
		p1 = spit.GetOrigin();

	local i = 0;
	while ((p1 - p2).Length() <= dodge_spit_radius && ++i <= 6)
	{
		printl(bot.GetPlayerName() + ".TryGetPathableLocationWithin - i = " + i);
		p2 = bot.TryGetPathableLocationWithin(dodge_spit_radius + 150);
	}

	if (i > 0 && i <= 6)
		SurvivorBots_Human_Tactics.BotHighPriorityMove(bot, p2);
}

//Taken from Left4Bots2, to help with the bot's pathfinding
// Creates a script_nav_blocker on the landed spitter's spit and parents it to the spit's entity so it's automatically removed once the spit is gone
// Must set params["spit_ent"] as the spit's entity
::SurvivorBots_Human_Tactics.SpitterSpitBlockNav <- function (params)
{
	local spit = params["spit_ent"];
	if (!spit || !spit.IsValid())
		return;

	local kvs = { classname = "script_nav_blocker", origin = spit.GetOrigin(),
		extent = Vector(150, 150, 150), teamToBlock = "2", affectsFlow = "0" };
	local ent = g_ModeScript.CreateSingleSimpleEntityFromTable(kvs);
	ent.ValidateScriptScope();
	printl("Created script_nav_blocker (spit): " + ent.GetName());

	DoEntFire("!self", "SetParent", "!activator", 0, spit, ent); // I parent the nav blocker to the spit entity so it is automatically killed when the spit is gone
	DoEntFire("!self", "BlockNav", "", 0, null, ent);
}

//Taken from Left4Bots2, to help with the bot's pathfinding
// Handles the dodging of the spitter's acid dropped upon spitter's death
::SurvivorBots_Human_Tactics.FindSpitterDeathPool <- function (spitterpos)
{
	local spit = null;

	for (local ent; ent = Entities.FindByClassnameWithin(ent, "insect_swarm", spitterpos, 300); )
	{
		//lxc compare pos to find the dead spitter's acid
		if ((ent.GetOrigin() - spitterpos).Length2D() == 0)
		{
			spit = ent;
			break;
		}
	}

	if (!spit)
		return;

	printl("Find Spitter Death Pool - acid pool: " + spit);


	foreach(survivorBot in SurvivorBots_Human_Tactics.Bots)
	{
        // if (survivorBot.GetHealthBuffer() / 3 <= ::SurvivorBots_Human_Tactics.AvoidNavMeshWeight)
        //     CommandABot({ bot = survivorBot, cmd = DirectorScript.BOT_CMD_MOVE, pos = ::SurvivorBots_Human_Tactics.Player.GetOrigin()});
        //     continue;

		if (survivorBot.IsValid() && !SurvivorBots_Human_Tactics.SurvivorCantMove(survivorBot, survivorBot.GetScriptScope().Waiting))
			SurvivorBots_Human_Tactics.TryDodgeSpit(survivorBot, spit);
	}

	Left4Timers.AddTimer(null, 3.8, ::SurvivorBots_Human_Tactics.SpitterSpitBlockNav.bindenv(::SurvivorBots_Human_Tactics), { spit_ent = spit });
}