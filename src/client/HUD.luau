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
local MENU = { "Inventory", "Shop", "Store" }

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
		gui.LeftMenu.Fit.Scale = math.min(0.78, size.Y / 700, size.X / 620)
		gui.LeftMenu.Position = UDim2.new(0, 12, touch and 0.42 or 0.5, 0)
		gui.CashDisplay.Fit.Scale = math.min(1, size.X / 510, size.Y / 420)
		gui.CashDisplay.Position = touch and UDim2.new(0.5, 0, 1, -8) or UDim2.new(1, -16, 1, -16)
		gui.CashDisplay.AnchorPoint = Vector2.new(touch and 0.5 or 1, 1)
		local menuOpen = false
		for _, name in MENU do
			local panel = gui[name .. "Panel"]
			menuOpen = menuOpen or panel.Visible
			panel.Fit.Scale = math.min(1, (size.X - 28) / 600, size.Y / 360)
			panel.Position = UDim2.fromScale(0.5, compact and 0.5 or 0.52)
		end
		-- Keep controls out from under an open panel on smaller screens.
		gui.TopBar.Visible = not (menuOpen and compact)
		gui.LeftMenu.Visible = not (menuOpen and size.X < 830)
		gui.CashDisplay.Visible = not (menuOpen and compact)
	end

	for _, name in MENU do
		gui[name .. "Panel"]:GetPropertyChangedSignal("Visible"):Connect(fit)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
	fit()
end

local function wire(gui: ScreenGui)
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
	task.spawn(function()
		local leaderstats = player:WaitForChild("leaderstats")
		local cash = leaderstats:WaitForChild("Cash") :: IntValue
		local function update()
			if amount then
				amount.Text = "$" .. tostring(cash.Value)
			end
		end
		cash.Changed:Connect(update)
		update()
	end)
end

function HUD.start()
	wire(playerGui:WaitForChild("MainHUD") :: ScreenGui)
end

return HUD
