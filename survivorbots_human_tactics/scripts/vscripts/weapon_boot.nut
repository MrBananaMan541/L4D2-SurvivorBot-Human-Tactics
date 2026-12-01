// Boot Script

// CONFIGURATION
// true  = Experimental decision tree
// false = Control (vanilla weapon selection)

local experimentMode = true;

// Load shared AI code
IncludeScript("team15_weapon_core", this);

// Start in selected mode
ResearchV3.Start(experimentMode);

printl("[Team 15] Weapon AI mode: " +
    (experimentMode ? "EXPERIMENT" : "CONTROL"));