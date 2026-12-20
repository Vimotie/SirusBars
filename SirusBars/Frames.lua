-- Собственные групповые рамки SirusBars: заменяют рамки Blizzard (CompactRaidFrameContainer, PartyMemberFrame1-4).
-- Рамки — защищённые кнопки SecureUnitButtonTemplate (клик = цель), видимость задаёт RegisterStateDriver (работает и в бою).
-- Элементы (имя, статус, роль, метка, готовность, баффы, дебаффы, снимаемые, ресурс) берут положение из db.grp.frame.<элемент>.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local F = {}
SP.Frames = F

local MAXN = 45
local floor = math.floor
local btns, cont, grip, pending = {}, nil, nil, false
local hider = CreateFrame("Frame"); hider:Hide()
local _, MYCLASS = UnitClass("player")
local DISPEL = { DRUID = { Curse = true, Poison = true }, MAGE = { Curse = true }, PALADIN = { Magic = true, Poison = true, Disease = true },
	PRIEST = { Magic = true, Disease = true }, SHAMAN = { Poison = true, Disease = true } }
local ROLE = { TANK = { 0, 19 / 64, 22 / 64, 41 / 64 }, HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 }, DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 } }
local READY = { ready = "Interface\\RaidFrame\\ReadyCheck-Ready", notready = "Interface\\RaidFrame\\ReadyCheck-NotReady", waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting" }

local function Cfg() return SP.db.grp.frame end
function F.Active() return SP.db and SP.On("group") and Cfg().own and #btns > 0 end
function F.Size()
	local c = Cfg()
	return (c.width and c.width > 0) and c.width or 90, (c.height and c.height > 0) and c.height or 40
end

---------------------------------------------------------------- создание
local function Fs(parent, size)
	local fs = parent:CreateFontString(nil, "OVERLAY"); fs:SetFont(S.font, size or 10, "OUTLINE"); return fs
end

local function AuraRow(parent, n)
	local row = {}
	for i = 1, n do
		local a = CreateFrame("Frame", nil, parent)
		a.border = a:CreateTexture(nil, "BACKGROUND"); a.border:SetTexture(S.flat)
		a.border:SetPoint("TOPLEFT", -1, 1); a.border:SetPoint("BOTTOMRIGHT", 1, -1)
		a.icon = a:CreateTexture(nil, "ARTWORK"); a.icon:SetAllPoints(); a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		a.cd = CreateFrame("Cooldown", nil, a, "CooldownFrameTemplate"); a.cd:SetAllPoints(); a.cd.noCooldownCount = true
		a:Hide()
		row[i] = a
	end
	return row
end

local function Build(i)
	local unit = (i == 1) and "player" or (i <= 5 and ("party" .. (i - 1)) or ("raid" .. (i - 5)))
	local b = CreateFrame("Button", "SirusBarsUnit" .. i, cont, "SecureUnitButtonTemplate")
	b.unit, b.displayedUnit = unit, unit
	b:SetAttribute("unit", unit); b:SetAttribute("type1", "target")
	b:RegisterForClicks("AnyUp")
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(0.03, 0.03, 0.04, 0.85)
	b.hp = CreateFrame("StatusBar", nil, b); b.hp:SetMinMaxValues(0, 1)
	b.pw = CreateFrame("StatusBar", nil, b); b.pw:SetMinMaxValues(0, 1)
	b.pwBack = b.pw:CreateTexture(nil, "BACKGROUND"); b.pwBack:SetAllPoints(); b.pwBack:SetTexture(0, 0, 0, 0.5)
	b.bev = UI.Bevel(b, 2)
	b.hl = CreateFrame("Frame", nil, b); b.hl:SetAllPoints(); b.hl:SetBackdrop({ edgeFile = S.flat, edgeSize = 2 }); b.hl:Hide()
	b.top = CreateFrame("Frame", nil, b); b.top:SetAllPoints()
	b.name, b.status = Fs(b.top, 10), Fs(b.top, 10)
	b.role, b.mark, b.center, b.ready = b.top:CreateTexture(nil, "OVERLAY"), b.top:CreateTexture(nil, "OVERLAY"),
		b.top:CreateTexture(nil, "OVERLAY"), b.top:CreateTexture(nil, "OVERLAY")
	b.role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
	b.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	b.center:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez")
	b.buffs, b.debuffs, b.disp = AuraRow(b.top, 3), AuraRow(b.top, 3), AuraRow(b.top, 3)
	b:SetScript("OnEnter", function(self) GameTooltip_SetDefaultAnchor(GameTooltip, self); GameTooltip:SetUnit(self.unit); GameTooltip:Show() end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:Hide()
	return b
end

---------------------------------------------------------------- оформление и раскладка
local function Place(o, e, parent)
	o:ClearAllPoints(); o:SetPoint(e.ep, parent, e.bp, e.x, e.y)
end

local function PlaceAuras(row, e, parent)
	local left = e.ep:find("RIGHT") ~= nil
	for i, a in ipairs(row) do
		a:SetSize(e.size, e.size); a:ClearAllPoints()
		a:SetPoint(e.ep, parent, e.bp, e.x + (left and -1 or 1) * (i - 1) * (e.size + e.gap + 2), e.y)
	end
end

local function Style(b)
	local c = Cfg()
	local w, h = F.Size()
	b:SetSize(w, h)
	local ph = c.power.on and 4 or 0
	local tex = (c.tex == "flat") and S.flat or S.bar
	b.hp:SetStatusBarTexture(tex); b.pw:SetStatusBarTexture(tex)
	b.hp:ClearAllPoints(); b.hp:SetPoint("TOPLEFT", 2, -2); b.hp:SetPoint("BOTTOMRIGHT", -2, 2 + ph)
	b.pw:ClearAllPoints(); b.pw:SetPoint("BOTTOMLEFT", 2, 2); b.pw:SetPoint("BOTTOMRIGHT", -2, 2); b.pw:SetHeight(math.max(1, ph))
	if c.power.on then b.pw:Show() else b.pw:Hide() end
	b.bev:Set(2)
	b.hl:SetBackdrop({ edgeFile = S.flat, edgeSize = 2 })
	local lvl = b:GetFrameLevel()
	b.hp:SetFrameLevel(lvl + 1); b.pw:SetFrameLevel(lvl + 1); b.hl:SetFrameLevel(lvl + 4); b.top:SetFrameLevel(lvl + 6)
	b.name:SetFont(S.font, c.name.size, "OUTLINE"); Place(b.name, c.name, b)
	b.status:SetFont(S.font, c.status.size, "OUTLINE"); Place(b.status, c.status, b)
	for _, k in ipairs({ "role", "mark", "center", "ready" }) do
		local e = c[k]
		b[k]:SetSize(e.size, e.size); Place(b[k], e, b)
	end
	PlaceAuras(b.buffs, c.buffs, b); PlaceAuras(b.debuffs, c.stdDebuffs, b); PlaceAuras(b.disp, c.dispel, b)
	b.styled = true
	b.cm, b.cv, b.ck, b.nk, b.st, b.al, b.rl, b.mk, b.rd, b.ce, b.hk, b.pm, b.pv, b.pt = nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
	b.nameOn, b.stOn, b.bOn, b.dOn, b.xOn = nil, nil, nil, nil, nil
end

local function Layout()
	if InCombatLockdown() then pending = true; return end
	pending = false
	local c = Cfg()
	local w, h = F.Size()
	local gap = 3
	SP:PlacePos(cont, c.pos)
	local raid = (GetNumRaidMembers and GetNumRaidMembers() or 0) > 0
	local counts = {}
	for i = 1, MAXN do
		local b = btns[i]
		Style(b)
		local col, row
		if i <= 5 then col, row = 0, i - 1
		else
			local sg = 1
			if raid and GetRaidRosterInfo then sg = select(3, GetRaidRosterInfo(i - 5)) or 1 end
			counts[sg] = (counts[sg] or 0) + 1
			col, row = sg - 1, counts[sg] - 1
		end
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", cont, "TOPLEFT", col * (w + gap), -row * (h + gap))
	end
	cont:SetSize(raid and 8 * (w + gap) or (w + gap), raid and 5 * (h + gap) or 5 * (h + gap))
	if grip then
		grip:ClearAllPoints(); grip:SetPoint("BOTTOMLEFT", cont, "TOPLEFT", 0, 2)
		if c.unlock then grip:Show() else grip:Hide() end
	end
end

local function Drivers(on)
	local solo = Cfg().solo
	for i = 1, MAXN do
		local b = btns[i]
		UnregisterStateDriver(b, "visibility")
		if on then
			local cond
			if i == 1 then cond = solo and "[@raid1,exists] hide; show" or "[@raid1,exists] hide; [@party1,exists] show; hide"
			elseif i <= 5 then cond = "[@raid1,exists] hide; [@party" .. (i - 1) .. ",exists] show; hide"
			else cond = "[@raid" .. (i - 5) .. ",exists] show; hide" end
			RegisterStateDriver(b, "visibility", cond)
		else
			b:Hide()
		end
	end
end

local function HideBlizz(on)
	local list = { _G.CompactRaidFrameContainer, _G.PartyMemberFrame1, _G.PartyMemberFrame2, _G.PartyMemberFrame3, _G.PartyMemberFrame4 }
	for _, f in pairs(list) do
		if on then
			if not f.SBParent then f.SBParent = f:GetParent(); f:SetParent(hider) end
		elseif f.SBParent then
			f:SetParent(f.SBParent); f.SBParent = nil
		end
	end
end

function F.Apply()
	if not SP.db then return end
	if InCombatLockdown() then pending = true; return end
	pending = false
	if not cont and not (SP.On("group") and Cfg().own) then return end
	if not cont then
		cont = CreateFrame("Frame", "SirusBarsGroupFrames", UIParent); cont:SetSize(100, 100)
		cont:SetMovable(true); cont:SetClampedToScreen(true)
		for i = 1, MAXN do btns[i] = Build(i) end
		grip = CreateFrame("Frame", "SirusBarsGroupGrip", cont); grip:SetSize(18, 12); grip:EnableMouse(true); grip:RegisterForDrag("LeftButton")
		grip.t = grip:CreateTexture(nil, "BACKGROUND"); grip.t:SetAllPoints(); grip.t:SetTexture(S.gold[1], S.gold[2], S.gold[3], 0.9)
		grip:SetScript("OnDragStart", function() cont:StartMoving() end)
		grip:SetScript("OnDragStop", function()
			cont:StopMovingOrSizing()
			local p = Cfg().pos
			local pt, _, rel, x, y = cont:GetPoint()
			p.point, p.rel, p.x, p.y = pt, rel, x, y
		end)
		grip:Hide()
		SP:RegisterElement("SirusBarsGroupFrames", "SirusBars: групповые рамки")
	end
	local on = SP.On("group") and Cfg().own
	if on then
		Layout(); Drivers(true); HideBlizz(true)
	else
		Drivers(false); HideBlizz(false); grip:Hide()
	end
end

---------------------------------------------------------------- обновление
local function Role(unit)
	if not UnitGroupRolesAssigned then return nil end
	local a, b, c = UnitGroupRolesAssigned(unit)
	if type(a) == "string" then return ROLE[a] and a or nil end
	if a then return "TANK" elseif b then return "HEALER" elseif c then return "DAMAGER" end
end

local function Auras(row, unit, filter, e, mode, G)
	local n = 0
	local mine = DISPEL[MYCLASS]
	for i = 1, 40 do
		local name, _, icon, count, dtype, dur, exp = UnitAura(unit, i, filter)
		if not name then break end
		local ok = true
		if mode == "dispel" then ok = dtype and mine and mine[dtype] end
		if ok then
			n = n + 1
			local a = row[n]
			if not a then break end
			a.icon:SetTexture(icon)
			local r, g, b = 0.1, 0.1, 0.1
			if mode ~= "buff" then r, g, b = G.Color(dtype and dtype ~= "" and dtype or "other") end
			a.border:SetVertexColor(r, g, b, 1)
			if dur and dur > 0 and exp and exp > 0 then
				if a.exp ~= exp then a.exp = exp; a.cd:SetCooldown(exp - dur, dur) end
				a.cd:Show()
			else a.exp = nil; a.cd:Hide() end
			a:Show()
			if n >= #row then break end
		end
	end
	for k = n + 1, #row do row[k]:Hide() end
end

local function UpdateOne(b, doAuras)
	local c = Cfg()
	local unit = b.unit
	if not UnitExists(unit) then return end
	local connected, dead = UnitIsConnected(unit), UnitIsDeadOrGhost(unit)
	local hp, hpm = UnitHealth(unit), UnitHealthMax(unit)
	if b.cm ~= hpm then b.cm = hpm; b.hp:SetMinMaxValues(0, hpm > 0 and hpm or 1) end
	if b.cv ~= hp then b.cv = hp; b.hp:SetValue(hp) end
	local _, class = UnitClass(unit)
	local ckey = (not connected or dead) and "x" or class or "n"
	if b.ck ~= ckey then
		b.ck = ckey
		local r, g, bl = 0.2, 0.75, 0.3
		if ckey == "x" then r, g, bl = 0.45, 0.45, 0.45 elseif class then r, g, bl = SP.ClassColor(class) end
		b.hp:SetStatusBarColor(r, g, bl); b.name:SetTextColor(r, g, bl)
	end
	if c.power.on then
		local pm, pv, pt = UnitPowerMax(unit), UnitPower(unit), UnitPowerType(unit)
		if b.pm ~= pm then b.pm = pm; b.pw:SetMinMaxValues(0, pm > 0 and pm or 1) end
		if b.pv ~= pv then b.pv = pv; b.pw:SetValue(pv) end
		if b.pt ~= pt then
			b.pt = pt
			local pr, pg, pb = 0.2, 0.4, 1
			if pt == 1 then pr, pg, pb = 0.9, 0.15, 0.15 elseif pt == 3 then pr, pg, pb = 1, 0.85, 0.1 elseif pt == 6 then pr, pg, pb = 0.3, 0.8, 1 end
			b.pw:SetStatusBarColor(pr, pg, pb)
		end
	end
	if c.name.on then
		local nm = UnitName(unit) or ""
		local key = nm .. (c.name.maxw or 0) .. b:GetWidth()
		if b.nk ~= key then
			b.nk = key
			SP.SetTrunc(b.name, nm, (c.name.maxw and c.name.maxw > 0) and c.name.maxw or (b:GetWidth() - 8))
		end
		if not b.nameOn then b.nameOn = true; b.name:Show() end
	elseif b.nameOn ~= false then b.nameOn = false; b.name:Hide() end
	if c.status.on then
		local txt
		if not connected then txt = "Не в сети"
		elseif UnitIsGhost(unit) then txt = "Дух"
		elseif dead then txt = "Мёртв"
		else txt = (hpm > 0) and (floor(hp * 100 / hpm + 0.5) .. "%") or "" end
		if b.st ~= txt then b.st = txt; b.status:SetText(txt) end
		if not b.stOn then b.stOn = true; b.status:Show() end
	elseif b.stOn ~= false then b.stOn = false; b.status:Hide() end
	local role = c.role.on and Role(unit) or false
	if b.rl ~= role then b.rl = role; if role then b.role:SetTexCoord(unpack(ROLE[role])); b.role:Show() else b.role:Hide() end end
	local mk = c.mark.on and GetRaidTargetIndex(unit) or false
	if b.mk ~= mk then b.mk = mk; if mk then SetRaidTargetIconTexture(b.mark, mk); b.mark:Show() else b.mark:Hide() end end
	local rd = c.ready.on and GetReadyCheckStatus and GetReadyCheckStatus(unit) or false
	if b.rd ~= rd then b.rd = rd; if rd and READY[rd] then b.ready:SetTexture(READY[rd]); b.ready:Show() else b.ready:Hide() end end
	local ce = (c.center.on and UnitHasIncomingResurrection and UnitHasIncomingResurrection(unit)) and true or false
	if b.ce ~= ce then b.ce = ce; if ce then b.center:Show() else b.center:Hide() end end
	-- подсветка рамки: агро важнее выбора
	local hl = 0
	if c.hl.aggro and (UnitThreatSituation(unit) or 0) >= 2 then hl = 1
	elseif c.hl.select and UnitIsUnit(unit, "target") then hl = 2 end
	if b.hk ~= hl then
		b.hk = hl
		if hl == 1 then b.hl:SetBackdropBorderColor(0.9, 0.1, 0.1, 1); b.hl:Show()
		elseif hl == 2 then b.hl:SetBackdropBorderColor(1, 1, 1, 1); b.hl:Show()
		else b.hl:Hide() end
	end
	local inr = true
	if connected and unit ~= "player" and UnitInRange then inr = UnitInRange(unit) end
	local al = (inr == false) and 0.45 or 1
	if b.al ~= al then b.al = al; b:SetAlpha(al) end
	if doAuras then
		local G = SP.Group
		if c.buffs.on then Auras(b.buffs, unit, "HELPFUL|PLAYER", c.buffs, "buff", G) elseif b.bOn ~= false then b.bOn = false; for _, a in ipairs(b.buffs) do a:Hide() end end
		if c.stdDebuffs.on then Auras(b.debuffs, unit, "HARMFUL", c.stdDebuffs, "debuff", G) elseif b.dOn ~= false then b.dOn = false; for _, a in ipairs(b.debuffs) do a:Hide() end end
		if c.dispel.on then Auras(b.disp, unit, "HARMFUL", c.dispel, "dispel", G) elseif b.xOn ~= false then b.xOn = false; for _, a in ipairs(b.disp) do a:Hide() end end
		if c.buffs.on then b.bOn = true end
		if c.stdDebuffs.on then b.dOn = true end
		if c.dispel.on then b.xOn = true end
	end
end

local acc, accA = 0, 0
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED"); ev:RegisterEvent("PARTY_MEMBERS_CHANGED"); ev:RegisterEvent("RAID_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, e)
	if not SP.db then return end
	if e == "PLAYER_REGEN_ENABLED" then if pending then F.Apply() end
	else F.Apply() end
end)
ev:SetScript("OnUpdate", function(_, el)
	if not cont or not SP.db or not SP.On("group") or not Cfg().own then return end
	acc = acc + el; accA = accA + el
	if acc < 0.1 then return end
	local doAuras = accA >= 0.3
	acc = 0; if doAuras then accA = 0 end
	for i = 1, MAXN do
		local b = btns[i]
		if b:IsShown() then UpdateOne(b, doAuras) end
	end
end)
SP:OnApply(F.Apply)
