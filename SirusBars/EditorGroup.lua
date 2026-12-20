-- Визуальный редактор группы: макет групповой рамки (CompactUnitFrame клиента). Тянутся ВСЕ элементы рамки (имя, статус, роль,
-- метка, центральный значок, ready check, стандартные баффы/дебаффы/снимаемые) и наши (эффекты по типам, агро, число мобов).
-- Размер рамки меняется уголком или ползунками. Колесо мыши — масштаб макета. Рамка меняется только при «Менять вид рамки».
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local floor = math.floor
local EG = {}
SP.EditorGroup = EG

local PW, PH, Z = 640, 215, 2
-- {ключ, название, есть ли галочка включения}
local ENTRIES = {
	{ "frame", "Рамка (размер, текстура)", true },
	{ "watch", "Баффы тиммейтов (выбранные)", true }, { "binds", "Клавиши выбора группы", true },
	{ "name", "Имя", true }, { "status", "Текст статуса (ХП %, «Не в сети»)", true }, { "role", "Значок роли", true },
	{ "mark", "Метка цели", true }, { "center", "Центральный значок (воскрешение и т.п.)", true }, { "ready", "Готовность (ready check)", true },
	{ "buffs", "Баффы рамки (стандартные)", true }, { "stdDebuffs", "Дебаффы рамки (стандартные)", true }, { "dispel", "Снимаемые дебаффы (стандартные)", true },
	{ "power", "Полоса ресурса", true }, { "hl", "Подсветки и границы" },
	{ "debuffs", "Эффекты по типам", true }, { "types", "Типы эффектов и цвета" }, { "glow", "Подсветка рамки", true },
	{ "tint", "Подкраска фрейма", true }, { "aggro", "Индикатор агро", true }, { "mobs", "Число мобов на игроке", true },
}
local FRAME_KEYS = { name = true, status = true, role = true, mark = true, center = true, ready = true, buffs = true, stdDebuffs = true, dispel = true, power = true }
local ROW_KEYS = { buffs = true, stdDebuffs = true, dispel = true }
local canvas, MF, pv, rows, details = nil, nil, {}, {}, {}
local selected = "frame"
local built = false
local SAMPLE = { "Interface\\Icons\\Spell_Shadow_ShadowWordPain", "Interface\\Icons\\Spell_Shadow_CurseOfTounges",
	"Interface\\Icons\\Spell_Nature_NullifyDisease", "Interface\\Icons\\Ability_Rogue_DualWeild" }
local SAMPLE_TYPES = { "Magic", "Curse", "Disease", "Poison" }

local function G() return SP.db.grp end
local function W() return SP.Editor.W end
-- таблица, в которой лежат поле on и положение элемента
local function Tbl(key)
	if key == "frame" then return G().frame end
	if FRAME_KEYS[key] then return G().frame[key] end
	return G()[key]
end
-- запись поля элемента рамки: помечаем элемент изменённым (иначе на рамке остаётся положение игры)
local function SetF(key, field, v) local e = G().frame[key]; e[field] = v; e.custom = true end

---------------------------------------------------------------- подробные настройки
local DET = {}
local NOTE_F = "Пока элемент не тронут, на рамке остаётся положение игры. Тяните его в макете или меняйте размер — тогда включится ваше. Нужно включить «Менять вид рамки»."
DET.frame = function(p)
	local w = W()
	w.Check(p, "Менять вид рамок Blizzard (если наши выключены)", function() return G().frame.on end, function(v) G().frame.on = v end, 0, 0, 345)
	w.Slider(p, "Ширина (0 = как в профиле)", 0, 300, 1, function() return G().frame.width end, function(v) G().frame.width = v end, 0, -28)
	w.Slider(p, "Высота (0 = как в профиле)", 0, 200, 1, function() return G().frame.height end, function(v) G().frame.height = v end, 175, -28)
	w.Cycle(p, "Текстура полос", { { "off", "как в игре" }, { "sirus", "SirusBars" }, { "flat", "плоская" } },
		function() return G().frame.tex end, function(v) G().frame.tex = v end, 0, -80, 200)
	w.Check(p, "Наши рамки группы вместо рамок игры", function() return G().frame.own end, function(v) G().frame.own = v end, 0, -108, 345)
	w.Check(p, "Моя рамка без группы", function() return G().frame.solo end, function(v) G().frame.solo = v end, 0, -130, 170)
	w.Check(p, "Перемещать (золотая ручка)", function() return G().frame.unlock end, function(v) G().frame.unlock = v end, 175, -130, 170)
	UI.Text(p, "Размер — ползунки или уголок макета. Положение также доступно через HUD-менеджер.", 10, S.muted, 0, -158):SetWidth(340)
end
local function TextEl(key, withWidth)
	return function(p)
		local w = W()
		w.Check(p, "Показывать", function() return G().frame[key].on end, function(v) G().frame[key].on = v end, 0, 0, 165)
		w.Slider(p, "Размер", 7, 24, 1, function() return G().frame[key].size end, function(v) SetF(key, "size", v) end, 0, -28)
		if withWidth then w.Slider(p, "Макс. ширина (0 = авто)", 0, 200, 2, function() return G().frame[key].maxw end, function(v) SetF(key, "maxw", v) end, 175, -28) end
		UI.Text(p, NOTE_F, 10, S.muted, 0, -92):SetWidth(340)
	end
end
local function IconEl(key, lo, hi, withGap)
	return function(p)
		local w = W()
		w.Check(p, "Показывать", function() return G().frame[key].on end, function(v) G().frame[key].on = v end, 0, 0, 165)
		w.Slider(p, "Размер", lo, hi, 1, function() return G().frame[key].size end, function(v) SetF(key, "size", v) end, 0, -28)
		if withGap then w.Slider(p, "Промежуток", 0, 10, 1, function() return G().frame[key].gap end, function(v) SetF(key, "gap", v) end, 175, -28) end
		UI.Text(p, NOTE_F, 10, S.muted, 0, -92):SetWidth(340)
	end
end
DET.name = TextEl("name", true)
DET.status = TextEl("status", false)
DET.role = IconEl("role", 8, 32)
DET.mark = IconEl("mark", 8, 36)
DET.center = IconEl("center", 8, 40)
DET.ready = IconEl("ready", 8, 40)
DET.buffs = IconEl("buffs", 6, 30, true)
DET.stdDebuffs = IconEl("stdDebuffs", 6, 30, true)
DET.dispel = IconEl("dispel", 6, 30, true)
DET.power = function(p)
	local w = W()
	w.Check(p, "Показывать полосу ресурса (мана, ярость…)", function() return G().frame.power.on end, function(v) G().frame.power.on = v end, 0, 0, 345)
	UI.Text(p, "При скрытии на месте полосы остаётся пустое место (раскладку рамки задаёт игра).", 10, S.muted, 0, -30):SetWidth(340)
end
DET.hl = function(p)
	local w = W()
	w.Check(p, "Подсветка агро у игры (красная рамка)", function() return G().frame.hl.aggro end, function(v) G().frame.hl.aggro = v end, 0, 0, 345)
	w.Check(p, "Подсветка выбранной цели", function() return G().frame.hl.select end, function(v) G().frame.hl.select = v end, 0, -26, 345)
	w.Check(p, "Границы и разделители рамки", function() return G().frame.hl.borders end, function(v) G().frame.hl.borders = v end, 0, -52, 345)
	UI.Text(p, "Скрывают стандартные элементы рамки. Нужно включить «Менять вид рамки».", 10, S.muted, 0, -86):SetWidth(340)
end
DET.watch = function(p)
	local w = W()
	w.Check(p, "Показывать выбранные баффы на рамках", function() return G().watch.on end, function(v) G().watch.on = v end, 0, 0, 340)
	w.Slider(p, "Размер иконки", 8, 40, 1, function() return G().watch.size end, function(v) G().watch.size = v end, 0, -30)
	w.Slider(p, "Промежуток", 0, 8, 1, function() return G().watch.gap end, function(v) G().watch.gap = v end, 175, -30)
	local b = UI.Button(p, "Список баффов и звуки…", 220, 24); b:SetPoint("TOPLEFT", 0, -84)
	b:SetScript("OnClick", function() SP.Watch.OpenWatch() end)
	UI.Text(p, "Цветная иконка — бафф висит, серая — его нет. Положение — тяните в макете.", 10, S.muted, 0, -120):SetWidth(340)
end
DET.binds = function(p)
	local w = W()
	w.Check(p, "Подписывать клавишу на рамке", function() return G().binds.on end, function(v) G().binds.on = v end, 0, 0, 340)
	w.Slider(p, "Размер подписи", 6, 24, 1, function() return G().binds.size end, function(v) G().binds.size = v end, 0, -30)
	local b = UI.Button(p, "Назначить клавиши…", 220, 24); b:SetPoint("TOPLEFT", 0, -84)
	b:SetScript("OnClick", function() SP.Watch.OpenBinds() end)
	UI.Text(p, "Клавиши действуют и без подписи. Назначаются вне боя, отдельно для каждого персонажа.", 10, S.muted, 0, -120):SetWidth(340)
end
DET.debuffs = function(p)
	local w = W()
	w.Check(p, "Показывать эффекты", function() return G().debuffs.on end, function(v) G().debuffs.on = v end, 0, 0, 340)
	w.Slider(p, "Размер иконки", 10, 40, 1, function() return G().debuffs.size end, function(v) G().debuffs.size = v end, 0, -30)
	w.Slider(p, "Иконок максимум", 1, 8, 1, function() return G().debuffs.max end, function(v) G().debuffs.max = v end, 175, -30)
	w.Slider(p, "Промежуток", 0, 8, 1, function() return G().debuffs.gap end, function(v) G().debuffs.gap = v end, 0, -80)
	UI.Text(p, "Наши эффекты: рамка иконки окрашена по типу (магия, проклятие, болезнь, яд). Положение — тяните в макете.", 10, S.muted, 0, -140):SetWidth(340)
end
DET.types = function(p)
	local w = W()
	local G_ = SP.Group
	for i, cat in ipairs(G_.TYPES) do
		local y = -(i - 1) * 26
		w.Check(p, G_.TYPE_NAMES[cat], function() return G().debuffs[cat] end, function(v) G().debuffs[cat] = v end, 0, y, 160)
		local sw = UI.Swatch(p, "цвет", function() return G().colors[cat] end, function(c)
			local t = G().colors[cat]; t[1], t[2], t[3] = c[1], c[2], c[3]; SP:ApplyAll()
		end, 110)
		sw:SetPoint("TOPLEFT", 180, y)
		p.items[#p.items + 1] = function() sw:Refresh() end
	end
	w.Check(p, "Только то, что я могу снять (по классу)", function() return G().debuffs.mineOnly end, function(v) G().debuffs.mineOnly = v end, 0, -140, 345)
	UI.Text(p, "Цвета и типы действуют на иконки, подсветку и подкраску.", 10, S.muted, 0, -170):SetWidth(340)
end
DET.glow = function(p)
	local w = W()
	w.Check(p, "Подсвечивать рамку фрейма", function() return G().glow.on end, function(v) G().glow.on = v end, 0, 0, 340)
	w.Slider(p, "Толщина", 1, 6, 1, function() return G().glow.thick end, function(v) G().glow.thick = v end, 0, -30)
	w.Check(p, "Пульсация", function() return G().glow.pulse end, function(v) G().glow.pulse = v end, 175, -42, 160)
	UI.Text(p, "Цвет рамки — по самому важному эффекту на игроке.", 10, S.muted, 0, -100):SetWidth(340)
end
DET.tint = function(p)
	local w = W()
	w.Check(p, "Подкрашивать фрейм", function() return G().tint.on end, function(v) G().tint.on = v end, 0, 0, 340)
	w.Slider(p, "Прозрачность", 0.05, 0.6, 0.05, function() return G().tint.alpha end, function(v) G().tint.alpha = v end, 0, -30, "%.2f")
	UI.Text(p, "Цвет подкраски — по самому важному эффекту на игроке.", 10, S.muted, 0, -90):SetWidth(340)
end
DET.aggro = function(p)
	local w = W()
	w.Check(p, "Показывать индикатор агро", function() return G().aggro.on end, function(v) G().aggro.on = v end, 0, 0, 340)
	w.Slider(p, "Размер", 6, 30, 1, function() return G().aggro.size end, function(v) G().aggro.size = v end, 0, -30)
	UI.Text(p, "Красный — у игрока уверенное агро моба, оранжевый — агро нестабильно. Положение — тяните точку.", 10, S.muted, 0, -90):SetWidth(340)
end
DET.mobs = function(p)
	local w = W()
	w.Check(p, "Показывать число мобов", function() return G().mobs.on end, function(v) G().mobs.on = v end, 0, 0, 340)
	w.Slider(p, "Размер цифры", 8, 28, 1, function() return G().mobs.size end, function(v) G().mobs.size = v end, 0, -30)
	UI.Text(p, "Сколько мобов сейчас смотрят на этого игрока. Положение — тяните цифру.", 10, S.muted, 0, -90):SetWidth(340)
end

---------------------------------------------------------------- выбор
local function Select(key)
	selected = key
	canvas:Highlight(pv[key] and key or nil)
	for _, r in ipairs(rows) do r.btn:SetSelected(r.key == key) end
	for kk, d in pairs(details) do if kk == key then d:Show() else d:Hide() end end
	if not details[key] and DET[key] then
		local d = CreateFrame("Frame", nil, EG.host); d.items = {}
		d:SetAllPoints(EG.host); DET[key](d); details[key] = d; d:Show()
	end
	EG.RefreshDetails()
end
function EG.RefreshDetails()
	local d = details[selected]
	if d then for _, fn in ipairs(d.items) do fn() end end
	for _, v in ipairs(ENTRIES) do if v[1] == selected and EG.title then EG.title:SetText(v[2]) end end
end

---------------------------------------------------------------- превью
local function PPlace(f, e) f:ClearAllPoints(); f:SetPoint(e.ep, MF, e.bp, e.x * Z, e.y * Z) end
local function Show(f, on) if on then f:Show() else f:Hide() end end

local function Draggable(key)
	local f = canvas:Element(key, Select, function(self, rect)
		local mr = SP.Canvas.RectOf(MF)
		local ep, bp, x, y = SP.DeriveAnchor(rect, mr)
		x, y = floor(x / Z + 0.5), floor(y / Z + 0.5)
		if math.abs(x) <= 1 then x = 0 end
		if math.abs(y) <= 1 then y = 0 end
		local e = Tbl(key)
		e.ep, e.bp, e.x, e.y = ep, bp, x, y
		if FRAME_KEYS[key] then e.custom = true end
	end)
	pv[key] = f
	return f
end

local function MakeRow(key, tint)
	local f = Draggable(key); f.cells = {}
	for i = 1, 3 do
		local b = CreateFrame("Frame", nil, f)
		b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat); b.border:SetPoint("TOPLEFT", -1, 1); b.border:SetPoint("BOTTOMRIGHT", 1, -1)
		b.border:SetVertexColor(tint[1], tint[2], tint[3])
		b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); b.icon:SetTexture(SAMPLE[i])
		f.cells[i] = b
	end
end

local function BuildMock(page)
	canvas = SP.Canvas.New(page, PW, PH, { hint = "Тяните элементы рамки; колесо — масштаб", onChanged = function() SP:ApplyAll() end,
		onZoom = function() EG.Refresh() end })
	canvas.zoom = Z
	canvas.cx, canvas.cy = PW / 2, PH / 2 + 8
	MF = CreateFrame("Frame", nil, canvas.P)
	MF:SetPoint("CENTER", canvas.P, "CENTER", 0, -8)
	MF.bd = MF:CreateTexture(nil, "BACKGROUND"); MF.bd:SetAllPoints(); MF.bd:SetTexture(0.05, 0.05, 0.06, 1)
	MF.hp = MF:CreateTexture(nil, "ARTWORK"); MF.hp:SetTexture(S.bar); MF.hp:SetVertexColor(0.25, 0.6, 0.3, 1)
	MF.mp = MF:CreateTexture(nil, "ARTWORK"); MF.mp:SetTexture(S.bar); MF.mp:SetVertexColor(0.1, 0.2, 0.9, 1)
	MF.edge = CreateFrame("Frame", nil, MF); MF.edge:SetAllPoints()
	MF.edge:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); MF.edge:SetBackdropBorderColor(0.45, 0.45, 0.5, 1)
	MF.tint = MF:CreateTexture(nil, "OVERLAY"); MF.tint:SetTexture(S.flat); MF.tint:SetAllPoints()
	MF.glow = {}
	for i = 1, 4 do MF.glow[i] = MF:CreateTexture(nil, "OVERLAY"); MF.glow[i]:SetTexture(S.flat) end
	canvas.refFrame = MF
	SP.Canvas.Wheel(MF, function() EG.Refresh() end)
	-- уголок размера рамки
	EG.grip = SP.Canvas.AttachGrip(canvas.P, MF, function() return Z end,
		function() local w, h = SP.Group.SampleSize(); local g = G().frame; return (g.width > 0 and g.width or w), (g.height > 0 and g.height or h) end,
		function(w, h)
			local g = G().frame
			g.on = true; g.width = math.max(30, math.min(300, w)); g.height = math.max(20, math.min(200, h))
			SP:ApplyAll()
		end)

	local f = Draggable("name"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetFont(S.font, 12, "OUTLINE"); f.fs:SetPoint("CENTER")
	f = Draggable("status"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetFont(S.font, 12, "OUTLINE"); f.fs:SetPoint("CENTER")
	f = Draggable("role"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture("Interface\\Icons\\Ability_Warrior_DefensiveStance"); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f = Draggable("mark"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons"); f.tex:SetTexCoord(0.75, 1, 0.25, 0.5)
	f = Draggable("center"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture("Interface\\Icons\\Spell_Holy_Resurrection"); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f = Draggable("ready"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
	MakeRow("buffs", { 0.2, 0.7, 0.3 }); MakeRow("stdDebuffs", { 0.85, 0.15, 0.15 }); MakeRow("dispel", { 0.2, 0.6, 1 })
	f = Draggable("debuffs"); f.cells = {}
	for i = 1, 4 do
		local b = CreateFrame("Frame", nil, f)
		b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat); b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
		b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); b.icon:SetTexture(SAMPLE[i])
		f.cells[i] = b
	end
	f = Draggable("watch"); f.cells = {}
	for i = 1, 2 do
		local b = f:CreateTexture(nil, "ARTWORK"); b:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b:SetTexture(i == 1 and "Interface\\Icons\\Spell_Holy_PowerWordShield" or "Interface\\Icons\\Ability_Warrior_ShieldWall")
		if i == 2 then b:SetDesaturated(true) end
		f.cells[i] = b
	end
	f = Draggable("binds"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER"); f.fs:SetFont(S.font, 12, "OUTLINE"); f.fs:SetText("F1")
	f = Draggable("aggro"); f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints(); f.tex:SetTexture(S.tex .. "rnd-fill"); f.tex:SetVertexColor(S.bad[1], S.bad[2], S.bad[3])
	f = Draggable("mobs"); f.fs = f:CreateFontString(nil, "OVERLAY"); f.fs:SetPoint("CENTER"); f.fs:SetFont(S.font, 12, "OUTLINE"); f.fs:SetText("3")
end

local function RowLayout(f, e)
	local sz, gap = e.size * Z, (e.gap or 0) * Z
	local left = e.ep:find("RIGHT") ~= nil
	for i = 1, 3 do
		local b = f.cells[i]
		b:SetSize(sz, sz); b:ClearAllPoints()
		b:SetPoint(left and "RIGHT" or "LEFT", f, left and "RIGHT" or "LEFT", (left and -1 or 1) * (i - 1) * (sz + gap), 0)
	end
	f:SetSize(3 * sz + 2 * gap, sz)
end

function EG.Refresh()
	if not built or not SP.db then return end
	local g = G()
	Z = 2 * SP.Canvas.Zoom()
	canvas.zoom = Z
	local fw, fh = SP.Group.SampleSize()
	if g.frame.on or g.frame.width > 0 or g.frame.height > 0 then
		if g.frame.width > 0 then fw = g.frame.width end
		if g.frame.height > 0 then fh = g.frame.height end
	end
	MF:SetSize(fw * Z, fh * Z)
	local ph = 8 * Z
	MF.hp:ClearAllPoints(); MF.hp:SetPoint("TOPLEFT", MF, "TOPLEFT", Z, -Z); MF.hp:SetPoint("BOTTOMRIGHT", MF, "BOTTOMRIGHT", -Z, ph + Z)
	MF.mp:ClearAllPoints(); MF.mp:SetPoint("TOPLEFT", MF.hp, "BOTTOMLEFT", 0, -Z); MF.mp:SetPoint("BOTTOMRIGHT", MF, "BOTTOMRIGHT", -Z, Z)
	Show(MF.mp, g.frame.power.on)
	Show(MF.edge, g.frame.hl.borders)
	local top = g.debuffs.Magic and "Magic" or "other"
	local c = SP.Group.Color(top)
	if g.tint.on then MF.tint:SetVertexColor(c[1], c[2], c[3], g.tint.alpha); MF.tint:Show() else MF.tint:Hide() end
	local th = g.glow.thick * Z
	local T = MF.glow
	T[1]:ClearAllPoints(); T[1]:SetPoint("TOPLEFT"); T[1]:SetPoint("TOPRIGHT"); T[1]:SetHeight(th)
	T[2]:ClearAllPoints(); T[2]:SetPoint("BOTTOMLEFT"); T[2]:SetPoint("BOTTOMRIGHT"); T[2]:SetHeight(th)
	T[3]:ClearAllPoints(); T[3]:SetPoint("TOPLEFT"); T[3]:SetPoint("BOTTOMLEFT"); T[3]:SetWidth(th)
	T[4]:ClearAllPoints(); T[4]:SetPoint("TOPRIGHT"); T[4]:SetPoint("BOTTOMRIGHT"); T[4]:SetWidth(th)
	for i = 1, 4 do T[i]:SetVertexColor(c[1], c[2], c[3], 1); Show(T[i], g.glow.on) end

	local e, f = g.frame.name, pv.name
	f.fs:SetFont(S.font, math.max(7, e.size * Z), "OUTLINE"); f.fs:SetText("Sasami"); f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e); Show(f, e.on)
	e, f = g.frame.status, pv.status
	f.fs:SetFont(S.font, math.max(7, e.size * Z), "OUTLINE"); f.fs:SetText("100%"); f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e); Show(f, e.on)
	for _, k in ipairs({ "role", "mark", "center", "ready" }) do
		e, f = g.frame[k], pv[k]
		f:SetSize(e.size * Z, e.size * Z); PPlace(f, e); Show(f, e.on)
	end
	for k in pairs(ROW_KEYS) do e, f = g.frame[k], pv[k]; RowLayout(f, e); PPlace(f, e); Show(f, e.on) end

	f, e = pv.debuffs, g.debuffs
	local sz, gap, n = e.size * Z, e.gap * Z, math.min(4, e.max)
	for i = 1, 4 do
		local b = f.cells[i]
		if i <= n then
			b:SetSize(sz, sz); b:ClearAllPoints(); b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + gap), 0)
			local cc = SP.Group.Color(SAMPLE_TYPES[i]); b.border:SetVertexColor(cc[1], cc[2], cc[3]); b:Show()
		else b:Hide() end
	end
	f:SetSize(math.max(4, n * (sz + gap) - gap), sz); PPlace(f, e); Show(f, e.on)
	f, e = pv.watch, g.watch
	for i = 1, 2 do
		local b = f.cells[i]
		b:SetSize(e.size * Z, e.size * Z); b:ClearAllPoints(); b:SetPoint("LEFT", f, "LEFT", (i - 1) * (e.size + e.gap) * Z, 0)
	end
	f:SetSize((2 * e.size + e.gap) * Z, e.size * Z); PPlace(f, e); Show(f, e.on)
	f, e = pv.binds, g.binds
	f.fs:SetFont(S.font, math.max(7, e.size * Z), "OUTLINE"); f.fs:SetTextColor(S.gold[1], S.gold[2], S.gold[3])
	f:SetSize(f.fs:GetStringWidth() + 4, e.size * Z + 4); PPlace(f, e); Show(f, e.on)
	f, e = pv.aggro, g.aggro
	f:SetSize(e.size * Z, e.size * Z); PPlace(f, e); Show(f, e.on)
	f, e = pv.mobs, g.mobs
	f.fs:SetFont(S.font, math.max(8, e.size * Z), "OUTLINE"); f.fs:SetTextColor(S.bad[1], S.bad[2], S.bad[3])
	f:SetSize(math.max(12, e.size * Z * 0.8), e.size * Z); PPlace(f, e); Show(f, e.on)

	canvas:DrawGrid(); canvas:RefreshChecks()
	for _, r in ipairs(rows) do if r.check then r.check:SetChecked(Tbl(r.key).on and true or false) end end
end

---------------------------------------------------------------- список (с прокруткой)
local function BuildList(page)
	local L = CreateFrame("Frame", nil, page)
	L:SetPoint("TOPLEFT", 0, -PH - 8); L:SetSize(270, 320)
	UI.Text(L, "Элементы группы", 12, S.gold, 0, 0)
	local sf = CreateFrame("ScrollFrame", "SirusBarsGroupListScroll", L, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, -20); sf:SetSize(250, 296)
	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(246, #ENTRIES * 25 + 4); sf:SetScrollChild(content)
	for i, v in ipairs(ENTRIES) do
		local key, label, toggle = v[1], v[2], v[3]
		local y = -(i - 1) * 25
		local r = { key = key }
		if toggle then
			local ck = UI.Check(content, "", 24, function(on) Tbl(key).on = on; if on then Select(key) end; SP:ApplyAll() end)
			ck:SetPoint("TOPLEFT", 0, y); r.check = ck
		end
		local b = UI.Button(content, label, 186, 22); b:SetPoint("TOPLEFT", 28, y)
		b:SetScript("OnClick", function() Select(key) end)
		r.btn = b
		local dots = UI.Button(content, "...", 28, 22); dots:SetPoint("LEFT", b, "RIGHT", 3, 0)
		dots:SetScript("OnClick", function() Select(key) end)
		rows[#rows + 1] = r
	end
end

function EG.Build(page)
	BuildMock(page)
	BuildList(page)
	local host = CreateFrame("Frame", nil, page)
	host:SetPoint("TOPLEFT", 290, -PH - 8); host:SetSize(350, 300)
	EG.title = UI.Text(host, "", 12, S.gold, 0, 0); EG.title:SetWidth(200); EG.title:SetHeight(14); EG.title:SetJustifyH("LEFT")
	local reset = UI.Button(host, "Сбросить элемент", 130, 20); reset:SetPoint("TOPRIGHT", 0, 2)
	reset:SetScript("OnClick", function()
		local g, d = G(), SP.defaults.grp
		if selected == "types" then
			for _, cat in ipairs(SP.Group.TYPES) do g.debuffs[cat] = d.debuffs[cat] end
			g.debuffs.mineOnly = d.debuffs.mineOnly; g.colors = SP.DeepCopy(d.colors)
		elseif selected == "frame" then
			g.frame = SP.DeepCopy(d.frame)
			SP.Group.RestoreAll()
		elseif selected == "watch" then
			for _, k in ipairs({ "on", "size", "gap", "ep", "bp", "x", "y" }) do g.watch[k] = d.watch[k] end -- список баффов сохраняется
		elseif selected == "hl" then
			g.frame.hl = SP.DeepCopy(d.frame.hl); SP.Group.RestoreAll()
		elseif FRAME_KEYS[selected] then
			g.frame[selected] = SP.DeepCopy(d.frame[selected]); SP.Group.RestoreAll()
		elseif selected == "debuffs" then
			for _, k in ipairs({ "on", "size", "max", "gap", "ep", "bp", "x", "y" }) do g.debuffs[k] = d.debuffs[k] end
		elseif d[selected] then
			g[selected] = SP.DeepCopy(d[selected])
		end
		SP:ApplyAll(); EG.RefreshDetails()
	end)
	local inner = CreateFrame("Frame", nil, host); inner:SetPoint("TOPLEFT", 0, -24); inner:SetSize(350, 206)
	EG.host = inner
	built = true
	Select("frame")
	EG.Refresh()
end
SP:OnApply(function() if built then EG.Refresh() end end)
SP:OnProfileChanged(function() if built then EG.Refresh(); EG.RefreshDetails() end end)
