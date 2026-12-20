-- Визуальный редактор кулдаунов: ВСЕ блоки (основные, вспомогательные, баффы, полосы) в одном окне в реальных пропорциях.
-- Блоки тянутся друг относительно друга; цифры внутри иконки/полосы — тоже. Положение всей панели на экране задаёт HUD-менеджер.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local floor = math.floor
local EC = {}
SP.EditorCD = EC

local PW, PH = 640, 270
local ENTRIES = {
	{ "essential", "Основные кулдауны" }, { "utility", "Вспомогательные кулдауны" },
	{ "buffs", "Отслеживаемые баффы: иконки" }, { "bars", "Отслеживаемые баффы: полосы" }, { "general", "Общие настройки" },
}
local BLOCKS = { essential = true, utility = true, buffs = true, bars = true }
local KEYS = { "essential", "utility", "buffs", "bars" }
local NOTES = {
	essential = "Основные: крупные иконки главных способностей с перезарядкой.",
	utility = "Вспомогательные: те же иконки, но мельче — прерывания, защита, мобильность.",
	buffs = "Баффы: иконки ваших полезных эффектов (проки, усиления), которые вы выберете.",
	bars = "Полосы: то же, что баффы, но полоской с названием и оставшимся временем.",
	general = "Все блоки — одна панель: тяните их друг относительно друга. На экране панель двигается HUD-менеджером.",
}
local SAMPLE = { "Interface\\Icons\\Spell_Nature_Lightning", "Interface\\Icons\\Spell_Fire_FlameBolt", "Interface\\Icons\\Spell_Holy_HolyBolt",
	"Interface\\Icons\\Ability_Warrior_Charge", "Interface\\Icons\\Spell_Shadow_ShadowBolt", "Interface\\Icons\\Spell_Frost_FrostBolt02",
	"Interface\\Icons\\Ability_Rogue_Sprint", "Interface\\Icons\\Spell_Nature_Bloodlust" }
local SAMPLE_N = { essential = 6, utility = 4, buffs = 3, bars = 2 }
local CAT = { essential = "E", utility = "U" }

local canvas, pvb, pv, rows, details = nil, {}, {}, {}, {}
local selected, cur, Z = "essential", "essential", 2
local built = false
local shiftY = -6

local function C() return SP.db.cd end
local function W() return SP.Editor.W end

---------------------------------------------------------------- размеры блоков
local function Icons(key)
	local icons = SP.CD.PreviewIcons(key)
	if #icons == 0 then
		icons = {}
		for i = 1, SAMPLE_N[key] do icons[i] = SAMPLE[(i - 1) % #SAMPLE + 1] end
	end
	local n = math.min(#icons, 12)
	return icons, n
end
-- реальные размеры блока (в пикселях игры)
local function BlockSize(key)
	local cfg = C()[key]
	local _, n = Icons(key)
	if key == "bars" then
		local w, h, gap = SP.Clamp(cfg.w, 80, 400), SP.Clamp(cfg.h, 10, 40), SP.Clamp(cfg.gap, 0, 12)
		return w, n * h + (n - 1) * gap, n
	end
	local sz, gap, per = SP.Clamp(cfg.size, 16, 80), SP.Clamp(cfg.gap, 0, 12), math.max(1, cfg.perRow)
	local cols, rws = math.min(n, per), math.ceil(n / per)
	return cols * (sz + gap) - gap, rws * (sz + gap) - gap, n
end

---------------------------------------------------------------- подробные настройки
local DET = {}
local function ElemChecks(p, key, a, b, y)
	local w = W()
	w.Check(p, a[2], function() return C()[key][a[1]].on end, function(v) C()[key][a[1]].on = v end, 0, y, 165)
	w.Check(p, b[2], function() return C()[key][b[1]].on end, function(v) C()[key][b[1]].on = v end, 175, y, 165)
end

-- «Состав» блока основных/вспомогательных: поле поиска со списком подходящих способностей и список уже добавленных
local function SpellsPanel(p, key)
	local cat = CAT[key]
	local other = (key == "essential") and "U" or "E"
	local otherName = (key == "essential") and "Вспомог." or "Основн."
	local e = CreateFrame("EditBox", "SirusBarsCDAdd" .. key, p, "InputBoxTemplate")
	e:SetPoint("TOPLEFT", 6, -16); e:SetSize(270, 20); e:SetAutoFocus(false); e:SetMaxLetters(60); e:SetFont(S.font, 11)
	UI.Text(p, "Добавить способность — щёлкните в поле и выберите из списка:", 10, S.muted, 0, 0)
	local rws, content = {}, nil
	local function refreshList()
		local cdb = SP.db.cd
		local ids = {}
		for _, id in ipairs(cdb.order) do if cdb.spells[id] == cat then ids[#ids + 1] = id end end
		content:SetHeight(math.max(10, #ids * 24))
		for i, id in ipairs(ids) do
			local r = rws[i]
			if not r then
				r = CreateFrame("Frame", nil, content); r:SetSize(320, 22)
				r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				r.name = r:CreateFontString(nil, "OVERLAY"); r.name:SetFont(S.font, 11); r.name:SetPoint("LEFT", 26, 0); r.name:SetWidth(150); r.name:SetJustifyH("LEFT")
				r.name:SetTextColor(S.text[1], S.text[2], S.text[3])
				r.move = UI.Button(r, "→ " .. otherName, 84, 20); r.move:SetPoint("LEFT", 180, 0)
				r.del = UI.Button(r, "x", 24, 20); r.del:SetPoint("LEFT", 270, 0)
				rws[i] = r
			end
			local nm, icon = GetSpellInfo(id)
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * 24)
			r.icon:SetTexture(icon); r.name:SetText(nm or ("ID " .. id))
			r.move:SetScript("OnClick", function() cdb.spells[id] = other; SP:ApplyAll(); refreshList() end)
			r.del:SetScript("OnClick", function() SP.CD.RemoveSpell(id); SP:ApplyAll(); refreshList() end)
			r:Show()
		end
		for i = #ids + 1, #rws do rws[i]:Hide() end
	end
	UI.Suggest(e, function(q) return SP.CD.Candidates(q) end, function(item)
		SP.CD.AddSpell(item.id, cat); e:SetText(""); SP:ApplyAll(); refreshList()
	end, false, true)
	local add = UI.Button(p, "Добавить", 64, 22); add:SetPoint("TOPLEFT", 284, -14)
	add:SetScript("OnClick", function()
		local ok, res = SP.CD.AddByText(e:GetText(), cat)
		if ok then e:SetText(""); SP:ApplyAll(); refreshList() else print("|cffffd100SirusBars|r: " .. res) end
	end)
	local sf = CreateFrame("ScrollFrame", "SirusBarsCDScroll" .. key, p, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, -46); sf:SetSize(320, 112)
	content = CreateFrame("Frame", nil, sf); content:SetSize(316, 10); sf:SetScrollChild(content)
	local b = UI.Button(p, "Добавить всю книгу", 150, 20); b:SetPoint("TOPLEFT", 0, -164)
	b:SetScript("OnClick", function()
		local n = SP.CD.ScanBook(true); print("|cffffd100SirusBars|r: добавлено заклинаний: " .. n); SP:ApplyAll(); refreshList()
	end)
	local auto = W().Check(p, "Находить автоматически", function() return C().auto end, function(v) C().auto = v end, 160, -165, 175)
	p.items[#p.items + 1] = refreshList
end

-- две вкладки внутри панели деталей: возвращает (вкладка A, вкладка B)
local function TwoTabs(p, nameA, nameB)
	local va, vb = CreateFrame("Frame", nil, p), CreateFrame("Frame", nil, p)
	for _, f in ipairs({ va, vb }) do f:SetPoint("TOPLEFT", 0, -28); f:SetSize(350, 180); f.items = {} end
	local ba, bb = UI.Button(p, nameA, 110, 22), UI.Button(p, nameB, 110, 22)
	ba:SetPoint("TOPLEFT", 0, 0); bb:SetPoint("TOPLEFT", 116, 0)
	local function show(which)
		if which == "a" then va:Show(); vb:Hide() else va:Hide(); vb:Show() end
		ba:SetSelected(which == "a"); bb:SetSelected(which == "b")
	end
	ba:SetScript("OnClick", function() show("a") end); bb:SetScript("OnClick", function() show("b") end)
	p.items[#p.items + 1] = function()
		for _, fn in ipairs(va.items) do fn() end
		for _, fn in ipairs(vb.items) do fn() end
	end
	show("a")
	return va, vb
end

-- «Баффы» блока иконок/полос: поле поиска (список предлагается сразу), список добавленных с кнопкой «Отслеживать», оповещение
local function BuffsPanel(p, key)
	local w = W()
	UI.Text(p, "Добавить бафф — щёлкните в поле и выберите из списка:", 10, S.muted, 0, 0)
	local e = CreateFrame("EditBox", "SirusBarsBuffAdd" .. key, p, "InputBoxTemplate")
	e:SetPoint("TOPLEFT", 6, -16); e:SetSize(250, 20); e:SetAutoFocus(false); e:SetMaxLetters(60); e:SetFont(S.font, 11)
	local rws, content = {}, nil
	local function refreshList()
		local names = SP.CD.BuffNames(key)
		content:SetHeight(math.max(10, #names * 26))
		for i, nm in ipairs(names) do
			local r = rws[i]
			if not r then
				r = CreateFrame("Frame", nil, content); r:SetSize(316, 24)
				r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				r.name = r:CreateFontString(nil, "OVERLAY"); r.name:SetFont(S.font, 11); r.name:SetPoint("LEFT", 26, 0); r.name:SetWidth(118); r.name:SetJustifyH("LEFT")
				r.name:SetTextColor(S.text[1], S.text[2], S.text[3])
				r.track = UI.Check(r, "Отслеживать", 120, function(v) SP.CD.SetTrack(key, r.nm, v); SP:ApplyAll() end)
				r.track:SetPoint("LEFT", 150, 0)
				r.del = UI.Button(r, "x", 24, 20); r.del:SetPoint("LEFT", 284, 0)
				rws[i] = r
			end
			r.nm = nm
			local _, _, icon = GetSpellInfo(nm)
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * 26)
			r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark"); r.name:SetText(nm)
			r.track:SetChecked(SP.CD.IsTracked(key, nm))
			r.del:SetScript("OnClick", function() SP.CD.RemoveBuff(key, nm); SP:ApplyAll(); refreshList() end)
			r:Show()
		end
		for i = #names + 1, #rws do rws[i]:Hide() end
	end
	UI.Suggest(e, function(q) return SP.CD.BuffCandidates(q, C()[key].list) end, function(item)
		SP.CD.AddBuff(key, item.text); e:SetText(""); SP:ApplyAll(); refreshList()
	end, false, true)
	local add = UI.Button(p, "Добавить", 70, 22); add:SetPoint("TOPLEFT", 264, -14)
	add:SetScript("OnClick", function()
		if SP.CD.AddBuff(key, e:GetText()) then e:SetText(""); SP:ApplyAll(); refreshList() end
	end)
	e:SetScript("OnEnterPressed", function(self)
		if SP.CD.AddBuff(key, self:GetText()) then self:SetText(""); SP:ApplyAll(); refreshList() end
		self:ClearFocus()
	end)
	local sf = CreateFrame("ScrollFrame", "SirusBarsBuffScroll" .. key, p, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, -44); sf:SetSize(320, 78)
	content = CreateFrame("Frame", nil, sf); content:SetSize(316, 10); sf:SetScrollChild(content)
	UI.Text(p, "«Отслеживать» — бафф виден серым, пока его нет на вас (например, ждёте баф от тиммейта).", 9, S.muted, 0, -126):SetWidth(335)
	w.Check(p, "Оповещать при входе в бой, если нет отслеживаемых", function() return C()[key].alert.on end, function(v) C()[key].alert.on = v end, 0, -146, 340)
	w.Check(p, "Со звуковым сигналом", function() return C()[key].alert.sound end, function(v) C()[key].alert.sound = v end, 0, -168, 175)
	local test = UI.Button(p, "Показать пример", 140, 20); test:SetPoint("TOPLEFT", 180, -192)
	test:SetScript("OnClick", function() SP.CD.TestAlert(C()[key].alert.snd) end)
	local snd = UI.Button(p, "", 160, 20); snd:SetPoint("TOPLEFT", 180, -168)
	local function label() snd:SetText(SP.Watch.SoundName(C()[key].alert.snd)) end
	snd:SetScript("OnClick", function()
		SP.Watch.ChooseSound(C()[key].alert.snd, function(k) C()[key].alert.snd = k; label() end)
	end)
	p.items[#p.items + 1] = label; label()
	p.items[#p.items + 1] = refreshList
end

local function IconBlock(key)
	return function(p)
		local w = W()
		local view, comp = TwoTabs(p, "Вид", "Состав")
		w.Check(view, "Показывать блок", function() return C()[key].on end, function(v) C()[key].on = v end, 0, 0, 165)
		w.Check(view, "Только в бою", function() return C()[key].combatOnly end, function(v) C()[key].combatOnly = v end, 175, 0, 165)
		w.Slider(view, "Размер иконки", 20, 70, 1, function() return C()[key].size end, function(v) C()[key].size = v end, 0, -24)
		w.Slider(view, "В ряду", 1, 12, 1, function() return C()[key].perRow end, function(v) C()[key].perRow = v end, 175, -24)
		w.Slider(view, "Промежуток", 0, 12, 1, function() return C()[key].gap end, function(v) C()[key].gap = v end, 0, -70)
		w.Slider(view, "Цифры времени (0 = авто)", 0, 40, 1, function() return C()[key].timer.size end, function(v) C()[key].timer.size = v end, 175, -70)
		ElemChecks(view, key, { "timer", "Время перезарядки" }, { "count", "Заряды / стаки" }, -118)
		w.Slider(view, "Цифры зарядов (0 = авто)", 0, 30, 1, function() return C()[key].count.size end, function(v) C()[key].count.size = v end, 0, -140)
		SpellsPanel(comp, key)
	end
end
DET.essential = IconBlock("essential")
DET.utility = IconBlock("utility")
DET.buffs = function(p)
	local w = W()
	local view, comp = TwoTabs(p, "Вид", "Баффы")
	w.Check(view, "Показывать блок", function() return C().buffs.on end, function(v) C().buffs.on = v end, 0, 0, 165)
	w.Check(view, "Только в бою", function() return C().buffs.combatOnly end, function(v) C().buffs.combatOnly = v end, 175, 0, 165)
	w.Slider(view, "Размер иконки", 20, 70, 1, function() return C().buffs.size end, function(v) C().buffs.size = v end, 0, -24)
	w.Slider(view, "В ряду", 1, 12, 1, function() return C().buffs.perRow end, function(v) C().buffs.perRow = v end, 175, -24)
	w.Check(view, "Мои дебаффы на цели тоже", function() return C().buffs.target end, function(v) C().buffs.target = v end, 0, -72, 340)
	ElemChecks(view, "buffs", { "timer", "Время" }, { "count", "Стаки" }, -98)
	BuffsPanel(comp, "buffs")
end
DET.bars = function(p)
	local w = W()
	local view, comp = TwoTabs(p, "Вид", "Баффы")
	w.Check(view, "Показывать блок", function() return C().bars.on end, function(v) C().bars.on = v end, 0, 0, 165)
	w.Check(view, "Только в бою", function() return C().bars.combatOnly end, function(v) C().bars.combatOnly = v end, 175, 0, 165)
	w.Slider(view, "Ширина", 100, 400, 5, function() return C().bars.w end, function(v) C().bars.w = v end, 0, -24)
	w.Slider(view, "Высота", 12, 40, 1, function() return C().bars.h end, function(v) C().bars.h = v end, 175, -24)
	w.Slider(view, "Промежуток", 0, 12, 1, function() return C().bars.gap end, function(v) C().bars.gap = v end, 0, -70)
	ElemChecks(view, "bars", { "name", "Название" }, { "time", "Время" }, -118)
	BuffsPanel(comp, "bars")
end
DET.general = function(p)
	local w = W()
	w.Check(p, "Панель кулдаунов", function() return C().enabled end, function(v) C().enabled = v end, 0, 0, 340)
	w.Check(p, "Подсветка в момент готовности", function() return C().glow end, function(v) C().glow = v end, 0, -26, 340)
	w.Check(p, "Серая иконка на перезарядке", function() return C().grey end, function(v) C().grey = v end, 0, -52, 340)
	w.Check(p, "Свободное перетаскивание панели", function() return C().free end, function(v) C().free = v end, 0, -78, 340)
	UI.Text(p, "Положение всей панели на экране меняется через HUD-менеджер. «Свободное перетаскивание» нужно только если его нет: тогда панель тянется мышью прямо на экране.", 10, S.muted, 0, -112):SetWidth(340)
end

---------------------------------------------------------------- выбор
local function Select(key)
	selected = key
	if BLOCKS[key] then cur = key end
	for _, r in ipairs(rows) do r.btn:SetSelected(r.key == key) end
	for kk, d in pairs(details) do if kk == key then d:Show() else d:Hide() end end
	if not details[key] and DET[key] then
		local d = CreateFrame("Frame", nil, EC.host); d.items = {}
		d:SetAllPoints(EC.host); DET[key](d); details[key] = d; d:Show()
	end
	EC.RefreshDetails()
	EC.Refresh()
	canvas:Highlight(BLOCKS[key] and key or nil)
end

function EC.RefreshDetails()
	local d = details[selected]
	if d then for _, fn in ipairs(d.items) do fn() end end
	for _, v in ipairs(ENTRIES) do if v[1] == selected and EC.title then EC.title:SetText(v[2]) end end
end

---------------------------------------------------------------- превью
local function MakeElem(key)
	local f = canvas:Element(key, function(k) canvas:Highlight(k) end, function(self, rect)
		local e = C()[cur][key]
		if not e then return end
		local first = pvb[cur].first
		if type(first) ~= "table" then return end
		local ep, bp, x, y = SP.DeriveAnchor(rect, SP.Canvas.RectOf(first))
		x, y = floor(x / Z + 0.5), floor(y / Z + 0.5)
		if math.abs(x) <= 1 then x = 0 end
		if math.abs(y) <= 1 then y = 0 end
		e.ep, e.bp, e.x, e.y = ep, bp, x, y
	end)
	f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetFont(S.font, 12, "OUTLINE"); f.fs:SetPoint("CENTER")
	pv[key] = f
	return f
end

local function MakeBlock(key)
	local f = canvas:Element(key, Select, function(self, rect)
		-- новое смещение центра блока относительно общей точки (вверх положительно)
		local ox = canvas.P:GetLeft() + canvas.cx
		local oy = canvas.P:GetTop() - canvas.cy
		local cfg = C()[key]
		cfg.ox = floor(((rect.l + rect.r) / 2 - ox) / Z + 0.5)
		cfg.oy = floor(((rect.b + rect.t) / 2 - oy) / Z + 0.5)
	end)
	f.cells = {}
	pvb[key] = f
	return f
end

local function PlaceEl(f, ref, e) f:ClearAllPoints(); f:SetPoint(e.ep, ref, e.bp, e.x * Z, e.y * Z) end

local function Cell(f, i, isBar)
	local t = f.cells[i]
	if not t then
		t = CreateFrame("Frame", nil, f)
		t.tex = t:CreateTexture(nil, "ARTWORK"); t.tex:SetAllPoints()
		f.cells[i] = t
	end
	if isBar then t.tex:SetTexture(S.bar); t.tex:SetTexCoord(0, 1, 0, 1); t.tex:SetVertexColor(0.95, 0.75, 0.2, 1)
	else t.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92); t.tex:SetVertexColor(1, 1, 1, 1) end
	return t
end

function EC.Refresh()
	if not built or not SP.db then return end
	local c = C()
	-- общий охват блоков
	local minx, maxx, miny, maxy
	local info = {}
	for _, key in ipairs(KEYS) do
		if c[key].on then
			local w, h, n = BlockSize(key)
			local cx, cy = c[key].ox or 0, c[key].oy or 0
			info[key] = { w = w, h = h, n = n, cx = cx, cy = cy }
			minx = math.min(minx or (cx - w / 2), cx - w / 2); maxx = math.max(maxx or (cx + w / 2), cx + w / 2)
			miny = math.min(miny or (cy - h / 2), cy - h / 2); maxy = math.max(maxy or (cy + h / 2), cy + h / 2)
		end
	end
	canvas.note:SetText(NOTES[selected] or "")
	for _, k in ipairs({ "timer", "count", "name", "time" }) do pv[k]:Hide() end
	if not minx then
		for _, key in ipairs(KEYS) do pvb[key]:Hide() end
		Z = 1; canvas.zoom = 1; canvas.cx, canvas.cy = PW / 2, PH / 2 - shiftY
		canvas:DrawGrid(); canvas:RefreshChecks()
		for _, r in ipairs(rows) do if r.check then r.check:SetChecked(c[r.key].on and true or false) end end
		return
	end
	local bw, bh, bcx, bcy = maxx - minx, maxy - miny, (minx + maxx) / 2, (miny + maxy) / 2
	Z = math.min(3, 600 / math.max(bw, 1), 190 / math.max(bh, 1))
	if Z >= 1 then Z = floor(Z * 2) / 2 else Z = math.max(0.3, Z) end
	Z = math.min(8, Z * SP.Canvas.Zoom())
	canvas.zoom = Z
	canvas.cx, canvas.cy = PW / 2 - bcx * Z, PH / 2 - shiftY + bcy * Z   -- общая точка в координатах холста
	for _, key in ipairs(KEYS) do
		local f, d, cfg = pvb[key], info[key], c[key]
		if not d then f:Hide() else
			for _, t in ipairs(f.cells) do t:Hide() end
			local icons = Icons(key)
			if key == "bars" then
				local w, h, gap = SP.Clamp(cfg.w, 80, 400), SP.Clamp(cfg.h, 10, 40), SP.Clamp(cfg.gap, 0, 12)
				for i = 1, d.n do
					local t = Cell(f, i, true)
					t:SetSize(w * Z, h * Z); t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(i - 1) * (h + gap) * Z); t:Show()
				end
			else
				local sz, gap, per = SP.Clamp(cfg.size, 16, 80), SP.Clamp(cfg.gap, 0, 12), math.max(1, cfg.perRow)
				for i = 1, d.n do
					local t = Cell(f, i, false)
					t.tex:SetTexture(icons[i])
					local row, col = floor((i - 1) / per), (i - 1) % per
					t:SetSize(sz * Z, sz * Z); t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", col * (sz + gap) * Z, -row * (sz + gap) * Z); t:Show()
				end
			end
			f.first = f.cells[1]
			f:SetSize(math.max(4, d.w * Z), math.max(4, d.h * Z))
			f:ClearAllPoints(); f:SetPoint("CENTER", canvas.P, "CENTER", (d.cx - bcx) * Z, (d.cy - bcy) * Z + shiftY)
			f:Show()
		end
	end
	-- внутренние элементы выбранного блока
	local cfg, d = c[cur], info[cur]
	if d then
		local first = pvb[cur].first
		if cur == "bars" then
			local h = SP.Clamp(cfg.h, 10, 40)
			local ne, te = cfg.name, cfg.time
			pv.name.fs:SetFont(S.font, math.max(7, (ne.size > 0 and ne.size or math.max(8, h - 7)) * Z), "OUTLINE"); pv.name.fs:SetText("Название")
			pv.time.fs:SetFont(S.font, math.max(7, (te.size > 0 and te.size or math.max(8, h - 7)) * Z), "OUTLINE"); pv.time.fs:SetText("12")
			pv.name:SetSize(pv.name.fs:GetStringWidth() + 4, h * Z); PlaceEl(pv.name, first, ne)
			pv.time:SetSize(pv.time.fs:GetStringWidth() + 4, h * Z); PlaceEl(pv.time, first, te)
			if ne.on then pv.name:Show() end
			if te.on then pv.time:Show() end
		else
			local sz = SP.Clamp(cfg.size, 16, 80)
			local te, ce = cfg.timer, cfg.count
			local ts, cs = te.size > 0 and te.size or math.max(9, floor(sz * 0.36)), ce.size > 0 and ce.size or math.max(8, floor(sz * 0.28))
			pv.timer.fs:SetFont(S.font, math.max(7, ts * Z), "OUTLINE"); pv.timer.fs:SetText("12")
			pv.count.fs:SetFont(S.font, math.max(7, cs * Z), "OUTLINE"); pv.count.fs:SetText("2")
			pv.timer:SetSize(pv.timer.fs:GetStringWidth() + 4, ts * Z); PlaceEl(pv.timer, first, te)
			pv.count:SetSize(pv.count.fs:GetStringWidth() + 4, cs * Z); PlaceEl(pv.count, first, ce)
			if te.on then pv.timer:Show() end
			if ce.on then pv.count:Show() end
		end
	end
	-- уголок размера у первой иконки (размер иконки) или полосы (ширина/высота) выбранного блока
	if d and pvb[cur].first then
		EC.grip:ClearAllPoints(); EC.grip:SetPoint("CENTER", pvb[cur].first, "BOTTOMRIGHT", 0, 0); EC.grip:Show()
	else
		EC.grip:Hide()
	end
	canvas:DrawGrid()
	canvas:RefreshChecks()
	for _, r in ipairs(rows) do if r.check then r.check:SetChecked(c[r.key].on and true or false) end end
end

---------------------------------------------------------------- список
local function BuildList(page)
	local L = CreateFrame("Frame", nil, page)
	L:SetPoint("TOPLEFT", 0, -PH - 12); L:SetSize(270, 230)
	UI.Text(L, "Блоки кулдаунов", 12, S.gold, 0, 0)
	for i, v in ipairs(ENTRIES) do
		local key, label = v[1], v[2]
		local y = -22 - (i - 1) * 27
		local r = { key = key }
		if BLOCKS[key] then
			local ck = UI.Check(L, "", 24, function(on) C()[key].on = on; if on then Select(key) end; SP:ApplyAll() end)
			ck:SetPoint("TOPLEFT", 0, y); r.check = ck
		end
		local b = UI.Button(L, label, 190, 22); b:SetPoint("TOPLEFT", 28, y)
		b:SetScript("OnClick", function() Select(key) end)
		r.btn = b
		local dots = UI.Button(L, "...", 30, 22); dots:SetPoint("LEFT", b, "RIGHT", 4, 0)
		dots:SetScript("OnClick", function() Select(key) end)
		rows[#rows + 1] = r
	end
end

function EC.Build(page)
	canvas = SP.Canvas.New(page, PW, PH, { hint = "Тяните блоки друг относительно друга; колесо — масштаб", onChanged = function() SP:ApplyAll() end,
		onZoom = function() EC.Refresh() end })
	canvas.cx, canvas.cy = PW / 2, PH / 2 - shiftY
	for _, key in ipairs(KEYS) do MakeBlock(key) end
	for _, k in ipairs({ "timer", "count", "name", "time" }) do MakeElem(k) end
	EC.grip = SP.Canvas.AttachGrip(canvas.P, canvas.P, function() return Z end,
		function()
			local cfg = C()[cur]
			if cur == "bars" then return cfg.w, cfg.h end
			return cfg.size, cfg.size
		end,
		function(w, h)
			local cfg = C()[cur]
			if cur == "bars" then cfg.w = math.max(60, math.min(500, w)); cfg.h = math.max(8, math.min(60, h))
			else cfg.size = math.max(16, math.min(100, math.max(w, h))) end
			SP:ApplyAll()
		end)
	BuildList(page)
	local host = CreateFrame("Frame", nil, page)
	host:SetPoint("TOPLEFT", 290, -PH - 12); host:SetSize(350, 240)
	EC.title = UI.Text(host, "", 12, S.gold, 0, 0); EC.title:SetWidth(200); EC.title:SetHeight(14); EC.title:SetJustifyH("LEFT")
	local reset = UI.Button(host, "Сбросить элемент", 130, 20); reset:SetPoint("TOPRIGHT", 0, 2)
	reset:SetScript("OnClick", function()
		local c, d = C(), SP.defaults.cd
		if BLOCKS[selected] then c[selected] = SP.DeepCopy(d[selected])
		elseif selected == "general" then c.enabled, c.glow, c.grey, c.free = d.enabled, d.glow, d.grey, d.free end
		SP:ApplyAll(); EC.RefreshDetails()
	end)
	EC.reset = reset
	local inner = CreateFrame("Frame", nil, host); inner:SetPoint("TOPLEFT", 0, -24); inner:SetSize(350, 216)
	EC.host = inner
	built = true
	Select("essential")
end
SP:OnApply(function() if built then EC.Refresh() end end)
SP:OnProfileChanged(function() if built then EC.Refresh(); EC.RefreshDetails() end end)
