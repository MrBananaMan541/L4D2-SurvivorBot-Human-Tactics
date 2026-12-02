if (IncludeScript("survivorbots_human_tactics"))
	printl("[DEBUG] Main file loading...");

{
	::SurvivorBots_Human_Tactics.Settings.ShouldAutoLoad = true;
	::SurvivorBots_Human_Tactics.Initialize(::SurvivorBots_Human_Tactics.Settings.ShouldAutoLoad);
}
