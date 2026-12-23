-- Golden-hour studio palette shared by WorldBuilder and the HUD.
-- Warm sunlight, deep walnut, dusty teal and terracotta accents.
local Theme = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Theme.World = {
	Wall = rgb(210, 212, 196),
	Wainscot = rgb(244, 236, 222),
	Trim = rgb(252, 248, 240),
	Ceiling = rgb(250, 244, 234),
	OakLight = rgb(214, 164, 110),
	OakMid = rgb(194, 142, 92),
	OakDark = rgb(166, 116, 72),
	Walnut = rgb(104, 66, 42),
	WalnutLight = rgb(146, 94, 58),
	TileLight = rgb(240, 236, 226),
	TileSage = rgb(176, 202, 190),

	Brass = rgb(220, 178, 96),
	Chrome = rgb(204, 210, 220),
	Charcoal = rgb(40, 42, 52),
	Glass = rgb(204, 230, 244),

	CouchMain = rgb(76, 132, 156),
	CouchDark = rgb(52, 96, 120),
	CouchPipe = rgb(206, 228, 238),
	ArmchairMain = rgb(220, 128, 62),
	ArmchairDark = rgb(176, 94, 40),
	ArmchairPipe = rgb(248, 214, 172),
	CabinetNavy = rgb(48, 78, 100),
	CabinetDoor = rgb(64, 98, 122),
	Marble = rgb(244, 238, 230),
	FridgeMint = rgb(150, 208, 190),
	FridgeTrim = rgb(102, 162, 148),
	FrontDoor = rgb(176, 72, 66),
	FrontDoorInset = rgb(144, 54, 52),
	Curtain = rgb(242, 204, 140),
	CurtainFold = rgb(222, 180, 114),

	Grass = rgb(106, 158, 84),
	GrassLight = rgb(134, 184, 104),
	Deck = rgb(160, 114, 76),
	Fence = rgb(182, 140, 98),
	FoliageA = rgb(76, 142, 78),
	FoliageB = rgb(104, 168, 92),

	-- Extra accents used by lighting, plants and set dressing.
	SunWarm = rgb(255, 214, 160),
	LampGlow = rgb(255, 226, 180),
	Terracotta = rgb(208, 116, 82),
	Cream = rgb(250, 240, 224),
	Linen = rgb(236, 224, 204),
	TealDeep = rgb(38, 78, 92),
	RoseDust = rgb(214, 120, 138),
	Honey = rgb(238, 178, 86),
	LeafDark = rgb(58, 118, 66),
	FlowerPink = rgb(246, 152, 166),
	FlowerGold = rgb(252, 214, 96),
	FlowerLilac = rgb(196, 162, 232),
}

Theme.UI = {
	Ink = rgb(34, 33, 48),
	Surface = rgb(252, 249, 243),
	SurfaceMuted = rgb(238, 232, 222),
	Slate = rgb(40, 43, 60),
	SlateLight = rgb(62, 68, 92),
	Border = rgb(218, 208, 194),
	BorderDark = rgb(24, 24, 36),
	Shadow = rgb(14, 14, 24),
	White = rgb(255, 255, 255),
	TextMuted = rgb(120, 116, 132),

	Gold = rgb(248, 192, 60),
	GoldDark = rgb(192, 132, 24),
	Mint = rgb(68, 208, 138),
	MintDark = rgb(38, 150, 94),
	Sky = rgb(70, 166, 228),
	SkyDark = rgb(38, 118, 174),
	Coral = rgb(232, 92, 96),
	CoralDark = rgb(174, 56, 62),
	Rose = rgb(224, 104, 132),
	Amber = rgb(246, 158, 56),
}

return Theme
