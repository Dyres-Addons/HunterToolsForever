local _, HTF = ...

-- What the pet can eat from the bags, and which food the feeding button uses.
-- Dyre's rules (2026-12-16): the lowest-level food that still gives the best
-- gain, the smallest stack first. Marked food ("Pet food", saved for each
-- character) wins: when a mark suits this pet, only marked food is used, also
-- when it runs out. Food with a buff and quest items are used only when marked.
-- Once the player drags a food in the list, their order replaces the level and
-- gain order (Dyre, 2026-12-16): the first usable food in the list is fed.
--
-- The gain per tick (10 ticks, 2 seconds apart) depends on the pet's level
-- minus the food's item level. 35 and 8 are measured on Forever (Dyre,
-- in game, 2026-12-16: gap 0 and 20). 17 and the refusal at 30 are the
-- known Classic rules; gap 10 gave at least 13.

local GAINS = {{below = 10, gain = 35}, {below = 20, gain = 17}, {below = 30, gain = 8}}
local LAST_BAG = 4

function HTF.FoodGain(petLevel, itemLevel)
    for _, tier in ipairs(GAINS) do
        if petLevel - itemLevel < tier.below then
            return tier.gain
        end
    end
    return 0
end

local function Set(list)
    local set = {}
    for _, value in ipairs(list) do
        set[value] = true
    end
    return set
end

-- Built on first use: item ID to food type on Classic Era, and the special foods.
local eraTypes, special
local function EraType(itemID)
    if not eraTypes then
        eraTypes = {}
        for foodType, items in pairs(HTF.ERA_FOODS) do
            for _, id in ipairs(items) do
                eraTypes[id] = foodType
            end
        end
    end
    return eraTypes[itemID]
end

local function IsSpecial(itemID)
    special = special or Set(HTF.SPECIAL_FOODS[HTF.IsForever() and "forever" or "era"])
    return special[itemID] == true
end

-- The food types your pet eats, as the client names them.
function HTF.PetFoodTypes()
    local types
    if type(C_PetInfo) == "table" and type(C_PetInfo.GetPetFoodTypes) == "function" then
        types = C_PetInfo.GetPetFoodTypes()
    elseif type(GetPetFoodTypes) == "function" then
        types = {GetPetFoodTypes()}
    end
    return type(types) == "table" and types or {}
end

-- A function that answers "does the pet eat this?" for the pet that is out.
-- It knows the diet only, not the level.
local function Diet()
    if type(C_PetInfo) == "table" and type(C_PetInfo.CanPetEatItem) == "function" then
        return function(itemID) return C_PetInfo.CanPetEatItem(itemID) == true end
    end
    local eats = {}
    for _, name in ipairs(HTF.PetFoodTypes()) do
        eats[HTF.FOOD_TYPES[name] or 0] = true
    end
    return function(itemID)
        local foodType = EraType(itemID)
        return foodType ~= nil and eats[foodType] == true
    end
end

local function PetLevel()
    local level = UnitExists("pet") and UnitLevel("pet")
    if HTF.IsSecret(level) or type(level) ~= "number" or level < 1 then
        return nil
    end
    return level
end

-- The marks of this character: item ID to the food's item level, which says
-- later if a pet has outgrown it, also when the food is not in the bags.
local function Marks()
    return HTF.db.petFood
end

function HTF.IsPetFood(itemID)
    return Marks()[itemID] ~= nil
end

function HTF.SetPetFood(itemID, itemLevel, marked)
    Marks()[itemID] = marked and itemLevel or nil
end

-- The player's order: item IDs, first choice first; empty for the automatic
-- order. It also keeps foods that are not in the bags now, for when they are.
local function Ranks()
    local ranks = {}
    for rank, itemID in ipairs(HTF.db.foodOrder) do
        ranks[itemID] = rank
    end
    return ranks
end

-- Best first: the player's order, then any other food in the automatic order.
function HTF.SortFoods(foods)
    local ranks = Ranks()
    table.sort(foods, function(first, second)
        local firstRank, secondRank = ranks[first.itemID] or math.huge, ranks[second.itemID] or math.huge
        if firstRank ~= secondRank then
            return firstRank < secondRank
        elseif (first.count == 0) ~= (second.count == 0) then
            return second.count == 0
        elseif first.gain ~= second.gain then
            return first.gain > second.gain
        elseif first.itemLevel ~= second.itemLevel then
            return first.itemLevel < second.itemLevel
        elseif first.stack ~= second.stack then
            return (first.stack or math.huge) < (second.stack or math.huge)
        end
        return first.itemID < second.itemID
    end)
end

-- Moves the food at place `from` of this sorted list to place `to`.
function HTF.MoveFood(foods, from, to)
    local moved = foods[from]
    if not moved or not foods[to] or from == to then
        return
    end
    -- All of them get a place, then the moved one goes right beside the food
    -- whose place it takes: after it when moved down, before it when moved up.
    local order, ranks = HTF.db.foodOrder, Ranks()
    for _, food in ipairs(foods) do
        if not ranks[food.itemID] then
            order[#order + 1] = food.itemID
        end
    end
    for index, itemID in ipairs(order) do
        if itemID == moved.itemID then
            table.remove(order, index)
            break
        end
    end
    for index, itemID in ipairs(order) do
        if itemID == foods[to].itemID then
            table.insert(order, to > from and index + 1 or index, moved.itemID)
            return
        end
    end
end

function HTF.HasFoodOrder()
    return #HTF.db.foodOrder > 0
end

function HTF.ResetFoodOrder()
    HTF.db.foodOrder = {}
end

-- Every food in the bags that this pet eats and is not too low for it, one
-- entry per item: itemID, name, icon, itemLevel, gain, count, bag and slot (the
-- smallest stack), special, marked. Best food first.
function HTF.ScanFood()
    local petLevel, foods, byItem = PetLevel(), {}, {}
    HTF.foodInfoMissing = false
    if not petLevel or not HTF.HasHunterPet() then
        return foods
    end
    local eats = Diet()
    for bag = 0, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local food = info and byItem[info.itemID]
            if info and not food and eats(info.itemID) then
                local name, _, _, itemLevel = C_Item.GetItemInfo(info.itemID)
                local gain = itemLevel and HTF.FoodGain(petLevel, itemLevel) or 0
                -- The client asks the server; GET_ITEM_INFO_RECEIVED follows.
                HTF.foodInfoMissing = HTF.foodInfoMissing or not itemLevel
                if gain > 0 then
                    food = {itemID = info.itemID, name = name, icon = info.iconFileID, itemLevel = itemLevel,
                        gain = gain, count = 0, special = IsSpecial(info.itemID), marked = HTF.IsPetFood(info.itemID)}
                    byItem[info.itemID] = food
                    foods[#foods + 1] = food
                end
            end
            if food then
                local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
                food.special = food.special or (quest and quest.isQuestItem) == true
                food.count = food.count + info.stackCount
                if not info.isLocked and (not food.stack or info.stackCount < food.stack) then
                    food.stack, food.bag, food.slot = info.stackCount, bag, slot
                end
            end
        end
    end
    HTF.SortFoods(foods)
    return foods
end

-- The marked foods that suit this pet (diet and level) but are not in `foods`
-- (HTF.ScanFood's list): the player ran out of them.
function HTF.MissingPetFood(foods)
    local petLevel, missing, carried = PetLevel(), {}, {}
    if not petLevel or not HTF.HasHunterPet() then
        return missing
    end
    for _, food in ipairs(foods) do
        carried[food.itemID] = true
    end
    local eats = Diet()
    for itemID, itemLevel in pairs(Marks()) do
        local gain = HTF.FoodGain(petLevel, itemLevel)
        if not carried[itemID] and gain > 0 and eats(itemID) then
            missing[#missing + 1] = {itemID = itemID, name = C_Item.GetItemInfo(itemID) or "Item " .. itemID,
                icon = C_Item.GetItemIconByID(itemID), itemLevel = itemLevel, gain = gain, count = 0, marked = true}
        end
    end
    table.sort(missing, function(first, second) return first.itemID < second.itemID end)
    return missing
end

-- A test for the foods the button may use: only marked ones once a mark suits
-- this pet, else all but the special ones.
local function Usable(foods)
    local markedOnly = #HTF.MissingPetFood(foods) > 0
    for _, food in ipairs(foods) do
        markedOnly = markedOnly or food.marked
    end
    return function(food) return food.marked or not markedOnly and not food.special end
end

-- The food to use now from HTF.ScanFood's list, or nil for "No food".
function HTF.PickFood(foods)
    local usable = Usable(foods)
    for _, food in ipairs(foods) do
        if food.slot and usable(food) then
            return food
        end
    end
end

-- How much food the button may use, all of it together.
function HTF.UsableFood(foods)
    local usable, count = Usable(foods), 0
    for _, food in ipairs(foods) do
        count = count + (usable(food) and food.count or 0)
    end
    return count
end
