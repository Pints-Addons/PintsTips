-- Pint's Tips: gathering. Hover a herb or a mineral vein and its tooltip says the skill it needs and yours ("Requires
-- Herbalism 15 - you: 12"), coloured the way the game colours the chance of a skill-up: red - can't yet, orange - sure,
-- yellow - likely, green - now and then, grey - never. A dead creature you could skin says the same for Skinning.
-- Herbs and ore on the minimap are coloured the same way when you hover them.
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
	end
	if GetProfessions and GetProfessionInfo then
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
-- (the minimap writes its tooltip with SetText as you move over the dots)
-- (straight away, not a frame later: the minimap writes it again and again, and each time wipes what was added)
hooksecurefunc(GameTooltip, "SetText", function(tt) done = nil; Check(tt) end)
-- the minimap: hovering tracked herbs or ore lists their names ("Earthroot" / "Briarthorn") - each is coloured for a
-- skill-up with the skill it needs after it: "Earthroot (15)" in orange, "Briarthorn (70)" in red. (WoW Forever hides
-- that text from add-ons: there a colour key is added below it instead - see Key)
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255)) end
local function IsOre(name) return name:find("Vein", 1, true) or name:find("Deposit", 1, true) or name:find("Chunk", 1, true) end
local function MinimapLine(text)
	local out, any = {}, false
	for seg in (text .. "\n"):gmatch("(.-)\n") do
		local plain = seg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
		local icon = plain:match("^%s*(|[TA].-|[ta]%s*)") or ""
		local nm = plain:gsub("^%s*|[TA].-|[ta]", ""):gsub("^%s+", ""):gsub("%s+$", "")
		local need = NODES[nm]
		if need then
			local r, g, b = Band((MySkill(IsOre(nm) and "Mining" or "Herbalism")), need)
			out[#out + 1] = icon .. Hex(r, g, b) .. nm .. " (" .. need .. ")|r"; any = true
		else out[#out + 1] = seg end
	end
	return any and table.concat(out, "\n") or nil
end
-- (WoW Forever hides the minimap tooltip's text, so the herb or ore under the mouse can't be told: instead a colour key
-- is added - each herb (or ore) that matters at your skill, in its skill-up colour, so you can match the name yourself)
local TRACK = { Herbalism = 2383, Mining = 2580 }
-- (is Find Herbs / Find Minerals on? true when the game won't say - then the key shows if you have the profession)
local function Tracking(prof)
	local CM = C_Minimap
	local want = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(TRACK[prof])
	want = want and want.name
	if not (want and CM and CM.GetNumTrackingTypes and CM.GetTrackingInfo) then return true end
	local okN, num = pcall(CM.GetNumTrackingTypes)
	for i = 1, (okN and tonumber(num) or 0) do
		local ok, a1, _, a3 = pcall(CM.GetTrackingInfo, i)
		if ok then
			local name, active
			if type(a1) == "table" then name, active = a1.name, a1.active else name, active = a1, a3 end
			if name and not Secret(name) and name == want then
				if Secret(active) then return true end
				return active and true or false
			end
		end
	end
	return true
end
local SKIP = { ["Incendicite Mineral Vein"] = true, ["Lesser Bloodstone Deposit"] = true, ["Indurium Mineral Vein"] = true, ["Hakkari Thorium Vein"] = true,
	["Small Obsidian Chunk"] = true, ["Large Obsidian Chunk"] = true, ["Dark Iron Deposit"] = true, ["Bloodthistle"] = true }
local function Key(tt, prof)          -- (tt: the list of lines it adds to)
	local you = MySkill(prof)
	if not you then return end
	local list = {}
	for nm, need in pairs(NODES) do
		local ore = IsOre(nm) and true or false
		if ore == (prof == "Mining") and not SKIP[nm] and not nm:find("^Ooze Covered") then list[#list + 1] = { nm, need } end
	end
	table.sort(list, function(x, y) if x[2] ~= y[2] then return x[2] < y[2] end return x[1] < y[1] end)
	local shown, red = {}, 0
	for _, e in ipairs(list) do
		if e[2] > you then red = red + 1; if red <= 1 then shown[#shown + 1] = e end    -- (the next one up, in red)
		elseif you < e[2] + 100 then shown[#shown + 1] = e end                           -- (still gives skill-ups)
	end
	if #shown == 0 then return end
	table.sort(shown, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
	tt[#tt + 1] = { prof .. " " .. you .. ":", 0.7, 0.7, 0.7 }
	for _, e in ipairs(shown) do
		local r, g, b = Band(you, e[2])
		tt[#tt + 1] = { "   " .. e[1] .. " (" .. e[2] .. ")", r, g, b }
	end
end
-- the key sits in a little box of its own just left of the minimap (lines added to the game's tooltip are wiped each
-- time the minimap writes it again); it goes when that tooltip does, or the mouse leaves the minimap
local keyBox
local function ShowKey(tt, lines)
	if not keyBox then
		keyBox = CreateFrame("Frame", "PintsTipsMinimapKey", UIParent, "BackdropTemplate")
		keyBox:SetFrameStrata("TOOLTIP")
		keyBox:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		keyBox:SetBackdropColor(0.05, 0.05, 0.08, 0.92); keyBox:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
		keyBox.fs = {}
		keyBox:SetScript("OnUpdate", function(self)
			local mm = _G.Minimap
			if not (GameTooltip:IsShown() and mm and mm:IsMouseOver()) then self:Hide() end
		end)
	end
	local w = 0
	for i, l in ipairs(lines) do
		local fs = keyBox.fs[i]
		if not fs then fs = keyBox:CreateFontString(nil, "OVERLAY", "GameTooltipText"); keyBox.fs[i] = fs end
		fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 15)
		fs:SetText(l[1]); fs:SetTextColor(l[2], l[3], l[4]); fs:Show()
		w = math.max(w, fs:GetStringWidth() or 0)
	end
	for i = #lines + 1, #keyBox.fs do keyBox.fs[i]:Hide() end
	keyBox:SetSize(w + 20, #lines * 15 + 14)
	-- (a fixed spot just left of the minimap, its top level with the minimap's top)
	keyBox:ClearAllPoints()
	if _G.Minimap then keyBox:SetPoint("TOPRIGHT", _G.Minimap, "TOPLEFT", -14, 0) else keyBox:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 0, 2) end
	keyBox:Show()
end
local function MinimapTip(tt)
	-- (the minimap's own tooltip: the mouse is over the minimap - WoW Forever doesn't always give the minimap as its owner)
	local mm = _G.Minimap
	if not (mm and mm:IsVisible() and mm:IsMouseOver()) then return false end
	if tt.GetItem then local _, link = tt:GetItem(); if link then return false end end
	if tt.GetUnit then local _, u = tt:GetUnit(); if u then return false end end
	local found, hidden = false, false
	for i = 1, tt:NumLines() do
		local fs = _G["GameTooltipTextLeft" .. i]
		local t = fs and fs:GetText()
		if t and Secret(t) then hidden = true end
		if t and not Secret(t) and t ~= fs.ptSet then
			local new = MinimapLine(t)
			if new then fs.ptSet = new; fs:SetText(new); found = true end
		end
	end
	if hidden and not found then
		local lines = {}
		for _, prof in ipairs({ "Herbalism", "Mining" }) do if Tracking(prof) and MySkill(prof) then Key(lines, prof) end end
		if #lines > 0 then ShowKey(tt, lines); return true end
	end
	if found then tt:Show() end
	return found
end
Check = function(tt)
	if done then return end
	local db = PintsTipsDB
	if db and db.gather == false then return end
	if MinimapTip(tt) then done = true; return end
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
