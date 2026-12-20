local ADDON, SP = ...
local S = SP.Style
local GetTime = GetTime
local _, CLASS = UnitClass("player")

local row = CreateFrame("Frame", "SirusBarsResourceRow", UIParent)
row:SetSize(10, 10); row:Hide()
SP.ResourceRow = row
local pips = {}

local function Pip(i)
	local p = pips[i]
	if p then return p end
	p = CreateFrame("StatusBar", nil, row)
	p:SetStatusBarTexture(S.bar); p:SetMinMaxValues(0, 1)
	p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints(); p.bg:SetTexture(0, 0, 0, 0.6)
	p.bd = CreateFrame("Frame", nil, p)
	p.bd:SetPoint("TOPLEFT", -1, 1); p.bd:SetPoint("BOTTOMRIGHT", 1, -1)
	p.bd:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); p.bd:SetBackdropBorderColor(0, 0, 0, 1)
	pips[i] = p
	return p
end

local RUNE = { { 0.9, 0.15, 0.15 }, { 0.2, 0.8, 0.2 }, { 0.2, 0.6, 1 }, { 0.7, 0.3, 0.9 } }
local COMBO = { 1, 0.85, 0.1 }

local function Anchor(e)
	if e.mode == "screen" then
		if row.parentKey ~= "screen" then row:SetParent(UIParent); row.parentKey = "screen" end
		SP:PlacePos(row, e.scr)
		SP:SetLocked(row, e.locked)
		return true
	end
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target")
	local f = plate and plate.SirusBars
	if not f or not f:IsShown() or f.nameOnly then return false end
	row:SetParent(f); row.parentKey = f
	SP:SetLocked(row, true)
	row:ClearAllPoints()
	row:SetPoint(e.ep, f.bar, e.bp, e.x, e.y)
	return true
end

local function Put(p, n, size, gap)
	if p.ln ~= n or p.ls ~= size or p.lg ~= gap then
		p.ln, p.ls, p.lg = n, size, gap
		p:SetSize(size, size); p:ClearAllPoints(); p:SetPoint("LEFT", row, "LEFT", (n - 1) * (size + gap), 0)
	end
	p:Show()
end
local lastCP, lastGUID = 0, nil
local function ComboSound()
	local cs = SP.db and SP.db.el.res.csnd
	if not cs or cs.snd == "none" or not SP.On("plates") then return end
	local cp = GetComboPoints("player", "target") or 0
	local guid = UnitGUID("target")
	if guid == lastGUID and cp ~= lastCP and cp == cs.count and cp > lastCP then SP.PlaySoundKey(cs.snd) end
	lastCP, lastGUID = cp, guid
end

local function Update()
	ComboSound()
	local e = SP.db and SP.db.el.res
	if not e or not e.on or not SP.On("plates") then row:Hide(); return end
	local size, gap = SP.Clamp(e.size, 5, 30), SP.Clamp(e.gap, 0, 10)
	local n = 0
	local now = GetTime()
	if e.combo then
		local cp = GetComboPoints("player", "target") or 0
		if cp > 0 or CLASS == "ROGUE" or CLASS == "DRUID" then
			for i = 1, 5 do
				n = n + 1
				local p = Pip(n)
				p:SetStatusBarColor(COMBO[1], COMBO[2], COMBO[3])
				p:SetValue(i <= cp and 1 or 0)
				Put(p, n, size, gap)
			end
		end
	end
	if e.runes and CLASS == "DEATHKNIGHT" and GetRuneCooldown then
		for i = 1, 6 do
			n = n + 1
			local p = Pip(n)
			local start, dur, ready = GetRuneCooldown(i)
			local t = (GetRuneType and GetRuneType(i)) or 1
			local c = RUNE[t] or RUNE[1]
			p:SetStatusBarColor(c[1], c[2], c[3])
			if ready or not dur or dur <= 0 then p:SetValue(1)
			else p:SetValue(math.min(1, math.max(0, (now - start) / dur))) end
			Put(p, n, size, gap)
		end
	end
	for i = n + 1, #pips do pips[i]:Hide() end
	if n == 0 or not Anchor(e) then row:Hide(); return end
	row:SetSize(n * size + (n - 1) * gap, size)
	row:Show()
end

local acc = 0
local drv = CreateFrame("Frame")
drv:SetScript("OnUpdate", function(_, el)
	acc = acc + el
	if acc < (CLASS == "DEATHKNIGHT" and 0.1 or 0.3) then return end -- руны перезаряжаются плавно, остальное идёт и по событиям
	acc = 0
	Update()
end)
drv:RegisterEvent("PLAYER_TARGET_CHANGED"); drv:RegisterEvent("UNIT_COMBO_POINTS")
drv:SetScript("OnEvent", function() acc = 1 end)

SP:MakeMovable(row, function() return SP.db.el.res.scr end)
SP:RegisterElement("SirusBarsResourceRow", "SirusBars: ресурсы")
SP:OnApply(Update)
