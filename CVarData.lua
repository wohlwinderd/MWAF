-- MWAF: CVarData.lua
-- The built-in CVar catalog, grouped by category tab.
--
-- Fields per entry:
--   name   CVar name (CVars are case-insensitive in the client)
--   label  text shown in the window
--   kind   "bool" (checkbox), "range" (slider + number box), "choice" (dropdown), "text"
--   min/max/step  slider range (kind "range"); the number box accepts any value
--   options  { {value, label}, ... } (kind "choice")
--   (fallback defaults live in Defaults.lua; GetCVarDefault is always tried first)
--   reload "restart" when a change may only show after a game restart (marked on the row)
--   v      verification: "ui"   = referenced by the WoW: Forever client UI code
--                                 (build 1.60.1.70862, files that load for Forever)
--                        "web"  = only community guides for Forever / modern client
--                        false  = unverified guess for this client
--   src    short note on where the name, range or default came from
--   tip    extra tooltip text
-- Missing CVars are detected at runtime and greyed out, so unverified entries are safe.
local _, ns = ...

local UI_CTRL = "UI: SettingsDefinitions_Frame/Controls.lua"
local UI_CAM = "UI: SettingsDefinitions_Frame/Camelot/ControlsOverrides.lua (Forever-only file)"
local UI_GFX = "UI: SettingsDefinitions_Shared/Graphics.lua"
local UI_GFXQ = "UI: Settings_Shared/Mainline/GraphicsOverrides.lua"
local UI_NP = "UI: SettingsDefinitions_Frame/Nameplates.lua"
local UI_AUD = "UI: SettingsDefinitions_Shared/Audio.lua"
local UI_IF = "UI: SettingsDefinitions_Frame/Interface.lua"
local UI_CMB = "UI: SettingsDefinitions_Frame/Combat.lua"
local RAXXIETY_LINES = "Raxxiety's /console lines"

local function quality(name, label, min, max, src)
	return { name = name, label = label, kind = "range", min = min, max = max, step = 1, v = "ui",
		src = src or UI_GFXQ, tip = "Range is the retail range; the Graphics menu may use fewer steps." }
end

ns.Categories = {
	{
		key = "camera", title = "Camera",
		{ name = "cameraDistanceMaxZoomFactor", label = "Max camera distance", kind = "range", min = 1.0, max = 4.0, step = 0.1, v = "ui", src = UI_CAM .. "; menu slider is 1.0-2.0. Guides: 2.6 documented, 3.34 and 4.0 reported. " .. RAXXIETY_LINES .. " use 4.0",
			tip = "The client may clamp values above 2.6 (about 39 yards). Check with /dump GetCVar(\"cameraDistanceMaxZoomFactor\") and by zooming out." },
		{ name = "cameraYawMoveSpeed", label = "Mouse look speed (yaw)", kind = "range", min = 90, max = 270, step = 10, v = "ui", src = UI_CTRL },
		{ name = "cameraPitchMoveSpeed", label = "Mouse look speed (pitch)", kind = "range", min = 45, max = 135, step = 5, v = "ui", src = UI_CTRL,
			tip = "The Blizzard menu sets this to half the yaw speed." },
		{ name = "cameraYawSmoothSpeed", label = "Auto-follow speed", kind = "range", min = 90, max = 270, step = 10, v = "ui", src = UI_CTRL },
		{ name = "cameraSmoothStyle", label = "Camera following style", kind = "choice", v = "ui", src = UI_CTRL,
			options = { { "0", "Never adjust" }, { "1", "Smart (only when moving)" }, { "4", "Smarter" }, { "2", "Always" } } },
		{ name = "cameraWaterCollision", label = "Camera water collision", kind = "bool", v = "ui", src = UI_CTRL },
		{ name = "cameraTerrainTilt", label = "Follow terrain", kind = "bool", v = "ui", src = UI_CAM },
		{ name = "cameraBobbing", label = "Head bob", kind = "bool", v = "ui", src = UI_CAM },
		{ name = "cameraPivot", label = "Smart pivot", kind = "bool", v = "ui", src = UI_CAM },
		{ name = "CameraReduceUnexpectedMovement", label = "Reduce unexpected camera movement", kind = "bool", v = "ui", src = "UI: SettingsDefinitions_Frame/Accessibility.lua" },
		{ name = "CameraKeepCharacterCentered", label = "Keep character centered", kind = "bool", v = "ui", src = "UI: SettingsDefinitions_Frame/Accessibility.lua" },
		{ name = "cameraFov", label = "Field of view", kind = "range", min = 50, max = 90, step = 5, v = "ui", src = UI_GFX,
			tip = "The client may reject values outside its own FOV limits." },
		{ name = "cameraZoomSpeed", label = "Zoom speed", kind = "range", min = 1, max = 50, step = 1, v = "ui", src = "UI: Blizzard_GamepadTargeting (reads it); range is a guess" },
	},
	{
		key = "graphics", title = "Graphics",
		quality("graphicsQuality", "Overall quality preset", 1, 10),
		quality("graphicsViewDistance", "View distance", 1, 10),
		quality("graphicsEnvironmentDetail", "Environment detail", 1, 10),
		quality("graphicsGroundClutter", "Ground clutter", 1, 10),
		quality("graphicsShadowQuality", "Shadow quality", 0, 5),
		quality("graphicsLiquidDetail", "Liquid detail", 0, 3),
		quality("graphicsParticleDensity", "Particle density", 0, 5),
		quality("graphicsSSAO", "SSAO", 0, 4),
		quality("graphicsDepthEffects", "Depth effects", 0, 3),
		quality("graphicsComputeEffects", "Compute effects", 0, 4),
		quality("graphicsOutlineMode", "Outline mode", 0, 2),
		quality("graphicsTextureResolution", "Texture resolution", 0, 2),
		quality("graphicsSpellDensity", "Spell density", 0, 5),
		quality("graphicsProjectedTextures", "Projected textures", 0, 1),
		{ name = "groundEffectDensity", label = "Grass density", kind = "range", min = 16, max = 256, step = 8, v = false, src = RAXXIETY_LINES .. " (uses 256); default 16 seen in game via GetCVarDefault; not in client UI code" },
		{ name = "groundEffectDist", label = "Grass draw distance", kind = "range", min = 50, max = 600, step = 10, v = false, src = RAXXIETY_LINES .. " (uses 500); engine default 70; guides say 600 is the supported limit" },
		{ name = "groundEffectFade", label = "Grass fade distance", kind = "range", min = 0, max = 600, step = 10, v = false, src = RAXXIETY_LINES .. " (uses 370); default 70 seen in game via GetCVarDefault" },
		{ name = "lodObjectCullSize", label = "LOD object cull size", kind = "range", min = 0, max = 40, step = 1,
			v = false, src = RAXXIETY_LINES .. " (uses 8); retail CVar, not in client UI code",
			tip = "Lower values keep small objects visible further away." },
		{ name = "terrainLodDist", label = "Terrain LOD distance", kind = "range", min = 100, max = 1500, step = 50,
			v = false, src = RAXXIETY_LINES .. " (uses 1000); retail CVar, not in client UI code" },
		{ name = "reflectionMode", label = "Water reflection mode", kind = "choice", v = false, src = RAXXIETY_LINES .. " (uses 3); retail CVar, not in client UI code",
			options = { { "0", "0 - Off / terrain only" }, { "1", "1" }, { "2", "2" }, { "3", "3 - Full" } } },
		{ name = "weatherDensity", label = "Weather density", kind = "choice", v = "web", src = RAXXIETY_LINES .. " (uses 3); vgtimes Forever guide (default 2); not in client UI code",
			options = { { "0", "0 - Off" }, { "1", "1 - Low" }, { "2", "2 - Medium" }, { "3", "3 - High" } } },
		{ name = "ResampleAlwaysSharpen", label = "Always sharpen (even at 100% scale)", kind = "bool", v = "web",
			src = RAXXIETY_LINES .. "; vgtimes Forever guide (default 0); not in client UI code" },
		{ name = "ResampleSharpness", label = "Resample sharpness", kind = "range", min = 0, max = 2, step = 0.1, v = "ui", src = UI_GFX },
		{ name = "HDROutput", label = "HDR output", kind = "bool", reload = "restart", v = false, src = RAXXIETY_LINES .. "; modern-engine CVar, not in client UI code",
			tip = "Needs an HDR display and HDR enabled in the OS." },
		{ name = "HDRFactor", label = "HDR factor", kind = "range", min = 0.5, max = 4, step = 0.1, v = false, src = RAXXIETY_LINES .. " (uses 1); not in client UI code" },
		{ name = "textureFilteringMode", label = "Texture filtering (0-5)", kind = "range", min = 0, max = 5, step = 1, v = "ui", src = UI_GFX },
		{ name = "LowLatencyMode", label = "Low latency mode", kind = "range", min = 0, max = 3, step = 1, v = "ui", src = UI_GFX },
		{ name = "vsync", label = "Vertical sync", kind = "bool", v = "ui", src = UI_GFX },
		{ name = "maxFPS", label = "Max foreground FPS", kind = "range", min = 8, max = 300, step = 1, v = "ui", src = UI_GFX },
		{ name = "maxFPSBk", label = "Max background FPS", kind = "range", min = 8, max = 200, step = 1, v = "ui", src = UI_GFX },
		{ name = "Gamma", label = "Gamma", kind = "range", min = 0.3, max = 2.8, step = 0.1, v = "ui", src = UI_GFX },
		{ name = "Contrast", label = "Contrast", kind = "range", min = 0, max = 100, step = 1, v = "ui", src = UI_GFX },
		{ name = "Brightness", label = "Brightness", kind = "range", min = 0, max = 100, step = 1, v = "ui", src = UI_GFX },
	},
	{
		key = "nameplates", title = "Nameplates",
		{ name = "nameplateShowAll", label = "Always show nameplates", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowEnemies", label = "Show enemy nameplates", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowEnemyMinions", label = "Show enemy minions", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowFriendlyPlayers", label = "Show friendly players", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowFriendlyNpcs", label = "Show friendly NPCs", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowSelf", label = "Show personal resource display", kind = "bool", v = "ui", src = UI_CMB },
		{ name = "nameplateShowOffscreen", label = "Keep nameplates on screen", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowClassColor", label = "Class colors (enemy players)", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateShowFriendlyClassColor", label = "Class colors (friendly players)", kind = "bool", v = "ui", src = UI_NP },
		{ name = "nameplateStyle", label = "Nameplate style", kind = "choice", v = "ui", src = "UI: Camelot/NameplatesOverrides.lua + Enum.NamePlateStyle",
			options = { { "1", "Thin (default)" }, { "0", "Modern (large)" }, { "2", "Block" }, { "4", "Cast focus" } } },
		{ name = "nameplateSize", label = "Nameplate size", kind = "range", min = 1, max = 5, step = 1, v = "ui", src = UI_NP .. " (Enum.NamePlateSize Small=1 .. Huge=5)" },
		{ name = "nameplateAuraScale", label = "Nameplate aura scale", kind = "range", min = 0.5, max = 2, step = 0.1, v = "ui", src = UI_NP .. "; range is a guess" },
		{ name = "nameplateMaxDistance", label = "Nameplate max distance", kind = "range", min = 10, max = 60, step = 1, v = "web",
			src = "botwowforever.com guide (default reported 20, try 41); Forever's Nameplates menu has no distance option",
			tip = "Classic-style CVar; the client may ignore or clamp it." },
		{ name = "UnitNameOwn", label = "Show my name", kind = "bool", v = "ui", src = UI_NP },
		{ name = "UnitNameNPC", label = "Show NPC names", kind = "bool", v = "ui", src = UI_NP },
		{ name = "UnitNameFriendlyPlayerName", label = "Show friendly player names", kind = "bool", v = "ui", src = UI_NP },
		{ name = "UnitNameEnemyPlayerName", label = "Show enemy player names", kind = "bool", v = "ui", src = UI_NP },
	},
	{
		key = "sound", title = "Sound",
		{ name = "Sound_EnableAllSound", label = "Enable sound", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_MasterVolume", label = "Master volume", kind = "range", min = 0, max = 1, step = 0.05, v = "ui", src = UI_AUD },
		{ name = "Sound_SFXVolume", label = "Effects volume", kind = "range", min = 0, max = 1, step = 0.05, v = "ui", src = UI_AUD },
		{ name = "Sound_MusicVolume", label = "Music volume", kind = "range", min = 0, max = 1, step = 0.05, v = "ui", src = UI_AUD },
		{ name = "Sound_AmbienceVolume", label = "Ambience volume", kind = "range", min = 0, max = 1, step = 0.05, v = "ui", src = UI_AUD },
		{ name = "Sound_DialogVolume", label = "Dialog volume", kind = "range", min = 0, max = 1, step = 0.05, v = "ui", src = UI_AUD },
		{ name = "Sound_EnableSFX", label = "Sound effects", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableMusic", label = "Music", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableAmbience", label = "Ambient sounds", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableDialog", label = "Dialog", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableErrorSpeech", label = "Error speech", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableEmoteSounds", label = "Emote sounds", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnablePetSounds", label = "Pet sounds", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableSoundWhenGameIsInBG", label = "Sound in background", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_ZoneMusicNoDelay", label = "Loop zone music", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnableReverb", label = "Reverb", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_EnablePositionalLowPassFilter", label = "Distance filtering", kind = "bool", v = "ui", src = UI_AUD },
		{ name = "Sound_NumChannels", label = "Sound channels", kind = "choice", reload = "restart", v = "ui", src = UI_AUD,
			options = { { "24", "24 (low)" }, { "48", "48 (medium)" }, { "64", "64 (high)" }, { "128", "128" } } },
	},
	{
		key = "interface", title = "Interface",
		{ name = "autoLootDefault", label = "Auto loot", kind = "bool", v = "ui", src = UI_CTRL },
		{ name = "autoSelfCast", label = "Auto self cast", kind = "bool", v = "ui", src = UI_CMB },
		{ name = "autoClearAFK", label = "Auto clear AFK", kind = "bool", v = "ui", src = UI_CTRL },
		{ name = "interactOnLeftClick", label = "Interact on left click", kind = "bool", v = "ui", src = UI_CTRL },
		{ name = "lootUnderMouse", label = "Open loot window at mouse", kind = "bool", v = "ui", src = UI_CTRL },
		{ name = "softTargetInteract", label = "Soft target interact (0-3)", kind = "range", min = 0, max = 3, step = 1, v = "ui", src = UI_CTRL },
		{ name = "softTargetEnemy", label = "Soft target enemy (0-3)", kind = "range", min = 0, max = 3, step = 1, v = "ui", src = UI_CMB },
		{ name = "showTargetOfTarget", label = "Target of target", kind = "bool", v = "ui", src = UI_CMB },
		{ name = "statusTextDisplay", label = "Status text", kind = "choice", v = "ui", src = UI_IF,
			options = { { "NONE", "None" }, { "NUMERIC", "Numeric" }, { "PERCENT", "Percent" }, { "BOTH", "Both" } } },
		{ name = "chatBubbles", label = "Chat bubbles", kind = "bool", v = "ui", src = UI_IF },
		{ name = "chatBubblesParty", label = "Party chat bubbles", kind = "bool", v = "ui", src = UI_IF },
		{ name = "instantQuestText", label = "Instant quest text", kind = "bool", v = "ui", src = "UI: Camelot/InterfaceOverrides.lua (Forever-only file)" },
		{ name = "showLoadingScreenTips", label = "Loading screen tips", kind = "bool", v = "ui", src = "UI: Camelot/InterfaceOverrides.lua (Forever-only file)" },
		{ name = "displayFreeBagSlots", label = "Show free bag slots", kind = "bool", v = "ui", src = "UI: Camelot/InterfaceOverrides.lua (Forever-only file)" },
		{ name = "rotateMinimap", label = "Rotate minimap", kind = "bool", v = "ui", src = "UI: Blizzard_Minimap/Camelot/Minimap.lua" },
		{ name = "alwaysCompareItems", label = "Always compare items", kind = "bool", v = "ui", src = "UI: UIPanels_Game/Camelot" },
		{ name = "enableFloatingCombatText", label = "Floating combat text (self)", kind = "bool", v = "ui", src = "UI: Blizzard_CombatText" },
		{ name = "doNotFlashLowHealthWarning", label = "No low-health screen flash", kind = "bool", v = "ui", src = "UI: FrameXML/LowHealthFrame.lua" },
		{ name = "showTutorials", label = "Show tutorials", kind = "bool", v = "ui", src = "UI: NewPlayerExperience" },
		{ name = "SpellQueueWindow", label = "Spell queue window (ms)", kind = "range", min = 0, max = 400, step = 10, v = "web",
			src = "botwowforever.com (default 400); C_Spell.GetSpellQueueWindow exists in the client" },
		{ name = "scriptErrors", label = "Show Lua errors", kind = "bool", v = "web", src = "botwowforever.com guide; UI reads ShouldHideErrorFrame(\"scriptErrors\")" },
		{ name = "mouseSpeed", label = "Mouse sensitivity", kind = "range", min = 0.5, max = 1.5, step = 0.05, v = "ui", src = UI_CTRL },
	},
}

-- The built-in "Raxxiety" preset: his /console lines (Nov 17, 2026).
ns.BuiltinPresets = {
	Raxxiety = {
		{ "ResampleAlwaysSharpen", "1" },
		{ "groundEffectDensity", "256" },
		{ "groundEffectFade", "370" },
		{ "groundEffectDist", "500" },
		{ "cameraDistanceMaxZoomFactor", "4.0" },
		{ "HDROutput", "1" },
		{ "HDRFactor", "1" },
		{ "lodObjectCullSize", "8" },
		{ "terrainLodDist", "1000" },
		{ "reflectionMode", "3" },
		{ "weatherDensity", "3" },
	},
}

-- name (lowercase) -> entry, for quick lookup and case-insensitive matching.
ns.ByName = {}
for _, cat in ipairs(ns.Categories) do
	for _, e in ipairs(cat) do
		e.category = cat.key
		ns.ByName[e.name:lower()] = e
	end
end
