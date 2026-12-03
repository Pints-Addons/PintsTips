-- Pint's Tips: mobs that drop an item that starts a quest. Every time you loot one (the game marks it in the loot
-- window as starting a quest), which kind of mob it came from is remembered - for every character on the account. From
-- then on, that mob's tooltip says "Can drop: <item> - starts a quest", until the quest is done on the character you're
-- playing. /tips starters lists what's been learned.
local PT = PintsTips
local GOLD, GREY = "|cffffd100", "|cff888888"
local function Hidden(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function DB()
	local db = PintsTipsDB
	if not db then return nil end
	db.starts = db.starts or {}       -- [npcID] = { [itemID] = { quest = questID or nil, link = itemLink, seen = n } }
	db.startNames = db.startNames or {} -- [npcID] = the mob's name (for /tips starters)
	return db
end
local function NpcID(guid)
	if not guid or Hidden(guid) or type(guid) ~= "string" then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end
local done = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
local function Done(q) if not q then return false end; local ok, d = pcall(done, q); return ok and d end

-- the loot window: any item that starts a quest, and whose corpse it's on
local function OnLoot()
	local db = DB(); if not db then return end
	if not GetLootSlotInfo then return end
	for slot = 1, (GetNumLootItems() or 0) do
		local _, _, _, _, _, _, isQuestItem, questID, isActive = GetLootSlotInfo(slot)
		local link = GetLootSlotLink(slot)
		local itemID = link and tonumber(link:match("item:(%d+)"))
		local starts = questID and questID > 0 and not isActive
		-- (older clients don't say: the item's own tooltip line "This Item Begins a Quest")
		if itemID and not starts and isQuestItem and C_TooltipInfo and C_TooltipInfo.GetItemByID then
			local d = C_TooltipInfo.GetItemByID(itemID)
			for _, l in ipairs(d and d.lines or {}) do
				if l.leftText and not Hidden(l.leftText) and ITEM_STARTS_QUEST and l.leftText == ITEM_STARTS_QUEST then starts = true end
			end
		end
		if itemID and starts then
			local src = GetLootSourceInfo and { GetLootSourceInfo(slot) } or {}
			for k = 1, #src, 2 do
				local npc = NpcID(src[k])
				if npc then
					local t = db.starts[npc] or {}
					local e = t[itemID] or {}
					e.quest = (questID and questID > 0) and questID or e.quest
					e.link = link
					e.seen = (e.seen or 0) + 1
					t[itemID] = e
					db.starts[npc] = t
					local tn = UnitExists("target") and UnitName("target")
					if tn and not Hidden(tn) and NpcID(UnitGUID("target")) == npc then db.startNames[npc] = tn end
				end
			end
		end
	end
end

-- the mob's tooltip
local function OnUnit(tt)
	local db = DB(); if not db or db.questStarters == false then return end
	local _, unit = tt:GetUnit()
	if not unit or Hidden(unit) or UnitIsPlayer(unit) then return end
	local npc = NpcID(UnitGUID(unit))
	if not npc then return end
	-- what's known for this mob: Wowhead's list (StartData.lua: item, quest, drop chance) and what you've looted yourself
	local list, seen = {}, {}
	local D = _G.PintsTipsStartDrops and PintsTipsStartDrops[npc]
	if D then
		for i = 1, #D, 3 do list[#list + 1] = { item = D[i], quest = D[i + 1] ~= 0 and D[i + 1] or nil, pct = D[i + 2] }; seen[D[i]] = list[#list] end
	end
	for itemID, e in pairs(db.starts[npc] or {}) do
		local x = seen[itemID]
		if x then x.link = e.link; x.quest = x.quest or e.quest
		else list[#list + 1] = { item = itemID, quest = e.quest, link = e.link } end
	end
	if #list == 0 then return end
	local n = UnitName(unit)
	if n and not Hidden(n) then db.startNames[npc] = n end
	local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local said = false
	for _, e in ipairs(list) do
		if not Done(e.quest) then
			local _, link = GII(e.item)
			if not link and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.item) end
			link = link or e.link or ((_G.PintsTipsStartItemNames and PintsTipsStartItemNames[e.item]) and ("[" .. PintsTipsStartItemNames[e.item] .. "]")) or ("item " .. e.item)
			local title = e.quest and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(e.quest)
			if Hidden(title) or title == "" then title = nil end
			if not said then tt:AddLine(" "); said = true end
			tt:AddLine(GOLD .. "Can drop:|r " .. link .. (e.pct and (GREY .. " (" .. e.pct .. "%)|r") or "") .. GREY .. " - starts " .. (title or "a quest") .. "|r", 1, 1, 1, true)
		end
	end
	if said then tt:Show() end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then pcall(OnUnit, tt) end end)
else
	GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(OnUnit, tt) end)
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("LOOT_OPENED")
ev:SetScript("OnEvent", function() pcall(OnLoot) end)

-- /tips starters: what's been learned
function PT.ListStarters()
	local db = DB(); if not db then return end
	local n = 0
	for npc, t in pairs(db.starts) do
		for itemID, e in pairs(t) do
			n = n + 1
			print(("  %s: %s%s"):format(db.startNames[npc] or ("mob " .. npc), e.link or ("item " .. itemID), Done(e.quest) and (GREY .. " (done here)|r") or ""))
		end
	end
	print("|cffd4a017Pint's|r Tips: " .. (n > 0 and (n .. " quest-starting drop" .. (n == 1 and "" or "s") .. " learned so far.")
		or "no quest-starting drops learned yet - they're noted as you loot them."))
end
