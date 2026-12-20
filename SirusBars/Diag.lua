-- /sbars scan: записывает в SavedVariables (SirusBars.lua → global.scan) всё, что показывает ХП/ману игрока, и состояние кулдаунов.
local ADDON, SP = ...

local function Chain(o)
	local t, n = {}, 0
	while o and n < 8 do
		t[#t + 1] = (o.GetName and o:GetName()) or (o.GetObjectType and o:GetObjectType()) or "?"
		o = o.GetParent and o:GetParent() or nil
		n = n + 1
	end
	return table.concat(t, " < ")
end

local function Rec(o, kind, extra)
	local ok, r = pcall(function()
		return { kind = kind, name = o.GetName and o:GetName() or "(без имени)", path = Chain(o), alpha = o.GetAlpha and o:GetAlpha() or -1,
			shown = o.IsShown and o:IsShown() and true or false, vis = o.IsVisible and o:IsVisible() and true or false,
			w = o.GetWidth and floor(o:GetWidth() or 0) or 0, h = o.GetHeight and floor(o:GetHeight() or 0) or 0, extra = extra }
	end)
	return ok and r or nil
end

function SP.Scan()
	local out = { time = date("%Y-%m-%d %H:%M:%S"), version = SP.version, bars = {}, texts = {}, cd = SP.CD and SP.CD.Debug and SP.CD.Debug() or "нет CD.Debug" }
	local hpm, pm, hp, p = UnitHealthMax("player"), UnitPowerMax("player"), UnitHealth("player"), UnitPower("player")
	local pat = { tostring(hp), tostring(p), tostring(hpm), tostring(pm), math.floor(hp * 100 / math.max(1, hpm) + 0.5) .. "%" }
	local f = EnumerateFrames()
	local n = 0
	while f and n < 20000 do
		n = n + 1
		local okT, ty = pcall(f.GetObjectType, f)
		if okT and ty == "StatusBar" then
			local okM, mn, mx = pcall(f.GetMinMaxValues, f)
			if okM and (mx == hpm or mx == pm or f.unit == "player" or (f.GetName and (f:GetName() or ""):find("Player"))) and f:IsVisible() and #out.bars < 60 then
				out.bars[#out.bars + 1] = Rec(f, "StatusBar", "min=" .. tostring(mn) .. " max=" .. tostring(mx) .. " val=" .. tostring(f.GetValue and f:GetValue()))
			end
		end
		if okT and f.GetRegions and f:IsVisible() and #out.texts < 60 then
			for _, r in ipairs({ f:GetRegions() }) do
				if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() then
					local t = r:GetText()
					if t and t ~= "" then
						for _, s in ipairs(pat) do
							if t:find(s, 1, true) and #t < 24 then out.texts[#out.texts + 1] = Rec(r, "FontString", t); break end
						end
					end
				end
			end
		end
		f = EnumerateFrames(f)
	end
	SP.global.scan = out
	print("|cffffd100SirusBars|r: скан записан (полос: " .. #out.bars .. ", текстов: " .. #out.texts .. "). Сделайте /reload и пришлите файл WTF\\...\\SavedVariables\\SirusBars.lua")
end
