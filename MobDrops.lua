-- Pint's Tips: a mob's tooltip lists the recipes and special gear it can drop (DropData.lua, from the CMaNGOS Classic loot
-- tables; on WoW Forever also Pint's Recipe Sources' Forever recipe drops when that's installed). Best chance first, a few
-- of each - hold Shift while you point at the mob for the whole list. Recipes this character already knows are greyed.
-- /tips drops turns it off or on.
local PT = PintsTips
local GOLD, GREY = "|cffffd100", "|cff888888"
local QCOL = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }
local function Hidden(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function NpcID(guid)
	if not guid or Hidden(guid) or type(guid) ~= "string" then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

-- Pint's Recipe Sources' drops (it has WoW Forever's own recipe drops): [npcID] = { [itemID] = chance }
local rsIndex
local function RecipeSourcesDrops()
	if rsIndex then return rsIndex end
	rsIndex = {}
	local D = _G.RecipeSourcesData
	for _, r in pairs(D and D.recipes or {}) do
		local item = r[3]
		if item and item > 0 then
			for _, s in ipairs(r[5] or {}) do
				if s[1] == "d" and s[2] and (s[3] or 0) >= 0.5 then
					local t = rsIndex[s[2]] or {}
					t[item] = math.max(t[item] or 0, s[3]); rsIndex[s[2]] = t
				end
			end
		end
	end
	return rsIndex
end

-- does this character already know the recipe? (the item's own tooltip says "Already known")
local knownCache = {}
local function Known(itemID)
	if knownCache[itemID] ~= nil then return knownCache[itemID] end
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID and ITEM_SPELL_KNOWN) then return false end
	local d = C_TooltipInfo.GetItemByID(itemID)
	if not d or not d.lines then return false end   -- (not loaded yet: ask again next time)
	local k = false
	for _, l in ipairs(d.lines) do
		if l.leftText and not Hidden(l.leftText) and l.leftText == ITEM_SPELL_KNOWN then k = true end
	end
	knownCache[itemID] = k
	return k
end
local kf = CreateFrame("Frame")
for _, e in ipairs({ "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED", "TRADE_SKILL_UPDATE" }) do pcall(kf.RegisterEvent, kf, e) end
kf:SetScript("OnEvent", function() wipe(knownCache) end)

local GII = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function Link(id)
	local name, link, q = GII(id)
	if link then return link, q end
	if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
	local n = _G.PintsTipsDropNames and PintsTipsDropNames[id]
	if n then return "|c" .. (QCOL[n[2]] or QCOL[1]) .. "[" .. n[1] .. "]|r", n[2] end
	return "item " .. id, 1
end

local function OnUnit(tt)
	local db = PintsTipsDB
	if not db or db.mobDrops == false then return end
	local _, unit = tt:GetUnit()
	if not unit or Hidden(unit) or UnitIsPlayer(unit) then return end
	local npc = NpcID(UnitGUID(unit))
	if not npc then return end
	local D = _G.PintsTipsMobDrops and PintsTipsMobDrops[npc]
	local R = RecipeSourcesDrops()[npc]
	if not D and not R then return end
	-- recipes: both lists, best chance kept
	local recipes, seen = {}, {}
	local r = D and D.r or {}
	for i = 1, #r, 2 do seen[r[i]] = #recipes + 1; recipes[#recipes + 1] = { id = r[i], pct = r[i + 1] } end
	for id, pct in pairs(R or {}) do
		if seen[id] then recipes[seen[id]].pct = math.max(recipes[seen[id]].pct, pct)
		else recipes[#recipes + 1] = { id = id, pct = pct } end
	end
	table.sort(recipes, function(a, b) return a.pct > b.pct end)
	local gear = {}
	local g = D and D.g or {}
	for i = 1, #g, 2 do gear[#gear + 1] = { id = g[i], pct = g[i + 1] } end
	local all = IsShiftKeyDown()
	local said = false
	local function Head() if not said then tt:AddLine(" "); tt:AddLine(GOLD .. "Special drops|r" .. (all and "" or GREY .. "  (Shift: all)|r")); said = true end end
	local function Pct(p) return GREY .. " (" .. (p >= 10 and ("%d"):format(p + 0.5) or tostring(p)) .. "%)|r" end
	-- recipes: up to 4 (the ones you know greyed, last)
	local want, known = {}, {}
	for _, e in ipairs(recipes) do if Known(e.id) then known[#known + 1] = e else want[#want + 1] = e end end
	local shown, more = 0, 0
	for _, list in ipairs({ want, known }) do
		for _, e in ipairs(list) do
			if not all and shown >= 4 then more = more + 1
			else
				shown = shown + 1; Head()
				local link = Link(e.id)
				if list == known then link = GREY .. (link:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) .. " - known|r" end
				tt:AddLine("  Recipe: " .. link .. Pct(e.pct), 1, 1, 1)
			end
		end
	end
	-- gear: best quality, then best chance; up to 5
	for _, e in ipairs(gear) do local _, q = Link(e.id); e.q = q or 1 end
	table.sort(gear, function(a, b) if a.q ~= b.q then return a.q > b.q end; return a.pct > b.pct end)
	shown = 0
	for _, e in ipairs(gear) do
		if not all and shown >= 5 then more = more + 1
		else shown = shown + 1; Head(); tt:AddLine("  " .. Link(e.id) .. Pct(e.pct), 1, 1, 1) end
	end
	if more > 0 then tt:AddLine(GREY .. "  ...and " .. more .. " more - hold Shift|r") end
	if said then tt:Show() end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then pcall(OnUnit, tt) end end)
else
	GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(OnUnit, tt) end)
end

-- Shift pressed or let go while pointing at a mob: redraw it with the whole list (or the short one)
local mf = CreateFrame("Frame")
mf:RegisterEvent("MODIFIER_STATE_CHANGED")
mf:SetScript("OnEvent", function(_, _, key)
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	if not GameTooltip:IsShown() or InCombatLockdown() then return end
	local _, unit = GameTooltip:GetUnit()
	if unit and not Hidden(unit) and unit == "mouseover" and not UnitIsPlayer("mouseover") then GameTooltip:SetUnit("mouseover") end
end)

function PT.ToggleMobDrops()
	local db = PintsTipsDB; if not db then return end
	db.mobDrops = (db.mobDrops == false)
	print("|cffd4a017Pint's|r Tips: recipes and special gear on mob tooltips " .. (db.mobDrops and "on." or "off."))
end
