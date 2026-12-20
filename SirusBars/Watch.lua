-- Выбранные баффы тиммейтов (значки на групповых рамках + звук при окончании) и клавиши выбора членов группы.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local W = {}
SP.Watch = W
local MAX_WATCH, MAX_SEEN = 8, 200

---------------------------------------------------------------- звуки (имена PlaySound клиента)
W.SOUNDS = {
	{ "none", "Без звука" }, { "RaidWarning", "Рейдовое предупреждение" }, { "ReadyCheck", "Проверка готовности" },
	{ "RaidBossEmoteWarning", "Эмоция босса" }, { "AlarmClockWarning2", "Будильник 2" },
	{ "AlarmClockWarning3", "Будильник 3" }, { "MapPing", "Пинг карты" }, { "PVPTHROUGHQUEUE", "Поле боя готово" },
	{ "PVPENTERQUEUE", "Очередь PvP" }, { "LFG_Rewards", "Награда подземелья" }, { "LFG_Denied", "Отказ" }, { "TellMessage", "Личное сообщение" },
}
local FILE_DIR = "Interface\\AddOns\\SirusBarsSounds\\"
local function FilePath(name)
	if name:find("[/\\]") then return (name:gsub("/", "\\")) end
	if not name:find("%.") then name = name .. ".mp3" end
	return FILE_DIR .. name
end
function W.SoundName(key)
	if key and key:find("^file:") then return "Файл: " .. key:sub(6) end
	for _, v in ipairs(W.SOUNDS) do if v[1] == key then return v[2] end end
	return W.SOUNDS[1][2]
end
function SP.PlaySoundKey(key)
	if not key or key == "none" then return end
	local f = key:match("^file:(.+)")
	if f then PlaySoundFile(FilePath(f)) else PlaySound(key) end
end

---------------------------------------------------------------- окна
local function Popup(name, title, w, h)
	local f = CreateFrame("Frame", name, UIParent)
	f:SetSize(w, h); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true)
	f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
	local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(0.07, 0.07, 0.08, 0.98)
	local bd = CreateFrame("Frame", nil, f); bd:SetAllPoints()
	bd:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); bd:SetBackdropBorderColor(0.62, 0.50, 0.20, 1)
	UI.Header(f, title, function() f:Hide() end)
	f:Hide()
	tinsert(UISpecialFrames, name)
	return f
end

W.Popup = Popup
local soundWin, soundPick, soundCur
local MAXCUSTOM = 6
local function RefreshSounds()
	local list = SP.global.sounds
	for i = 1, MAXCUSTOM do
		local r, name = soundWin.custom[i], list[i]
		if name then
			r.pick:SetText("Файл: " .. name); r.pick.key = "file:" .. name; r.name = name; r.pick:SetSelected(r.pick.key == soundCur); r:Show()
		else r:Hide() end
	end
end
function W.ChooseSound(current, onPick)
	local n = #W.SOUNDS
	if not soundWin then
		soundWin = Popup("SirusBarsSounds", "Выбор звука", 340, 44 + n * 24 + MAXCUSTOM * 24 + 96)
		soundWin:SetFrameLevel(30)
		soundWin.rows = {}
		for i, v in ipairs(W.SOUNDS) do
			local y = -38 - (i - 1) * 24
			local b = UI.Button(soundWin, v[2], 234, 22); b:SetPoint("TOPLEFT", 8, y)
			b:SetScript("OnClick", function() soundWin:Hide(); if soundPick then soundPick(v[1]) end end)
			if v[1] ~= "none" then
				local p = UI.Button(soundWin, "Слушать", 84, 22); p:SetPoint("TOPLEFT", 248, y)
				p:SetScript("OnClick", function() SP.PlaySoundKey(v[1]) end)
			end
			soundWin.rows[v[1]] = b
		end
		soundWin.custom = {}
		for i = 1, MAXCUSTOM do
			local y = -38 - (n + i - 1) * 24
			local r = CreateFrame("Frame", nil, soundWin); r:SetSize(332, 22); r:SetPoint("TOPLEFT", 8, y)
			r.pick = UI.Button(r, "", 190, 22); r.pick:SetPoint("LEFT", 0, 0)
			r.pick:SetScript("OnClick", function() soundWin:Hide(); if soundPick then soundPick(r.pick.key) end end)
			local pl = UI.Button(r, "Слушать", 84, 22); pl:SetPoint("LEFT", 196, 0)
			pl:SetScript("OnClick", function() SP.PlaySoundKey(r.pick.key) end)
			local del = UI.Button(r, "x", 24, 22); del:SetPoint("LEFT", 284, 0)
			del:SetScript("OnClick", function()
				table.remove(SP.global.sounds, i); RefreshSounds()
			end)
			soundWin.custom[i] = r
		end
		local y0 = -38 - (n + MAXCUSTOM) * 24 - 6
		local e = CreateFrame("EditBox", nil, soundWin)
		e:SetSize(220, 22); e:SetPoint("TOPLEFT", 12, y0); e:SetAutoFocus(false); e:SetFont(S.font, 12); e:SetTextInsets(6, 6, 0, 0)
		local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(0, 0, 0, 0.6)
		local function add()
			local t = e:GetText():match("^%s*(.-)%s*$")
			if t ~= "" and #SP.global.sounds < MAXCUSTOM then SP.global.sounds[#SP.global.sounds + 1] = t; e:SetText(""); e:ClearFocus(); RefreshSounds() end
		end
		e:SetScript("OnEnterPressed", add); e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		local ab = UI.Button(soundWin, "Добавить", 90, 22); ab:SetPoint("TOPLEFT", 238, y0); ab:SetScript("OnClick", add)
		UI.Text(soundWin, "Свой файл: положите mp3/ogg/wav в Interface\\AddOns\\SirusBarsSounds\\, впишите имя (например boom.mp3) и перезапустите игру.", 10, S.muted, 12, y0 - 28):SetWidth(316)
	end
	soundPick, soundCur = onPick, current
	for k, b in pairs(soundWin.rows) do b:SetSelected(k == current) end
	RefreshSounds()
	soundWin:Show(); soundWin:Raise()
end

---------------------------------------------------------------- юниты и ауры
local function Units()
	local t = {}
	local n = GetNumRaidMembers and GetNumRaidMembers() or 0
	if n > 0 then
		for i = 1, n do t[#t + 1] = "raid" .. i end
	else
		t[1] = "player"
		for i = 1, (GetNumPartyMembers and GetNumPartyMembers() or 0) do t[#t + 1] = "party" .. i end
	end
	return t
end

local function Remember(name, icon)
	local g = SP.global
	g.groupSeen = g.groupSeen or {}
	local e = g.groupSeen[name]
	if e then e.icon, e.t = icon, time(); return end
	local n, oldK, oldT = 0, nil, nil
	for k, v in pairs(g.groupSeen) do
		n = n + 1
		if not oldT or v.t < oldT then oldK, oldT = k, v.t end
	end
	if n >= MAX_SEEN and oldK then g.groupSeen[oldK] = nil end
	g.groupSeen[name] = { icon = icon, t = time() }
end

local function ReadAuras(unit)
	local t = {}
	for i = 1, 40 do
		local name, _, icon, count, _, dur, exp = UnitAura(unit, i, "HELPFUL")
		if not name then break end
		t[SP.ULower(name)] = { name = name, icon = icon, count = count, dur = dur, exp = exp }
	end
	return t
end

local function Cfg() return SP.db.grp.watch end

function W.Add(name)
	name = name and name:match("^%s*(.-)%s*$")
	if not name or name == "" then return false end
	local list, low = Cfg().list, SP.ULower(name)
	if #list >= MAX_WATCH then return false end
	for _, e in ipairs(list) do if SP.ULower(e.name) == low then return false end end
	local seen = SP.global.groupSeen and SP.global.groupSeen[name]
	list[#list + 1] = { name = name, icon = (seen and seen.icon) or select(3, GetSpellInfo(name)), missing = "seen", sound = "none" }
	return true
end

-- единый список: сначала то, что висит на группе сейчас, дальше недавно виденное; при вводе ещё и книга заклинаний
function W.Candidates(query)
	local q = SP.ULower(query or "")
	local have, out, used = {}, {}, {}
	for _, e in ipairs(Cfg().list) do have[SP.ULower(e.name)] = true end
	local function add(name, icon, pri, t)
		local low = SP.ULower(name)
		if have[low] or used[low] or (q ~= "" and not low:find(q, 1, true)) then return end
		used[low] = true
		out[#out + 1] = { text = name, icon = icon or select(3, GetSpellInfo(name)), pri = pri, t = t or 0 }
	end
	for _, unit in ipairs(Units()) do
		for _, a in pairs(ReadAuras(unit)) do Remember(a.name, a.icon); add(a.name, a.icon, 0) end
	end
	for name, v in pairs(SP.global.groupSeen or {}) do add(name, v.icon, 1, v.t) end
	if q ~= "" and SP.CD and SP.CD.BookNames then
		for _, name in ipairs(SP.CD.BookNames()) do add(name, nil, 2) end
	end
	table.sort(out, function(a, b)
		if a.pri ~= b.pri then return a.pri < b.pri end
		if a.t ~= b.t then return a.t > b.t end
		return a.text < b.text
	end)
	for i = #out, 13, -1 do out[i] = nil end
	return out
end

---------------------------------------------------------------- отслеживание и значки
local present, ever, parts = {}, {}, {}

local function NewIcon(parent)
	local b = CreateFrame("Frame", nil, parent)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(); b.cd.noCooldownCount = true
	local top = CreateFrame("Frame", nil, b); top:SetAllPoints(); top:SetFrameLevel(b.cd:GetFrameLevel() + 2)
	b.time = top:CreateFontString(nil, "OVERLAY"); b.time:SetFont(S.font, 10, "OUTLINE"); b.time:SetPoint("CENTER")
	b.count = top:CreateFontString(nil, "OVERLAY"); b.count:SetFont(S.font, 9, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	return b
end

local function Row(frame)
	local row = parts[frame]
	if not row then
		row = CreateFrame("Frame", nil, frame); row:SetSize(1, 1); row.icons = {}
		parts[frame] = row
	end
	row:SetFrameLevel(frame:GetFrameLevel() + 8)
	return row
end

local function Draw(frame, unit, auras, guid)
	local c, row = Cfg(), Row(frame)
	local n, size = 0, SP.Clamp(c.size, 8, 40)
	local left = c.ep:find("RIGHT") ~= nil
	for _, e in ipairs(c.list) do
		local low = SP.ULower(e.name)
		local a = auras[low]
		local grey = not a and (e.missing == "all" or (e.missing == "seen" and ever[guid] and ever[guid][low]))
		if a or grey then
			n = n + 1
			local b = row.icons[n]
			if not b then b = NewIcon(row); row.icons[n] = b end
			b:SetSize(size, size); b:ClearAllPoints()
			b:SetPoint(left and "RIGHT" or "LEFT", row, left and "RIGHT" or "LEFT", (left and -1 or 1) * (n - 1) * (size + c.gap), 0)
			b.icon:SetTexture((a and a.icon) or e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			b.icon:SetDesaturated(grey and true or false)
			b:SetAlpha(grey and 0.55 or 1)
			if a and a.dur and a.dur > 0 then
				if b.exp ~= a.exp then b.exp = a.exp; b.cd:SetCooldown(a.exp - a.dur, a.dur) end
				b.cd:Show()
				local rest = a.exp - GetTime()
				b.time:SetText(rest > 60 and (math.ceil(rest / 60) .. "м") or math.max(0, math.ceil(rest)))
			else
				b.exp = nil; b.cd:Hide(); b.time:SetText("")
			end
			b.count:SetText(a and a.count and a.count > 1 and a.count or "")
			b:Show()
		end
	end
	for i = n + 1, #row.icons do row.icons[i]:Hide() end
	row:ClearAllPoints()
	if n > 0 then
		row:SetSize(n * size + (n - 1) * c.gap, size)
		row:SetPoint(c.ep, frame, c.bp, c.x, c.y)
		row:Show()
	else
		row:Hide()
	end
end

---------------------------------------------------------------- клавиши выбора
local owner = CreateFrame("Frame", "SirusBarsBindOwner", UIParent)
local buttons = {}
local pending

function W.Binds()
	local r = SP.root
	r.binds = r.binds or {}
	r.binds[SP.charKey] = r.binds[SP.charKey] or {}
	return r.binds[SP.charKey]
end
local function Same(b, kind, id) return b.kind == kind and b.id == id end
function W.KeyFor(kind, id)
	for _, b in ipairs(W.Binds()) do if Same(b, kind, id) then return b.key end end
end
function W.ApplyBinds()
	if not SP.db then return end
	if InCombatLockdown() then pending = true; return end
	pending = false
	ClearOverrideBindings(owner)
	if not SP.On("group") then return end
	for i, b in ipairs(W.Binds()) do
		local btn = buttons[i]
		if not btn then
			btn = CreateFrame("Button", "SirusBarsBind" .. i, UIParent, "SecureActionButtonTemplate")
			btn:RegisterForClicks("AnyUp"); btn:Hide()
			buttons[i] = btn
		end
		if b.kind == "name" then
			btn:SetAttribute("type", "macro"); btn:SetAttribute("unit", nil)
			btn:SetAttribute("macrotext", "/targetexact " .. b.id)
		else
			btn:SetAttribute("type", "target"); btn:SetAttribute("macrotext", nil)
			btn:SetAttribute("unit", b.id)
		end
		SetOverrideBindingClick(owner, true, b.key, btn:GetName())
	end
end
-- key = nil снимает клавишу; одна клавиша принадлежит только одной строке
function W.SetBind(kind, id, key)
	local t = W.Binds()
	for i = #t, 1, -1 do if Same(t[i], kind, id) or (key and t[i].key == key) then table.remove(t, i) end end
	if key then t[#t + 1] = { kind = kind, id = id, key = key } end
	W.ApplyBinds()
end

local function Short(key)
	return (key:gsub("ALT%-", "A-"):gsub("CTRL%-", "C-"):gsub("SHIFT%-", "S-"):gsub("MOUSEWHEELUP", "КолВ"):gsub("MOUSEWHEELDOWN", "КолН")
		:gsub("BUTTON", "M"):gsub("NUMPAD", "N"))
end
local function DrawKey(frame, unit)
	local c = SP.db.grp.binds
	local row = Row(frame)
	row.keyHost = row.keyHost or CreateFrame("Frame", nil, frame)
	local text
	if c.on then
		local name = UnitName(unit)
		for _, b in ipairs(W.Binds()) do
			if (b.kind == "name" and b.id == name) or (b.kind == "pos" and UnitIsUnit(b.id, unit)) then text = Short(b.key); break end
		end
	end
	local host = row.keyHost
	host:SetFrameLevel(frame:GetFrameLevel() + 9)
	if not text then host:Hide(); return end
	if not host.fs then host.fs = host:CreateFontString(nil, "OVERLAY") end
	host.fs:SetFont(S.font, SP.Clamp(c.size, 6, 24), "OUTLINE"); host.fs:SetTextColor(S.gold[1], S.gold[2], S.gold[3])
	host.fs:SetText(text); host.fs:ClearAllPoints(); host.fs:SetPoint("CENTER")
	host:SetSize(host.fs:GetStringWidth() + 2, c.size + 2)
	host:ClearAllPoints(); host:SetPoint(c.ep, frame, c.bp, c.x, c.y); host:Show()
end

---------------------------------------------------------------- цикл (по событиям: полный проход раз в 0.5 с, ауры одного юнита — по UNIT_AURA)
local dirty, unitSet, lastRem, ring = {}, {}, {}, nil
local lastSound2 = 0

local function ProcessUnit(unit, on, c, frames)
	if not UnitExists(unit) then return end
	local guid = UnitGUID(unit)
	local f = frames[unit]
	if UnitIsVisible(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) then
		local auras = ReadAuras(unit)
		local now = GetTime()
		if (on or W.pickerOpen) and now - (lastRem[unit] or 0) > 1 then
			lastRem[unit] = now
			for _, a in pairs(auras) do Remember(a.name, a.icon) end
		end
		if on then
			local was, cur = present[guid], {}
			for _, e in ipairs(c.list) do
				local low = SP.ULower(e.name)
				if auras[low] then
					cur[low] = true
					local ev2 = ever[guid]; if not ev2 then ev2 = {}; ever[guid] = ev2 end
					ev2[low] = true
				elseif was and was[low] and e.sound ~= "none" and not UnitIsUnit(unit, "player") then
					ring = e.sound
				end
			end
			present[guid] = cur
			if f then Draw(f, unit, auras, guid) end
		elseif f and parts[f] then parts[f]:Hide() end
	else
		present[guid] = nil
		if f and parts[f] then parts[f]:Hide() end
	end
end

function W.Update(full)
	if not SP.db then return end
	local c = Cfg()
	local on = SP.On("group") and c.on and #c.list > 0
	local frames = SP.Group.FindFrames()
	ring = nil
	if full then
		wipe(unitSet)
		for _, unit in ipairs(Units()) do unitSet[unit] = true; ProcessUnit(unit, on, c, frames) end
		local used = {}
		for unit, frame in pairs(frames) do
			used[frame] = true
			if SP.On("group") then DrawKey(frame, unit) end
		end
		for frame, row in pairs(parts) do
			if not used[frame] then row:Hide(); if row.keyHost then row.keyHost:Hide() end end
		end
	else
		for unit in pairs(dirty) do ProcessUnit(unit, on, c, frames) end
	end
	wipe(dirty)
	if ring and GetTime() - lastSound2 > 0.5 then lastSound2 = GetTime(); SP.PlaySoundKey(ring) end
end

---------------------------------------------------------------- окно баффов
local watchWin
local MISSING = { seen = "у кого был", all = "у всех", none = "не показывать" }
local NEXT = { seen = "all", all = "none", none = "seen" }

local function RefreshWatch()
	local list = Cfg().list
	for i = 1, MAX_WATCH do
		local r, e = watchWin.rows[i], list[i]
		if e then
			r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			r.name:SetText(e.name)
			r.miss:SetText(MISSING[e.missing] or MISSING.seen)
			r.snd:SetText(W.SoundName(e.sound))
			r:Show()
		else
			r:Hide()
		end
	end
	if #list == 0 then watchWin.empty:Show() else watchWin.empty:Hide() end
end

function W.OpenWatch()
	if not watchWin then
		local f = Popup("SirusBarsWatch", "Баффы тиммейтов", 560, 112 + MAX_WATCH * 26)
		watchWin = f
		local e = CreateFrame("EditBox", nil, f)
		e:SetSize(300, 22); e:SetPoint("TOPLEFT", 16, -42); e:SetAutoFocus(false); e:SetFont(S.font, 12); e:SetTextInsets(6, 6, 0, 0)
		local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(0, 0, 0, 0.6)
		local function add(name)
			if W.Add(name) then e:SetText(""); e:ClearFocus(); RefreshWatch(); SP:ApplyAll() end
		end
		local box = UI.Suggest(e, W.Candidates, function(item) add(item.text) end, false, true)
		e:SetScript("OnEnterPressed", function(self) add(self:GetText()); self:ClearFocus() end)
		e:HookScript("OnEnterPressed", function() box:Hide() end)
		e:SetScript("OnEscapePressed", function(self) box:Hide(); self:ClearFocus() end)
		f:SetScript("OnHide", function() box:Hide(); W.pickerOpen = false end)
		UI.Text(f, "Щёлкните по полю и выберите бафф", 10, S.muted, 324, -47)
		UI.Text(f, "Бафф", 10, S.muted, 16, -72); UI.Text(f, "Когда нет: серым", 10, S.muted, 214, -72)
		UI.Text(f, "Звук при окончании", 10, S.muted, 336, -72)
		f.empty = UI.Text(f, "Пока пусто.", 11, S.muted, 16, -92)
		f.rows = {}
		for i = 1, MAX_WATCH do
			local r = CreateFrame("Frame", nil, f)
			r:SetSize(544, 24); r:SetPoint("TOPLEFT", 8, -86 - (i - 1) * 26)
			r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 8, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			r.name = UI.Text(r, "", 11, S.text, 34, -6); r.name:SetWidth(166); r.name:SetHeight(12)
			r.miss = UI.Button(r, "", 112, 22); r.miss:SetPoint("LEFT", 206, 0)
			r.miss:SetScript("OnClick", function() local x = Cfg().list[i]; x.missing = NEXT[x.missing] or "seen"; RefreshWatch(); SP:ApplyAll() end)
			r.snd = UI.Button(r, "", 180, 22); r.snd:SetPoint("LEFT", 326, 0)
			r.snd:SetScript("OnClick", function()
				local x = Cfg().list[i]
				W.ChooseSound(x.sound, function(k) x.sound = k; RefreshWatch() end)
			end)
			local del = UI.Button(r, "x", 24, 22); del:SetPoint("LEFT", 512, 0)
			del:SetScript("OnClick", function() table.remove(Cfg().list, i); RefreshWatch(); SP:ApplyAll() end)
			f.rows[i] = r
		end
	end
	RefreshWatch(); W.pickerOpen = true
	watchWin:Show(); watchWin:Raise()
end

---------------------------------------------------------------- окно клавиш
local bindWin, catcher
local ROWS_BIND = 14
local POS = { { "player", "Я" }, { "party1", "Участник группы 1" }, { "party2", "Участник группы 2" }, { "party3", "Участник группы 3" }, { "party4", "Участник группы 4" } }
local IGNORE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function Entries()
	local t, seen = {}, {}
	for _, p in ipairs(POS) do
		local n = UnitName(p[1])
		t[#t + 1] = { kind = "pos", id = p[1], label = p[2] .. (n and p[1] ~= "player" and (" (" .. n .. ")") or "") }
	end
	local function addName(n, label)
		if n and not seen[n] then seen[n] = true; t[#t + 1] = { kind = "name", id = n, label = label } end
	end
	for _, b in ipairs(W.Binds()) do if b.kind == "name" then addName(b.id, "По имени: " .. b.id) end end
	for _, u in ipairs(Units()) do
		if not UnitIsUnit(u, "player") then local n = UnitName(u); addName(n, n and ("По имени: " .. n)) end
	end
	return t
end

local function RefreshBinds()
	local list = Entries()
	bindWin.list = list
	bindWin.off = math.max(0, math.min(bindWin.off or 0, #list - ROWS_BIND))
	for i = 1, ROWS_BIND do
		local r, x = bindWin.rows[i], list[i + bindWin.off]
		if x then
			r.entry = x
			r.label:SetText(x.label)
			local key = W.KeyFor(x.kind, x.id)
			r.key:SetText(key or "назначить")
			r:Show()
		else
			r:Hide()
		end
	end
end

local function Capture(entry)
	if InCombatLockdown() then bindWin.status:SetText("В бою назначать нельзя."); return end
	if not catcher then
		catcher = CreateFrame("Frame", "SirusBarsKeyCatcher", UIParent)
		catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("TOOLTIP")
		catcher:EnableKeyboard(true); catcher:EnableMouse(true); catcher:EnableMouseWheel(true)
		local bg = catcher:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(0, 0, 0, 0.55)
		local t = catcher:CreateFontString(nil, "OVERLAY"); t:SetFont(S.font, 18, "OUTLINE"); t:SetPoint("CENTER")
		t:SetText("Нажмите клавишу, боковую кнопку мыши или колесо\nEsc или левый клик — отмена")
		local function done(key)
			catcher:Hide()
			if not key then return end
			local mods = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
			local full = mods .. key
			if InCombatLockdown() then bindWin.status:SetText("Начался бой, клавиша не назначена."); return end
			local old = GetBindingAction and GetBindingAction(full) or ""
			W.SetBind(catcher.entry.kind, catcher.entry.id, full)
			bindWin.status:SetText(old ~= "" and (full .. " перекрывает действие игры: " .. (_G["BINDING_NAME_" .. old] or old)) or "")
			RefreshBinds(); W.Update()
		end
		catcher:SetScript("OnKeyDown", function(_, key)
			if IGNORE[key] then return end
			done(key ~= "ESCAPE" and key or nil)
		end)
		catcher:SetScript("OnMouseDown", function(_, btn) done(MOUSE[btn]) end)
		catcher:SetScript("OnMouseWheel", function(_, d) done(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
	end
	catcher.entry = entry
	catcher:Show()
end

function W.OpenBinds()
	if not bindWin then
		local f = Popup("SirusBarsBinds", "Клавиши выбора группы", 440, 92 + ROWS_BIND * 24)
		bindWin = f
		f.rows = {}
		for i = 1, ROWS_BIND do
			local r = CreateFrame("Frame", nil, f)
			r:SetSize(424, 22); r:SetPoint("TOPLEFT", 8, -40 - (i - 1) * 24)
			r.label = UI.Text(r, "", 11, S.text, 8, -5); r.label:SetWidth(240); r.label:SetHeight(12)
			r.key = UI.Button(r, "", 140, 22); r.key:SetPoint("LEFT", 254, 0)
			r.key:SetScript("OnClick", function() Capture(r.entry) end)
			local del = UI.Button(r, "x", 24, 22); del:SetPoint("LEFT", 398, 0)
			del:SetScript("OnClick", function()
				if InCombatLockdown() then f.status:SetText("В бою менять нельзя."); return end
				W.SetBind(r.entry.kind, r.entry.id, nil); RefreshBinds(); W.Update()
			end)
			f.rows[i] = r
		end
		f:EnableMouseWheel(true)
		f:SetScript("OnMouseWheel", function(self, d) self.off = (self.off or 0) - d; RefreshBinds() end)
		f.status = UI.Text(f, "", 10, S.muted, 16, -42 - ROWS_BIND * 24); f.status:SetWidth(408)
		UI.Text(f, "«Участник N» — по месту в группе, «По имени» — за человеком. Список крутится колесом.", 10, S.muted, 16, -68 - ROWS_BIND * 24):SetWidth(408)
	end
	bindWin.status:SetText("")
	RefreshBinds()
	bindWin:Show(); bindWin:Raise()
end

---------------------------------------------------------------- события
local ev = CreateFrame("Frame")
ev:RegisterEvent("UNIT_AURA"); ev:RegisterEvent("PLAYER_REGEN_ENABLED"); ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PARTY_MEMBERS_CHANGED"); ev:RegisterEvent("RAID_ROSTER_UPDATE")
local dirtyAll, acc, acc2 = true, 0, 0
ev:SetScript("OnEvent", function(_, e, unit)
	if e == "UNIT_AURA" then
		if unitSet[unit] then dirty[unit] = true end
		return
	end
	if e == "PLAYER_REGEN_ENABLED" then
		if pending then W.ApplyBinds() end
	elseif e == "PLAYER_ENTERING_WORLD" then
		wipe(present); wipe(ever)
	elseif bindWin and bindWin:IsShown() then
		RefreshBinds()
	end
	dirtyAll = true
end)
ev:SetScript("OnUpdate", function(_, el)
	acc = acc + el; acc2 = acc2 + el
	if dirtyAll or acc >= 0.5 then
		acc, acc2, dirtyAll = 0, 0, false
		W.Update(true)
	elseif acc2 >= 0.1 and next(dirty) then
		acc2 = 0
		W.Update(false)
	end
end)
SP:OnApply(function() W.ApplyBinds(); dirtyAll = true end)
