-- Интерактивный редактор плашки: в центре ХП-бар, элементы перетаскиваются мышью, внизу список и подробные настройки.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local floor = math.floor
local Z = 2 -- увеличение превью
local PW, PH = 640, 210
local Ed = {}
SP.Editor = Ed

local ELS = {
	{ "bar",   "ХП-бар" },
	{ "colors", "Цвета и агро" },
	{ "name",  "Имя" },
	{ "level", "Уровень" },
	{ "hp",    "Текст ХП" },
	{ "raid",  "Рейд-метка" },
	{ "elite", "Элитность моба" },
	{ "auras", "Эффекты на цели" },
	{ "track", "Отслеживаемые эффекты" },
	{ "cast",  "Каст-бар" },
	{ "res",   "Ресурсы (комбо, руны)" },
}
local function MaxZoom()
	local d = SP.db
	local w, h = SP.Clamp(d.bar.width, 40, 300), SP.Clamp(d.bar.height, 4, 40)
	-- по бокам бара ~50 px (элитность, метка), сверху и снизу ~70 px (имя, ресурсы, эффекты, каст)
	return math.max(0.5, math.min(2.2, (PW - 20) / (2 * (w + 50)), (PH - 20) / (2 * (h + 70))))
end
local P, PB, pel, rows, details = nil, nil, {}, {}, {}
local selected = "bar"
local uid = 0

---------------------------------------------------------------- вспомогательные виджеты настроек
local function Changed() SP:ApplyAll(); Ed.Refresh() end
local function E(key) return SP.db.el[key] end

local function Check(parent, label, get, set, x, y, w)
	local c = UI.Check(parent, label, w or 140, function(v) set(v); Changed() end)
	c:SetPoint("TOPLEFT", x, y)
	parent.items[#parent.items + 1] = function() c:SetChecked(get() and true or false) end
	return c
end

local function Slider(parent, label, lo, hi, step, get, set, x, y, fmt)
	uid = uid + 1
	local name = "SirusBarsESld" .. uid
	local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
	s:SetPoint("TOPLEFT", x, y - 14); s:SetWidth(150)
	s:SetMinMaxValues(lo, hi); s:SetValueStep(step)
	_G[name .. "Low"]:SetText(""); _G[name .. "High"]:SetText("")
	local t = _G[name .. "Text"]
	t:SetFont(S.font, 11); t:SetTextColor(S.text[1], S.text[2], S.text[3])
	local function show(v) t:SetText(label .. ": " .. string.format(fmt or "%d", v)) end
	s:SetScript("OnValueChanged", function(self, v)
		if self.refreshing then return end
		v = floor(v / step + 0.5) * step
		show(v); set(v); Changed()
	end)
	parent.items[#parent.items + 1] = function() s.refreshing = true; s:SetValue(get()); show(get()); s.refreshing = false end
end

local function Cycle(parent, label, values, get, set, x, y, w)
	local b = UI.Button(parent, "", w or 160, 22)
	b:SetPoint("TOPLEFT", x, y)
	local function refresh()
		local cur = get()
		for _, v in ipairs(values) do if v[1] == cur then b:SetText(label .. ": " .. v[2]); return end end
		b:SetText(label)
	end
	b:SetScript("OnClick", function()
		local cur, idx = get(), 1
		for i, v in ipairs(values) do if v[1] == cur then idx = i end end
		set(values[idx % #values + 1][1]); refresh(); Changed()
	end)
	parent.items[#parent.items + 1] = refresh
end

local function Input(parent, label, get, set, x, y, w, suggest, emptyList)
	uid = uid + 1
	UI.Text(parent, label, 11, S.text, x, y)
	local e = CreateFrame("EditBox", "SirusBarsEEdit" .. uid, parent, "InputBoxTemplate")
	e:SetPoint("TOPLEFT", x + 6, y - 16); e:SetSize(w or 320, 20); e:SetAutoFocus(false); e:SetMaxLetters(300)
	e:SetFont(S.font, 11)
	e:SetScript("OnEnterPressed", function(self) set(self:GetText()); self:ClearFocus(); Changed() end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	if suggest then UI.Suggest(e, suggest, nil, true, emptyList) end
	parent.items[#parent.items + 1] = function() e:SetText(get() or "") end
end
Ed.W = { Check = Check, Slider = Slider, Cycle = Cycle, Input = Input }

---------------------------------------------------------------- подробные настройки по элементам
local DET = {}
DET.bar = function(p)
	local d = function() return SP.db end
	Slider(p, "Ширина", 40, 400, 1, function() return d().bar.width end, function(v) d().bar.width = v end, 0, 0)
	Slider(p, "Высота", 4, 60, 1, function() return d().bar.height end, function(v) d().bar.height = v end, 175, 0)
	Check(p, "Серебряная рамка", function() return d().bar.frame end, function(v) d().bar.frame = v end, 0, -52, 165)
	Check(p, "Союзники: только имя", function() return d().bar.namesOnlyFriendly end, function(v) d().bar.namesOnlyFriendly = v end, 175, -52, 165)
	Check(p, "Рамка у цели", function() return d().target.border end, function(v) d().target.border = v end, 0, -78, 165)
	Check(p, "Затемнять других", function() return d().target.dim end, function(v) d().target.dim = v end, 175, -78, 165)
	Slider(p, "Масштаб цели", 1, 1.6, 0.05, function() return d().target.scale end, function(v) d().target.scale = v end, 0, -104, "%.2f")
	Slider(p, "Яркость других", 0.2, 1, 0.05, function() return d().target.otherAlpha end, function(v) d().target.otherAlpha = v end, 175, -104, "%.2f")
	UI.Text(p, "Цвета бара и агро — в пункте «Цвета и агро».", 10, S.muted, 0, -170)
end
DET.colors = function(p)
	local d = function() return SP.db end
	local function sw(label, tbl, key, x, y)
		local b = UI.Swatch(p, label, function() return tbl()[key] end, function(c)
			local t = tbl()[key]; t[1], t[2], t[3] = c[1], c[2], c[3]; Changed()
		end, 165)
		b:SetPoint("TOPLEFT", x, y)
		p.items[#p.items + 1] = function() b:Refresh() end
	end
	local bc = function() return d().bar.colors end
	local tc = function() return d().threat.colors end
	UI.Text(p, "Цвет бара по отношению", 11, S.gold, 0, 0)
	sw("Враждебный", bc, "hostile", 0, -18); sw("Нейтральный", bc, "neutral", 0, -44)
	sw("Дружественный", bc, "friendly", 0, -70); sw("Чужой моб", bc, "tapped", 0, -96)
	UI.Text(p, "Цвет по агро (угрозе)", 11, S.gold, 175, 0)
	sw("Агро на мне", tc, "mine", 175, -18); sw("Агро нестабильно", tc, "warn", 175, -44); sw("Агро не на мне", tc, "other", 175, -70)
	Check(p, "Красить по агро", function() return d().threat.enabled end, function(v) d().threat.enabled = v end, 175, -96, 165)
	Check(p, "Игроков — по цвету класса", function() return d().bar.colorMode == "class" end, function(v) d().bar.colorMode = v and "class" or "reaction" end, 0, -126, 165)
	Check(p, "Чужой моб — серым", function() return d().bar.tapGrey end, function(v) d().bar.tapGrey = v end, 175, -126, 165)
	local function preset(a, b, c)
		local t = d().threat.colors
		t.mine[1], t.mine[2], t.mine[3] = a[1], a[2], a[3]
		t.warn[1], t.warn[2], t.warn[3] = b[1], b[2], b[3]
		t.other[1], t.other[2], t.other[3] = c[1], c[2], c[3]
		Changed(); Ed.RefreshDetails()
	end
	local G, O, R = { 0.2, 0.8, 0.2 }, { 1, 0.65, 0 }, { 0.85, 0.15, 0.15 }
	local b1 = UI.Button(p, "Агро как у танка", 165, 22); b1:SetPoint("TOPLEFT", 0, -158)
	b1:SetScript("OnClick", function() preset(G, O, R) end)
	local b2 = UI.Button(p, "Агро как у ДД / хила", 165, 22); b2:SetPoint("TOPLEFT", 175, -158)
	b2:SetScript("OnClick", function() preset(R, O, G) end)
	UI.Text(p, "Танк: зелёный, когда моб бьёт вас. ДД и хил: наоборот. Любой цвет можно задать самому (клик по квадрату).", 9, S.muted, 0, -188):SetWidth(340)
end
DET.name = function(p)
	Slider(p, "Размер", 7, 20, 1, function() return E("name").size end, function(v) E("name").size = v end, 0, 0)
	Slider(p, "Макс. ширина", 40, 220, 5, function() return E("name").maxw end, function(v) E("name").maxw = v end, 175, 0)
end
DET.level = function(p)
	Slider(p, "Размер", 7, 20, 1, function() return E("level").size end, function(v) E("level").size = v end, 0, 0)
end
DET.hp = function(p)
	Slider(p, "Размер", 7, 20, 1, function() return E("hp").size end, function(v) E("hp").size = v end, 0, 0)
	Cycle(p, "Формат", { { "both", "число и %" }, { "percent", "проценты" }, { "value", "число" } },
		function() return E("hp").fmt end, function(v) E("hp").fmt = v end, 175, -16, 165)
end
DET.raid = function(p)
	Slider(p, "Размер", 10, 40, 1, function() return E("raid").size end, function(v) E("raid").size = v end, 0, 0)
end
DET.elite = function(p)
	Slider(p, "Размер", 8, 40, 1, function() return E("elite").size end, function(v) E("elite").size = v end, 0, 0)
	UI.Text(p, "Значок показывается у элитных, редких, редких элитных мобов и боссов.", 10, S.muted, 0, -52):SetWidth(340)
end
DET.auras = function(p)
	Slider(p, "Размер иконки", 12, 36, 1, function() return E("auras").size end, function(v) E("auras").size = v end, 0, 0)
	Slider(p, "Иконок максимум", 1, 10, 1, function() return E("auras").max end, function(v) E("auras").max = v end, 175, 0)
	Slider(p, "Промежуток", 0, 8, 1, function() return E("auras").gap end, function(v) E("auras").gap = v end, 0, -48)
	Check(p, "Мои дебаффы", function() return E("auras").mine end, function(v) E("auras").mine = v end, 175, -52, 165)
	Check(p, "Все дебаффы", function() return E("auras").all end, function(v) E("auras").all = v end, 0, -100, 165)
	Check(p, "Баффы врага (снять)", function() return E("auras").purge end, function(v) E("auras").purge = v end, 175, -76, 165)
	Check(p, "Таймеры", function() return E("auras").timers end, function(v) E("auras").timers = v end, 175, -100, 165)
end
DET.track = function(p)
	Slider(p, "Размер иконки", 12, 40, 1, function() return E("track").size end, function(v) E("track").size = v end, 0, 0)
	Slider(p, "Промежуток", 0, 8, 1, function() return E("track").gap end, function(v) E("track").gap = v end, 175, 0)
	Check(p, "Таймеры", function() return E("track").timers end, function(v) E("track").timers = v end, 0, -52, 165)
	Check(p, "Красить рамку бара", function() return E("track").tint end, function(v) E("track").tint = v end, 0, -76, 340)
	local b = UI.Button(p, "Список эффектов и цвета…", 220, 24); b:SetPoint("TOPLEFT", 0, -108)
	b:SetScript("OnClick", function() SP.Track.OpenList() end)
	UI.Text(p, "Иконка появляется, когда на цели висит эффект из списка, от кого бы он ни был (ваши эффекты показывает блок «Эффекты на цели»). Рамку красит цвет первого найденного эффекта, у которого включено «Рамка».", 10, S.muted, 0, -140):SetWidth(340)
end
DET.cast = function(p)
	Slider(p, "Высота", 6, 24, 1, function() return E("cast").h end, function(v) E("cast").h = v end, 0, 0)
	Slider(p, "Ширина (0 = как бар)", 0, 300, 5, function() return E("cast").w end, function(v) E("cast").w = v end, 175, 0)
	Check(p, "Иконка", function() return E("cast").icon end, function(v) E("cast").icon = v end, 0, -52, 100)
	Check(p, "Таймер", function() return E("cast").timer end, function(v) E("cast").timer = v end, 105, -52, 100)
	Check(p, "Звук ключевого", function() return E("cast").keySound end, function(v) E("cast").keySound = v end, 210, -52, 130)
	Input(p, "Ключевые касты: начните вводить, выберите из списка (Enter)", function() return E("cast").keyList end,
		function(v) E("cast").keyList = v end, 0, -84, 330, function(q) return SP.Suggestions("casts", q) end, false)
	UI.Text(p, "В списке — касты, которые вы уже видели у врагов.", 10, S.muted, 0, -130)
end
DET.res = function(p)
	Check(p, "Комбо-поинты", function() return E("res").combo end, function(v) E("res").combo = v end, 0, 0, 165)
	Check(p, "Руны (РС)", function() return E("res").runes end, function(v) E("res").runes = v end, 175, 0, 165)
	Slider(p, "Размер", 6, 24, 1, function() return E("res").size end, function(v) E("res").size = v end, 0, -28)
	Slider(p, "Промежуток", 0, 8, 1, function() return E("res").gap end, function(v) E("res").gap = v end, 175, -28)
	Cycle(p, "Где", { { "target", "на плашке цели" }, { "screen", "на экране" } },
		function() return E("res").mode end, function(v) E("res").mode = v end, 0, -82, 165)
	Check(p, "Закрепить (на экране)", function() return E("res").locked end, function(v) E("res").locked = v end, 175, -82, 165)
	Slider(p, "Звук на очке №", 1, 5, 1, function() return E("res").csnd.count end, function(v) E("res").csnd.count = v end, 0, -122)
	local b = UI.Button(p, "", 165, 20); b:SetPoint("TOPLEFT", 175, -132)
	local function label() b:SetText("Звук: " .. SP.Watch.SoundName(E("res").csnd.snd)) end
	b:SetScript("OnClick", function() SP.Watch.ChooseSound(E("res").csnd.snd, function(k) E("res").csnd.snd = k; label() end) end)
	p.items = p.items or {}; p.items[#p.items + 1] = label; label()
end

---------------------------------------------------------------- превью
local ICONS = { "Interface\\Icons\\Spell_Shadow_ShadowWordPain", "Interface\\Icons\\Spell_Fire_Immolation",
	"Interface\\Icons\\Ability_Rogue_Rupture", "Interface\\Icons\\Spell_Nature_Slow" }

local function Select(key)
	selected = key
	for k, f in pairs(pel) do if f.sel then if k == key then f.sel:Show() else f.sel:Hide() end end end
	for _, r in ipairs(rows) do r.btn:SetSelected(r.key == key) end
	for k, d in pairs(details) do if k == key then d:Show() else d:Hide() end end
	if not details[key] and DET[key] then
		local d = CreateFrame("Frame", nil, Ed.detailHost); d.items = {}
		d:SetAllPoints(Ed.detailHost); DET[key](d); details[key] = d; d:Show()
	end
	Ed.RefreshDetails()
end
Ed.Select = Select

local guideV, guideH
local gridLines = {}
local function RectOf(f) return { l = f:GetLeft(), r = f:GetRight(), b = f:GetBottom(), t = f:GetTop() } end

-- привязка при перетаскивании: выравнивание по другим элементам и/или по сетке
local function Snap(key, rect)
	local ed = SP.global.editor
	local dx, dy, gx, gy = 0, 0, nil, nil
	local mx = { rect.l, (rect.l + rect.r) / 2, rect.r }
	local my = { rect.b, (rect.b + rect.t) / 2, rect.t }
	if ed.align then
		local bx, by
		for k, f in pairs(pel) do
			if k ~= key and f:IsShown() then
				local o = RectOf(f)
				local ox = { o.l, (o.l + o.r) / 2, o.r }
				local oy = { o.b, (o.b + o.t) / 2, o.t }
				for i = 1, 3 do
					for j = 1, 3 do
						local d = ox[j] - mx[i]
						if math.abs(d) < 5 and (not bx or math.abs(d) < math.abs(bx)) then bx, gx = d, ox[j] end
						d = oy[j] - my[i]
						if math.abs(d) < 5 and (not by or math.abs(d) < math.abs(by)) then by, gy = d, oy[j] end
					end
				end
			end
		end
		dx, dy = bx or 0, by or 0
	end
	if ed.snapGrid then
		local br = RectOf(PB)
		local g = ed.gridSize * Z
		local cx, cy = (br.l + br.r) / 2, (br.b + br.t) / 2
		if not gx then
			local best
			for i = 1, 3 do
				local rel = mx[i] - cx
				local d = floor(rel / g + 0.5) * g - rel
				if not best or math.abs(d) < math.abs(best) then best = d end
			end
			dx = best or 0
		end
		if not gy then
			local best
			for i = 1, 3 do
				local rel = my[i] - cy
				local d = floor(rel / g + 0.5) * g - rel
				if not best or math.abs(d) < math.abs(best) then best = d end
			end
			dy = best or 0
		end
	end
	return { l = rect.l + dx, r = rect.r + dx, b = rect.b + dy, t = rect.t + dy }, gx, gy
end

local function ShowGuides(gx, gy)
	local pl, pb = P:GetLeft(), P:GetBottom()
	if gx then
		guideV:ClearAllPoints()
		guideV:SetPoint("TOPLEFT", P, "TOPLEFT", gx - pl, 0); guideV:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", gx - pl, 0)
		guideV:SetWidth(1); guideV:Show()
	else guideV:Hide() end
	if gy then
		guideH:ClearAllPoints()
		guideH:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 0, gy - pb); guideH:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", 0, gy - pb)
		guideH:SetHeight(1); guideH:Show()
	else guideH:Hide() end
end

local function DrawGrid()
	local ed = SP.global.editor
	local n = 0
	if ed.grid then
		local g = ed.gridSize * Z
		local cx, cy = PW / 2, PH / 2 + 22 -- центр ХП-бара в координатах превью (cy — от верхнего края)
		local function line(vertical, pos, center)
			n = n + 1
			local t = gridLines[n]
			if not t then t = P:CreateTexture(nil, "BORDER"); t:SetTexture(S.flat); gridLines[n] = t end
			t:ClearAllPoints()
			if vertical then
				t:SetPoint("TOPLEFT", P, "TOPLEFT", pos, 0); t:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", pos, 0); t:SetWidth(1)
			else
				t:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -pos); t:SetPoint("TOPRIGHT", P, "TOPRIGHT", 0, -pos); t:SetHeight(1)
			end
			if center then t:SetVertexColor(1, 0.82, 0.2, 0.30) else t:SetVertexColor(1, 1, 1, 0.08) end
			t:Show()
		end
		for k = -floor(cx / g), floor((PW - cx) / g) do line(true, cx + k * g, k == 0) end
		for k = -floor(cy / g), floor((PH - cy) / g) do line(false, cy + k * g, k == 0) end
	end
	for i = n + 1, #gridLines do gridLines[i]:Hide() end
end

-- перетаскивание, выбор слоёв и сдвиг стрелками (та же логика, что в Canvas)
local pend, orderN = nil, 0

local function Drop(f, key)
	local e = E(key)
	local er, br = RectOf(f), RectOf(PB)
	local ep, bp, x, y = SP.DeriveAnchor(er, br)
	x, y = floor(x / Z + 0.5), floor(y / Z + 0.5)
	if math.abs(x) <= 1 then x = 0 end
	if math.abs(y) <= 1 then y = 0 end
	e.ep, e.bp, e.x, e.y = ep, bp, x, y
	Changed()
end

local function Under()
	local cx, cy = GetCursorPosition()
	local list = {}
	for _, f in pairs(pel) do
		if f:IsShown() then
			local s = f:GetEffectiveScale()
			local x, y, l, r, b, t = cx / s, cy / s, f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
			if l and x >= l and x <= r and y >= b and y <= t then list[#list + 1] = f end
		end
	end
	table.sort(list, function(a, b) return a.order > b.order end)
	return list
end

local function Drive()
	if not pend then return end
	local x, y = GetCursorPosition()
	local f = pend.f
	if not pend.started then
		if math.abs(x - pend.sx) + math.abs(y - pend.sy) < 6 then return end
		pend.started = true
		local s = f:GetEffectiveScale()
		f.ox, f.oy, f.w, f.h = f:GetLeft() - pend.sx / s, f:GetBottom() - pend.sy / s, f:GetWidth(), f:GetHeight()
	end
	local s2 = f:GetEffectiveScale()
	local l, b = x / s2 + f.ox, y / s2 + f.oy
	local r, gx, gy = Snap(f.key, { l = l, r = l + f.w, b = b, t = b + f.h })
	f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r.l, r.b)
	ShowGuides(gx, gy)
end

local function PreviewDown(f0)
	local list = Under()
	local pick, cycle = list[1] or f0, false
	for _, g in ipairs(list) do if g.key == selected then pick = g; cycle = #list > 1; break end end
	local x, y = GetCursorPosition()
	pend = { f = pick, sx = x, sy = y, cycle = cycle, list = list }
	if pick.key ~= selected then Select(pick.key) end
	P:SetScript("OnUpdate", Drive)
end

local function PreviewUp()
	local p = pend
	if not p then return end
	pend = nil; P:SetScript("OnUpdate", nil)
	if p.started then guideV:Hide(); guideH:Hide(); Drop(p.f, p.f.key)
	elseif p.cycle then
		for i, g in ipairs(p.list) do if g == p.f then Select(p.list[i % #p.list + 1].key); break end end
	end
end

local function Nudge(dx, dy)
	local f = pel[selected]
	if not f or not f:IsShown() then return end
	local m = IsShiftKeyDown() and 10 or 1
	f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", f:GetLeft() + dx * m * Z, f:GetBottom() + dy * m * Z)
	Drop(f, selected)
end

local function MakePreviewEl(key)
	local f = CreateFrame("Frame", nil, P)
	f:SetSize(20, 20)
	f:SetMovable(true); f:EnableMouse(true)
	SP.Canvas.Wheel(f, function() Ed.Refresh() end, nil, MaxZoom)
	f.sel = CreateFrame("Frame", nil, f)
	f.sel:SetPoint("TOPLEFT", -2, 2); f.sel:SetPoint("BOTTOMRIGHT", 2, -2)
	f.sel:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); f.sel:SetBackdropBorderColor(S.gold[1], S.gold[2], S.gold[3], 1); f.sel:Hide()
	orderN = orderN + 1
	f.key, f.order = key, orderN
	f:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then PreviewDown(self) end end)
	f:SetScript("OnMouseUp", PreviewUp)
	pel[key] = f
	return f
end

local function BuildPreview(page)
	P = CreateFrame("Frame", nil, page)
	P:SetSize(PW, PH); P:SetPoint("TOPLEFT", 0, 0)
	P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetTexture(0.04, 0.05, 0.06, 0.9)
	local ring = CreateFrame("Frame", nil, P)
	ring:SetAllPoints(); ring:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); ring:SetBackdropBorderColor(0.4, 0.37, 0.32, 1)
	UI.Text(P, "Тяните элементы мышью; уголок бара — размер", 10, S.muted, 8, -8)
	P.zoomText = UI.Text(P, "", 10, S.muted, PW - 180, -(PH - 16), "RIGHT"); P.zoomText:SetWidth(172)
	SP.Canvas.Wheel(P, function() Ed.Refresh() end, nil, MaxZoom)
	UI.Text(P, "Сдвиг (Shift ×10):", 9, S.muted, PW - 250, -(PH - 47))
	for k, a in ipairs({ { "<", -1, 0 }, { "^", 0, 1 }, { "v", 0, -1 }, { ">", 1, 0 } }) do
		local b = UI.Button(P, a[1], 24, 20); b:SetPoint("TOPLEFT", PW - 150 + (k - 1) * 26, -(PH - 52)); b:SetFrameLevel(P:GetFrameLevel() + 40)
		b:SetScript("OnClick", function() Nudge(a[2], a[3]) end)
	end
	guideV = P:CreateTexture(nil, "OVERLAY"); guideV:SetTexture(S.flat); guideV:SetVertexColor(0.3, 0.9, 1, 0.9); guideV:Hide()
	guideH = P:CreateTexture(nil, "OVERLAY"); guideH:SetTexture(S.flat); guideH:SetVertexColor(0.3, 0.9, 1, 0.9); guideH:Hide()
	P.items = {}
	local ed = function() return SP.global.editor end
	Check(P, "Сетка", function() return ed().grid end, function(v) ed().grid = v end, 215, -2, 60)
	Check(P, "К сетке", function() return ed().snapGrid end, function(v) ed().snapGrid = v end, 285, -2, 70)
	Check(P, "Выравнивание", function() return ed().align end, function(v) ed().align = v end, 365, -2, 110)
	Cycle(P, "Шаг", { { 4, "4" }, { 5, "5" }, { 8, "8" }, { 10, "10" } }, function() return ed().gridSize end,
		function(v) ed().gridSize = v end, 500, -3, 80)

	PB = CreateFrame("StatusBar", nil, P)
	PB:SetPoint("CENTER", P, "CENTER", 0, -22)
	PB:SetStatusBarTexture(S.bar); PB:SetMinMaxValues(0, 100); PB:SetValue(66); PB:SetStatusBarColor(0.8, 0.15, 0.15)
	PB.bg = PB:CreateTexture(nil, "BACKGROUND"); PB.bg:SetAllPoints(); PB.bg:SetTexture(0, 0, 0, 0.6)
	PB.bev = UI.Bevel(PB, 6)
	local sel = CreateFrame("Frame", nil, PB)
	sel:SetPoint("TOPLEFT", -6, 6); sel:SetPoint("BOTTOMRIGHT", 6, -6)
	sel:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); sel:SetBackdropBorderColor(S.gold[1], S.gold[2], S.gold[3], 1)
	PB.sel = sel; pel.bar = PB
	PB:EnableMouse(true); PB:SetScript("OnMouseDown", function() Select("bar") end)
	SP.Canvas.Wheel(PB, function() Ed.Refresh() end)
	SP.Canvas.AttachGrip(P, PB, function() return Z end,
		function() return SP.db.bar.width, SP.db.bar.height end,
		function(w, h) SP.db.bar.width = math.max(40, math.min(400, w)); SP.db.bar.height = math.max(4, math.min(60, h)); Changed() end)

	-- имя
	local f = MakePreviewEl("name"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER")
	-- уровень
	f = MakePreviewEl("level"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER")
	-- текст ХП
	f = MakePreviewEl("hp"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER")
	-- рейд-метка
	f = MakePreviewEl("raid"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints()
	f.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons"); f.tex:SetTexCoord(0.75, 1, 0.25, 0.5)
	-- элитность
	f = MakePreviewEl("elite"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture(S.tex .. "elite")
	-- эффекты
	f = MakePreviewEl("auras"); f.icons = {}
	for i = 1, 4 do
		local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(ICONS[i]); t:SetTexCoord(0.08, 0.92, 0.08, 0.92); f.icons[i] = t
	end
	-- отслеживаемые эффекты
	f = MakePreviewEl("track"); f.icons = {}
	for i = 1, 3 do
		local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexCoord(0.08, 0.92, 0.08, 0.92); f.icons[i] = t
	end
	-- каст-бар
	f = MakePreviewEl("cast")
	f.ic = f:CreateTexture(nil, "ARTWORK"); f.ic:SetTexture("Interface\\Icons\\Spell_Fire_FlameBolt"); f.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.bar = CreateFrame("StatusBar", nil, f); f.bar:SetStatusBarTexture(S.bar); f.bar:SetMinMaxValues(0, 100); f.bar:SetValue(55)
	f.bar:SetStatusBarColor(1, 0.8, 0.1); f.bar.bev = UI.Bevel(f.bar, 4)
	f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND"); f.bar.bg:SetAllPoints(); f.bar.bg:SetTexture(0, 0, 0, 0.6)
	f.txt = f.bar.bev.frame:CreateFontString(nil, "OVERLAY"); f.tim = f.bar.bev.frame:CreateFontString(nil, "OVERLAY")
	-- ресурсы
	f = MakePreviewEl("res"); f.pips = {}
	for i = 1, 5 do
		local p = f:CreateTexture(nil, "ARTWORK"); p:SetTexture(S.flat)
		if i <= 3 then p:SetVertexColor(1, 0.85, 0.1) else p:SetVertexColor(0.25, 0.25, 0.25) end
		f.pips[i] = p
	end
end

local function PFont(fs, size) fs:SetFont(S.font, math.max(7, floor(size * Z)), "OUTLINE") end
local function PPlace(f, e) f:ClearAllPoints(); f:SetPoint(e.ep, PB, e.bp, e.x * Z, e.y * Z) end

function Ed.Refresh()
	if not P or not SP.db then return end
	local zm = MaxZoom()
	if SP.Canvas.Zoom() > zm then SP.global.editor.zoom = zm end
	Z = 2 * SP.Canvas.Zoom()
	if P.zoomText then P.zoomText:SetText("Колесо мыши: масштаб ×" .. string.format("%.2f", SP.Canvas.Zoom())) end
	local d = SP.db
	local C = SP.Clamp
	local w, h = C(d.bar.width, 40, 300), C(d.bar.height, 4, 40)
	PB:SetSize(w * Z, h * Z)
	PB.bev:Set(C(floor(h / 4 + 0.5), 2, 4) * Z); PB.bev:Show(d.bar.frame)
	local hc = d.bar.colors.hostile; PB:SetStatusBarColor(hc[1], hc[2], hc[3])

	local e = d.el.name; local f = pel.name
	PFont(f.fs, e.size); f.fs:SetText("Голодный хромой"); f.fs:SetTextColor(1, 1, 1)
	f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e);
	if e.on then f:Show() else f:Hide() end
	e = d.el.level; f = pel.level
	PFont(f.fs, e.size); f.fs:SetText("63"); f.fs:SetTextColor(1, 0.9, 0.4)
	f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e)
	if e.on then f:Show() else f:Hide() end
	e = d.el.hp; f = pel.hp
	PFont(f.fs, e.size); f.fs:SetText(SP.HealthText(1300, 1970, e.fmt)); f.fs:SetTextColor(1, 1, 1)
	f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e)
	if e.on then f:Show() else f:Hide() end
	e = d.el.raid; f = pel.raid
	f:SetSize(e.size * Z, e.size * Z); PPlace(f, e)
	if e.on then f:Show() else f:Hide() end

	e = d.el.elite; f = pel.elite
	f:SetSize(e.size * Z, e.size * Z); PPlace(f, e)
	if e.on then f:Show() else f:Hide() end
	DrawGrid()
	for _, fn in ipairs(P.items) do fn() end

	e = d.el.auras; f = pel.auras
	local sz, gap, n = e.size * Z, e.gap * Z, math.min(4, e.max)
	for i = 1, 4 do
		local t = f.icons[i]
		if i <= n then t:SetSize(sz, sz); t:ClearAllPoints(); t:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + gap), 0); t:Show() else t:Hide() end
	end
	f:SetSize(math.max(4, n * (sz + gap) - gap), sz); PPlace(f, e)
	if e.on then f:Show() else f:Hide() end

	e = d.el.track; f = pel.track
	do
		local sz, gap = e.size * Z, e.gap * Z
		for i = 1, 3 do
			local t, it = f.icons[i], e.list[i]
			t:SetTexture((it and it.icon) or ICONS[i]); t:SetSize(sz, sz); t:ClearAllPoints(); t:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + gap), 0)
		end
		f:SetSize(3 * sz + 2 * gap, sz); PPlace(f, e)
		if e.on then f:Show() else f:Hide() end
		local tc
		if e.on and e.tint then for _, it in ipairs(e.list) do if it.tint and it.color then tc = it.color; break end end end
		if tc then PB.bev:Color(tc[1], tc[2], tc[3], 1); PB.bev:Show(true) else PB.bev:Color(1, 1, 1, 1) end
	end

	e = d.el.cast; f = pel.cast
	local cw, ch = (e.w and e.w > 0) and e.w or w, C(e.h, 4, 30)
	f:SetSize(cw * Z, ch * Z); PPlace(f, e)
	local iw = e.icon and ch * Z or 0
	f.ic:SetSize(ch * Z, ch * Z); f.ic:ClearAllPoints(); f.ic:SetPoint("LEFT", f, "LEFT", 0, 0)
	if e.icon then f.ic:Show() else f.ic:Hide() end
	f.bar:ClearAllPoints(); f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", iw + (e.icon and 6 or 0), 0); f.bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.bar.bev:Set((ch >= 14 and 3 or 2) * Z)
	local fs = math.max(7, floor((ch - 2) * Z))
	f.txt:SetFont(S.font, fs, "OUTLINE"); f.tim:SetFont(S.font, fs, "OUTLINE")
	f.txt:ClearAllPoints(); f.txt:SetPoint("LEFT", f.bar, "LEFT", 6, 0); f.txt:SetText("Огненная стрела")
	f.tim:ClearAllPoints(); f.tim:SetPoint("RIGHT", f.bar, "RIGHT", -6, 0); f.tim:SetText(e.timer and "1.4" or "")
	if e.on then f:Show() else f:Hide() end

	e = d.el.res; f = pel.res
	local ps, pg = e.size * Z, e.gap * Z
	for i = 1, 5 do
		local p = f.pips[i]
		p:SetSize(ps, ps); p:ClearAllPoints(); p:SetPoint("LEFT", f, "LEFT", (i - 1) * (ps + pg), 0)
	end
	f:SetSize(5 * ps + 4 * pg, ps)
	if e.mode == "screen" then f:Hide() else PPlace(f, e); if e.on then f:Show() else f:Hide() end end
	for _, r in ipairs(rows) do if r.check then r.check:SetChecked(SP.db.el[r.key].on and true or false) end end
end

function Ed.RefreshDetails()
	local d = details[selected]
	if d then for _, fn in ipairs(d.items) do fn() end end
	if Ed.detailTitle then
		for _, v in ipairs(ELS) do if v[1] == selected then Ed.detailTitle:SetText(v[2]) end end
	end
	if Ed.resetBtn then Ed.resetBtn.key = selected end
end

---------------------------------------------------------------- список элементов
local function BuildList(page)
	local L = CreateFrame("Frame", nil, page)
	L:SetPoint("TOPLEFT", 0, -PH - 12); L:SetSize(270, 260)
	UI.Text(L, "Элементы плашки", 12, S.gold, 0, 0)
	for i, v in ipairs(ELS) do
		local key, label = v[1], v[2]
		local y = -22 - (i - 1) * 25
		local r = { key = key }
		if key ~= "bar" and key ~= "colors" then
			local c = UI.Check(L, "", 24, function(on)
				SP.db.el[key].on = on
				if on then Select(key) end
				Changed()
			end)
			c:SetPoint("TOPLEFT", 0, y)
			r.check = c
		end
		local b = UI.Button(L, label, 190, 22)
		b:SetPoint("TOPLEFT", 28, y)
		b:SetScript("OnClick", function() Select(key) end)
		r.btn = b
		local dots = UI.Button(L, "...", 30, 22)
		dots:SetPoint("LEFT", b, "RIGHT", 4, 0)
		dots:SetScript("OnClick", function() Select(key) end)
		rows[#rows + 1] = r
	end
end

---------------------------------------------------------------- сборка страницы
function Ed.Build(page)
	BuildPreview(page)
	BuildList(page)
	local host = CreateFrame("Frame", nil, page)
	host:SetPoint("TOPLEFT", 290, -PH - 12); host:SetSize(350, 260)
	Ed.detailHost = host
	Ed.detailTitle = UI.Text(host, "", 12, S.gold, 0, 0); Ed.detailTitle:SetWidth(200); Ed.detailTitle:SetHeight(14); Ed.detailTitle:SetJustifyH("LEFT")
	-- содержимое подробных настроек сдвинуто под заголовок
	local inner = CreateFrame("Frame", nil, host)
	inner:SetPoint("TOPLEFT", 0, -24); inner:SetSize(350, 236)
	Ed.detailHost = inner
	local reset = UI.Button(host, "Сбросить элемент", 130, 20)
	reset:SetPoint("TOPRIGHT", 0, 2)
	reset:SetScript("OnClick", function(self)
		local key = self.key
		if key and SP.defaults.el[key] then
			SP.db.el[key] = SP.DeepCopy(SP.defaults.el[key]); Changed()
			if details[key] then Ed.RefreshDetails() end
		elseif key == "colors" then
			SP.db.bar.colors = SP.DeepCopy(SP.defaults.bar.colors); SP.db.threat.colors = SP.DeepCopy(SP.defaults.threat.colors)
			SP.db.bar.colorMode, SP.db.bar.tapGrey = SP.defaults.bar.colorMode, SP.defaults.bar.tapGrey; Changed(); Ed.RefreshDetails()
		elseif key == "bar" then
			SP.db.bar = SP.DeepCopy(SP.defaults.bar); SP.db.threat = SP.DeepCopy(SP.defaults.threat)
			SP.db.target = SP.DeepCopy(SP.defaults.target); Changed()
		end
	end)
	Ed.resetBtn = reset
	Select("bar")
	Ed.Refresh()
end

SP:OnProfileChanged(function() if P then Ed.Refresh(); Ed.RefreshDetails() end end)
