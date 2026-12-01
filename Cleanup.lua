-- Pint's Tips - bag cleanup: a few seconds after you log in, a list of the quest leftovers and lore items in your bags
-- that nothing needs any more (their quests are handed in, or no quest uses them), each with why. Destroy it, Keep it
-- (this time), or Never ask (that item isn't brought up again for this character). /tips cleanup opens it any time.
local PT = PintsTips
local GOLD, GREY, WHITE = "|cffffd100", "|cff888888", "|cffffffff"
local CHAR = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")

local function Ignored()
	local db = PintsTipsDB
	if not db then return {} end
	db.cleanupIgnore = db.cleanupIgnore or {}
	db.cleanupIgnore[CHAR] = db.cleanupIgnore[CHAR] or {}
	return db.cleanupIgnore[CHAR]
end

-- what's in your bags that can go: { id, bag, slot, link, icon, count, why }
local kept = {}            -- Keep: left alone until the next login
local function Find()
	local out, seen = {}, {}
	if not (PT.DeleteVerdict and C_Container) then return out end
	local ign = Ignored()
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local id = info and info.itemID
			if id and not seen[id] and not ign[id] and not kept[id] then
				local ok, kind, why = pcall(PT.DeleteVerdict, id)
				if ok and (kind == "safe" or kind == "lore") then
					seen[id] = true
					local n = 0
					for b2 = 0, 4 do for s2 = 1, (C_Container.GetContainerNumSlots(b2) or 0) do
						local i2 = C_Container.GetContainerItemInfo(b2, s2)
						if i2 and i2.itemID == id then n = n + (i2.stackCount or 1) end
					end end
					out[#out + 1] = { id = id, bag = bag, slot = slot, link = info.hyperlink, icon = info.iconFileID, count = n, why = why }
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------- the window
local win, rows = nil, {}
local ROW_H, W = 40, 560
local Refresh
-- every stack of it in your bags goes (one click; the game asks nothing for items like these)
local function Destroy(e)
	if InCombatLockdown() then print("|cffd4a017Pint's|r Tips: not in a fight.") return end
	local gone = 0
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID == e.id and not info.isLocked then
				ClearCursor()
				C_Container.PickupContainerItem(bag, slot)
				if CursorHasItem() then DeleteCursorItem(); gone = gone + (info.stackCount or 1) end
				ClearCursor()
			end
		end
	end
	if gone > 0 then print(("|cffd4a017Pint's|r Tips: destroyed %s%s."):format(e.link or "it", gone > 1 and (" x" .. gone) or "")) end
	C_Timer.After(0.4, Refresh)
end
local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, win.content)
	r:SetSize(W - 40, ROW_H); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 2, 0)
	r.tipZone = CreateFrame("Frame", nil, r); r.tipZone:SetAllPoints(r.icon)
	r.tipZone:SetScript("OnEnter", function(self) if r.e then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(r.e.link); GameTooltip:Show() end end)
	r.tipZone:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1)
	r.name:SetWidth(250); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
	r.why = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.why:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.why:SetWidth(250); r.why:SetJustifyH("LEFT"); r.why:SetWordWrap(false); r.why:SetTextColor(0.7, 0.7, 0.7)
	local function B(label, w, x, tip)
		local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate"); b:SetSize(w, 22); b:SetPoint("RIGHT", x, 0); b:SetText(label)
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	r.never = B("Never ask", 82, -2, "Keep it, and don't bring this item up again on this character.")
	r.keep = B("Keep", 56, -88, "Keep it for now - it's asked about again next time you log in.")
	r.del = B("Destroy", 70, -148, "Destroy every one of it in your bags. This can't be undone.")
	r.del:SetScript("OnClick", function() if r.e then Destroy(r.e) end end)
	r.keep:SetScript("OnClick", function() if r.e then kept[r.e.id] = true; Refresh() end end)
	r.never:SetScript("OnClick", function() if r.e then Ignored()[r.e.id] = true; Refresh() end end)
	rows[i] = r
	return r
end
local function Build()
	win = CreateFrame("Frame", "PintsTipsCleanup", UIParent, "BasicFrameTemplateWithInset")
	win:SetSize(W, 360); win:SetPoint("CENTER", 0, 60); win:SetFrameStrata("DIALOG")
	win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
	tinsert(UISpecialFrames, "PintsTipsCleanup")
	local t = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); t:SetPoint("TOP", 0, -5); t:SetText("|cffd4a017Pint's|r Tips - bag cleanup")
	win.sub = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); win.sub:SetPoint("TOPLEFT", 14, -30); win.sub:SetWidth(W - 28); win.sub:SetJustifyH("LEFT")
	local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 12, -50); sf:SetPoint("BOTTOMRIGHT", -30, 12)
	win.content = CreateFrame("Frame", nil, sf); win.content:SetSize(W - 40, 1); sf:SetScrollChild(win.content)
end
Refresh = function()
	if not win then return end
	local list = Find()
	for _, r in ipairs(rows) do r:Hide(); r.e = nil end
	for i, e in ipairs(list) do
		local r = Row(i)
		r.e = e
		r.icon:SetTexture(e.icon)
		r.name:SetText((e.link or "?") .. (e.count > 1 and (WHITE .. " x" .. e.count .. "|r") or ""))
		r.why:SetText("Not needed: " .. (e.why or "?"))
		r:Show()
	end
	win.content:SetHeight(math.max(1, #list * ROW_H))
	win.sub:SetText(#list > 0 and ("%d item%s in your bags nothing needs any more."):format(#list, #list == 1 and "" or "s")
		or "Nothing to clear out - your bags only hold what you still need.")
	if #list == 0 and win.auto then win:Hide() end
	return #list
end
function PT.Cleanup(auto)
	if not win then Build() end
	win.auto = auto
	local n = Refresh()
	if auto and n == 0 then return end
	win:Show()
end

-- a few seconds after logging in (not after a /reload or a loading screen)
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, _, login)
	if not login then return end
	if PintsTipsDB and PintsTipsDB.cleanupOnLogin == false then return end
	C_Timer.After(8, function() if not InCombatLockdown() then pcall(PT.Cleanup, true) end end)
end)
-- bag changes while it's open: keep the list current
local b = CreateFrame("Frame")
b:RegisterEvent("BAG_UPDATE_DELAYED")
b:SetScript("OnEvent", function() if win and win:IsShown() then Refresh() end end)
