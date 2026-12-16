local _, HTF = ...

-- Five opt-in Hunter macros, from Dyre's own (2026-12-16). Each has a switch,
-- off by default. Dyre's Toolkit writes them as this character's macros and
-- remembers which ones are ours: turning a switch off deletes only our macro.
-- The client's own spell names make them work in every language.

local CALL, REVIVE, MEND, MARK, DISENGAGE, FEED = 883, 982, 136, 1130, 781, 6991

-- In settings order. Each body is filled with its spells' names.
-- Pet Heal: Shift or right-click always revives, because a dead pet whose body
--   is gone counts as no pet, and Call Pet then fails.
-- Send Pet: no /petaggressive (it did nothing for Dyre). /petassist first, or a
--   pet that Pet Back Off made Passive would not defend you after the fight.
-- Pet Back Off: Send Pet's other half. It casts no spell, so no #showtooltip
--   can give it a picture: it has its own icon (Dyre's).
-- Feed Pet: clicks the feeding button, which picks the food.
HTF.MACROS = {
    {key = "heal", name = "! Pet Heal", spells = {REVIVE, CALL, REVIVE, MEND},
        body = "#showtooltip\n/use [mod:shift][btn:2] %s; [nopet] %s; [@pet,dead] %s; %s",
        tooltip = "Keeps a macro that calls your pet, revives it, or casts Mend Pet, whichever it needs. "
            .. "Shift or right-click always revives."},
    {key = "send", name = "! Send Pet", spells = {MARK, MARK},
        body = "#showtooltip %s\n/use [nomod:shift,@mouseover,harm,nodead][nomod:shift,harm,nodead] %s\n"
            .. "/petassist [nomod:shift]\n/petattack [nomod:shift,@mouseover,harm,nodead][nomod:shift]\n/petmoveto [mod:shift]",
        tooltip = "Keeps a macro that casts Hunter's Mark, sends your pet to attack, and sets it to Assist. "
            .. "Hold Shift to move your pet instead."},
    {key = "backoff", name = "! Pet Back Off", spells = {}, icon = 136129,
        body = "/petfollow [nomod:shift]\n/petpassive [nomod:shift]\n/petstay [mod:shift]\n/petdefensive [mod:shift]",
        tooltip = "Keeps a macro that calls your pet back to your side and sets it to Passive. "
            .. "Hold Shift to make it stay and guard that spot instead."},
    {key = "disengage", name = "! Disengage", spells = {DISENGAGE},
        body = "#showtooltip\n/stopcasting\n/stopattack\n/use %s\n/petpassive",
        tooltip = "Keeps a macro that stops your attacks, casts Disengage, and sets your pet to Passive."},
    {key = "feed", name = "! Feed Pet", spells = {FEED},
        body = "#showtooltip %s\n/stopmacro [combat][nopet][@pet,dead]\n/click HunterToolsForeverFeedPet",
        tooltip = "Keeps a macro that feeds your pet, but the feeding button is the better choice, because "
            .. "it also shows your pet's mood and how much food you have left."},
}

local keeper -- the Toolkit's; a macro with its own icon has its own in iconKeepers
local iconKeepers = {}

function HTF.HasMacros()
    return type(HTF.toolkit.CreateMacroKeeper) == "function" and type(HTF.toolkit.OutOfCombat) == "function"
end

-- The macro's text, or nil while the client has no name for one of its spells.
function HTF.MacroBody(macro)
    local names = {}
    for index, spell in ipairs(macro.spells) do
        names[index] = C_Spell.GetSpellName(spell)
        if not names[index] then
            return nil
        end
    end
    return macro.body:format(unpack(names))
end

local function KeeperFor(macro)
    if not macro.icon then
        return keeper
    end
    iconKeepers[macro.key] = iconKeepers[macro.key] or HTF.toolkit.CreateMacroKeeper(
        {owned = HTF.db.ownedMacros, warn = HTF.Report, icon = macro.icon})
    return iconKeepers[macro.key]
end

local function Write()
    for _, macro in ipairs(HTF.MACROS) do
        if HTF.db.macros[macro.key] then
            local body = HTF.MacroBody(macro)
            if body then
                KeeperFor(macro):Write(macro.name, body)
            end
        elseif HTF.db.ownedMacros[macro.name] then
            KeeperFor(macro):Delete(macro.name)
        end
    end
end

-- Macros change only out of combat; in combat the Toolkit waits for its end.
function HTF.ApplyMacros()
    if keeper then
        HTF.toolkit.OutOfCombat("HunterToolsForeverMacros", Write)
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", HTF.ApplyMacros)

function HTF.InitializeMacros()
    if HTF.HasMacros() then
        keeper = HTF.toolkit.CreateMacroKeeper({owned = HTF.db.ownedMacros, warn = HTF.Report})
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
    end
end
