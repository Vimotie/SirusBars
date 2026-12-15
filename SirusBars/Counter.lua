local ADDON, SP = ...
local S = SP.Style

local fr = CreateFrame("Frame", "SirusBarsMobCounter", UIParent)
fr:SetSize(130, 26); fr:Hide()
SP.UI.MetalPanel(fr, 10, 0.9)
fr.text = fr:CreateFontString(nil, "OVERLAY")
fr.text:SetFont(S.font, 11); fr.text:SetShadowColor(0, 0, 0, 1); fr.text:SetShadowOffset(1, -1); fr.text:SetPoint("CENTER")
SP.Counter = fr

local function Count()
	local n = 0
	for f in pairs(SP.active) do
		local u = f.unit
		if u and f:IsShown() and UnitCanAttack("player", u) and not UnitIsDead(u) then
			local t = u .. "target"
			local onMe = UnitExists(t) and UnitIsUnit(t, "player")
			if not onMe then
				local st = UnitThreatSituation("player", u)
				onMe = st == 3
			end
			if onMe then n = n + 1 end
		end
	end
	return n
end

local acc = 0
fr:SetScript("OnUpdate", function(self, el)
	acc = acc + el
	if acc < 0.2 then return end
	acc = 0
	local n = Count()
	self.text:SetText("Мобов на мне: " .. n)
	local c = n == 0 and S.muted or (n < 3 and S.warn or S.bad)
	self.text:SetTextColor(c[1], c[2], c[3])
	if SP.db.counter.hideZero and n == 0 and self.SPlocked then self:SetAlpha(0) else self:SetAlpha(1) end
end)

SP:MakeMovable(fr, function() return SP.db.counter end)
SP:RegisterElement("SirusBarsMobCounter", "SirusBars: счётчик мобов на мне")
SP:OnApply(function()
	local db = SP.db.counter
	if db.enabled and SP.db.enabled then
		SP:PlacePos(fr, db); SP:SetLocked(fr, db.locked); fr:Show()
	else
		fr:Hide()
	end
end)
