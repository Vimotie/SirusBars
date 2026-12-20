-- Отслеживаемые эффекты на цели: список баффов/дебаффов с цветом, значки и перекраска рамки ХП-бара задаются в Plates.lua.
-- Здесь: список выбора (то, что висит у вас, группы и цели сейчас, виденное раньше и книга заклинаний) и окно редактирования списка.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local T = {}
SP.Track = T
local MAX_LIST, MAX_SEEN = 8, 200
local KINDS = { any = "Любой", debuff = "Дебафф", buff = "Бафф" }
local NEXT = { any = "debuff", debuff = "buff", buff = "any" }
local DEFAULT_COLOR = { 1, 0.85, 0.1 }

local function Cfg() return SP.db.el.track end

-- виденное на целях (вызывается из Plates.lua, пока блок включён)
local seenN = 0
function SP.TrackSeen(name, icon)
	local g = SP.global
	g.trackSeen = g.trackSeen or {}
	local s = g.trackSeen[name]
	if s then return end
	local n = 0
	for _ in pairs(g.trackSeen) do n = n + 1 end
	if n >= MAX_SEEN then
		local oldK, oldN
		for k, v in pairs(g.trackSeen) do if not oldN or v.n < oldN then oldK, oldN = k, v.n end end
		g.trackSeen[oldK] = nil
	end
	seenN = seenN + 1
	g.trackSeen[name] = { icon = icon, n = time() * 100 + (seenN % 100) }
end

local function GroupUnits()
	local t = { "player", "target" }
	local nr = GetNumRaidMembers and GetNumRaidMembers() or 0
	if nr > 0 then for i = 1, nr do t[#t + 1] = "raid" .. i end
	else for i = 1, (GetNumPartyMembers and GetNumPartyMembers() or 0) do t[#t + 1] = "party" .. i end end
	return t
end

-- что висит сейчас: имя -> { icon, harm }
local function Current()
	local out = {}
	for _, unit in ipairs(GroupUnits()) do
		if UnitExists(unit) then
			for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
				for i = 1, 40 do
					local name, _, icon = UnitAura(unit, i, filter)
					if not name then break end
					if not out[name] then out[name] = { icon = icon, harm = (filter == "HARMFUL") } end
					SP.TrackSeen(name, icon)
				end
			end
		end
	end
	return out
end

local function Has(name)
	local low = SP.ULower(name)
	for _, e in ipairs(Cfg().list) do if SP.ULower(e.name) == low then return true end end
end

function T.Add(name)
	name = name and name:match("^%s*(.-)%s*$")
	if not name or name == "" or Has(name) then return false end
	local list = Cfg().list
	if #list >= MAX_LIST then return false end
	local cur = Current()[name]
	local seen = SP.global.trackSeen and SP.global.trackSeen[name]
	list[#list + 1] = {
		name = name, icon = (cur and cur.icon) or (seen and seen.icon) or select(3, GetSpellInfo(name)),
		kind = cur and (cur.harm and "debuff" or "buff") or "any", color = { DEFAULT_COLOR[1], DEFAULT_COLOR[2], DEFAULT_COLOR[3] }, tint = true,
	}
	return true
end

-- один список: сначала висящее сейчас, потом виденное, потом книга заклинаний (она же подсказывает то, что ещё не видели)
function T.Candidates(query)
	local q = SP.ULower(query or "")
	local out, used = {}, {}
	local function add(name, icon, pri, n)
		local low = SP.ULower(name)
		if used[low] or Has(name) or (q ~= "" and not low:find(q, 1, true)) then return end
		used[low] = true
		out[#out + 1] = { text = name, icon = icon or select(3, GetSpellInfo(name)), pri = pri, n = n or 0, starts = (q ~= "" and low:find(q, 1, true) == 1) and 0 or 1 }
	end
	for name, a in pairs(Current()) do add(name, a.icon, 0) end
	for name, v in pairs(SP.global.trackSeen or {}) do add(name, v.icon, 1, v.n) end
	if SP.CD and SP.CD.BookList then for _, v in ipairs(SP.CD.BookList()) do add(v.name, v.icon, 2) end end
	table.sort(out, function(a, b)
		if a.pri ~= b.pri then return a.pri < b.pri end
		if a.starts ~= b.starts then return a.starts < b.starts end
		if a.n ~= b.n then return a.n > b.n end
		return a.text < b.text
	end)
	for i = #out, 13, -1 do out[i] = nil end
	return out
end

---------------------------------------------------------------- окно списка
local win
local function Refresh()
	local list = Cfg().list
	for i = 1, MAX_LIST do
		local r, e = win.rows[i], list[i]
		if e then
			r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			r.name:SetText(e.name)
			r.kind:SetText(KINDS[e.kind] or KINDS.any)
			r.tint:SetText(e.tint and "Рамка: да" or "Рамка: нет")
			r.sw:Refresh()
			r:Show()
		else r:Hide() end
	end
	if #list == 0 then win.empty:Show() else win.empty:Hide() end
end

function T.OpenList()
	if not win then
		local f = SP.Watch.Popup("SirusBarsTrack", "Отслеживаемые эффекты", 480, 116 + MAX_LIST * 26)
		win = f
		local e = CreateFrame("EditBox", nil, f)
		e:SetSize(300, 22); e:SetPoint("TOPLEFT", 16, -42); e:SetAutoFocus(false); e:SetFont(S.font, 12); e:SetTextInsets(6, 6, 0, 0)
		local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(0, 0, 0, 0.6)
		local function add(name)
			if T.Add(name) then e:SetText(""); e:ClearFocus(); Refresh(); SP:ApplyAll() end
		end
		local box = UI.Suggest(e, T.Candidates, function(item) add(item.text) end, false, true)
		e:SetScript("OnEnterPressed", function(self) add(self:GetText()); self:ClearFocus() end)
		e:HookScript("OnEnterPressed", function() box:Hide() end)
		e:SetScript("OnEscapePressed", function(self) box:Hide(); self:ClearFocus() end)
		f:SetScript("OnHide", function() box:Hide() end)
		UI.Text(f, "Щёлкните по полю и выберите эффект или начните вводить название", 10, S.muted, 324, -40):SetWidth(150)
		UI.Text(f, "Эффект", 10, S.muted, 16, -72); UI.Text(f, "Где", 10, S.muted, 190, -72)
		UI.Text(f, "Цвет рамки", 10, S.muted, 270, -72)
		f.empty = UI.Text(f, "Пока пусто.", 11, S.muted, 16, -94)
		f.rows = {}
		for i = 1, MAX_LIST do
			local r = CreateFrame("Frame", nil, f)
			r:SetSize(464, 24); r:SetPoint("TOPLEFT", 8, -86 - (i - 1) * 26)
			r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 8, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			r.name = UI.Text(r, "", 11, S.text, 34, -6); r.name:SetWidth(150); r.name:SetHeight(12)
			r.kind = UI.Button(r, "", 76, 22); r.kind:SetPoint("LEFT", 182, 0)
			r.kind:SetScript("OnClick", function() local x = Cfg().list[i]; x.kind = NEXT[x.kind] or "debuff"; Refresh(); SP:ApplyAll() end)
			r.sw = UI.Swatch(r, "", function() return (Cfg().list[i] or {}).color or DEFAULT_COLOR end,
				function(c) local x = Cfg().list[i]; if x then x.color = c; SP:ApplyAll() end end, 30)
			r.sw:SetPoint("LEFT", 266, 0)
			r.tint = UI.Button(r, "", 92, 22); r.tint:SetPoint("LEFT", 304, 0)
			r.tint:SetScript("OnClick", function() local x = Cfg().list[i]; x.tint = not x.tint; Refresh(); SP:ApplyAll() end)
			local del = UI.Button(r, "x", 24, 22); del:SetPoint("LEFT", 436, 0)
			del:SetScript("OnClick", function() table.remove(Cfg().list, i); Refresh(); SP:ApplyAll() end)
			f.rows[i] = r
		end
	end
	Refresh()
	win:Show(); win:Raise()
end
