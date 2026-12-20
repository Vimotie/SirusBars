-- Общий холст для визуальных редакторов: превью, перетаскивание, сетка, привязка к сетке, выравнивание по соседям.
local ADDON, SP = ...
local S, UI = SP.Style, SP.UI
local floor = math.floor
local Canvas = {}
SP.Canvas = Canvas

local function RectOf(f) return { l = f:GetLeft(), r = f:GetRight(), b = f:GetBottom(), t = f:GetTop() } end
Canvas.RectOf = RectOf

-- w, h: размер холста; opts.hint: подсказка; opts.onChanged(): вызывается после любого изменения (перетаскивание, переключатели)
-- масштаб превью колёсиком мыши (общий для всех редакторов); onChange() — перерисовать
function Canvas.Zoom(key) return (SP.global and SP.global.editor[key or "zoom"]) or 1 end
function Canvas.Wheel(frame, onChange, key, maxv)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta)
		local z = Canvas.Zoom(key) * (delta > 0 and 1.15 or 1 / 1.15)
		local mx = type(maxv) == "function" and maxv() or maxv or 2
		SP.global.editor[key or "zoom"] = math.max(0.4, math.min(mx, floor(z * 100 + 0.5) / 100))
		if onChange then onChange() end
	end)
end

-- уголок для изменения размера: тянем — меняются размеры target. zoomFn() — текущий масштаб превью,
-- getSize() -> w, h (реальные пиксели), setSize(w, h)
function Canvas.AttachGrip(parent, target, zoomFn, getSize, setSize)
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(14, 14); g:EnableMouse(true); g:SetFrameLevel(parent:GetFrameLevel() + 30)
	g.tex = g:CreateTexture(nil, "OVERLAY"); g.tex:SetAllPoints(); g.tex:SetTexture(S.tex .. "grip")
	g:SetPoint("CENTER", target, "BOTTOMRIGHT", 0, 0)
	g:SetScript("OnEnter", function(self) self.tex:SetVertexColor(1, 1, 0.6) end)
	g:SetScript("OnLeave", function(self) self.tex:SetVertexColor(1, 1, 1) end)
	g:SetScript("OnMouseDown", function(self)
		self.sx, self.sy = GetCursorPosition()
		self.w0, self.h0 = getSize()
		self.acc = 0
		self:SetScript("OnUpdate", function(me, el)
			me.acc = me.acc + el
			if me.acc < 0.04 then return end
			me.acc = 0
			local x, y = GetCursorPosition()
			local s = me:GetEffectiveScale()
			local z = zoomFn()
			setSize(floor(me.w0 + (x - me.sx) / s / z + 0.5), floor(me.h0 + (me.sy - y) / s / z + 0.5))
		end)
	end)
	g:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	return g
end

function Canvas.New(page, w, h, opts)
	opts = opts or {}
	local c = { w = w, h = h, els = {}, cx = w / 2, cy = h / 2 }
	local P = CreateFrame("Frame", nil, page)
	P:SetSize(w, h); P:SetPoint("TOPLEFT", 0, 0)
	c.P = P
	P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetTexture(0.04, 0.05, 0.06, 0.9)
	local ring = CreateFrame("Frame", nil, P)
	ring:SetAllPoints(); ring:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); ring:SetBackdropBorderColor(0.4, 0.37, 0.32, 1)
	local hint = UI.Text(P, opts.hint or "Тяните элементы мышью", 10, S.muted, 8, -8); hint:SetWidth(math.max(120, w - 440)); hint:SetHeight(24); hint:SetJustifyH("LEFT"); hint:SetJustifyV("TOP")
	c.note = UI.Text(P, "", 10, S.muted, 8, -(h - 30))
	c.zoomText = UI.Text(P, "", 10, S.muted, w - 180, -(h - 16), "RIGHT"); c.zoomText:SetWidth(172)
	Canvas.Wheel(P, function() if opts.onZoom then opts.onZoom() end end, opts.zoomKey, opts.maxZoom)
	c.note:SetWidth(w - 16)

	c.guideV = P:CreateTexture(nil, "OVERLAY"); c.guideV:SetTexture(S.flat); c.guideV:SetVertexColor(0.3, 0.9, 1, 0.9); c.guideV:Hide()
	c.guideH = P:CreateTexture(nil, "OVERLAY"); c.guideH:SetTexture(S.flat); c.guideH:SetVertexColor(0.3, 0.9, 1, 0.9); c.guideH:Hide()
	c.lines = {}

	local function changed() if opts.onChanged then opts.onChanged() end end
	local ed = function() return SP.global.editor end
	c.checks = {}
	local function chk(label, key, x, wd)
		local k = UI.Check(P, label, wd, function(v) ed()[key] = v; c:DrawGrid(); changed() end)
		k:SetPoint("TOPLEFT", x, -3)
		c.checks[#c.checks + 1] = function() k:SetChecked(ed()[key]) end
	end
	chk("Сетка", "grid", w - 425, 66); chk("К сетке", "snapGrid", w - 355, 76); chk("Выравнивание", "align", w - 275, 116)
	local step = UI.Button(P, "", 90, 22); step:SetPoint("TOPLEFT", w - 150, -3)
	local steps = { 4, 5, 8, 10 }
	local function refreshStep() step:SetText("Шаг: " .. ed().gridSize) end
	step:SetScript("OnClick", function()
		local idx = 1
		for i, v in ipairs(steps) do if v == ed().gridSize then idx = i end end
		ed().gridSize = steps[idx % #steps + 1]; refreshStep(); c:DrawGrid(); changed()
	end)
	c.checks[#c.checks + 1] = refreshStep

	-- стрелки: сдвиг выбранного элемента (Shift — шаг ×10)
	do
		local lvl = P:GetFrameLevel() + 40
		UI.Text(P, "Сдвиг (Shift ×10):", 9, S.muted, w - 250, -(h - 47))
		local function arrow(label, dx, dy, x, y)
			local b = UI.Button(P, label, 24, 20); b:SetPoint("TOPLEFT", x, y); b:SetFrameLevel(lvl)
			b:SetScript("OnClick", function() c:Nudge(dx, dy) end)
		end
		arrow("<", -1, 0, w - 150, -(h - 52)); arrow("^", 0, 1, w - 124, -(h - 52)); arrow("v", 0, -1, w - 98, -(h - 52)); arrow(">", 1, 0, w - 72, -(h - 52))
	end

	function c:RefreshChecks()
		for _, fn in ipairs(self.checks) do fn() end
		self.zoomText:SetText("Колесо мыши: масштаб ×" .. string.format("%.2f", Canvas.Zoom(opts.zoomKey)))
	end

	-- выравнивание по другим элементам и/или сетке
	function c:Snap(key, rect)
		local e = ed()
		local dx, dy, gx, gy = 0, 0, nil, nil
		local mx = { rect.l, (rect.l + rect.r) / 2, rect.r }
		local my = { rect.b, (rect.b + rect.t) / 2, rect.t }
		if e.align then
			local bx, by
			for k, f in pairs(self.els) do
				if k ~= key and f:IsShown() then
					local o = RectOf(f)
					local ox = { o.l, (o.l + o.r) / 2, o.r }
					local oy = { o.b, (o.b + o.t) / 2, o.t }
					for i = 1, 3 do for j = 1, 3 do
						local d = ox[j] - mx[i]
						if math.abs(d) < 5 and (not bx or math.abs(d) < math.abs(bx)) then bx, gx = d, ox[j] end
						d = oy[j] - my[i]
						if math.abs(d) < 5 and (not by or math.abs(d) < math.abs(by)) then by, gy = d, oy[j] end
					end end
				end
			end
			dx, dy = bx or 0, by or 0
		end
		if e.snapGrid then
			local g = e.gridSize * (self.zoom or 1)
			local ccx, ccy = P:GetLeft() + self.cx, P:GetTop() - self.cy
			if not gx then
				local best
				for i = 1, 3 do local rel = mx[i] - ccx; local d = floor(rel / g + 0.5) * g - rel; if not best or math.abs(d) < math.abs(best) then best = d end end
				dx = best or 0
			end
			if not gy then
				local best
				for i = 1, 3 do local rel = my[i] - ccy; local d = floor(rel / g + 0.5) * g - rel; if not best or math.abs(d) < math.abs(best) then best = d end end
				dy = best or 0
			end
		end
		return { l = rect.l + dx, r = rect.r + dx, b = rect.b + dy, t = rect.t + dy }, gx, gy
	end

	function c:ShowGuides(gx, gy)
		local pl, pb = P:GetLeft(), P:GetBottom()
		local v, hh = self.guideV, self.guideH
		if gx then
			v:ClearAllPoints(); v:SetPoint("TOPLEFT", P, "TOPLEFT", gx - pl, 0); v:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", gx - pl, 0); v:SetWidth(1); v:Show()
		else v:Hide() end
		if gy then
			hh:ClearAllPoints(); hh:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 0, gy - pb); hh:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", 0, gy - pb); hh:SetHeight(1); hh:Show()
		else hh:Hide() end
	end

	function c:DrawGrid()
		local e = ed()
		local n = 0
		if e.grid then
			local g = e.gridSize * (self.zoom or 1)
			local function line(vertical, pos, center)
				n = n + 1
				local t = self.lines[n]
				if not t then t = P:CreateTexture(nil, "BORDER"); t:SetTexture(S.flat); self.lines[n] = t end
				t:ClearAllPoints()
				if vertical then t:SetPoint("TOPLEFT", P, "TOPLEFT", pos, 0); t:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", pos, 0); t:SetWidth(1)
				else t:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -pos); t:SetPoint("TOPRIGHT", P, "TOPRIGHT", 0, -pos); t:SetHeight(1) end
				if center then t:SetVertexColor(1, 0.82, 0.2, 0.30) else t:SetVertexColor(1, 1, 1, 0.08) end
				t:Show()
			end
			if g >= 3 then
				for k = -floor(self.cx / g), floor((w - self.cx) / g) do line(true, self.cx + k * g, k == 0) end
				for k = -floor(self.cy / g), floor((h - self.cy) / g) do line(false, self.cy + k * g, k == 0) end
			end
		end
		for i = n + 1, #self.lines do self.lines[i]:Hide() end
	end

	-- элементы под курсором сверху вниз (порядок создания: позже созданный лежит выше)
	local function Under()
		local cx, cy = GetCursorPosition()
		local list = {}
		for _, f in pairs(c.els) do
			if f:IsShown() then
				local s = f:GetEffectiveScale()
				local x, y = cx / s, cy / s
				local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
				if l and x >= l and x <= r and y >= b and y <= t then list[#list + 1] = f end
			end
		end
		table.sort(list, function(a, b) return a.order > b.order end)
		return list
	end

	local function Drive()
		local p = c.pend
		if not p then return end
		local x, y = GetCursorPosition()
		local f = p.f
		if not p.started then
			if math.abs(x - p.sx) + math.abs(y - p.sy) < 6 then return end
			p.started = true
			local s = f:GetEffectiveScale()
			f.ox, f.oy = f:GetLeft() - p.sx / s, f:GetBottom() - p.sy / s
			f.w, f.h = f:GetWidth(), f:GetHeight()
		end
		local s2 = f:GetEffectiveScale()
		local l, b = x / s2 + f.ox, y / s2 + f.oy
		local r, gx, gy = c:Snap(f.key, { l = l, r = l + f.w, b = b, t = b + f.h })
		f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r.l, r.b)
		c:ShowGuides(gx, gy)
	end

	-- нажатие: берём выбранный элемент, если он под курсором (даже если сверху другой), иначе самый верхний;
	-- короткий клик по уже выбранному выбирает следующий слой ниже, движение мыши тянет элемент
	function c:Down(f0)
		local list = Under()
		local pick, cycle = list[1] or f0, false
		if self.selected then
			for _, g in ipairs(list) do if g.key == self.selected then pick = g; cycle = #list > 1; break end end
		end
		local x, y = GetCursorPosition()
		self.pend = { f = pick, sx = x, sy = y, cycle = cycle, list = list }
		if pick.key ~= self.selected and pick.onSelect then pick.onSelect(pick.key) end
		P:SetScript("OnUpdate", Drive)
	end

	function c:Up()
		local p = self.pend
		if not p then return end
		self.pend = nil
		P:SetScript("OnUpdate", nil)
		if p.started then
			self.guideV:Hide(); self.guideH:Hide()
			if p.f.onDrop then p.f.onDrop(p.f, RectOf(p.f), p.f.key) end
			changed()
		elseif p.cycle then
			for i, g in ipairs(p.list) do
				if g == p.f then
					local nx = p.list[i % #p.list + 1]
					if nx.onSelect then nx.onSelect(nx.key) end
					break
				end
			end
		end
	end

	-- сдвиг выбранного элемента на dx, dy реальных пикселей (Shift — ×10)
	function c:Nudge(dx, dy)
		local f = self.selected and self.els[self.selected]
		if not f or not f:IsShown() then return end
		local m = (IsShiftKeyDown() and 10 or 1) * (self.zoom or 1)
		f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", f:GetLeft() + dx * m, f:GetBottom() + dy * m)
		if f.onDrop then f.onDrop(f, RectOf(f), f.key) end
		changed()
	end

	-- перетаскиваемый элемент. onSelect(key); onDrop(frame, rect, key) вызывается при отпускании
	c.nextOrder = 0
	function c:Element(key, onSelect, onDrop)
		local f = CreateFrame("Frame", nil, P)
		f:SetSize(20, 20); f:SetFrameLevel(P:GetFrameLevel() + 30)
		f:SetMovable(true); f:EnableMouse(true)
		Canvas.Wheel(f, function() if opts.onZoom then opts.onZoom() end end, opts.zoomKey, opts.maxZoom)
		f.sel = CreateFrame("Frame", nil, f)
		f.sel:SetPoint("TOPLEFT", -2, 2); f.sel:SetPoint("BOTTOMRIGHT", 2, -2)
		f.sel:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); f.sel:SetBackdropBorderColor(S.gold[1], S.gold[2], S.gold[3], 1); f.sel:Hide()
		self.nextOrder = self.nextOrder + 1
		f.key, f.order, f.onSelect, f.onDrop = key, self.nextOrder, onSelect, onDrop
		f:SetScript("OnMouseDown", function(self2, btn) if btn == "LeftButton" then c:Down(self2) end end)
		f:SetScript("OnMouseUp", function() c:Up() end)
		self.els[key] = f
		return f
	end

	function c:Highlight(key)
		self.selected = key
		for k, f in pairs(self.els) do if f.sel then if k == key then f.sel:Show() else f.sel:Hide() end end end
	end
	return c
end
