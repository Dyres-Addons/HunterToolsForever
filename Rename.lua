local _, HTF = ...

-- /htf rename_pet <name>. On Forever a Hunter can rename a pet as often as
-- they like (Dyre, 2026-12-16), so it renames at once. On Classic Era each
-- pet can be renamed only once, so it asks first.
--
-- Pinned source (Gethe/wow-ui-source, branches forever and classic_era,
-- GameDialogDefs.lua): Forever's own rename window calls
-- C_PetInfo.PetRename(name, petNumber), Classic Era's calls PetRename(name).
-- Both allow 12 letters. Classic Era offers the rename only while
-- PetCanBeRenamed() is true. A name with a space does not work (Dyre, in game,
-- 2026-12-16). The game itself refuses any other name it does not allow.

local MAX_LETTERS = 12
local POPUP, NAME_POPUP = "HTF_RENAME_PET", "HTF_NAME_PET"
local USAGE = "Type the new name after the command, for example /htf rename_pet Fluffy."
local NO_PET = "Call your pet first, then rename it."
local TOO_LONG = "A pet's name can have at most " .. MAX_LETTERS .. " letters."
local NO_SPACES = "A pet's name can't have a space in it."
local USED = "This pet can't be renamed. On Classic Era you can rename each pet only once."
local IN_COMBAT = "You can rename your pet after combat."
local CHANGED = "Your pet changed, so it was not renamed."
local UNAVAILABLE = "This game client has no pet rename for AddOns."

local function Letters(text)
    if type(strlenutf8) == "function" then
        return strlenutf8(text)
    end
    return #text
end

local function RenameFunction()
    if type(C_PetInfo) == "table" and type(C_PetInfo.PetRename) == "function" then
        return C_PetInfo.PetRename
    end
    return type(PetRename) == "function" and PetRename or nil
end

-- Your Hunter pet is out. HasPetUI's second value is false for other pets.
function HTF.HasHunterPet()
    if not UnitExists("pet") then
        return false
    end
    if type(HasPetUI) ~= "function" then
        return true
    end
    local _, isHunterPet = HasPetUI()
    return not not isHunterPet
end

local function Rename(name)
    HTF.Report("Renaming your pet to " .. name .. ".")
    RenameFunction()(name)
end

-- The pet can change while the question is open, and on Classic Era a rename
-- cannot be undone: only the pet it was asked about is renamed.
local function Accept(data)
    if not UnitExists("pet") or UnitGUID("pet") ~= data.guid then
        HTF.Report(CHANGED)
        return
    end
    Rename(data.name)
end

local function Confirm(name)
    StaticPopupDialogs[POPUP] = StaticPopupDialogs[POPUP] or {
        text = "Rename %s to %s?\n\nYou can rename each pet only once, so check the spelling.",
        button1 = "Rename",
        button2 = CANCEL or "Cancel",
        OnAccept = function(_, data) Accept(data) end,
        timeout = 0,
        hideOnEscape = 1,
        preferredIndex = 3,
    }
    StaticPopup_Show(POPUP, UnitName("pet"), name, {name = name, guid = UnitGUID("pet")})
end

function HTF.RenamePet(name)
    if name == "" then
        HTF.Report(USAGE)
    elseif name:find("%s") then
        HTF.Report(NO_SPACES)
    elseif Letters(name) > MAX_LETTERS then
        HTF.Report(TOO_LONG)
    elseif not HTF.HasHunterPet() then
        HTF.Report(NO_PET)
    elseif not RenameFunction() then
        HTF.Report(UNAVAILABLE)
    elseif HTF.IsForever() then
        Rename(name)
    elseif type(PetCanBeRenamed) == "function" and not PetCanBeRenamed() then
        HTF.Report(USED)
    elseif InCombatLockdown() then
        HTF.Report(IN_COMBAT)
    else
        Confirm(name)
    end
end

-- Whether the pet that is out can get a new name now: the settings button is
-- greyed while it can't (on Classic Era, once its one rename is used).
function HTF.CanRenamePet()
    return HTF.HasHunterPet() and RenameFunction() ~= nil
        and (HTF.IsForever() or type(PetCanBeRenamed) ~= "function" or not not PetCanBeRenamed())
end

local function AcceptName(dialog, data)
    if not UnitExists("pet") or UnitGUID("pet") ~= data.guid then
        HTF.Report(CHANGED)
        return
    end
    HTF.RenamePet(dialog:GetEditBox():GetText():match("^%s*(.-)%s*$"))
end

-- The settings page's button: asks for the name, then does what the command
-- does, so Classic Era still shows its "only once" question.
function HTF.AskPetName()
    if InCombatLockdown() then
        HTF.Report(IN_COMBAT)
        return
    elseif not HTF.HasHunterPet() then
        HTF.Report(NO_PET)
        return
    end
    StaticPopupDialogs[NAME_POPUP] = StaticPopupDialogs[NAME_POPUP] or {
        text = "What should %s be called?\n\nUp to " .. MAX_LETTERS .. " letters, no spaces.",
        button1 = ACCEPT or "Accept",
        button2 = CANCEL or "Cancel",
        hasEditBox = 1,
        maxLetters = MAX_LETTERS,
        OnShow = function(dialog)
            dialog:GetEditBox():SetText("")
            dialog:GetEditBox():SetFocus()
        end,
        OnAccept = AcceptName,
        EditBoxOnEnterPressed = function(box, data)
            local dialog = box:GetParent()
            AcceptName(dialog, data or dialog.data)
            dialog:Hide()
        end,
        EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
        timeout = 0,
        hideOnEscape = 1,
        preferredIndex = 3,
    }
    StaticPopup_Show(NAME_POPUP, UnitName("pet"), nil, {guid = UnitGUID("pet")})
end
