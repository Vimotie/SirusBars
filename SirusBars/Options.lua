local ADDON, SP = ...
local S, UI, W = SP.Style, SP.UI, nil
local win, pages, tabs = nil, {}, {}
local uid = 0

local function Changed() SP:ApplyAll() end

---------------------------------------------------------------- страница «Общее»
local function PageGeneral(p)
	local W = SP.Editor.W
	local d = function() return SP.db end
	UI.Text(p, "Плашки", 12, S.gold, 0, 0)
	W.Check(p, "Включить плашки SirusBars", function() return d().enabled end, function(v) d().enabled = v end, 0, -18, 260)
	UI.Text(p, "Счётчик «мобов на мне»", 12, S.gold, 0, -56)
	W.Check(p, "Показывать счётчик", function() return d().counter.enabled end, function(v) d().counter.enabled = v end, 0, -74, 260)
	W.Check(p, "Скрывать, когда 0", function() return d().counter.hideZero end, function(v) d().counter.hideZero = v end, 0, -98, 260)
	W.Check(p, "Закрепить (снимите, чтобы перетащить)", function() return d().counter.locked end, function(v) d().counter.locked = v end, 0, -122, 300)
	UI.Text(p, "Кнопка у миникарты", 12, S.gold, 0, -160)
	W.Check(p, "Скрыть кнопку (настройки: /sbars)", function() return SP.global.minimap.hide end, function(v) SP.global.minimap.hide = v end, 0, -178, 320)
end

---------------------------------------------------------------- страница «Профили»
local function PageProfiles(p)
	p.items = p.items or {}
	local cur = UI.Text(p, "", 12, S.gold, 0, 0)
	p.items[#p.items + 1] = function() cur:SetText("Текущий профиль: " .. SP.profileName) end
	local b = UI.Button(p, "Следующий профиль", 160, 22); b:SetPoint("TOPLEFT", 0, -24)
	b:SetScript("OnClick", function()
		local names, idx = SP:ProfileNames(), 1
		for i, n in ipairs(names) do if n == SP.profileName then idx = i end end
		SP:UseProfile(names[idx % #names + 1])
	end)
	b = UI.Button(p, "Сбросить", 90, 22); b:SetPoint("TOPLEFT", 168, -24)
	b:SetScript("OnClick", function() SP:ResetProfile() end)
	b = UI.Button(p, "Удалить", 90, 22); b:SetPoint("TOPLEFT", 266, -24)
	b:SetScript("OnClick", function()
		local ok, err = SP:DeleteProfile(SP.profileName)
		if not ok then print("|cffffd100SirusBars|r: " .. err) end
	end)
	UI.Text(p, "Новый профиль (копия текущего):", 11, S.text, 0, -62)
	local e = CreateFrame("EditBox", "SirusBarsNewProfile", p, "InputBoxTemplate")
	e:SetPoint("TOPLEFT", 6, -82); e:SetSize(190, 20); e:SetAutoFocus(false); e:SetMaxLetters(30); e:SetFont(S.font, 11)
	b = UI.Button(p, "Создать", 90, 22); b:SetPoint("TOPLEFT", 206, -80)
	b:SetScript("OnClick", function()
		local ok, err = SP:NewProfile(e:GetText())
		if ok then e:SetText("") else print("|cffffd100SirusBars|r: " .. err) end
	end)
	-- автопрофили по месту
	UI.Text(p, "Автопрофиль по месту", 12, S.gold, 380, 0)
	local ctxs = { { "party", "Подземелье (5)" }, { "raid", "Рейд" }, { "pvp", "Поле боя" }, { "arena", "Арена" }, { "world", "Открытый мир" } }
	for i, c in ipairs(ctxs) do
		UI.Text(p, c[2], 11, S.text, 380, -22 - (i - 1) * 26 - 4)
		local ab = UI.Button(p, "", 130, 22); ab:SetPoint("TOPLEFT", 500, -22 - (i - 1) * 26)
		local function refresh() ab:SetText(SP.root.auto[c[1]] or "- нет -") end
		ab:SetScript("OnClick", function()
			local names, idx = { false }, 1
			for _, n in ipairs(SP:ProfileNames()) do names[#names + 1] = n end
			for k, n in ipairs(names) do if n == SP.root.auto[c[1]] then idx = k end end
			SP.root.auto[c[1]] = names[idx % #names + 1] or nil
			refresh(); SP:AutoProfile()
		end)
		p.items[#p.items + 1] = refresh
	end
	UI.Text(p, "При входе в это место включается выбранный профиль; при выходе в мир возвращается прежний.", 9, S.muted, 380, -156):SetWidth(250)
	UI.Text(p, "Экспорт и импорт (строка для переноса настроек):", 11, S.text, 0, -166)
	local sf = CreateFrame("ScrollFrame", "SirusBarsIOScroll", p, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, -188); sf:SetSize(590, 130)
	local box = CreateFrame("EditBox", "SirusBarsIOBox", sf)
	box:SetMultiLine(true); box:SetAutoFocus(false); box:SetMaxLetters(0)
	box:SetWidth(580); box:SetHeight(130); box:SetFont(S.font, 10)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	sf:SetScrollChild(box)
	b = UI.Button(p, "Экспортировать", 140, 22); b:SetPoint("TOPLEFT", 0, -326)
	b:SetScript("OnClick", function() box:SetText(SP:ExportProfile()); box:SetFocus(); box:HighlightText() end)
	b = UI.Button(p, "Импортировать", 140, 22); b:SetPoint("TOPLEFT", 150, -326)
	b:SetScript("OnClick", function()
		local ok, res = SP:ImportProfile(box:GetText())
		if ok then box:SetText(""); print("|cffffd100SirusBars|r: загружен профиль «" .. res .. "»")
		else print("|cffffd100SirusBars|r: " .. res) end
	end)
end


---------------------------------------------------------------- страница «Группа»
local function PageGroup(p)
	local W = SP.Editor.W
	local g = function() return SP.db.grp end
	UI.Text(p, "Отрицательные эффекты над тиммейтами", 12, S.gold, 0, 0)
	UI.Text(p, "Иконки над групповыми фреймами; цвет рамки показывает тип эффекта.", 10, S.muted, 0, -18)
	W.Check(p, "Показывать эффекты над тиммейтами", function() return g().debuffs.on end, function(v) g().debuffs.on = v end, 0, -36, 300)
	W.Slider(p, "Размер иконки", 12, 40, 1, function() return g().debuffs.size end, function(v) g().debuffs.size = v end, 0, -64)
	W.Slider(p, "Иконок максимум", 1, 8, 1, function() return g().debuffs.max end, function(v) g().debuffs.max = v end, 175, -64)
	W.Cycle(p, "Где", { { "above", "над фреймом" }, { "below", "под фреймом" } },
		function() return g().debuffs.pos end, function(v) g().debuffs.pos = v end, 350, -80, 190)
	UI.Text(p, "Какие эффекты показывать (цвет = цвет рамки):", 11, S.text, 0, -122)
	W.Check(p, "|cff3399ffМагия|r", function() return g().debuffs.Magic end, function(v) g().debuffs.Magic = v end, 0, -142, 120)
	W.Check(p, "|cffb340e6Проклятия|r", function() return g().debuffs.Curse end, function(v) g().debuffs.Curse = v end, 125, -142, 130)
	W.Check(p, "|cffa6731fБолезни|r", function() return g().debuffs.Disease end, function(v) g().debuffs.Disease = v end, 265, -142, 120)
	W.Check(p, "|cff1acc33Яды|r", function() return g().debuffs.Poison end, function(v) g().debuffs.Poison = v end, 390, -142, 90)
	W.Check(p, "|cffd92626Прочие|r", function() return g().debuffs.other end, function(v) g().debuffs.other = v end, 485, -142, 120)
	W.Check(p, "Только то, что я могу снять (по классу)", function() return g().debuffs.mineOnly end, function(v) g().debuffs.mineOnly = v end, 0, -172, 400)
	UI.Text(p, "Мобы на тиммейтах", 12, S.gold, 0, -214)
	UI.Text(p, "Число мобов, смотрящих на каждого игрока группы, — в углу его фрейма (удобно танку).", 10, S.muted, 0, -232)
	W.Check(p, "Показывать число мобов на тиммейтах", function() return g().mobs.on end, function(v) g().mobs.on = v end, 0, -250, 340)
	UI.Text(p, "Привязка идёт к стандартным групповым фреймам: PartyMemberFrame, CompactPartyFrame, CompactRaidFrame.", 10, S.muted, 0, -290)
end

---------------------------------------------------------------- страница «Кулдауны»
local CATS = { { "E", "Основные" }, { "U", "Вспомогат." }, { "H", "Скрыт" } }
local function PageCooldowns(p)
	local W = SP.Editor.W
	local c = function() return SP.db.cd end
	W.Check(p, "Панель кулдаунов", function() return c().enabled end, function(v) c().enabled = v end, 0, 0, 170)
	W.Check(p, "Подсветка готовности", function() return c().glow end, function(v) c().glow = v end, 200, 0, 190)
	W.Check(p, "Серый на перезарядке", function() return c().grey end, function(v) c().grey = v end, 410, 0, 190)

	local subs, sbtn = {}, {}
	local names = { { "spells", "Заклинания" }, { "essential", "Основные" }, { "utility", "Вспомогательные" }, { "buffs", "Баффы" }, { "bars", "Полосы" } }
	local function Show(key)
		for k, f in pairs(subs) do if k == key then f:Show() else f:Hide() end end
		for k, b in pairs(sbtn) do b:SetSelected(k == key) end
		p.curSub = key
		if key == "spells" and p.RefreshList then p.RefreshList() end
		for _, fn in ipairs(subs[key].items) do fn() end
	end
	for i, v in ipairs(names) do
		local f = CreateFrame("Frame", nil, p); f:SetPoint("TOPLEFT", 0, -72); f:SetSize(640, 400); f.items = {}; f:Hide()
		subs[v[1]] = f
		local b = UI.Button(p, v[2], 122, 22); b:SetPoint("TOPLEFT", (i - 1) * 126, -38)
		b:SetScript("OnClick", function() Show(v[1]) end)
		sbtn[v[1]] = b
	end

	-- блоки значков: общие настройки
	local function IconBlock(key, title, hint)
		local f = subs[key]
		UI.Text(f, title, 12, S.gold, 0, 0)
		UI.Text(f, hint, 10, S.muted, 0, -18)
		W.Check(f, "Показывать блок", function() return c()[key].on end, function(v) c()[key].on = v end, 0, -36, 200)
		W.Check(f, "Закрепить (снимите, чтобы перетащить)", function() return c()[key].locked end, function(v) c()[key].locked = v end, 220, -36, 330)
		W.Slider(f, "Размер иконки", 20, 70, 1, function() return c()[key].size end, function(v) c()[key].size = v end, 0, -66)
		W.Slider(f, "В ряду", 1, 12, 1, function() return c()[key].perRow end, function(v) c()[key].perRow = v end, 175, -66)
		W.Slider(f, "Промежуток", 0, 12, 1, function() return c()[key].gap end, function(v) c()[key].gap = v end, 350, -66)
	end
	IconBlock("essential", "Основные кулдауны", "Крупные иконки главных способностей. Состав задаётся на вкладке «Заклинания».")
	IconBlock("utility", "Вспомогательные кулдауны", "Мельче: прерывания, защита, мобильность. Состав — на вкладке «Заклинания».")

	-- баффы
	local f = subs.buffs
	UI.Text(f, "Отслеживаемые баффы", 12, S.gold, 0, 0)
	UI.Text(f, "Иконки появляются, когда бафф активен.", 10, S.muted, 0, -18)
	W.Check(f, "Показывать блок", function() return c().buffs.on end, function(v) c().buffs.on = v end, 0, -36, 200)
	W.Check(f, "Закрепить (снимите, чтобы перетащить)", function() return c().buffs.locked end, function(v) c().buffs.locked = v end, 220, -36, 330)
	W.Input(f, "Баффы: начните вводить и выбирайте из списка (Enter — применить)", function() return c().buffs.list end, function(v) c().buffs.list = v end, 0, -66, 560,
		function(q) return SP.Suggestions("buffs", q, SP.CD.BookNames()) end)
	W.Check(f, "Мои дебаффы на цели тоже", function() return c().buffs.target end, function(v) c().buffs.target = v end, 0, -112, 260)
	W.Slider(f, "Размер иконки", 20, 70, 1, function() return c().buffs.size end, function(v) c().buffs.size = v end, 0, -140)
	W.Slider(f, "В ряду", 1, 12, 1, function() return c().buffs.perRow end, function(v) c().buffs.perRow = v end, 175, -140)

	-- полосы
	f = subs.bars
	UI.Text(f, "Полосы баффов", 12, S.gold, 0, 0)
	UI.Text(f, "Полоса с названием и оставшимся временем для каждого активного баффа из списка.", 10, S.muted, 0, -18)
	W.Check(f, "Показывать блок", function() return c().bars.on end, function(v) c().bars.on = v end, 0, -36, 200)
	W.Check(f, "Закрепить (снимите, чтобы перетащить)", function() return c().bars.locked end, function(v) c().bars.locked = v end, 220, -36, 330)
	W.Input(f, "Баффы: начните вводить и выбирайте из списка (Enter — применить)", function() return c().bars.list end, function(v) c().bars.list = v end, 0, -66, 560,
		function(q) return SP.Suggestions("buffs", q, SP.CD.BookNames()) end)
	W.Slider(f, "Ширина", 100, 400, 5, function() return c().bars.w end, function(v) c().bars.w = v end, 0, -112)
	W.Slider(f, "Высота", 12, 40, 1, function() return c().bars.h end, function(v) c().bars.h = v end, 175, -112)

	-- заклинания: список с категориями
	f = subs.spells
	UI.Text(f, "Какие способности показывать", 12, S.gold, 0, 0)
	W.Check(f, "Находить автоматически (то, что реально уходило на перезарядку)", function() return c().auto end, function(v) c().auto = v end, 0, -18, 440)
	local b = UI.Button(f, "Добавить всю книгу", 150, 22); b:SetPoint("TOPLEFT", 450, -20)
	b:SetScript("OnClick", function() local n = SP.CD.ScanBook(true); print("|cffffd100SirusBars|r: добавлено заклинаний: " .. n); SP:ApplyAll(); p.RefreshList() end)
	local e = CreateFrame("EditBox", "SirusBarsCDAdd", f, "InputBoxTemplate")
	e:SetPoint("TOPLEFT", 6, -62); e:SetSize(250, 20); e:SetAutoFocus(false); e:SetMaxLetters(60); e:SetFont(S.font, 11)
	UI.Text(f, "Начните вводить название — появится список способностей из вашей книги:", 10, S.muted, 0, -46)
	UI.Suggest(e, function(q) return SP.CD.SearchBook(q) end, function(item)
		SP.CD.AddSpell(item.id, "E"); e:SetText(""); SP:ApplyAll(); p.RefreshList()
	end)
	b = UI.Button(f, "Добавить", 90, 22); b:SetPoint("TOPLEFT", 266, -60)
	b:SetScript("OnClick", function()
		local ok, res = SP.CD.AddByText(e:GetText())
		if ok then e:SetText(""); SP:ApplyAll(); p.RefreshList() else print("|cffffd100SirusBars|r: " .. res) end
	end)
	local sf = CreateFrame("ScrollFrame", "SirusBarsCDScroll", f, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, -92); sf:SetSize(590, 280)
	local content = CreateFrame("Frame", nil, sf); content:SetSize(580, 10); sf:SetScrollChild(content)
	local rows = {}
	function p.RefreshList()
		local cdb = SP.db.cd
		local n = #cdb.order
		content:SetHeight(math.max(10, n * 26))
		for i = 1, n do
			local id = cdb.order[i]
			local r = rows[i]
			if not r then
				r = CreateFrame("Frame", nil, content); r:SetSize(580, 24)
				r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				r.name = r:CreateFontString(nil, "OVERLAY"); r.name:SetFont(S.font, 11); r.name:SetPoint("LEFT", 28, 0); r.name:SetWidth(300); r.name:SetJustifyH("LEFT")
				r.name:SetTextColor(S.text[1], S.text[2], S.text[3])
				r.cat = UI.Button(r, "", 120, 20); r.cat:SetPoint("LEFT", 340, 0)
				r.del = UI.Button(r, "x", 26, 20); r.del:SetPoint("LEFT", 468, 0)
				rows[i] = r
			end
			local nm, icon = GetSpellInfo(id)
			r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * 26)
			r.icon:SetTexture(icon); r.name:SetText(nm or ("ID " .. id))
			local function label() for _, v in ipairs(CATS) do if v[1] == cdb.spells[id] then r.cat:SetText(v[2]) end end end
			label()
			r.cat:SetScript("OnClick", function()
				local idx = 1
				for k, v in ipairs(CATS) do if v[1] == cdb.spells[id] then idx = k end end
				cdb.spells[id] = CATS[idx % #CATS + 1][1]; label(); SP:ApplyAll()
			end)
			r.del:SetScript("OnClick", function() SP.CD.RemoveSpell(id); SP:ApplyAll(); p.RefreshList() end)
			r:Show()
		end
		for i = n + 1, #rows do rows[i]:Hide() end
	end
	p.ShowSub = Show
	Show("spells")
end

---------------------------------------------------------------- окно
local defs = {
	{ "Плашка", function(p) SP.Editor.Build(p) end },
	{ "Кулдауны", PageCooldowns },
	{ "Группа", PageGroup },
	{ "Общее", PageGeneral },
	{ "Профили", PageProfiles },
}

local function BuildWindow()
	win = CreateFrame("Frame", "SirusBarsOptions", UIParent)
	win:SetSize(680, 590); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG")
	UI.MetalPanel(win, 18, 0.97)
	win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton"); win:SetClampedToScreen(true)
	win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:Hide()
	tinsert(UISpecialFrames, "SirusBarsOptions")
	UI.Header(win, "SirusBars", function() win:Hide() end)
	for i, d in ipairs(defs) do
		local page = CreateFrame("Frame", nil, win)
		page:SetPoint("TOPLEFT", 20, -78); page:SetSize(640, 490); page.items = {}
		page:Hide(); pages[i] = page
		d[2](page)
		local t = UI.Button(win, d[1], 120, 24)
		t:SetPoint("TOPLEFT", 20 + (i - 1) * 126, -44)
		t:SetScript("OnClick", function() SP.ShowPage(i) end)
		tabs[i] = t
	end
end

function SP.ShowPage(i)
	for k, p in ipairs(pages) do
		if k == i then p:Show(); for _, fn in ipairs(p.items) do fn() end; if p.ShowSub then p.ShowSub(p.curSub or "spells") end else p:Hide() end
		tabs[k]:SetSelected(k == i)
	end
	win.current = i
	if i == 1 then SP.Editor.Refresh(); SP.Editor.RefreshDetails() end
end

function SP.ToggleOptions()
	if not SP.db then return end
	if not win then BuildWindow(); SP.ShowPage(1) end
	if win:IsShown() then win:Hide() else SP.ShowPage(win.current or 1); win:Show() end
end
SP:OnProfileChanged(function() if win and win:IsShown() then SP.ShowPage(win.current or 1) end end)

---------------------------------------------------------------- кнопка у миникарты
local btn = CreateFrame("Button", "SirusBarsMinimapButton", Minimap)
btn:SetSize(31, 31); btn:SetFrameStrata("MEDIUM"); btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp"); btn:RegisterForDrag("LeftButton")
btn.icon = btn:CreateTexture(nil, "ARTWORK")
btn.icon:SetTexture(S.tex .. "btn-gear"); btn.icon:SetSize(24, 24); btn.icon:SetPoint("CENTER", 0, 0)
btn.border = btn:CreateTexture(nil, "OVERLAY")
btn.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); btn.border:SetSize(53, 53)
btn.border:SetPoint("TOPLEFT")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local function PlaceButton()
	local a = math.rad(SP.global.minimap.angle or 215)
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end
btn:SetScript("OnClick", function() SP.ToggleOptions() end)
btn:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", function()
		if not Minimap.GetCenter then return end
		local mx, my = GetCursorPosition()
		local sc = Minimap:GetEffectiveScale()
		local cx, cy = Minimap:GetCenter()
		SP.global.minimap.angle = math.deg(math.atan2(my / sc - cy, mx / sc - cx))
		PlaceButton()
	end)
end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
btn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("SirusBars"); GameTooltip:AddLine("Клик — настройки", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
SP:OnApply(function()
	PlaceButton()
	if SP.global.minimap.hide then btn:Hide() else btn:Show() end
end)
