-- Элементы интерфейса в стиле SirusMeter (адаптировано из его UI.lua)
local ADDON, SP = ...
local S = SP.Style
local TEX = S.tex
local floor, max, min = math.floor, math.max, math.min
local UI = {}
SP.UI = UI

-- 9-slice из текстуры 64x64 с углами по 16 px
function UI.Slice(frame, layer, file, R)
	local o = { t = {} }
	local function mk(l, r, t, b)
		local x = frame:CreateTexture(nil, layer)
		x:SetTexture(TEX .. file)
		x:SetTexCoord(l, r, t, b)
		o.t[#o.t + 1] = x
		return x
	end
	o.TL = mk(0, .25, 0, .25);   o.TR = mk(.75, 1, 0, .25)
	o.BL = mk(0, .25, .75, 1);   o.BR = mk(.75, 1, .75, 1)
	o.T = mk(.25, .75, 0, .25);  o.B = mk(.25, .75, .75, 1)
	o.L = mk(0, .25, .25, .75);  o.Rt = mk(.75, 1, .25, .75)
	o.C = mk(.25, .75, .25, .75)
	function o:Layout(r, inset)
		inset = inset or 0
		self.TL:ClearAllPoints(); self.TL:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset); self.TL:SetSize(r, r)
		self.TR:ClearAllPoints(); self.TR:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset); self.TR:SetSize(r, r)
		self.BL:ClearAllPoints(); self.BL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset); self.BL:SetSize(r, r)
		self.BR:ClearAllPoints(); self.BR:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset); self.BR:SetSize(r, r)
		self.T:ClearAllPoints(); self.T:SetPoint("TOPLEFT", self.TL, "TOPRIGHT"); self.T:SetPoint("BOTTOMRIGHT", self.TR, "BOTTOMLEFT")
		self.B:ClearAllPoints(); self.B:SetPoint("TOPLEFT", self.BL, "TOPRIGHT"); self.B:SetPoint("BOTTOMRIGHT", self.BR, "BOTTOMLEFT")
		self.L:ClearAllPoints(); self.L:SetPoint("TOPLEFT", self.TL, "BOTTOMLEFT"); self.L:SetPoint("BOTTOMRIGHT", self.BL, "TOPRIGHT")
		self.Rt:ClearAllPoints(); self.Rt:SetPoint("TOPLEFT", self.TR, "BOTTOMLEFT"); self.Rt:SetPoint("BOTTOMRIGHT", self.BR, "TOPRIGHT")
		self.C:ClearAllPoints(); self.C:SetPoint("TOPLEFT", self.TL, "BOTTOMRIGHT"); self.C:SetPoint("BOTTOMRIGHT", self.BR, "TOPLEFT")
	end
	function o:Color(r, g, b, a) for _, x in ipairs(self.t) do x:SetVertexColor(r, g, b, a or 1) end end
	function o:Show(on) for _, x in ipairs(self.t) do if on then x:Show() else x:Hide() end end end
	o:Layout(R)
	return o
end

local function Round(frame, R, fillFile, ringFile)
	local rnd = { R = R }
	rnd.fill = UI.Slice(frame, "BACKGROUND", fillFile, R)
	rnd.ring = UI.Slice(frame, "BORDER", ringFile, R)
	function rnd:Fill(r, g, b, a) self.fill:Color(r, g, b, a) end
	function rnd:Ring(r, g, b, a) self.ring:Color(r, g, b, a) end
	frame.rnd = rnd
	return rnd
end

-- рамка из 8 частей (текстура 128x128: угол 40, ребро 48)
function UI.Frame9(frame, layer, file, C)
	local a, b = 40 / 128, 88 / 128
	local function mk(l, r, t, bt)
		local x = frame:CreateTexture(nil, layer)
		x:SetTexture(TEX .. file); x:SetTexCoord(l, r, t, bt)
		return x
	end
	local TL, TR, BL, BR = mk(0, a, 0, a), mk(b, 1, 0, a), mk(0, a, b, 1), mk(b, 1, b, 1)
	local T, B, Lf, Rt = mk(a, b, 0, a), mk(a, b, b, 1), mk(0, a, a, b), mk(b, 1, a, b)
	TL:SetPoint("TOPLEFT"); TL:SetSize(C, C)
	TR:SetPoint("TOPRIGHT"); TR:SetSize(C, C)
	BL:SetPoint("BOTTOMLEFT"); BL:SetSize(C, C)
	BR:SetPoint("BOTTOMRIGHT"); BR:SetSize(C, C)
	T:SetPoint("TOPLEFT", TL, "TOPRIGHT"); T:SetPoint("BOTTOMRIGHT", TR, "BOTTOMLEFT")
	B:SetPoint("TOPLEFT", BL, "TOPRIGHT"); B:SetPoint("BOTTOMRIGHT", BR, "BOTTOMLEFT")
	Lf:SetPoint("TOPLEFT", TL, "BOTTOMLEFT"); Lf:SetPoint("BOTTOMRIGHT", BL, "TOPRIGHT")
	Rt:SetPoint("TOPLEFT", TR, "BOTTOMLEFT"); Rt:SetPoint("BOTTOMRIGHT", BR, "TOPRIGHT")
end

-- металлическая панель: рамка + заливка
function UI.MetalPanel(frame, C, alpha)
	C = C or 18
	local inset = floor(C * 0.3)
	local fill = frame:CreateTexture(nil, "BACKGROUND")
	fill:SetTexture(TEX .. "metal")
	fill:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
	fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
	UI.Frame9(frame, "BORDER", "body", C)
	fill:SetVertexColor(0.3, 0.3, 0.3, alpha or 0.97)
	frame.metalFill = fill
end

function UI.Text(parent, text, size, col, x, y, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(S.font, size or 11)
	col = col or S.text
	fs:SetTextColor(col[1], col[2], col[3])
	fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
	fs:SetJustifyH(justify or "LEFT")
	fs:SetPoint("TOPLEFT", x or 0, y or 0)
	fs:SetText(text or "")
	return fs
end

function UI.RoundButton(parent, file, size, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(TEX .. file)
	b.hi = b:CreateTexture(nil, "OVERLAY"); b.hi:SetAllPoints(); b.hi:SetTexture(TEX .. "btn-hi")
	b.hi:SetBlendMode("ADD"); b.hi:SetVertexColor(1, 0.82, 0.25); b.hi:Hide()
	b:SetScript("OnEnter", function(self)
		self.hi:Show()
		if tip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(tip, 1, 1, 1); GameTooltip:Show() end
	end)
	b:SetScript("OnLeave", function(self) self.hi:Hide(); self.icon:SetVertexColor(1, 1, 1); GameTooltip:Hide() end)
	b:SetScript("OnMouseDown", function(self) self.icon:SetVertexColor(0.65, 0.65, 0.65) end)
	b:SetScript("OnMouseUp", function(self) self.icon:SetVertexColor(1, 1, 1) end)
	return b
end

-- заголовок окна (золотой текст, кнопка закрытия)
function UI.Header(frame, title, onClose)
	local H = 32
	local hdr = CreateFrame("Frame", nil, frame)
	hdr:SetPoint("TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", 0, 0); hdr:SetHeight(H)
	hdr:SetFrameLevel(frame:GetFrameLevel() + 3)
	local k, vmax = H / 109, 109 / 128
	local capL = hdr:CreateTexture(nil, "BACKGROUND")
	capL:SetTexture(TEX .. "hdr"); capL:SetTexCoord(0, 29 / 128, 0, vmax); capL:SetPoint("TOPLEFT"); capL:SetSize(29 * k, H)
	local capR = hdr:CreateTexture(nil, "BACKGROUND")
	capR:SetTexture(TEX .. "hdr"); capR:SetTexCoord(58 / 128, 81 / 128, 0, vmax); capR:SetPoint("TOPRIGHT"); capR:SetSize(23 * k, H)
	local mid = hdr:CreateTexture(nil, "BACKGROUND")
	mid:SetTexture(TEX .. "hdr"); mid:SetTexCoord(29 / 128, 58 / 128, 0, vmax)
	mid:SetPoint("TOPLEFT", capL, "TOPRIGHT"); mid:SetPoint("BOTTOMRIGHT", capR, "BOTTOMLEFT")
	local t = hdr:CreateFontString(nil, "OVERLAY")
	t:SetFont(S.font, 14); t:SetTextColor(S.gold[1], S.gold[2], S.gold[3])
	t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1)
	t:SetPoint("LEFT", 12, 0); t:SetText(title)
	if onClose then
		local c = UI.RoundButton(hdr, "btn-minus", 22)
		c:SetPoint("RIGHT", -7, 0); c:SetScript("OnClick", onClose)
	end
	return hdr, t
end

-- кнопка в стиле макета (тёмная, светлая рамка, золото при наведении)
function UI.Button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h or 22)
	local rnd = Round(b, 5, "rnd-grad", "rnd-ring")
	b.fillC, b.ringC = S.btnFill, S.ringGray
	rnd:Fill(unpack(b.fillC)); rnd:Ring(unpack(b.ringC))
	b.text = b:CreateFontString(nil, "OVERLAY")
	b.text:SetFont(S.font, 11); b.text:SetPoint("CENTER", 0, 0)
	b.text:SetTextColor(S.text[1], S.text[2], S.text[3])
	b.text:SetShadowColor(0, 0, 0, 1); b.text:SetShadowOffset(1, -1)
	b.text:SetText(text or "")
	b.text:SetWidth(w - 8)
	function b:SetText(t) self.text:SetText(t) end
	function b:SetSelected(on)
		self.selected = on
		if on then rnd:Ring(S.ringHi[1], S.ringHi[2], S.ringHi[3], 1); self.text:SetTextColor(S.gold[1], S.gold[2], S.gold[3])
		else rnd:Ring(unpack(self.ringC)); self.text:SetTextColor(S.text[1], S.text[2], S.text[3]) end
	end
	b:SetScript("OnEnter", function(self) rnd:Ring(S.ringHi[1], S.ringHi[2], S.ringHi[3], 1) end)
	b:SetScript("OnLeave", function(self) self:SetSelected(self.selected) end)
	b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 1, -1) end)
	b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER", 0, 0) end)
	return b
end

-- серебряная скошенная рамка вокруг бара (bevel.tga). T = толщина рамки в пикселях (целое): рамка стоит снаружи полосы
-- и точно совпадает с краем полосы, поэтому при любом размере бара ХП вписывается ровно.
function UI.Bevel(parent, T)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints(parent)
	f:SetFrameLevel(parent:GetFrameLevel() + 3)
	local o = { frame = f }
	o.slice = UI.Slice(f, "OVERLAY", "bevel", 8)
	function o:Set(t)
		t = math.max(1, floor(t + 0.5))
		o.outset = t
		o.slice:Layout(2 * t, -t)
	end
	function o:Color(r, g, b, a) self.slice:Color(r, g, b, a) end
	function o:Show(on) if on then f:Show() else f:Hide() end end
	o:Set(T)
	return o
end

-- чекбокс в стиле макета: кликабельна вся строка (квадрат + подпись)
function UI.Check(parent, label, w, onChange)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(w or 140, 22)
	local box = CreateFrame("Frame", nil, c)
	box:SetSize(16, 16); box:SetPoint("LEFT", 2, 0)
	local rnd = Round(box, 4, "rnd-fill", "rnd-ring")
	rnd:Fill(0.09, 0.09, 0.09, 1); rnd:Ring(S.ringGray[1], S.ringGray[2], S.ringGray[3], 1)
	c.mark = box:CreateTexture(nil, "OVERLAY")
	c.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); c.mark:SetSize(26, 26); c.mark:SetPoint("CENTER", 0, 0); c.mark:Hide()
	c.text = c:CreateFontString(nil, "OVERLAY")
	c.text:SetFont(S.font, 11); c.text:SetPoint("LEFT", box, "RIGHT", 6, 0); c.text:SetWidth((w or 140) - 26); c.text:SetJustifyH("LEFT")
	c.text:SetTextColor(S.text[1], S.text[2], S.text[3]); c.text:SetShadowColor(0, 0, 0, 1); c.text:SetShadowOffset(1, -1)
	c.text:SetText(label or "")
	c.checked = false
	function c:SetChecked(v) self.checked = v and true or false; if self.checked then self.mark:Show() else self.mark:Hide() end end
	function c:GetChecked() return self.checked end
	c:SetScript("OnClick", function(self) self:SetChecked(not self.checked); if onChange then onChange(self.checked) end end)
	c:SetScript("OnEnter", function() rnd:Ring(S.ringHi[1], S.ringHi[2], S.ringHi[3], 1) end)
	c:SetScript("OnLeave", function() rnd:Ring(S.ringGray[1], S.ringGray[2], S.ringGray[3], 1) end)
	return c
end

-- цветная кнопка: выбор цвета через стандартное окно ColorPickerFrame. get() -> {r,g,b}, set({r,g,b})
function UI.Swatch(parent, label, get, set, w)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 165, 22)
	b.bd = b:CreateTexture(nil, "BACKGROUND"); b.bd:SetTexture(S.flat); b.bd:SetVertexColor(0.45, 0.4, 0.3, 1)
	b.bd:SetSize(20, 20); b.bd:SetPoint("LEFT", 1, 0)
	b.sw = b:CreateTexture(nil, "ARTWORK"); b.sw:SetTexture(S.flat); b.sw:SetSize(18, 18); b.sw:SetPoint("CENTER", b.bd, "CENTER")
	b.text = b:CreateFontString(nil, "OVERLAY"); b.text:SetFont(S.font, 11); b.text:SetPoint("LEFT", b.bd, "RIGHT", 6, 0)
	b.text:SetWidth((w or 165) - 30); b.text:SetJustifyH("LEFT"); b.text:SetTextColor(S.text[1], S.text[2], S.text[3])
	b.text:SetShadowColor(0, 0, 0, 1); b.text:SetShadowOffset(1, -1); b.text:SetText(label)
	function b:Refresh() local c = get(); self.sw:SetVertexColor(c[1], c[2], c[3]) end
	b:SetScript("OnEnter", function(self) self.bd:SetVertexColor(1, 0.82, 0.2, 1) end)
	b:SetScript("OnLeave", function(self) self.bd:SetVertexColor(0.45, 0.4, 0.3, 1) end)
	b:SetScript("OnClick", function(self)
		local c = get()
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.opacityFunc = nil
		ColorPickerFrame.previousValues = { r = c[1], g = c[2], b = c[3] }
		ColorPickerFrame.func = function()
			local r, g, bl = ColorPickerFrame:GetColorRGB()
			set({ r, g, bl }); self:Refresh()
		end
		ColorPickerFrame.cancelFunc = function(prev) set({ prev.r, prev.g, prev.b }); self:Refresh() end
		ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
		ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		ColorPickerFrame:Hide(); ColorPickerFrame:Show()
	end)
	return b
end

-- список подсказок под полем ввода. getList(текст) -> { {text=, icon=, ...}, ... }; tokenMode: подсказки для последнего слова списка через запятую
function UI.Suggest(edit, getList, onPick, tokenMode, showEmpty)
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetFrameStrata("TOOLTIP"); box:SetSize(240, 10); box:Hide()
	box.bg = box:CreateTexture(nil, "BACKGROUND"); box.bg:SetAllPoints(); box.bg:SetTexture(0.06, 0.06, 0.07, 0.97)
	local bd = CreateFrame("Frame", nil, box); bd:SetAllPoints()
	bd:SetBackdrop({ edgeFile = S.flat, edgeSize = 1 }); bd:SetBackdropBorderColor(0.62, 0.50, 0.20, 1)
	local rows = {}
	local function Row(i)
		local r = rows[i]
		if r then return r end
		r = CreateFrame("Button", nil, box); r:SetHeight(20)
		r:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 20); r:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * 20)
		r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetTexture(1, 0.82, 0.2, 0.18); r.hl:Hide()
		r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.text = r:CreateFontString(nil, "OVERLAY"); r.text:SetFont(S.font, 11); r.text:SetJustifyH("LEFT")
		r.text:SetTextColor(S.text[1], S.text[2], S.text[3]); r.text:SetPoint("LEFT", 22, 0); r.text:SetPoint("RIGHT", -2, 0)
		r:SetScript("OnEnter", function(self) self.hl:Show() end)
		r:SetScript("OnLeave", function(self) self.hl:Hide() end)
		r:SetScript("OnMouseDown", function(self)
			box:Hide()
			if tokenMode and not onPick then
				local text = edit:GetText()
				local head = text:match("^(.*[,;])[^,;]*$") or ""
				if head ~= "" then head = head .. " " end
				edit:SetText(head .. self.item.text .. ", ")
				edit:SetFocus()
			elseif onPick then
				onPick(self.item)
			end
		end)
		rows[i] = r
		return r
	end
	local function Show(list)
		if #list == 0 then box:Hide(); return end
		box:ClearAllPoints(); box:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", -6, -2)
		box:SetWidth(math.max(240, edit:GetWidth() + 6))
		for i, item in ipairs(list) do
			local r = Row(i)
			r.item = item; r.text:SetText(item.text)
			if item.icon then r.icon:SetTexture(item.icon); r.icon:Show(); r.text:SetPoint("LEFT", 22, 0) else r.icon:Hide(); r.text:SetPoint("LEFT", 4, 0) end
			r:Show()
		end
		for i = #list + 1, #rows do rows[i]:Hide() end
		box:SetHeight(#list * 20 + 4); box:Show()
	end
	edit:HookScript("OnTextChanged", function(self, user)
		if not user then return end
		local q = self:GetText()
		if tokenMode then q = q:match("([^,;]*)$") or q end
		q = q:match("^%s*(.-)%s*$")
		Show((q ~= "" or showEmpty) and getList(q) or {})
	end)
	if showEmpty then
		edit:HookScript("OnEditFocusGained", function(self)
			local q = self:GetText()
			if tokenMode then q = q:match("([^,;]*)$") or q end
			Show(getList(q:match("^%s*(.-)%s*$")) or {})
		end)
	end
	edit:HookScript("OnEditFocusLost", function() box.hideAt = GetTime() + 0.35 end)
	edit:HookScript("OnEnterPressed", function() box:Hide() end)
	edit:HookScript("OnEscapePressed", function() box:Hide() end)
	box:SetScript("OnUpdate", function(self) if self.hideAt and GetTime() > self.hideAt then self.hideAt = nil; self:Hide() end end)
	return box
end
