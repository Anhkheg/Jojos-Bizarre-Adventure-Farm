-- Main HUD: top teleport bar (Sell / Home / Plaza), left menu (Inventory / Shop /
-- Store), and the three menu panels. If a "MainHUD" ScreenGui was already
-- designed in StarterGui, that one is used and only wired up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUD = {}

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(22, 16, 34)
local TEXT = Color3.fromRGB(255, 255, 255)

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function textStroke(label: TextLabel | TextButton)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(10, 6, 18)
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = label
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = TEXT
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function hoverBounce(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.06 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.94 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.06 }):Play()
	end)
end

------------------------------------------------------------------ top bar

local TOP_BUTTONS = {
	{ name = "Sell", icon = "💵", accent = Color3.fromRGB(70, 210, 120), tint = Color3.fromRGB(16, 52, 32) },
	{ name = "Home", icon = "🏠", accent = Color3.fromRGB(214, 150, 80), tint = Color3.fromRGB(56, 36, 18) },
	{ name = "Plaza", icon = "⛩️", accent = Color3.fromRGB(190, 190, 205), tint = Color3.fromRGB(40, 40, 48) },
}

local function buildTopBar(gui: ScreenGui)
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 8)
	bar.Size = UDim2.fromOffset(3 * 230 + 2 * 14, 64)
	bar.BackgroundTransparency = 1
	bar.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 14)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	for i, spec in TOP_BUTTONS do
		local button = Instance.new("TextButton")
		button.Name = spec.name .. "Button"
		button.LayoutOrder = i
		button.Size = UDim2.fromOffset(230, 64)
		button.BackgroundColor3 = spec.tint
		button.AutoButtonColor = false
		button.Text = ""
		corner(button, 10)
		stroke(button, spec.accent, 3)

		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 120, 120))
		grad.Parent = button

		label({
			Name = "Icon",
			Text = spec.icon,
			Size = UDim2.fromOffset(52, 44),
			Position = UDim2.fromOffset(20, 10),
			TextColor3 = spec.accent,
		}, button)
		local title = label({
			Name = "Title",
			Text = spec.name,
			Size = UDim2.new(1, -90, 0, 40),
			Position = UDim2.fromOffset(80, 12),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, button)
		textStroke(title)

		-- Accent underline strip (bold anime-style highlight)
		local strip = Instance.new("Frame")
		strip.Name = "Strip"
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.Position = UDim2.new(0.5, 0, 1, 4)
		strip.Size = UDim2.new(0.8, 0, 0, 4)
		strip.BackgroundColor3 = spec.accent
		strip.BorderSizePixel = 0
		corner(strip, 2)
		strip.Parent = button

		button.Parent = bar
	end
end

------------------------------------------------------------------ left menu + panels

local MENU = {
	{ name = "Inventory", icon = "🃏", accent = Color3.fromRGB(170, 110, 255) },
	{ name = "Shop", icon = "🛒", accent = Color3.fromRGB(255, 196, 46) },
	{ name = "Store", icon = "💎", accent = Color3.fromRGB(80, 230, 140) },
}

local SHOP_ITEMS = {
	{ "Luck Potion", "🍀", "$500" },
	{ "Cash Potion", "💰", "$750" },
	{ "Speed Boost", "⚡", "$300" },
	{ "Extra Stand Pad", "⭐", "$2,500" },
}

local STORE_ITEMS = {
	{ "2x Cash", "💵", "R$ 129" },
	{ "2x Luck", "🍀", "R$ 199" },
	{ "VIP", "👑", "R$ 299" },
	{ "Skip Timers", "⏩", "R$ 49" },
}

local function buildMenuButtons(gui: ScreenGui)
	local menu = Instance.new("Frame")
	menu.Name = "LeftMenu"
	menu.AnchorPoint = Vector2.new(0, 0.5)
	menu.Position = UDim2.new(0, 14, 0.5, 0)
	menu.Size = UDim2.fromOffset(92, 3 * 92 + 2 * 12)
	menu.BackgroundTransparency = 1
	menu.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = menu

	for i, spec in MENU do
		local button = Instance.new("TextButton")
		button.Name = spec.name .. "Button"
		button.LayoutOrder = i
		button.Size = UDim2.fromOffset(92, 92)
		button.BackgroundColor3 = DARK
		button.AutoButtonColor = false
		button.Text = ""
		corner(button, 16)
		stroke(button, spec.accent, 3)
		label({
			Name = "Icon",
			Text = spec.icon,
			Size = UDim2.new(1, -24, 0, 50),
			Position = UDim2.fromOffset(12, 8),
		}, button)
		local title = label({
			Name = "Title",
			Text = spec.name,
			Size = UDim2.new(1, -8, 0, 24),
			Position = UDim2.new(0, 4, 1, -30),
			TextColor3 = spec.accent,
		}, button)
		textStroke(title)
		button.Parent = menu
	end
end

local function itemCard(parent: Instance, name: string, icon: string, price: string, accent: Color3, order: number)
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = order
	card.BackgroundColor3 = Color3.fromRGB(44, 32, 70)
	corner(card, 12)
	stroke(card, accent, 2)
	label({ Name = "Icon", Text = icon, Size = UDim2.new(1, 0, 0.45, 0), Position = UDim2.fromScale(0, 0.06) }, card)
	local n = label({
		Name = "ItemName",
		Text = name,
		Size = UDim2.new(1, -10, 0.18, 0),
		Position = UDim2.new(0, 5, 0.5, 0),
	}, card)
	textStroke(n)
	local buy = Instance.new("TextButton")
	buy.Name = "BuyButton"
	buy.AnchorPoint = Vector2.new(0.5, 1)
	buy.Position = UDim2.new(0.5, 0, 1, -8)
	buy.Size = UDim2.new(0.8, 0, 0.22, 0)
	buy.BackgroundColor3 = accent
	buy.Font = FONT
	buy.TextScaled = true
	buy.TextColor3 = TEXT
	buy.Text = price
	buy:SetAttribute("Item", name)
	corner(buy, 8)
	textStroke(buy)
	buy.Parent = card
	card.Parent = parent
end

local function buildPanel(gui: ScreenGui, spec): Frame
	local panel = Instance.new("Frame")
	panel.Name = spec.name .. "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromOffset(600, 400)
	panel.BackgroundColor3 = DARK
	panel.Visible = false
	corner(panel, 18)
	stroke(panel, spec.accent, 4)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = spec.accent
	corner(header, 18)
	header.Parent = panel
	-- square off the header's bottom corners
	local filler = Instance.new("Frame")
	filler.BorderSizePixel = 0
	filler.BackgroundColor3 = spec.accent
	filler.Position = UDim2.new(0, 0, 1, -18)
	filler.Size = UDim2.new(1, 0, 0, 18)
	filler.Parent = header

	local title = label({
		Name = "Title",
		Text = spec.icon .. "  " .. string.upper(spec.name),
		Size = UDim2.new(1, -120, 0, 40),
		Position = UDim2.fromOffset(20, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	}, header)
	textStroke(title)

	local close = Instance.new("TextButton")
	close.Name = "CloseButton"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Size = UDim2.fromOffset(40, 40)
	close.BackgroundColor3 = Color3.fromRGB(230, 60, 80)
	close.Font = FONT
	close.TextScaled = true
	close.TextColor3 = TEXT
	close.Text = "X"
	close.ZIndex = 2
	corner(close, 10)
	textStroke(close)
	close.Parent = header

	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(16, 70)
	content.Size = UDim2.new(1, -32, 1, -86)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 6
	content.ScrollBarImageColor3 = spec.accent
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.Parent = panel

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(126, 150)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = content

	if spec.name == "Inventory" then
		local empty = label({
			Name = "EmptyText",
			Text = "No Stand users yet!\nOpen card packs to collect them.",
			Size = UDim2.new(1, -40, 0, 70),
			Position = UDim2.new(0, 20, 0.5, -10),
			TextColor3 = Color3.fromRGB(210, 190, 255),
		}, panel)
		textStroke(empty)
	elseif spec.name == "Shop" then
		for i, item in SHOP_ITEMS do
			itemCard(content, item[1], item[2], item[3], spec.accent, i)
		end
	elseif spec.name == "Store" then
		for i, item in STORE_ITEMS do
			itemCard(content, item[1], item[2], item[3], spec.accent, i)
		end
	end

	panel.Parent = gui
	return panel
end

local function buildCashDisplay(gui: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "CashDisplay"
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.new(1, -16, 1, -16)
	frame.Size = UDim2.fromOffset(220, 56)
	frame.BackgroundColor3 = DARK
	corner(frame, 12)
	stroke(frame, Color3.fromRGB(80, 230, 140), 3)
	local amount = label({
		Name = "Amount",
		Text = "💵 $0",
		Size = UDim2.new(1, -20, 1, -12),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Color3.fromRGB(120, 255, 150),
	}, frame)
	textStroke(amount)
	frame.Parent = gui
end

------------------------------------------------------------------ build / wire

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "MainHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buildTopBar(gui)
	buildMenuButtons(gui)
	for _, spec in MENU do
		buildPanel(gui, spec)
	end
	buildCashDisplay(gui)
	gui.Parent = playerGui
	return gui
end

local function wire(gui: ScreenGui)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local teleport = remotes:WaitForChild("Teleport") :: RemoteEvent

	local topBar = gui:WaitForChild("TopBar")
	for _, spec in TOP_BUTTONS do
		local button = topBar:FindFirstChild(spec.name .. "Button") :: TextButton?
		if button then
			hoverBounce(button)
			button.Activated:Connect(function()
				teleport:FireServer(spec.name)
			end)
		end
	end

	local panels: { Frame } = {}
	for _, spec in MENU do
		local panel = gui:FindFirstChild(spec.name .. "Panel") :: Frame?
		if panel then
			table.insert(panels, panel)
		end
	end
	local function openOnly(target: Frame?)
		for _, p in panels do
			p.Visible = (p == target) and not p.Visible
		end
	end

	local menu = gui:WaitForChild("LeftMenu")
	for _, spec in MENU do
		local button = menu:FindFirstChild(spec.name .. "Button") :: TextButton?
		local panel = gui:FindFirstChild(spec.name .. "Panel") :: Frame?
		if button and panel then
			hoverBounce(button)
			button.Activated:Connect(function()
				openOnly(panel)
			end)
			local close = panel:FindFirstChild("CloseButton", true) :: TextButton?
			if close then
				close.Activated:Connect(function()
					panel.Visible = false
				end)
			end
			for _, desc in panel:GetDescendants() do
				if desc:IsA("TextButton") and desc.Name == "BuyButton" then
					desc.Activated:Connect(function()
						-- Purchasing is not implemented yet; items are placeholders.
						print(("[%s] %s selected (coming soon)"):format(spec.name, tostring(desc:GetAttribute("Item"))))
					end)
				end
			end
		end
	end

	-- Cash display follows leaderstats.Cash
	local cashDisplay = gui:FindFirstChild("CashDisplay")
	local amount = cashDisplay and cashDisplay:FindFirstChild("Amount") :: TextLabel?
	task.spawn(function()
		local leaderstats = player:WaitForChild("leaderstats")
		local cash = leaderstats:WaitForChild("Cash") :: IntValue
		local function update()
			if amount then
				amount.Text = "💵 $" .. tostring(cash.Value)
			end
		end
		cash.Changed:Connect(update)
		update()
	end)
end

function HUD.start()
	local gui: ScreenGui
	if StarterGui:FindFirstChild("MainHUD") then
		gui = playerGui:WaitForChild("MainHUD") :: ScreenGui
	else
		gui = build()
	end
	wire(gui)
end

return HUD
