-- Pint's Tips: better tooltips.
--   Players: class-coloured name, title, guild and rank, talents, GearScore and average item level, what they target.
--   Items: item level and the item's GearScore.   Character (and inspect) window: your GearScore and item level.
--   Tooltip position: Blizzard's corner, at the cursor, or a spot you choose.
-- Also provides TT_GS (GetScore / GetQuality / GetItemScore) so add-ons that read TacoTip's GearScore - Pint's Ledger,
-- GearScore Log - keep working without TacoTip. Same GearScore maths as TacoTip / GearScoreLite, Classic scale.
local tipFading   -- (the world tooltip is fading out: see RefreshTip)
local ADDON = ...
-- the modern game client (WoW Forever) keeps some answers "secret" from add-ons
local Secret = type(issecretvalue) == "function"
local function Known(v) if Secret and issecretvalue(v) then return nil end return v end
-- Compatibility: WoW Forever runs on the modern game client, where these older functions moved or were renamed.
local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local IsAddOnLoaded = IsAddOnLoaded or (C_AddOns and C_AddOns.IsAddOnLoaded)
local GetMouseFocus = GetMouseFocus or function() local t = GetMouseFoci and GetMouseFoci(); return t and t[1] end

local PT = {}
_G.PintsTips = PT

local DEFAULTS = {
	classColor = true, title = true, guild = true, talents = true, talentPeek = true, gearscore = true, ilvl = true, target = true, zone = true, compareRight = true, compareShift = true,
	itemLevel = true, itemScore = true, charFrame = true, usedFor = true, counts = true, recipeAlts = true, itemID = false, unitHistory = true, notesTips = true, foreverTag = true, rims = true, gather = true, anchor = "default", ax = -40, ay = 120, inCombat = true, minimap = {},
}
local db
local function Print(m) print("|cffd4a017Pint's Tips:|r " .. m) end

---------------------------------------------------------------- GearScore (Classic brackets of 200)
local BRACKET = 200
local MAX_SCORE = BRACKET * 6 - 1
local SLOT_MOD = {
	INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2.0, INVTYPE_WEAPONMAINHAND = 1.0, INVTYPE_WEAPONOFFHAND = 1.0,
	INVTYPE_RANGED = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_SHIELD = 1.0, INVTYPE_WEAPON = 1.0,
	INVTYPE_HOLDABLE = 1.0, INVTYPE_HEAD = 1.0, INVTYPE_NECK = 0.5625, INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1.0, INVTYPE_ROBE = 1.0,
	INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1.0, INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75, INVTYPE_FINGER = 0.5625,
	INVTYPE_CLOAK = 0.5625, INVTYPE_BODY = 0,
}
local FORMULA = {
	A = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73, 1 } },
	B = { [4] = { 26, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8, 2 }, [1] = { 0, 2.25 } },
	C = { [4] = { 0.25, 1.6275 } },
}
-- colour bands: { r = {A, B, C, D}, g = ..., b = ..., name }  value = A + (score - B) * C * D
local BANDS = {
	[6] = { { 0.94, 5, 0.00006, 1 }, { 0, 0, 0, 0 }, { 0.47, 5, 0.00047, -1 }, "Legendary" },
	[5] = { { 0.69, 4, 0.00025, 1 }, { 0.97, 4, 0.00096, -1 }, { 0.28, 4, 0.00019, 1 }, "Epic" },
	[4] = { { 0.0, 3, 0.00069, 1 }, { 1, 3, 0.00003, -1 }, { 0.5, 3, 0.00022, -1 }, "Superior" },
	[3] = { { 0.12, 2, 0.00012, -1 }, { 0, 2, 0.001, 1 }, { 1, 2, 0.0005, -1 }, "Uncommon" },
	[2] = { { 1, 1, 0.00088, -1 }, { 1, 1, 0.001, -1 }, { 1, 0, 0, 0 }, "Common" },
	[1] = { { 0.55, 0, 0.00045, 1 }, { 0.55, 0, 0.00045, 1 }, { 0.55, 0, 0.00045, 1 }, "Trash" },
}
local function Band(c, score) return c[1] + (score - c[2] * BRACKET) * c[3] * c[4] end
-- the r, g, b columns above are the order TacoTip's numbers come out in, so colours match it exactly
local function Quality(score)
	score = tonumber(score)
	if not score then return 0, 0, 0, "Trash" end
	if score > MAX_SCORE then score = MAX_SCORE end
	for i = 0, 5 do
		if score > i * BRACKET and score <= (i + 1) * BRACKET then
			local q = BANDS[i + 1]
			return Band(q[1], score), Band(q[3], score), Band(q[2], score), q[4]
		end
	end
	return 0.1, 0.1, 0.1, "Trash"
end
local function ItemScore(link)
	if not link then return 0, 0 end
	local _, _, rarity, level, _, _, _, _, loc = GetItemInfo(link)
	if not (rarity and level and loc and SLOT_MOD[loc]) then return 0, 0 end
	local qs = 1
	if rarity == 5 then qs = 1.3; rarity = 4
	elseif rarity == 1 or rarity == 0 then qs = 0.005; rarity = 2
	elseif rarity == 7 then rarity = 3; level = 187.05 end
	local t
	if level < 100 and rarity == 4 then t = FORMULA.C
	elseif (level < 168 and rarity == 4) or (level < 148 and rarity == 3) or (level < 138 and rarity == 2) or level <= 120 then t = FORMULA.B
	else t = FORMULA.A end
	if rarity < 2 or rarity > 4 or not t[rarity] then return 0, level end
	local base = math.floor(((level - t[rarity][1]) / t[rarity][2]) * 1.8618)    -- slot-free value, used for the colour
	local score = math.floor(((level - t[rarity][1]) / t[rarity][2]) * SLOT_MOD[loc] * 1.8618 * qs)
	if level == 187.05 then level = 0 end
	if score < 0 then score = 0; base = 0 end
	return score, level, loc, base
end

---------------------------------------------------------------- inspection cache (other players)
-- a unit's GUID, or nil when WoW Forever keeps it hidden
local function SafeGUID(u)
	local g = UnitGUID(u)
	if type(issecretvalue) == "function" and issecretvalue(g) then return nil end
	return g
end
local cache = {}       -- guid -> { t = time, links = { [slot] = link }, talents = { {name, points}, ... }, class = token }
local queue, inspecting = nil, nil
local function LinksFor(guid)
	if guid == UnitGUID("player") then
		local l = {}
		for s = 1, 19 do l[s] = GetInventoryItemLink("player", s) end
		return l, select(2, UnitClass("player"))
	end
	local c = cache[guid]
	if c then return c.links, c.class, c.missing end
end
-- read someone's worn gear: links, and how many slots have an item whose link the game hasn't handed over yet
-- (right after an inspect it can give some links and not others - a GearScore of 100-odd for a geared 60)
local function ReadGear(unit, into)
	local links, missing = into or {}, 0
	for s = 1, 19 do
		local l = GetInventoryItemLink(unit, s)
		if l then links[s] = l
		elseif s ~= 4 and s ~= 19 and GetInventoryItemID then
			-- (an empty slot can answer 0 rather than nothing: only a real item there counts as not handed over yet)
			local id = GetInventoryItemID(unit, s)
			if type(id) == "number" and not (Secret and issecretvalue(id)) and id > 0 then missing = missing + 1 end
		end
	end
	return links, missing
end
-- GearScore and average item level for a unit or GUID, or 0, 0 while unknown
local loadTries = {}
local function Score(unitOrGuid)
	local guid = unitOrGuid
	if type(unitOrGuid) == "string" and not unitOrGuid:find("^Player%-") then guid = SafeGUID(unitOrGuid) end
	local tr = PT.gsTrace and print or function() end
	if not guid then tr("  no guid"); return 0, 0 end
	local links, class, missing
	-- you: always your own worn gear, read fresh (an inspect of yourself - mousing over your own character - could leave
	-- a half-read copy in the cache that the GUID check then picked up on WoW Forever: "..." for good)
	if unitOrGuid == "player" or (type(unitOrGuid) == "string" and UnitIsUnit and SafeGUID("player") == guid) then
		links = {}
		for s = 1, 19 do links[s] = GetInventoryItemLink("player", s) end
		class = select(2, UnitClass("player"))
	else
		links, class, missing = LinksFor(guid)
	end
	if not links then tr("  no links for guid"); return 0, 0 end
	if missing and missing > 0 then tr("  missing " .. missing); return 0, 0, false end      -- (part of their gear still unread: "reading...")
	local total, count, levels, ready = 0, 0, 0, true
	local titan = 1
	local mh, oh = links[16], links[17]
	if mh and oh then local loc = select(9, GetItemInfo(mh)); if loc == "INVTYPE_2HWEAPON" then titan = 0.5 end end
	for s = 1, 18 do
		local link = links[s]
		if link and s ~= 4 then
			if not GetItemInfo(link) then
				tr("  slot " .. s .. " not loaded (try " .. ((loadTries[link] or 0) + 1) .. ")")
				-- (still loading: wait for it - but an item the game never hands the details of, after a few tries, is
				-- left out rather than holding the score at "..." for good)
				loadTries[link] = (loadTries[link] or 0) + 1
				if loadTries[link] <= 4 then ready = false end
				local id = tonumber(link:match("item:(%d+)"))
				if id and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
			else
				local sc, lv = ItemScore(link)
				if class == "HUNTER" then
					if s == 16 or s == 17 then sc = sc * 0.3164 elseif s == 18 then sc = sc * 5.3224 end
				end
				if s == 16 or s == 17 then sc = sc * titan end
				total = total + sc; count = count + 1; levels = levels + lv
			end
		end
	end
	if ready and total > 0 and count > 0 then return math.floor(total), math.floor(levels / count), true end
	-- everything read, but low-level or plain gear adds up to nothing: that's an answer too, not "still reading"
	if ready and count > 0 then return 0, math.floor(levels / count), true end
	tr("  ready " .. tostring(ready) .. " count " .. count .. " total " .. total)
	return 0, 0, false
end

-- TacoTip's API, for add-ons that read GearScore from it
if not _G.TT_GS then
	_G.TT_GS = {
		GetScore = function(_, u) return Score(u) end,
		GetQuality = function(_, s) return Quality(s) end,
		GetItemScore = function(_, link)
			local sc, lv, loc, base = ItemScore(link)
			local r, g, b = Quality(base and base > 0 and base * 11.25 or 1)
			return sc, lv, r, g, b, loc
		end,
	}
end
PT.Score, PT.Quality, PT.ItemScore = Score, Quality, ItemScore
-- /tips gsdebug: what the GearScore sees for you, slot by slot
function PT.GSDebug()
	local g = SafeGUID("player")
	print("|cffd4a017Pint's|r Tips: GearScore check - your GUID " .. (g and "readable" or "HIDDEN"))
	for s = 1, 19 do
		local l = GetInventoryItemLink("player", s)
		if l then
			local n, _, q, lv, _, _, _, _, loc = GetItemInfo(l)
			local sc = ItemScore(l)
			print(("  %d: %s  q=%s lv=%s %s score=%s"):format(s, l, tostring(q), tostring(lv), tostring(loc), tostring(sc)))
		end
	end
	PT.gsTrace = true
	local ok, a, b, c = pcall(Score, "player")
	PT.gsTrace = nil
	if not ok then print("  error: " .. tostring(a)) end
	print("  total: " .. tostring(a) .. "  iLvl " .. tostring(b) .. "  done " .. tostring(c))
end
PT.cache, PT.SafeGUID, PT.Known, PT.Secret = cache, SafeGUID, Known, Secret
-- someone in your party fighting (Shift and Ctrl over Pint's Heals' bars cast then): the Shift talents and Ctrl gear
-- windows stay away. Only a 5-man party counts - in a raid or battleground someone is always fighting somewhere, and
-- that kept both windows from ever showing there; there only your own fight counts.
-- the Shift talents / Ctrl gear windows while they wait for an inspect: try again every half second, up to 6 seconds
-- per player, while the tooltip is still up on them (the window then fills in as soon as the answer is there)
local retry = {}
function PT.PeekRetry(kind, fn)
	local guid = SafeGUID("mouseover")
	if not guid then return end
	local r = retry[kind]
	if not r or r.guid ~= guid then r = { guid = guid, start = GetTime() }; retry[kind] = r end
	if r.waiting or GetTime() - r.start > 6 then return end
	r.waiting = true
	C_Timer.After(0.5, function()
		r.waiting = nil
		if retry[kind] ~= r or not GameTooltip:IsShown() or SafeGUID("mouseover") ~= guid then return end
		-- (the inspect lock is let go after a second, so a request that was never answered gets asked again)
		if PT.ReleaseInspect then PT.ReleaseInspect(1) end
		fn()
	end)
end
function PT.PartyFighting()
	if InCombatLockdown() or UnitAffectingCombat("player") then return true end
	if IsInRaid and IsInRaid() then return false end
	for i = 1, 4 do
		local u = "party" .. i
		if UnitExists(u) then
			local ok, c = pcall(UnitAffectingCombat, u)
			if ok and Known(c) then return true end
		end
	end
	return false
end

local function InspectTalents()
	local out = {}
	for t = 1, 3 do
		local ok, a, b, c, d, e = pcall(GetTalentTabInfo, t, true)
		if not ok or not a then return nil end
		local name, pts
		if type(a) == "number" then name, pts = b, e else name, pts = a, c end
		if type(pts) ~= "number" then return nil end
		out[t] = { name, pts }
	end
	return out
end
local function TryInspect(unit)
	if not db or not (db.gearscore or db.ilvl or db.talents) then return end
	if not UnitIsPlayer(unit) or Known(UnitIsUnit(unit, "player")) ~= false then return end   -- (hidden: skip)
	if InCombatLockdown() or (InspectFrame and InspectFrame:IsShown()) then return end
	if not CanInspect(unit) or not CheckInteractDistance(unit, 1) then return end
	local guid = SafeGUID(unit)
	if not guid then return end
	local c = cache[guid]
	if c and time() - c.t < 120 and c.links and next(c.links) and not (c.missing and c.missing > 0) and (c.grid or c.gridTried or not db.talentPeek) then return end   -- fresh and complete: no need
	if inspecting and GetTime() - inspecting.at < 2 then return end
	inspecting = { guid = guid, unit = unit, at = GetTime() }
	-- reading someone's gear for the tooltip is a quiet background request: if they've just stepped out of range,
	-- don't flash "Out of range." on your screen for something you didn't click
	local quiet = UIErrorsFrame and UIErrorsFrame:IsEventRegistered("UI_ERROR_MESSAGE")
	if quiet then UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE") end
	NotifyInspect(unit)
	if quiet then C_Timer.After(0.3, function() UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE") end) end
end
PT.TryInspect = TryInspect
function PT.ReleaseInspect(age) if inspecting and GetTime() - inspecting.at > (age or 2) then inspecting = nil end end

---------------------------------------------------------------- player tooltips
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local function ClassHex(unit)
	local _, cls = UnitClass(unit)
	if type(issecretvalue) == "function" and issecretvalue(cls) then return "|cffffffff" end
	local c = cls and RAID_CLASS_COLORS[cls]
	return c and Hex(c.r, c.g, c.b) or "|cffffffff"
end
local function UnitTip(tt)
	tt.ptUnitTip = true            -- (a mob or player's tooltip: the watch below may take it down)
	if not db then return end
	local _, unit = tt:GetUnit()
	if not unit then local f = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus()); unit = f and f.unit end
	-- Shift held: the talent trees beside the tooltip (Talents.lua)
	if PT.TalentPeek then PT.TalentPeek(tt, (unit and not (type(issecretvalue) == "function" and issecretvalue(unit))) and unit or nil) end
	-- Ctrl held: their worn gear beside the tooltip (GearPeek.lua)
	if PT.GearPeek then PT.GearPeek(tt, (unit and not (type(issecretvalue) == "function" and issecretvalue(unit))) and unit or nil) end
	-- (WoW Forever can hand over a hidden "secret" unit, which add-ons may not look up: leave that tooltip alone)
	if not unit or (type(issecretvalue) == "function" and issecretvalue(unit)) or not UnitExists(unit) then return end
	if not db.inCombat and InCombatLockdown() then return end
	local isPlayer = UnitIsPlayer(unit)
	if isPlayer then
		-- name line: class colour and title
		local left1 = _G[tt:GetName() .. "TextLeft1"]
		if left1 then
			local name = (db.title and UnitPVPName and UnitPVPName(unit)) or UnitName(unit)
			if db.classColor then left1:SetText(ClassHex(unit) .. (name or "") .. "|r") else left1:SetText(name or "") end
		end
		-- guild and rank: Blizzard puts the guild on line 2; recolour it and add the rank
		local gname, grank = GetGuildInfo(unit)
		gname, grank = Known(gname), Known(grank)          -- (WoW Forever can hide another player's guild in a battleground)
		if gname and db.guild then
			local left2 = _G[tt:GetName() .. "TextLeft2"]
			local lt = left2 and left2:GetText()
			if lt and not (issecretvalue and issecretvalue(lt)) and lt:find(gname, 1, true) then
				local mine = IsInGuild() and GetGuildInfo("player") == gname
				left2:SetText((mine and "|cff40ff40" or "|cff60c0ff") .. "<" .. gname .. ">|r |cffa0a0a0" .. (grank or "") .. "|r")
			end
		end
		local guid = SafeGUID(unit)
		local c = guid and cache[guid]
		-- talents
		if db.talents then
			local tal = (Known(UnitIsUnit(unit, "player")) and (function()
				local o = {}
				for t = 1, 3 do local ok, a, b, cc, d, e = pcall(GetTalentTabInfo, t); if ok and a then if type(a) == "number" then o[t] = { b, e } else o[t] = { a, cc } end end end
				return #o == 3 and o or nil end)()) or (c and c.talents)
			if tal then
				local best = 1
				for t = 2, 3 do if (tal[t][2] or 0) > (tal[best][2] or 0) then best = t end end
				tt:AddDoubleLine("Talents:", ("|cffffffff%s|r (%d/%d/%d)"):format(tal[best][1] or "?", tal[1][2] or 0, tal[2][2] or 0, tal[3][2] or 0), 1, 0.82, 0, 1, 1, 1)
			elseif c and c.grid and c.grid.summary then
				tt:AddDoubleLine("Talents:", "|cffffffff" .. c.grid.summary .. "|r", 1, 0.82, 0, 1, 1, 1)
			end
		end
		-- PvP rank: "Blood Guard (Rank 8)" - from the game when it says, else from the title in front of their name
		if db.pvpRank ~= false then
			local rname, rnum
			local okR, r = pcall(function() return UnitPVPRank and UnitPVPRank(unit) end)
			if okR and Known(r) and r and r >= 5 and GetPVPRankInfo then
				local okI, n, num = pcall(GetPVPRankInfo, r, unit)
				if okI and Known(n) and n and n ~= "" then rname, rnum = n, Known(num) or (r - 4) end
			end
			if not rname and UnitPVPName then
				local full, short = Known(UnitPVPName(unit)), Known(UnitName(unit))
				if full and short and full ~= short then
					local t = full:gsub("%s*" .. short:gsub("%p", "%%%0") .. "%s*$", "")
					if t ~= "" and t ~= full then rname = t end
				end
			end
			if rname then
				if not rnum then
					local RANKS = { "Private|Scout", "Corporal|Grunt", "Sergeant", "Master Sergeant|Senior Sergeant", "Sergeant Major|First Sergeant",
						"Knight|Stone Guard", "Knight%-Lieutenant|Blood Guard", "Knight%-Captain|Legionnaire", "Knight%-Champion|Centurion",
						"Lieutenant Commander|Champion", "Commander|Lieutenant General", "Marshal|General", "Field Marshal|Warlord", "Grand Marshal|High Warlord" }
					for i = #RANKS, 1, -1 do
						for alt in RANKS[i]:gmatch("[^|]+") do if rname:find("^" .. alt .. "$") then rnum = i; break end end
						if rnum then break end
					end
				end
				tt:AddDoubleLine("PvP rank:", "|cffffffff" .. rname .. "|r" .. (rnum and (" |cffa0a0a0(Rank " .. rnum .. ")|r") or ""), 1, 0.82, 0, 1, 1, 1)
			end
		end
		-- GearScore and item level
		if db.gearscore or db.ilvl then
			local gs, il, known = Score(guid)
			if known then
				local r, g, b = Quality(gs)
				if db.gearscore and db.ilvl then tt:AddDoubleLine("GearScore: " .. Hex(r, g, b) .. gs .. "|r", "iLvl: |cffffffff" .. il .. "|r", 1, 0.82, 0, 1, 0.82, 0)
				elseif db.gearscore then tt:AddLine("GearScore: " .. Hex(r, g, b) .. gs .. "|r", 1, 0.82, 0)
				else tt:AddLine("Item level: |cffffffff" .. il .. "|r", 1, 0.82, 0) end
			elseif not Known(UnitIsUnit(unit, "player")) then
				-- (the modern client won't let add-ons check distance: CanInspect alone there)
				if (Secret or not CheckInteractDistance or CheckInteractDistance(unit, 1)) and CanInspect(unit) then tt:AddLine("GearScore: |cff888888reading...|r", 1, 0.82, 0) end
				TryInspect(unit)
			end
		end
	end
	-- what they're targeting
	if db.target then
		local tu = unit .. "target"
		if UnitExists(tu) then
			local txt
			if Known(UnitIsUnit(tu, "player")) then txt = "|cffff4040> YOU <|r"
			elseif UnitIsPlayer(tu) then txt = ClassHex(tu) .. UnitName(tu) .. "|r"
			else txt = "|cffffffff" .. (UnitName(tu) or "?") .. "|r" end
			tt:AddDoubleLine("Target:", txt, 1, 0.82, 0)
		end
	end
	-- where they are: the zone (and the spot in it, for your group, who the game tracks anywhere)
	if isPlayer and db.zone ~= false then
		local zone
		local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit(unit)
		if mapID and not (Secret and issecretvalue(mapID)) then
			local info = C_Map.GetMapInfo(mapID)
			zone = info and info.name
		end
		-- (someone else under your mouse is near you: your own zone and spot)
		if not zone and not Known(UnitIsUnit(unit, "player")) then
			local sub, real = GetSubZoneText and GetSubZoneText(), GetRealZoneText and GetRealZoneText()
			zone = (sub and sub ~= "" and sub ~= real) and (sub .. ", " .. real) or real
		end
		if zone and not (Secret and issecretvalue(zone)) and zone ~= "" then tt:AddDoubleLine("Zone:", "|cffffffff" .. zone .. "|r", 1, 0.82, 0) end
	end
	-- your history with them, your note and rating (History.lua)
	if PT.UnitExtras then pcall(PT.UnitExtras, tt, unit, isPlayer) end
	tt:Show()
end

---------------------------------------------------------------- item tooltips
-- recipe tooltips report their item twice (the recipe, then again with the item it makes): add our lines once
local tipDone = setmetatable({}, { __mode = "k" })
local function ClearDone(tt) tipDone[tt] = nil end
local cleared = {}
-- a thick coloured frame round a tooltip, just outside its edge, 10 screen pixels wide: what you're wearing (the
-- comparison tooltips) in your class's colour, and the item you're looking at in its
-- quality's colour (grey, white, green, blue, purple, orange). 2 screen pixels wide.
local RIM = 2
local function PhysPx() local _, ph = GetPhysicalScreenSize and GetPhysicalScreenSize(); return 768 / ((ph and ph > 0) and ph or 768) end
local function SizeRim(tt)
	local f = tt.ptRim
	if not f then return end
	local px = RIM * PhysPx() / math.max(0.01, tt:GetEffectiveScale() or 1)
	local T, B, L, R = f.e[1], f.e[2], f.e[3], f.e[4]
	T:ClearAllPoints(); T:SetPoint("BOTTOMLEFT", tt, "TOPLEFT", -px, 0); T:SetPoint("BOTTOMRIGHT", tt, "TOPRIGHT", px, 0); T:SetHeight(px)
	B:ClearAllPoints(); B:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", -px, 0); B:SetPoint("TOPRIGHT", tt, "BOTTOMRIGHT", px, 0); B:SetHeight(px)
	L:ClearAllPoints(); L:SetPoint("TOPRIGHT", tt, "TOPLEFT", 0, 0); L:SetPoint("BOTTOMRIGHT", tt, "BOTTOMLEFT", 0, 0); L:SetWidth(px)
	R:ClearAllPoints(); R:SetPoint("TOPLEFT", tt, "TOPRIGHT", 0, 0); R:SetPoint("BOTTOMLEFT", tt, "BOTTOMRIGHT", 0, 0); R:SetWidth(px)
end
PT.SizeRim = SizeRim
local RIM_Q = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 }, { 0.9, 0.8, 0.5 }, { 0, 0.8, 1 } }
local function HideRim(tt) if tt.ptRim then tt.ptRim:Hide() end end
local function ShowRim(tt, c)
	local f = tt.ptRim
	if not f then
		f = CreateFrame("Frame", nil, tt)
		f:SetAllPoints(tt); f:SetFrameLevel(tt:GetFrameLevel() + 10)
		f.e = {}
		for i = 1, 4 do f.e[i] = f:CreateTexture(nil, "OVERLAY"); f.e[i]:SetColorTexture(1, 1, 1, 1) end
		tt.ptRim = f
		tt:HookScript("OnHide", HideRim)
	end
	SizeRim(tt)
	for i = 1, 4 do f.e[i]:SetVertexColor(c[1], c[2], c[3], 1) end
	f.c = c
	f:Show()
end
-- is the item in a comparison tooltip really worn? (WoW Forever also shows a piece from your bags it would pair with -
-- an off-hand to go with a one-hander when you wear a two-hander - in a comparison tooltip of its own)
local function TipLink(tt)
	local _, link
	if tt.GetItem then _, link = tt:GetItem() elseif TooltipUtil and TooltipUtil.GetDisplayedItem then _, link = TooltipUtil.GetDisplayedItem(tt) end
	return Known(link)
end
local function Worn(link)
	local id = link and tonumber(link:match("item:(%d+)"))
	if not id then return true end   -- (can't tell: leave it as the game has it)
	for slot = 1, 19 do
		local l = GetInventoryItemLink("player", slot)
		if l and tonumber(l:match("item:(%d+)")) == id then return true end
	end
	return false
end
PT.Worn = function(tt) return Worn(TipLink(tt)) end
local function Rims(tt, link)
	if db.rims == false then HideRim(tt); return end
	if (tt == ShoppingTooltip1 or tt == ShoppingTooltip2) and Worn(link) then
		-- what you're wearing: your class's colour
		local _, cls = UnitClass("player")
		local c = cls and RAID_CLASS_COLORS[cls]
		ShowRim(tt, c and { c.r, c.g, c.b } or { 1, 0.82, 0 })
	else
		local q = Known(select(3, GetItemInfo(link)))
		if q and RIM_Q[q] then ShowRim(tt, RIM_Q[q]) else HideRim(tt) end
	end
end
local function ItemTip(tt)
	if not db then return end
	local _, link
	if tt.GetItem then _, link = tt:GetItem()
	elseif TooltipUtil and TooltipUtil.GetDisplayedItem then _, link = TooltipUtil.GetDisplayedItem(tt) end
	if not link then return end
	if not cleared[tt] and tt.HookScript then cleared[tt] = true; tt:HookScript("OnTooltipCleared", ClearDone); tt:HookScript("OnTooltipCleared", HideRim) end
	-- (a recipe reports its item twice - the recipe, then what it makes: the frame goes by the first, the recipe)
	if not tipDone[tt] then pcall(Rims, tt, link) end
	if tipDone[tt] == link then return end
	tipDone[tt] = link
	local _, _, rarity, level, _, _, _, _, loc = GetItemInfo(link)
	local isGear = level and loc and loc ~= "" and SLOT_MOD[loc]
	if isGear and db.itemLevel then tt:AddLine("Item Level " .. level, 1, 0.82, 0) end
	if isGear and db.itemScore then
		local sc, _, _, base = ItemScore(link)
		if sc > 0 then
			local r, g, b = Quality((base or 0) * 11.25)
			tt:AddLine("GearScore " .. sc, r, g, b)
		end
	end
	if PT.ItemExtras then PT.ItemExtras(tt, link) end
	if tt == ShoppingTooltip1 or tt == ShoppingTooltip2 then PT.EquippedHeader(tt) end
	tt:Show()
end
-- the comparison tooltip of what you're wearing: a bold gold "Currently Equipped" over it, so it's plain which is which
local headFont = CreateFont("PintsTipsEquippedFont")
do local f = GameFontNormalLarge and GameFontNormalLarge:GetFont() or STANDARD_TEXT_FONT; headFont:SetFont(f, 19, "OUTLINE") end
function PT.EquippedHeader(tt)
	local worn = PT.Worn(tt)
	local label = worn and (CURRENTLY_EQUIPPED or "Currently Equipped") or "From your bags"
	-- WoW Forever: the game's own little "Equipped" tab above the tooltip
	local h = tt.CompareHeader
	if h then
		local fs = h.Label
		if not fs then for _, r in ipairs({ h:GetRegions() }) do if r.GetObjectType and r:GetObjectType() == "FontString" then fs = r; break end end end
		if fs then
			fs:SetFontObject(headFont); fs:SetText(label); fs:SetTextColor(1, 0.82, 0)
			local ok, w = pcall(fs.GetUnboundedStringWidth or fs.GetStringWidth, fs)
			if ok and type(w) == "number" and not (type(issecretvalue) == "function" and issecretvalue(w)) then h:SetWidth(w + 28) end
			if h.SetHeight then h:SetHeight(30) end
			-- with the coloured frames on: the tab sits on top of the frame, bright - filled with your class colour,
			-- white lettering - so it reads as part of it
			if db and db.rims ~= false and tt.ptRim and tt.ptRim:IsShown() then
				pcall(h.SetFrameLevel, h, tt.ptRim:GetFrameLevel() + 2)
				if not h.ptFill then
					h.ptFill = h:CreateTexture(nil, "BORDER", nil, 7)
					h.ptFill:SetPoint("TOPLEFT", 2, -2); h.ptFill:SetPoint("BOTTOMRIGHT", -2, 2)
				end
				-- (the frame's own colour: your class's for what you wear, the item's quality for one from your bags)
				local c = tt.ptRim.c or { 1, 0.82, 0 }
				h.ptFill:SetColorTexture(c[1], c[2], c[3], 1); h.ptFill:Show()
				-- white lettering, or black on a pale fill (a common item's white, a paladin's pink)
				if c[1] * 0.3 + c[2] * 0.59 + c[3] * 0.11 > 0.75 then fs:SetTextColor(0, 0, 0) else fs:SetTextColor(1, 1, 1) end
				if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1) end
				if fs.SetDrawLayer then fs:SetDrawLayer("OVERLAY", 7) end
			elseif h.ptFill then h.ptFill:Hide() end
			return
		end
	end
	-- Classic Era: the first line of the tooltip says it
	local first = _G[tt:GetName() .. "TextLeft1"]
	if first and first:GetText() == label then first:SetFontObject(headFont); first:SetTextColor(1, 0.82, 0) end
end

-- comparing gear: what you're wearing sits to the RIGHT of the item you're looking at, a little smaller, its bottom
-- edge lined up with the bottom of the item's tooltip; near the right edge of the screen the item's tooltip moves left.
local SMALL = 0.85
local function Px(f, v) return v and v * f:GetEffectiveScale() end
local function Arrange()
	if not db or db.compareRight == false then return end
	local s1, s2 = ShoppingTooltip1, ShoppingTooltip2
	if not (s1 and s1:IsShown()) then return end
	local _, rel = s1:GetPoint(1)
	if rel == s2 then _, rel = s2:GetPoint(1) end
	local main = (rel == ItemRefTooltip and ItemRefTooltip:IsShown()) and ItemRefTooltip or GameTooltip
	if not main:IsShown() then return end
	local two = s2 and s2:IsShown()
	for _, t in ipairs({ s1, two and s2 or nil }) do
		if not t.ptBase then t.ptBase = t:GetScale(); t:SetScale(t.ptBase * SMALL) end
	end
	-- the item on the left, what you wear to its right (two of them - rings, trinkets - side by side). If that runs off
	-- the right edge of the screen, the item's tooltip moves left so the whole row - frames and all - fits on screen.
	local es = s1:GetEffectiveScale()
	local G = 2
	if db.rims ~= false then G = 2 + (2 * RIM + 2) * PhysPx() / math.max(0.01, es) end
	local w1 = s1:GetWidth() * es
	local w2 = two and (s2:GetWidth() * s2:GetEffectiveScale()) or 0
	local need = G * es + w1 + (two and (w2 + G * es) or 0)
	local margin = (RIM + 4) * PhysPx()
	local mainLeft, mainRight, mainBottom = Px(main, main:GetLeft()), Px(main, main:GetRight()), Px(main, main:GetBottom())
	local screen = Px(UIParent, UIParent:GetRight())
	if mainLeft and mainRight and mainBottom and screen then
		local over = mainRight + need + margin - screen
		if over > 0 then
			local newLeft = math.max(margin, mainLeft - over)
			local ms = main:GetEffectiveScale()
			main:ClearAllPoints()
			main:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", newLeft / ms, mainBottom / ms)
		end
	end
	-- (each is placed against the item's tooltip on its own, never one on the other - the game chains them one way or
	-- the other as it likes, and two chained to each other is an error)
	s1:ClearAllPoints()
	if two then s2:ClearAllPoints() end
	if two then
		s2:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", G, 0)
		s1:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", G + (w2 / es) + G, 0)
	else
		s1:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", G, 0)
	end
	-- (their size changed: the frames keep 2 screen pixels)
	SizeRim(s1); if two then SizeRim(s2) end
end
-- (the game re-places the comparison tooltip after we have, sometimes more than once - so whenever it moves it,
-- it's put back on the right; "busy" stops our own moves from looping)
local busy = false
local function SafeArrange()
	if busy then return end
	busy = true
	pcall(Arrange)
	busy = false
end
local function HookCompare()
	local s1 = ShoppingTooltip1
	if not s1 then return end
	if type(GameTooltip_ShowCompareItem) == "function" then hooksecurefunc("GameTooltip_ShowCompareItem", SafeArrange) end
	local M = TooltipComparisonManager
	if M and type(M.AnchorShoppingTooltips) == "function" then hooksecurefunc(M, "AnchorShoppingTooltips", SafeArrange) end
	s1:HookScript("OnShow", function() SafeArrange(); C_Timer.After(0, SafeArrange) end)
	for _, t in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
		if t then hooksecurefunc(t, "SetPoint", function() if not busy then SafeArrange() end end) end
	end
	-- put the hovered tooltip's size back when the comparison goes away
	local function Restore(self)
		if self and self.ptBase then self:SetScale(self.ptBase); self.ptBase = nil end
	end
	s1:HookScript("OnHide", Restore)
	if ShoppingTooltip2 then ShoppingTooltip2:HookScript("OnHide", Restore) end
end

---------------------------------------------------------------- hooks
local function HookTooltips()
	pcall(HookCompare)
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then UnitTip(tt) end end)
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) if tt == GameTooltip or tt == ItemRefTooltip or tt == ShoppingTooltip1 or tt == ShoppingTooltip2 then ItemTip(tt) end end)
	else
		GameTooltip:HookScript("OnTooltipSetUnit", UnitTip)
		for _, t in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do if t then t:HookScript("OnTooltipSetItem", ItemTip) end end
	end
	-- where the tooltip appears
	function PT.FollowCursor(tt)
		local x, y = GetCursorPosition()
		local sc = tt:GetEffectiveScale()
		tt:ClearAllPoints()
		tt:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc + 22, y / sc)
	end
	GameTooltip:HookScript("OnUpdate", function(tt) if tt.ptCursor then PT.FollowCursor(tt) end end)
	GameTooltip:HookScript("OnHide", function(tt) tt.ptCursor = nil end)
	-- moving off a mob or player in the world: the game lets its tooltip linger, then fades it slowly. Ours goes after a
	-- quarter of a second instead (unless the tooltip has been filled with something else by then).
	local fadeN = 0
	hooksecurefunc(GameTooltip, "FadeOut", function(tt)
		tipFading = true
		fadeN = fadeN + 1
		local n = fadeN
		C_Timer.After(0.25, function()
			if n == fadeN and tt:IsShown() then tt:Hide() end
		end)
	end)
	pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", function() fadeN = fadeN + 1 end)
	GameTooltip:HookScript("OnShow", function() tipFading = nil end)
	GameTooltip:HookScript("OnHide", function() tipFading = nil; GameTooltip.ptUnitTip = nil end)
	pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", function() GameTooltip.ptUnitTip = nil end)
	hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt, parent)
		if not db or tt ~= GameTooltip then return end
		if db.anchor == "cursor" then
			-- (the tooltip's top-left corner at the cursor, following it - the game's own cursor anchor put the tooltip
			-- above the cursor instead)
			tt:SetOwner(parent, "ANCHOR_NONE")
			tt.ptCursor = true
			PT.FollowCursor(tt)
		elseif db.anchor == "fixed" then
			tt:ClearAllPoints()
			tt:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", db.ax, db.ay)
		end
	end)
end

---------------------------------------------------------------- character / inspect window
local charText, inspText
local function CharLine(parent, existing)
	if existing then return existing end
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetJustifyH("LEFT")
	return fs
end
-- what you're wearing shows beside an item only while Shift is held (the game's "always compare items" off)
function PT.ApplyCompare()
	if not db then return end
	local want = db.compareShift ~= false and "0" or "1"
	if GetCVar("alwaysCompareItems") ~= want then pcall(SetCVar, "alwaysCompareItems", want) end
end
function PT.UpdateChar()
	PT.ApplyCompare()
	if not db or not CharacterModelFrame and not PaperDollFrame then return end
	local parent = PaperDollFrame or CharacterFrame
	-- either side of the weapon row: GearScore to the left of the main hand, item level to the right of the last slot
	-- (in two lines each, label over number). Without those slots: the old spot, bottom-left of the model.
	PT.PlaceScores(parent, "Character", "player", "char")
end
-- left: GearScore beside <prefix>MainHandSlot; right: iLvl beside <prefix>RangedSlot (or the off hand)
local scoreText = {}
function PT.PlaceScores(parent, prefix, unit, key)
	local st = scoreText[key] or {}
	scoreText[key] = st
	local main = _G[prefix .. "MainHandSlot"]
	local last = _G[prefix .. "RangedSlot"] or _G[prefix .. "SecondaryHandSlot"]
	if not st.gs and main and last then
		-- (on the weapon slots themselves, so they're drawn above the 3D model - text on the window itself sat behind it)
		-- each in a small dark box with a gold edge, outlined text, so it reads over the model and the floor
		local function Box(slot)
			local f = CreateFrame("Frame", nil, slot, "BackdropTemplate")
			f:SetSize(68, 34); f:SetFrameLevel(slot:GetFrameLevel() + 5)
			f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
			f:SetBackdropColor(0, 0, 0, 0.75); f:SetBackdropBorderColor(0.8, 0.65, 0.2, 0.9)
			local fs = f:CreateFontString(nil, "OVERLAY")
			local font = (GameFontNormal and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
			fs:SetFont(font, 11, "OUTLINE"); fs:SetPoint("CENTER", 0, 0); fs:SetJustifyH("CENTER"); fs:SetSpacing(2)
			fs.box = f
			fs.Show2, fs.Hide2 = function() f:Show() end, function() f:Hide() end
			return fs
		end
		st.gs, st.il = Box(main), Box(last)
	end
	if not st.gs then return end
	if not (db.charFrame and main and last) then st.gs.box:Hide(); st.il.box:Hide(); return end
	st.gs.box:ClearAllPoints(); st.gs.box:SetPoint("RIGHT", main, "LEFT", -5, -6)
	-- (a hunter's ammo slot sits right of the ranged slot: the box goes past it)
	-- (both boxes 6 lower than the weapon row's middle: level with it they clipped the wrist and second trinket slots)
	local ammo = _G[prefix .. "AmmoSlot"]
	local after = (ammo and ammo:IsShown() and ammo:GetRight() and last:GetRight() and ammo:GetRight() > last:GetRight()) and ammo or last
	st.il.box:ClearAllPoints(); st.il.box:SetPoint("LEFT", after, "RIGHT", 5, -6)
	local gs, il = Score(unit)
	if gs > 0 then
		local r, g, b = Quality(gs)
		st.gs:SetText("|cffffd100GearScore|r\n" .. Hex(r, g, b) .. gs .. "|r")
		st.il:SetText("|cffffd100iLvl|r\n|cffffffff" .. il .. "|r")
	else
		-- (not worked out yet - item data still loading: a moment later it fills in)
		st.gs:SetText("|cffffd100GearScore|r\n|cff888888...|r"); st.il:SetText("|cffffd100iLvl|r\n|cff888888...|r")
		if not st.retry then st.retry = true; C_Timer.After(1, function() st.retry = nil; if parent:IsVisible() then PT.PlaceScores(parent, prefix, unit, key) end end) end
	end
	st.gs.box:Show(); st.il.box:Show()
end
local function UpdateInspect(guid)
	if not (db and db.charFrame and InspectPaperDollFrame) then return end
	PT.PlaceScores(InspectPaperDollFrame, "Inspect", guid, "insp")
end

---------------------------------------------------------------- options
local opt
local function Check(x, y, label, key)
	local c = CreateFrame("CheckButton", nil, opt, "UICheckButtonTemplate"); c:SetSize(22, 22); c:SetPoint("TOPLEFT", x, y)
	local t = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t:SetPoint("LEFT", c, "RIGHT", 2, 0); t:SetText(label)
	c:SetScript("OnShow", function(self) self:SetChecked(db[key] and true or false) end)
	c:SetScript("OnClick", function(self) db[key] = self:GetChecked() and true or false; PT.UpdateChar() end)
end
local mover
local function Mover(on)
	if not mover then
		mover = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		mover:SetSize(220, 80); mover:SetFrameStrata("DIALOG"); mover:SetMovable(true); mover:EnableMouse(true); mover:RegisterForDrag("LeftButton")
		mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" }); mover:SetBackdropColor(0.2, 0.6, 1, 0.4)
		local t = mover:CreateFontString(nil, "OVERLAY", "GameFontNormal"); t:SetPoint("CENTER"); t:SetText("Tooltip spot - drag me")
		mover:SetScript("OnDragStart", mover.StartMoving)
		mover:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			db.ax = math.floor(self:GetRight() - UIParent:GetRight() + 0.5); db.ay = math.floor(self:GetBottom() + 0.5)
		end)
	end
	mover:ClearAllPoints(); mover:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", db.ax, db.ay)
	mover:SetShown(on)
end
function PT.ToggleOptions()
	if not opt then
		opt = CreateFrame("Frame", "PintsTipsOptions", UIParent, "BasicFrameTemplateWithInset")
		opt:SetSize(320, 510); opt:SetPoint("CENTER"); opt:SetFrameStrata("DIALOG")
		opt:SetMovable(true); opt:EnableMouse(true); opt:RegisterForDrag("LeftButton")
		opt:SetScript("OnDragStart", opt.StartMoving); opt:SetScript("OnDragStop", opt.StopMovingOrSizing)
		tinsert(UISpecialFrames, "PintsTipsOptions")
		local title = opt:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); title:SetPoint("TOP", 0, -5); title:SetText("|cffd4a017Pint's|r Tips")
		local function head(y, s) local h = opt:CreateFontString(nil, "OVERLAY", "GameFontNormal"); h:SetPoint("TOPLEFT", 16, y); h:SetText(s) end
		head(-32, "Players")
		Check(16, -50, "Class-coloured names", "classColor"); Check(170, -50, "Titles", "title")
		Check(16, -72, "Guild and rank", "guild"); Check(170, -72, "Talents", "talents")
		Check(16, -94, "GearScore", "gearscore"); Check(170, -94, "Average item level", "ilvl")
		Check(16, -116, "What they're targeting", "target"); Check(170, -116, "Shift: talent trees (not in combat)", "talentPeek")
		Check(16, -138, "Show in combat", "inCombat"); Check(170, -138, "Kills, duels, time grouped", "unitHistory")
		head(-170, "Items")
		Check(16, -188, "Item level", "itemLevel"); Check(170, -188, "Item GearScore", "itemScore")
		Check(16, -210, "What it's used for", "usedFor"); Check(170, -210, "Count on each character", "counts")
		Check(16, -232, "Recipes: who knows / can learn", "recipeAlts"); Check(170, -232, "Item ID", "itemID")
		Check(16, -254, "Your notes and ratings", "notesTips"); Check(170, -254, "Added in WoW Forever", "foreverTag")
		Check(16, -276, "Compare: worn on the right, smaller, at the bottom", "compareRight")
		Check(170, -276, "Compare only while Shift is held", "compareShift")
		Check(16, -298, "Coloured tooltip frames", "rims"); Check(170, -298, "Gathering: skill needed", "gather")
		head(-330, "Character window")
		Check(16, -348, "GearScore and item level", "charFrame"); Check(170, -348, "Players: their zone", "zone")
		head(-380, "Where tooltips appear")
		local modes = { { "default", "Blizzard's corner" }, { "cursor", "At the cursor" }, { "fixed", "A spot I choose" } }
		local b = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); b:SetSize(150, 22); b:SetPoint("TOPLEFT", 16, -400)
		local mv = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); mv:SetSize(110, 22); mv:SetPoint("LEFT", b, "RIGHT", 6, 0); mv:SetText("Move spot")
		local function show() for _, m in ipairs(modes) do if m[1] == db.anchor then b:SetText(m[2]) end end; mv:SetShown(db.anchor == "fixed") end
		b:SetScript("OnClick", function()
			local i = 1; for k, m in ipairs(modes) do if m[1] == db.anchor then i = k end end
			db.anchor = modes[i % #modes + 1][1]; show(); if db.anchor ~= "fixed" then Mover(false) end
		end)
		mv:SetScript("OnClick", function() Mover(not (mover and mover:IsShown())) end)
		opt:HookScript("OnShow", show)
		opt:HookScript("OnHide", function() Mover(false) end)
		opt.taco = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); opt.taco:SetSize(200, 22); opt.taco:SetPoint("TOPLEFT", 16, -440)
		opt.taco:SetText("Switch TacoTip off"); opt.taco:SetScript("OnClick", function() PT.TacoOff() end)
		opt:HookScript("OnShow", function() opt.taco:SetShown(PT.TacoLoaded()) end)
		opt:Hide()
	end
	opt:SetShown(not opt:IsShown())
end
local function Loaded(a) if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(a) end return IsAddOnLoaded and IsAddOnLoaded(a) end
function PT.TacoLoaded() return Loaded("TacoTip") end
function PT.TacoOff()
	local off = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
	pcall(off, "TacoTip")
	Print("TacoTip switched off - /reload to finish.")
end

SLASH_PINTSTIPS1 = "/tips"
SLASH_PINTSTIPS2 = "/pintstips"
SlashCmdList.PINTSTIPS = function(msg)
	local raw = msg or ""   -- (as typed: a note's title or an item link keeps its capitals)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "talents" then if PT.TalentDump then PT.TalentDump() end
	elseif msg == "off-tacotip" then PT.TacoOff()
	elseif msg == "minimap" then if PT.ToggleMinimap then PT.ToggleMinimap() end
	elseif msg == "notes" then if PT.ToggleNoteList then PT.ToggleNoteList() end
	elseif msg == "starters" then if PT.ListStarters then PT.ListStarters() end
	elseif msg == "drops" then if PT.ToggleMobDrops then PT.ToggleMobDrops() end
	elseif msg == "gear" then if PT.ToggleGearPeek then PT.ToggleGearPeek() end
	elseif msg == "levelup" then if PT.ToggleLevelBanner then PT.ToggleLevelBanner() end
	elseif msg == "petlevel" then if PT.TogglePetLevel then PT.TogglePetLevel() end
	elseif msg == "pet" then if PT.TogglePetWindow then PT.TogglePetWindow() end
	elseif msg == "petbutton" then if PT.TogglePetButton then PT.TogglePetButton() end
	elseif msg == "petdebug" then if PT.PetDebug then PT.PetDebug() end
	elseif msg == "gsdebug" then PT.GSDebug()
	elseif msg == "cleanup" then if PT.Cleanup then PT.Cleanup() end
	elseif msg == "cleanup off" or msg == "cleanup on" then
		db.cleanupOnLogin = (msg == "cleanup on")
		print("|cffd4a017Pint's|r Tips: bag cleanup at login " .. (db.cleanupOnLogin and "on." or "off - /tips cleanup still opens it."))
	elseif msg == "cleanup reset" then
		if PintsTipsDB.cleanupIgnore then PintsTipsDB.cleanupIgnore[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")] = nil end
		print("|cffd4a017Pint's|r Tips: \"Never ask\" items forgotten for this character.")
	elseif msg:match("^note") then if PT.NoteCmd then PT.NoteCmd(raw:match("^%s*[Nn][Oo][Tt][Ee]%s*(.*)$")) end
	else PT.ToggleOptions() end
end

---------------------------------------------------------------- minimap button
do
	local NAME, ICON, ANGLE = "PintsTips", "Interface\\AddOns\\PintsTips\\Icon", 160
	local btn
	local function Tip(tt) tt:AddLine("Pint's Tips"); tt:AddLine("Click: options", 1, 1, 1); tt:AddLine("/tips minimap to hide", 0.5, 0.5, 0.5) end
	function PT.BuildMinimap()
		local store = db.minimap
		local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
		local Icon = LibStub and LibStub("LibDBIcon-1.0", true)
		if LDB and Icon then
			local obj = LDB:NewDataObject(NAME, { type = "launcher", text = "Pint's Tips", icon = ICON, OnClick = function() PT.ToggleOptions() end, OnTooltipShow = Tip })
			Icon:Register(NAME, obj, store); btn = { lib = Icon }; return
		end
		local b = CreateFrame("Button", NAME .. "MinimapButton", Minimap)
		b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
		b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
		local ic = b:CreateTexture(nil, "BACKGROUND"); ic:SetTexture(ICON); ic:SetSize(20, 20); ic:SetPoint("CENTER", 0, 1); ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local border = b:CreateTexture(nil, "OVERLAY"); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); border:SetSize(53, 53); border:SetPoint("TOPLEFT")
		local function Place() local a = math.rad(store.angle or ANGLE); b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a)) end
		Place()
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter(); local px, py = GetCursorPosition(); local s = Minimap:GetEffectiveScale()
			store.angle = math.deg(math.atan2(py / s - my, px / s - mx)); Place() end) end)
		b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
		b:SetScript("OnClick", function() PT.ToggleOptions() end)
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); Tip(GameTooltip); GameTooltip:Show() end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetShown(not store.hide); btn = b
	end
	function PT.ToggleMinimap()
		local store = db.minimap; store.hide = not store.hide
		if btn and btn.lib then if store.hide then btn.lib:Hide(NAME) else btn.lib:Show(NAME) end elseif btn then btn:SetShown(not store.hide) end
	end
end

-- (WoW Forever can hide a unit's GUID: then it counts as not the same unit)
local function SameGUID(u, g)
	local x = UnitGUID(u)
	if type(issecretvalue) == "function" and (issecretvalue(x) or issecretvalue(g)) then return false end
	return x ~= nil and x == g
end
-- Fill the world tooltip again (late gear, talents) - only while it's still showing the mob or player under the mouse,
-- and not once it's fading: re-setting a fading tooltip stopped the fade and left it stuck on the screen.
local function RefreshTip()
	if not GameTooltip:IsShown() or tipFading or not UnitExists("mouseover") then return end
	if GameTooltip:GetOwner() ~= UIParent then return end
	local ok, _, u = pcall(GameTooltip.GetUnit, GameTooltip)
	if not ok or not u or (type(issecretvalue) == "function" and issecretvalue(u)) then return end
	GameTooltip:SetUnit("mouseover")
end
-- and a watch: a world tooltip still up with nobody under the mouse a moment later goes away
do
	local gone, acc = 0, 0
	local w = CreateFrame("Frame")
	w:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.1 then return end
		local step = acc; acc = 0
		if UnitExists("mouseover") then tipFading = nil end   -- (a new mob or player under the mouse)
		if not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= UIParent or UnitExists("mouseover") then gone = 0; return end
		-- (a unit's tooltip - known from our own note on it: in battlegrounds and on WoW Forever the game may not say
		-- which unit a tooltip is for)
		if not GameTooltip.ptUnitTip then gone = 0; return end
		gone = gone + step
		if gone > 0.6 then gone = 0; GameTooltip:Hide() end
	end)
end
---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "INSPECT_READY", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED", "UNIT_INVENTORY_CHANGED" }) do ev:RegisterEvent(e) end
local charPending, tipPending
ev:SetScript("OnEvent", function(_, e, a1)
	if e == "ADDON_LOADED" and a1 == ADDON then
		PintsTipsDB = PintsTipsDB or {}
		db = PintsTipsDB
		for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = (type(v) == "table") and {} or v end end
		C_Timer.After(1, function() PT.ApplyCompare() end)
		PT.db = db
	elseif e == "PLAYER_LOGIN" then
		HookTooltips()
		PT.BuildMinimap()
		if PaperDollFrame then PaperDollFrame:HookScript("OnShow", PT.UpdateChar) end
		if PT.TacoLoaded() then Print("TacoTip is on too - /tips off-tacotip to switch it off, then /reload.") end
	elseif e == "INSPECT_READY" then
		if type(issecretvalue) == "function" and issecretvalue(a1) then return end
		local guid = a1
		local unit = inspecting and inspecting.guid == guid and inspecting.unit
		if not unit then
			for _, u in ipairs({ "mouseover", "target", "focus" }) do if SameGUID(u, guid) then unit = u end end
		end
		if unit and SameGUID(unit, guid) then
			local links, missing = ReadGear(unit)
			cache[guid] = { t = time(), links = links, missing = missing, talents = InspectTalents(), grid = PT.ReadGrid and PT.ReadGrid(true, unit), class = select(2, UnitClass(unit)) }
			-- the gear links sometimes come in a moment after INSPECT_READY: read them again shortly
			local u = unit
			for _, delay in ipairs({ 0.5, 1.5 }) do
				C_Timer.After(delay, function()
					local cc = cache[guid]
					if not cc or not SameGUID(u, guid) then return end
					local more = false
					local before = cc.missing
					local _, miss = ReadGear(u, cc.links)
					cc.missing = miss
					if miss ~= before then more = true end
					-- talents can come in late too
					if not cc.talents then cc.talents = InspectTalents(); more = more or cc.talents ~= nil end
					if not cc.grid and PT.ReadGrid then cc.grid = PT.ReadGrid(true, u); more = more or cc.grid ~= nil end
					if delay == 1.5 then cc.gridTried = true; more = true; if not cc.grid and PT.TalentFailed then PT.TalentFailed(u) end end
					if more and SameGUID("mouseover", guid) then RefreshTip() end
				end)
			end
			if InspectFrame and InspectFrame:IsShown() then UpdateInspect(guid) end
			if PT.dumpGUID == guid and PT.TalentDumpNow then PT.dumpGUID = nil; local du = unit; C_Timer.After(0.5, function() PT.TalentDumpNow(du) end) end
			if SameGUID("mouseover", guid) then RefreshTip() end
		end
		if inspecting and inspecting.guid == guid then
			inspecting = nil
			-- keep the inspect data a couple of seconds so the late gear links can still be read
			C_Timer.After(2, function()
				if not inspecting and not (InspectFrame and InspectFrame:IsShown()) and ClearInspectPlayer then ClearInspectPlayer() end
			end)
		end
	elseif e == "PLAYER_EQUIPMENT_CHANGED" or e == "GET_ITEM_INFO_RECEIVED" or (e == "UNIT_INVENTORY_CHANGED" and a1 == "player") then
		-- item data arriving can finish a "GearScore: reading..." line on the tooltip you're looking at
		if e == "GET_ITEM_INFO_RECEIVED" and not tipPending and GameTooltip:IsShown() and UnitIsPlayer("mouseover") and cache[SafeGUID("mouseover") or ""] then
			tipPending = true
			C_Timer.After(0.2, function() tipPending = nil; RefreshTip() end)
		end
		if not charPending then charPending = true; C_Timer.After(0.5, function() charPending = nil; if PaperDollFrame and PaperDollFrame:IsShown() then PT.UpdateChar() end end) end
	end
end)
