-- The editable layout and icons are in StarterGui.MainHUD in JJBAF.rbxl.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUD = {}

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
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
		gui.TopBar.Fit.Scale = math.min(1, (size.X - 32) / 720, size.Y / 450)
		gui.LeftMenu.Fit.Scale = math.min(0.94, size.Y / 590, size.X / 534)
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
