//--------------------------------------------------------------------------------------------------
//     GitHub:		https://github.com/MrBananaMan541/L4D2-SurvivorBot-Human-Tactics
//     Workshop:
//--------------------------------------------------------------------------------------------------

Msg("Including survivorbots_human_tactics...\n");

//Taken from Left4Bots2 - TODO: revert everything so that only Left4Bots2 is required, and we're not just taking things from it
if (!IncludeScript("left4lib_users"))
	error("[L4B][ERROR] Failed to include 'left4lib_users', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_timers"))
	error("[L4B][ERROR] Failed to include 'left4lib_timers', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_timers2"))
	error("[L4B][ERROR] Failed to include 'left4lib_timers2', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_concepts"))
	error("[L4B][ERROR] Failed to include 'left4lib_concepts', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_simplehud"))
	error("[L4F][ERROR] Failed to include 'left4lib_simplehud', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_logger"))
	error("[L4F][ERROR] Failed to include 'left4lib_logger', please make sure the 'Left 4 Lib' addon is installed and enabled!\n");
if (!IncludeScript("left4lib_utils"))
	error("[L4F][ERROR] Failed to include 'left4lib_utils', please make sure the 'Left 4 Lib' addon is installed and enabled!");


::SurvivorBots_Human_Tactics <-
{
	Initialized = false
	Logger = Left4Logger("L4B")
	SurvivorsBeenInitialized = false
	Events = {}
	Survivors = []
	Player = {}
	Bots = []
	AvoidNavMeshWeight = 20
}

IncludeScript("survivorbots_human_tactics_settings");

::SurvivorBots_Human_Tactics.Initialize <- function (shouldLoad)
{
	if (Initialized)
	{
		Logger.Debug("SurvivorBots_Human_Tactics already initialized");
		return;
	}

	printl("[DEBUG] Initializing SurvivorBots_Human_Tactics");

	if (shouldLoad)
	{
		__CollectEventCallbacks(::SurvivorBots_Human_Tactics.Events, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);

		//Load in the decision tree/mapspawn_addon.nut
		EntFire("worldspawn", "RunScriptFile", "weapon_boot", 0.2);
	}

	Initialized = true;
}

::SurvivorBots_Human_Tactics.InitializeSurvivors <- function()
{
	if (SurvivorsBeenInitialized)
	{
		return;
	}

	local survivor = null;

	while ((survivor = Entities.FindByClassname(survivor, "player")) != null)
	{
		//We only want survivors
        if (!survivor.IsSurvivor() || survivor.IsDead() || survivor.IsIncapacitated())
            continue;

		//Add the new survivor to the survivor table
		Survivors.append(survivor);
		printl("[DEBUG] " + survivor.GetPlayerName() + " has been added to survivors array");

		if (!IsPlayerABot(survivor))
			Player = survivor;
			continue;

		printl("[DEBUG] " + survivor.GetPlayerName() + " has been added to bots array");
		Bots.append(survivor.GetPlayerName());
	}

	Logger.Debug("[DEBUG] Survivors array initialized");
	SurvivorsBeenInitialized = true;
}

// Is bot an AI handled survivor bot? (basically is bot in Bots?)
::SurvivorBots_Human_Tactics.IsHandledBot <- function (bot)
{
	// printl("[DEBUG] " + bot.GetPlayerName() + " is valid: " + bot.IsValid());
	// printl("[DEBUG] " + bot.GetPlayerName() + "'s id is in Bots array: " + IsPlayerABot(bot));
	return bot && bot.IsValid() && IsPlayerABot(bot);
}

::SurvivorBots_Human_Tactics.BotHighPriorityMove <- function (bot, destPos)
{
	if (!destPos || !IsHandledBot(bot))
	{
		Logger.Error("[AI]Can't execute High Priority MOVE; invalid bot/destination (bot: " + bot.GetPlayerName() + " - destPos: " + destPos + ")");
		return false;
	}

	// local scope = bot.GetScriptScope();

	if (SurvivorCantMove(bot))
	{
		Logger.Debug("[AI]" + bot.GetPlayerName() + " can't execute High Priority MOVE now; bot can't move");
		return false;
	}

	// scope.MoveType = AI_MOVE_TYPE.HighPriority;
	// scope.MoveTime = Time();
	// scope.MoveTimeout = 5.0;
	// scope.BotMoveTo(destPos, true);

	Left4Utils.BotCmdMove(bot, destPos);

	Logger.Debug("[AI]" + bot.GetPlayerName() + " - High Priority MOVE -> " + destPos);

	return true;
}

// Is the given survivor actually immobilized and cannot do anything?
::SurvivorBots_Human_Tactics.SurvivorCantMove <- function (survivor, waiting = false) // 'wait' order sets movetype to 0, which makes IsImmobilized() return true and we don't want to return true for that
{
	// IsHangingFromLedge = hanging from ledge
	// IsIncapacitated = down or hanging from ledge
	// IsDominatedBySpecialInfected = dominated by special infected
	// IsStaggering = staggering
	// IsGettingUp = ?
	// IsDying = dying
	// IsImmobilized = down, hanging from ledge, dominated by special (except jockey), dying, healing, being healed, reviving, being revived, punched by tank

	return ((!waiting && survivor.IsImmobilized()) || survivor.IsDominatedBySpecialInfected() || survivor.IsStaggering());
}

if (!IncludeScript("navmesh_avoid"))
	error("[NAVMESH_AVOID][ERROR] Failed to include 'navmesh_avoid', please make sure 'navmesh_avoid.nut' is included in this addon");
else
{
	printl("[NAVMESH_AVOID] 'navmesh_avoid' successfully included");
}

IncludeScript("survivorbots_human_tactics_events");

{
	if (::SurvivorBots_Human_Tactics.Settings.ShouldAutoLoad)
	{
		printl("Auto loading the main script...");
		::SurvivorBots_Human_Tactics.Initialize(::SurvivorBots_Human_Tactics.Settings.ShouldAutoLoad);
	}
	else
	{
		printl("Loading in always printing out player healths...");
		__CollectEventCallbacks(::SurvivorBots_Human_Tactics.Events, "AlwaysOnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);
	}
}
