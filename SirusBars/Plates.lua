local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local active, byUnit = SP.active, {}
local floor, format, lower = math.floor, string.format, string.lower
local GetTime = GetTime
local plateCount = 0
local Clamp = SP.Clamp

local function Fs(parent, size, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	SP.SetFont(fs, size)
	if justify then fs:SetJustifyH(justify) end
	return fs
end
local function Vis(o, on) if on then o:Show() else o:Hide() end end

-- обрезка текста по ширине с учётом UTF-8 (кириллица)
local function SetTrunc(fs, text, maxw)
	fs:SetText(text)
	if not maxw or maxw <= 0 or fs:GetStringWidth() <= maxw then return end
	local n = #text
	while n > 1 do
		n = n - 1
		while n > 1 do
			local b = text:byte(n + 1)
			if b and b >= 0x80 and b < 0xC0 then n = n - 1 else break end
		end
		fs:SetText(text:sub(1, n) .. "..")
		if fs:GetStringWidth() <= maxw then return end
	end
end
SP.SetTrunc = SetTrunc

---------------------------------------------------------------- родные плашки
local function HideNative(plate)
	local uf = plate.UnitFrame
	if not uf then return end
	if not uf.SPHooked then
		uf.SPHooked = true
		hooksecurefunc(uf, "SetAlpha", function(self, a) if a ~= 0 and self.SPHide then self:SetAlpha(0) end end)
	end
	uf.SPHide = true
	uf:SetAlpha(0)
end
local function ReleaseNative(plate)
	local uf = plate and plate.UnitFrame
	if uf then uf.SPHide = false; uf:SetAlpha(1) end
end

-- личная плашка игрока (под персонажем): прячем все её стандартные части, кроме нашей
local function SetPersonalHidden(plate, hide)
	if not plate then return end
	local function one(o)
		if not o or o == plate.SirusBars or not o.SetAlpha then return end
		if not o.SPHooked then
			o.SPHooked = true
			hooksecurefunc(o, "SetAlpha", function(self, a) if a ~= 0 and self.SPHide then self:SetAlpha(0) end end)
		end
		o.SPHide = hide
		o:SetAlpha(hide and 0 or 1)
	end
	one(plate.UnitFrame)
	for _, c in ipairs({ plate:GetChildren() }) do one(c) end
end

---------------------------------------------------------------- построение
local function NewAuraIcon(f)
	local b = CreateFrame("Frame", nil, f.auras)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetTexture(S.flat)
	b.border:SetPoint("TOPLEFT", -1, 1); b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	b.count = Fs(b, 9, "RIGHT"); b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	b.time = Fs(b, 9, "CENTER"); b.time:SetPoint("CENTER", 0, 0)
	return b
end

local CastOnUpdate
local ELITE_TEX = { elite = "elite", rare = "rare", rareelite = "rareelite", worldboss = "boss" }
local function Build(plate)
	plateCount = plateCount + 1
	local f = CreateFrame("Frame", "SirusBarsPlate" .. plateCount, plate)
	f:SetSize(1, 1); f:SetPoint("CENTER", plate, "CENTER", 0, 0)

	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetPoint("CENTER", f, "CENTER", 0, 0)
	bar:SetStatusBarTexture(S.bar)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints(); bar.bg:SetTexture(0, 0, 0, 0.6)
	bar.bev = UI.Bevel(bar, 3)
	f.bar = bar
	f.hp = Fs(bar.bev.frame, 9, "CENTER")
	f.name = Fs(f, 10, "LEFT")
	f.level = Fs(f, 9, "RIGHT")
	f.raid = f:CreateTexture(nil, "OVERLAY")
	f.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons"); f.raid:Hide()
	f.auras = CreateFrame("Frame", nil, f); f.auras:SetSize(1, 1); f.auras.icons = {}; f.auras.list = {}
	f.elite = f:CreateTexture(nil, "OVERLAY"); f.elite:Hide()
	f.track = CreateFrame("Frame", nil, f); f.track:SetSize(1, 1); f.track.icons = {}; f.track:Hide()

	local box = CreateFrame("Frame", nil, f)
	box:SetSize(100, 10); box:Hide()
	f.castBox = box
	local c = CreateFrame("StatusBar", nil, box)
	c:SetStatusBarTexture(S.bar)
	c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(); c.bg:SetTexture(0, 0, 0, 0.6)
	c.bev = UI.Bevel(c, 2)
	c.icon = box:CreateTexture(nil, "ARTWORK"); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.text = Fs(c.bev.frame, 8, "LEFT"); c.time = Fs(c.bev.frame, 8, "RIGHT")
	c:SetScript("OnUpdate", CastOnUpdate)
	f.cast = c

	plate.SirusBars = f
	return f
end

local function Place(frame, rel, e)
	frame:ClearAllPoints()
	frame:SetPoint(e.ep, rel, e.bp, e.x, e.y)
end

local function Layout(f)
	local db = SP.db
	local b, el = db.bar, db.el
	local w, h = Clamp(b.width, 40, 300), Clamp(b.height, 4, 40)
	f.bar:SetSize(w, h)
	f.bar:SetStatusBarTexture(S.bar)
	f.bar.bev:Set(Clamp(floor(h / 4 + 0.5), 2, 4)); f.bar.bev:Show(b.frame)
	SP.SetFont(f.hp, Clamp(el.hp.size, 6, 20))
	f.hp:ClearAllPoints(); Place(f.hp, f.bar, el.hp)
	f.hp:SetJustifyH(SP.Horiz(el.hp.ep))
	local e = el.name
	SP.SetFont(f.name, Clamp(e.size, 6, 24)); Place(f.name, f.bar, e); f.name:SetJustifyH(SP.Horiz(e.ep))
	e = el.level
	SP.SetFont(f.level, Clamp(e.size, 6, 24)); Place(f.level, f.bar, e); f.level:SetJustifyH(SP.Horiz(e.ep))
	e = el.raid
	f.raid:SetSize(Clamp(e.size, 8, 48), Clamp(e.size, 8, 48)); Place(f.raid, f.bar, e)
	e = el.elite
	f.elite:SetSize(Clamp(e.size, 8, 48), Clamp(e.size, 8, 48)); Place(f.elite, f.bar, e)
	Place(f.track, f.bar, el.track)
	f.tintKey = nil
	e = el.auras
	Place(f.auras, f.bar, e)
	f.auras.size = Clamp(e.size, 10, 40)

	e = el.cast
	local cw = (e.w and e.w > 0) and e.w or w
	local ch = Clamp(e.h, 4, 30)
	local box, c = f.castBox, f.cast
	box:SetSize(cw, ch); Place(box, f.bar, e)
	local iw = e.icon and ch or 0
	c:ClearAllPoints(); c:SetPoint("TOPLEFT", box, "TOPLEFT", iw + (e.icon and 3 or 0), 0); c:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	c:SetStatusBarTexture(S.bar)
	c.bev:Set(ch >= 14 and 3 or 2)
	c.icon:SetSize(ch, ch); c.icon:ClearAllPoints(); c.icon:SetPoint("LEFT", box, "LEFT", 0, 0)
	Vis(c.icon, e.icon)
	local fs = Clamp(ch - 2, 7, 14)
	SP.SetFont(c.text, fs); SP.SetFont(c.time, fs)
	c.text:ClearAllPoints(); c.text:SetPoint("LEFT", c, "LEFT", 4, 0); c.text:SetPoint("RIGHT", c, "RIGHT", -34, 0)
	c.time:ClearAllPoints(); c.time:SetPoint("RIGHT", c, "RIGHT", -4, 0)
end

---------------------------------------------------------------- цвета
local function BaseColor(unit)
	local b = SP.db.bar
	if UnitIsPlayer(unit) and b.colorMode == "class" then
		local _, token = UnitClass(unit)
		if token then return SP.ClassColor(token) end
	end
	local c = b.colors
	if b.tapGrey and UnitIsTapped(unit) and not UnitIsTappedByPlayer(unit) then return c.tapped[1], c.tapped[2], c.tapped[3] end
	local r = UnitReaction(unit, "player") or 4
	local k = (r <= 2 and c.hostile) or (r <= 4 and c.neutral) or c.friendly
	return k[1], k[2], k[3]
end

-- цвет по агро: 3 = держу уверенно, 1-2 = агро нестабильно, 0 = агро не на мне; nil = моб не в списке угроз
local function ThreatColor(unit)
	local st = UnitThreatSituation("player", unit)
	if not st then return end
	local t = SP.db.threat.colors
	local c = (st == 3 and t.mine) or (st >= 1 and t.warn) or t.other
	return c[1], c[2], c[3]
end

local function UpdateColor(f)
	local unit = f.unit
	local r, g, b
	if SP.db.threat.enabled and not UnitIsPlayer(unit) and UnitCanAttack("player", unit) then
		r, g, b = ThreatColor(unit)
	end
	if not r then r, g, b = BaseColor(unit) end
	if f.cr ~= r or f.cg ~= g or f.cb ~= b then
		f.cr, f.cg, f.cb = r, g, b
		f.bar:SetStatusBarColor(r, g, b)
	end
end

---------------------------------------------------------------- ХП
local function Short(n)
	if n >= 1e6 then return format("%.1fM", n / 1e6) elseif n >= 1e3 then return format("%.1fk", n / 1e3) end
	return tostring(n)
end
function SP.HealthText(hp, mx, fmt)
	if fmt == "percent" then return floor(hp / mx * 100 + 0.5) .. "%"
	elseif fmt == "value" then return Short(hp) end
	return Short(hp) .. " " .. floor(hp / mx * 100 + 0.5) .. "%"
end
local function UpdateHealth(f)
	local unit = f.unit
	local hp, mx = UnitHealth(unit), UnitHealthMax(unit)
	if not mx or mx <= 0 then mx = 1 end
	f.bar:SetMinMaxValues(0, mx); f.bar:SetValue(hp)
	local e = SP.db.el.hp
	if e.on then f.hp:SetText(SP.HealthText(hp, mx, e.fmt)) else f.hp:SetText("") end
end

---------------------------------------------------------------- цель / затемнение
local function UpdateTarget(f)
	local db = SP.db.target
	local isT = UnitIsUnit(f.unit, "target")
	local dim = db.dim and not isT and UnitExists("target")
	local key = (isT and 1 or 0) + (dim and 2 or 0)
	if f.tkey ~= key then
		f.tkey = key
		f:SetScale(isT and Clamp(db.scale, 0.8, 2) or 1)
		f:SetAlpha(dim and Clamp(db.otherAlpha, 0.1, 1) or 1)
		if isT and db.border then f.bar.bev:Color(1, 0.85, 0.35, 1) else f.bar.bev:Color(1, 1, 1, 1) end
	end
end

---------------------------------------------------------------- касты
local keyset = {}
local function RebuildKeys()
	keyset = {}
	for part in string.gmatch(SP.db.el.cast.keyList or "", "[^,;\n]+") do
		part = SP.ULower(part:match("^%s*(.-)%s*$"))
		if part ~= "" then keyset[part] = true end
	end
end

local function CastColor(c, notInt)
	local col = c.key and S.bad or (notInt and { 0.55, 0.55, 0.58 }) or { 1, 0.8, 0.1 }
	if c.cr ~= col[1] or c.ni ~= notInt or c.ckey ~= c.key then
		c.cr, c.ni, c.ckey = col[1], notInt, c.key
		c:SetStatusBarColor(col[1], col[2], col[3])
	end
end

function CastOnUpdate(c)
	local now = GetTime()
	if c.fade then
		if now > c.fadeEnd then c.fade = false; c:GetParent():Hide() end
		return
	end
	if not c.active then return end
	if now >= c.finish then c.active = false; c:GetParent():Hide(); return end
	c:SetValue(c.channel and (c.finish - now) or (now - c.start))
	if c.showTimer then c.time:SetText(format("%.1f", c.finish - now)) end
end

local function PollCast(f)
	local db = SP.db.el.cast
	local c, box = f.cast, f.castBox
	if not db.on or f.nameOnly then c.active, c.fade = false, false; box:Hide(); return end
	local unit = f.unit
	local name, _, _, tex, st, et, _, _, ni = UnitCastingInfo(unit)
	local channel = false
	if not name then
		name, _, _, tex, st, et, _, ni = UnitChannelInfo(unit)
		channel = name ~= nil
	end
	if name then
		st, et = st / 1000, et / 1000
		if not c.active or c.name ~= name or c.finish ~= et then
			local new = (not c.active) or c.name ~= name
			c.fade, c.active, c.name, c.channel, c.start, c.finish = false, true, name, channel, st, et
			c.showTimer = db.timer
			c:SetMinMaxValues(0, et - st)
			c.icon:SetTexture(tex)
			c.text:SetText(name)
			if not db.timer then c.time:SetText("") end
			SP.NoteSeen("casts", name)
			c.key = keyset[SP.ULower(name)] and true or false
			if new and c.key and db.keySound then PlaySound("RaidWarning") end
			box:Show()
		end
		CastColor(c, ni and true or false)
	elseif c.active then
		c.active = false
		if GetTime() < c.finish - 0.15 then
			c.fade, c.fadeEnd = true, GetTime() + 0.5
			c:SetMinMaxValues(0, 1); c:SetValue(1)
			c:SetStatusBarColor(S.bad[1], S.bad[2], S.bad[3]); c.cr = nil
			c.text:SetText("Прервано"); c.time:SetText("")
		else
			box:Hide()
		end
	end
end

---------------------------------------------------------------- ауры
local DTC = DebuffTypeColor
local function UpdateAuras(f)
	local db = SP.db.el.auras
	local a = f.auras
	local unit = f.unit
	local n = 0
	local list = a.list
	if db.on and not f.nameOnly and UnitCanAttack("player", unit) then
		for i = 1, 40 do
			local name, _, icon, count, dtype, dur, exp, caster = UnitAura(unit, i, "HARMFUL")
			if not name then break end
			if db.all or (db.mine and (caster == "player" or caster == "pet" or caster == "vehicle")) then
				n = n + 1
				local t = list[n] or {}; list[n] = t
				t.icon, t.count, t.dur, t.exp, t.harm, t.dtype = icon, count, dur, exp, true, dtype
			end
		end
		if db.purge then
			for i = 1, 40 do
				local name, _, icon, count, dtype, dur, exp, _, steal = UnitAura(unit, i, "HELPFUL")
				if not name then break end
				if steal then
					n = n + 1
					local t = list[n] or {}; list[n] = t
					t.icon, t.count, t.dur, t.exp, t.harm, t.dtype = icon, count, dur, exp, false, dtype
				end
			end
		end
	end
	for k = n + 1, #list do list[k] = nil end
	table.sort(list, function(x, y)
		local ex, ey = (x.exp and x.exp > 0) and x.exp or 1e9, (y.exp and y.exp > 0) and y.exp or 1e9
		return ex < ey
	end)
	local max = Clamp(db.max, 1, 10)
	if n > max then n = max end
	local sz, gap = a.size or 20, Clamp(db.gap, 0, 8)
	-- контейнер подгоняется под число иконок; он привязан выбранной точкой, поэтому рост идёт от якорного края
	a:SetSize(math.max(1, n * (sz + gap) - gap), sz)
	for i = 1, n do
		local b = a.icons[i] or NewAuraIcon(f); a.icons[i] = b
		local t = list[i]
		b:SetSize(sz, sz)
		b:ClearAllPoints(); b:SetPoint("LEFT", a, "LEFT", (i - 1) * (sz + gap), 0)
		b.icon:SetTexture(t.icon)
		local col
		if t.harm then col = (DTC and (DTC[t.dtype or "none"] or DTC["none"])) or S.bad else col = { r = 0.2, g = 0.6, b = 1 } end
		b.border:SetVertexColor(col.r, col.g, col.b)
		if t.count and t.count > 1 then b.count:SetText(t.count) else b.count:SetText("") end
		if t.dur and t.dur > 0 and t.exp and t.exp > 0 then
			CooldownFrame_SetTimer(b.cd, t.exp - t.dur, t.dur, 1); b.exp = t.exp
		else
			b.cd:Hide(); b.exp = nil; b.time:SetText("")
		end
		b:Show()
	end
	for i = n + 1, #a.icons do a.icons[i]:Hide(); a.icons[i].exp = nil end
	a.shown = n
end

---------------------------------------------------------------- отслеживаемые эффекты: значки и цвет рамки
local function NewTrackIcon(f)
	local b = CreateFrame("Frame", nil, f.track)
	b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat)
	b.border:SetPoint("TOPLEFT", -1, 1); b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	b.count = Fs(b, 9, "RIGHT"); b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	b.time = Fs(b, 10, "CENTER"); b.time:SetPoint("CENTER", 0, 0)
	return b
end

local function SetTint(f, col)
	local key = col and (col[1] .. "," .. col[2] .. "," .. col[3]) or false
	if f.tintKey == key then return end
	f.tintKey = key
	if col then f.bar.bev:Color(col[1], col[2], col[3], 1); f.bar.bev:Show(true)
	else f.bar.bev:Color(1, 1, 1, 1); f.bar.bev:Show(SP.db.bar.frame) end
end

local hitIcon, hitCount, hitDur, hitExp = {}, {}, {}, {}
local function UpdateTrack(f)
	local db = SP.db.el.track
	local t, unit = f.track, f.unit
	local list = db.list
	if not db.on or f.nameOnly or not unit or #list == 0 then
		if t:IsShown() then t:Hide() end
		SetTint(f, nil)
		return
	end
	local nE = #list
	for j = 1, nE do hitIcon[j] = nil end
	for pass = 1, 2 do
		local filter = (pass == 1) and "HARMFUL" or "HELPFUL"
		for i = 1, 40 do
			local name, _, icon, count, _, dur, exp = UnitAura(unit, i, filter)
			if not name then break end
			if SP.TrackSeen then SP.TrackSeen(name, icon) end
			local low = SP.ULower(name)
			for j = 1, nE do
				local e = list[j]
				if not hitIcon[j] and SP.ULower(e.name) == low and (e.kind == "any" or e.kind == nil or (e.kind == "debuff") == (pass == 1)) then
					hitIcon[j], hitCount[j], hitDur[j], hitExp[j] = icon, count, dur, exp
				end
			end
		end
	end
	local sz, gap = Clamp(db.size, 10, 40), Clamp(db.gap, 0, 8)
	local n, tint = 0, nil
	for j = 1, nE do
		if hitIcon[j] then
			n = n + 1
			local e = list[j]
			local b = t.icons[n] or NewTrackIcon(f); t.icons[n] = b
			b:SetSize(sz, sz); b:ClearAllPoints(); b:SetPoint("LEFT", t, "LEFT", (n - 1) * (sz + gap), 0)
			b.icon:SetTexture(hitIcon[j])
			local c = e.color or { 1, 0.85, 0.1 }
			b.border:SetVertexColor(c[1], c[2], c[3])
			b.count:SetText((hitCount[j] and hitCount[j] > 1) and hitCount[j] or "")
			if hitDur[j] and hitDur[j] > 0 and hitExp[j] and hitExp[j] > 0 then
				if b.exp ~= hitExp[j] then CooldownFrame_SetTimer(b.cd, hitExp[j] - hitDur[j], hitDur[j], 1) end
				b.exp = hitExp[j]
			else b.cd:Hide(); b.exp = nil; b.time:SetText("") end
			b:Show()
			if db.tint and e.tint and not tint then tint = c end
		end
	end
	for i = n + 1, #t.icons do t.icons[i]:Hide(); t.icons[i].exp = nil end
	t.shown = n
	t:SetSize(math.max(1, n * (sz + gap) - gap), sz)
	if n > 0 then t:Show() else t:Hide() end
	SetTint(f, tint)
end

local function TrackTimes(f)
	local t = f.track
	if not t:IsShown() then return end
	local on, now = SP.db.el.track.timers, GetTime()
	for i = 1, (t.shown or 0) do
		local b = t.icons[i]
		if b.exp and on then
			local r = b.exp - now
			if r < 0 then r = 0 end
			b.time:SetText(r >= 60 and (floor(r / 60) .. "m") or (r >= 10 and floor(r)) or format("%.1f", r))
		else b.time:SetText("") end
	end
end

local function AuraTimes(f)
	local a = f.auras
	local on = SP.db.el.auras.timers
	local now = GetTime()
	for i = 1, (a.shown or 0) do
		local b = a.icons[i]
		if b.exp and on then
			local r = b.exp - now
			if r < 0 then r = 0 end
			b.time:SetText(r >= 60 and (floor(r / 60) .. "m") or (r >= 10 and floor(r)) or format("%.1f", r))
		else
			b.time:SetText("")
		end
	end
end

---------------------------------------------------------------- полное обновление
local function UpdateRaid(f)
	local idx = GetRaidTargetIndex(f.unit)
	if SP.db.el.raid.on and idx and idx > 0 and not f.nameOnly then
		local l, t = ((idx - 1) % 4) * 0.25, floor((idx - 1) / 4) * 0.25
		f.raid:SetTexCoord(l, l + 0.25, t, t + 0.25); f.raid:Show()
	else
		f.raid:Hide()
	end
end

local function UpdateElite(f)
	local tex = SP.db.el.elite.on and not f.nameOnly and ELITE_TEX[UnitClassification(f.unit) or ""]
	if tex then f.elite:SetTexture(S.tex .. tex); f.elite:Show() else f.elite:Hide() end
end

local function FullUpdate(f)
	local unit, db = f.unit, SP.db
	local on = unit and SP.On("plates") and UnitExists(unit)
	if on and UnitIsUnit(unit, "player") then
		f:Hide(); SetPersonalHidden(f.plate, db.unit.player.on); f.plate.SPPersonalHid = db.unit.player.on or nil; return
	end
	if not on then
		f:Hide(); ReleaseNative(f.plate)
		if f.plate.SPPersonalHid then SetPersonalHidden(f.plate, false); f.plate.SPPersonalHid = nil end
		return
	end
	if f.plate.SPPersonalHid then SetPersonalHidden(f.plate, false); f.plate.SPPersonalHid = nil end
	HideNative(f.plate)
	f:Show()
	Layout(f)
	f.cr, f.tkey = nil, nil
	local friendly = not UnitCanAttack("player", unit)
	f.nameOnly = friendly and db.bar.namesOnlyFriendly
	local el = db.el
	Vis(f.bar, not f.nameOnly)
	local name = UnitName(unit) or ""
	if f.nameOnly then
		f.name:ClearAllPoints(); f.name:SetPoint("CENTER", f, "CENTER", 0, 0); f.name:SetJustifyH("CENTER")
		SetTrunc(f.name, name, 160)
	else
		Vis(f.name, el.name.on)
		SetTrunc(f.name, name, el.name.maxw)
	end
	if UnitIsPlayer(unit) and (f.nameOnly or db.bar.colorMode == "class") then
		local _, token = UnitClass(unit)
		f.name:SetTextColor(SP.ClassColor(token))
	else
		f.name:SetTextColor(1, 1, 1)
	end
	if el.level.on and not f.nameOnly then
		local lvl = UnitLevel(unit)
		if lvl and lvl > 0 then
			local c = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
			f.level:SetText(lvl)
			if c then f.level:SetTextColor(c.r, c.g, c.b) else f.level:SetTextColor(1, 1, 0.6) end
		else
			f.level:SetText("??"); f.level:SetTextColor(1, 0.2, 0.2)
		end
		f.level:Show()
	else
		f.level:Hide()
	end
	Vis(f.hp, el.hp.on and not f.nameOnly)
	f.cast.active, f.cast.fade = false, false; f.castBox:Hide()
	UpdateRaid(f)
	UpdateElite(f)
	if not f.nameOnly then
		UpdateHealth(f); UpdateColor(f); UpdateTarget(f)
	end
	UpdateAuras(f); UpdateTrack(f)
	PollCast(f)
end

---------------------------------------------------------------- добавление/удаление плашек
local function OnAdded(unit)
	if not SP.db or not C_NamePlate then return end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then return end
	local f = plate.SirusBars or Build(plate)
	f.unit, f.plate = unit, plate
	byUnit[unit] = f
	active[f] = true
	FullUpdate(f)
end
local function OnRemoved(unit)
	local f = byUnit[unit]
	if not f then return end
	byUnit[unit] = nil
	active[f] = nil
	f.unit = nil
	f.cast.active, f.cast.fade = false, false
	f:Hide(); f:SetScale(1); f:SetAlpha(1)
end

local function ScanExisting()
	if not C_NamePlate then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = plate.namePlateUnitToken
		if unit then OnAdded(unit) end
	end
end

---------------------------------------------------------------- события и главный тикер
local ev = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE",
	"UNIT_AURA", "UNIT_FACTION", "UNIT_NAME_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
	"PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end

ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "NAME_PLATE_UNIT_ADDED" then OnAdded(unit)
	elseif e == "NAME_PLATE_UNIT_REMOVED" then OnRemoved(unit)
	elseif e == "PLAYER_ENTERING_WORLD" then ScanExisting()
	elseif e == "PLAYER_TARGET_CHANGED" then
		for f in pairs(active) do f.tkey = nil; UpdateTarget(f) end
	elseif e == "RAID_TARGET_UPDATE" then
		for f in pairs(active) do UpdateRaid(f) end
	elseif e == "UNIT_THREAT_SITUATION_UPDATE" or e == "UNIT_THREAT_LIST_UPDATE" then
		for f in pairs(active) do if f.bar:IsShown() then UpdateColor(f) end end
	elseif unit then
		local f = byUnit[unit]
		if f then
			if e == "UNIT_AURA" then UpdateAuras(f); UpdateTrack(f)
			elseif e == "UNIT_FACTION" or e == "UNIT_NAME_UPDATE" then FullUpdate(f)
			else PollCast(f) end
		end
	end
end)

local acc, tick = 0, 0
ev:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.1 then return end
	acc = 0; tick = tick + 1
	if not SP.db then return end
	for f in pairs(active) do
		if f:IsShown() then
			if not f.nameOnly then UpdateHealth(f); UpdateColor(f); UpdateTarget(f) end
			PollCast(f)
			AuraTimes(f); TrackTimes(f)
			if tick % 3 == 0 then UpdateAuras(f); UpdateTrack(f) end
		end
	end
end)

SP:OnApply(function()
	RebuildKeys()
	if not C_NamePlate then return end
	for f in pairs(active) do f.tkey = nil; FullUpdate(f) end
	if not next(active) then ScanExisting() end
end)

---------------------------------------------------------------- диагностика: /sbars dump
function SP.Dump()
	print("|cff40a0ffSirusBars|r: C_NamePlate =", tostring(C_NamePlate ~= nil))
	local n = 0
	for f in pairs(active) do n = n + 1 end
	print("активных плашек:", n)
	if C_NamePlate then
		for i, plate in ipairs(C_NamePlate.GetNamePlates()) do
			local uf = plate.UnitFrame
			print(i, plate.namePlateUnitToken, "UnitFrame:", tostring(uf ~= nil),
				"alpha:", uf and uf:GetAlpha() or "-", "наш фрейм:", tostring(plate.SirusBars ~= nil))
			if i >= 5 then break end
		end
	end
end

SP.Plates = { GetFrame = function(unit) return byUnit[unit] end }
