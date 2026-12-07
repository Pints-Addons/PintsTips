-- Pint's Tips: your pet levels up, or its loyalty grows - a big announcement across the middle of the screen with the
-- level-up fanfare, like your own level-up. /tips petlevel turns it off or on.
local PT = PintsTips
local function Hidden(v) return type(issecretvalue) == "function" and issecretvalue(v) end

-- Pet tracker window (minimap button, hunters only): level and experience, loyalty, happiness and training points.
-- Left-click the button: the window. Right-click: the announcements on or off. /tips pet opens it too.

-- the splash: two lines, gold and white, fading in and out
local splash
local function Splash(line1, line2, quiet)
	if not splash then
		splash = CreateFrame("Frame", "PintsTipsPetSplash", UIParent)
		splash:SetSize(900, 120); splash:SetPoint("TOP", UIParent, "TOP", 0, -170)
		splash:SetFrameStrata("HIGH"); splash:EnableMouse(false); splash:Hide()
		splash.glow = splash:CreateTexture(nil, "BACKGROUND")
		splash.glow:SetPoint("CENTER", 0, 4); splash.glow:SetSize(700, 96)
		splash.glow:SetColorTexture(0, 0, 0, 0.45)
		splash.line = splash:CreateTexture(nil, "ARTWORK"); splash.line:SetColorTexture(1, 0.82, 0.1, 0.8)
		splash.line:SetSize(520, 2); splash.line:SetPoint("BOTTOM", splash.glow, "BOTTOM", 0, 6)
		splash.t1 = splash:CreateFontString(nil, "OVERLAY")
		splash.t1:SetFont(STANDARD_TEXT_FONT, 34, "THICKOUTLINE"); splash.t1:SetPoint("TOP", 0, -14)
		splash.t1:SetTextColor(1, 0.82, 0.1)
		splash.t2 = splash:CreateFontString(nil, "OVERLAY")
		splash.t2:SetFont(STANDARD_TEXT_FONT, 20, "OUTLINE"); splash.t2:SetPoint("TOP", splash.t1, "BOTTOM", 0, -8)
		splash.t2:SetTextColor(1, 1, 1)
		splash:SetScript("OnUpdate", function(self, el)
			self.age = (self.age or 0) + el
			local a = self.age
			if a < 0.4 then self:SetAlpha(a / 0.4)
			elseif a < 4.0 then self:SetAlpha(1)
			elseif a < 5.5 then self:SetAlpha(1 - (a - 4.0) / 1.5)
			else self:Hide() end
		end)
	end
	-- (your own level-up sits lower: the game's own "Level 8" banner is up there at the same time)
	splash:ClearAllPoints(); splash:SetPoint("TOP", UIParent, "TOP", 0, quiet and -300 or -170)
	splash.t1:SetText(line1); splash.t2:SetText(line2 or "")
	splash.age = 0; splash:SetAlpha(0); splash:Show()
	pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_LEVELUP) or 888, "Master")
	-- (quiet: your own level-up - the game already says it in chat)
	if quiet then return end
	print("|cffd4a017Pint's|r Tips: " .. line1 .. (line2 and line2 ~= "" and (" - " .. line2) or ""))
end
PT.PetSplash = Splash

-- what we last saw of the pet: its name, level and loyalty level
local last = {}
-- loyalty: the game's GetPetLoyalty ("Loyalty Level 3 (Submissive)" in Classic); on WoW Forever it can come back as just
-- the name or not at all, so the rank name alone counts too, and failing that the pet tab of the character window
local RANKS = { "Rebellious", "Unruly", "Submissive", "Dependable", "Faithful", "Best Friend" }
local function FromText(txt)
	if type(txt) ~= "string" or Hidden(txt) or txt == "" then return nil end
	local n, nm = tonumber(txt:match("(%d+)")), txt:match("%((.-)%)")
	for i, r in ipairs(RANKS) do if txt:find(r, 1, true) then return i, r end end
	if n and txt:lower():find("loyal") then return n, nm end
end
-- WoW Forever keeps the pet calls under C_PetInfo; Classic has them as plain globals
local function PetCall(name)
	local fn = _G[name] or (C_PetInfo and C_PetInfo[name])
	if not fn then return end
	local function pack(...) return select("#", ...), { ... } end
	local n, r = pack(pcall(fn))
	if not r[1] then return end
	for i = 2, n do if Hidden(r[i]) then r[i] = nil end end
	return unpack(r, 2, n)
end
PT.PetCall = PetCall
local seenLoy   -- (last rank read from the pet tab, for when the call gives nothing)
-- WoW Forever has no GetPetLoyalty: look for the rank on the character window instead (any text under it that names a
-- loyalty rank), and in the pet frame's tooltip-less texts
local function ScanFrame(f, depth, out)
	if not f or depth > 12 or (f.IsForbidden and f:IsForbidden()) then return end
	if f.GetRegions then
		for _, rg in ipairs({ f:GetRegions() }) do
			if rg.GetText and rg.IsVisible and rg:IsVisible() then
				local t = rg:GetText()
				if type(t) == "string" and not Hidden(t) then
					local n, r = FromText(t)
					if n then out[#out + 1] = { n, r, t, rg:GetName() or (f:GetName() or "?") .. ".region" } end
				end
			end
		end
	end
	if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do ScanFrame(c, depth + 1, out) end end
end
local function FromPetTab()
	local out = {}
	for _, nm in ipairs({ "CharacterFrame", "PetPaperDollFrame", "PetFrame" }) do
		local f = _G[nm]
		if f and f.IsVisible and f:IsVisible() then pcall(ScanFrame, f, 0, out) end
	end
	if out[1] then return out[1][1], out[1][2], out end
end
local function Loyalty()
	do
		local a, b = PetCall("GetPetLoyalty")
		local n, r = FromText(a)
		if not n and type(a) == "number" and RANKS[a] then n, r = a, RANKS[a] end
		if not n then n, r = FromText(b) end
		if not n and type(b) == "number" and RANKS[b] then n, r = b, RANKS[b] end
		if n then seenLoy = { n, r or RANKS[n] }; return n, r or RANKS[n] end
	end
	local n, r = FromPetTab()
	if n then seenLoy = { n, r }; return n, r end
	if seenLoy then return seenLoy[1], seenLoy[2] end
	return nil, nil
end
PT.PetLoyalty = Loyalty
-- the game's own "loyalty" message in chat (a rank named in a system message about loyalty) counts too
local cf = CreateFrame("Frame")
cf:RegisterEvent("CHAT_MSG_SYSTEM")
cf:SetScript("OnEvent", function(_, _, msg)
	if type(msg) ~= "string" or Hidden(msg) or not msg:lower():find("loyal") then return end
	local n, r = FromText(msg)
	if n then seenLoy = { n, r } end
end)
-- /tips petdebug: what the game hands back for each pet call (to see what WoW Forever gives)
function PT.PetDebug()
	local function show(name)
		local fn = _G[name] or (C_PetInfo and C_PetInfo[name])
		if not fn then print("  " .. name .. ": (no such call)"); return end
		local r = { pcall(fn) }
		local out = {}
		for i = 2, #r do local v = r[i]; out[#out + 1] = Hidden(v) and "<secret>" or tostring(v) end
		print("  " .. name .. ": " .. (r[1] and (#out > 0 and table.concat(out, ", ") or "(nothing)") or ("error " .. tostring(r[2]))))
	end
	print("|cffd4a017Pint's|r Tips: pet calls -")
	for _, n in ipairs({ "GetPetLoyalty", "GetPetHappiness", "GetPetTrainingPoints", "GetPetExperience", "GetPetFoodTypes" }) do show(n) end
	local n, r, all = FromPetTab()
	print("  pet tab: " .. (n and (n .. " " .. tostring(r)) or "(nothing found - open the character window's pet tab and try again)"))
	for _, e in ipairs(all or {}) do print("    " .. e[4] .. ": " .. e[3]) end
	-- any call or namespace whose name mentions loyalty, happiness or training points
	local hits = {}
	local function look(name, v, prefix)
		local l = name:lower()
		if l:find("loyal") or l:find("happi") or l:find("trainingpoint") or (l:find("pet") and l:find("exp")) then hits[#hits + 1] = prefix .. name .. " (" .. type(v) .. ")" end
	end
	for k, v in pairs(_G) do
		if type(k) == "string" then
			if type(v) == "function" then look(k, v, "") end
			if k:match("^C_") and type(v) == "table" then for k2, v2 in pairs(v) do if type(k2) == "string" then look(k2, v2, k .. ".") end end end
		end
	end
	table.sort(hits)
	print("  calls found: " .. (#hits > 0 and table.concat(hits, ", ") or "(none)"))
	-- any visible text on screen naming a loyalty rank
	local seen, f = {}, EnumerateFrames()
	while f do
		if not (f.IsForbidden and f:IsForbidden()) and f.IsVisible and f:IsVisible() and f.GetRegions then
			for _, rg in ipairs({ f:GetRegions() }) do
				if rg.GetText then
					local t = rg:GetText()
					if type(t) == "string" and not Hidden(t) and (t:find("Loyal") or FromText(t)) and not seen[t] then
						seen[t] = true; print("    text: " .. (f:GetName() or "?") .. ": " .. t)
					end
				end
			end
		end
		f = EnumerateFrames(f)
	end
end
local function Check(fromEvent)
	local db = PintsTipsDB
	if not UnitExists("pet") then return end
	local name, lvl = UnitName("pet"), UnitLevel("pet")
	if not name or Hidden(name) or Hidden(lvl) or not lvl or lvl <= 0 then return end
	local loy, loyName = Loyalty()
	local was = last[name]
	last[name] = { lvl = lvl, loy = loy or (was and was.loy) }
	if not was or not fromEvent or (db and db.petLevel == false) then return end
	-- (hunters only: a warlock's demon or a mage's elemental just levels with you - nothing to announce)
	if select(2, UnitClass("player")) ~= "HUNTER" then return end
	if lvl > (was.lvl or lvl) then
		Splash(("%s reached level %d!"):format(name, lvl), loy and ("Loyalty level " .. loy .. (loyName and (" - " .. loyName) or "")) or nil)
	elseif loy and was.loy and loy > was.loy then
		Splash(("%s's loyalty grew!"):format(name), ("Loyalty level %d%s"):format(loy, loyName and (" - " .. loyName) or ""))
	end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "UNIT_PET", "UNIT_LEVEL", "PET_UI_UPDATE", "UNIT_HAPPINESS", "PET_BAR_UPDATE", "UNIT_PET_EXPERIENCE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e, unit)
	if e == "UNIT_PET" then
		-- (a pet called or dismissed: just note where it stands, no announcement)
		C_Timer.After(1, function() pcall(Check, false) end)
		return
	end
	if e == "PLAYER_LOGIN" then C_Timer.After(3, function() pcall(Check, false) end); return end
	if (e == "UNIT_LEVEL" or e == "UNIT_HAPPINESS" or e == "UNIT_PET_EXPERIENCE") and unit ~= "pet" then return end
	-- (the game updates the pet's level and loyalty a moment after the event)
	C_Timer.After(0.3, function() pcall(Check, true) end)
end)

-- your own level-up: the same banner - "Rain Mon reached level 8!", what you gained under it, in your class colour
-- /tips levelup turns it off or on
local lv = CreateFrame("Frame")
lv:RegisterEvent("PLAYER_LEVEL_UP")
lv:SetScript("OnEvent", function(_, _, level, hp, power)
	local db = PintsTipsDB
	if db and db.levelBanner == false then return end
	level = tonumber(level); if not level then return end
	local name = UnitName("player") or "You"
	local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[select(2, UnitClass("player")) or ""]
	if cc then name = ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, name) end
	local gains = {}
	hp, power = tonumber(hp), tonumber(power)
	if hp and hp > 0 then gains[#gains + 1] = "+" .. hp .. " health" end
	if power and power > 0 then
		local _, ptoken = UnitPowerType("player")
		gains[#gains + 1] = "+" .. power .. " " .. ((ptoken == "MANA" and "mana") or (ptoken == "RAGE" and "rage") or (ptoken == "ENERGY" and "energy") or "power")
	end
	if level >= 10 then gains[#gains + 1] = "a new talent point" end
	if level >= (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60) then gains = { "The top - well done!" } end
	Splash(name .. " reached level " .. level .. "!", table.concat(gains, ", "), true)
end)
function PT.ToggleLevelBanner()
	local db = PintsTipsDB; if not db then return end
	db.levelBanner = (db.levelBanner == false)
	print("|cffd4a017Pint's|r Tips: level-up banner " .. (db.levelBanner and "on." or "off."))
	if db.levelBanner then Splash((UnitName("player") or "You") .. " reached level 42!", "+31 health, +40 mana, a new talent point (how it looks)", true) end
end

function PT.TogglePetLevel()
	local db = PintsTipsDB; if not db then return end
	db.petLevel = (db.petLevel == false)
	print("|cffd4a017Pint's|r Tips: pet level and loyalty announcements " .. (db.petLevel and "on." or "off."))
	if db.petLevel then Splash("Your pet reached level 31!", "Loyalty level 4 - (how it looks)") end
end

---------------------------------------------------------------- loyalty pace
-- The game doesn't say how far a pet is from its next loyalty rank (it grows with feeding and with kills - pet
-- experience). So we keep count ourselves: minutes out and pet experience gained since the last rise, and when it
-- rises, how much the step took - the next step is estimated from the last one.
-- PintsTipsDB.petLoy["Name-Realm"][petName] = { loy = n, xp = gained, min = minutes, prev = { xp, min, from } }
local function LoyStore()
	local db = PintsTipsDB; if not db then return end
	local name = UnitName("pet")
	if not name or Hidden(name) then return end
	db.petLoy = db.petLoy or {}
	local me = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	db.petLoy[me] = db.petLoy[me] or {}
	local t = db.petLoy[me][name]
	if not t then t = { xp = 0, min = 0 }; db.petLoy[me][name] = t end
	return t
end
local xpSeen   -- { lvl, cur, max } last read
local function LoyTick(minutes)
	if not UnitExists("pet") then xpSeen = nil; return end
	local t = LoyStore(); if not t then return end
	-- experience gained since the last look (across a pet level-up too)
	local lvl = UnitLevel("pet")
	local cur, max = PetCall("GetPetExperience")
	if type(cur) == "number" and type(max) == "number" and not Hidden(lvl) then
		if xpSeen and xpSeen.name == UnitName("pet") then
			local d = 0
			if lvl == xpSeen.lvl then d = cur - xpSeen.cur
			elseif lvl == xpSeen.lvl + 1 then d = (xpSeen.max - xpSeen.cur) + cur end
			if d > 0 then t.xp = t.xp + d end
		end
		xpSeen = { name = UnitName("pet"), lvl = lvl, cur = cur, max = max }
	end
	if minutes then t.min = t.min + minutes end
	-- loyalty: a rise closes the step
	local loy = Loyalty()
	if loy then
		if t.loy and loy > t.loy then
			t.prev = { t.xp, t.min, t.loy }
			t.xp, t.min = 0, 0
		end
		t.loy = loy
	end
end
PT.PetLoyTick = LoyTick
local function PaceText()
	local t = LoyStore(); if not t then return "" end
	if t.loy and t.loy >= 6 then return "|cff40ff40Best Friend - as loyal as it gets|r" end
	local since = ("Since the last rise: %d min out, %s pet XP"):format(math.floor(t.min), BreakUpLargeNumbers and BreakUpLargeNumbers(t.xp) or t.xp)
	if not t.prev then return since .. "\n|cff888888The next rise sets the pace for the one after.|r" end
	local px, pm = t.prev[1], t.prev[2]
	local fx = px > 0 and t.xp / px or 0
	local fm = pm > 0 and t.min / pm or 0
	local f = math.max(fx, fm)
	local pct = math.min(99, math.floor(f * 100 + 0.5))
	local left = ""
	if fm > 0 and fm < 1 and pm > 0 then left = (" - about %d min to go"):format(math.max(1, math.floor(pm - t.min + 0.5))) end
	return since .. ("\nLast rise took %d min, %s XP - about %d%% there%s"):format(math.floor(pm + 0.5), BreakUpLargeNumbers and BreakUpLargeNumbers(px) or px, pct, left)
end

---------------------------------------------------------------- the pet tracker window
local HAPPY = { "Unhappy", "Content", "Happy" }
local HCOL = { { 1, 0.25, 0.25 }, { 1, 0.82, 0 }, { 0.3, 1, 0.3 } }
local win
local function Safe(fn, ...) if not fn then return end local r = { pcall(fn, ...) }; if not r[1] then return end; return select(2, unpack(r)) end
local function Fill()
	if not win or not win:IsShown() then return end
	if not UnitExists("pet") then
		win.name:SetText("No pet out"); win.lvl:SetText(""); win.xp:SetValue(0); win.xpt:SetText("")
		win.loy:SetText(""); win.hap:SetText(""); win.tp:SetText(""); if win.pace then win.pace:SetText("") end; return
	end
	local name, lvl = UnitName("pet"), UnitLevel("pet")
	if Hidden(name) or Hidden(lvl) then win.name:SetText("Your pet"); win.lvl:SetText(""); return end
	win.name:SetText(name or "Your pet"); win.lvl:SetText("Level " .. (lvl or "?"))
	local cur, max = PetCall("GetPetExperience")
	if cur and max and not Hidden(cur) and not Hidden(max) and max > 0 then
		win.xp:SetMinMaxValues(0, max); win.xp:SetValue(cur)
		win.xpt:SetText(("%d / %d  (%d%%)"):format(cur, max, cur / max * 100))
	else win.xp:SetMinMaxValues(0, 1); win.xp:SetValue(0); win.xpt:SetText(lvl and UnitLevel("player") and lvl >= UnitLevel("player") and "Same level as you - no more experience" or "") end
	local loy, loyName = Loyalty()
	win.loy:SetText(loy and ("Loyalty " .. loy .. "/6" .. (loyName and (" - " .. loyName) or "")) or "|cff888888Loyalty: open the pet tab (C) once|r")
	local h = PetCall("GetPetHappiness")
	if type(h) == "string" then for i, nm in ipairs(HAPPY) do if h:find(nm) then h = i end end end
	if type(h) == "number" and HAPPY[h] then local c = HCOL[h]; win.hap:SetText(HAPPY[h]); win.hap:SetTextColor(c[1], c[2], c[3])
	else win.hap:SetText("") end
	local tp, used = PetCall("GetPetTrainingPoints")
	-- (the game gives the total and the spent points: free = total - spent)
	if type(tp) == "number" then
		if type(used) == "number" then win.tp:SetText(("Training points: %d free (%d of %d spent)"):format(tp - used, used, tp))
		else win.tp:SetText(("Training points: %d"):format(tp)) end
	else win.tp:SetText("") end
	win.pace:SetText(PaceText())
end
local function Build()
	local db = PintsTipsDB
	win = CreateFrame("Frame", "PintsTipsPetWindow", UIParent, "BackdropTemplate")
	win:SetSize(270, 158); win:SetFrameStrata("MEDIUM"); win:SetClampedToScreen(true)
	win:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	win:SetBackdropColor(0.05, 0.05, 0.08, 0.92); win:SetBackdropBorderColor(0.83, 0.63, 0.09)
	local pos = db and db.petWinPos
	if pos then win:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else win:SetPoint("CENTER", 0, 120) end
	win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing()
		local p, _, _, x, y = self:GetPoint(); if PintsTipsDB then PintsTipsDB.petWinPos = { p, x, y } end end)
	local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); title:SetPoint("TOPLEFT", 10, -8); title:SetText("|cffd4a017Pint's|r Pet")
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton"); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -2, -2)
	win.name = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); win.name:SetPoint("TOPLEFT", 10, -24)
	win.lvl = win:CreateFontString(nil, "OVERLAY", "GameFontNormal"); win.lvl:SetPoint("TOPRIGHT", -12, -28)
	win.xp = CreateFrame("StatusBar", nil, win); win.xp:SetSize(250, 14); win.xp:SetPoint("TOPLEFT", 10, -50)
	win.xp:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); win.xp:SetStatusBarColor(0.58, 0.0, 0.55)
	local bg = win.xp:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.5)
	win.xpt = win.xp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); win.xpt:SetPoint("CENTER")
	win.loy = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); win.loy:SetPoint("TOPLEFT", 10, -72)
	win.hap = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); win.hap:SetPoint("TOPRIGHT", -12, -72)
	win.tp = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); win.tp:SetPoint("TOPLEFT", 10, -92)
	win.pace = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); win.pace:SetPoint("TOPLEFT", 10, -108)
	win.pace:SetWidth(250); win.pace:SetJustifyH("LEFT"); win.pace:SetTextColor(0.85, 0.85, 0.85)
	win.note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); win.note:SetPoint("BOTTOMLEFT", 10, 8)
	win:SetScript("OnShow", function(self) self.note:SetText("Announcements " .. ((PintsTipsDB and PintsTipsDB.petLevel == false) and "off" or "on") .. " - right-click the button"); Fill() end)
	win:SetScript("OnHide", function() if PintsTipsDB then PintsTipsDB.petWinShown = false end end)
	win:Hide()
	tinsert(UISpecialFrames, "PintsTipsPetWindow")
end
function PT.TogglePetWindow()
	if not win then Build() end
	if win:IsShown() then win:Hide() else win:Show(); if PintsTipsDB then PintsTipsDB.petWinShown = true end end
end
-- keep it current while it's open
local wf = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_PET", "UNIT_LEVEL", "PET_UI_UPDATE", "UNIT_HAPPINESS", "UNIT_PET_EXPERIENCE", "PET_BAR_UPDATE", "PLAYER_LEVEL_UP" }) do pcall(wf.RegisterEvent, wf, e) end
wf:SetScript("OnEvent", function(_, e, unit)
	if (e == "UNIT_LEVEL" or e == "UNIT_HAPPINESS" or e == "UNIT_PET_EXPERIENCE") and unit ~= "pet" then return end
	C_Timer.After(0.3, function() pcall(LoyTick); pcall(Fill) end)
end)
-- minutes with the pet out (every 30 seconds)
C_Timer.NewTicker(30, function() if UnitExists("pet") and not UnitIsDeadOrGhost("player") then pcall(LoyTick, 0.5); pcall(Fill) end end)

---------------------------------------------------------------- its minimap button (hunters only)
local NAME, ICON = "PintsTipsPet", "Interface\\Icons\\Ability_Hunter_BeastTaming"
local function BtnTip(tt)
	tt:AddLine("Pint's Pet"); tt:AddLine("Click: pet level, loyalty and happiness", 1, 1, 1)
	tt:AddLine("Right-click: level and loyalty announcements " .. ((PintsTipsDB and PintsTipsDB.petLevel == false) and "(off)" or "(on)"), 1, 1, 1)
	tt:AddLine("/tips petbutton to hide", 0.5, 0.5, 0.5)
end
local function BtnClick(_, button)
	if button == "RightButton" then PT.TogglePetLevel(); if win and win:IsShown() then win:GetScript("OnShow")(win) end
	else PT.TogglePetWindow() end
end
local pbtn
local function BuildButton()
	local db = PintsTipsDB; if not db then return end
	db.petMinimap = db.petMinimap or {}
	local store = db.petMinimap
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	local Icon = LibStub and LibStub("LibDBIcon-1.0", true)
	if LDB and Icon then
		local obj = LDB:NewDataObject(NAME, { type = "launcher", text = "Pint's Pet", icon = ICON, OnClick = BtnClick, OnTooltipShow = BtnTip })
		Icon:Register(NAME, obj, store); pbtn = { lib = Icon }; return
	end
	local b = CreateFrame("Button", NAME .. "MinimapButton", Minimap)
	b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local ic = b:CreateTexture(nil, "BACKGROUND"); ic:SetTexture(ICON); ic:SetSize(20, 20); ic:SetPoint("CENTER", 0, 1); ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local border = b:CreateTexture(nil, "OVERLAY"); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); border:SetSize(53, 53); border:SetPoint("TOPLEFT")
	local function Place() local a = math.rad(store.angle or 200); b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a)) end
	Place()
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", function()
		local mx, my = Minimap:GetCenter(); local px, py = GetCursorPosition(); local sc = Minimap:GetEffectiveScale()
		store.angle = math.deg(math.atan2(py / sc - my, px / sc - mx)); Place() end) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnClick", BtnClick)
	b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); BtnTip(GameTooltip); GameTooltip:Show() end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetShown(not store.hide); pbtn = b
end
function PT.TogglePetButton()
	local db = PintsTipsDB; if not db then return end
	db.petMinimap = db.petMinimap or {}
	local store = db.petMinimap; store.hide = not store.hide
	if not pbtn and not store.hide then BuildButton() end
	if pbtn and pbtn.lib then if store.hide then pbtn.lib:Hide(NAME) else pbtn.lib:Show(NAME) end elseif pbtn then pbtn:SetShown(not store.hide) end
	print("|cffd4a017Pint's|r Tips: pet minimap button " .. (store.hide and "hidden." or "shown."))
end
local bf = CreateFrame("Frame")
bf:RegisterEvent("PLAYER_LOGIN")
bf:SetScript("OnEvent", function()
	if select(2, UnitClass("player")) ~= "HUNTER" then return end
	pcall(BuildButton)
	for _, nm in ipairs({ "PetPaperDollFrame", "CharacterFrame" }) do
		local fr = _G[nm]
		if fr then fr:HookScript("OnShow", function() C_Timer.After(0.3, function() pcall(Loyalty); pcall(Fill) end) end) end
	end
	if PintsTipsDB and PintsTipsDB.petWinShown then C_Timer.After(2, function() if not (win and win:IsShown()) then PT.TogglePetWindow() end end) end
end)
