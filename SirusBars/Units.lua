-- Отдельные плашки игрока: «ХП и мана» и «использование способностей» (полоса каста). В стиле аддона.
-- Включаются в «Общее»: при включении стандартная рамка игрока / полоса каста скрывается, при выключении возвращается.
-- Положение на экране — через HUD-менеджер (резерв: «Свободное перетаскивание плашек»).
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local floor, format = math.floor, string.format
local GetTime = GetTime
local U = {}
SP.Units = U

local function Clamp(v, lo, hi) return SP.Clamp(v, lo, hi) end
local function Short(n)
	if n >= 1e6 then return format("%.1fM", n / 1e6) elseif n >= 1e3 then return format("%.1fk", n / 1e3) end
	return tostring(floor(n))
end

---------------------------------------------------------------- стандартные рамки: скрыть / вернуть
-- Рамка игрока целиком остаётся (портрет-«иконка персонажа», имя, значки). Скрываются только старые отображения ХП и маны:
-- полосы, их тексты и подложка. Это не защищённые элементы, поэтому прозрачность меняется и в бою (хук не даёт Blizzard вернуть её).
-- CastingBarFrame не защищён: showCastbar = false + Hide() (по рекону PLAYER_FRAMES_RECON.md).
local OLD_BARS = { "PlayerFrameHealthBar", "PlayerFrameManaBar", "PlayerFrameHealthBarText", "PlayerFrameManaBarText",
	"PlayerFrameHealthBarTextLeft", "PlayerFrameHealthBarTextRight", "PlayerFrameManaBarTextLeft", "PlayerFrameManaBarTextRight",
	"PlayerFrameBackground" }
local warned = {}
local function Warn(msg) if not warned[msg] then warned[msg] = true; print("|cffffd100SirusBars|r: " .. msg) end end

local function HookAlpha(o)
	if not o or o.SBHooked then return end
	o.SBHooked = true
	hooksecurefunc(o, "SetAlpha", function(self, a) if self.SBHide and a ~= 0 then self:SetAlpha(0) end end)
end

-- все полосы ХП/маны PlayerFrame: по именам, по полям клиента и обходом дочерних StatusBar (имена на Sirus могут отличаться)
local function CollectOld()
	local t, seen = {}, {}
	local function add(o)
		if o and not seen[o] and type(o) == "table" and o.SetAlpha and o ~= PlayerFrame then seen[o] = true; t[#t + 1] = o end
	end
	for _, n in ipairs(OLD_BARS) do add(_G[n]) end
	local pf = _G.PlayerFrame
	if pf then
		for _, k in ipairs({ "healthbar", "manabar", "healthBar", "manaBar" }) do
			local b = pf[k]
			add(b)
			if type(b) == "table" then add(b.TextString); add(b.LeftText); add(b.RightText) end
		end
		local function walk(f, depth)
			if depth > 4 then return end
			for _, c in ipairs({ f:GetChildren() }) do
				if c.GetObjectType and c:GetObjectType() == "StatusBar" then add(c) else walk(c, depth + 1) end
			end
			for _, r in ipairs({ f:GetRegions() }) do
				local n = r.GetName and r:GetName()
				if n and (n:find("HealthBar") or n:find("ManaBar") or n:find("Absorb") or n:find("Prediction") or n:find("Background$")) then add(r) end
			end
		end
		pcall(walk, pf, 0)
	end
	return t
end

local function SetOldBarsHidden(hidden)
	local found = 0
	for _, o in ipairs(CollectOld()) do
		found = found + 1
		HookAlpha(o)
		o.SBHide = hidden
		o:SetAlpha(hidden and 0 or 1)
	end
	if found == 0 then Warn("старые ХП/мана игрока не найдены (PlayerFrameHealthBar и др.) — скрыть их нечем") end
	return found > 0
end

-- Любая другая полоса ХП/маны игрока (личная плашка, кастомные рамки Sirus): ищем по значениям — максимум и текущее значение равны
-- ХП или ресурсу игрока, а в цепочке родителей есть Player/Personal/Custom/Self. Наши, групповые, целевые и питомца пропускаем.
local dupes = {}
local SKIP = { "sirusbars", "compact", "party", "raid", "target", "focus", "pet", "boss", "arena", "minimap", "tooltip" }
local HINT = { "player", "personal", "custom", "self", "nameplate" }
local function Chain(o)
	local names, n = {}, 0
	while o and n < 10 do
		local nm = o.GetName and o:GetName()
		if nm then names[#names + 1] = nm end
		o = o.GetParent and o:GetParent()
		n = n + 1
	end
	return table.concat(names, "<"):lower()
end
local function HasAny(s, list) for _, k in ipairs(list) do if s:find(k, 1, true) then return true end end end

local function HideDupe(o)
	if o.SBHide then return end
	o.SBAlpha = o:GetAlpha(); HookAlpha(o); o.SBHide = true; o:SetAlpha(0)
	dupes[o] = true
end

local function ScanDupes()
	local seen = {}
	if SP.db and SP.On("plates") and SP.db.unit.player.on then
		local hpm, pm, hp, p = UnitHealthMax("player"), UnitPowerMax("player"), UnitHealth("player"), UnitPower("player")
		local f = EnumerateFrames()
		local log, n = {}, 0
		while f and n < 30000 do
			n = n + 1
			if f.GetObjectType and f:GetObjectType() == "StatusBar" and f:IsShown() then
				local ok, _, mx = pcall(f.GetMinMaxValues, f)
				if ok and mx and mx > 0 and ((mx == hpm and math.abs((f:GetValue() or 0) - hp) <= 1) or (pm > 0 and mx == pm and math.abs((f:GetValue() or 0) - p) <= 1)) then
					local ch = Chain(f)
					if HasAny(ch, HINT) and not HasAny(ch, SKIP) then
						seen[f] = true
						HideDupe(f)
						log[#log + 1] = ch
						-- рамка-подложка вокруг полосы (чёрная окантовка и т.п.): родитель такого же размера
						local par, w, h = f:GetParent(), f:GetWidth(), f:GetHeight()
						for _ = 1, 2 do
							if not par or par == UIParent or par == WorldFrame then break end
							local pch = Chain(par)
							if HasAny(pch, SKIP) or par:GetWidth() > w + 24 or par:GetHeight() > h + 24 then break end
							seen[par] = true; HideDupe(par)
							par = par:GetParent()
						end
					end
				end
			end
			f = EnumerateFrames(f)
		end
		SP.global.dupeLog = log
	end
	-- то, что больше не совпадает (плашка переиспользована под другого), возвращаем
	for o in pairs(dupes) do
		if not seen[o] then o.SBHide = false; o:SetAlpha(o.SBAlpha or 1); dupes[o] = nil end
	end
end
SP.ScanDupes = ScanDupes

local function SetCastHidden(hidden)
	local c = _G.CastingBarFrame
	if not c then Warn("стандартная полоса каста не найдена (CastingBarFrame) — скрыть её нечем"); return false end
	if hidden then
		c.showCastbar = false
		c:Hide()
	else
		c.showCastbar = true
		if CastingBarFrame_ApplyAlpha then CastingBarFrame_ApplyAlpha(c, 1) end
		if c.casting or c.channeling then c:Show() end
	end
	return true
end

---------------------------------------------------------------- плашка ХП и маны
local pf
local POWER_FALLBACK = { [0] = { 0.2, 0.4, 1 }, [1] = { 0.9, 0.15, 0.15 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 0.85, 0.1 }, [6] = { 0.3, 0.8, 1 } }

local function MakeBar(parent, T)
	local b = CreateFrame("StatusBar", nil, parent)
	b:SetStatusBarTexture(S.bar)
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(0, 0, 0, 0.6)
	b.bev = UI.Bevel(b, T)
	return b
end

local function BuildPlayer()
	local f = CreateFrame("Frame", "SirusBarsPlayer", UIParent)
	f:SetFrameStrata("MEDIUM")
	f.hp = MakeBar(f, 3); f.mp = MakeBar(f, 2)
	f.name = f.hp.bev.frame:CreateFontString(nil, "OVERLAY"); f.name:SetFont(S.font, 11, "OUTLINE"); f.name:SetJustifyH("LEFT")
	f.hpText = f.hp.bev.frame:CreateFontString(nil, "OVERLAY"); f.hpText:SetFont(S.font, 11, "OUTLINE"); f.hpText:SetJustifyH("RIGHT")
	f.mpText = f.mp.bev.frame:CreateFontString(nil, "OVERLAY"); f.mpText:SetFont(S.font, 9, "OUTLINE"); f.mpText:SetJustifyH("CENTER")
	SP:MakeMovable(f, function() return SP.db.unit.player end)
	SP:PlacePos(f, SP.db.unit.player)
	SP:RegisterElement("SirusBarsPlayer", "SirusBars: плашка ХП и маны")
	-- кликабельная накладка: левый клик — выбрать себя целью (защищённая кнопка; создаётся вне боя)
	if not InCombatLockdown() then
		local ok, btn = pcall(CreateFrame, "Button", "SirusBarsPlayerClick", f, "SecureUnitButtonTemplate")
		if ok and btn then
			btn:SetAllPoints(f)
			btn:SetAttribute("unit", "player"); btn:SetAttribute("*type1", "target")
			btn:RegisterForClicks("AnyUp")
			-- свободное перетаскивание: накладка перекрывает плашку, поэтому двигаем плашку отсюда
			btn:RegisterForDrag("LeftButton")
			btn:SetScript("OnDragStart", function() if SP.db.unit.free then f:StartMoving() end end)
			btn:SetScript("OnDragStop", function()
				f:StopMovingOrSizing()
				local p = SP.db.unit.player
				local pt, _, rel, x, y = f:GetPoint()
				p.point, p.rel, p.x, p.y = pt, rel, x, y
			end)
			f.click = btn
		end
	end
	return f
end

local function LayoutPlayer()
	local d = SP.db.unit.player
	local w, h, mh = Clamp(d.width, 100, 500), Clamp(d.height, 12, 60), Clamp(d.manaHeight, 4, 24)
	pf.hp:ClearAllPoints(); pf.hp:SetPoint("TOPLEFT", pf, "TOPLEFT", 3, -3); pf.hp:SetSize(w, h)
	pf.mp:ClearAllPoints(); pf.mp:SetPoint("TOPLEFT", pf.hp, "BOTTOMLEFT", 0, -6); pf.mp:SetSize(w, mh)
	pf:SetSize(w + 6, 3 + h + 6 + mh + 2)
	local fs = Clamp(h - 8, 8, 18)
	pf.name:SetFont(S.font, fs, "OUTLINE"); pf.hpText:SetFont(S.font, fs, "OUTLINE")
	pf.name:ClearAllPoints(); pf.name:SetPoint("LEFT", pf.hp, "LEFT", 6, 0)
	pf.hpText:ClearAllPoints(); pf.hpText:SetPoint("RIGHT", pf.hp, "RIGHT", -6, 0)
	pf.mpText:SetFont(S.font, Clamp(mh - 1, 7, 14), "OUTLINE"); pf.mpText:ClearAllPoints(); pf.mpText:SetPoint("CENTER", pf.mp, "CENTER", 0, 0)
	pf.name:SetText(UnitName("player") or "")
end

local function UpdatePlayer()
	local d = SP.db.unit.player
	if not pf or not pf:IsShown() then return end
	-- «скрывать вне боя»: прозрачность (меняется и в бою); при свободном перетаскивании плашка видна всегда
	local vis = (not d.hideOOC) or SP.db.unit.free or UnitAffectingCombat("player")
	if pf.vis ~= vis then pf.vis = vis; pf:SetAlpha(vis and 1 or 0) end
	local hp, mx = UnitHealth("player") or 0, UnitHealthMax("player") or 1
	if mx <= 0 then mx = 1 end
	pf.hp:SetMinMaxValues(0, mx); pf.hp:SetValue(hp)
	local r, g, b = 0.2, 0.7, 0.25
	if d.classColor then local _, token = UnitClass("player"); if token then r, g, b = SP.ClassColor(token) end end
	pf.hp:SetStatusBarColor(r, g, b)
	if UnitIsDeadOrGhost("player") then pf.hpText:SetText(UnitIsGhost("player") and "Призрак" or "Мёртв")
	elseif d.text == "percent" then pf.hpText:SetText(floor(hp / mx * 100 + 0.5) .. "%")
	elseif d.text == "value" then pf.hpText:SetText(Short(hp))
	elseif d.text == "off" then pf.hpText:SetText("")
	else pf.hpText:SetText(Short(hp) .. "  " .. floor(hp / mx * 100 + 0.5) .. "%") end
	local pt, token = UnitPowerType("player")
	local pm = UnitPowerMax("player") or 0
	if pm > 0 then
		local p = UnitPower("player") or 0
		local col = (PowerBarColor and (PowerBarColor[token or ""] or PowerBarColor[pt or 0])) or POWER_FALLBACK[pt or 0] or POWER_FALLBACK[0]
		local cr, cg, cb = col.r or col[1] or 0.2, col.g or col[2] or 0.4, col.b or col[3] or 1
		pf.mp:SetMinMaxValues(0, pm); pf.mp:SetValue(p); pf.mp:SetStatusBarColor(cr, cg, cb)
		pf.mpText:SetText(Short(p)); pf.mp:Show()
	else
		pf.mp:Hide()
	end
end

---------------------------------------------------------------- плашка использования способностей
local cf
local function BuildCast()
	local f = CreateFrame("Frame", "SirusBarsCastBar", UIParent)
	f:SetFrameStrata("MEDIUM"); f:Hide()
	f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.bar = MakeBar(f, 3)
	f.text = f.bar.bev.frame:CreateFontString(nil, "OVERLAY"); f.text:SetFont(S.font, 11, "OUTLINE"); f.text:SetJustifyH("LEFT")
	f.time = f.bar.bev.frame:CreateFontString(nil, "OVERLAY"); f.time:SetFont(S.font, 11, "OUTLINE"); f.time:SetJustifyH("RIGHT")
	SP:MakeMovable(f, function() return SP.db.unit.cast end)
	SP:PlacePos(f, SP.db.unit.cast)
	SP:RegisterElement("SirusBarsCastBar", "SirusBars: плашка использования способностей")
	return f
end

local function LayoutCast()
	local d = SP.db.unit.cast
	local w, h = Clamp(d.width, 100, 600), Clamp(d.height, 10, 40)
	local iw = d.icon and h or 0
	cf:SetSize(w + 6 + (d.icon and h + 6 or 0), h + 6)
	cf.icon:ClearAllPoints(); cf.icon:SetSize(h, h); cf.icon:SetPoint("TOPLEFT", cf, "TOPLEFT", 3, -3)
	if d.icon then cf.icon:Show() else cf.icon:Hide() end
	cf.bar:ClearAllPoints(); cf.bar:SetPoint("TOPLEFT", cf, "TOPLEFT", 3 + (d.icon and h + 6 or 0), -3); cf.bar:SetSize(w, h)
	local fs = Clamp(h - 6, 8, 16)
	cf.text:SetFont(S.font, fs, "OUTLINE"); cf.time:SetFont(S.font, fs, "OUTLINE")
	cf.text:ClearAllPoints(); cf.text:SetPoint("LEFT", cf.bar, "LEFT", 6, 0); cf.text:SetWidth(w - 70)
	cf.time:ClearAllPoints(); cf.time:SetPoint("RIGHT", cf.bar, "RIGHT", -6, 0)
end

local function CastStart(name, tex, st, et, channel)
	cf.active, cf.name, cf.channel, cf.start, cf.finish, cf.fade = true, name, channel, st / 1000, et / 1000, false
	cf.bar:SetMinMaxValues(0, cf.finish - cf.start)
	cf.icon:SetTexture(tex); cf.text:SetText(name)
	if channel then cf.bar:SetStatusBarColor(0.3, 0.8, 0.3) else cf.bar:SetStatusBarColor(1, 0.8, 0.1) end
	cf:Show()
end

local function PollCast()
	local d = SP.db.unit.cast
	if not cf or not d.on then return end
	local name, _, _, tex, st, et = UnitCastingInfo("player")
	local channel = false
	if not name then name, _, _, tex, st, et = UnitChannelInfo("player"); channel = name ~= nil end
	local now = GetTime()
	if name then
		if not cf.active or cf.name ~= name or cf.finish ~= et / 1000 then CastStart(name, tex, st, et, channel) end
	elseif cf.active then
		cf.active = false
		if now < cf.finish - 0.15 then
			cf.fade, cf.fadeEnd = true, now + 0.6
			cf.bar:SetMinMaxValues(0, 1); cf.bar:SetValue(1); cf.bar:SetStatusBarColor(S.bad[1], S.bad[2], S.bad[3])
			cf.text:SetText("Прервано"); cf.time:SetText("")
		else
			cf:Hide()
		end
	end
	if cf.fade then
		if now > cf.fadeEnd then cf.fade = false; if not SP.db.unit.free then cf:Hide() end end
	elseif cf.active then
		if now >= cf.finish then cf.active = false; if not SP.db.unit.free then cf:Hide() end
		else
			cf.bar:SetValue(cf.channel and (cf.finish - now) or (now - cf.start))
			cf.time:SetText(d.timer and format("%.1f", cf.finish - now) or "")
		end
	elseif SP.db.unit.free then
		-- при свободном перетаскивании показываем образец, чтобы плашку можно было найти и подвинуть
		cf.bar:SetMinMaxValues(0, 1); cf.bar:SetValue(0.6); cf.bar:SetStatusBarColor(1, 0.8, 0.1)
		cf.text:SetText("Пример: способность"); cf.time:SetText(d.timer and "1.4" or ""); cf.icon:SetTexture("Interface\\Icons\\Spell_Fire_FlameBolt"); cf:Show()
	end
end

---------------------------------------------------------------- применение настроек
function U.Apply()
	local d = SP.db and SP.db.unit
	if not d then return end
	local on = SP.On("plates")
	local free = d.free
	-- ХП и мана
	if d.player.on and on then
		pf = pf or BuildPlayer()
		if free then SP:PlacePos(pf, d.player) end
		SP:SetLocked(pf, not free)
		LayoutPlayer(); pf:Show(); UpdatePlayer()
		SetOldBarsHidden(true); ScanDupes()
	else
		if pf then pf:Hide() end
		SetOldBarsHidden(false); ScanDupes()
	end
	-- полоса каста
	if d.cast.on and on then
		cf = cf or BuildCast()
		if free then SP:PlacePos(cf, d.cast) end
		SP:SetLocked(cf, not free)
		LayoutCast()
		SetCastHidden(true)
		PollCast()
	else
		if cf then cf:Hide(); cf.active = false end
		SetCastHidden(false)
	end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MANA", "UNIT_RAGE", "UNIT_ENERGY", "UNIT_FOCUS", "UNIT_RUNIC_POWER",
	"UNIT_MAXMANA", "UNIT_MAXRAGE", "UNIT_MAXENERGY", "UNIT_MAXRUNIC_POWER", "UNIT_DISPLAYPOWER", "PLAYER_ENTERING_WORLD",
	"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_CHANNEL_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "PLAYER_ENTERING_WORLD" then U.Apply(); return end
	if e == "PLAYER_REGEN_ENABLED" or e == "PLAYER_REGEN_DISABLED" then UpdatePlayer(); return end
	if unit and unit ~= "player" then return end
	if e:find("^UNIT_SPELLCAST") then PollCast() else UpdatePlayer() end
end)
local acc = 0
local scanAcc = 0
ev:SetScript("OnUpdate", function(_, el)
	if not SP.db then return end
	scanAcc = scanAcc + el
	if scanAcc >= 2 then scanAcc = 0; ScanDupes() end
	if not cf or not (cf.active or cf.fade) then return end -- прогресс каста двигаем только пока он идёт; остальное по событиям
	acc = acc + el
	if acc < 0.04 then return end
	acc = 0
	PollCast()
end)
SP:OnApply(U.Apply)
