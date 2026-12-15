-- Общий стиль аддона = стиль SirusMeter (металлическая рамка, золотой заголовок, круглые кнопки).
-- Текстуры лежат в SirusBars\textures (копии из SirusMeter + bevel.tga для рамки ХП-баров).
local ADDON, SP = ...
local TEX = "Interface\\AddOns\\SirusBars\\textures\\"
SP.Style = {
	tex    = TEX,
	font   = STANDARD_TEXT_FONT,
	bar    = TEX .. "bar",
	flat   = "Interface\\Buttons\\WHITE8X8",
	gold   = { 1.00, 0.82, 0.00 },
	text   = { 0.92, 0.90, 0.85 },
	muted  = { 0.62, 0.60, 0.56 },
	ringGray = { 0.40, 0.37, 0.32, 1 },
	ringHi   = { 1.00, 0.82, 0.20, 1 },
	btnFill  = { 0.21, 0.21, 0.21, 1 },
	good   = { 0.20, 0.80, 0.20 },
	warn   = { 1.00, 0.65, 0.00 },
	bad    = { 0.85, 0.15, 0.15 },
}
