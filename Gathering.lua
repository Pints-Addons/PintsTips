-- Pint's Tips: gathering. Hover a herb or a mineral vein and its tooltip says the skill it needs and yours ("Requires
-- Herbalism 15 - you: 12"), coloured the way the game colours the chance of a skill-up: red - can't yet, orange - sure,
-- yellow - likely, green - now and then, grey - never. A dead creature you could skin says the same for Skinning.
local ADDON, NS = ...
local NODES = {
	-- herbs
	["Peacebloom"] = 1, ["Silverleaf"] = 1, ["Bloodthistle"] = 1, ["Earthroot"] = 15, ["Mageroyal"] = 50, ["Briarthorn"] = 70,
	["Stranglekelp"] = 85, ["Bruiseweed"] = 100, ["Wild Steelbloom"] = 115, ["Grave Moss"] = 120, ["Kingsblood"] = 125,
	["Liferoot"] = 150, ["Fadeleaf"] = 160, ["Goldthorn"] = 170, ["Khadgar's Whisker"] = 185, ["Wintersbite"] = 195,
	["Firebloom"] = 205, ["Purple Lotus"] = 210, ["Arthas' Tears"] = 220, ["Sungrass"] = 230, ["Blindweed"] = 235,
	["Ghost Mushroom"] = 245, ["Gromsblood"] = 250, ["Golden Sansam"] = 260, ["Dreamfoil"] = 270, ["Mountain Silversage"] = 280,
	["Plaguebloom"] = 285, ["Icecap"] = 290, ["Black Lotus"] = 300,
	-- ore
	["Copper Vein"] = 1, ["Tin Vein"] = 65, ["Incendicite Mineral Vein"] = 65, ["Silver Vein"] = 75, ["Ooze Covered Silver Vein"] = 75,
	["Lesser Bloodstone Deposit"] = 75, ["Iron Deposit"] = 125, ["Indurium Mineral Vein"] = 150, ["Gold Vein"] = 155,
	["Ooze Covered Gold Vein"] = 155, ["Mithril Deposit"] = 175, ["Ooze Covered Mithril Deposit"] = 175, ["Truesilver Deposit"] = 230,
	["Ooze Covered Truesilver Deposit"] = 230, ["Dark Iron Deposit"] = 230, ["Small Thorium Vein"] = 245,
	["Ooze Covered Thorium Vein"] = 245, ["Rich Thorium Vein"] = 275, ["Ooze Covered Rich Thorium Vein"] = 275,
	["Hakkari Thorium Vein"] = 275, ["Small Obsidian Chunk"] = 305, ["Large Obsidian Chunk"] = 305,
}
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) end
-- your skill in a gathering profession (nil: you don't have it)
local function MySkill(prof)
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
			if not header and name == prof then return rank, max end
		end
	elseif GetProfessions and GetProfessionInfo then
		for _, ix in pairs({ GetProfessions() }) do
			local ok, name, _, rank, max = pcall(GetProfessionInfo, ix)
			if ok and name == prof then return rank, max end
		end
	end
end
-- the skill-up colour: red can't, orange always, yellow +25, green +50, grey +100
local function Band(you, need)
	if not you or you < need then return 1, 0.13, 0.13, "too low" end
	if you < need + 25 then return 1, 0.5, 0.25, "skill-up sure" end
	if you < need + 50 then return 1, 1, 0, "skill-up likely" end
	if you < need + 100 then return 0.25, 0.75, 0.25, "skill-up now and then" end
	return 0.6, 0.6, 0.6, "no more skill-ups"
end
local function Add(tt, prof, need)
	local you, max = MySkill(prof)
	local r, g, b, note = Band(you, need)
	local yours = you and ("you: " .. you .. (max and ("/" .. max) or "")) or ("you don't have " .. prof)
	tt:AddLine(("Requires %s %d - %s"):format(prof, need, yours), r, g, b)
	if you and you >= need then tt:AddLine("   " .. note, r, g, b) end
	tt:Show()
end

-- herbs and veins: the world-object tooltip ("Earthroot" / "Herbalism")
-- (the game rewrites a world object's tooltip every so often - clearing it and filling it again without showing it anew -
-- so the line is put back each time it's filled, not only when the tooltip first shows)
local done
local Check
GameTooltip:HookScript("OnTooltipCleared", function() done = nil; C_Timer.After(0, function() if GameTooltip:IsShown() then Check(GameTooltip) end end) end)
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipDataProcessor.AllTypes then
	TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, function(tt) if tt == GameTooltip then C_Timer.After(0, function() if tt:IsShown() then Check(tt) end end) end end)
end
GameTooltip:HookScript("OnShow", function(tt) Check(tt) end)
Check = function(tt)
	if done then return end
	local db = PintsTipsDB
	if db and db.gather == false then return end
	-- only a world object's tooltip: name, then the profession it takes - never an item (a Dreamfoil herb in your bags
	-- has the node's name too) or a creature
	if tt.GetItem then local _, link = tt:GetItem(); if link then return end end
	if tt.GetUnit then local _, u = tt:GetUnit(); if u then return end end
	if tt:NumLines() > 4 then return end
	local l1, l2 = _G.GameTooltipTextLeft1, _G.GameTooltipTextLeft2
	local name = l1 and l1:GetText()
	if not name or Secret(name) then return end
	local what = l2 and l2:GetText()
	if not what or Secret(what) then return end
	local prof = (what == "Herbalism" or what == "Mining") and what
	if not prof then return end
	local need = NODES[name]
	done = true
	if need then Add(tt, prof, need)
	else
		-- a node WoW Forever added: no requirement known here, but your skill still helps
		local you, max = MySkill(prof)
		tt:AddLine(prof .. " - " .. (you and ("you: " .. you .. (max and ("/" .. max) or "")) or ("you don't have " .. prof)), 0.7, 0.7, 0.7)
		tt:Show()
	end
end

-- skinning: a corpse the game marks Skinnable (classic rule: up to level 10 skill 1; to 20, (level - 10) x 10; after, level x 5)
local function SkinTip(tt)
	local db = PintsTipsDB
	if db and db.gather == false then return end
	local _, unit = tt:GetUnit()
	if not unit or Secret(unit) then return end
	local dead, player, lv = UnitIsDead(unit), UnitIsPlayer(unit), UnitLevel(unit)
	if Secret(dead) or Secret(player) or Secret(lv) or not dead or player or not lv or lv < 1 then return end
	if not MySkill("Skinning") then return end
	-- only a corpse the game itself marks "Skinnable" in its tooltip (plenty of beasts - most spiders - have nothing)
	local mark = {}
	for _, k in ipairs({ "UNIT_SKINNABLE_LEATHER", "UNIT_SKINNABLE_HERB", "UNIT_SKINNABLE_ROCK", "UNIT_SKINNABLE_BOLTS" }) do
		if type(_G[k]) == "string" then mark[_G[k]] = true end
	end
	mark["Skinnable"] = true
	local found = false
	for i = 2, tt:NumLines() do
		local fs = _G["GameTooltipTextLeft" .. i]
		local t = fs and fs:GetText()
		if t and not Secret(t) and mark[t] then found = true; break end
	end
	if not found then return end
	local need = (lv <= 10 and 1) or (lv <= 20 and (lv - 10) * 10) or lv * 5
	Add(tt, "Skinning", need)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then C_Timer.After(0, function() if tt:IsShown() and not tt.ptSkin then tt.ptSkin = true; pcall(SkinTip, tt) end end) end end)
	GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.ptSkin = nil end)
else
	GameTooltip:HookScript("OnTooltipSetUnit", function(tt) C_Timer.After(0, function() if tt:IsShown() and not tt.ptSkin then tt.ptSkin = true; pcall(SkinTip, tt) end end) end)
	GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.ptSkin = nil end)
end
