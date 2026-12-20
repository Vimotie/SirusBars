local ADDON, SP = ...
_G.SirusBars = SP
SP.version = "0.1.0"
SP.active = {}     -- [frame плашки] = true
SP.elements = {}   -- перетаскиваемые элементы (для HUD-редактора)

local format, sub, find, match, gsub, concat = string.format, string.sub, string.find, string.match, string.gsub, table.concat

---------------------------------------------------------------- настройки по умолчанию
SP.defaults = {
	enabled = true,
	bar = { width = 120, height = 10, frame = true, colorMode = "reaction", tapGrey = true, namesOnlyFriendly = true,
		colors = { hostile = { 0.80, 0.15, 0.15 }, neutral = { 0.90, 0.80, 0.20 }, friendly = { 0.20, 0.70, 0.25 }, tapped = { 0.50, 0.50, 0.50 } } },
	threat = { enabled = true, colors = { mine = { 0.20, 0.80, 0.20 }, warn = { 1.00, 0.65, 0.00 }, other = { 0.85, 0.15, 0.15 } } },
	target = { scale = 1.15, border = true, dim = true, otherAlpha = 0.7 },
	-- элементы плашки: ep = точка элемента, bp = точка ХП-бара, x/y = смещение (задаётся перетаскиванием в редакторе)
	el = {
		name   = { on = true,  ep = "BOTTOMLEFT",  bp = "TOPLEFT",  x = 0, y = 3, size = 10, maxw = 100 },
		level  = { on = true,  ep = "BOTTOMRIGHT", bp = "TOPRIGHT", x = 0, y = 3, size = 9 },
		hp     = { on = true,  ep = "CENTER", bp = "CENTER", x = 0, y = 0, size = 9, fmt = "both" },
		raid   = { on = true,  ep = "BOTTOM", bp = "TOP",    x = 0, y = 16, size = 18 },
		auras  = { on = false, ep = "RIGHT", bp = "LEFT", x = -4, y = 0, size = 16, max = 6, gap = 1,
			mine = true, all = false, purge = true, timers = true },
		cast   = { on = true,  ep = "TOPLEFT", bp = "BOTTOMLEFT", x = 0, y = -5, w = 0, h = 10, icon = true, timer = true,
			keyList = "", keySound = false },
		track  = { on = false, ep = "BOTTOM", bp = "TOP", x = 0, y = 38, size = 22, gap = 2, timers = true, tint = true, list = {} },
		elite  = { on = true,  ep = "LEFT", bp = "RIGHT", x = 4, y = 0, size = 16 },
		res    = { on = true,  ep = "BOTTOM", bp = "TOP", x = 0, y = 20, size = 10, gap = 2, combo = true, runes = true,
			mode = "target", locked = true, csnd = { count = 5, snd = "none" }, scr = { point = "CENTER", rel = "CENTER", x = 0, y = -150 } },
	},
	mig = 0,
	mods = { plates = true },
	-- отдельные плашки игрока (заменяют стандартные рамки, включаются в «Общее»)
	unit = {
		free = false,
		player = { on = false, hideOOC = false, width = 220, height = 22, manaHeight = 8, text = "both", classColor = true,
			point = "CENTER", rel = "CENTER", x = 0, y = -130 },
		cast = { on = false, width = 260, height = 18, icon = true, timer = true, point = "CENTER", rel = "CENTER", x = 0, y = -162 },
	},
	grp = {
		enabled = false, -- модуль групповых рамок (по умолчанию выключен)
		-- вид самой групповой рамки (CompactUnitFrame клиента); работает только при frame.on, иначе рамки Blizzard не трогаются
		frame = { on = false, own = true, solo = false, unlock = false, pos = { point = "LEFT", rel = "LEFT", x = 24, y = 40 }, width = 0, height = 0, tex = "off",   -- tex: off | sirus | flat
			name   = { on = true, custom = false, ep = "TOPLEFT",  bp = "TOPLEFT",  x = 4,  y = -3, size = 10, maxw = 0 },
			status = { on = true, custom = false, ep = "BOTTOM",   bp = "BOTTOM",   x = 0,  y = 6,  size = 10 },
			role   = { on = true, custom = false, ep = "TOPRIGHT", bp = "TOPRIGHT", x = -2, y = -2, size = 12 },
			mark   = { on = false, custom = false, ep = "TOP",      bp = "TOP",      x = 0,  y = -2, size = 14 },
			center = { on = false, custom = false, ep = "CENTER",   bp = "CENTER",   x = 0,  y = 0,  size = 18 },
			ready  = { on = false, custom = false, ep = "CENTER",   bp = "CENTER",   x = 0,  y = 0,  size = 18 },
			buffs      = { on = true, custom = false, ep = "BOTTOMRIGHT", bp = "BOTTOMRIGHT", x = -3, y = 3, size = 11, gap = 0 },
			stdDebuffs = { on = true, custom = false, ep = "BOTTOMLEFT",  bp = "BOTTOMLEFT",  x = 3,  y = 3, size = 11, gap = 0 },
			dispel     = { on = true, custom = false, ep = "TOPRIGHT",    bp = "TOPRIGHT",    x = -3, y = -3, size = 11, gap = 0 },
			power   = { on = true },
			hl      = { aggro = true, select = true, borders = true },
		},
		watch = { on = true, size = 18, gap = 2, ep = "LEFT", bp = "LEFT", x = 3, y = 0, list = {} },
		binds = { on = true, size = 10, ep = "BOTTOMLEFT", bp = "BOTTOMLEFT", x = 2, y = 14 },
		debuffs = { on = false, size = 16, max = 5, gap = 1, ep = "BOTTOMLEFT", bp = "TOPLEFT", x = 2, y = 3, mineOnly = false,
			Magic = true, Curse = true, Disease = true, Poison = true, other = false },
		glow  = { on = false, thick = 2, pulse = true },
		tint  = { on = false, alpha = 0.25 },
		aggro = { on = false, ep = "TOPLEFT", bp = "TOPLEFT", x = 3, y = -3, size = 10 },
		mobs  = { on = false, ep = "TOPRIGHT", bp = "TOPRIGHT", x = -3, y = -3, size = 12 },
		colors = { Magic = { 0.20, 0.60, 1.00 }, Curse = { 0.70, 0.25, 0.90 }, Disease = { 0.65, 0.45, 0.15 },
			Poison = { 0.10, 0.80, 0.20 }, other = { 0.85, 0.15, 0.15 } },
	},
	cd = {
		enabled = false, glow = true, grey = true, free = false,
		point = "CENTER", rel = "CENTER", x = 0, y = -260, -- положение всей панели (двигает HUD-менеджер)
		spells = {}, order = {}, auto = true,
		essential = { on = true, combatOnly = false, timer = { on = true, ep = "CENTER", bp = "CENTER", x = 0, y = 0, size = 0 }, count = { on = true, ep = "BOTTOMRIGHT", bp = "BOTTOMRIGHT", x = -1, y = 2, size = 0 }, size = 40, gap = 3, perRow = 6, ox = 0, oy = 0 },
		utility   = { on = true, combatOnly = false, timer = { on = true, ep = "CENTER", bp = "CENTER", x = 0, y = 0, size = 0 }, count = { on = true, ep = "BOTTOMRIGHT", bp = "BOTTOMRIGHT", x = -1, y = 2, size = 0 }, size = 30, gap = 3, perRow = 8, ox = 0, oy = -50 },
		buffs     = { on = false, combatOnly = true, track = {}, alert = { on = false, sound = true, snd = "RaidWarning" }, timer = { on = true, ep = "CENTER", bp = "CENTER", x = 0, y = 0, size = 0 }, count = { on = true, ep = "BOTTOMRIGHT", bp = "BOTTOMRIGHT", x = -1, y = 2, size = 0 }, size = 32, gap = 3, perRow = 8, ox = 0, oy = 52, list = "", target = false },
		bars      = { on = false, combatOnly = true, track = {}, alert = { on = false, sound = true, snd = "RaidWarning" }, name = { on = true, ep = "LEFT", bp = "LEFT", x = 5, y = 0, size = 0 }, time = { on = true, ep = "RIGHT", bp = "RIGHT", x = -5, y = 0, size = 0 }, w = 180, h = 18, gap = 3, ox = 0, oy = -100, list = "" },
	},
}
SP.globalDefaults = {
	minimap = { angle = 215, hide = false },
	editor = { grid = false, snapGrid = true, align = true, gridSize = 5, zoom = 1 },
	seen = { casts = {}, buffs = {}, n = { casts = 0, buffs = 0 } },
	cdSeen = {}, sounds = {}, trackSeen = {},
}

---------------------------------------------------------------- утилиты
local function copyDefaults(src, dst)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			copyDefaults(v, dst[k])
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end
local function deepCopy(t)
	local r = {}
	for k, v in pairs(t) do r[k] = type(v) == "table" and deepCopy(v) or v end
	return r
end
SP.CopyDefaults, SP.DeepCopy = copyDefaults, deepCopy

function SP.Clamp(v, lo, hi)
	if type(v) ~= "number" then return lo end
	if v < lo then return lo elseif v > hi then return hi end
	return v
end

function SP.SetFont(fs, size, flags)
	fs:SetFont(SP.Style.font, size, flags or "OUTLINE")
end

local FALLBACK_CLASS = { DEMONHUNTER = { 0.64, 0.19, 0.79 } }
function SP.ClassColor(token)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c then return c.r, c.g, c.b end
	if C_ClassColor and C_ClassColor.GetClassColor then
		local ok, a, b, cc = pcall(C_ClassColor.GetClassColor, token)
		if ok and a then
			if type(a) == "table" and a.r then return a.r, a.g, a.b end
			if type(a) == "number" and b and cc then return a, b, cc end
		end
	end
	local d = FALLBACK_CLASS[token]
	if d then return d[1], d[2], d[3] end
	return 0.8, 0.8, 0.8
end


---------------------------------------------------------------- привязка элементов плашки
function SP.Horiz(p) if p:find("LEFT") then return "LEFT" elseif p:find("RIGHT") then return "RIGHT" end return "CENTER" end

local function PointXY(r, p)
	local x = p:find("LEFT") and r.l or (p:find("RIGHT") and r.r or (r.l + r.r) / 2)
	local y = p:find("TOP") and r.t or (p:find("BOTTOM") and r.b or (r.t + r.b) / 2)
	return x, y
end
-- по положению элемента (er) относительно бара (br) выбирает пару точек привязки и смещение
function SP.DeriveAnchor(er, br)
	local ecx, ecy = (er.l + er.r) / 2, (er.b + er.t) / 2
	local eh, bh, ev, bv
	if ecx < br.l then eh, bh = "RIGHT", "LEFT"
	elseif ecx > br.r then eh, bh = "LEFT", "RIGHT"
	else
		local third = (br.r - br.l) / 3
		if ecx < br.l + third then eh, bh = "LEFT", "LEFT"
		elseif ecx > br.r - third then eh, bh = "RIGHT", "RIGHT"
		else eh, bh = "CENTER", "CENTER" end
	end
	if ecy > br.t then ev, bv = "BOTTOM", "TOP"
	elseif ecy < br.b then ev, bv = "TOP", "BOTTOM"
	else ev, bv = "CENTER", "CENTER" end
	local function join(v, h)
		if v == "CENTER" and h == "CENTER" then return "CENTER" end
		if v == "CENTER" then return h end
		if h == "CENTER" then return v end
		return v .. h
	end
	local ep, bp = join(ev, eh), join(bv, bh)
	local ex, ey = PointXY(er, ep)
	local bx, by = PointXY(br, bp)
	return ep, bp, ex - bx, ey - by
end

---------------------------------------------------------------- сериализация (импорт/экспорт)
local function ser(v, out, depth)
	local t = type(v)
	if t == "number" then out[#out + 1] = format("%.8g", v)
	elseif t == "boolean" then out[#out + 1] = v and "T" or "F"
	elseif t == "string" then out[#out + 1] = '"' .. (gsub(v, '[\\"]', "\\%0")) .. '"'
	elseif t == "table" then
		if depth > 6 then error("deep") end
		out[#out + 1] = "{"
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in ipairs(keys) do
			ser(k, out, depth + 1); out[#out + 1] = "="; ser(v[k], out, depth + 1); out[#out + 1] = ","
		end
		out[#out + 1] = "}"
	else error("type") end
end

local function skip(s, i) return (find(s, "%S", i)) or (#s + 1) end
local parse
function parse(s, i, depth)
	if depth > 8 then error("deep") end
	i = skip(s, i)
	local c = sub(s, i, i)
	if c == "{" then
		local t = {}
		i = i + 1
		while true do
			i = skip(s, i)
			local ch = sub(s, i, i)
			if ch == "}" then return t, i + 1 end
			if ch == "" then error("eof") end
			local k, v
			k, i = parse(s, i, depth + 1)
			i = skip(s, i)
			if sub(s, i, i) ~= "=" then error("eq") end
			v, i = parse(s, i + 1, depth + 1)
			if type(k) ~= "string" and type(k) ~= "number" then error("key") end
			t[k] = v
			i = skip(s, i)
			if sub(s, i, i) == "," then i = i + 1 end
		end
	elseif c == '"' then
		local buf = {}
		i = i + 1
		while true do
			local ch = sub(s, i, i)
			if ch == "" then error("eof") end
			if ch == "\\" then buf[#buf + 1] = sub(s, i + 1, i + 1); i = i + 2
			elseif ch == '"' then return concat(buf), i + 1
			else buf[#buf + 1] = ch; i = i + 1 end
		end
	elseif c == "T" then return true, i + 1
	elseif c == "F" then return false, i + 1
	else
		local num = match(s, "^-?%d+%.?%d*[eE]?[%+%-]?%d*", i)
		if not num or num == "" then error("bad") end
		local n = tonumber(num)
		if not n then error("num") end
		return n, i + #num
	end
end

function SP.Serialize(t)
	local out = {}
	ser(t, out, 0)
	return concat(out)
end
function SP.Deserialize(s)
	if type(s) ~= "string" or #s > 60000 then return nil, "size" end
	local ok, res, i = pcall(parse, s, 1, 0)
	if not ok then return nil, "parse" end
	if skip(s, i) <= #s then return nil, "tail" end
	if type(res) ~= "table" then return nil, "type" end
	return res
end

-- копия пользовательской таблицы с ограничениями (для пустых по умолчанию таблиц: способности, отслеживаемые баффы)
local function copyLimited(t, depth)
	local out, n = {}, 0
	for k, v in pairs(t) do
		n = n + 1
		if n > 400 then break end
		local tk, tv = type(k), type(v)
		if tk == "string" or tk == "number" then
			if tv == "number" then if v == v and v < 1e6 and v > -1e6 then out[k] = v end
			elseif tv == "boolean" then out[k] = v
			elseif tv == "string" then if #v <= 200 then out[k] = v end
			elseif tv == "table" and depth < 3 then out[k] = copyLimited(v, depth + 1) end
		end
	end
	return out
end

local function sanitize(def, src)
	local out = {}
	for k, dv in pairs(def) do
		local sv = src[k]
		if type(dv) == "table" then
			if next(dv) == nil then out[k] = (type(sv) == "table") and copyLimited(sv, 1) or {}
			else out[k] = sanitize(dv, type(sv) == "table" and sv or {}) end
		elseif type(sv) == type(dv) then
			if type(sv) == "number" and (sv ~= sv or sv > 1e6 or sv < -1e6) then sv = dv end
			if type(sv) == "string" and #sv > 400 then sv = dv end
			out[k] = sv
		else
			out[k] = dv
		end
	end
	return out
end


---------------------------------------------------------------- нижний регистр с кириллицей и словарь «виденного»
local lowerCache, lowerN = {}, 0
function SP.ULower(s)
	if not s then return "" end
	local c = lowerCache[s]
	if c then return c end
	local orig = s
	s = string.lower(s)
	s = gsub(s, "\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)
	s = gsub(s, "\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
	s = gsub(s, "\208\129", "\209\145")
	if lowerN > 1500 then lowerCache, lowerN = {}, 0 end
	lowerCache[orig] = s; lowerN = lowerN + 1
	return s
end

function SP.NoteSeen(kind, name)
	local seen = SP.global and SP.global.seen
	if not seen or not name or seen[kind][name] then return end
	if seen.n[kind] >= 400 then return end
	seen[kind][name] = true
	seen.n[kind] = seen.n[kind] + 1
end

-- подсказки: названия из словаря «виденного» и дополнительного списка extra (массив строк)
function SP.Suggestions(kind, query, extra)
	local q = SP.ULower(query or "")
	if q == "" then return {} end
	local out, seen = {}, {}
	local function add(name)
		if not seen[name] and string.find(SP.ULower(name), q, 1, true) then seen[name] = true; out[#out + 1] = { text = name } end
	end
	if kind and SP.global.seen[kind] then for name in pairs(SP.global.seen[kind]) do add(name) end end
	if extra then for _, name in ipairs(extra) do add(name) end end
	table.sort(out, function(a, b)
		local pa, pb = string.find(SP.ULower(a.text), q, 1, true) == 1, string.find(SP.ULower(b.text), q, 1, true) == 1
		if pa ~= pb then return pa end
		return a.text < b.text
	end)
	for i = #out, 9, -1 do out[i] = nil end
	return out
end

---------------------------------------------------------------- профили
local applyList, profileList = {}, {}
function SP:OnApply(fn) applyList[#applyList + 1] = fn end
function SP:OnProfileChanged(fn) profileList[#profileList + 1] = fn end
SP.RegisterCallback = SP.OnApply -- для других модов: SirusBars:RegisterCallback(fn)

-- одноразовая миграция профиля на 0.11: тихие значения по умолчанию, новые позиции
-- включён ли модуль: plates (плашки, ХП/мана игрока, ресурсы), cd (кулдауны), group (рамки группы)
function SP.On(mod)
	local db = SP.db
	if not db or not db.enabled then return false end
	if mod == "plates" then return db.mods.plates and true or false end
	if mod == "cd" then return db.cd.enabled and true or false end
	if mod == "group" then return db.grp.enabled and true or false end
	return true
end

local function Migrate(db)
	local m = db.mig or 0
	if m < 11 then
		-- 0.11: тихие значения по умолчанию, новые позиции
		local f = db.grp.frame
		f.mark.on, f.center.on, f.ready.on = false, false, false
		db.grp.glow.on, db.grp.tint.on = false, false
		f.own = true
		db.cd.buffs.combatOnly, db.cd.bars.combatOnly = true, true
		local p, c = db.unit.player, db.unit.cast
		if p.x == -260 and p.y == -220 then p.x, p.y = 0, -130 end
		if c.x == 0 and c.y == -190 then c.y = -162 end
		if db.cd.y == -200 then db.cd.y = -260 end
	end
	if m < 14 then db.mods.plates, db.cd.enabled, db.grp.enabled = true, false, false end -- сборка: включены только плашки
	if m < 15 then db.unit.player.on, db.unit.cast.on = false, false end -- плашки ХП/маны и каста игрока по умолчанию выключены
	db.mig = 15
end

function SP:ApplyAll()
	if not self.db then return end
	Migrate(self.db)
	for i = 1, #applyList do
		local ok, err = pcall(applyList[i])
		if not ok then geterrorhandler()(err) end
	end
end

function SP:UseProfile(name, silent)
	local d = self.root
	d.profiles[name] = d.profiles[name] or {}
	copyDefaults(self.defaults, d.profiles[name])
	d.keys[self.charKey] = name
	self.db, self.profileName = d.profiles[name], name
	if not silent then
		self:ApplyAll()
		for i = 1, #profileList do pcall(profileList[i]) end
	end
end

function SP:InitDB()
	if (not SirusBarsDB or not next(SirusBarsDB)) and type(SirusPlaterDB) == "table" and SirusPlaterDB.profiles then
		SirusBarsDB = deepCopy(SirusPlaterDB) -- перенос настроек из прежнего названия SirusPlater
	end
	SirusBarsDB = SirusBarsDB or {}
	local d = SirusBarsDB
	d.profiles, d.keys, d.global = d.profiles or {}, d.keys or {}, d.global or {}
	d.auto, d.backup = d.auto or {}, d.backup or {}
	copyDefaults(self.globalDefaults, d.global)
	self.root, self.global = d, d.global
	self.charKey = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
	self:UseProfile(d.keys[self.charKey] or "Default", true)
end

function SP:ProfileNames()
	local t = {}
	for n in pairs(self.root.profiles) do t[#t + 1] = n end
	table.sort(t)
	return t
end

function SP:NewProfile(name)
	name = match(name or "", "^%s*(.-)%s*$")
	if name == "" or #name > 30 then return false, "Некорректное имя профиля" end
	if self.root.profiles[name] then return false, "Такой профиль уже есть" end
	self.root.profiles[name] = deepCopy(self.db)
	self:UseProfile(name)
	return true
end

function SP:DeleteProfile(name)
	local d = self.root
	if name == "Default" or not d.profiles[name] then return false, "Профиль Default удалить нельзя" end
	d.profiles[name] = nil
	for k, v in pairs(d.keys) do if v == name then d.keys[k] = "Default" end end
	for k, v in pairs(d.auto) do if v == name then d.auto[k] = nil end end
	for k, v in pairs(d.backup) do if v == name then d.backup[k] = nil end end
	self:UseProfile(d.keys[self.charKey] or "Default")
	return true
end

function SP:ResetProfile()
	local d = self.root
	d.profiles[self.profileName] = {}
	self:UseProfile(self.profileName)
end

function SP:ExportProfile()
	return "SP1:" .. self.Serialize(self.db)
end

function SP:ImportProfile(str)
	str = match(str or "", "^%s*(.-)%s*$")
	if sub(str, 1, 4) ~= "SP1:" then return false, "Строка не похожа на профиль SirusBars" end
	local t, err = self.Deserialize(sub(str, 5))
	if not t then return false, "Не удалось прочитать профиль (" .. tostring(err) .. ")" end
	local clean = sanitize(self.defaults, t)
	local n, name = 1, "Импорт"
	while self.root.profiles[name] do n = n + 1; name = "Импорт " .. n end
	self.root.profiles[name] = clean
	self:UseProfile(name)
	return true, name
end


---------------------------------------------------------------- автопрофили по месту (как пресеты в SirusMeter)
function SP:CurrentContext()
	local _, itype = IsInInstance()
	if itype == "party" or itype == "raid" or itype == "pvp" or itype == "arena" then return itype end
	return "world"
end

function SP:AutoProfile()
	if not self.root then return end
	local d = self.root
	local ctx = self:CurrentContext()
	local target = d.auto[ctx]
	if target and d.profiles[target] then
		if self.profileName ~= target then
			if ctx ~= "world" and not d.backup[self.charKey] then d.backup[self.charKey] = self.profileName end
			self:UseProfile(target)
		end
	elseif ctx == "world" then
		local back = d.backup[self.charKey]
		d.backup[self.charKey] = nil
		if back and d.profiles[back] and back ~= self.profileName then self:UseProfile(back) end
	end
	if ctx == "world" and d.auto.world then d.backup[self.charKey] = nil end
end

---------------------------------------------------------------- перетаскиваемые элементы
function SP:MakeMovable(frame, getPos)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) if not self.SPlocked then self:StartMoving() end end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p = getPos()
		local pt, _, rel, x, y = self:GetPoint()
		p.point, p.rel, p.x, p.y = pt, rel, x, y
	end)
end
function SP:SetLocked(frame, locked)
	frame.SPlocked = locked
	frame:EnableMouse(not locked)
end
function SP:PlacePos(frame, p)
	frame:ClearAllPoints()
	frame:SetPoint(p.point or "CENTER", UIParent, p.rel or p.point or "CENTER", p.x or 0, p.y or 0)
end

-- Реестр элементов: другие моды (HUD-редактор) читают SirusBars.elements
function SP:RegisterElement(name, label)
	self.elements[#self.elements + 1] = { name = name, label = label }
	local hem = _G.HEM or _G.HUDEditMode
	if type(hem) == "table" and type(hem.AddExtra) == "function" then
		pcall(hem.AddExtra, hem, name, label, true) -- [?] сигнатура из HUDEditMode 3.8.2, проверить в клиенте
	end
end

---------------------------------------------------------------- события
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg == ADDON then
		SP:InitDB()
	elseif event == "PLAYER_LOGIN" then
		SP:ApplyAll()
	elseif event == "PLAYER_ENTERING_WORLD" then
		if SP.db then SP:AutoProfile() end
	end
end)

SLASH_SIRUSBARS1 = "/sbars"
SlashCmdList["SIRUSBARS"] = function(msg)
	if msg == "cd" and SP.CD then SP.CD.Report() elseif msg == "scan" and SP.Scan then SP.Scan() elseif msg == "dump" and SP.Dump then SP.Dump() else
		if SP.ToggleOptions then SP.ToggleOptions() end
	end
end
