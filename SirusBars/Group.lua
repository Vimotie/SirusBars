-- Группа: отрицательные эффекты над фреймами тиммейтов (с подсветкой по типу) и число мобов на каждом тиммейте.
-- Привязка к стандартным групповым фреймам клиента: PartyMemberFrame1..4, CompactPartyFrameMember1..5, CompactRaidFrameN, CompactRaidGroupNMemberM.
local ADDON, SP = ...
local S = SP.Style
local G = {}
SP.Group = G

local _, CLASS = UnitClass("player")
local COLORS = { Magic = { 0.20, 0.60, 1.00 }, Curse = { 0.70, 0.25, 0.90 }, Disease = { 0.65, 0.45, 0.15 },
	Poison = { 0.10, 0.80, 0.20 }, other = { 0.85, 0.15, 0.15 } }
G.COLORS = COLORS
local PRIO = { Magic = 1, Curse = 2, Disease = 3, Poison = 4, other = 5 }
-- что класс умеет снимать (приблизительно, для режима «только снимаемое мной»)
local DISPEL = { DRUID = { Curse = true, Poison = true }, MAGE = { Curse = true }, PALADIN = { Magic = true, Poison = true, Disease = true },
	PRIEST = { Magic = true, Disease = true }, SHAMAN = { Poison = true, Disease = true } }

local map, rows, badges = {}, {}, {}

local function FindFrames()
	local m = {}
	local function try(f)
		if f and f.IsShown and f:IsShown() then
			local u = f.displayedUnit or f.unit or (f.GetAttribute and f:GetAttribute("unit"))
			if type(u) == "string" and (u == "player" or u:find("^party%d$") or u:find("^raid%d+$")) and not m[u] then m[u] = f end
		end
	end
	for i = 1, 4 do try(_G["PartyMemberFrame" .. i]) end
	for i = 1, 5 do try(_G["CompactPartyFrameMember" .. i]) end
	for i = 1, 40 do try(_G["CompactRaidFrame" .. i]) end
	for g = 1, 8 do for mm = 1, 5 do try(_G["CompactRaidGroup" .. g .. "Member" .. mm]) end end
	return m
end

---------------------------------------------------------------- отрицательные эффекты
local function NewIcon(row)
	local b = CreateFrame("Frame", nil, row)
	b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat)
	b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	b.count = b:CreateFontString(nil, "OVERLAY"); b.count:SetFont(S.font, 10, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	return b
end

local list = {}
local function UpdateUnit(unit)
	local db = SP.db.grp.debuffs
	local uf, row = map[unit], rows[unit]
	if not db.on or not SP.db.enabled or not uf or not UnitExists(unit) then
		if row then row:Hide() end
		return
	end
	if not row then
		row = CreateFrame("Frame", nil, uf); row:SetSize(1, 1); row.icons = {}
		rows[unit] = row
	end
	if row.uf ~= uf then row:SetParent(uf); row.uf = uf end
	row:SetFrameLevel(uf:GetFrameLevel() + 6)
	local n = 0
	local mine = DISPEL[CLASS]
	for i = 1, 40 do
		local name, _, icon, count, dtype, dur, exp = UnitAura(unit, i, "HARMFUL")
		if not name then break end
		local cat = PRIO[dtype or ""] and dtype or "other"
		if db[cat] and (not db.mineOnly or (mine and mine[dtype])) then
			n = n + 1
			local t = list[n] or {}; list[n] = t
			t.icon, t.count, t.dur, t.exp, t.cat = icon, count, dur, exp, cat
		end
	end
	for k = n + 1, #list do list[k] = nil end
	table.sort(list, function(a, b)
		if a.cat ~= b.cat then return PRIO[a.cat] < PRIO[b.cat] end
		local ea, eb = (a.exp and a.exp > 0) and a.exp or 1e9, (b.exp and b.exp > 0) and b.exp or 1e9
		return ea < eb
	end)
	local max = SP.Clamp(db.max, 1, 8)
	if n > max then n = max end
	local sz = SP.Clamp(db.size, 12, 40)
	row:ClearAllPoints()
	if db.pos == "below" then row:SetPoint("TOPLEFT", uf, "BOTTOMLEFT", 2, -3) else row:SetPoint("BOTTOMLEFT", uf, "TOPLEFT", 2, 3) end
	for i = 1, n do
		local b = row.icons[i] or NewIcon(row); row.icons[i] = b
		local t = list[i]
		b:SetSize(sz, sz); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", (i - 1) * (sz + 4), 0)
		b.icon:SetTexture(t.icon)
		local c = COLORS[t.cat]; b.border:SetVertexColor(c[1], c[2], c[3])
		b.count:SetText((t.count and t.count > 1) and t.count or "")
		if t.dur and t.dur > 0 and t.exp and t.exp > 0 then CooldownFrame_SetTimer(b.cd, t.exp - t.dur, t.dur, 1) else b.cd:Hide() end
		b:Show()
	end
	for i = n + 1, #row.icons do row.icons[i]:Hide() end
	row:Show()
end

---------------------------------------------------------------- мобы на тиммейтах
local function UpdateMobs()
	local on = SP.db.grp.mobs.on and SP.db.enabled
	for unit, uf in pairs(map) do
		local b = badges[unit]
		if on then
			local n = 0
			for f in pairs(SP.active) do
				local u = f.unit
				if u and UnitCanAttack("player", u) and not UnitIsDead(u) then
					local t = u .. "target"
					if UnitExists(t) and UnitIsUnit(t, unit) then n = n + 1 end
				end
			end
			if not b then
				b = CreateFrame("Frame", nil, uf); b:SetSize(20, 14)
				b.text = b:CreateFontString(nil, "OVERLAY"); b.text:SetFont(S.font, 12, "OUTLINE"); b.text:SetPoint("CENTER")
				badges[unit] = b
			end
			if b.uf ~= uf then b:SetParent(uf); b.uf = uf end
			b:SetFrameLevel(uf:GetFrameLevel() + 7)
			b:ClearAllPoints(); b:SetPoint("TOPRIGHT", uf, "TOPRIGHT", -2, -2)
			if n > 0 then
				local c = n >= 3 and S.bad or (n == 2 and S.warn or S.gold)
				b.text:SetTextColor(c[1], c[2], c[3]); b.text:SetText(n); b:Show()
			else
				b:Hide()
			end
		elseif b then
			b:Hide()
		end
	end
	for unit, b in pairs(badges) do if not map[unit] then b:Hide() end end
end

function G.Refresh()
	if not SP.db then return end
	map = FindFrames()
	for unit, row in pairs(rows) do if not map[unit] then row:Hide() end end
	for unit in pairs(map) do UpdateUnit(unit) end
	UpdateMobs()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("UNIT_AURA"); ev:RegisterEvent("PARTY_MEMBERS_CHANGED"); ev:RegisterEvent("RAID_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "UNIT_AURA" then
		if map[unit] then UpdateUnit(unit) end
	else
		G.Refresh()
	end
end)
local acc, acc2 = 0, 0
ev:SetScript("OnUpdate", function(_, el)
	if not SP.db then return end
	acc = acc + el; acc2 = acc2 + el
	if acc2 >= 0.3 then acc2 = 0; UpdateMobs() end
	if acc >= 1 then
		acc = 0
		if SP.db.grp.debuffs.on or SP.db.grp.mobs.on then G.Refresh() end
	end
end)
SP:OnApply(G.Refresh)
