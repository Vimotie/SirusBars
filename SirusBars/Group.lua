-- Группа: отрицательные эффекты над фреймами тиммейтов с цветом по типу, подсветка рамки / подкраска фрейма по типу эффекта,
-- индикатор агро и число мобов на каждом тиммейте. Все позиции задаются привязкой к групповому фрейму (ep/bp/x/y).
-- Привязка к групповым фреймам клиента: PartyMemberFrame1..4, CompactPartyFrameMember1..5, CompactRaidFrameN, CompactRaidGroupNMemberM.
local ADDON, SP = ...
local S = SP.Style
local G = {}
SP.Group = G

local _, CLASS = UnitClass("player")
local PRIO = { Magic = 1, Curse = 2, Disease = 3, Poison = 4, other = 5 }
G.TYPES = { "Magic", "Curse", "Disease", "Poison", "other" }
G.TYPE_NAMES = { Magic = "Магия", Curse = "Проклятия", Disease = "Болезни", Poison = "Яды", other = "Прочие" }
-- что класс умеет снимать (приблизительно)
local DISPEL = { DRUID = { Curse = true, Poison = true }, MAGE = { Curse = true }, PALADIN = { Magic = true, Poison = true, Disease = true },
	PRIEST = { Magic = true, Disease = true }, SHAMAN = { Poison = true, Disease = true } }

local map, st = {}, {}

function G.Color(cat) return SP.db.grp.colors[cat] or SP.db.grp.colors.other end

local function FindFrames()
	local m = {}
	if SP.Frames and SP.Frames.Active() then
		for i = 1, 45 do
			local f = _G["SirusBarsUnit" .. i]
			if f and f:IsShown() and f.unit then m[f.unit] = f end
		end
		return m
	end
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
G.FindFrames = FindFrames
-- размер первого найденного фрейма (для превью в редакторе)
function G.SampleSize()
	if SP.Frames and SP.Frames.Active() then return SP.Frames.Size() end
	local m = FindFrames()
	for _, f in pairs(m) do
		local w, h = f:GetWidth(), f:GetHeight()
		if w and h and w > 20 and h > 10 then return w, h end
	end
	return 76, 38
end

local function Place(frame, uf, e)
	frame:ClearAllPoints()
	frame:SetPoint(e.ep, uf, e.bp, e.x, e.y)
end

---------------------------------------------------------------- создание частей
local function NewIcon(row)
	local b = CreateFrame("Frame", nil, row)
	b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat)
	b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	b.count = b:CreateFontString(nil, "OVERLAY"); b.count:SetFont(S.font, 10, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	return b
end

local function Parts(unit, uf)
	local p = st[unit]
	if not p then p = {}; st[unit] = p end
	if p.uf ~= uf then
		p.uf = uf
		p.row = CreateFrame("Frame", nil, uf); p.row:SetSize(1, 1); p.row.icons = {}
		p.dot = CreateFrame("Frame", nil, uf); p.dot.tex = p.dot:CreateTexture(nil, "OVERLAY"); p.dot.tex:SetAllPoints(); p.dot.tex:SetTexture(S.tex .. "rnd-fill"); p.dot:Hide()
		p.badge = CreateFrame("Frame", nil, uf); p.badge:SetSize(20, 14)
		p.badge.text = p.badge:CreateFontString(nil, "OVERLAY"); p.badge.text:SetFont(S.font, 12, "OUTLINE"); p.badge.text:SetPoint("CENTER"); p.badge:Hide()
		p.glow = CreateFrame("Frame", nil, uf); p.glow:SetAllPoints(uf); p.glow.t = {}
		for i = 1, 4 do p.glow.t[i] = p.glow:CreateTexture(nil, "OVERLAY"); p.glow.t[i]:SetTexture(S.flat) end
		p.glow:Hide()
		p.tint = CreateFrame("Frame", nil, uf); p.tint:SetAllPoints(uf); p.tint.tex = p.tint:CreateTexture(nil, "OVERLAY"); p.tint.tex:SetAllPoints(); p.tint.tex:SetTexture(S.flat); p.tint:Hide()
	end
	local lvl = uf:GetFrameLevel()
	p.row:SetFrameLevel(lvl + 6); p.dot:SetFrameLevel(lvl + 7); p.badge:SetFrameLevel(lvl + 7); p.glow:SetFrameLevel(lvl + 5); p.tint:SetFrameLevel(lvl + 2)
	return p
end

local function HideAll(p)
	if not p then return end
	p.row:Hide(); p.dot:Hide(); p.badge:Hide(); p.glow:Hide(); p.tint:Hide()
end

---------------------------------------------------------------- обновление
local list = {}
local function UpdateAura(unit)
	local g = SP.db.grp
	local d = g.debuffs
	local uf = map[unit]
	local p = st[unit]
	if not SP.On("group") or not uf or not UnitExists(unit) or not (d.on or g.glow.on or g.tint.on) then
		if p then p.row:Hide(); p.glow:Hide(); p.tint:Hide() end
		return
	end
	p = Parts(unit, uf)
	local n = 0
	local mine = DISPEL[CLASS]
	local top
	for i = 1, 40 do
		local name, _, icon, count, dtype, dur, exp = UnitAura(unit, i, "HARMFUL")
		if not name then break end
		local cat = PRIO[dtype or ""] and dtype or "other"
		if d[cat] and (not d.mineOnly or (mine and mine[dtype])) then
			n = n + 1
			local t = list[n] or {}; list[n] = t
			t.icon, t.count, t.dur, t.exp, t.cat = icon, count, dur, exp, cat
			if not top or PRIO[cat] < PRIO[top] then top = cat end
		end
	end
	for kk = n + 1, #list do list[kk] = nil end
	-- иконки
	if d.on then
		table.sort(list, function(a, b)
			if a.cat ~= b.cat then return PRIO[a.cat] < PRIO[b.cat] end
			local ea, eb = (a.exp and a.exp > 0) and a.exp or 1e9, (b.exp and b.exp > 0) and b.exp or 1e9
			return ea < eb
		end)
		local max = SP.Clamp(d.max, 1, 8)
		local cnt = math.min(n, max)
		local sz, gap = SP.Clamp(d.size, 10, 40), SP.Clamp(d.gap, 0, 8)
		p.row:SetSize(math.max(1, cnt * (sz + gap) - gap), sz)
		Place(p.row, uf, d)
		for i = 1, cnt do
			local b = p.row.icons[i] or NewIcon(p.row); p.row.icons[i] = b
			local t = list[i]
			b:SetSize(sz, sz); b:ClearAllPoints(); b:SetPoint("LEFT", p.row, "LEFT", (i - 1) * (sz + gap), 0)
			b.icon:SetTexture(t.icon)
			local c = G.Color(t.cat); b.border:SetVertexColor(c[1], c[2], c[3])
			b.count:SetText((t.count and t.count > 1) and t.count or "")
			if t.dur and t.dur > 0 and t.exp and t.exp > 0 then CooldownFrame_SetTimer(b.cd, t.exp - t.dur, t.dur, 1) else b.cd:Hide() end
			b:Show()
		end
		for i = cnt + 1, #p.row.icons do p.row.icons[i]:Hide() end
		if cnt > 0 then p.row:Show() else p.row:Hide() end
	else
		p.row:Hide()
	end
	-- подсветка рамки и подкраска по самому важному типу
	if top and g.glow.on then
		local c, th = G.Color(top), SP.Clamp(g.glow.thick, 1, 6)
		local T = p.glow.t
		T[1]:ClearAllPoints(); T[1]:SetPoint("TOPLEFT"); T[1]:SetPoint("TOPRIGHT"); T[1]:SetHeight(th)
		T[2]:ClearAllPoints(); T[2]:SetPoint("BOTTOMLEFT"); T[2]:SetPoint("BOTTOMRIGHT"); T[2]:SetHeight(th)
		T[3]:ClearAllPoints(); T[3]:SetPoint("TOPLEFT"); T[3]:SetPoint("BOTTOMLEFT"); T[3]:SetWidth(th)
		T[4]:ClearAllPoints(); T[4]:SetPoint("TOPRIGHT"); T[4]:SetPoint("BOTTOMRIGHT"); T[4]:SetWidth(th)
		for i = 1, 4 do T[i]:SetVertexColor(c[1], c[2], c[3], 1) end
		p.glow.pulse = g.glow.pulse; p.glow:Show()
	else
		p.glow:Hide()
	end
	if top and g.tint.on then
		local c = G.Color(top)
		p.tint.tex:SetVertexColor(c[1], c[2], c[3], SP.Clamp(g.tint.alpha, 0.05, 0.8)); p.tint:Show()
	else
		p.tint:Hide()
	end
end

local function UpdateAggro(unit)
	local a = SP.db.grp.aggro
	local uf, p = map[unit], st[unit]
	if not a.on or not SP.On("group") or not uf or not UnitExists(unit) then if p then p.dot:Hide() end return end
	p = Parts(unit, uf)
	local s = UnitThreatSituation(unit)
	if s and s >= 1 then
		local c = (s == 3) and S.bad or S.warn
		p.dot.tex:SetVertexColor(c[1], c[2], c[3], 1)
		p.dot:SetSize(SP.Clamp(a.size, 6, 30), SP.Clamp(a.size, 6, 30)); Place(p.dot, uf, a); p.dot:Show()
	else
		p.dot:Hide()
	end
end

local function UpdateMobs()
	local m = SP.db.grp.mobs
	local on = m.on and SP.On("group")
	for unit, uf in pairs(map) do
		local p = st[unit]
		if on then
			local n = 0
			for f in pairs(SP.active) do
				local u = f.unit
				if u and UnitCanAttack("player", u) and not UnitIsDead(u) then
					local t = u .. "target"
					if UnitExists(t) and UnitIsUnit(t, unit) then n = n + 1 end
				end
			end
			p = Parts(unit, uf)
			if n > 0 then
				local c = n >= 3 and S.bad or (n == 2 and S.warn or S.gold)
				p.badge.text:SetFont(S.font, SP.Clamp(m.size, 8, 28), "OUTLINE")
				p.badge.text:SetTextColor(c[1], c[2], c[3]); p.badge.text:SetText(n); Place(p.badge, uf, m); p.badge:Show()
			else
				p.badge:Hide()
			end
		elseif p then
			p.badge:Hide()
		end
	end
end

---------------------------------------------------------------- вид самой рамки (CompactUnitFrame)
-- Элементы рамки по рекону GROUP_FRAME_ANATOMY.md (healthBar.name, healthBar.statusText, healthBar.roleIcon, healthBar.raidTargetIcon,
-- Buff1..3, Debuff1..3, DispelDebuff1..3, CenterStatusIcon, readyCheckIcon, powerBar, aggroHighlight, selectionHighlight, границы).
-- Позиции Blizzard ставит в DefaultCompactUnitFrameSetup, поэтому после него применяем свои. Всё — только вне боя.
-- Элемент меняется только после того, как пользователь его тронул (custom): иначе остаётся положение игры.
local function CN(f, suffix) local n = f.GetName and f:GetName(); return n and _G[n .. suffix] or nil end
local function Row(f, array, suffix)
	local t = {}
	local src = f[array]
	if type(src) ~= "table" then src = nil end
	for i = 1, 3 do t[i] = (src and src[i]) or CN(f, suffix .. i) end
	return t
end
local RES = {
	name   = function(f) return f.name or (f.healthBar and f.healthBar.name) or CN(f, "Name") end,
	status = function(f) return f.statusText or (f.healthBar and f.healthBar.statusText) or CN(f, "StatusText") end,
	role   = function(f) return f.roleIcon or (f.healthBar and f.healthBar.roleIcon) or CN(f, "RoleIcon") end,
	mark   = function(f) return f.raidTargetIcon or (f.healthBar and f.healthBar.raidTargetIcon) or CN(f, "RaidTargetIcon") end,
	center = function(f) return f.centerStatusIcon or f.CenterStatusIcon or CN(f, "CenterStatusIcon") end,
	ready  = function(f) return f.readyCheckIcon or CN(f, "ReadyCheckIcon") end,
}
local ROWS = { buffs = { "buffFrames", "Buff" }, stdDebuffs = { "debuffFrames", "Debuff" }, dispel = { "dispelDebuffFrames", "DispelDebuff" } }
local function FrameObj(f, key) if RES[key] then return RES[key](f) end end
G.FrameObj = FrameObj

local function SetAlphaSafe(o, a) local t = type(o); if (t == "table" or t == "userdata") and o.SetAlpha then o:SetAlpha(a) end end

local function Skin(f)
	local g = SP.db and SP.db.grp.frame
	if not g or not g.on or not SP.On("group") or not f or not f.GetWidth or (SP.Frames and SP.Frames.Active()) then return end
	local u = f.displayedUnit or f.unit
	if type(u) ~= "string" or not (u == "player" or u:find("^party%d$") or u:find("^raid%d+$")) then return end -- только рамки игроков, не питомцев
	if InCombatLockdown() then G.pendingSkin = true; return end
	-- размер: ширина и высота независимы (0 = как в профиле Blizzard)
	if g.width > 0 or g.height > 0 then
		f:SetSize(g.width > 0 and g.width or f:GetWidth(), g.height > 0 and g.height or f:GetHeight())
	end
	local w = f:GetWidth() or 76
	local function place(key, kind)
		local e = g[key]
		if kind == "row" then
			local icons = Row(f, ROWS[key][1], ROWS[key][2])
			for i = 1, 3 do SetAlphaSafe(icons[i], e.on and 1 or 0) end
			if e.custom and icons[1] then
				local left = e.ep:find("RIGHT") ~= nil
				icons[1]:ClearAllPoints(); icons[1]:SetPoint(e.ep, f, e.bp, e.x, e.y)
				for i = 1, 3 do
					if icons[i] then
						icons[i]:SetSize(e.size, e.size)
						if i > 1 and icons[i - 1] then
							icons[i]:ClearAllPoints()
							icons[i]:SetPoint(left and "RIGHT" or "LEFT", icons[i - 1], left and "LEFT" or "RIGHT", left and -e.gap or e.gap, 0)
						end
					end
				end
			end
			return
		end
		local o = FrameObj(f, key)
		if not o then return end
		SetAlphaSafe(o, e.on and 1 or 0)
		if not e.custom then return end
		o:ClearAllPoints(); o:SetPoint(e.ep, f, e.bp, e.x, e.y)
		if kind == "text" then
			local path, _, flags = o:GetFont()
			o:SetFont(path or S.font, e.size, flags)
			local mw = (e.maxw and e.maxw > 0) and e.maxw or math.max(20, w - 8)
			o:SetWidth(mw); o:SetHeight(e.size + 3); o:SetJustifyH(SP.Horiz(e.ep))
		else
			o:SetSize(e.size, e.size)
		end
	end
	place("name", "text"); place("status", "text")
	place("role", "icon"); place("mark", "icon"); place("center", "icon"); place("ready", "icon")
	place("buffs", "row"); place("stdDebuffs", "row"); place("dispel", "row")
	-- переключатели без позиции
	SetAlphaSafe(f.powerBar, g.power.on and 1 or 0)
	local hl = g.hl
	local agg = f.aggroHighlight or (f.healthBar and f.healthBar.aggroHighlight) or CN(f, "AggroHighlight")
	SetAlphaSafe(agg, hl.aggro and 1 or 0)
	SetAlphaSafe(f.selectionHighlight or CN(f, "SelectionHighlight"), hl.select and 1 or 0)
	for _, n in ipairs({ "horizTopBorder", "horizBottomBorder", "horizDivider", "vertLeftBorder", "vertRightBorder" }) do
		SetAlphaSafe(f[n] or CN(f, n:sub(1, 1):upper() .. n:sub(2)), hl.borders and 1 or 0)
	end
	-- текстура полос: применяется один раз на режим (не при каждом обновлении)
	local mode = g.tex or "off"
	if mode ~= (f.sbTex or "off") then
		f.sbTex = mode -- сначала фиксируем режим: настройка Blizzard вызывает наш хук повторно
		if mode == "off" then
			if _G.DefaultCompactUnitFrameSetup then pcall(_G.DefaultCompactUnitFrameSetup, f) end
		else
			local tex = (mode == "flat") and S.flat or S.bar
			if f.healthBar and f.healthBar.SetStatusBarTexture then f.healthBar:SetStatusBarTexture(tex) end
			if f.powerBar and f.powerBar.SetStatusBarTexture then f.powerBar:SetStatusBarTexture(tex) end
		end
	end
end

local function Relayout()
	if _G.CompactRaidFrameContainer_TryUpdate then pcall(_G.CompactRaidFrameContainer_TryUpdate) end
	local cp = _G.CompactPartyFrame
	if cp and _G.CompactRaidGroup_UpdateLayout then pcall(_G.CompactRaidGroup_UpdateLayout, cp) end
end

-- вернуть вид Blizzard: повторить их настройку рамки
function G.RestoreAll()
	if InCombatLockdown() then G.pendingRestore = true; return end
	for _, f in pairs(FindFrames()) do
		if _G.DefaultCompactUnitFrameSetup then pcall(_G.DefaultCompactUnitFrameSetup, f) end
		if _G.CompactUnitFrame_UpdateAll then pcall(_G.CompactUnitFrame_UpdateAll, f) end
		f.sbTex = nil
	end
	Relayout()
end

-- применить ко всем найденным рамкам (вне боя); при возврате к «как в профиле» сначала восстанавливаем настройку Blizzard
local lastSize
function G.SkinAll()
	if not SP.db or (SP.Frames and SP.Frames.Active()) then return end
	if InCombatLockdown() then G.pendingSkin = true; return end
	local g = SP.db.grp.frame
	local sig = g.width .. "x" .. g.height
	if lastSize and lastSize ~= sig and (g.width == 0 or g.height == 0) then
		for _, f in pairs(FindFrames()) do if _G.DefaultCompactUnitFrameSetup then pcall(_G.DefaultCompactUnitFrameSetup, f) end end
	end
	lastSize = sig
	for _, f in pairs(FindFrames()) do Skin(f) end
	Relayout()
end
if hooksecurefunc then
	if _G.DefaultCompactUnitFrameSetup then hooksecurefunc("DefaultCompactUnitFrameSetup", function(f) if SP.db then Skin(f) end end) end
	if _G.CompactUnitFrame_UpdateAll then hooksecurefunc("CompactUnitFrame_UpdateAll", function(f) if SP.db and SP.db.grp.frame.on then Skin(f) end end) end
end

function G.Refresh()
	if not SP.db then return end
	map = FindFrames()
	for unit, p in pairs(st) do if not map[unit] then HideAll(p) end end
	for unit in pairs(map) do UpdateAura(unit); UpdateAggro(unit) end
	UpdateMobs()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("UNIT_AURA"); ev:RegisterEvent("PARTY_MEMBERS_CHANGED"); ev:RegisterEvent("RAID_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD"); ev:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE"); ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "UNIT_AURA" then
		if map[unit] then UpdateAura(unit) end
	elseif e == "PLAYER_REGEN_ENABLED" then
		if G.pendingRestore then G.pendingRestore = false; G.RestoreAll() end
		if G.pendingSkin then G.pendingSkin = false; G.SkinAll() end
	elseif e == "UNIT_THREAT_SITUATION_UPDATE" then
		for u in pairs(map) do UpdateAggro(u) end
	else
		G.Refresh()
	end
end)
local acc, acc2, t0 = 0, 0, 0
ev:SetScript("OnUpdate", function(_, el)
	if not SP.db then return end
	acc = acc + el; acc2 = acc2 + el; t0 = t0 + el
	local g = SP.db.grp
	if g.glow.on then
		local a = 0.55 + 0.45 * math.sin(t0 * 5)
		for _, p in pairs(st) do if p.glow:IsShown() then p.glow:SetAlpha(p.glow.pulse and a or 1) end end
	end
	if acc2 >= 0.3 then acc2 = 0; if g.mobs.on then UpdateMobs() end end
	if acc >= 1 then
		acc = 0
		if g.debuffs.on or g.glow.on or g.tint.on or g.aggro.on or g.mobs.on then G.Refresh() end
	end
end)
local lastOn
SP:OnApply(function()
	G.Refresh()
	local on = SP.db.grp.frame.on and SP.On("group")
	if on then G.SkinAll() elseif lastOn then G.RestoreAll() end
	lastOn = on
end)
