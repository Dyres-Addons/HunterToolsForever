local _, HTF = ...

-- Hunter Tools Forever's settings page, under "Dyre's AddOns" (the Toolkit's
-- settings home). Having a page also puts it in the Toolkit's minimap menu.
-- Below it, a page for each of the other Dyre's AddOns' Hunter features shows
-- that AddOn's own rows (Dyre's Toolkit 2.17.0's settings sections, as Mage and
-- Warlock Tools Forever do), so a change here is the change there.

local TITLE = "Hunter Tools Forever"
local ENABLED, ONLY_HUNGRY, CONSERVE = "HTF_FEED_ENABLED", "HTF_FEED_ONLY_HUNGRY", "HTF_FEED_CONSERVE"
local UNAVAILABLE = "The settings page is unavailable on this client. Use /htf food for your pet's food."
local category

local function FeedOn()
    return HTF.db.feed.enabled
end

-- A checkbox for one flag of the feeding button.
local function Flag(variable, name, key, default, tooltip)
    local setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, name, default,
        function() return HTF.db.feed[key] end,
        function(value)
            HTF.db.feed[key] = value == true
            HTF.RefreshFeed()
        end)
    return Settings.CreateCheckbox(category, setting, tooltip)
end

-- "Rename my pet" on Forever, "Name my pet" on Classic Era, where a pet can be
-- renamed only once (Dyre, 2026-12-16). Greyed while there is no pet to rename.
local function AddRename(layout)
    if type(CreateSettingsButtonInitializer) ~= "function" then
        return
    end
    local forever = HTF.IsForever()
    local row = CreateSettingsButtonInitializer("Pet name", forever and "Rename my pet" or "Name my pet",
        HTF.AskPetName, forever and "Gives the pet you have out a new name, as often as you like."
            or "Gives the pet you have out a new name, which you can do only once for each pet.", true)
    row:AddModifyPredicate(HTF.CanRenamePet)
    if type(HTF.toolkit.GreyButtonLabel) == "function" then
        HTF.toolkit.GreyButtonLabel(row)
    end
    layout:AddInitializer(row)
end

-- One switch for each macro (Macros.lua).
local function AddMacros(layout)
    if not HTF.HasMacros() then
        return
    end
    if type(CreateSettingsListSectionHeaderInitializer) == "function" then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Macros"))
    end
    for _, macro in ipairs(HTF.MACROS) do
        local setting = Settings.RegisterProxySetting(category, "HTF_MACRO_" .. macro.key:upper(),
            Settings.VarType.Boolean, "\"" .. macro.name .. "\" macro", false,
            function() return HTF.db.macros[macro.key] end,
            function(value)
                HTF.db.macros[macro.key] = value == true
                HTF.ApplyMacros()
            end)
        Settings.CreateCheckbox(category, setting, macro.tooltip)
    end
end

-- Opens the list of messages for a Happy pet (Messages.lua); greyed unless
-- "Conserve food" can show one.
local function AddMessages(layout)
    if type(CreateSettingsButtonInitializer) ~= "function" then
        return
    end
    local row = CreateSettingsButtonInitializer("Happy pet messages", "Edit messages", HTF.EditMessages,
        "Choose what the feeding button says when it saves food because your pet is Happy.", true)
    row:AddModifyPredicate(function() return FeedOn() and HTF.db.feed.conserve end)
    if type(HTF.toolkit.WatchSettings) == "function" then
        HTF.toolkit.WatchSettings(row, {ENABLED, CONSERVE})
    end
    if type(HTF.toolkit.GreyButtonLabel) == "function" then
        HTF.toolkit.GreyButtonLabel(row)
    end
    layout:AddInitializer(row)
end

-- Greyed while the feeding button is off, also right after it is switched.
local function NeedsFeedButton(row)
    row:AddModifyPredicate(FeedOn)
    if type(HTF.toolkit.WatchSettings) == "function" then
        HTF.toolkit.WatchSettings(row, ENABLED)
    end
end

-- The game's own key binding row, on this page too, where players look first
-- (Dyre, 2026-12-16). Pinned source: Blizzard_Keybindings.lua, branches
-- forever and classic_era. No row while the client does not know the binding:
-- it reads a new Bindings.xml only when the game starts.
local function AddKeyBinding(layout)
    if type(C_KeyBindings) ~= "table" or type(C_KeyBindings.GetBindingIndex) ~= "function"
            or type(CreateKeybindingEntryInitializer) ~= "function" then
        return
    end
    local index = C_KeyBindings.GetBindingIndex(HTF.FEED_BINDING)
    if index then
        layout:AddInitializer(CreateKeybindingEntryInitializer(index, true))
    end
end

local DBR = {addon = "DyresBuffReminders", name = "Dyre's Buff Reminders"}
local DDT = {addon = "DyresDebuffTracker", name = "Dyre's Debuff Tracker"}
local DCT = {addon = "DyresCombatTools", name = "Dyre's Threat and Combat Tools"}

-- title: the page's name while the owner is missing. primer: what the player
-- gets by installing it (at most 400 characters, the Toolkit's limit).
local PAGES = {
    {title = "Reminders",
        {owner = DBR, key = "reminders", title = "Reminders",
            primer = "Dyre's Buff Reminders shows an icon when you have no aspect on or no pet out, and one "
                .. "click fixes it. Install Dyre's Buff Reminders from CurseForge."},
        -- Not with Dyre's Buff Reminders 1.22.1: its own row, above, is the same
        -- switch then, and its "petTaunt" section says so (one switch per page).
        {owner = DCT, key = "petTaunt", title = "Pet taunt warning", unless = DBR,
            primer = "Dyre's Threat and Combat Tools warns you when Growl is on autocast in a group you don't "
                .. "tank. Install Dyre's Threat and Combat Tools from CurseForge."}},
    {title = "Aspect bar",
        {owner = DBR, key = "aspectBar", title = "Aspect bar",
            primer = "Dyre's Buff Reminders adds a bar with a button for each aspect you know, so you can swap "
                .. "with one click. Install Dyre's Buff Reminders from CurseForge."}},
    {title = "Consumables",
        {owner = DBR, key = "consumables", title = "Consumables",
            primer = "Dyre's Buff Reminders counts your arrows or bullets and warns you when you run low. "
                .. "It also shows an icon when your weapon has no sharpening stone, weightstone, or oil, or when you "
                .. "have no food buff. Install Dyre's Buff Reminders from CurseForge."}},
    {title = "Low mana warning",
        {owner = DBR, key = "lowMana", title = "Low mana warning", onPage = true,
            primer = "Dyre's Buff Reminders warns you when your mana is low, so you can drink before the next "
                .. "fight. Install Dyre's Buff Reminders from CurseForge."}},
    {title = "Low health warning",
        {owner = DBR, key = "lowHealth", title = "Low health warning", onPage = true,
            primer = "Dyre's Buff Reminders warns you when your health is low, so you can heal up before the "
                .. "next fight. Install Dyre's Buff Reminders from CurseForge."}},
    {title = "Chimes",
        {owner = DBR, key = "chimes", title = "Chimes",
            primer = "Dyre's Buff Reminders plays a sound just before your important spells are ready again. "
                .. "Install Dyre's Buff Reminders from CurseForge."}},
    {title = "Procs",
        {owner = DBR, key = "procs", title = "Procs",
            primer = "Dyre's Buff Reminders draws arcs beside your character and plays a sound when Mongoose "
                .. "Bite or Counterattack is ready, or Quick Shots comes up. Install Dyre's Buff Reminders from "
                .. "CurseForge."}},
    {title = "DoT Tracker",
        {owner = DDT, key = "tracker", title = "DoT Tracker",
            primer = "Dyre's Debuff Tracker shows the time left on your Serpent Sting and Immolation Trap on "
                .. "every mob. Install Dyre's Debuff Tracker from CurseForge."}},
    {title = "DoTs", {owner = DDT, key = "dots", title = "DoTs"}},
    {title = "Crowd Control",
        {owner = DDT, key = "control", title = "Crowd Control",
            primer = "Dyre's Debuff Tracker shows the time left on your Scare Beast and Wyvern Sting, and can "
                .. "tell your group when you use your crowd control. Install Dyre's Debuff Tracker from CurseForge."}},
    {title = "Swing Timer",
        {owner = DCT, key = "swing", title = "Swing Timer",
            primer = "Dyre's Threat and Combat Tools shows a swing timer for your Auto Shot and melee, with a box "
                .. "that tells you if you are in range. Install Dyre's Threat and Combat Tools from CurseForge."}},
}

-- With sections version 3, each owner's top switch goes on our main page and
-- its other rows on their own page, greyed while that switch is off. A section
-- with onPage keeps its switch on its own page (Dyre, 2026-12-17: off by
-- default, and players would not look for the switch on the main page).
local function InParts()
    return (tonumber(HTF.toolkit.SETTINGS_SECTIONS_VERSION) or 0) >= 3
end

local function Registered(addon, key)
    if type(HTF.toolkit.SettingsSections) ~= "function" then
        return false
    end
    for _, registered in ipairs(HTF.toolkit.SettingsSections(addon)) do
        if registered == key then
            return true
        end
    end
    return false
end

local function AddSection(page, layout, section, part)
    local owner = section.owner
    if section.unless and Registered(section.unless.addon, section.key) then
        return
    end
    local link = {addon = owner.addon, name = section.title, button = "Open settings",
        tooltip = "Opens " .. owner.name .. "'s settings.",
        missing = "Install " .. owner.name .. " from CurseForge."}
    if type(HTF.toolkit.AddSettingsSection) == "function" then
        HTF.toolkit.AddSettingsSection(page, layout, {addon = owner.addon, key = section.key,
            host = "HunterToolsForever", link = link, primer = section.primer, part = part})
    elseif part ~= "master" and type(HTF.toolkit.AddSettingsLink) == "function" then
        HTF.toolkit.AddSettingsLink(page, layout, link)
    end
end

local function AddCompanions(layout)
    if type(Settings.RegisterVerticalLayoutSubcategory) ~= "function" then
        return
    end
    if InParts() then
        if type(CreateSettingsListSectionHeaderInitializer) == "function" then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("More for Hunters"))
        end
        for _, entry in ipairs(PAGES) do
            for _, section in ipairs(entry) do
                if not section.onPage then
                    AddSection(category, layout, section, "master")
                end
            end
        end
    end
    for _, entry in ipairs(PAGES) do
        -- The owner's own name for it, so every page calls it the same.
        local first = entry[1]
        local title = type(HTF.toolkit.SettingsSectionTitle) == "function"
            and HTF.toolkit.SettingsSectionTitle(first.owner.addon, first.key)
        local page, pageLayout = Settings.RegisterVerticalLayoutSubcategory(category, title or entry.title)
        for _, section in ipairs(entry) do
            AddSection(page, pageLayout, section, InParts() and not section.onPage and "rest" or nil)
        end
    end
end

-- At how much food the button's count turns red and pulses.
local function AddWarnAt()
    local range = HTF.WARN_AT
    local setting = Settings.RegisterProxySetting(category, "HTF_FEED_WARN_AT", Settings.VarType.Number,
        "Low pet food warning at", range.default, function() return HTF.db.feed.warnAt end,
        function(value)
            HTF.db.feed.warnAt = math.max(range.min, math.min(range.max, math.floor(value + 0.5)))
            HTF.RefreshFeed()
        end)
    local options = Settings.CreateSliderOptions(range.min, range.max, range.step)
    if type(MinimalSliderWithSteppersMixin) == "table" and type(options.SetLabelFormatter) == "function" then
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
    end
    local slider = Settings.CreateSlider(category, setting, options,
        "The feeding button glows red when you have this much food or less; 0 turns it off.")
    NeedsFeedButton(slider)
    if type(HTF.toolkit.AddDefaultTick) == "function" then
        HTF.toolkit.AddDefaultTick(slider, range)
    end
end

function HTF.InitializeOptions()
    local layout
    category, layout = HTF.toolkit.RegisterSettingsCategory(TITLE)
    if not category then
        return
    end
    Flag(ENABLED, "Feeding button", "enabled", true,
        "A button that shows how happy your pet is and feeds it with one click.")
    NeedsFeedButton(Flag(ONLY_HUNGRY, "Only show when hungry", "onlyHungry", false,
        "Hides the feeding button while your pet is Happy and you have enough food."))
    NeedsFeedButton(Flag(CONSERVE, "Conserve food", "conserve", false,
        "Stops the button and its key from overfeeding a pet that is already Happy, so you don't waste food."))
    AddWarnAt()
    AddMessages(layout)
    if PetFrameHappiness then
        NeedsFeedButton(Flag("HTF_FEED_HIDE_GAME_ICON", "Hide the game's happiness icon", "hideGameIcon", false,
            "Hides the face beside the pet frame, because the feeding button shows your pet's happiness too."))
    end
    AddKeyBinding(layout)
    if type(CreateSettingsButtonInitializer) == "function" then
        layout:AddInitializer(CreateSettingsButtonInitializer("Pet food", "Choose food", HTF.ToggleFoodList,
            "Shows the food in your bags that your pet eats, so you can feed it or mark it as pet food.", true))
    end
    HTF.toolkit.AddWidgetSettings(category, layout, HTF.feedWidget, {labels = {scale = "Feeding button size"},
        tooltips = {scale = "How big the feeding button is, in percent."}, modify = FeedOn, watch = ENABLED})
    HTF.toolkit.AddWidgetSettings(category, layout, HTF.messageWidget, {labels = {scale = "Feeding message size"},
        tooltips = {scale = "How big the message is that says why your pet was not fed, in percent."},
        modify = FeedOn, watch = ENABLED})
    AddRename(layout)
    AddMacros(layout)
    AddCompanions(layout)
end

-- Plain /htf, and the Toolkit's minimap menu. The Toolkit opens no page in combat.
function HTF.OpenSettings()
    if not HTF.toolkit then
        HTF.Report(HTF.TOOLKIT_MISSING)
    elseif not category then
        HTF.Report(UNAVAILABLE)
    else
        HTF.toolkit.OpenSettings(category)
    end
end
