-- Панель кулдаунов в духе Cooldown Manager: Основные / Вспомогательные / Баффы / Полосы.
-- Не привязана к ХП-бару. Каждый блок — отдельный перетаскиваемый фрейм.
local ADDON, SP = ...
local S = SP.Style
local floor, format, lower = math.floor, string.format, string.lower
local GetTime = GetTime
local CD = {}
SP.CD = CD

local BLOCKS = {
	essential = { frame = "SirusBarsCDEssential", label = "SirusBars: основные кулдауны" },
	utility   = { frame = "SirusBarsCDUtility",   label = "SirusBars: вспомогательные кулдауны" },
	buffs     = { frame = "SirusBarsCDBuffs",     label = "SirusBars: отслеживаемые баффы" },
	bars      = { frame = "SirusBarsCDBars",      label = "SirusBars: полосы баффов" },
}
local roots = {}

local function Fs(parent, size, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(S.font, size, "OUTLINE")
	fs:SetJustifyH(justify or "CENTER")
	return fs
end

local function TimeText(r)
	if r >= 3600 then return floor(r / 3600) .. "h" elseif r >= 60 then return floor(r / 60) .. "m"
	elseif r >= 10 then return tostring(floor(r)) end
	return format("%.1f", r)
end

---------------------------------------------------------------- корневые фреймы
local container
local KEYS = { "essential", "utility", "buffs", "bars" }
-- вся панель кулдаунов — один фрейм (его двигает HUD-менеджер); блоки внутри расставлены друг относительно друга
local function GetContainer()
	if container then return container end
	local r = CreateFrame("Frame", "SirusBarsCooldowns", UIParent)
	r:SetSize(60, 30); r:SetFrameStrata("MEDIUM")
	r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetTexture(0, 0, 0, 0.35); r.bg:Hide()
	r.hint = r:CreateFontString(nil, "OVERLAY"); r.hint:SetFont(S.font, 10); r.hint:SetPoint("TOP", 0, -2)
	r.hint:SetTextColor(S.gold[1], S.gold[2], S.gold[3]); r.hint:SetText("Кулдауны"); r.hint:Hide()
	SP:MakeMovable(r, function() return SP.db.cd end)
	SP:PlacePos(r, SP.db.cd) -- начальное положение; дальше двигает HUD-менеджер
	SP:RegisterElement("SirusBarsCooldowns", "SirusBars: кулдауны")
	container = r
	return r
end

local function MakeRoot(key)
	local info = BLOCKS[key]
	local r = CreateFrame("Frame", nil, GetContainer()) -- без глобального имени: HUD-менеджер видит только SirusBarsCooldowns
	r:SetSize(60, 30)
	r.key, r.icons = key, {}
	roots[key] = r
	return r
end

local lastSig
-- расстановка блоков по их смещениям (ox, oy = центр блока относительно общей точки, вверх положительно) и подгонка размера контейнера
function CD.PlaceBlocks(force)
	local c = SP.db and SP.db.cd
	if not c or not container then return end
	local minx, maxx, miny, maxy
	local list = {}
	for _, key in ipairs(KEYS) do
		local r = roots[key]
		if r and r.cfgOn then
			local w, h = r:GetWidth(), r:GetHeight()
			local cx, cy = c[key].ox or 0, c[key].oy or 0
			list[#list + 1] = { r = r, cx = cx, cy = cy }
			minx = math.min(minx or (cx - w / 2), cx - w / 2); maxx = math.max(maxx or (cx + w / 2), cx + w / 2)
			miny = math.min(miny or (cy - h / 2), cy - h / 2); maxy = math.max(maxy or (cy + h / 2), cy + h / 2)
		end
	end
	if not minx then container:SetSize(c.free and 100 or 1, c.free and 30 or 1); return end
	local bw, bh = maxx - minx, maxy - miny
	local bcx, bcy = (minx + maxx) / 2, (miny + maxy) / 2
	local sig = format("%d,%d,%d,%d", floor(bw), floor(bh), floor(bcx), floor(bcy))
	for _, it in ipairs(list) do sig = sig .. format(":%d,%d", floor(it.cx), floor(it.cy)) end
	if sig == lastSig and not force then return end
	lastSig = sig
	container:SetSize(math.max(bw, c.free and 100 or 4), math.max(bh, c.free and 30 or 4))
	for _, it in ipairs(list) do
		it.r:ClearAllPoints(); it.r:SetPoint("CENTER", container, "CENTER", it.cx - bcx, it.cy - bcy)
	end
end

---------------------------------------------------------------- иконка
local function NewIcon(root)
	local b = CreateFrame("Frame", nil, root)
	b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetTexture(S.flat); b.border:SetVertexColor(0.05, 0.05, 0.05, 1)
	b.border:SetPoint("TOPLEFT", -1, 1); b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	b.text = Fs(b, 14); b.text:SetPoint("CENTER", 0, 0)
	b.count = Fs(b, 11, "RIGHT"); b.count:SetPoint("BOTTOMRIGHT", -1, 2)
	b.glow = b:CreateTexture(nil, "OVERLAY")
	b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); b.glow:SetBlendMode("ADD")
	b.glow:SetPoint("CENTER"); b.glow:SetVertexColor(1, 0.85, 0.3); b.glow:Hide()
	return b
end

local DEF_T = { on = true, ep = "CENTER", bp = "CENTER", x = 0, y = 0, size = 0 }
local DEF_C = { on = true, ep = "BOTTOMRIGHT", bp = "BOTTOMRIGHT", x = -1, y = 2, size = 0 }
local function SizeIcon(b, size, cfg)
	b:SetSize(size, size)
	local t, c = (cfg and cfg.timer) or DEF_T, (cfg and cfg.count) or DEF_C
	b.text:SetFont(S.font, t.size > 0 and t.size or math.max(9, floor(size * 0.36)), "OUTLINE")
	b.text:ClearAllPoints(); b.text:SetPoint(t.ep, b, t.bp, t.x, t.y)
	if t.on then b.text:Show() else b.text:Hide() end
	b.count:SetFont(S.font, c.size > 0 and c.size or math.max(8, floor(size * 0.28)), "OUTLINE")
	b.count:ClearAllPoints(); b.count:SetPoint(c.ep, b, c.bp, c.x, c.y)
	if c.on then b.count:Show() else b.count:Hide() end
	b.glow:SetSize(size * 1.8, size * 1.8)
end

---------------------------------------------------------------- заклинания
local function SpellInfo(id)
	local name, _, icon = GetSpellInfo(id)
	return name, icon
end

local function AddSpell(id, cat, replace)
	local c = SP.db.cd
	local name = GetSpellInfo(id)
	if c.spells[id] ~= nil then return false end
	if name then
		for i, oid in ipairs(c.order) do
			if oid ~= id and GetSpellInfo(oid) == name then
				if replace then -- более высокий ранг заменяет прежний, категория сохраняется
					c.spells[id] = c.spells[oid]; c.spells[oid] = nil; c.order[i] = id
					return true
				end
				return false
			end
		end
	end
	c.spells[id] = cat or "E"
	c.order[#c.order + 1] = id
	return true
end
CD.AddSpell = AddSpell

-- перебор книги заклинаний (только API, подтверждённые SirusBars.md: GetSpellTabInfo, GetSpellLink, GetSpellCooldown)
function CD.ScanBook(everything, noAdd)
	if not SP.db or not GetNumSpellTabs then return 0 end
	local added = 0
	for t = 1, GetNumSpellTabs() do
		local _, _, offset, num = GetSpellTabInfo(t)
		for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
			local ok, id = pcall(function()
				if IsPassiveSpell and IsPassiveSpell(i, "spell") then return nil end
				local link = GetSpellLink(i, "spell")
				return link and tonumber(link:match("spell:(%d+)"))
			end)
			if ok and id then
				local _, dur = GetSpellCooldown(i, "spell")
				if dur and dur > 2.5 then SP.global.cdSeen[id] = true end
				if not noAdd and (everything or (dur and dur > 2.5)) then
					if AddSpell(id, "E", true) then added = added + 1 end
				end
			end
		end
	end
	return added
end

local bookCache
function CD.BookList(force)
	if bookCache and not force then return bookCache end
	local list, seen = {}, {}
	if GetNumSpellTabs then
		for t = 1, GetNumSpellTabs() do
			local _, _, offset, num = GetSpellTabInfo(t)
			for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
				local ok, id, name, icon = pcall(function()
					if IsPassiveSpell and IsPassiveSpell(i, "spell") then return nil end
					local link = GetSpellLink(i, "spell")
					local sid = link and tonumber(link:match("spell:(%d+)"))
					if sid then local n, _, ic = GetSpellInfo(sid); return sid, n, ic end
				end)
				if ok and id and name then
					if seen[name] then list[seen[name]] = { id = id, name = name, icon = icon } -- более высокий ранг заменяет прежний
					else list[#list + 1] = { id = id, name = name, icon = icon }; seen[name] = #list end
				end
			end
		end
	end
	bookCache = list
	return list
end
function CD.BookNames()
	local t = {}
	for _, v in ipairs(CD.BookList()) do t[#t + 1] = v.name end
	return t
end
-- способности из книги, которые ещё не добавлены: сначала те, у которых замечена перезарядка; query — фильтр
function CD.Candidates(query)
	local c = SP.db.cd
	local q = SP.ULower(query or "")
	local have = {}
	for _, id in ipairs(c.order) do local n = GetSpellInfo(id); if n then have[n] = true end end
	local out = {}
	for _, v in ipairs(CD.BookList()) do
		if not have[v.name] then
			local pos = (q == "") and 1 or string.find(SP.ULower(v.name), q, 1, true)
			if pos then
				out[#out + 1] = { text = v.name, icon = v.icon, id = v.id, pri = SP.global.cdSeen[v.id] and 0 or 1, rank = (pos == 1) and 0 or 1 }
			end
		end
	end
	table.sort(out, function(a, b)
		if a.pri ~= b.pri then return a.pri < b.pri end
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.text < b.text
	end)
	for i = #out, 13, -1 do out[i] = nil end
	return out
end

function CD.RemoveSpell(id)
	local c = SP.db.cd
	c.spells[id] = nil
	for i = #c.order, 1, -1 do if c.order[i] == id then table.remove(c.order, i) end end
end

local function IdFromText(txt)
	txt = txt:match("^%s*(.-)%s*$")
	local n = tonumber(txt)
	if n and GetSpellInfo(n) then return n end
	local link = GetSpellLink and GetSpellLink(txt)
	if link then return tonumber(link:match("spell:(%d+)")) end
end
function CD.AddByText(txt, cat)
	local id = IdFromText(txt or "")
	if not id then return false, "Заклинание не найдено (нужно название из вашей книги или ID)" end
	AddSpell(id, cat or "E")
	SP.db.cd.spells[id] = SP.db.cd.spells[id] or cat or "E"
	return true, (GetSpellInfo(id))
end

---------------------------------------------------------------- обновление значков заклинаний
local function UpdateSpell(b, now)
	local id = b.id
	local start, dur = GetSpellCooldown(id)
	local cur, mx, cs, cdur
	if GetSpellCharges then cur, mx, cs, cdur = GetSpellCharges(id) end
	local onCD, remain, s2, d2 = false, 0, 0, 0
	if mx and mx > 1 then
		b.count:SetText(cur or "")
		if cur and cur < mx and cs and cdur and cdur > 0 then s2, d2 = cs, cdur end
		if cur == 0 then onCD = true; remain = (cs or 0) + (cdur or 0) - now end
	else
		b.count:SetText("")
		if start and dur and dur > 1.5 then s2, d2 = start, dur; onCD = true; remain = start + dur - now end
	end
	if d2 > 0 then
		CooldownFrame_SetTimer(b.cd, s2, d2, 1)
	else
		b.cd:Hide()
	end
	if onCD and remain > 0 then
		b.text:SetText(TimeText(remain))
		b.icon:SetVertexColor(0.55, 0.55, 0.55)
		if SP.db.cd.grey then b.icon:SetDesaturated(true) else b.icon:SetDesaturated(false) end
		b.wasCD = true
	else
		b.text:SetText("")
		b.icon:SetDesaturated(false)
		local usable, nomana = IsUsableSpell(id)
		if nomana then b.icon:SetVertexColor(0.4, 0.4, 0.9) elseif usable == nil or usable == 1 or usable == true then b.icon:SetVertexColor(1, 1, 1) else b.icon:SetVertexColor(0.6, 0.6, 0.6) end
		if b.wasCD then b.wasCD = false; b.glowUntil = now + 1.2 end
	end
	if b.glowUntil and now < b.glowUntil and SP.db.cd.glow then
		b.glow:SetAlpha(0.4 + 0.6 * math.abs(math.sin((b.glowUntil - now) * 7))); b.glow:Show()
	else
		b.glow:Hide()
	end
end

local function LayoutBlock(root, cfg, items)
	local size, gap, per = SP.Clamp(cfg.size, 16, 80), SP.Clamp(cfg.gap, 0, 12), SP.Clamp(cfg.perRow or 8, 1, 20)
	local n = #items
	for i = 1, n do
		local b = root.icons[i] or NewIcon(root); root.icons[i] = b
		SizeIcon(b, size, cfg)
		local row, col = floor((i - 1) / per), (i - 1) % per
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", col * (size + gap), -row * (size + gap))
		b.id = items[i]
		local _, icon = SpellInfo(items[i])
		b.icon:SetTexture(icon); b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	local cols = math.min(n, per)
	local rows = math.ceil(n / per)
	if n > 0 then root:SetSize(cols * (size + gap) - gap, rows * (size + gap) - gap) else root:SetSize(SP.db.cd.free and 100 or 1, SP.db.cd.free and 30 or 1) end
end

-- известно ли заклинание: по книге заклинаний (IsSpellKnown на Sirus ненадёжен); если книга пуста — считаем известным
local bookSet, bookSetFor
function CD.Known(name, id)
	local list = CD.BookList()
	if #list == 0 then return true end
	if bookSetFor ~= list then
		bookSetFor, bookSet = list, {}
		for _, v in ipairs(list) do bookSet[v.name] = true end
	end
	return bookSet[name] or (IsSpellKnown and IsSpellKnown(id)) or false
end
local function SpellItems(cat)
	local c, t, names, known = SP.db.cd, {}, {}, 0
	for _, id in ipairs(c.order) do
		local name = GetSpellInfo(id)
		if c.spells[id] == cat and name and not names[name] then
			names[name] = true; t[#t + 1] = id; if CD.Known(name, id) then known = known + 1 else t[#t] = -id end
		end
	end
	-- если фильтр по книге отсёк всё (книга ещё не прогрузилась), показываем сохранённые способности без фильтра
	local out = {}
	for _, id in ipairs(t) do if id > 0 then out[#out + 1] = id elseif known == 0 then out[#out + 1] = -id end end
	return out
end

-- одноразовая чистка дублей (разные ранги одного заклинания): остаётся последний в списке
function CD.Dedup()
	local c = SP.db.cd
	local last = {}
	for i, id in ipairs(c.order) do local n = GetSpellInfo(id); if n then last[n] = i end end
	for i = #c.order, 1, -1 do
		local id = c.order[i]
		local n = GetSpellInfo(id)
		if n and last[n] ~= i then table.remove(c.order, i); c.spells[id] = nil end
	end
end

---------------------------------------------------------------- баффы / полосы
local function ListSet(str)
	local set = {}
	for part in string.gmatch(str or "", "[^,;\n]+") do
		part = SP.ULower(part:match("^%s*(.-)%s*$"))
		if part ~= "" then set[part] = true end
	end
	return set
end
local buffSet, barSet = {}, {}

-- кандидаты для списков баффов: активные баффы и ранее виденные; при вводе добавляются названия способностей из книги
function CD.BuffCandidates(query, listStr)
	local q = SP.ULower(query or "")
	local have = ListSet(listStr)
	local names, out = {}, {}
	for i = 1, 40 do local n = UnitAura("player", i, "HELPFUL"); if not n then break end; names[n] = 0 end
	for n in pairs(SP.global.seen.buffs) do if names[n] == nil then names[n] = 1 end end
	if q ~= "" then for _, n in ipairs(CD.BookNames()) do if names[n] == nil then names[n] = 2 end end end
	for n, pri in pairs(names) do
		local low = SP.ULower(n)
		if not have[low] then
			local pos = (q == "") and 1 or string.find(low, q, 1, true)
			if pos then out[#out + 1] = { text = n, pri = pri, rank = (pos == 1) and 0 or 1 } end
		end
	end
	table.sort(out, function(a, b)
		if a.pri ~= b.pri then return a.pri < b.pri end
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.text < b.text
	end)
	for i = #out, 13, -1 do out[i] = nil end
	return out
end

-- названия из списка по порядку (регистр сохраняется)
local function ParseNames(str)
	local t = {}
	for part in string.gmatch(str or "", "[^,;\n]+") do
		local n = part:match("^%s*(.-)%s*$")
		if n ~= "" then t[#t + 1] = n end
	end
	return t
end
CD.ParseNames = ParseNames

-- записи блока по порядку списка: найденные эффекты и (для отслеживаемых) отсутствующие — они показываются серыми
local function CollectEntries(cfg, includeTarget, out)
	local names = ParseNames(cfg.list)
	local present = {}
	local function scan(unit, filter)
		for i = 1, 40 do
			local name, _, icon, count, _, dur, exp = UnitAura(unit, i, filter)
			if not name then break end
			local k = SP.ULower(name)
			if not present[k] then present[k] = { name = name, icon = icon, count = count, dur = dur, exp = exp } end
		end
	end
	if #names > 0 then
		scan("player", "HELPFUL")
		if includeTarget and UnitExists("target") then scan("target", "HARMFUL|PLAYER") end
	end
	local n = 0
	for _, nm in ipairs(names) do
		local k = SP.ULower(nm)
		local a = present[k]
		if a then
			n = n + 1
			local t = out[n] or {}; out[n] = t
			t.name, t.icon, t.count, t.dur, t.exp, t.absent = a.name, a.icon, a.count, a.dur, a.exp, false
		elseif cfg.track and cfg.track[k] then
			n = n + 1
			local t = out[n] or {}; out[n] = t
			local _, _, ic = GetSpellInfo(nm)
			t.name, t.icon, t.count, t.dur, t.exp, t.absent = nm, ic or "Interface\\Icons\\INV_Misc_QuestionMark", nil, nil, nil, true
		end
	end
	for k = n + 1, #out do out[k] = nil end
	return n
end

local bufList, barList = {}, {}

local function UpdateBuffs(root, cfg)
	local n = CollectEntries(cfg, cfg.target, bufList)
	local size, gap, per = SP.Clamp(cfg.size, 16, 80), SP.Clamp(cfg.gap, 0, 12), SP.Clamp(cfg.perRow or 8, 1, 20)
	local now = GetTime()
	for i = 1, n do
		local b = root.icons[i] or NewIcon(root); root.icons[i] = b
		local t = bufList[i]
		SizeIcon(b, size, cfg)
		local row, col = floor((i - 1) / per), (i - 1) % per
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", col * (size + gap), -row * (size + gap))
		b.icon:SetTexture(t.icon)
		if t.absent then
			b.icon:SetDesaturated(true); b.icon:SetVertexColor(0.55, 0.55, 0.55)
			b.cd:Hide(); b.text:SetText(""); b.count:SetText("")
		else
			b.icon:SetVertexColor(1, 1, 1); b.icon:SetDesaturated(false)
			b.count:SetText((t.count and t.count > 1) and t.count or "")
			if t.dur and t.dur > 0 and t.exp and t.exp > 0 then
				CooldownFrame_SetTimer(b.cd, t.exp - t.dur, t.dur, 1); b.text:SetText(TimeText(math.max(0, t.exp - now)))
			else b.cd:Hide(); b.text:SetText("") end
		end
		b.glow:Hide(); b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	if n > 0 then
		root:SetSize(math.min(n, per) * (size + gap) - gap, math.ceil(n / per) * (size + gap) - gap)
	else root:SetSize(SP.db.cd.free and 100 or 1, SP.db.cd.free and 30 or 1) end
	root.count = n
end

local function NewBar(root)
	local b = CreateFrame("StatusBar", nil, root)
	b:SetStatusBarTexture(S.bar)
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(0, 0, 0, 0.6)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.name = Fs(b, 10, "LEFT"); b.time = Fs(b, 10, "RIGHT")
	b.bev = SP.UI.Bevel(b, 2)
	return b
end

local function UpdateBars(root, cfg)
	local n = CollectEntries(cfg, false, barList)
	local w, h, gap = SP.Clamp(cfg.w, 80, 400), SP.Clamp(cfg.h, 10, 40), SP.Clamp(cfg.gap, 0, 12)
	local now = GetTime()
	for i = 1, n do
		local b = root.icons[i] or NewBar(root); root.icons[i] = b
		local t = barList[i]
		b:SetSize(w - h - 3, h)
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", h + 3, -(i - 1) * (h + gap))
		b.icon:SetSize(h, h); b.icon:ClearAllPoints(); b.icon:SetPoint("RIGHT", b, "LEFT", -3, 0); b.icon:SetTexture(t.icon)
		local ne, te = cfg.name or { on = true, ep = "LEFT", bp = "LEFT", x = 5, y = 0, size = 0 }, cfg.time or { on = true, ep = "RIGHT", bp = "RIGHT", x = -5, y = 0, size = 0 }
		b.name:SetFont(S.font, ne.size > 0 and ne.size or math.max(8, h - 7), "OUTLINE"); b.time:SetFont(S.font, te.size > 0 and te.size or math.max(8, h - 7), "OUTLINE")
		b.name:ClearAllPoints(); b.name:SetPoint(ne.ep, b, ne.bp, ne.x, ne.y)
		b.time:ClearAllPoints(); b.time:SetPoint(te.ep, b, te.bp, te.x, te.y)
		if ne.on then b.name:Show() else b.name:Hide() end
		if te.on then b.time:Show() else b.time:Hide() end
		SP.SetTrunc(b.name, t.name .. ((t.count and t.count > 1) and (" x" .. t.count) or ""), math.max(30, w - h - 60))
		if t.absent then
			b:SetMinMaxValues(0, 1); b:SetValue(0); b.time:SetText("")
			b.name:SetTextColor(0.6, 0.6, 0.6); b.icon:SetDesaturated(true)
		else
			b.name:SetTextColor(1, 1, 1); b.icon:SetDesaturated(false)
			if t.dur and t.dur > 0 and t.exp and t.exp > 0 then
				local rem = math.max(0, t.exp - now)
				b:SetMinMaxValues(0, t.dur); b:SetValue(rem); b.time:SetText(TimeText(rem))
			else b:SetMinMaxValues(0, 1); b:SetValue(1); b.time:SetText("") end
		end
		b:SetStatusBarColor(0.95, 0.75, 0.2)
		b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	if n > 0 then root:SetSize(w, n * (h + gap) - gap) else root:SetSize(SP.db.cd.free and 100 or 1, SP.db.cd.free and 30 or 1) end
	root.count = n
end

---------------------------------------------------------------- список баффов: отслеживание и оповещение
function CD.BuffNames(key) return ParseNames(SP.db.cd[key].list) end
local function SaveNames(key, names) SP.db.cd[key].list = table.concat(names, ", ") end
function CD.AddBuff(key, name)
	name = (name or ""):match("^%s*(.-)%s*$")
	if name == "" then return false end
	local names = ParseNames(SP.db.cd[key].list)
	local k = SP.ULower(name)
	for _, n in ipairs(names) do if SP.ULower(n) == k then return false end end
	names[#names + 1] = name
	SaveNames(key, names)
	return true
end
function CD.RemoveBuff(key, name)
	local names, k = ParseNames(SP.db.cd[key].list), SP.ULower(name)
	for i = #names, 1, -1 do if SP.ULower(names[i]) == k then table.remove(names, i) end end
	SaveNames(key, names)
	SP.db.cd[key].track[k] = nil
end
function CD.SetTrack(key, name, on) SP.db.cd[key].track[SP.ULower(name)] = on and true or nil end
function CD.IsTracked(key, name) return SP.db.cd[key].track[SP.ULower(name)] and true or false end

local alertFrame
local lastAlert = -100
local function GetAlert()
	if alertFrame then return alertFrame end
	local f = CreateFrame("Frame", "SirusBarsAlert", UIParent)
	f:SetSize(420, 40); f:SetFrameStrata("HIGH")
	f.text = f:CreateFontString(nil, "OVERLAY"); f.text:SetFont(S.font, 24, "OUTLINE"); f.text:SetPoint("CENTER")
	f.text:SetTextColor(1, 0.35, 0.2)
	f:SetPoint("TOP", UIParent, "TOP", 0, -180)
	f:Hide()
	f:SetScript("OnUpdate", function(self, el)
		self.t = (self.t or 0) - el
		if self.t <= 0 then self:Hide() elseif self.t < 1 then self:SetAlpha(self.t) else self:SetAlpha(1) end
	end)
	SP:RegisterElement("SirusBarsAlert", "SirusBars: оповещение о баффах")
	alertFrame = f
	return f
end
function CD.ShowAlert(text, sound)
	local f = GetAlert()
	f.text:SetText(text); f.t = 4; f:SetAlpha(1); f:Show()
	if sound then SP.PlaySoundKey(type(sound) == "string" and sound or "RaidWarning") end
end
-- отслеживаемые баффы, которых сейчас нет на игроке (только блоки с включённым оповещением)
local function MissingTracked()
	local c = SP.db.cd
	local present = {}
	for i = 1, 40 do local n = UnitAura("player", i, "HELPFUL"); if not n then break end; present[SP.ULower(n)] = true end
	local missing, seen, snd = {}, {}, false
	for _, key in ipairs({ "buffs", "bars" }) do
		local cfg = c[key]
		if cfg.alert and cfg.alert.on then
			if cfg.alert.sound then snd = cfg.alert.snd or "RaidWarning" end
			for _, nm in ipairs(ParseNames(cfg.list)) do
				local k = SP.ULower(nm)
				if cfg.track[k] and not present[k] and not seen[k] then seen[k] = true; missing[#missing + 1] = nm end
			end
		end
	end
	return missing, snd
end
function CD.TestAlert(sound) CD.ShowAlert("Нет баффов: пример", sound or true) end

---------------------------------------------------------------- применение настроек и тикер
local function ApplyRoot(key, cfg, enabled)
	local r = roots[key] or MakeRoot(key)
	r.cfgOn = enabled and cfg.on
	if r.cfgOn then r:Show() else r:Hide() end
	return r
end

-- что показывать в превью редактора: список иконок блока
function CD.PreviewIcons(key)
	local out = {}
	local c = SP.db.cd
	if key == "essential" or key == "utility" then
		for _, id in ipairs(SpellItems(key == "essential" and "E" or "U")) do
			local _, icon = SpellInfo(id); out[#out + 1] = icon
		end
	else
		local set = (key == "buffs") and c.buffs.list or c.bars.list
		for part in string.gmatch(set or "", "[^,;\n]+") do
			local nm = part:match("^%s*(.-)%s*$")
			if nm ~= "" then
				local _, _, icon = GetSpellInfo(nm)
				out[#out + 1] = icon or "Interface\\Icons\\Spell_Holy_PowerWordShield"
			end
		end
	end
	return out
end

function CD.Rebuild()
	local c = SP.db and SP.db.cd
	if not c then return end
	CD.Dedup()
	local en = c.enabled and SP.On("cd")
	local r = ApplyRoot("essential", c.essential, en)
	LayoutBlock(r, c.essential, SpellItems("E"))
	r = ApplyRoot("utility", c.utility, en)
	LayoutBlock(r, c.utility, SpellItems("U"))
	ApplyRoot("buffs", c.buffs, en); ApplyRoot("bars", c.bars, en)
	buffSet, barSet = ListSet(c.buffs.list), ListSet(c.bars.list)
	local ct = GetContainer()
	if c.free then SP:PlacePos(ct, c) end -- свободный режим: своё положение; иначе положением управляет HUD-менеджер
	SP:SetLocked(ct, not c.free)
	if c.free then ct.bg:Show(); ct.hint:Show() else ct.bg:Hide(); ct.hint:Hide() end
	CD.PlaceBlocks(true)
end

local acc = 0
local ev = CreateFrame("Frame")
ev:RegisterEvent("SPELL_UPDATE_COOLDOWN"); ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED"); ev:RegisterEvent("PLAYER_ENTERING_WORLD"); ev:RegisterEvent("UNIT_AURA"); ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "UNIT_AURA" then
		if unit == "player" and (GetTime() - (ev.auraT or 0)) > 2 then
			ev.auraT = GetTime()
			for i = 1, 40 do local n = UnitAura("player", i, "HELPFUL"); if not n then break end; SP.NoteSeen("buffs", n) end
		end
		return
	end
	if e == "PLAYER_REGEN_DISABLED" then
		local missing, snd = MissingTracked()
		if #missing > 0 and GetTime() - lastAlert > 3 then
			lastAlert = GetTime()
			CD.ShowAlert("Нет баффов: " .. table.concat(missing, ", "), snd)
		end
		return
	end
	if e == "PLAYER_ENTERING_WORLD" then ev.checkAt = GetTime() + 3 end
	if e == "SPELLS_CHANGED" then bookCache = nil end
	if not SP.db.cd.enabled then return end
	if e == "SPELL_UPDATE_COOLDOWN" then
		ev.scanT = ev.scanT or 0
		if GetTime() - ev.scanT > 1 then
			ev.scanT = GetTime()
			if CD.ScanBook(false, not SP.db.cd.auto) > 0 then CD.Rebuild() end
		end
	else
		CD.Rebuild()
	end
end)
ev:SetScript("OnUpdate", function(_, el)
	if ev.checkAt and GetTime() >= ev.checkAt then
		ev.checkAt = nil
		local c0 = SP.db and SP.db.cd
		if c0 and c0.enabled then
			CD.EnsureVisible()
			if #c0.order == 0 and c0.auto then CD.ScanBook(false, false); CD.Rebuild() end
			if #c0.order == 0 and not ev.hinted then
				ev.hinted = true
				print("|cffffd100SirusBars|r: список кулдаунов пуст — способности появятся после первого использования или добавьте их на вкладке «Кулдауны».")
			end
		end
	end
	acc = acc + el
	if acc < 0.1 then return end
	acc = 0
	local c = SP.db and SP.db.cd
	if not c or not c.enabled or not SP.On("cd") then return end
	local now = GetTime()
	local inCombat = UnitAffectingCombat("player")
	for _, key in ipairs(KEYS) do
		local r = roots[key]
		if r and r.cfgOn then
			local cfg = c[key]
			r:SetAlpha((not cfg.combatOnly or inCombat or c.free) and 1 or 0)
		end
	end
	for k = 1, 2 do local key = KEYS[k]
		local r = roots[key]
		if r and r.cfgOn then
			for i = 1, #r.icons do local b = r.icons[i]; if b:IsShown() then UpdateSpell(b, now) end end
		end
	end
	if roots.buffs and roots.buffs.cfgOn then UpdateBuffs(roots.buffs, c.buffs) end
	if roots.bars and roots.bars.cfgOn then UpdateBars(roots.bars, c.bars) end
	CD.PlaceBlocks()
end)

-- панель вне экрана (например, старая сохранённая позиция HUD-менеджера) — возвращаем по настройкам профиля
function CD.EnsureVisible()
	local ct, c = container, SP.db and SP.db.cd
	if not ct or not c or not c.enabled then return end
	local l, r, b, t = ct:GetLeft(), ct:GetRight(), ct:GetBottom(), ct:GetTop()
	local W, H = UIParent:GetWidth(), UIParent:GetHeight()
	if not l or r < 10 or l > W - 10 or t < 10 or b > H - 10 then
		SP:PlacePos(ct, c)
		return true
	end
end

function CD.Report()
	local c = SP.db.cd
	local ct = GetContainer()
	local shown = 0
	for _, key in ipairs(KEYS) do local r = roots[key]; if r then for _, b in ipairs(r.icons) do if b:IsShown() then shown = shown + 1 end end end end
	print(format("|cffffd100SirusBars|r кулдауны: включены=%s, способностей в списке=%d (основные %d, второстепенные %d), значков показано=%d, панель: %s, x=%s y=%s, поверх экрана=%s",
		tostring(c.enabled and SP.On("cd")), #c.order, #SpellItems("E"), #SpellItems("U"), shown, ct:IsShown() and "видна" or "скрыта",
		tostring(floor(ct:GetLeft() or -1)), tostring(floor(ct:GetBottom() or -1)), tostring(not CD.EnsureVisible())))
end

function CD.Debug()
	local c = SP.db.cd
	local t = { enabled = c.enabled, auto = c.auto, spells = 0, order = #c.order, book = (CD.BookNames and #CD.BookNames()) or -1 }
	for _ in pairs(c.spells) do t.spells = t.spells + 1 end
	for _, key in ipairs({ "essential", "utility", "buffs", "bars" }) do
		local r = roots[key]
		t[key] = r and ("on=" .. tostring(r.cfgOn) .. " shown=" .. tostring(r:IsShown()) .. " alpha=" .. tostring(r:GetAlpha()) .. " icons=" .. #r.icons .. " w=" .. floor(r:GetWidth())) or "нет"
		if key == "essential" then t.essentialItems = #SpellItems("E") elseif key == "utility" then t.utilityItems = #SpellItems("U") end
	end
	local ct = GetContainer()
	local pt, _, rel, x, y = ct:GetPoint()
	t.container = tostring(pt) .. " " .. tostring(rel) .. " " .. floor(x or 0) .. "," .. floor(y or 0) .. " shown=" .. tostring(ct:IsShown()) .. " w=" .. floor(ct:GetWidth()) .. " h=" .. floor(ct:GetHeight())
	return t
end

SP:OnApply(CD.Rebuild)
