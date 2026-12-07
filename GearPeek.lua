-- Pint's Tips: hold Ctrl over a player to see the gear they're wearing beside the tooltip (Shift shows their talents).
-- It uses the same inspect Pint's Tips already does for GearScore, so it has the same limits: within about 28 yards,
-- you out of combat. Once read, their gear stays available for a couple of minutes.
-- /tips gear turns it off or on.
local PT = _G.PintsTips
if not PT then return end

local ROW_H, ICON, COL_W, PAD = 22, 20, 250, 10
-- the paper doll's two columns, then the weapons along the bottom
local LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }
local RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local BOTTOM = { 16, 17, 18 }
local SLOTNAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs",
	[8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [15] = "Back",
	[16] = "Main hand", [17] = "Off hand", [18] = "Ranged", [19] = "Tabard" }
-- slots an enchant is expected in: an empty one is flagged
local ENCHANTABLE = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }

local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function ItemLevel(link)
	local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
	if f then local ok, l = pcall(f, link); if ok and type(l) == "number" and not Secret(l) and l > 0 then return l end end
	local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if gi then local ok, _, _, _, l = pcall(gi, link); if ok and type(l) == "number" and not Secret(l) then return l end end
end
local function ItemIcon(link)
	local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local id = tonumber(link:match("item:(%d+)"))
	if f and id then local ok, ic = pcall(f, id); if ok and not Secret(ic) then return ic end end
end
local function Enchanted(link)
	local e = link:match("item:%d+:(%d*)")
	return e and e ~= "" and e ~= "0"
end

local win
local function Row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, win); r:SetSize(COL_W, ROW_H)
	r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(ICON, ICON); r.icon:SetPoint("LEFT"); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.ilvl = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.ilvl:SetPoint("LEFT", r.icon, "RIGHT", 4, 0); r.ilvl:SetWidth(24); r.ilvl:SetJustifyH("RIGHT")
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 33, 2)
	r.name:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
	r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
	r.sub:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
	win.rows[i] = r
	return r
end
local function Build()
	win = CreateFrame("Frame", "PintsTipsGearPeek", UIParent, "BackdropTemplate")
	win:SetFrameStrata("TOOLTIP"); win:SetClampedToScreen(true)
	win:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
	win:SetBackdropColor(0.05, 0.05, 0.08, 0.95); win:SetBackdropBorderColor(0.8, 0.65, 0.2, 1)
	win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal"); win.title:SetPoint("TOPLEFT", PAD + 2, -PAD)
	win.msg = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); win.msg:SetPoint("CENTER", 0, -8)
	win.rows = {}
	win:Hide()
end
local function ClassHex(cls)
	local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
	return c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffffff"
end

local function Show(tt, name, cls, links, note)
	if not win then Build() end
	local used = 0
	if links then
		win.msg:SetText("")
		local sum, n, noEnch = 0, 0, 0
		local function Put(slot, x, y)
			used = used + 1
			local r = Row(used)
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", win, "TOPLEFT", x, y)
			local link = links[slot]
			if link and not Secret(link) then
				local lvl = ItemLevel(link)
				if lvl and slot ~= 4 and slot ~= 19 then sum, n = sum + lvl, n + 1 end
				r.icon:SetTexture(ItemIcon(link) or "Interface\\Icons\\INV_Misc_QuestionMark"); r.icon:SetDesaturated(false)
				r.ilvl:SetText(lvl and tostring(lvl) or "")
				r.name:SetText((link:gsub("[%[%]]", "")))
				if ENCHANTABLE[slot] and not Enchanted(link) then r.sub:SetText(SLOTNAME[slot] .. "  |cffff5050no enchant|r"); noEnch = noEnch + 1
				else r.sub:SetText(SLOTNAME[slot]) end
			else
				r.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot"); r.icon:SetDesaturated(true)
				r.ilvl:SetText(""); r.name:SetText("|cff606060" .. SLOTNAME[slot] .. "|r"); r.sub:SetText("|cff606060empty|r")
			end
			r:Show()
		end
		local top = -PAD - 22
		for k, s in ipairs(LEFT) do Put(s, PAD, top - (k - 1) * (ROW_H + 6)) end
		for k, s in ipairs(RIGHT) do Put(s, PAD + COL_W + 10, top - (k - 1) * (ROW_H + 6)) end
		local by = top - #LEFT * (ROW_H + 6) - 6
		for k, s in ipairs(BOTTOM) do Put(s, PAD + (k - 1) * ((COL_W * 2 + 10) / 3), by) end
		for k = #LEFT * 2 + 1, used do win.rows[k]:SetWidth((COL_W * 2 + 10) / 3 - 6) end
		for k = 1, #LEFT * 2 do win.rows[k]:SetWidth(COL_W) end
		local extra = n > 0 and ("  |cffffffffavg iLvl %.1f|r"):format(sum / n) or ""
		if noEnch > 0 then extra = extra .. ("  |cffff5050%d unenchanted|r"):format(noEnch) end
		win.title:SetText(ClassHex(cls) .. (name or "?") .. "|r  |cffd4a017gear|r" .. extra)
		win:SetSize(PAD * 2 + COL_W * 2 + 10, PAD * 2 + 22 + (#LEFT + 1) * (ROW_H + 6) + 6)
	else
		win.title:SetText(ClassHex(cls) .. (name or "?") .. "|r  |cffd4a017gear|r")
		win:SetSize(PAD * 2 + COL_W * 2 + 10, 90)
		win.msg:SetText(note or "")
	end
	for i = used + 1, #win.rows do win.rows[i]:Hide() end
	win:ClearAllPoints()
	local right = (tt:GetRight() or 0) + win:GetWidth() < (UIParent:GetRight() or 0)
	if right then win:SetPoint("TOPLEFT", tt, "TOPRIGHT", 2, 0) else win:SetPoint("TOPRIGHT", tt, "TOPLEFT", -2, 0) end
	win:Show()
end

local function Hide() if win then win:Hide() end end
function PT.GearPeek(tt, unit)
	local db = PT.db
	if not db or db.gearPeek == false or tt ~= GameTooltip then return Hide() end
	if InCombatLockdown() then return Hide() end
	-- (not while your group is fighting, nor over Pint's Heals' bars - Ctrl-click casts there)
	if PT.PartyFighting() then return Hide() end
	local own = tt.GetOwner and tt:GetOwner()
	if own and own.GetName and (own:GetName() or ""):find("^PintsHeals") then return Hide() end
	if not IsControlKeyDown() or IsShiftKeyDown() or not unit or not UnitIsPlayer(unit) then return Hide() end
	local name, cls = PT.Known(UnitName(unit)), PT.Known(select(2, UnitClass(unit)))
	if PT.Known(UnitIsUnit(unit, "player")) then
		local links = {}
		for s = 1, 19 do links[s] = GetInventoryItemLink("player", s) end
		return Show(tt, name, cls, links)
	end
	local guid = PT.SafeGUID(unit)
	local c = guid and PT.cache[guid]
	if c and c.links and next(c.links) then
		Show(tt, name, cls, c.links)
		if c.missing and c.missing > 0 then PT.TryInspect(unit); PT.PeekRetry("gear", function() PT.GearPeek(GameTooltip, "mouseover") end) end
		return
	end
	local why
	if not CanInspect(unit) then why = "The game won't let you inspect them."
	elseif CheckInteractDistance and not PT.Secret and not CheckInteractDistance(unit, 1) then why = "Too far away - get within about 28 yards."
	else why = "Reading..."; PT.TryInspect(unit) end
	Show(tt, name, cls, nil, why)
	PT.PeekRetry("gear", function() PT.GearPeek(GameTooltip, "mouseover") end)
end

-- pressing or letting go of Ctrl (or Shift, which switches to the talents) while the tooltip is up
local ev = CreateFrame("Frame")
ev:RegisterEvent("MODIFIER_STATE_CHANGED"); ev:RegisterEvent("PLAYER_REGEN_DISABLED"); ev:RegisterEvent("INSPECT_READY")
ev:SetScript("OnEvent", function(_, e, key)
	if e == "PLAYER_REGEN_DISABLED" then Hide(); return end
	if e == "MODIFIER_STATE_CHANGED" and not (key == "LCTRL" or key == "RCTRL" or key == "LSHIFT" or key == "RSHIFT") then return end
	if e == "INSPECT_READY" then
		if not (win and win:IsShown()) then return end
		-- the links come in over the next moment: draw again once they're there
		C_Timer.After(0.6, function() if GameTooltip:IsShown() and UnitExists("mouseover") then PT.GearPeek(GameTooltip, "mouseover") end end)
		C_Timer.After(1.7, function() if GameTooltip:IsShown() and UnitExists("mouseover") then PT.GearPeek(GameTooltip, "mouseover") end end)
		return
	end
	if GameTooltip:IsShown() and UnitExists("mouseover") then PT.GearPeek(GameTooltip, "mouseover") else Hide() end
end)
GameTooltip:HookScript("OnHide", Hide)

function PT.ToggleGearPeek()
	local db = PT.db; if not db then return end
	db.gearPeek = db.gearPeek == false
	print("|cffd4a017Pint's|r Tips: Ctrl over a player to see their gear " .. (db.gearPeek and "on." or "off."))
end
