-- Pint's Tips - item tooltips: what the item is used for (professions with skill range, quests, class spells),
-- who on your account has how many, and for recipes, which of your characters know it or can learn it.
-- Counts for your other characters come from Pint's Ledger (it remembers bags, bank, mail and worn gear).
-- Compatibility: WoW Forever runs on the modern game client, where these older functions moved or were renamed.
local GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
local GetSpellInfo = GetSpellInfo or function(s)
	local i = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(s)
	if i then return i.name, nil, i.iconID, i.castTime, i.minRange, i.maxRange, i.spellID, i.originalIconID end
end

local PT = PintsTips
local U = PintsTipsUse or { prof = {}, quest = {}, qinfo = {}, class = {}, recipe = {} }

local PROF = { [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering", [165] = "Leatherworking",
	[197] = "Tailoring", [185] = "Cooking", [129] = "First Aid", [356] = "Fishing", [186] = "Mining" }
local CLASSNAME = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest", SHAMAN = "Shaman",
	MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local GOLD, GREY, WHITE = "|cffffd100", "|cff888888", "|cffffffff"

local function ClassHex(file)
	local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
	return c and ("|c" .. (c.colorStr or "ffffffff")) or WHITE
end
local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then local n = C_Spell.GetSpellName(id); if n then return n end end
	return GetSpellInfo and (GetSpellInfo(id)) or ("spell " .. id)
end
local function Split(s, f)
	if not s then return end
	for part in s:gmatch("[^;]+") do
		local t = {}
		for v in part:gmatch("[^,]+") do t[#t + 1] = tonumber(v) or v end
		f(t)
	end
end

---------------------------------------------------------------- your characters (from Pint's Ledger)
-- (the realm, asked when needed: WoW Forever can name it blank at load time - then Pint's Alts' last realm stands in)
local function RealmNow()
	local r = GetRealmName and GetRealmName()
	if type(r) == "string" and r ~= "" and not (type(issecretvalue) == "function" and issecretvalue(r)) then return r end
	return (PintsLedgerDB and PintsLedgerDB.lastRealm) or ""
end
local ME = (GetUnitName and GetUnitName("player", false)) or UnitName("player")   -- (full "First Second" name on WoW Forever, as Pint's Alts saves it)
local function Characters()
	local db = PintsLedgerDB and PintsLedgerDB.chars and PintsLedgerDB.chars[RealmNow()]
	return db or {}
end
local function WornCount(gear, id)
	local n = 0
	if gear then for _, l in pairs(gear) do if type(l) == "string" and tonumber(l:match("item:(%d+)")) == id then n = n + 1 end end end
	return n
end
local function Counts(id)
	local out = {}
	for name, rec in pairs(Characters()) do
		local it = rec.items or {}
		local bags = (it.bags and it.bags[id]) or 0
		local bank = (it.bank and it.bank[id]) or 0
		local mail = (it.mail and it.mail[id]) or 0
		local worn = WornCount(rec.gear, id)
		if name == ME then
			bags = GetItemCount(id) or bags
			local withBank = GetItemCount(id, true) or 0
			if withBank - bags > bank then bank = withBank - bags end
			worn = 0
			for s = 1, 19 do if GetInventoryItemID("player", s) == id then worn = worn + 1 end end
			bags = math.max(0, bags - worn)  -- the bag count can include worn items
		end
		local total = bags + bank + mail + worn
		if total > 0 then out[#out + 1] = { name = name, class = rec.classFile, total = total, bags = bags, bank = bank, mail = mail, worn = worn } end
	end
	-- this character, if Pint's Ledger isn't running
	if not PintsLedgerDB then
		local bags, all = GetItemCount(id) or 0, GetItemCount(id, true) or 0
		if all > 0 then out[1] = { name = ME, class = select(2, UnitClass("player")), total = all, bags = bags, bank = all - bags, mail = 0, worn = 0 } end
	end
	table.sort(out, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.name < b.name end)
	return out
end
local function AddCounts(tt, id)
	local list = Counts(id)
	if #list == 0 then return end
	local sum = 0
	for _, c in ipairs(list) do
		sum = sum + c.total
		local parts = {}
		if c.bags > 0 then parts[#parts + 1] = "bags " .. c.bags end
		if c.bank > 0 then parts[#parts + 1] = "bank " .. c.bank end
		if c.mail > 0 then parts[#parts + 1] = "mail " .. c.mail end
		if c.worn > 0 then parts[#parts + 1] = "worn " .. c.worn end
		tt:AddDoubleLine(ClassHex(c.class) .. c.name .. "|r", WHITE .. c.total .. "|r " .. GREY .. "(" .. table.concat(parts, ", ") .. ")|r")
	end
	if #list > 1 then tt:AddDoubleLine(GOLD .. "Total|r", WHITE .. sum .. "|r") end
end

-- profession name -> each of your characters' rank in it
local function ProfRank(rec, pname)
	for _, p in ipairs(rec.profs or {}) do if p.name == pname then return p.rank, p.max end end
	local s = rec.secondary and rec.secondary[pname]
	if s then return s.rank, s.max end
end

---------------------------------------------------------------- what it's used for
local function AddProfessions(tt, id, detail)
	local by, order = {}, {}
	local seenNames = {}
	Split(U.prof[id], function(t)
		local skill, learn, spell, count = t[1], t[2], t[3], t[4]
		if learn == 0 then learn = nil end   -- skill level not known
		local p = by[skill]
		if not p then p = { skill = skill, name = PROF[skill] or "?", list = {} }; by[skill] = p; order[#order + 1] = p end
		if learn then p.lo, p.hi = math.min(p.lo or learn, learn), math.max(p.hi or learn, learn) end
		local n = SpellName(spell)
		seenNames[n] = true
		p.list[#p.list + 1] = { name = n, learn = learn, count = count }
	end)
	-- recipes your characters know that the data above doesn't list
	for _, rec in pairs(Characters()) do
		for pname, list in pairs(rec.crafts or {}) do
			for _, craft in pairs(list) do
				for _, r in ipairs(craft.reagents or {}) do
					if r[1] == id and craft.name and not seenNames[craft.name] then
						seenNames[craft.name] = true
						local skill
						for k, v in pairs(PROF) do if v == pname then skill = k end end
						skill = skill or pname
						local p = by[skill]
						if not p then p = { skill = skill, name = pname, list = {} }; by[skill] = p; order[#order + 1] = p end
						p.list[#p.list + 1] = { name = craft.name, count = r[2] }
					end
				end
			end
		end
	end
	if #order == 0 then return false end
	table.sort(order, function(a, b) return a.name < b.name end)
	-- your best rank in each profession, across your characters
	for _, p in ipairs(order) do
		local best
		for _, rec in pairs(Characters()) do local r = ProfRank(rec, p.name); if r and (not best or r > best) then best = r end end
		p.best = best
		local range = p.lo and ((p.lo == p.hi) and tostring(p.lo) or (p.lo .. "-" .. p.hi)) or "?"
		local n = #p.list
		local yours = best and (GREY .. "  you: " .. best .. "|r") or ""
		tt:AddDoubleLine(GOLD .. "Used in " .. p.name .. "|r", WHITE .. "skill " .. range .. "|r " .. GREY .. "(" .. n .. " recipe" .. (n == 1 and "" or "s") .. ")|r" .. yours)
		if detail then
			table.sort(p.list, function(a, b) return (a.learn or 0) < (b.learn or 0) end)
			for i, r in ipairs(p.list) do
				if i > 12 then tt:AddLine(GREY .. "    ... and " .. (#p.list - 12) .. " more|r"); break end
				local col = (r.learn and best and best >= r.learn) and "|cff40ff40" or (r.learn and best and "|cffff8040") or WHITE
				tt:AddDoubleLine("    " .. r.name .. GREY .. " x" .. (r.count or 1) .. "|r", r.learn and (col .. r.learn .. "|r") or "")
			end
		end
	end
	return true
end

-- Quest items left in your bags: can this one go? It's needed while any quest that uses it (or that it starts) is in your
-- log or not done yet; once they're all handed in it's safe to delete. Returns true when it said something.
local function QuestSlot(id)
	if not (C_Container and C_Container.GetContainerItemQuestInfo) then return end
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			if C_Container.GetContainerItemID(bag, slot) == id then
				local ok, info = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
				if ok and info then return info end
			end
		end
	end
end
-- what's to be said about a quest or lore item: kind ("keep", "starts", "safe", "lore", "unknown") and the reason, or nil
-- when it isn't one
local function Verdict(id)
	local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local _, _, _, _, _, _, _, _, _, _, _, classID, _, bindType = GII(id)
	local qi = QuestSlot(id)
	-- a book, letter or note you can read ("<Right Click to Read>")
	local readable = false
	local want = ITEM_READABLE or "<Right Click to Read>"
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local d = C_TooltipInfo.GetItemByID(id)
		for _, l in ipairs(d and d.lines or {}) do
			local t = l.leftText
			if t and not (issecretvalue and issecretvalue(t)) and t == want then readable = true; break end
		end
	end
	local isQuestItem = classID == 12 or bindType == 4 or (qi and (qi.isQuestItem or qi.questID))
	if not isQuestItem and not readable then return nil end
	local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
	local inLog = C_QuestLog and C_QuestLog.IsOnQuest or function(q) return GetQuestLogIndexByID and GetQuestLogIndexByID(q) and GetQuestLogIndexByID(q) > 0 end
	local mine = UnitFactionGroup("player") == "Horde" and 1 or 2
	local open, todo, known, last = nil, nil, 0, nil
	local function Check(q, title)
		known = known + 1; last = title
		local okL, l = pcall(inLog, q)
		if okL and l then open = open or title; return end
		local okD, d = pcall(done, q)
		if not (okD and d) then todo = todo or title end
	end
	Split(U.quest[id], function(t)
		local q = U.qinfo[t[1]]
		if q and (q[3] == 0 or q[3] == mine) then Check(t[1], q[1]) end
	end)
	-- (an item that starts a quest)
	if qi and qi.questID and not qi.isActive then
		local okD, d = pcall(done, qi.questID)
		if not (okD and d) then return "starts", "starts a quest you haven't taken" end
		known = known + 1
		last = last or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qi.questID))
	elseif qi and qi.isActive and qi.questID then
		open = open or ((C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qi.questID)) or "a quest in your log")
		known = known + 1
	end
	-- not in the lists (a WoW Forever item, say): your quest log - a quest's usable item, or an objective naming it
	if not open and known == 0 then
		local name = GII(id)
		local nLog = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
		for i = 1, nLog do
			local title, qid, header
			if C_QuestLog and C_QuestLog.GetInfo then
				local info = C_QuestLog.GetInfo(i)
				if info then title, qid, header = info.title, info.questID, info.isHeader end
			elseif GetQuestLogTitle then
				local t, _, _, h, _, _, _, q = GetQuestLogTitle(i)
				title, qid, header = t, q, h
			end
			if title and not header then
				local hit = false
				if GetQuestLogSpecialItemInfo then
					local ok, link = pcall(GetQuestLogSpecialItemInfo, i)
					if ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) == id then hit = true end
				end
				if not hit and name and qid and C_QuestLog and C_QuestLog.GetQuestObjectives then
					local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
					for _, o in ipairs(ok and objs or {}) do
						if type(o.text) == "string" and not (issecretvalue and issecretvalue(o.text)) and o.text:find(name, 1, true) then hit = true end
					end
				end
				if hit then open = title; break end
			end
		end
	end
	if open then return "keep", "still needed for " .. open end
	if todo then return "keep", "for " .. todo .. " (not done yet)" end
	if known > 0 then return "safe", (last and ("its quest is done (" .. last .. ")") or "its quest is done") end
	if readable then return "lore", "lore only - no quest uses it" end
	return "unknown", "no quest in your log uses it - most likely one you've handed in"
end
PT.DeleteVerdict = Verdict
local function DeleteAdvice(tt, id, Gap)
	local kind, why = Verdict(id)
	if not kind then return false end
	Gap()
	if kind == "starts" then tt:AddLine(GOLD .. "Starts a quest|r " .. WHITE .. "- keep it until you've taken it|r")
	elseif kind == "keep" then tt:AddLine(GOLD .. "Quest item|r " .. WHITE .. "- keep, " .. why .. "|r")
	elseif kind == "safe" then tt:AddLine("|cff40ff40Safe to delete|r " .. GREY .. "- " .. why .. "|r")
	elseif kind == "lore" then tt:AddLine("|cff40ff40Lore only|r " .. GREY .. "- no quest uses it; read it, then it's safe to delete|r")
	else tt:AddLine(GOLD .. "Quest item|r " .. GREY .. "- " .. why .. "|r") end
	return true
end

local function AddQuests(tt, id, detail)
	local mine = UnitFactionGroup("player") == "Horde" and 1 or 2
	local list, seen = {}, {}
	local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
	Split(U.quest[id], function(t)
		local q = U.qinfo[t[1]]
		if q and (q[3] == 0 or q[3] == mine) then
			-- the same quest can exist once per race; show it once (done if any copy is done)
			local e = seen[q[1]]
			local fin = done and done(t[1]) or false
			if e then e.finished = e.finished or fin
			else e = { id = t[1], title = q[1], level = q[2], count = t[2], finished = fin }; seen[q[1]] = e; list[#list + 1] = e end
		end
	end)
	if #list == 0 then return false end
	table.sort(list, function(a, b) return a.level < b.level end)
	local max = detail and 12 or 3
	for i, q in ipairs(list) do
		if i > max then tt:AddLine(GREY .. "    ... and " .. (#list - max) .. " more quest" .. (#list - max == 1 and "" or "s") .. (detail and "" or " (hold Shift)") .. "|r"); break end
		local finished = q.finished
		tt:AddDoubleLine((i == 1 and (GOLD .. "Quest|r ") or "      ") .. (finished and GREY or WHITE) .. q.title .. "|r" .. GREY .. " [" .. q.level .. "]|r",
			finished and (GREY .. "done|r") or (WHITE .. "x" .. q.count .. "|r"))
		-- and how far along your group is with it
		if not finished and PT.AddGroupProgress then
			local iname = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id)
			PT.AddGroupProgress(tt, q.id, iname)
		end
	end
	return true
end

local function AddClass(tt, id)
	local by, order = {}, {}
	Split(U.class[id], function(t)
		local c = t[1]
		if not by[c] then by[c] = {}; order[#order + 1] = c end
		local n = SpellName(t[2]):gsub("%s*%(.-%)$", "")
		local dup = false
		for _, x in ipairs(by[c]) do if x == n then dup = true end end
		if not dup then by[c][#by[c] + 1] = n end
	end)
	if #order == 0 then return false end
	for _, c in ipairs(order) do
		local names = by[c]
		local shown = {}
		for i = 1, math.min(3, #names) do shown[i] = names[i] end
		local more = #names > 3 and (" +" .. (#names - 3) .. " more") or ""
		tt:AddLine(ClassHex(c) .. (CLASSNAME[c] or c) .. "|r " .. GOLD .. "reagent:|r " .. WHITE .. table.concat(shown, ", ") .. "|r" .. GREY .. more .. "|r", 1, 1, 1, true)
	end
	return true
end

---------------------------------------------------------------- recipes: who knows it, who could learn it
-- Works for recipe items (scrolls, patterns, plans) and for recipe links people paste in chat (spell / enchant / trade
-- links). "Known" comes from each character's recipe book in Pint's Ledger (saved when they open that profession),
-- falling back to the items they can make.
local BOOK = { Mining = "Smelting" }
local bookIDs = {}            -- [charName] = { [prof] = { ids = {}, names = {} }, seen = time }
-- recipes each character is known to know, noted by Pint's Tips itself (so a recipe book that was never opened, or
-- opened before the recipe was learned, can't make a character look like it still needs one): its spellbook checked at
-- login and when it learns something, and any recipe whose tooltip says "Already known" while you're on it
local function KnownSet(name, make)
	local db = PintsTipsDB
	if not db then return nil end
	if make then db.knownRecipes = db.knownRecipes or {} end
	local r = db.knownRecipes and RealmNow()
	if not r then return nil end
	if make then db.knownRecipes[r] = db.knownRecipes[r] or {}; db.knownRecipes[r][name] = db.knownRecipes[r][name] or {} end
	return db.knownRecipes[r] and db.knownRecipes[r][name]
end
local function NoteKnown(spellID) local t = KnownSet(ME, true); if t and spellID then t[spellID] = true end end
local function ScanKnown()
	if not IsPlayerSpell then return end
	local t = KnownSet(ME, true)
	if not t then return end
	for _, rr in pairs(U.recipe) do
		local ok, k = pcall(IsPlayerSpell, rr[1])
		if ok and k then t[rr[1]] = true end
	end
	local D = RecipeSourcesData
	for id in pairs(D and D.recipes or {}) do
		local ok, k = pcall(IsPlayerSpell, id)
		if ok and k then t[id] = true end
	end
end
do
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_LOGIN", "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED", "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do pcall(f.RegisterEvent, f, e) end
	local pend
	f:SetScript("OnEvent", function(_, e)
		if pend then return end
		pend = true
		C_Timer.After(e == "PLAYER_LOGIN" and 8 or 1, function() pend = nil; pcall(ScanKnown) end)
	end)
end
local function KnowsSpell(name, rec, pname, spellID, created)
	if name == ME and IsPlayerSpell and IsPlayerSpell(spellID) then return true end
	local ks = KnownSet(name)
	if ks and ks[spellID] then return true end
	local b = rec.recipes and rec.recipes[BOOK[pname] or pname]
	if b and b.list then
		local cache = bookIDs[name] and bookIDs[name][pname]
		if not cache or cache.seen ~= b.seen then
			cache = { ids = {}, names = {}, seen = b.seen }
			for _, e in ipairs(b.list) do
				local id = e[2] and tonumber(e[2]:match("enchant:(%d+)") or e[2]:match("spell:(%d+)"))
				if id then cache.ids[id] = true end
				if e[1] then cache.names[(e[1]:gsub(" %(.*%)$", ""))] = true end
			end
			bookIDs[name] = bookIDs[name] or {}; bookIDs[name][pname] = cache
		end
		if cache.ids[spellID] then return true end
		local sn = SpellName(spellID)
		if sn and cache.names[sn] then return true end
	end
	local list = rec.crafts and rec.crafts[BOOK[pname] or pname]
	return list and created and created ~= 0 and list[created] and true or false
end
local function AddRecipeFor(tt, spellID, skill, learn, created)
	local pname = PROF[skill]
	if not pname or not learn then return false end
	local known, can, later = {}, {}, {}
	for name, rec in pairs(Characters()) do
		local rank = ProfRank(rec, pname)
		if rank then
			local col = ClassHex(rec.classFile) .. name .. "|r"
			if KnowsSpell(name, rec, pname, spellID, created) then known[#known + 1] = col
			elseif rank >= learn then can[#can + 1] = col .. GREY .. " (" .. rank .. ")|r"
			else later[#later + 1] = col .. GREY .. " (" .. rank .. "/" .. learn .. ")|r" end
		end
	end
	if #known + #can + #later == 0 then
		tt:AddLine(GREY .. pname .. " " .. learn .. " - none of your characters have " .. pname .. ".|r", 1, 1, 1, true)
		return true
	end
	if #known > 0 then tt:AddLine(GOLD .. "Already knows:|r " .. table.concat(known, ", "), 1, 1, 1, true) end
	if #can > 0 then tt:AddLine("|cff40ff40Could learn:|r " .. table.concat(can, ", "), 1, 1, 1, true) end
	if #later > 0 then tt:AddLine("|cffff8040Learnable at " .. pname .. " " .. learn .. ":|r " .. table.concat(later, ", "), 1, 1, 1, true) end
	return true
end
-- a recipe's reagents: Pints Recipe Sources' data when it's loaded (it has WoW Forever's own recipes too), else ours
-- (turned round from "what each item is used in")
local reagentIndex
local function Reagents(spellID)
	local D = RecipeSourcesData
	local mk = D and D.make and D.make[spellID]
	if mk and mk[2] and #mk[2] > 0 then return mk[2] end
	if not reagentIndex then
		reagentIndex = {}
		for item, str in pairs(U.prof) do
			for _, sp, n in str:gmatch("(%d+),%d+,(%d+),(%d+)") do
				sp = tonumber(sp); reagentIndex[sp] = reagentIndex[sp] or {}
				table.insert(reagentIndex[sp], { item, tonumber(n) })
			end
		end
	end
	return reagentIndex[spellID]
end
local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function AddReagents(tt, spellID)
	if PT.db and PT.db.recipeMats == false then return end
	local list = Reagents(spellID)
	if not list or #list == 0 then return end
	local PA = _G.PintsAuctions
	local cost, priced = 0, true
	tt:AddLine(GOLD .. "Reagents:|r", 1, 1, 1)
	for _, r in ipairs(list) do
		local id, n = r[1], r[2]
		local name = GII(id) or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))
		if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
		local have = GetItemCount(id, true) or 0
		local haveTxt = have >= n and ("|cff40ff40have " .. have .. "|r") or (have > 0 and (GREY .. "have " .. have .. "|r") or "")
		tt:AddDoubleLine("  " .. WHITE .. n .. "x|r " .. (name or ("item " .. id)), haveTxt, 1, 1, 1, 1, 1, 1)
		local p
		if PA and PA.Price then local ok, v = pcall(PA.Price, id); if ok and type(v) == "number" and v > 0 then p = v end end
		if p then cost = cost + p * n else priced = false end
	end
	if cost > 0 and GetCoinTextureString then
		tt:AddDoubleLine(GREY .. "  Reagents cost about|r", GetCoinTextureString(math.floor(cost)) .. (priced and "" or GREY .. " +|r"), 1, 1, 1, 1, 1, 1)
	end
end
local function AddRecipe(tt, id)
	local r = U.recipe[id]
	if not r then return false end
	-- (the game's own tooltip says "Already known": this character knows it - remembered for the others' tooltips)
	if ITEM_SPELL_KNOWN and tt.GetName and tt:GetName() then
		for i = 1, tt:NumLines() do
			local fs = _G[tt:GetName() .. "TextLeft" .. i]
			local txt = fs and fs:GetText()
			if txt and not (issecretvalue and issecretvalue(txt)) and txt == ITEM_SPELL_KNOWN then NoteKnown(r[1]); break end
		end
	end
	local shown = AddRecipeFor(tt, r[1], r[2], r[3], r[4])
	AddReagents(tt, r[1])
	return shown
end

-- a recipe by its spell: Pints Recipe Sources' data covers every recipe (trainer ones too); ours covers recipe items
local spellIndex
local function RecipeBySpell(spellID)
	local D = RecipeSourcesData
	local r = D and D.recipes and D.recipes[spellID]
	if r then
		local mk = D.make and D.make[spellID]
		return r[1], r[2], mk and mk[1] or 0
	end
	if not spellIndex then
		spellIndex = {}
		for item, rr in pairs(U.recipe) do spellIndex[rr[1]] = rr end
	end
	local rr = spellIndex[spellID]
	if rr then return rr[2], rr[3], rr[4] end
end
function PT.SpellExtras(tt, spellID)
	local db = PT.db
	if not (db and db.recipeAlts and spellID) then return end
	-- (WoW Forever can hand over a hidden spell id - the damage meter's tooltips do - and it can't be looked up)
	if issecretvalue and issecretvalue(spellID) then return end
	local skill, learn, created = RecipeBySpell(spellID)
	if not skill then return end
	if tt.ptSpellDone == spellID then return end       -- some tooltips report twice
	tt.ptSpellDone = spellID
	tt:AddLine(" ")
	if AddRecipeFor(tt, spellID, skill, learn, created) then tt:Show() end
end

---------------------------------------------------------------- the tooltip
function PT.ItemExtras(tt, link)
	local db = PT.db
	if not db then return end
	local id = tonumber(link:match("item:(%d+)"))
	if not id then return end
	local detail = IsShiftKeyDown()
	local gap = false
	local function Gap() if not gap then tt:AddLine(" "); gap = true end end
	if db.usedFor then
		local hasUse = U.prof[id] or U.quest[id] or U.class[id]
		if hasUse then Gap() end
		local any = AddProfessions(tt, id, detail)
		AddQuests(tt, id, detail)
		AddClass(tt, id)
		if any and not detail then tt:AddLine(GREY .. "Hold Shift for the recipes|r") end
		-- nothing known: say so, for the kinds of item that could be anything (trade goods, reagents, odds and ends) -
		-- gear, food, potions, bags and recipes explain themselves
		local said = DeleteAdvice(tt, id, Gap)
		if not said and not hasUse and not U.recipe[id] then
			local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
			local _, _, quality, _, _, _, _, _, _, _, sell, classID = GII(id)
			if classID == 7 or classID == 5 or classID == 15 or quality == 0 then
				Gap()
				if (sell or 0) > 0 then tt:AddLine(GREY .. "No known use - sell it to a vendor|r")
				else tt:AddLine(GREY .. "No known use|r") end
			end
		end
	end
	if db.recipeAlts and U.recipe[id] then Gap(); AddRecipe(tt, id) end
	if db.counts then
		if Counts(id)[1] then tt:AddLine(" "); AddCounts(tt, id) end
	end
	if db.itemID then tt:AddDoubleLine(GREY .. "Item ID|r", GREY .. id .. "|r") end
end

---------------------------------------------------------------- recipe links: tooltips for spells, and hovering links in chat
local function SpellTip(tt)
	if not tt.GetSpell then return end
	local _, id = tt:GetSpell()
	if id then PT.SpellExtras(tt, id) end
end
local function ClearMark(tt) tt.ptSpellDone = nil end
local hooked = CreateFrame("Frame")
hooked:RegisterEvent("PLAYER_LOGIN")
hooked:SetScript("OnEvent", function()
	for _, t in ipairs({ GameTooltip, ItemRefTooltip }) do
		if t then
			t:HookScript("OnTooltipCleared", ClearMark)
			if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
				-- added once below
			else
				pcall(t.HookScript, t, "OnTooltipSetSpell", SpellTip)
			end
		end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tt, data)
			if tt == GameTooltip or tt == ItemRefTooltip then PT.SpellExtras(tt, data and data.id or select(2, tt:GetSpell())) end
		end)
	end
	-- clicked enchant / trade links (in case the spell hook doesn't fire for them)
	if ItemRefTooltip then
		hooksecurefunc(ItemRefTooltip, "SetHyperlink", function(tt, link)
			local id = type(link) == "string" and tonumber(link:match("^enchant:(%d+)") or link:match("^spell:(%d+)"))
			if id then PT.SpellExtras(tt, id) end
		end)
	end
	-- hover a recipe or item link in chat to see the tooltip (no click needed)
	local function Enter(frame, link)
		if type(link) ~= "string" then return end
		local kind = link:match("^(%a+):")
		if kind == "item" or kind == "enchant" or kind == "spell" then
			GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
			pcall(GameTooltip.SetHyperlink, GameTooltip, link)
			local id = tonumber(link:match("^enchant:(%d+)") or link:match("^spell:(%d+)"))
			if id then PT.SpellExtras(GameTooltip, id) end
			GameTooltip:Show()
		end
	end
	local function Leave() GameTooltip:Hide() end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then cf:HookScript("OnHyperlinkEnter", Enter); cf:HookScript("OnHyperlinkLeave", Leave) end
	end
end)
