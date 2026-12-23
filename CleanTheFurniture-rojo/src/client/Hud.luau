-- Cozy-modern golden-hour HUD with soft cards, animated counters, level pips,
-- a collapsible checklist and a context dock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Theme = require(ReplicatedStorage:WaitForChild("FurnitureShared"):WaitForChild("Theme"))
local C = Theme.UI

local Hud = {}

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, val in props do
		(o :: any)[k] = val
	end
	o.Parent = parent
	return o
end

local function corner(parent: Instance, radius: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	return make("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function shadow(parent: Instance, radius: number, offset: number?)
	local s = make("Frame", {
		Name = "DropShadow",
		BackgroundColor3 = C.Shadow,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromOffset(0, offset or 4),
		ZIndex = math.max(0, (parent :: GuiObject).ZIndex - 1),
	}, parent)
	corner(s, radius)
end

local function card(parent: Instance, props: { [string]: any }, bg: Color3?, border: Color3?, radius: number?): Frame
	local r = radius or 14
	local f = make("Frame", {
		BackgroundColor3 = bg or C.Surface,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 2,
	}, nil)
	for k, val in props do
		(f :: any)[k] = val
	end
	corner(f, r)
	stroke(f, border or C.Border, 1.5)
	shadow(f, r, 4)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(238, 233, 226)),
	}, f)
	f.Parent = parent
	return f
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = props.Font or Enum.Font.GothamBold,
		TextColor3 = props.TextColor3 or C.Ink,
		TextSize = props.TextSize or 16,
		TextScaled = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = (parent :: GuiObject).ZIndex + 1,
	}, nil)
	for k, val in props do
		(l :: any)[k] = val
	end
	l.Parent = parent
	return l
end

local function pillButton(parent: Instance, props: { [string]: any }, color: Color3, border: Color3, title: string): (TextButton, TextLabel)
	local r = props.Radius or 12
	props.Radius = nil
	local b = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 4,
	}, nil)
	for k, val in props do
		(b :: any)[k] = val
	end
	b.ClipsDescendants = true
	corner(b, r)
	stroke(b, border, 2)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(228, 228, 236)),
	}, b)

	-- A soft sheen sweeps across each button now and then.
	local sheen = make("Frame", {
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0.74,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(-0.5, 0, 0.5, 0),
		Size = UDim2.new(0.26, 0, 1.7, 0),
		Rotation = 18,
		ZIndex = props.ZIndex or 4,
	}, b)
	task.spawn(function()
		while b.Parent do
			sheen.Position = UDim2.new(-0.5, 0, 0.5, 0)
			TweenService:Create(sheen, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {
				Position = UDim2.new(1.5, 0, 0.5, 0),
			}):Play()
			task.wait(2.4 + math.random() * 1.6)
		end
	end)

	local scale = make("UIScale", {}, b)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1.03 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)

	local t = label(b, {
		Text = title,
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = props.TextSize or 18,
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
	})
	make("UIStroke", { Color = border, Thickness = 1.5, Transparency = 0.2 }, t)
	b.Parent = parent
	return b, t
end

function Hud.new(playerGui: Instance, config: any, pieceList: { { name: string, title: string } }, onUpgrade: (string) -> ())
	local hud = {}
	local screen = make("ScreenGui", {
		Name = "Hud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)

	local scale = make("UIScale", {}, nil)
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, screen)
	scale.Parent = root
	local function rescale()
		local view = workspace.CurrentCamera.ViewportSize
		local s = math.clamp(math.min(view.X / 1180, view.Y / 660), 0.55, 1.35)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	-- Cinematic top and bottom fades give the cards a little extra contrast.
	local function edgeFade(position: UDim2, size: UDim2, rotation: number, keys: { NumberSequenceKeypoint })
		local f = make("Frame", {
			BackgroundColor3 = C.Shadow,
			BorderSizePixel = 0,
			Position = position,
			Size = size,
			ZIndex = 1,
		}, root)
		make("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new(keys),
		}, f)
	end
	edgeFade(UDim2.fromOffset(0, -10), UDim2.new(1, 0, 0, 128), 90, {
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(0.55, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	edgeFade(UDim2.new(0, 0, 1, -118), UDim2.new(1, 0, 0, 128), 270, {
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(0.55, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})

	-- ------------------------------------------------------------------
	-- Coins
	-- ------------------------------------------------------------------
	local coinCard = card(root, { Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(168, 48) }, C.Slate, C.BorderDark, 24)
	local coinBadge = make("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = C.Gold,
		ZIndex = 3,
	}, coinCard)
	corner(coinBadge, 18)
	stroke(coinBadge, C.GoldDark, 2)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 236, 142), C.GoldDark),
	}, coinBadge)
	local coinBadgeScale = make("UIScale", {}, coinBadge)
	label(coinBadge, { Text = "$", Font = Enum.Font.FredokaOne, TextColor3 = C.Ink, TextSize = 20 })
	local coinText = label(coinCard, {
		Text = "0",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -56, 1, 0),
		Position = UDim2.fromOffset(50, 0),
	})
	local coinTextScale = make("UIScale", {}, coinText)
	local coinCardScale = make("UIScale", {}, coinCard)

	local coinValue = 0
	local coinTarget = 0
	local function pulseCoin(strong: boolean)
		coinTextScale.Scale = strong and 1.34 or 1.16
		TweenService:Create(coinTextScale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		coinBadgeScale.Scale = strong and 1.28 or 1.12
		TweenService:Create(coinBadgeScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		coinCardScale.Scale = strong and 1.055 or 1.025
		TweenService:Create(coinCardScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		coinText.TextColor3 = C.Gold
		TweenService:Create(coinText, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = C.White }):Play()
	end
	task.spawn(function()
		while coinCard.Parent do
			local diff = coinTarget - coinValue
			if math.abs(diff) > 0.01 then
				coinValue += diff * math.min(1, 0.24)
				coinText.Text = tostring(math.floor(coinValue + 0.5))
			elseif coinText.Text ~= tostring(coinTarget) then
				coinValue = coinTarget
				coinText.Text = tostring(coinTarget)
			end
			task.wait()
		end
	end)

	-- ------------------------------------------------------------------
	-- Upgrades
	-- ------------------------------------------------------------------
	local upgradeToggle, upgradeToggleLabel = pillButton(root, {
		Position = UDim2.fromOffset(18, 74),
		Size = UDim2.fromOffset(168, 40),
		TextSize = 15,
		Radius = 12,
	}, C.Sky, C.SkyDark, "UPGRADES")
	local upgradeScale = upgradeToggle:FindFirstChildOfClass("UIScale") :: UIScale
	local upgradeStroke = upgradeToggle:FindFirstChildOfClass("UIStroke")
	local upgradeAttention = false
	local panelOpen = false
	task.spawn(function()
		local pulsing = false
		while upgradeToggle.Parent do
			if upgradeAttention and not panelOpen then
				pulsing = true
				TweenService:Create(upgradeScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.085 }):Play()
				if upgradeStroke then
					TweenService:Create(upgradeStroke, TweenInfo.new(0.28), { Transparency = 0 }):Play()
				end
				upgradeToggleLabel.TextColor3 = C.Gold
				task.wait(0.34)
				TweenService:Create(upgradeScale, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Scale = 1 }):Play()
				if upgradeStroke then
					TweenService:Create(upgradeStroke, TweenInfo.new(0.38), { Transparency = 0.55 }):Play()
				end
				upgradeToggleLabel.TextColor3 = C.White
				task.wait(0.5)
			else
				if pulsing then
					pulsing = false
					TweenService:Create(upgradeScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
					if upgradeStroke then
						TweenService:Create(upgradeStroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
					end
					upgradeToggleLabel.TextColor3 = C.White
				end
				task.wait(0.18)
			end
		end
	end)

	local panel = card(root, {
		Position = UDim2.fromOffset(18, 124),
		Size = UDim2.fromOffset(268, 268),
		Visible = false,
		ZIndex = 6,
	}, C.Surface, C.Border, 16)
	local panelScale = make("UIScale", {}, panel)
	label(panel, {
		Text = "SPONGE UPGRADES",
		Font = Enum.Font.FredokaOne,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(14, 10),
	})

	local rows = {}
	local anyAffordable = false
	for i, key in config.UpgradeOrder do
		local upg = config.Upgrades[key]
		local row = make("Frame", {
			BackgroundColor3 = C.SurfaceMuted,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(12, 42 + (i - 1) * 74),
			Size = UDim2.new(1, -24, 0, 64),
			ZIndex = 7,
		}, panel)
		corner(row, 12)
		local rowScale = make("UIScale", {}, row)

		label(row, {
			Text = upg.label,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(0.56, 0, 0, 22),
			Position = UDim2.fromOffset(10, 8),
		})

		local pips = {}
		local pipScales = {}
		local maxLv = #upg.values
		for lv = 1, maxLv do
			local pip = make("Frame", {
				BackgroundColor3 = C.Border,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(10 + (lv - 1) * 18, 36),
				Size = UDim2.fromOffset(14, 8),
				ZIndex = 8,
			}, row)
			corner(pip, 4)
			pips[lv] = pip
			pipScales[lv] = make("UIScale", {}, pip)
		end

		local buyBtn, buyLbl = pillButton(row, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(92, 42),
			TextSize = 15,
			Radius = 10,
			ZIndex = 8,
		}, C.Mint, C.MintDark, "$0")
		buyBtn.Activated:Connect(function()
			if not panelOpen then
				return
			end
			onUpgrade(key)
		end)
		rows[key] = { button = buyBtn, label = buyLbl, pips = pips, pipScales = pipScales, scale = rowScale, lastLevel = 0, key = key }
	end

	upgradeToggle.Activated:Connect(function()
		panelOpen = not panelOpen
		if panelOpen then
			panel.Visible = true
			panelScale.Scale = 0.86
			TweenService:Create(panelScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		else
			TweenService:Create(panelScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.9 }):Play()
			task.delay(0.14, function()
				if not panelOpen then
					panel.Visible = false
				end
			end)
		end
	end)

	-- ------------------------------------------------------------------
	-- Whole-room progress bar
	-- ------------------------------------------------------------------
	local progressCard = card(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(390, 46),
	}, C.Slate, C.BorderDark, 23)
	local progressScale = make("UIScale", {}, progressCard)

	local track = make("Frame", {
		BackgroundColor3 = C.SlateLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		ClipsDescendants = true,
		ZIndex = 3,
	}, progressCard)
	corner(track, 17)
	local fill = make("Frame", {
		BackgroundColor3 = C.Mint,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
	}, track)
	corner(fill, 17)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(130, 240, 176), C.MintDark),
	}, fill)
	make("Frame", {
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0.74,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0.42, 0),
		ZIndex = 5,
	}, fill)

	local barText = label(progressCard, {
		Text = "WHOLE LOUNGE • 0%",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 17,
		ZIndex = 5,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.5, Transparency = 0.2 }, barText)

	-- ------------------------------------------------------------------
	-- Guest countdown
	-- ------------------------------------------------------------------
	local clockPill = card(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(186, 30),
	}, C.Surface, C.Border, 15)
	local clockScale = make("UIScale", {}, clockPill)
	local clockText = label(clockPill, {
		Text = "GUESTS IN 12:00",
		Font = Enum.Font.GothamBold,
		TextColor3 = C.Ink,
		TextSize = 13,
	})

	-- ------------------------------------------------------------------
	-- Mum's checklist
	-- ------------------------------------------------------------------
	local listExpanded = true
	local listHeight = 46 + #pieceList * 26
	local job = card(root, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 16),
		Size = UDim2.fromOffset(238, listHeight),
		ClipsDescendants = true,
	}, C.Surface, C.Border, 16)

	local jobHeader = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.Rose,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 38),
		ZIndex = 3,
	}, job)
	corner(jobHeader, 14)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(236, 228, 234)),
	}, jobHeader)
	make("Frame", {
		BackgroundColor3 = C.Rose,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, 10),
		ZIndex = 3,
	}, jobHeader)
	local jobTitle = label(jobHeader, {
		Text = "MUM'S LIST  (0/" .. #pieceList .. ")",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -44, 1, 0),
	})
	make("UIStroke", { Color = C.CoralDark, Thickness = 1.2, Transparency = 0.35 }, jobTitle)
	local jobTitleScale = make("UIScale", {}, jobTitle)
	local chevron = label(jobHeader, {
		Text = "▾",
		TextColor3 = C.White,
		TextSize = 16,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
	})

	jobHeader.Activated:Connect(function()
		listExpanded = not listExpanded
		TweenService:Create(chevron, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Rotation = listExpanded and 0 or -90,
		}):Play()
		TweenService:Create(job, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(238, listExpanded and listHeight or 38),
		}):Play()
	end)

	local lines = {}
	for i, entry in pieceList do
		local row = make("Frame", {
			BackgroundTransparency = 1,
			BackgroundColor3 = C.SurfaceMuted,
			Position = UDim2.fromOffset(10, 42 + (i - 1) * 26),
			Size = UDim2.new(1, -20, 0, 22),
			ZIndex = 3,
		}, job)
		corner(row, 6)
		local nameLbl = label(row, {
			Text = entry.title,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -56, 0, 17),
		})
		local nameScale = make("UIScale", {}, nameLbl)
		local pctLbl = label(row, {
			Text = "0%",
			TextSize = 12,
			TextColor3 = C.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, -6, 0, 17),
		})
		local miniTrack = make("Frame", {
			BackgroundColor3 = C.SurfaceMuted,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(6, 19),
			Size = UDim2.new(1, -12, 0, 3),
			ZIndex = 3,
		}, row)
		corner(miniTrack, 2)
		local miniFill = make("Frame", {
			BackgroundColor3 = C.Mint,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(0, 1),
			ZIndex = 4,
		}, miniTrack)
		corner(miniFill, 2)

		lines[entry.name] = {
			row = row,
			name = nameLbl,
			nameScale = nameScale,
			pct = pctLbl,
			fill = miniFill,
			title = entry.title,
			wasDone = false,
			wasFocus = false,
		}
	end

	-- ------------------------------------------------------------------
	-- Sponge dirt meter
	-- ------------------------------------------------------------------
	local meter = card(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(270, 34),
	}, C.Slate, C.BorderDark, 17)
	local meterScale = make("UIScale", {}, meter)
	local meterTrack = make("Frame", {
		BackgroundColor3 = C.SlateLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		ClipsDescendants = true,
		ZIndex = 3,
	}, meter)
	corner(meterTrack, 13)
	local meterFill = make("Frame", {
		BackgroundColor3 = C.Sky,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
	}, meterTrack)
	corner(meterFill, 13)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(212, 222, 236)),
	}, meterFill)
	local meterText = label(meter, {
		Text = "SPONGE DIRT • 0%",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 14,
		ZIndex = 5,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.4, Transparency = 0.2 }, meterText)

	-- ------------------------------------------------------------------
	-- Focus controls, guide, combo, banner and hints
	-- ------------------------------------------------------------------
	hud.exit = pillButton(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -86, 1, -22),
		Size = UDim2.fromOffset(152, 50),
		Visible = false,
		TextSize = 17,
		Radius = 14,
	}, C.Coral, C.CoralDark, "EXIT  [SPACE]")

	hud.scan = pillButton(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 86, 1, -22),
		Size = UDim2.fromOffset(152, 50),
		Visible = false,
		TextSize = 17,
		Radius = 14,
	}, C.Sky, C.SkyDark, "SCAN  [H]")

	local guide = card(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -130),
		Size = UDim2.fromOffset(440, 40),
		Visible = false,
	}, C.Slate, C.Gold, 20)
	local guideScale = make("UIScale", {}, guide)
	local guideText = label(guide, {
		Text = "",
		TextColor3 = C.White,
		TextSize = 14,
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(12, 0),
	})

	local comboText = label(root, {
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.Gold,
		TextSize = 26,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -176),
		Size = UDim2.fromOffset(260, 36),
		Visible = false,
		ZIndex = 6,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 2.5 }, comboText)
	local comboScale = make("UIScale", {}, comboText)

	local banner = label(root, {
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextSize = 36,
		BackgroundColor3 = C.Slate,
		BackgroundTransparency = 0.22,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromOffset(620, 72),
		Visible = false,
		ZIndex = 9,
	})
	corner(banner, 22)
	make("UIStroke", { Color = C.BorderDark, Thickness = 3 }, banner)
	local bannerScale = make("UIScale", {}, banner)

	local hint = label(root, {
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 146),
		Size = UDim2.fromOffset(540, 24),
		TextColor3 = C.White,
		TextSize = 14,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.5 }, hint)

	-- ------------------------------------------------------------------
	-- Mum's mood meter: fills up as her patience wears thin.
	-- ------------------------------------------------------------------
	local moodNames = { "CONTENT", "UNEASY", "SUSPICIOUS", "FURIOUS", "SEETHING" }
	local moodColors = { C.Mint, C.Gold, C.Amber, C.Coral, Color3.fromRGB(232, 46, 68) }
	local moodPill = card(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 106),
		Size = UDim2.fromOffset(304, 32),
	}, C.Slate, C.BorderDark, 16)
	local moodScale = make("UIScale", {}, moodPill)
	local moodTrack = make("Frame", {
		BackgroundColor3 = C.SlateLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		ClipsDescendants = true,
		ZIndex = 3,
	}, moodPill)
	corner(moodTrack, 12)
	local moodFill = make("Frame", {
		BackgroundColor3 = C.Mint,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
	}, moodTrack)
	corner(moodFill, 12)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 214)),
	}, moodFill)
	local moodEye1 = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(150, 150, 164),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 13, 0.5, 0),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
	}, moodPill)
	corner(moodEye1, 3)
	local moodEye2 = moodEye1:Clone()
	moodEye2.Position = UDim2.new(0, 22, 0.5, 0)
	moodEye2.Parent = moodPill
	local moodText = label(moodPill, {
		Text = "MUM'S MOOD: CONTENT",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 13,
		ZIndex = 5,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -16, 1, 0),
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.4, Transparency = 0.2 }, moodText)
	local moodStageNow = 0
	function hud.mood(anger: number, stage: number)
		local a = math.clamp(anger, 0, 1)
		local st = math.clamp(math.floor(stage + 0.5), 0, 4)
		local col = moodColors[st + 1]
		TweenService:Create(moodFill, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(a, 1) }):Play()
		TweenService:Create(moodFill, TweenInfo.new(0.3), { BackgroundColor3 = col }):Play()
		moodText.Text = "MUM'S MOOD: " .. moodNames[st + 1]
		if st ~= moodStageNow then
			local up = st > moodStageNow
			moodStageNow = st
			moodScale.Scale = up and 1.15 or 0.96
			TweenService:Create(moodScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			if up and st >= 3 then
				moodPill.Rotation = (st == 3) and -1.8 or 2.0
				TweenService:Create(moodPill, TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
			end
		end
		local hot = st >= 2
		moodEye1.BackgroundColor3 = hot and Color3.fromRGB(255, 72, 60) or Color3.fromRGB(150, 150, 164)
		moodEye2.BackgroundColor3 = moodEye1.BackgroundColor3
		moodText.TextColor3 = (st >= 3) and Color3.fromRGB(255, 226, 218) or C.White
	end

	-- ------------------------------------------------------------------
	-- Horror overlays: vignette, flash, blackout shade, glitch bars, stamps
	-- ------------------------------------------------------------------
	local vigFrames = {}
	local function vigEdge(position: UDim2, size: UDim2, rotation: number)
		local f = make("Frame", {
			BackgroundColor3 = Color3.fromRGB(8, 6, 12),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = position,
			Size = size,
			ZIndex = 8,
		}, root)
		make("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.45, 0.42),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, f)
		table.insert(vigFrames, f)
	end
	vigEdge(UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 190), 90)
	vigEdge(UDim2.new(0, 0, 1, -190), UDim2.new(1, 0, 0, 190), 270)
	vigEdge(UDim2.fromOffset(0, 0), UDim2.new(0, 190, 1, 0), 0)
	vigEdge(UDim2.new(1, -190, 0, 0), UDim2.new(0, 190, 1, 0), 180)

	function hud.dread(level: number, pulse: number, red: number)
		local intensity = math.clamp(level * 0.8 + pulse * 0.34, 0, 0.93)
		local color = Color3.fromRGB(8, 6, 12):Lerp(Color3.fromRGB(138, 8, 20), math.clamp(red, 0, 1))
		for _, f in vigFrames do
			f.BackgroundTransparency = 1 - intensity
			f.BackgroundColor3 = color
		end
	end

	local flashFrame = make("Frame", {
		Name = "HorrorFlash",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 16,
	}, root)
	function hud.flash(color: Color3?, strength: number)
		flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
		flashFrame.BackgroundTransparency = 1 - math.clamp(strength, 0, 1)
		TweenService:Create(flashFrame, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end

	local shadeFrame = make("Frame", {
		Name = "HorrorShade",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 17,
	}, root)
	function hud.shade(alpha: number, color: Color3?)
		shadeFrame.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1)
		if color then
			shadeFrame.BackgroundColor3 = color
		end
	end

	local glitchLayer = make("Frame", {
		Name = "HorrorGlitch",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 15,
	}, root)
	local glitchBars = {}
	for i = 1, 9 do
		glitchBars[i] = make("Frame", {
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			Visible = false,
			Size = UDim2.new(1, 0, 0, 4),
			Position = UDim2.fromScale(0, 0),
			ZIndex = 15,
		}, glitchLayer)
	end
	local glitchLevel = 0
	function hud.glitch(strength: number)
		glitchLevel = math.max(glitchLevel, math.clamp(strength, 0, 1))
	end
	task.spawn(function()
		while glitchLayer.Parent do
			if glitchLevel > 0.03 then
				local lvl = glitchLevel
				for _, bar in glitchBars do
					if math.random() < 0.25 + lvl * 0.65 then
						local roll = math.random()
						bar.Visible = true
						bar.BackgroundColor3 = if roll < 0.55 then Color3.new(0, 0, 0) elseif roll < 0.8 then Color3.fromRGB(255, 60, 46) else Color3.fromRGB(255, 244, 236)
						bar.BackgroundTransparency = 0.05 + math.random() * 0.35
						bar.Size = UDim2.new(1, 0, 0, 2 + math.random() * (4 + lvl * 16))
						bar.Position = UDim2.fromScale(0, math.random())
					else
						bar.Visible = false
					end
				end
				glitchLevel = math.max(0, glitchLevel - 0.075)
			else
				if glitchLevel ~= 0 then
					glitchLevel = 0
					for _, bar in glitchBars do
						bar.Visible = false
					end
				end
				task.wait(0.05)
			end
		end
	end)

	local stamp = label(root, {
		Name = "HorrorStamp",
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.fromRGB(255, 80, 64),
		TextSize = 70,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(720, 96),
		Visible = false,
		ZIndex = 14,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 4 }, stamp)
	local stampScale = make("UIScale", {}, stamp)
	local stampId = 0
	function hud.stamp(text: string, color: Color3?, hold: number?)
		stampId += 1
		local id = stampId
		stamp.Text = text
		stamp.TextColor3 = color or Color3.fromRGB(255, 80, 64)
		stamp.Visible = true
		stamp.Rotation = -7
		stampScale.Scale = 1.9
		TweenService:Create(stampScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(stamp, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = -3 }):Play()
		task.delay(hold or 1.35, function()
			if id ~= stampId then
				return
			end
			TweenService:Create(stampScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 }):Play()
			task.delay(0.22, function()
				if id == stampId then
					stamp.Visible = false
				end
			end)
		end)
	end

	-- ------------------------------------------------------------------
	-- Live-updating pieces
	-- ------------------------------------------------------------------
	local lastCoins = 0
	local metreFull = false
	function hud.stats(data: any)
		if data.coins > lastCoins then
			coinTarget = data.coins
			pulseCoin(data.coins - lastCoins >= 25)
		elseif data.coins < lastCoins then
			coinValue = data.coins
			coinTarget = data.coins
			coinText.Text = tostring(data.coins)
		else
			coinTarget = data.coins
		end
		lastCoins = data.coins

		local dirt = math.clamp(data.dirt, 0, 1)
		TweenService:Create(meterFill, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(dirt, 1) }):Play()
		if dirt >= 1 then
			if not metreFull then
				metreFull = true
				meterScale.Scale = 1.14
				TweenService:Create(meterScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			TweenService:Create(meterFill, TweenInfo.new(0.15), { BackgroundColor3 = C.Coral }):Play()
			meterText.Text = "SPONGE FULL! RINSE AT BUCKET"
		elseif dirt >= 0.7 then
			metreFull = false
			TweenService:Create(meterFill, TweenInfo.new(0.15), { BackgroundColor3 = C.Amber }):Play()
			meterText.Text = ("SPONGE DIRT • %d%%"):format(math.floor(dirt * 100))
		else
			metreFull = false
			TweenService:Create(meterFill, TweenInfo.new(0.15), { BackgroundColor3 = C.Sky }):Play()
			meterText.Text = ("SPONGE DIRT • %d%%"):format(math.floor(dirt * 100))
		end

		anyAffordable = false
		for key, row in rows do
			local upgrade = config.Upgrades[key]
			local level = data.levels[key] or 0
			local cost = upgrade.costs[level]
			local leveledUp = level > row.lastLevel
			for lv, pip in row.pips do
				pip.BackgroundColor3 = lv <= level and C.Mint or C.Border
				if leveledUp and lv == level then
					local ps = row.pipScales[lv]
					ps.Scale = 1.9
					TweenService:Create(ps, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			end
			if leveledUp and row.lastLevel > 0 then
				row.scale.Scale = 1.06
				TweenService:Create(row.scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			row.lastLevel = level
			if cost then
				row.label.Text = "$" .. tostring(cost)
				local canBuy = data.coins >= cost
				if canBuy then
					anyAffordable = true
				end
				row.button.BackgroundColor3 = canBuy and C.Mint or C.TextMuted
			else
				row.label.Text = "MAX"
				row.button.BackgroundColor3 = C.GoldDark
			end
		end
		upgradeAttention = anyAffordable
	end

	local lastDoneCount = 0
	local wasAllDone = false
	function hud.progress(progress: { [string]: number }, focus: string?)
		local sum, doneCount = 0, 0
		for _, entry in pieceList do
			local p = progress[entry.name] or 0
			sum += p
			local done = p >= 1
			if done then
				doneCount += 1
			end
			local item = lines[entry.name]
			local isFocus = focus == entry.name
			local row = item.row
			local targetColor = done and Color3.fromRGB(224, 246, 234) or (isFocus and Color3.fromRGB(222, 238, 250) or C.SurfaceMuted)
			local targetAlpha = done and 0.3 or (isFocus and 0.1 or 1)
			if item.wasFocus ~= isFocus or item.wasDone ~= done then
				item.wasFocus = isFocus
				item.wasDone = done
				TweenService:Create(row, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
					BackgroundTransparency = targetAlpha,
					BackgroundColor3 = targetColor,
				}):Play()
			elseif row.BackgroundTransparency == 1 and targetAlpha < 1 then
				row.BackgroundTransparency = targetAlpha
				row.BackgroundColor3 = targetColor
			end
			if done then
				if not item.finished then
					item.finished = true
					item.nameScale.Scale = 1.32
					TweenService:Create(item.nameScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
				item.name.Text = "✔ " .. item.title
				item.name.TextColor3 = C.MintDark
				item.pct.Text = "DONE"
				item.pct.TextColor3 = C.MintDark
			else
				item.finished = false
				item.name.Text = item.title
				item.name.TextColor3 = isFocus and C.SkyDark or C.Ink
				item.pct.Text = ("%d%%"):format(math.floor(p * 100))
				item.pct.TextColor3 = isFocus and C.SkyDark or C.TextMuted
			end
			TweenService:Create(item.fill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(math.clamp(p, 0, 1), 1),
			}):Play()
		end
		if doneCount ~= lastDoneCount then
			if doneCount > lastDoneCount then
				jobTitleScale.Scale = 1.16
				TweenService:Create(jobTitleScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			lastDoneCount = doneCount
		end
		jobTitle.Text = ("MUM'S LIST  (%d/%d)"):format(doneCount, #pieceList)

		local shown = sum / #pieceList
		local lbl = "WHOLE LOUNGE"
		for _, entry in pieceList do
			if entry.name == focus then
				shown, lbl = progress[focus] or 0, string.upper(entry.title)
			end
		end
		TweenService:Create(fill, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1),
		}):Play()
		barText.Text = ("%s • %d%%"):format(lbl, math.floor(shown * 100))
		local allDone = doneCount > 0 and doneCount == #pieceList
		if allDone and not wasAllDone then
			progressScale.Scale = 1.09
			TweenService:Create(progressScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			barText.TextColor3 = C.Gold
			task.delay(0.8, function()
				TweenService:Create(barText, TweenInfo.new(0.6), { TextColor3 = C.White }):Play()
			end)
		elseif not allDone then
			barText.TextColor3 = C.White
		end
		wasAllDone = allDone
	end

	local lastTimer = -1
	function hud.timer(seconds: number)
		clockText.Text = ("GUESTS IN %d:%02d"):format(seconds // 60, seconds % 60)
		if seconds <= 60 then
			clockPill.BackgroundColor3 = C.Coral
			clockText.TextColor3 = C.White
		elseif seconds <= 120 then
			clockPill.BackgroundColor3 = C.Amber
			clockText.TextColor3 = C.White
		else
			clockPill.BackgroundColor3 = C.Surface
			clockText.TextColor3 = C.Ink
		end
		if seconds ~= lastTimer then
			lastTimer = seconds
			if seconds <= 10 and seconds > 0 then
				clockScale.Scale = 1.18
				TweenService:Create(clockScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
	end

	local lastCombo = 1
	function hud.combo(multiplier: number)
		comboText.Visible = multiplier > 1
		comboText.Text = ("COMBO x%s"):format(tostring(multiplier))
		if multiplier > lastCombo then
			comboScale.Scale = 1.4
			TweenService:Create(comboScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		lastCombo = multiplier
	end

	function hud.intro()
		local backdrop = make("Frame", {
			Name = "Intro",
			BackgroundColor3 = C.Shadow,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 10,
		}, root)
		TweenService:Create(backdrop, TweenInfo.new(0.3), { BackgroundTransparency = 0.42 }):Play()

		local box = card(backdrop, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(530, 458),
			ZIndex = 11,
		}, C.Surface, C.Border, 20)
		local boxScale = make("UIScale", { Scale = 0.8 }, box)
		TweenService:Create(boxScale, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		local accent = make("Frame", {
			BackgroundColor3 = C.Rose,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(72, 6),
			ZIndex = 12,
		}, box)
		corner(accent, 3)
		make("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(255, 186, 150), C.Rose),
		}, accent)

		label(box, {
			Text = "MUM HAS GUESTS COMING!",
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.Rose,
			TextSize = 28,
			Size = UDim2.new(1, -32, 0, 42),
			Position = UDim2.fromOffset(16, 20),
			ZIndex = 12,
		})
		label(box, {
			Text = "Get the lounge spotless before the clock runs out — or Mum gets MAD.",
			TextColor3 = C.TextMuted,
			TextSize = 14,
			Size = UDim2.new(1, -32, 0, 22),
			Position = UDim2.fromOffset(16, 60),
			ZIndex = 12,
		})

		local steps = {
			{ "1", "Tap clutter to pick it up off the furniture", C.Rose },
			{ "2", "Hold & drag to scrub away dust, stains & gunk", C.Sky },
			{ "3", "Rinse your sponge at a bucket & buy upgrades", C.GoldDark },
			{ "4", "Keep Mum calm — watch her mood bar at the top...", Color3.fromRGB(186, 44, 62) },
		}
		for i, step in steps do
			local row = make("Frame", {
				BackgroundColor3 = C.SurfaceMuted,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(12, 36 + i * 64),
				Size = UDim2.new(1, -52, 0, 52),
				ZIndex = 12,
			}, box)
			corner(row, 14)
			local badge = make("Frame", {
				BackgroundColor3 = step[3] :: Color3,
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(36, 36),
				ZIndex = 13,
			}, row)
			corner(badge, 10)
			local badgeScale = make("UIScale", { Scale = 0.4 }, badge)
			label(badge, { Text = step[1] :: string, Font = Enum.Font.FredokaOne, TextColor3 = C.White, TextSize = 20 })
			label(row, {
				Text = step[2] :: string,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextSize = 15,
				Position = UDim2.fromOffset(56, 0),
				Size = UDim2.new(1, -66, 1, 0),
			})
			local delay = 0.12 + (i - 1) * 0.09
			TweenService:Create(row, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay), {
				BackgroundTransparency = 0,
				Position = UDim2.fromOffset(26, 36 + i * 64),
			}):Play()
			TweenService:Create(badgeScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay + 0.08), {
				Scale = 1,
			}):Play()
		end

		local go = pillButton(box, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -22),
			Size = UDim2.fromOffset(280, 58),
			TextSize = 22,
			Radius = 16,
			ZIndex = 12,
		}, C.Mint, C.MintDark, "LET'S CLEAN!")

		local closing = false
		go.Activated:Connect(function()
			if closing then
				return
			end
			closing = true
			go.Visible = false
			GuiService.SelectedObject = nil
			TweenService:Create(boxScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.9 }):Play()
			TweenService:Create(backdrop, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
			task.delay(0.24, function()
				backdrop:Destroy()
			end)
		end)
		GuiService.SelectedObject = go
	end

	local lastGuide: string? = nil
	function hud.guide(message: string?)
		if message == lastGuide then
			return
		end
		lastGuide = message
		if message then
			local wasVisible = guide.Visible
			guide.Visible = true
			guideText.Text = message
			guideScale.Scale = wasVisible and 0.95 or 0.86
			TweenService:Create(guideScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		else
			guide.Visible = false
		end
	end

	local bannerId = 0
	function hud.banner(message: string, color: Color3)
		bannerId += 1
		local id = bannerId
		banner.Text = message
		banner.TextColor3 = color
		banner.Visible = true
		bannerScale.Scale = 0.55
		TweenService:Create(bannerScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.delay(1.95, function()
			if id == bannerId then
				TweenService:Create(bannerScale, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.8 }):Play()
			end
		end)
		task.delay(2.22, function()
			if id == bannerId then
				banner.Visible = false
			end
		end)
	end

	function hud.hint(message: string)
		hint.Text = message
	end

	function hud.coinFly(amount: number, from: Vector2)
		local s = scale.Scale
		local pop = label(root, {
			Text = "+$" .. amount,
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.Gold,
			TextSize = 22,
			Size = UDim2.fromOffset(120, 34),
			Position = UDim2.fromOffset(from.X / s, from.Y / s),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 9,
		})
		make("UIStroke", { Color = C.BorderDark, Thickness = 2 }, pop)
		TweenService:Create(pop, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(102, 40),
			TextTransparency = 0.15,
			Size = UDim2.fromOffset(84, 28),
		}):Play()
		task.delay(0.75, function()
			pop:Destroy()
		end)
		local spark = label(root, {
			Text = "★",
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.Gold,
			TextSize = 18,
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.fromOffset(from.X / s, from.Y / s),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = -18,
			ZIndex = 9,
		})
		TweenService:Create(spark, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(from.X / s, from.Y / s - 34),
			Rotation = 22,
			TextTransparency = 1,
		}):Play()
		task.delay(0.45, function()
			spark:Destroy()
		end)
	end

	return hud
end

return Hud
