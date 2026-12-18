-- The editable layout and icons are in StarterGui.MainHUD in JJBAF.rbxl.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUD = {}

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Atlas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Atlas"))
local Upgrades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Upgrades"))
local MENU = { "Inventory", "Shop", "Store", "Upgrades", "Rewards" }

local function hoverBounce(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.035 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.94 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.035 }):Play()
	end)
end

local function fitToScreen(gui: ScreenGui)
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local compact = size.Y < 470
		gui.TopBar.Fit.Scale = math.min(0.76, (size.X - 32) / 920, size.Y / 620)
		gui.LeftMenu.Fit.Scale = math.min(0.66, size.Y / 780, size.X / 620)
		gui.LeftMenu.Position = UDim2.new(0, 12, touch and 0.44 or 0.5, 0)
		gui.CashDisplay.Fit.Scale = math.min(1, size.X / 510, size.Y / 420)
		gui.CashDisplay.Position = touch and UDim2.new(0.5, 0, 1, -8) or UDim2.new(1, -16, 1, -16)
		gui.CashDisplay.AnchorPoint = Vector2.new(touch and 0.5 or 1, 1)
		local multDisplay = gui:FindFirstChild("MultiplierDisplay") :: Frame?
		if multDisplay then
			local multFit = multDisplay:FindFirstChild("Fit") :: UIScale?
			if multFit then
				multFit.Scale = gui.CashDisplay.Fit.Scale
			end
			multDisplay.Position = touch and UDim2.new(0.5, 0, 1, -64) or UDim2.new(1, -16, 1, -72)
			multDisplay.AnchorPoint = Vector2.new(touch and 0.5 or 1, 1)
		end
		local menuOpen = false
		for _, name in MENU do
			local panel = gui:FindFirstChild(name .. "Panel") :: Frame?
			if panel then
				menuOpen = menuOpen or panel.Visible
				panel.Fit.Scale = math.min(1, (size.X - 28) / 600, size.Y / 380)
				panel.Position = UDim2.fromScale(0.5, compact and 0.5 or 0.52)
			end
		end
		-- Keep controls out from under an open panel on smaller screens.
		gui.TopBar.Visible = not (menuOpen and compact)
		gui.LeftMenu.Visible = not (menuOpen and size.X < 830)
		gui.CashDisplay.Visible = not (menuOpen and compact)
		if multDisplay then
			multDisplay.Visible = not (menuOpen and compact)
		end
	end

	for _, name in MENU do
		local panel = gui:FindFirstChild(name .. "Panel")
		if panel then
			panel:GetPropertyChangedSignal("Visible"):Connect(fit)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
	fit()
end

local function stylePanelFrame(panel: Frame, titleText: string, footerText: string, height: number)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromOffset(600, height)
	panel.BackgroundColor3 = Config.UI.Panel
	panel.BorderSizePixel = 0
	panel.ZIndex = 10
	panel.Visible = false

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.Frame
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = panel

	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Config.Palette.RoyalViolet:Lerp(Config.Palette.InkDeep, 0.45)
	header.BorderSizePixel = 0
	header.Parent = panel

	local hCorner = Instance.new("UICorner")
	hCorner.CornerRadius = UDim.new(0, 16)
	hCorner.Parent = header

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 8)
	title.Size = UDim2.fromOffset(320, 36)
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Config.UI.Text
	title.Text = titleText
	title.Parent = header
	local tStroke = Instance.new("UIStroke")
	tStroke.Color = Config.UI.TextStroke
	tStroke.Thickness = 2
	tStroke.Parent = title

	local close = Instance.new("TextButton")
	close.Name = "CloseButton"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.5, 0)
	close.Size = UDim2.fromOffset(34, 34)
	close.BackgroundColor3 = Config.Palette.Crimson
	close.Font = Enum.Font.FredokaOne
	close.TextSize = 20
	close.TextColor3 = Config.Palette.OffWhite
	close.Text = "X"
	close.Parent = header
	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 10)
	cCorner.Parent = close
	local cStroke = Instance.new("UIStroke")
	cStroke.Color = Config.UI.Frame
	cStroke.Thickness = 2
	cStroke.Parent = close

	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(16, 62)
	content.Size = UDim2.new(1, -32, 1, -96)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 6
	content.ScrollBarImageColor3 = Config.UI.Frame
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.Parent = panel

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Position = UDim2.new(0.5, 0, 1, -8)
	footer.Size = UDim2.new(1, -32, 0, 20)
	footer.Font = Enum.Font.FredokaOne
	footer.TextSize = 14
	footer.TextColor3 = Config.Palette.Lavender
	footer.Text = footerText
	footer.Parent = panel

	return header, content, footer
end

local function ensureLeftButton(menu: Frame, name: string, label: string, iconId: string, bgColor: Color3, order: number)
	local existing = menu:FindFirstChild(name .. "Button")
	if existing and existing:IsA("TextButton") then
		return existing
	end
	local btn = Instance.new("TextButton")
	btn.Name = name .. "Button"
	btn.LayoutOrder = order
	btn.Size = UDim2.fromOffset(92, 92)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Parent = menu

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.Frame
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(bgColor:Lerp(Color3.new(1, 1, 1), 0.16), bgColor:Lerp(Config.Palette.Ink, 0.35))
	grad.Parent = btn

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 10)
	icon.Size = UDim2.fromOffset(44, 44)
	icon.Image = iconId
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = btn

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 1)
	title.Position = UDim2.new(0.5, 0, 1, -8)
	title.Size = UDim2.new(1, -8, 0, 22)
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 15
	title.TextColor3 = Config.Palette.OffWhite
	title.Text = label
	title.Parent = btn
	local tStroke = Instance.new("UIStroke")
	tStroke.Color = Config.UI.TextStroke
	tStroke.Thickness = 2
	tStroke.Parent = title

	return btn
end

local function buildExtraUI(gui: ScreenGui)
	local leftMenu = gui:WaitForChild("LeftMenu") :: Frame
	local upgradesBtn = ensureLeftButton(leftMenu, "Upgrades", "Upgrades", "rbxassetid://124300905660565", Color3.fromHex("1E5F8A"), 5)
	local rewardsBtn = ensureLeftButton(leftMenu, "Rewards", "Rewards", "rbxassetid://122416766679510", Color3.fromHex("8A1E68"), 6)

	local badge = rewardsBtn:FindFirstChild("ReadyBadge") :: TextLabel?
	if not badge then
		badge = Instance.new("TextLabel")
		badge.Name = "ReadyBadge"
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -4, 0, 4)
		badge.Size = UDim2.fromOffset(46, 18)
		badge.BackgroundColor3 = Config.Palette.Lime
		badge.Font = Enum.Font.FredokaOne
		badge.TextSize = 11
		badge.TextColor3 = Config.Palette.Ink
		badge.Text = "READY"
		badge.Visible = false
		badge.ZIndex = 3
		badge.Parent = rewardsBtn
		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 6)
		bCorner.Parent = badge
	end

	if not gui:FindFirstChild("MultiplierDisplay") then
		local mult = Instance.new("Frame")
		mult.Name = "MultiplierDisplay"
		mult.AnchorPoint = Vector2.new(1, 1)
		mult.Position = UDim2.new(1, -16, 1, -72)
		mult.Size = UDim2.fromOffset(204, 34)
		mult.BackgroundColor3 = Config.UI.Panel
		mult.BorderSizePixel = 0
		mult.Parent = gui

		local mCorner = Instance.new("UICorner")
		mCorner.CornerRadius = UDim.new(0, 10)
		mCorner.Parent = mult
		local mStroke = Instance.new("UIStroke")
		mStroke.Color = Config.UI.Frame
		mStroke.Thickness = 2
		mStroke.Parent = mult
		local mFit = Instance.new("UIScale")
		mFit.Name = "Fit"
		mFit.Parent = mult

		local luckLbl = Instance.new("TextLabel")
		luckLbl.Name = "LuckLabel"
		luckLbl.BackgroundTransparency = 1
		luckLbl.Position = UDim2.fromOffset(8, 0)
		luckLbl.Size = UDim2.new(0.5, -10, 1, 0)
		luckLbl.Font = Enum.Font.FredokaOne
		luckLbl.TextSize = 14
		luckLbl.TextColor3 = Color3.fromHex("77EA60")
		luckLbl.Text = "LUCK 1.00x"
		luckLbl.Parent = mult

		local cashLbl = Instance.new("TextLabel")
		cashLbl.Name = "CashLabel"
		cashLbl.BackgroundTransparency = 1
		cashLbl.Position = UDim2.new(0.5, 2, 0, 0)
		cashLbl.Size = UDim2.new(0.5, -10, 1, 0)
		cashLbl.Font = Enum.Font.FredokaOne
		cashLbl.TextSize = 14
		cashLbl.TextColor3 = Config.UI.Text
		cashLbl.Text = "CASH 1.00x"
		cashLbl.Parent = mult
	end

	if not gui:FindFirstChild("UpgradesPanel") then
		local upPanel = Instance.new("Frame")
		upPanel.Name = "UpgradesPanel"
		local _, content = stylePanelFrame(upPanel, "UPGRADES", "Permanent Stand & Farm Upgrades", 402)
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = content
		upPanel.Parent = gui
	end

	if not gui:FindFirstChild("RewardsPanel") then
		local rwPanel = Instance.new("Frame")
		rwPanel.Name = "RewardsPanel"
		local header, content = stylePanelFrame(rwPanel, "PLAYTIME REWARDS", "Stay in the server to unlock all 12 gifts", 376)

		local claimAll = Instance.new("TextButton")
		claimAll.Name = "ClaimAllButton"
		claimAll.AnchorPoint = Vector2.new(1, 0.5)
		claimAll.Position = UDim2.new(1, -56, 0.5, 0)
		claimAll.Size = UDim2.fromOffset(104, 32)
		claimAll.BackgroundColor3 = Config.Palette.GoldBright
		claimAll.Font = Enum.Font.FredokaOne
		claimAll.TextSize = 15
		claimAll.TextColor3 = Config.Palette.Ink
		claimAll.Text = "Claim All"
		claimAll.Parent = header
		local caCorner = Instance.new("UICorner")
		caCorner.CornerRadius = UDim.new(0, 8)
		caCorner.Parent = claimAll

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(134, 84)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = content
		rwPanel.Parent = gui
	end

	if not gui:FindFirstChild("ToastBanner") then
		local toast = Instance.new("Frame")
		toast.Name = "ToastBanner"
		toast.AnchorPoint = Vector2.new(0.5, 0)
		toast.Position = UDim2.new(0.5, 0, 0, 74)
		toast.Size = UDim2.fromOffset(440, 38)
		toast.BackgroundColor3 = Config.UI.Panel
		toast.BorderSizePixel = 0
		toast.Visible = false
		toast.ZIndex = 20
		toast.Parent = gui
		local tCorner = Instance.new("UICorner")
		tCorner.CornerRadius = UDim.new(0, 10)
		tCorner.Parent = toast
		local tStroke = Instance.new("UIStroke")
		tStroke.Color = Config.UI.Frame
		tStroke.Thickness = 2
		tStroke.Parent = toast
		local tLabel = Instance.new("TextLabel")
		tLabel.Name = "Message"
		tLabel.BackgroundTransparency = 1
		tLabel.Position = UDim2.fromOffset(12, 0)
		tLabel.Size = UDim2.new(1, -24, 1, 0)
		tLabel.Font = Enum.Font.FredokaOne
		tLabel.TextSize = 16
		tLabel.TextColor3 = Config.UI.Text
		tLabel.Text = ""
		tLabel.TextTruncate = Enum.TextTruncate.AtEnd
		tLabel.Parent = toast
	end

	return upgradesBtn, rewardsBtn
end

local function wire(gui: ScreenGui)
	buildExtraUI(gui)
	fitToScreen(gui)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local teleport = remotes:WaitForChild("Teleport") :: RemoteEvent

	local topBar = gui:WaitForChild("TopBar")
	local lastTeleportAt = -Config.TELEPORT_COOLDOWN
	for _, name in Config.TeleportTargets do
		local button = topBar:FindFirstChild(name .. "Button") :: TextButton?
		if button then
			hoverBounce(button)
			button.Activated:Connect(function()
				for _, panelName in MENU do
					gui[panelName .. "Panel"].Visible = false
				end
				local now = os.clock()
				if now - lastTeleportAt < Config.TELEPORT_COOLDOWN then
					return
				end
				lastTeleportAt = now
				teleport:FireServer(name)
			end)
		end
	end

	local panels: { Frame } = {}
	for _, name in MENU do
		local panel = gui:FindFirstChild(name .. "Panel") :: Frame?
		if panel then
			table.insert(panels, panel)
		end
	end
	local function openOnly(target: Frame?)
		for _, p in panels do
			p.Visible = (p == target) and not p.Visible
		end
	end

	local function wirePreviewButtons(panel: Frame, panelTitle: string)
		local content = panel:FindFirstChild("Content")
		local footer = panel:FindFirstChildOfClass("TextLabel")
		local defaultFooter = footer and footer.Text or ""
		local noticeToken = 0
		if not content then
			return
		end
		for _, card in content:GetChildren() do
			local previewBtn = card:FindFirstChild("PreviewPrice")
			if previewBtn and previewBtn:IsA("GuiButton") then
				hoverBounce(previewBtn)
				local itemLabel = card:FindFirstChild("ItemName")
				local itemName = if itemLabel and itemLabel:IsA("TextLabel") then itemLabel.Text else card.Name
				previewBtn.Activated:Connect(function()
					local priceText = if previewBtn:IsA("TextButton") then previewBtn.Text else ""
					print(string.format("[%s] Preview only: %s (%s) - purchases coming soon", panelTitle, itemName, priceText))
					if footer then
						noticeToken += 1
						local myToken = noticeToken
						footer.Text = string.format("%s (%s) • Purchases coming soon", itemName, priceText)
						task.delay(1.6, function()
							if noticeToken == myToken and footer.Parent then
								footer.Text = defaultFooter
							end
						end)
					end
				end)
			end
		end
	end

	local menu = gui:WaitForChild("LeftMenu")
	for _, name in MENU do
		local button = menu:FindFirstChild(name .. "Button") :: TextButton?
		local panel = gui:FindFirstChild(name .. "Panel") :: Frame?
		if button and panel then
			hoverBounce(button)
			button.Activated:Connect(function()
				openOnly(panel)
			end)
			local close = panel:FindFirstChild("CloseButton", true) :: TextButton?
			if close then
				hoverBounce(close)
				close.Activated:Connect(function()
					panel.Visible = false
				end)
			end
			if name == "Shop" or name == "Store" then
				wirePreviewButtons(panel, name)
			end
		end
	end

	-- Inventory panel follows player.OwnedStands
	local invPanel = gui:FindFirstChild("InventoryPanel") :: Frame?
	if invPanel then
		local content = invPanel:FindFirstChild("Content") :: ScrollingFrame?
		local emptyText = invPanel:FindFirstChild("EmptyText") :: TextLabel?
		local emptyGlyph = invPanel:FindFirstChild("Glyph") :: Frame?
		local header = invPanel:FindFirstChild("Header")
		local countLabel: TextLabel? = nil
		if header then
			for _, child in header:GetChildren() do
				if child:IsA("Frame") then
					local tl = child:FindFirstChildOfClass("TextLabel")
					if tl then
						countLabel = tl
						break
					end
				end
			end
		end
		local farmRemote = ReplicatedStorage:WaitForChild("Farm") :: RemoteEvent

		local cargo = invPanel:WaitForChild("Cargo") :: TextLabel
		local function updateCargo()
			local value = player:GetAttribute("CrateValue") or 0
			local status = player:GetAttribute("CrateStatus") or ""
			cargo.Visible = value > 0
			cargo.Text = "★   Crate   •   $" .. value .. "   •   " .. status
			if content then
				local y = value > 0 and 94 or 70
				content.Position = UDim2.fromOffset(16, y)
				content.Size = UDim2.new(1,-32,1,-y-16)
			end
		end
		player:GetAttributeChangedSignal("CrateValue"):Connect(updateCargo)
		player:GetAttributeChangedSignal("CrateStatus"):Connect(updateCargo)
		updateCargo()

		local function showSlot(btn: TextButton, slot: number)
			btn.BackgroundColor3 = slot > 0 and Color3.fromRGB(122, 245, 160) or Color3.fromRGB(255, 196, 46)
			btn.Text = slot > 0 and ("SLOT " .. slot) or "EQUIP"
		end

		local function rebuildInventory()
			if not content then return end
			for _, child in content:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			local owned = player:FindFirstChild("OwnedStands")
			local entries = {}
			if owned then
				for _, node in owned:GetChildren() do
					local idx = tonumber(node.Name)
					local fam = node:GetAttribute("Family")
					local var = node:GetAttribute("Variant")
					local frm = node:GetAttribute("Form")
					local slt = node:GetAttribute("Slot") or 0
					if idx and fam and var and frm and Atlas.parts[fam] and Atlas.forms[frm] then
						table.insert(entries, { idx = idx, family = fam, variant = var, form = frm, slot = slt })
					end
				end
			end
			table.sort(entries, function(a, b)
				local first = Atlas.rate(a.family,a.form)
				local second = Atlas.rate(b.family,b.form)
				if first~=second then return first>second end
				return a.idx < b.idx
			end)
			if countLabel then
				countLabel.Text = #entries .. (#entries == 1 and "  STAND" or "  STANDS")
			end
			local isEmpty = #entries == 0
			if emptyText then emptyText.Visible = isEmpty end
			if emptyGlyph then emptyGlyph.Visible = isEmpty end

			for order, item in entries do
				local famData = Atlas.parts[item.family]
				local formData = Atlas.forms[item.form]
				local duo = famData[3][item.variant]
				local accent = Color3.fromHex(formData[2])
				local famColor = Color3.fromHex(famData[2])

				local card = Instance.new("Frame")
				card.Name = "Stand_" .. item.idx
				card.LayoutOrder = order
				card.BackgroundColor3 = Color3.fromRGB(44, 32, 70)
				card.BorderSizePixel = 0

				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 12)
				corner.Parent = card

				local stroke = Instance.new("UIStroke")
				stroke.Thickness = 2
				stroke.Color = accent
				stroke.Parent = card

				if item.form > 1 then
					local tier = formData.tier
					local isHigh = tier == "Transcendent" or tier == "Divine" or tier == "Exclusive" or tier == "Fusion"
					local gradient = Instance.new("UIGradient")
					if tier == "Transcendent" then
						gradient.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 10, 42)),
							ColorSequenceKeypoint.new(0.35, accent:Lerp(Color3.new(1, 1, 1), 0.15)),
							ColorSequenceKeypoint.new(0.65, Color3.fromRGB(38, 14, 72)),
							ColorSequenceKeypoint.new(1, accent:Lerp(Color3.new(0, 0, 0), 0.25)),
						})
					elseif isHigh then
						gradient.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 12, 46)),
							ColorSequenceKeypoint.new(0.5, accent:Lerp(Color3.new(0, 0, 0), 0.18)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 12, 58)),
						})
					else
						gradient.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 14, 51)),
							ColorSequenceKeypoint.new(0.5, accent:Lerp(Color3.new(0, 0, 0), 0.36)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(29, 14, 63)),
						})
					end
					card.BackgroundColor3 = Color3.new(1, 1, 1)
					gradient.Rotation = tier == "Transcendent" and 45 or 35
					gradient.Offset = Vector2.new(-0.54, 0)
					gradient.Parent = card
					local period = tier == "Transcendent" and 0.85 or isHigh and 1.35 or 2.3
					TweenService:Create(gradient, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.54, 0) }):Play()
					if isHigh then
						stroke.Thickness = tier == "Transcendent" and 3 or 2.5
						TweenService:Create(stroke, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = accent:Lerp(Color3.new(1, 1, 1), 0.65) }):Play()
					end
				end

				local mutLabel = Instance.new("TextLabel")
				mutLabel.BackgroundTransparency = 1
				mutLabel.Position = UDim2.fromOffset(6, 6)
				mutLabel.Size = UDim2.new(1, -12, 0, 18)
				mutLabel.Font = Enum.Font.FredokaOne
				mutLabel.TextScaled = true
				mutLabel.TextColor3 = accent
				mutLabel.Text = formData[1] .. " ×" .. formData[3]
				mutLabel.Parent = card
				local mutInk = Instance.new("UIStroke")
				mutInk.Thickness = 1.5
				mutInk.Color = Color3.fromRGB(16, 12, 28)
				mutInk.Parent = mutLabel

				local standLabel = Instance.new("TextLabel")
				standLabel.BackgroundTransparency = 1
				standLabel.Position = UDim2.fromOffset(6, 26)
				standLabel.Size = UDim2.new(1, -12, 0, 28)
				standLabel.Font = Enum.Font.FredokaOne
				standLabel.TextScaled = true
				standLabel.TextWrapped = true
				standLabel.TextColor3 = Color3.new(1, 1, 1)
				standLabel.Text = duo[1]
				standLabel.Parent = card
				local stInk = Instance.new("UIStroke")
				stInk.Thickness = 1.5
				stInk.Color = Color3.fromRGB(16, 12, 28)
				stInk.Parent = standLabel

				local userLabel = Instance.new("TextLabel")
				userLabel.BackgroundTransparency = 1
				userLabel.Position = UDim2.fromOffset(6, 56)
				userLabel.Size = UDim2.new(1, -12, 0, 18)
				userLabel.Font = Enum.Font.FredokaOne
				userLabel.TextScaled = true
				userLabel.TextColor3 = Color3.fromRGB(220, 214, 240)
				userLabel.Text = duo[2]
				userLabel.Parent = card

				local famLabel = Instance.new("TextLabel")
				famLabel.BackgroundTransparency = 1
				famLabel.Position = UDim2.fromOffset(6, 76)
				famLabel.Size = UDim2.new(1, -12, 0, 18)
				famLabel.Font = Enum.Font.FredokaOne
				famLabel.TextScaled = true
				famLabel.TextColor3 = famColor
				famLabel.Text = famData[1].." • $"..string.format("%.2f",Atlas.rate(item.family,item.form,player.Discoveries:GetAttribute("Claims"))).."/s"
				famLabel.Parent = card

				local btn = Instance.new("TextButton")
				btn.Name = "EquipButton"
				btn.AnchorPoint = Vector2.new(0.5, 1)
				btn.Position = UDim2.new(0.5, 0, 1, -8)
				btn.Size = UDim2.fromOffset(106, 30)
				btn.Font = Enum.Font.FredokaOne
				btn.TextScaled = true
				btn.TextColor3 = Color3.fromRGB(24, 20, 48)
				showSlot(btn, item.slot)
				btn.AutoButtonColor = true
				btn.Parent = card
				local btnCorner = Instance.new("UICorner")
				btnCorner.CornerRadius = UDim.new(0, 8)
				btnCorner.Parent = btn

				hoverBounce(btn)
				btn.Activated:Connect(function()
					farmRemote:FireServer("EquipUnit", item.idx)
				end)

				card.Parent = content
			end
		end

		local queued = false
		local function queueRebuild()
			if queued or not invPanel.Visible then return end
			queued = true
			task.defer(function()
				queued = false
				rebuildInventory()
			end)
		end
		invPanel:GetPropertyChangedSignal("Visible"):Connect(queueRebuild)
		task.spawn(function()
			local owned = player:WaitForChild("OwnedStands")
			local function watchNode(node: Instance)
				node.AttributeChanged:Connect(function(attribute)
					if not invPanel.Visible then return end
					-- Slot changes don't affect income order. Keep the grid and scroll position.
					if attribute == "Slot" and content then
						local card = content:FindFirstChild("Stand_" .. node.Name)
						local button = card and card:FindFirstChild("EquipButton")
						if button and button:IsA("TextButton") then
							showSlot(button, node:GetAttribute("Slot") or 0)
							return
						end
					end
					queueRebuild()
				end)
			end
			owned.ChildAdded:Connect(function(child)
				watchNode(child)
				queueRebuild()
			end)
			owned.ChildRemoved:Connect(queueRebuild)
			for _, child in owned:GetChildren() do
				watchNode(child)
			end
			queueRebuild()
		end)
	end

	-- Cash display follows leaderstats.Cash
	local cashDisplay = gui:FindFirstChild("CashDisplay")
	local amount = cashDisplay and cashDisplay:FindFirstChild("Amount") :: TextLabel?
	local multDisplay = gui:FindFirstChild("MultiplierDisplay")
	local luckLabel = multDisplay and multDisplay:FindFirstChild("LuckLabel") :: TextLabel?
	local cashMultLabel = multDisplay and multDisplay:FindFirstChild("CashLabel") :: TextLabel?

	local function updateMultipliers()
		if luckLabel then
			local l = player:GetAttribute("LuckMult") or 1
			luckLabel.Text = string.format("LUCK %.2fx", l)
		end
		if cashMultLabel then
			local c = player:GetAttribute("CashMult") or 1
			cashMultLabel.Text = string.format("CASH %.2fx", c)
		end
	end
	player:GetAttributeChangedSignal("LuckMult"):Connect(updateMultipliers)
	player:GetAttributeChangedSignal("CashMult"):Connect(updateMultipliers)
	updateMultipliers()

	-- Toast banner for server notifications
	local toast = gui:FindFirstChild("ToastBanner") :: Frame?
	local toastMsg = toast and toast:FindFirstChild("Message") :: TextLabel?
	local toastToken = 0
	local farmRemote = ReplicatedStorage:WaitForChild("Farm") :: RemoteEvent
	farmRemote.OnClientEvent:Connect(function(msg)
		if type(msg) ~= "string" or msg == "OpenLab" or not toast or not toastMsg then
			return
		end
		toastToken += 1
		local myToken = toastToken
		toastMsg.Text = msg
		toast.Visible = true
		task.delay(3.2, function()
			if toastToken == myToken and toast.Parent then
				toast.Visible = false
			end
		end)
	end)

	-- Upgrades panel
	local upPanel = gui:FindFirstChild("UpgradesPanel") :: Frame?
	local upContent = upPanel and upPanel:FindFirstChild("Content") :: ScrollingFrame?
	local upRows: { { id: string, title: TextLabel, desc: TextLabel, btn: TextButton } } = {}
	if upContent then
		for order, track in Upgrades.Tracks do
			local row = Instance.new("Frame")
			row.Name = "Upgrade_" .. track.id
			row.LayoutOrder = order
			row.Size = UDim2.new(1, -10, 0, 54)
			row.BackgroundColor3 = Color3.fromRGB(28, 22, 48)
			row.BorderSizePixel = 0
			row.Parent = upContent
			local rCorner = Instance.new("UICorner")
			rCorner.CornerRadius = UDim.new(0, 10)
			rCorner.Parent = row
			local rStroke = Instance.new("UIStroke")
			rStroke.Color = Color3.fromHex(track.color)
			rStroke.Thickness = 1.5
			rStroke.Parent = row

			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.Position = UDim2.fromOffset(10, 9)
			icon.Size = UDim2.fromOffset(36, 36)
			icon.Image = track.icon
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Parent = row

			local titleLbl = Instance.new("TextLabel")
			titleLbl.BackgroundTransparency = 1
			titleLbl.Position = UDim2.fromOffset(56, 6)
			titleLbl.Size = UDim2.new(1, -192, 0, 22)
			titleLbl.Font = Enum.Font.FredokaOne
			titleLbl.TextSize = 17
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Config.Palette.OffWhite
			titleLbl.Text = track.name
			titleLbl.Parent = row

			local descLbl = Instance.new("TextLabel")
			descLbl.BackgroundTransparency = 1
			descLbl.Position = UDim2.fromOffset(56, 28)
			descLbl.Size = UDim2.new(1, -192, 0, 18)
			descLbl.Font = Enum.Font.FredokaOne
			descLbl.TextSize = 13
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextColor3 = Color3.fromHex(track.color)
			descLbl.Text = track.desc
			descLbl.Parent = row

			local buyBtn = Instance.new("TextButton")
			buyBtn.Name = "BuyButton"
			buyBtn.AnchorPoint = Vector2.new(1, 0.5)
			buyBtn.Position = UDim2.new(1, -10, 0.5, 0)
			buyBtn.Size = UDim2.fromOffset(118, 36)
			buyBtn.BackgroundColor3 = Config.Palette.GoldBright
			buyBtn.Font = Enum.Font.FredokaOne
			buyBtn.TextSize = 16
			buyBtn.TextColor3 = Config.Palette.Ink
			buyBtn.Text = Upgrades.formatCash(track.baseCost)
			buyBtn.Parent = row
			local bCorner = Instance.new("UICorner")
			bCorner.CornerRadius = UDim.new(0, 8)
			bCorner.Parent = buyBtn

			hoverBounce(buyBtn)
			buyBtn.Activated:Connect(function()
				farmRemote:FireServer("BuyUpgrade", track.id)
			end)
			table.insert(upRows, { id = track.id, title = titleLbl, desc = descLbl, btn = buyBtn })
		end
	end

	local function refreshUpgrades(cashVal: number)
		for _, item in upRows do
			local track = Upgrades.ById[item.id]
			local lvl = player:GetAttribute("Upgrade_" .. item.id) or 0
			item.title.Text = string.format("%s  •  Lv. %d/%d", track.name, lvl, track.maxLevel)
			item.desc.Text = track.desc
			local cost = Upgrades.cost(item.id, lvl)
			if not cost then
				item.btn.Text = "MAX"
				item.btn.BackgroundColor3 = Color3.fromRGB(90, 96, 120)
			else
				item.btn.Text = Upgrades.formatCash(cost)
				item.btn.BackgroundColor3 = if cashVal >= cost then Config.Palette.Lime else Config.Palette.GoldBright
			end
		end
	end
	for _, track in Upgrades.Tracks do
		player:GetAttributeChangedSignal("Upgrade_" .. track.id):Connect(function()
			local ls = player:FindFirstChild("leaderstats")
			local c = ls and ls:FindFirstChild("Cash") :: IntValue?
			refreshUpgrades(c and c.Value or 0)
		end)
	end

	-- Playtime Rewards panel
	local rwPanel = gui:FindFirstChild("RewardsPanel") :: Frame?
	local rwContent = rwPanel and rwPanel:FindFirstChild("Content") :: ScrollingFrame?
	local rewardsBtn = gui:FindFirstChild("LeftMenu") and gui.LeftMenu:FindFirstChild("RewardsButton")
	local readyBadge = rewardsBtn and rewardsBtn:FindFirstChild("ReadyBadge") :: TextLabel?
	local rwCards: { { reward: any, card: TextButton, status: TextLabel } } = {}
	if rwPanel then
		local claimAll = rwPanel:FindFirstChild("ClaimAllButton", true) :: TextButton?
		if claimAll then
			hoverBounce(claimAll)
			claimAll.Activated:Connect(function()
				farmRemote:FireServer("ClaimAllRewards")
			end)
		end
	end
	if rwContent then
		for order, reward in Upgrades.Rewards do
			local card = Instance.new("TextButton")
			card.Name = "Gift_" .. reward.id
			card.LayoutOrder = order
			card.BackgroundColor3 = Color3.fromRGB(30, 22, 52)
			card.BorderSizePixel = 0
			card.Text = ""
			card.AutoButtonColor = true
			card.Parent = rwContent
			local cCorner = Instance.new("UICorner")
			cCorner.CornerRadius = UDim.new(0, 10)
			cCorner.Parent = card
			local cStroke = Instance.new("UIStroke")
			cStroke.Color = Color3.fromHex(reward.color)
			cStroke.Thickness = 2
			cStroke.Parent = card

			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.Position = UDim2.fromOffset(8, 8)
			icon.Size = UDim2.fromOffset(28, 28)
			icon.Image = reward.icon
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Parent = card

			local statusLbl = Instance.new("TextLabel")
			statusLbl.BackgroundTransparency = 1
			statusLbl.Position = UDim2.fromOffset(40, 8)
			statusLbl.Size = UDim2.new(1, -46, 0, 24)
			statusLbl.Font = Enum.Font.FredokaOne
			statusLbl.TextSize = 14
			statusLbl.TextXAlignment = Enum.TextXAlignment.Right
			statusLbl.TextColor3 = Config.Palette.OffWhite
			statusLbl.Text = Upgrades.formatTime(reward.time)
			statusLbl.Parent = card

			local titleLbl = Instance.new("TextLabel")
			titleLbl.BackgroundTransparency = 1
			titleLbl.AnchorPoint = Vector2.new(0.5, 1)
			titleLbl.Position = UDim2.new(0.5, 0, 1, -8)
			titleLbl.Size = UDim2.new(1, -12, 0, 28)
			titleLbl.Font = Enum.Font.FredokaOne
			titleLbl.TextSize = 14
			titleLbl.TextWrapped = true
			titleLbl.TextColor3 = Color3.fromHex(reward.color)
			titleLbl.Text = reward.title
			titleLbl.Parent = card

			hoverBounce(card)
			card.Activated:Connect(function()
				farmRemote:FireServer("ClaimReward", reward.id)
			end)
			table.insert(rwCards, { reward = reward, card = card, status = statusLbl })
		end
	end

	task.spawn(function()
		while gui.Parent do
			local start = player:GetAttribute("SessionStart") or workspace:GetServerTimeNow()
			local elapsed = math.max(0, workspace:GetServerTimeNow() - start)
			local anyReady = false
			for _, entry in rwCards do
				local claimed = player:GetAttribute("RewardClaimed_" .. entry.reward.id) == true
				if claimed then
					entry.status.Text = "CLAIMED"
					entry.status.TextColor3 = Config.UI.Text
					entry.card.BackgroundColor3 = Color3.fromRGB(24, 34, 28)
				elseif elapsed >= entry.reward.time then
					entry.status.Text = "READY!"
					entry.status.TextColor3 = Config.Palette.Lime
					entry.card.BackgroundColor3 = Color3.fromRGB(46, 32, 68)
					anyReady = true
				else
					entry.status.Text = Upgrades.formatTime(entry.reward.time - elapsed)
					entry.status.TextColor3 = Config.Palette.OffWhite
					entry.card.BackgroundColor3 = Color3.fromRGB(30, 22, 52)
				end
			end
			if readyBadge then
				readyBadge.Visible = anyReady
			end
			task.wait(1)
		end
	end)

	task.spawn(function()
		local leaderstats = player:WaitForChild("leaderstats")
		local cash = leaderstats:WaitForChild("Cash") :: IntValue
		local function update()
			if amount then
				amount.Text = "$" .. tostring(cash.Value)
			end
			refreshUpgrades(cash.Value)
		end
		cash.Changed:Connect(update)
		update()
	end)
end

function HUD.start()
	wire(playerGui:WaitForChild("MainHUD") :: ScreenGui)
end

return HUD
