# L4D2-SurvivorBot-Human-Tactics
An attempt to fix L4D2's bots pathfinding and make them act more realistically/humanly (started as a class final project)

## What does this addon do?
This addon adds onto the base game and doesn't change any of its original files, so the main folder (survivorbots_human_tactics) can simply be dropped into the game and simply just start working.
- *By default this addon is automatically ran and loaded in at the start of the level. It can also be manually activated if you don't want it to turn on immediately, or if you want to see the differences between this addon and the base game*
- *Manual activation ensures new added game events in the addon are not set up and that other important functions are also not set up (besides a simple game event that outputs any survivor bot's health into the console when leaving the safe room*
- *If you wish to manually activate it via the console, then go into survivorbots_human_tactics_settings.nut and change ShouldAutoLoad to false. Then when in a map, enable cheats and input **script_execute initialize_addon.nut** in the console*
```nut
::SurvivorBots_Human_Tactics.Settings <-
{
	//Should this addon automatically load in? (if not then it will only be activated by a console command)
	ShouldAutoLoad = true //change this to false to manually activated this addon
}
```
- *There is no difference in the addon when activating it automatically or manually, the choice is there only if you want to delay the addon from being applied*

This addon helps bots handle certain damaging ares of the navmesh, and prioritize primary vs secondary weapon equipping during a mission.
- If there is a spitter who spit at the survivors, or the spitter died, those game events will create a nav_blocked entity around the spit on the ground that only affects survivors (that also disappears when the spit disappears). So any bots will not be able to pathfind through that specific section of the navmesh (and will wait for it to disappear if there is no other pathway towards the player
  - If the survivor bots are standing in the spit when the associated game events fire, they will attempt to find the closest safe spot outside of the radius of the spit and go there
  - Then if the survivor bots are damaged, they check to see if the damage is coming from the nav mesh they are currently on/closest to (checking IsDamaging() ) and if the damage is from a fire (weapon == "inferno"). If so, the bots will attempt to find the closest safe spot outside of the radius of the fire and go there
- Then a simple decision checks the stats of each survivor bot and determines whether they should use their primary firearm, or if they should use a secondary weapon
  - If there is an urgent action or a teammate has an emergency (reviving/healing/teammate down), then the survivor bots will default to their vanilla behaviors until the situation is handled. If this is false, then continue downwards
  - If there are special infected nearby or a teammate is pinned, the survivor bot will equip their primary. If this is false, then continue downwards
  - If the bot has less than 60 health, then they will equip their primary. If this is false, then continue downwards
  - If there are common infected within melee range, then the survivor bot will equip their secondary melee weapon. If this is false, then the bot will equip their primary

## Required Addons
- [Left 4 Lib (Github)](https://github.com/smilz0/Left4Lib)/[Left 4 Lib (Steam Workshop)](https://steamcommunity.com/workshop/filedetails/?id=2634208272) (better to use the steam workshop version though)

***The above addon is required for certain functions in this addon to work, it is easier to find it in the steam worhop and subscribe to it***

## Important Sources
Sources of information that were vital in developing this addon:
- [Left 4 Bots 2](https://github.com/smilz0/Left4Bots): improves and gives more functions to vanilla AI, gave file structure and example functions
- [Left 4 Lib](https://github.com/smilz0/Left4Lib): Provides utility functions
- [Left 4 Dead 2 Modding Wiki](https://developer.valvesoftware.com/wiki/Left_4_Dead_2/Docs): Main modding documentation page
- [Left 4 Dead 2 Vscript](https://github.com/keyCat/left4dead2-vscripts): Unpacked base game files into readable codes 
- [Left 4 Dead 2 Script Functions](https://developer.valvesoftware.com/wiki/Left_4_Dead_2/Scripting/Script_Functions): Lists available base game functions to call
- [Left 4 Dead 2 Game Events](https://developer.valvesoftware.com/wiki/Left_4_Dead_2/Scripting/Game_Events): Lists available game events to utilize and add onto
- [Squirrel Language Documentation](http://squirrel-lang.org/squirreldoc/reference/index.html): Basics of Squirrel, which Left 4 Dead 2 uses
- [VPKEdit](https://vpkedit.com/): Extract Source Engine files, i.e. weapon details and stats
- [L4D2 Survivor Bot AI Improver](https://github.com/Emana202/L4D2-Survivor-Bot-AI-Improver): SourceMod mod on bot AI, added major functionalities. Used as inspiration and learning example
