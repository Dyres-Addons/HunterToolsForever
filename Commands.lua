local _, HTF = ...

local USAGE = "Use /htf for settings, /htf food for your pet's food, or /htf rename_pet <new name>."
local UNAVAILABLE = "Hunter Tools Forever is unavailable. Check the HTF login message."

-- The first word is the command, in any case. The rest is its argument, with
-- its case kept (a pet's name). Handlers live in the other files.
local COMMANDS = {
    [""] = {handler = "OpenSettings"},
    rename_pet = {handler = "RenamePet"},
    food = {handler = "ToggleFoodList"},
}

-- The command and its trimmed argument ("" for none), or nil and the usage.
function HTF.ParseCommand(message)
    if type(message) ~= "string" then
        return nil, USAGE
    end
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if not COMMANDS[command] then
        return nil, USAGE
    end
    return command, argument
end

function HTF.HandleCommand(message)
    local command, argument = HTF.ParseCommand(message)
    if not command then
        HTF.Report(argument)
        return
    end
    if not HTF.available then
        HTF.Report(UNAVAILABLE)
        return
    end
    HTF[COMMANDS[command].handler](argument)
end
