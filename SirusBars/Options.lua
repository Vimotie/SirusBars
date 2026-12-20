local ADDON, SP = ...
local S, UI, W = SP.Style, SP.UI, nil
local win, pages, tabs = nil, {}, {}
local uid = 0


---------------------------------------------------------------- страница «Общее»
local function PageGeneral(p)
	local W = SP.Editor.W
	local d = function() return SP.db end
	UI.Text(p, "Плашка ХП и маны", 12, S.gold, 0, 0)
	W.Check(p, "Включить (прячет только старые ХП и ману, портрет остаётся)", function() return d().unit.player.on end, function(v) d().unit.player.on = v end, 0, -18, 340)
	W.Slider(p, "Ширина", 120, 400, 5, function() return d().unit.player.width end, function(v) d().unit.player.width = v end, 0, -44)
	W.Slider(p, "Высота ХП", 12, 40, 1, function() return d().unit.player.height end, function(v) d().unit.player.height = v end, 175, -44)
	W.Slider(p, "Высота маны", 4, 16, 1, function() return d().unit.player.manaHeight end, function(v) d().unit.player.manaHeight = v end, 350, -44)
	W.Cycle(p, "Текст ХП", { { "both", "число и %" }, { "percent", "проценты" }, { "value", "число" }, { "off", "нет" } },
		function() return d().unit.player.text end, function(v) d().unit.player.text = v end, 0, -96, 165)
	W.Check(p, "Цвет по классу", function() return d().unit.player.classColor end, function(v) d().unit.player.classColor = v end, 175, -96, 165)
	W.Check(p, "Скрывать вне боя", function() return d().unit.player.hideOOC end, function(v) d().unit.player.hideOOC = v end, 350, -96, 200)
	UI.Text(p, "Плашка использования способностей", 12, S.gold, 0, -134)
	W.Check(p, "Включить (заменяет стандартную полосу каста)", function() return d().unit.cast.on end, function(v) d().unit.cast.on = v end, 0, -152, 340)
	W.Slider(p, "Ширина", 120, 500, 5, function() return d().unit.cast.width end, function(v) d().unit.cast.width = v end, 0, -178)
	W.Slider(p, "Высота", 10, 40, 1, function() return d().unit.cast.height end, function(v) d().unit.cast.height = v end, 175, -178)
	W.Check(p, "Иконка", function() return d().unit.cast.icon end, function(v) d().unit.cast.icon = v end, 350, -184, 110)
	W.Check(p, "Таймер", function() return d().unit.cast.timer end, function(v) d().unit.cast.timer = v end, 350, -208, 110)
	W.Check(p, "Свободное перетаскивание плашек (только если нет HUD-менеджера)", function() return d().unit.free end, function(v) d().unit.free = v end, 0, -232, 460)
	UI.Text(p, "Положение плашек меняется через HUD-менеджер. При выключении плашки возвращается стандартная.", 10, S.muted, 0, -258):SetWidth(560)
	UI.Text(p, "Плашки целей", 12, S.gold, 0, -290)
	W.Check(p, "Включить плашки SirusBars", function() return d().enabled end, function(v) d().enabled = v end, 0, -308, 300)
	UI.Text(p, "Кнопка у миникарты", 12, S.gold, 0, -344)
	W.Check(p, "Скрыть кнопку (настройки: /sbars)", function() return SP.global.minimap.hide end, function(v) SP.global.minimap.hide = v end, 0, -362, 320)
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


---------------------------------------------------------------- окно
local defs = {
	{ "ХП-бар", function(p) SP.Editor.Build(p) end, mod = { "Включить: плашки, ХП и мана игрока, ресурсы", function() return SP.db.mods.plates end, function(v) SP.db.mods.plates = v end } },
	{ "Кулдауны", function(p) SP.EditorCD.Build(p) end, muted = true, mod = { "Включить: кулдауны (в разработке)", function() return SP.db.cd.enabled end, function(v) SP.db.cd.enabled = v end } },
	{ "Группа", function(p) SP.EditorGroup.Build(p) end, muted = true, mod = { "Включить: рамки группы (в разработке)", function() return SP.db.grp.enabled end, function(v) SP.db.grp.enabled = v end } },
	{ "Общее", PageGeneral },
	{ "Профили", PageProfiles },
}
local WIN_W, WIN_H = 700, 690

local function BuildWindow()
	win = CreateFrame("Frame", "SirusBarsOptions", UIParent)
	win:SetSize(WIN_W, WIN_H); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG")
	UI.MetalPanel(win, 18, 0.97)
	win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton"); win:SetClampedToScreen(true)
	win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:Hide()
	tinsert(UISpecialFrames, "SirusBarsOptions")
	UI.Header(win, "SirusBars", function() win:Hide() end)
	UI.Text(win, "Автор: MomoTi", 10, S.muted, 28, -(WIN_H - 22))
	for i, d in ipairs(defs) do
		local page = CreateFrame("Frame", nil, win)
		page:SetPoint("TOPLEFT", 30, -110); page:SetSize(640, 550); page.items = {}
		page:Hide(); pages[i] = page
		d[2](page)
		if d.mod then
			-- переключатель модуля — самая верхняя строка раздела
			local c = SP.Editor.W.Check(page, d.mod[1], d.mod[2], d.mod[3], 0, 28, 420)
		end
		local t = UI.Button(win, d[1], 124, 24)
		t:SetPoint("TOPLEFT", 28 + (i - 1) * 129, -44)
		t:SetScript("OnClick", function() SP.ShowPage(i) end)
		if d.muted then
			-- «сырой» раздел: кнопка работает, но выглядит приглушённой
			t:SetAlpha(0.7)
			local base = t.SetSelected
			t.SetSelected = function(self, on) base(self, on); self.text:SetTextColor(0.6, 0.6, 0.6) end
			t:SetSelected(false)
		end
		tabs[i] = t
	end
end

function SP.ShowPage(i)
	for k, p in ipairs(pages) do
		if k == i then p:Show(); for _, fn in ipairs(p.items) do fn() end else p:Hide() end
		tabs[k]:SetSelected(k == i)
	end
	win.current = i
	if i == 1 then SP.Editor.Refresh(); SP.Editor.RefreshDetails()
	elseif i == 2 then SP.EditorCD.Refresh(); SP.EditorCD.RefreshDetails()
	elseif i == 3 then SP.EditorGroup.Refresh(); SP.EditorGroup.RefreshDetails() end
end

function SP.ToggleOptions()
	if not SP.db then return end
	if not win then BuildWindow(); SP.ShowPage(1) end
	if win:IsShown() then win:Hide() else
		-- окно целиком помещается на экране при любом масштабе интерфейса
		local fit = math.min(1, (UIParent:GetHeight() * 0.95) / WIN_H, (UIParent:GetWidth() * 0.97) / WIN_W)
		win:SetScale(fit)
		SP.ShowPage(win.current or 1); win:Show()
	end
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
