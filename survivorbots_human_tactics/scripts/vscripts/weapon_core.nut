
//
// RESEARCH V3
// Health + threat-aware weapon decision tree
// Military Sniper Rifle + Fire Axe
//
// Standalone L4D2 VScript
// No Left 4 Bots 2 required
//

::ResearchV3 <- {
    enabled = false,
    started = false,
    timer = null,

    lastChoice = {},
    equipped = {},

    lastRequestTime = {},
    switchCooldown = 3.0,

    healthThreshold = 60,
    maxMeleeBots = 2,
    meleeEnterRange = 90.0,
    meleeExitRange = 140.0,
    specialRange = 500.0,
    ammoReserveMax = 180
};


// ---------------------------------------
// 1. EQUIPMENT SETUP
// ---------------------------------------

::ResearchV3.SetupBot <- function(bot)
{
    local name = bot.GetPlayerName();

    // Configure each bot only once
    if (name in ResearchV3.equipped)
        return;

    local inv = {};
    GetInvTable(bot, inv);

    // Military Sniper Rifle
    if (!("slot0" in inv) ||
        inv["slot0"] == null ||
        inv["slot0"].GetClassname() != "weapon_sniper_military")
    {
        bot.GiveItem("sniper_military");
    }

    // Fire Axe
    inv = {};
    GetInvTable(bot, inv);

    if (!("slot1" in inv) ||
        inv["slot1"] == null ||
        inv["slot1"].GetClassname() != "weapon_melee")
    {
        bot.GiveItem("fireaxe");
    }

    // Verify actual equipment
    inv = {};
    GetInvTable(bot, inv);

    if (("slot0" in inv) && ("slot1" in inv) &&
        inv["slot0"] != null && inv["slot1"] != null &&
        inv["slot0"].GetClassname() == "weapon_sniper_military" &&
        inv["slot1"].GetClassname() == "weapon_melee")
    {
        ResearchV3.equipped[name] <- true;
        printl("[Research V3] Equipped " + name);
    }
};


// ---------------------------------------
// 2. AMMUNITION READING
// ---------------------------------------

::ResearchV3.GetAmmo <- function(bot, weapon)
{
    local result = {
        valid = false,
        clip = -1,
        reserve = -1,
        percent = -1.0,
        low = false
    };

    if (weapon == null)
        return result;

    try
    {
        local ammoType = NetProps.GetPropInt(
            weapon, "m_iPrimaryAmmoType"
        );

        if (ammoType < 0)
            return result;

        result.clip = NetProps.GetPropInt(
            weapon, "m_iClip1"
        );

        result.reserve = NetProps.GetPropIntArray(
            bot, "m_iAmmo", ammoType
        );

        local classname = weapon.GetClassname();
        local maxReserve = 0.0;

        if (classname == "weapon_sniper_military" ||
            classname == "weapon_sniper_awp" ||
            classname == "weapon_sniper_scout")
        {
            maxReserve = Convars.GetFloat("ammo_sniperrifle_max");
        }
        else if (classname == "weapon_smg" ||
                classname == "weapon_smg_silenced" ||
                classname == "weapon_smg_mp5")
        {
            maxReserve = Convars.GetFloat("ammo_smg_max");
        }

        // Calculate percentage only for recognized weapons
        if (maxReserve > 0)
        {
            result.percent =
                (result.reserve.tofloat() / maxReserve) * 100.0;

            result.low = (result.percent <= 20.0);
        }
        else
        {
            result.percent = -1.0; // Unknown
            result.low = false;
        }

        // A missing ammo maximum remains UNKNOWN rather than LOW.
        result.valid = true;
    }
    catch (e)
    {
        printl("[Research V3] Ammo read failed: " + e);
    }

    return result;
};


// ---------------------------------------
// 3. EMERGENCY / RESCUE CHECKS
// ---------------------------------------

::ResearchV3.IsControlled <- function(player)
{
    try
    {
        return player.IsDominatedBySpecialInfected();
    }
    catch (e)
    {
        return false;
    }
};


// Is this particular bot busy with an action
// that our weapon policy should not interrupt?

::ResearchV3.IsBusy <- function(bot)
{
    if (bot.IsIncapacitated() ||
        ResearchV3.IsControlled(bot))
        return true;

    try
    {
        // Reviving another survivor
        local target = NetProps.GetPropEntity(
            bot, "m_reviveTarget"
        );

        if (target != null)
            return true;

        // Healing or another timed use action
        local action = NetProps.GetPropInt(
            bot, "m_iCurrentUseAction"
        );

        if (action > 0)
            return true;
    }
    catch (e)
    {
        // Continue to the active-item check
    }

    local active = bot.GetActiveWeapon();

    if (active != null)
    {
        local item = active.GetClassname();

        if (item == "weapon_first_aid_kit" ||
            item == "weapon_pain_pills" ||
            item == "weapon_adrenaline" ||
            item == "weapon_defibrillator")
            return true;
    }

    return false;
};


// Check whether a teammate needs urgent help

::ResearchV3.TeamEmergency <- function(bot)
{
    local player = null;
    local downed = false;

    while ((player = Entities.FindByClassname(
        player, "player")) != null)
    {
        if (!player.IsSurvivor() ||
            player == bot ||
            player.IsDead())
            continue;

        // Higher priority: controlled by Special Infected
        if (ResearchV3.IsControlled(player))
            return "PINNED";

        if (player.IsIncapacitated())
            downed = true;
    }

    return downed ? "DOWNED" : "NONE";
};


// ---------------------------------------
// 4. ENEMY DETECTION
// ---------------------------------------

// Common infected

::ResearchV3.HasCommonNearby <- function(bot, radius)
{
    local enemy = Entities.FindByClassnameWithin(
        null,
        "infected",
        bot.GetOrigin(),
        radius
    );

    return enemy != null;
};


// Special Infected, including Tank
// Does not yet check line of sight

::ResearchV3.HasSpecialNearby <- function(bot)
{
    local enemy = null;

    while ((enemy = Entities.FindByClassnameWithin(
        enemy,
        "player",
        bot.GetOrigin(),
        ResearchV3.specialRange)) != null)
    {
        if (enemy.IsSurvivor() || enemy.IsDead())
            continue;

        local type = enemy.GetZombieType();

        // Smoker through Charger = 1 to 6
        // Tank = 8
        if ((type >= 1 && type <= 6) || type == 8)
            return true;
    }

    return false;
};


// ---------------------------------------
// 5. DECISION TREE
// ---------------------------------------

::ResearchV3.IsLowAmmo <- function(ammo)
{
    // Unknown ammunition readings should not
    // trigger the low-ammo policy.
    return ammo.valid &&
           ammo.percent >= 0.0 &&
           ammo.percent <= 20.0;
};


// Low ammo allows a somewhat wider melee
// opportunity, provided other conditions pass.

::ResearchV3.GetMeleeRadius <- function(lowAmmo, previous)
{
    if (lowAmmo)
    {
        return (previous == "MELEE") ? 75.0 : 60.0;
    }

    return (previous == "MELEE") ? 55.0 : 40.0;
};


// Returns distance to the nearest common infected,
// or a large number if this bot is not eligible for melee.

::ResearchV3.MeleeCandidateDistance <- function(bot)
{
    if (!bot.IsSurvivor() || !IsPlayerABot(bot) ||
        bot.IsDead() || bot.IsIncapacitated())
        return 999999.0;

    local hp = bot.GetHealth() + bot.GetHealthBuffer();

    if (hp < ResearchV3.healthThreshold)
        return 999999.0;

    if (ResearchV3.IsBusy(bot) ||
        ResearchV3.TeamEmergency(bot) != "NONE" ||
        ResearchV3.HasSpecialNearby(bot))
        return 999999.0;

    local inv = {};
    GetInvTable(bot, inv);

    if (!("slot0" in inv) || inv["slot0"] == null)
        return 999999.0;

    // An unarmed candidate must not take a team's melee slot.
    if (!("slot1" in inv) || inv["slot1"] == null ||
        inv["slot1"].GetClassname() != "weapon_melee")
        return 999999.0;

    local ammo = ResearchV3.GetAmmo(bot, inv["slot0"]);
    local lowAmmo = ResearchV3.IsLowAmmo(ammo);

    local name = bot.GetPlayerName();
    local previous = "";

    if (name in ResearchV3.lastChoice)
        previous = ResearchV3.lastChoice[name];

    local radius = ResearchV3.GetMeleeRadius(
        lowAmmo, previous
    );

    local origin = bot.GetOrigin();
    local nearest = 999999.0;
    local enemy = null;

    while ((enemy = Entities.FindByClassnameWithin(
        enemy, "infected", origin, radius)) != null)
    {
        local distance =
            (enemy.GetOrigin() - origin).Length();

        if (distance < nearest)
            nearest = distance;
    }

    return nearest;
}


// Only the two closest eligible bots receive
// permission to prefer melee.

::ResearchV3.HasMeleeSlot <- function(bot)
{
    local myDistance =
        ResearchV3.MeleeCandidateDistance(bot);

    if (myDistance >= 999999.0)
        return false;

    local higherPriority = 0;
    local other = null;

    while ((other = Entities.FindByClassname(
        other, "player")) != null)
    {
        if (other == bot)
            continue;

        local otherDistance =
            ResearchV3.MeleeCandidateDistance(other);

        // Tie-breaker: player name, to keep the
        // selection deterministic.
        if (otherDistance < myDistance ||
            (otherDistance == myDistance &&
             other.GetPlayerName() < bot.GetPlayerName()))
        {
            higherPriority++;
        }
    }

    return higherPriority < ResearchV3.maxMeleeBots;
}


::ResearchV3.UpdateBot <- function(bot)
{
    local name = bot.GetPlayerName();

    local inv = {};
    GetInvTable(bot, inv);

    if (!("slot0" in inv) || !("slot1" in inv))
        return;

    local gun = inv["slot0"];
    local melee = inv["slot1"];

    if (gun == null || melee == null)
        return;

    local hp = bot.GetHealth() + bot.GetHealthBuffer();
    local ammo = ResearchV3.GetAmmo(bot, gun);

    local previous = "";

    if (name in ResearchV3.lastChoice)
        previous = ResearchV3.lastChoice[name];

    local choice = "GUN";
    local reason = "Default ranged preference";

    // PRIORITY 1: Protect ongoing bot actions
    if (ResearchV3.IsBusy(bot))
    {
        choice = "DEFER";
        reason = "Bot busy with urgent action";
    }
    else
    {
        local emergency = ResearchV3.TeamEmergency(bot);

        if (emergency == "DOWNED")
        {
            // Let vanilla AI handle the rescue
            choice = "DEFER";
            reason = "Teammate incapacitated";
        }
        else if (emergency == "PINNED")
        {
            choice = "GUN";
            reason = "Teammate controlled";
        }
        else if (ResearchV3.HasSpecialNearby(bot))
        {
            // PRIORITY 2: Special Infected
            choice = "GUN";
            reason = "Special Infected nearby";
        }
        else
        {
            // PRIORITY 3: Health + proximity

            local lowAmmo = ResearchV3.IsLowAmmo(ammo);

            local radius = ResearchV3.GetMeleeRadius(
                lowAmmo, previous
            );

            local nearby =
                ResearchV3.HasCommonNearby(bot, radius);

            if (hp >= ResearchV3.healthThreshold && nearby)
            {
                choice = "MELEE";

                if (lowAmmo)
                    reason = "Conserving ammo against common infected";
                else
                    reason = "Common infected at immediate melee range";
            }
            else if (hp < ResearchV3.healthThreshold)
            {
                choice = "GUN";
                reason = "Low health";
            }
            else
            {
                choice = "GUN";
                reason = "Default ranged preference";
            }
        }
    }

    // TEAM COORDINATION:
    // Restrict melee to the two closest eligible bots.

    if (choice == "MELEE" &&
        !ResearchV3.HasMeleeSlot(bot))
    {
        choice = "GUN";
        reason = "Ranged support: team melee limit";
    }

    // EMERGENCY AMMUNITION FALLBACK
    // Only apply when not performing an urgent action.

    if (choice != "DEFER" &&
        ammo.valid &&
        ammo.clip <= 0 &&
        ammo.reserve <= 0)
    {
        choice = "MELEE";
        reason = "Primary completely out of ammunition";
    }

    // Record decision changes
    if (choice != previous)
    {
        ResearchV3.lastChoice[name] <- choice;

        printl("[Research V3] " + name
            + " | Decision: " + choice
            + " | Reason: " + reason);
    }

    // Emergency: do not interfere with vanilla AI
    if (choice == "DEFER")
        return;

    // Identify the desired weapon
    local desired = (choice == "MELEE")
        ? "weapon_melee"
        : gun.GetClassname();

    // Check the actual weapon
    local active = bot.GetActiveWeapon();
    local activeName = active
        ? active.GetClassname()
        : "none";

    // Correct weapon already equipped
    if (activeName == desired)
        return;

    // Check cooldown
    local now = Time();
    local last = -999.0;

    if (name in ResearchV3.lastRequestTime)
        last = ResearchV3.lastRequestTime[name];

    if (now - last < ResearchV3.switchCooldown)
        return;

    // Request weapon switch
    local result = bot.SwitchToItem(desired);

    ResearchV3.lastRequestTime[name] <- now;

    printl("[Research V3] " + name
        + " | Wanted: " + desired
        + " | Before: " + activeName
        + " | Switch accepted: " + result);
};


// ---------------------------------------
// 6. DEBUGGING
// ---------------------------------------

::ResearchV3.Dump <- function()
{
    local bot = null;

    while ((bot = Entities.FindByClassname(
        bot, "player")) != null)
    {
        if (!bot.IsSurvivor() || !IsPlayerABot(bot))
            continue;

        local inv = {};
        GetInvTable(bot, inv);

        if (!("slot0" in inv) || inv["slot0"] == null)
        {
            printl("[Research V3] " +
                bot.GetPlayerName() + " has no primary");
            continue;
        }

        local ammo = ResearchV3.GetAmmo(
            bot, inv["slot0"]
        );

        local active = bot.GetActiveWeapon();
        local name = bot.GetPlayerName();

        local remembered = "NONE";

        if (name in ResearchV3.lastChoice)
            remembered = ResearchV3.lastChoice[name];

        printl("[Research V3 Debug] " + name
            + " | Decision: " + remembered
            + " | Actual: " +
            (active ? active.GetClassname() : "none"));

        printl("[Research V3] " + bot.GetPlayerName() +
            " | HP: " +
            (bot.GetHealth() + bot.GetHealthBuffer()) +
            " | Active: " +
            (active ? active.GetClassname() : "none") +
            " | Clip: " + ammo.clip +
            " | Reserve: " + ammo.reserve +
            " | Reserve %: " + ammo.percent +
            " | Low ammo: " + ammo.low +
            " | Team: " + ResearchV3.TeamEmergency(bot) +
            " | Busy: " + ResearchV3.IsBusy(bot) +
            " | Special: " + ResearchV3.HasSpecialNearby(bot));
    }
};


// Test functionality
// Set up ammo amount to check the ammunition decision making

::ResearchV3.SetTestReserve <- function(amount)
{
    local bot = null;

    while ((bot = Entities.FindByClassname(
        bot, "player")) != null)
    {
        if (!bot.IsSurvivor() ||
            !IsPlayerABot(bot) ||
            bot.IsDead())
            continue;

        local inv = {};
        GetInvTable(bot, inv);

        if (!("slot0" in inv) || inv["slot0"] == null)
            continue;

        local gun = inv["slot0"];

        local ammoType = NetProps.GetPropInt(
            gun, "m_iPrimaryAmmoType"
        );

        if (ammoType < 0)
            continue;

        NetProps.SetPropIntArray(
            bot, "m_iAmmo", amount, ammoType
        );

        printl("[Research Test] " +
            bot.GetPlayerName() +
            " reserve set to " + amount);
    }
};


::ResearchV3.SetTestAmmo <- function(clip, reserve)
{
    local bot = null;

    while ((bot = Entities.FindByClassname(
        bot, "player")) != null)
    {
        if (!bot.IsSurvivor() ||
            !IsPlayerABot(bot) ||
            bot.IsDead())
            continue;

        local inv = {};
        GetInvTable(bot, inv);

        if (!("slot0" in inv) || inv["slot0"] == null)
            continue;

        local gun = inv["slot0"];

        try
        {
            local ammoType = NetProps.GetPropInt(
                gun, "m_iPrimaryAmmoType"
            );

            if (ammoType < 0)
                continue;

            NetProps.SetPropInt(
                gun, "m_iClip1", clip
            );

            NetProps.SetPropIntArray(
                bot, "m_iAmmo", reserve, ammoType
            );

            printl("[Research Test] " +
                bot.GetPlayerName() +
                " | Clip: " + clip +
                " | Reserve: " + reserve);
        }
        catch (e)
        {
            printl("[Research Test] Failed: " + e);
        }
    }
};


// ---------------------------------------
// 7. UPDATE LOOP AND CONTROLS
// ---------------------------------------

::ResearchV3.Tick <- function()
{
    local bot = null;

    while ((bot = Entities.FindByClassname(
        bot, "player")) != null)
    {
        if (!bot.IsSurvivor() ||
            !IsPlayerABot(bot) ||
            bot.IsDead())
            continue;

        // Same equipment in both test conditions
        ResearchV3.SetupBot(bot);

        // Only experimental condition runs tree
        if (ResearchV3.enabled &&
            !bot.IsIncapacitated())
            ResearchV3.UpdateBot(bot);
    }
};


::ResearchV3.Start <- function(enableTree = true)
{
    ResearchV3.enabled = enableTree;

    if (ResearchV3.started)
        return;

    // Attempt to permit bot melee usage
    try
    {
        Convars.SetValue(
            "sb_max_team_melee_weapons", 4
        );
    }
    catch (e)
    {
        printl("[Research V3] Set ConVar failed: " + e);
    }

    // Verify this server accepted the melee permission setting.
    try
    {
        printl("[Research V3] sb_max_team_melee_weapons = " +
            Convars.GetFloat("sb_max_team_melee_weapons"));
    }
    catch (e)
    {
        printl("[Research V3] Could not read melee ConVar: " + e);
    }

    local timer = SpawnEntityFromTable(
        "info_target",
        { targetname = "research_v3_timer" }
    );

    if (timer == null)
    {
        printl("[Research V3] Timer creation failed");
        return;
    }

    timer.ValidateScriptScope();

    timer.GetScriptScope().ResearchThink <- function()
    {
        ResearchV3.Tick();
        return 0.5;
    };

    ResearchV3.timer = timer;
    ResearchV3.started = true;

    AddThinkToEnt(timer, "ResearchThink");

    printl("[Research V3] Started. Tree enabled: " +
        ResearchV3.enabled);
};


::ResearchV3.SetMode <- function(enableTree)
{
    ResearchV3.enabled = enableTree;
    ResearchV3.lastChoice = {};

    printl("[Research V3] Tree enabled: " +
        ResearchV3.enabled);
};


::ResearchV3.Stop <- function()
{
    if (ResearchV3.timer != null)
        AddThinkToEnt(ResearchV3.timer, null);

    ResearchV3.started = false;
    ResearchV3.timer = null;

    printl("[Research V3] Stopped");
};

printl("[Research V3] Script definitions loaded");
