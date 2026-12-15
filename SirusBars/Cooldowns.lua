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
local function MakeRoot(key)
	local info = BLOCKS[key]
	local r = CreateFrame("Frame", info.frame, UIParent)
	r:SetSize(60, 30); r:SetFrameStrata("MEDIUM")
	r.key, r.icons, r.hint = key, {}, nil
	r.hint = r:CreateFontString(nil, "OVERLAY")
	r.hint:SetFont(S.font, 10); r.hint:SetPoint("CENTER"); r.hint:SetTextColor(S.gold[1], S.gold[2], S.gold[3])
	r.hint:SetText((info.label:gsub("SirusBars: ", "")))
	r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetTexture(0, 0, 0, 0.35); r.bg:Hide()
	SP:MakeMovable(r, function() return SP.db.cd[key] end)
	SP:RegisterElement(info.frame, info.label)
	roots[key] = r
	return r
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

local function SizeIcon(b, size)
	b:SetSize(size, size)
	b.text:SetFont(S.font, math.max(9, floor(size * 0.36)), "OUTLINE")
	b.count:SetFont(S.font, math.max(8, floor(size * 0.28)), "OUTLINE")
	b.glow:SetSize(size * 1.8, size * 1.8)
end

---------------------------------------------------------------- заклинания
local function SpellInfo(id)
	local name, _, icon = GetSpellInfo(id)
	return name, icon
end

local function AddSpell(id, cat)
	local c = SP.db.cd
	if c.spells[id] == nil then
		c.spells[id] = cat or "E"
		c.order[#c.order + 1] = id
		return true
	end
end
CD.AddSpell = AddSpell

-- перебор книги заклинаний (только API, подтверждённые SirusBars.md: GetSpellTabInfo, GetSpellLink, GetSpellCooldown)
function CD.ScanBook(everything)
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
				if everything or (dur and dur > 2.5) then
					if AddSpell(id, "E") then added = added + 1 end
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
				if ok and id and name and not seen[id] then seen[id] = true; list[#list + 1] = { id = id, name = name, icon = icon } end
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
-- подсказки по книге заклинаний: до 8 совпадений, сначала начинающиеся с введённого
function CD.SearchBook(query)
	local q = SP.ULower(query or "")
	local out = {}
	if q == "" then return out end
	for _, v in ipairs(CD.BookList()) do
		local pos = string.find(SP.ULower(v.name), q, 1, true)
		if pos then out[#out + 1] = { text = v.name, icon = v.icon, id = v.id, rank = pos == 1 and 0 or 1 } end
	end
	table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.text < b.text end)
	for i = #out, 9, -1 do out[i] = nil end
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
function CD.AddByText(txt)
	local id = IdFromText(txt or "")
	if not id then return false, "Заклинание не найдено (нужно название из вашей книги или ID)" end
	AddSpell(id, "E")
	SP.db.cd.spells[id] = SP.db.cd.spells[id] or "E"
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
		SizeIcon(b, size)
		local row, col = floor((i - 1) / per), (i - 1) % per
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", col * (size + gap), -row * (size + gap))
		b.id = items[i]
		local _, icon = SpellInfo(items[i])
		b.icon:SetTexture(icon); b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	local cols = math.min(n, per)
	local rows = math.ceil(n / per)
	if n > 0 then root:SetSize(cols * (size + gap) - gap, rows * (size + gap) - gap) else root:SetSize(100, 30) end
end

local function SpellItems(cat)
	local c, t = SP.db.cd, {}
	for _, id in ipairs(c.order) do
		if c.spells[id] == cat and (not IsSpellKnown or IsSpellKnown(id)) and GetSpellInfo(id) then t[#t + 1] = id end
	end
	return t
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

local function CollectAuras(set, includeTarget, out)
	local n = 0
	local function scan(unit, filter)
		for i = 1, 40 do
			local name, _, icon, count, _, dur, exp = UnitAura(unit, i, filter)
			if not name then break end
			if set[SP.ULower(name)] then
				n = n + 1
				local t = out[n] or {}; out[n] = t
				t.name, t.icon, t.count, t.dur, t.exp = name, icon, count, dur, exp
			end
		end
	end
	scan("player", "HELPFUL")
	if includeTarget and UnitExists("target") then scan("target", "HARMFUL|PLAYER") end
	for k = n + 1, #out do out[k] = nil end
	return n
end

local bufList, barList = {}, {}

local function UpdateBuffs(root, cfg)
	local n = CollectAuras(buffSet, cfg.target, bufList)
	local size, gap, per = SP.Clamp(cfg.size, 16, 80), SP.Clamp(cfg.gap, 0, 12), SP.Clamp(cfg.perRow or 8, 1, 20)
	local now = GetTime()
	for i = 1, n do
		local b = root.icons[i] or NewIcon(root); root.icons[i] = b
		local t = bufList[i]
		SizeIcon(b, size)
		local row, col = floor((i - 1) / per), (i - 1) % per
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", col * (size + gap), -row * (size + gap))
		b.icon:SetTexture(t.icon); b.icon:SetVertexColor(1, 1, 1); b.icon:SetDesaturated(false)
		b.count:SetText((t.count and t.count > 1) and t.count or "")
		if t.dur and t.dur > 0 and t.exp and t.exp > 0 then
			CooldownFrame_SetTimer(b.cd, t.exp - t.dur, t.dur, 1); b.text:SetText(TimeText(math.max(0, t.exp - now)))
		else b.cd:Hide(); b.text:SetText("") end
		b.glow:Hide(); b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	if n > 0 then
		root:SetSize(math.min(n, per) * (size + gap) - gap, math.ceil(n / per) * (size + gap) - gap)
	else root:SetSize(100, 30) end
	root.count = n
end

local function NewBar(root)
	local b = CreateFrame("StatusBar", nil, root)
	b:SetStatusBarTexture(S.bar)
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(0, 0, 0, 0.6)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.name = Fs(b, 10, "LEFT"); b.time = Fs(b, 10, "RIGHT")
	b.bev = SP.UI.Bevel(b, 5)
	return b
end

local function UpdateBars(root, cfg)
	local n = CollectAuras(barSet, false, barList)
	local w, h, gap = SP.Clamp(cfg.w, 80, 400), SP.Clamp(cfg.h, 10, 40), SP.Clamp(cfg.gap, 0, 12)
	local now = GetTime()
	for i = 1, n do
		local b = root.icons[i] or NewBar(root); root.icons[i] = b
		local t = barList[i]
		b:SetSize(w - h - 3, h)
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", root, "TOPLEFT", h + 3, -(i - 1) * (h + gap))
		b.icon:SetSize(h, h); b.icon:ClearAllPoints(); b.icon:SetPoint("RIGHT", b, "LEFT", -3, 0); b.icon:SetTexture(t.icon)
		b.name:SetFont(S.font, math.max(8, h - 7), "OUTLINE"); b.time:SetFont(S.font, math.max(8, h - 7), "OUTLINE")
		b.name:ClearAllPoints(); b.name:SetPoint("LEFT", 5, 0); b.name:SetPoint("RIGHT", -38, 0)
		b.time:ClearAllPoints(); b.time:SetPoint("RIGHT", -5, 0)
		b.name:SetText(t.name .. ((t.count and t.count > 1) and (" x" .. t.count) or ""))
		if t.dur and t.dur > 0 and t.exp and t.exp > 0 then
			local rem = math.max(0, t.exp - now)
			b:SetMinMaxValues(0, t.dur); b:SetValue(rem); b.time:SetText(TimeText(rem))
		else b:SetMinMaxValues(0, 1); b:SetValue(1); b.time:SetText("") end
		b:SetStatusBarColor(0.95, 0.75, 0.2)
		b:Show()
	end
	for i = n + 1, #root.icons do root.icons[i]:Hide() end
	if n > 0 then root:SetSize(w, n * (h + gap) - gap) else root:SetSize(100, 30) end
	root.count = n
end

---------------------------------------------------------------- применение настроек и тикер
local function ApplyRoot(key, cfg, enabled)
	local r = roots[key] or MakeRoot(key)
	SP:PlacePos(r, cfg)
	SP:SetLocked(r, cfg.locked)
	r.cfgOn = enabled and cfg.on
	if r.cfgOn then r:Show() else r:Hide() end
	return r
end

function CD.Rebuild()
	local c = SP.db and SP.db.cd
	if not c then return end
	local en = c.enabled and SP.db.enabled
	local r = ApplyRoot("essential", c.essential, en)
	LayoutBlock(r, c.essential, SpellItems("E"))
	r = ApplyRoot("utility", c.utility, en)
	LayoutBlock(r, c.utility, SpellItems("U"))
	ApplyRoot("buffs", c.buffs, en); ApplyRoot("bars", c.bars, en)
	buffSet, barSet = ListSet(c.buffs.list), ListSet(c.bars.list)
	for _, key in ipairs({ "essential", "utility", "buffs", "bars" }) do
		local rr = roots[key]
		local unlocked = not c[key].locked
		if unlocked then rr.bg:Show() else rr.bg:Hide() end
		if unlocked and (rr.count or #rr.icons == 0 or not rr.icons[1] or not rr.icons[1]:IsShown()) then rr.hint:Show() else rr.hint:Hide() end
		if unlocked then rr:SetWidth(math.max(rr:GetWidth(), 100)); rr:SetHeight(math.max(rr:GetHeight(), 30)) end
	end
end

local acc = 0
local ev = CreateFrame("Frame")
ev:RegisterEvent("SPELL_UPDATE_COOLDOWN"); ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED"); ev:RegisterEvent("PLAYER_ENTERING_WORLD"); ev:RegisterEvent("UNIT_AURA")
ev:SetScript("OnEvent", function(_, e, unit)
	if not SP.db then return end
	if e == "UNIT_AURA" then
		if unit == "player" and (GetTime() - (ev.auraT or 0)) > 2 then
			ev.auraT = GetTime()
			for i = 1, 40 do local n = UnitAura("player", i, "HELPFUL"); if not n then break end; SP.NoteSeen("buffs", n) end
		end
		return
	end
	if e == "SPELLS_CHANGED" then bookCache = nil end
	if not SP.db.cd.enabled then return end
	if e == "SPELL_UPDATE_COOLDOWN" then
		if SP.db.cd.auto then
			ev.scanT = ev.scanT or 0
			if GetTime() - ev.scanT > 1 then
				ev.scanT = GetTime()
				if CD.ScanBook(false) > 0 then CD.Rebuild() end
			end
		end
	else
		CD.Rebuild()
	end
end)
ev:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < 0.1 then return end
	acc = 0
	local c = SP.db and SP.db.cd
	if not c or not c.enabled or not SP.db.enabled then return end
	local now = GetTime()
	for _, key in ipairs({ "essential", "utility" }) do
		local r = roots[key]
		if r and r.cfgOn then
			for i = 1, #r.icons do local b = r.icons[i]; if b:IsShown() then UpdateSpell(b, now) end end
		end
	end
	if roots.buffs and roots.buffs.cfgOn then UpdateBuffs(roots.buffs, c.buffs) end
	if roots.bars and roots.bars.cfgOn then UpdateBars(roots.bars, c.bars) end
end)

SP:OnApply(CD.Rebuild)
