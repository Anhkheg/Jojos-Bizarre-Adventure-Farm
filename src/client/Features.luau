-- Client UI for the long-term systems: Stand level signs, the Rule Book, the daily
-- streak + Arrow Wheel, the Stand Lab, Pucci's Black Market, DIO's Tower, ZA WARUDO,
-- the hub countdown board and Robux previews. HUD registers these panels in its MENU
-- so they share its sizing and one-panel-at-a-time behaviour. The server decides
-- every outcome; this module only sends intents and draws published attributes.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local MarketplaceService = game:GetService("MarketplaceService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Atlas = require(Shared:WaitForChild("Atlas"))
local P = require(Shared:WaitForChild("Progression"))
local Products = require(Shared:WaitForChild("Products"))

local Features = {}
Features.PANELS = { "RuleBook", "Streak", "Wheel", "Lab", "Market", "Tower", "Deals" }

local gui: ScreenGui
local kit
local openOnly: (Frame?) -> ()
local remote: RemoteEvent
local FONT = Enum.Font.FredokaOne
local INK = Config.Palette.Ink
local ROW = Color3.fromRGB(28, 22, 48)

-- Small builders -------------------------------------------------------------
local function label(parent: Instance, name: string, text: string, size: number, color: Color3, pos: UDim2, sz: UDim2, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = sz
	l.Font = FONT
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = text
	if name == "Pity" or name == "StandName" then
		l.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.Parent = l
	end
	l.Parent = parent
	return l
end

local function round(parent: Instance, radius: number, strokeColor: Color3?, thickness: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	if strokeColor then
		local s = Instance.new("UIStroke")
		s.Color = strokeColor
		s.Thickness = thickness or 2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = parent
	end
end

local function box(parent: Instance, name: string, pos: UDim2, sz: UDim2, color: Color3?, stroke: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = sz
	f.BackgroundColor3 = color or ROW
	f.BorderSizePixel = 0
	f.Parent = parent
	round(f, 10, stroke, 1.5)
	return f
end

local function button(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, sz: UDim2, textSize: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = sz
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextSize = textSize or 15
	b.TextColor3 = INK
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	round(b, 8)
	if kit and kit.hoverBounce then kit.hoverBounce(b) end
	return b
end

local function bar(parent: Instance, name: string, pos: UDim2, sz: UDim2, color: Color3): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Name = name
	track.Position = pos
	track.Size = sz
	track.BackgroundColor3 = INK
	track.BorderSizePixel = 0
	track.Parent = parent
	round(track, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = track
	round(fill, 4)
	return track, fill
end

local function pct(chance: number): string
	if chance >= 1 then return string.format("%.1f%%", chance) end
	if chance >= 0.1 then return string.format("%.2f%%", chance) end
	return string.format("%.3f%%", chance)
end

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local d, h, m = s // 86400, (s % 86400) // 3600, (s % 3600) // 60
	if d > 0 then return string.format("%dd %dh %02dm", d, h, m) end
	if h > 0 then return string.format("%dh %02dm %02ds", h, m, s % 60) end
	return string.format("%d:%02d", m, s % 60)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function attr(name: string, default: any): any
	local v = player:GetAttribute(name)
	if v == nil then return default end
	return v
end

local function newPanel(name: string, title: string, footer: string, height: number): (Frame, Frame, ScrollingFrame, TextLabel)
	local panel = Instance.new("Frame")
	panel.Name = name .. "Panel"
	local header, content, foot = kit.stylePanelFrame(panel, title, footer, height)
	panel.Parent = gui
	local close = header:FindFirstChild("CloseButton") :: TextButton
	close.Activated:Connect(function() panel.Visible = false end)
	if kit.hoverBounce then kit.hoverBounce(close) end
	return panel, header, content, foot
end

local function show(name: string)
	local panel = gui:FindFirstChild(name .. "Panel") :: Frame?
	if panel and not panel.Visible and openOnly then openOnly(panel) end
end
Features.show = show

-- Event banner (center screen) -------------------------------------------------
local bannerToken = 0
local function banner(text: string, color: Color3?)
	local b = gui:FindFirstChild("EventBanner") :: Frame
	if not b then return end
	bannerToken += 1
	local mine = bannerToken
	local msg = b:FindFirstChild("Message") :: TextLabel
	msg.Text = text
	msg.TextColor3 = color or Config.UI.Text
	b.Visible = true
	b.Position = UDim2.new(0.5, 0, 0, 100)
	TweenService:Create(b, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 118) }):Play()
	task.delay(3.6, function()
		if bannerToken == mine then b.Visible = false end
	end)
end
Features.banner = banner

-- Robux preview dialog -------------------------------------------------------------
local previewing = nil
local function buildPreview()
	local d = Instance.new("Frame")
	d.Name = "PurchasePreview"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(0.5, 0.5)
	d.Size = UDim2.fromOffset(420, 236)
	d.BackgroundColor3 = Config.UI.Panel
	d.BorderSizePixel = 0
	d.Visible = false
	d.ZIndex = 30
	d.Parent = gui
	round(d, 16, Config.UI.Frame, 3)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = d
	label(d, "Kicker", "ROBUX PURCHASE  •  PREVIEW", 13, Config.Palette.Lavender, UDim2.fromOffset(18, 12), UDim2.new(1, -36, 0, 16))
	label(d, "Title", "", 22, Config.UI.Text, UDim2.fromOffset(18, 30), UDim2.new(1, -36, 0, 28))
	local desc = label(d, "Desc", "", 15, Config.Palette.OffWhite, UDim2.fromOffset(18, 62), UDim2.new(1, -36, 0, 64))
	desc.TextWrapped = true
	desc.TextTruncate = Enum.TextTruncate.None
	desc.TextYAlignment = Enum.TextYAlignment.Top
	local status = label(d, "Status", "", 13, Config.Palette.Lavender, UDim2.fromOffset(18, 130), UDim2.new(1, -36, 0, 36))
	status.TextWrapped = true
	status.TextTruncate = Enum.TextTruncate.None
	local buy = button(d, "BuyButton", "BUY", Config.Palette.GoldBright, UDim2.new(0, 18, 1, -58), UDim2.new(0.5, -24, 0, 40), 18)
	local cancel = button(d, "CancelButton", "CANCEL", Config.Palette.Lavender, UDim2.new(0.5, 6, 1, -58), UDim2.new(0.5, -24, 0, 40), 18)
	cancel.Activated:Connect(function() d.Visible = false end)
	buy.Activated:Connect(function()
		local p = previewing
		if not p then return end
		if p.key == "DoubleOffline" and attr("OfflinePending", 0) <= 0 then
			status.Text = "No welcome-back payout is waiting right now."
			return
		end
		if p.id <= 0 then
			status.Text = "Not on sale yet: create this product after publishing and put its id in Products.luau."
			return
		end
		d.Visible = false
		if p.kind == "Pass" then
			MarketplaceService:PromptGamePassPurchase(player, p.id)
		else
			MarketplaceService:PromptProductPurchase(player, p.id)
		end
	end)
	local function fitNow()
		local size = gui.AbsoluteSize
		fit.Scale = math.min(1, (size.X - 24) / 440, size.Y / 300)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitNow)
	fitNow()
end

function Features.preview(product)
	local d = gui:FindFirstChild("PurchasePreview") :: Frame?
	if not d or not product then return false end
	previewing = product
	;(d:FindFirstChild("Title") :: TextLabel).Text = product.name .. "  •  R$ " .. product.robux
	;(d:FindFirstChild("Desc") :: TextLabel).Text = product.desc
	local status = d:FindFirstChild("Status") :: TextLabel
	status.Text = if product.kind == "Pass" then "Game pass • Roblox asks you to confirm before any Robux are spent." else "Developer product • Roblox asks you to confirm before any Robux are spent."
	d.Visible = true
	return true
end

-- Store cards ("2x Cash", "VIP", ...) open the matching pass preview.
function Features.previewByName(text: string): boolean
	return Features.preview(Products.byName(text))
end

-- Rule Book -----------------------------------------------------------------------
local function buildRuleBook()
	local panel, header, content, foot = newPanel("RuleBook", "RULE BOOK", "", 400)
	;(header:FindFirstChild("Title") :: TextLabel).Size = UDim2.fromOffset(200, 36)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	local prev = button(header, "PrevButton", "‹ PREV", Config.Palette.Lavender, UDim2.new(1, -236, 0.5, -16), UDim2.fromOffset(84, 32))
	local nextB = button(header, "NextButton", "NEXT ›", Config.Palette.GoldBright, UDim2.new(1, -144, 0.5, -16), UDim2.fromOffset(84, 32))

	local pages = {}
	local function page(title: string): Frame
		local f = Instance.new("Frame")
		f.Name = "Page" .. (#pages + 1)
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.Visible = false
		f.Parent = content
		label(f, "PageTitle", title, 18, Config.UI.Text, UDim2.fromOffset(4, 0), UDim2.new(1, -8, 0, 24))
		table.insert(pages, f)
		return f
	end
	local function table4(f: Frame, heads: { string }, rows: { { any } }, rowH: number)
		local cols = { { 0, 0.36 }, { 0.36, 0.2 }, { 0.56, 0.22 }, { 0.78, 0.22 } }
		for c, h in heads do
			label(f, "Head" .. c, h, 13, Config.Palette.Lavender, UDim2.new(cols[c][1], 10, 0, 28), UDim2.new(cols[c][2], -14, 0, 16))
		end
		for i, row in rows do
			local r = box(f, "Row" .. i, UDim2.fromOffset(0, 46 + (i - 1) * (rowH + 2)), UDim2.new(1, -4, 0, rowH), ROW)
			for c = 1, 4 do
				label(r, "C" .. c, tostring(row[c]), 14, if c == 1 then row.color else Config.Palette.OffWhite,
					UDim2.new(cols[c][1], 10, 0, 0), UDim2.new(cols[c][2], -14, 1, 0))
			end
		end
	end

	local mut = page("MUTATIONS  •  Arrow Fragment rerolls")
	local rows = {}
	for _, form in Atlas.forms do
		table.insert(rows, { form[1], "×" .. form[3] .. " income", pct(form.chance), "1 in " .. math.round(form.expected), color = Color3.fromHex(form[2]):Lerp(Color3.new(1, 1, 1), 0.3) })
	end
	table4(mut, { "Mutation", "Multiplier", "Roll odds", "Average" }, rows, 20)

	local grades = page("GRADES  •  Saint's Corpse Part rerolls")
	rows = {}
	for _, g in P.Grades do
		table.insert(rows, { "Grade " .. g.id, "×" .. g.mult .. " income", pct(g.chance), "1 in " .. math.round(100 / g.chance), color = Color3.fromHex(g.color) })
	end
	table4(grades, { "Grade", "Multiplier", "Roll odds", "Average" }, rows, 22)
	label(grades, "Pity", string.format("Pity: %s guaranteed by roll %d, %s by roll %d.", P.GradePity[1].label, P.GradePity[1].goal, P.GradePity[2].label, P.GradePity[2].goal),
		13, Config.Palette.Lavender, UDim2.new(0, 4, 1, -18), UDim2.new(1, -8, 0, 16))

	local traits = page("TRAITS  •  Rokakaka Fruit rerolls")
	rows = {}
	for _, t in P.Traits do
		table.insert(rows, { t.id, "×" .. t.mult .. " income", pct(t.chance), "1 in " .. math.round(100 / t.chance), color = Color3.fromHex(t.color) })
	end
	table4(traits, { "Trait", "Multiplier", "Roll odds", "Average" }, rows, 24)
	label(traits, "Pity", string.format("Pity: %s guaranteed by roll %d, %s by roll %d.  Income = base × mutation × grade × trait × level.",
		P.TraitPity[1].label, P.TraitPity[1].goal, P.TraitPity[2].label, P.TraitPity[2].goal),
		13, Config.Palette.Lavender, UDim2.new(0, 4, 1, -18), UDim2.new(1, -8, 0, 16))

	local secret = page("???")
	local q = label(secret, "Mystery", "???", 72, Config.Palette.GoldBright, UDim2.fromOffset(0, 60), UDim2.new(1, 0, 0, 90), Enum.TextXAlignment.Center)
	local ink = Instance.new("UIStroke")
	ink.Color = Config.UI.TextStroke
	ink.Thickness = 3
	ink.Parent = q
	label(secret, "Soon", "Coming soon. Speedwagon is still writing this rule.", 18, Config.Palette.OffWhite, UDim2.fromOffset(0, 160), UDim2.new(1, 0, 0, 26), Enum.TextXAlignment.Center)

	local at = 1
	local function render()
		for i, f in pages do f.Visible = i == at end
		foot.Text = string.format("Page %d of %d  •  odds come straight from the game's config", at, #pages)
	end
	prev.Activated:Connect(function() at = (at - 2) % #pages + 1 render() end)
	nextB.Activated:Connect(function() at = at % #pages + 1 render() end)
	render()

	-- Opened from Speedwagon's guide.
	local quests = gui:FindFirstChild("QuestsPanel")
	local qHeader = quests and quests:FindFirstChild("Header")
	if qHeader and not qHeader:FindFirstChild("RuleBookButton") then
		local open = button(qHeader, "RuleBookButton", "RULE BOOK", Config.Palette.GoldBright, UDim2.new(1, -168, 0.5, -16), UDim2.fromOffset(110, 32))
		open.Activated:Connect(function()
			at = 1
			render()
			show("RuleBook")
		end)
	end
	return panel
end

-- Daily streak ---------------------------------------------------------------------
local function buildStreak()
	local rewards = gui:FindFirstChild("RewardsPanel")
	local header = rewards and rewards:FindFirstChild("Header")
	if header then
		local daily = button(header, "DailyButton", "DAILY", Config.Palette.Lavender,
			UDim2.new(1, -256, 0.5, -16), UDim2.fromOffset(86, 32), 15)
		daily.Activated:Connect(function() show("Streak") end)
	end
	local panel, _, content = newPanel("Streak", "DAILY STREAK", "Log in every day • missing a day restarts at Day 1", 300)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	local cards = {}
	for day, reward in P.Streak do
		local c = box(content, "Day" .. day, UDim2.fromOffset((day - 1) * 81, 0), UDim2.fromOffset(74, 136), ROW, Config.UI.Frame)
		label(c, "DayLabel", "DAY " .. day, 15, Config.UI.Text, UDim2.fromOffset(4, 6), UDim2.new(1, -8, 0, 18), Enum.TextXAlignment.Center)
		local r = label(c, "Reward", reward.title, 13, Config.Palette.OffWhite, UDim2.fromOffset(4, 30), UDim2.new(1, -8, 0, 52), Enum.TextXAlignment.Center)
		r.TextWrapped = true
		r.TextTruncate = Enum.TextTruncate.None
		local cash = label(c, "Cash", "", 12, Config.Palette.Lime, UDim2.fromOffset(4, 84), UDim2.new(1, -8, 0, 16), Enum.TextXAlignment.Center)
		local state = label(c, "State", "", 12, Config.Palette.Lavender, UDim2.new(0, 4, 1, -24), UDim2.new(1, -8, 0, 18), Enum.TextXAlignment.Center)
		cards[day] = { frame = c, cash = cash, state = state }
	end
	local claim = button(content, "ClaimButton", "CLAIM TODAY", Config.Palette.Lime, UDim2.fromOffset(0, 148), UDim2.fromOffset(220, 40), 17)
	local wheel = button(content, "WheelButton", "ARROW WHEEL", Config.Palette.GoldBright, UDim2.fromOffset(232, 148), UDim2.fromOffset(220, 40), 17)
	claim.Activated:Connect(function() remote:FireServer("ClaimStreak") end)
	wheel.Activated:Connect(function() show("Wheel") end)
	local function refresh()
		local today = attr("StreakDay", 1)
		local claimed = attr("StreakClaimed", false)
		local income = attr("FarmIncome", 0)
		for day, card in cards do
			local stroke = card.frame:FindFirstChildOfClass("UIStroke") :: UIStroke
			local c = P.streakCash(day, income)
			card.cash.Text = if c > 0 then P.formatCash(c) else ""
			if day < today or (day == today and claimed) then
				card.state.Text = "CLAIMED"
				card.frame.BackgroundColor3 = Color3.fromRGB(24, 34, 28)
				stroke.Color = Config.Palette.Lime
			elseif day == today then
				card.state.Text = "TODAY"
				card.frame.BackgroundColor3 = Color3.fromRGB(46, 32, 68)
				stroke.Color = Config.Palette.GoldBright
			else
				card.state.Text = "LOCKED"
				card.frame.BackgroundColor3 = ROW
				stroke.Color = Config.UI.Frame
			end
		end
		claim.Text = if claimed then "COME BACK TOMORROW" else "CLAIM DAY " .. today
		claim.BackgroundColor3 = if claimed then Color3.fromRGB(90, 96, 120) else Config.Palette.Lime
		wheel.Text = "ARROW WHEEL (" .. attr("Item_Wheel", 0) .. ")"
	end
	for _, a in { "StreakDay", "StreakClaimed", "FarmIncome", "Item_Wheel" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	refresh()
	return panel
end

-- Arrow Wheel -----------------------------------------------------------------------
local function buildWheel()
	local panel, _, content = newPanel("Wheel", "ARROW WHEEL", "Each token rolls one Arrow from the tier ABOVE your unlock", 400)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	local dial = Instance.new("Frame")
	dial.Name = "Dial"
	dial.Position = UDim2.fromOffset(10, 28)
	dial.Size = UDim2.fromOffset(260, 260)
	dial.BackgroundColor3 = Config.Palette.RoyalViolet:Lerp(Config.Palette.InkDeep, 0.4)
	dial.BorderSizePixel = 0
	dial.Parent = content
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0.5, 0)
	dc.Parent = dial
	local ds = Instance.new("UIStroke")
	ds.Color = Config.Palette.GoldBright
	ds.Thickness = 4
	ds.Parent = dial
	local spinner = Instance.new("Frame")
	spinner.Name = "Spinner"
	spinner.BackgroundTransparency = 1
	spinner.Size = UDim2.fromScale(1, 1)
	spinner.Parent = dial
	local segs = {}
	for i = 1, 8 do
		local spoke = Instance.new("Frame")
		spoke.Name = "Spoke" .. i
		spoke.AnchorPoint = Vector2.new(0.5, 1)
		spoke.Position = UDim2.fromScale(0.5, 0.5)
		spoke.Size = UDim2.new(0, 2, 0.5, -6)
		spoke.Rotation = i * 45
		spoke.BackgroundColor3 = Config.UI.Frame
		spoke.BorderSizePixel = 0
		spoke.Parent = spinner
		-- Spokes rotate about their bottom point (the dial centre) via a holder.
		local holder = Instance.new("Frame")
		holder.Name = "Seg" .. i
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, 1)
		holder.Rotation = (i - 0.5) * 45
		holder.Parent = spinner
		local t = label(holder, "Name", "", 12, Config.Palette.OffWhite, UDim2.new(0.5, -36, 0, 16), UDim2.fromOffset(72, 30), Enum.TextXAlignment.Center)
		t.TextTruncate = Enum.TextTruncate.None
		t.TextWrapped = true
		t.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.MinTextSize = 1
		limit.Parent = t
		segs[i] = t
	end
	-- Spoke frames rotate about their own centre, so place them on a centred holder too.
	for i = 1, 8 do
		local spoke = spinner:FindFirstChild("Spoke" .. i) :: Frame
		local holder = Instance.new("Frame")
		holder.Name = "SpokeHolder" .. i
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, 1)
		holder.Rotation = i * 45
		holder.Parent = spinner
		spoke.Rotation = 0
		spoke.Parent = holder
	end
	local hub = Instance.new("Frame")
	hub.Name = "Hub"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromOffset(56, 56)
	hub.BackgroundColor3 = Config.Palette.GoldBright
	hub.Parent = dial
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.5, 0)
	hc.Parent = hub
	label(hub, "Glyph", "★", 26, INK, UDim2.fromOffset(8, 8), UDim2.fromOffset(40, 40), Enum.TextXAlignment.Center)
	local pointer = label(content, "Pointer", "▼", 22, Config.Palette.Crimson, UDim2.fromOffset(124, 0), UDim2.fromOffset(32, 22), Enum.TextXAlignment.Center)
	pointer.ZIndex = 12

	local right = Instance.new("Frame")
	right.Name = "Odds"
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(292, 0)
	right.Size = UDim2.new(1, -292, 1, 0)
	right.Parent = content
	local tierLbl = label(right, "Tier", "", 17, Config.UI.Text, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 22))
	local each = label(right, "Each", "", 13, Config.Palette.OffWhite, UDim2.fromOffset(0, 24), UDim2.new(1, 0, 0, 16))
	label(right, "MutHead", "Mutation odds (your Luck applies)", 13, Config.Palette.Lavender, UDim2.fromOffset(0, 44), UDim2.new(1, 0, 0, 16))
	for i, form in Atlas.forms do
		local y = 62 + (i - 1) * 15
		label(right, "M" .. i, form[1], 12, Color3.fromHex(form[2]):Lerp(Color3.new(1, 1, 1), 0.3), UDim2.fromOffset(0, y), UDim2.new(0.55, 0, 0, 15))
		label(right, "P" .. i, pct(form.chance), 12, Config.Palette.OffWhite, UDim2.new(0.55, 0, 0, y), UDim2.new(0.45, -4, 0, 15), Enum.TextXAlignment.Right)
	end
	local result = label(right, "Result", "", 14, Config.Palette.Lime, UDim2.fromOffset(0, 230), UDim2.new(1, 0, 0, 18))
	local spin = button(right, "SpinButton", "SPIN", Config.Palette.GoldBright, UDim2.fromOffset(0, 256), UDim2.new(0.62, -4, 0, 40), 18)
	local get = button(right, "GetButton", "GET TOKENS", Config.Palette.Lavender, UDim2.new(0.62, 4, 0, 256), UDim2.new(0.38, -4, 0, 40), 13)
	get.Activated:Connect(function() show("Deals") end)
	local spinning = false

	local function fill(tier: number)
		local roster = Atlas.parts[tier][3]
		for i = 1, 8 do
			segs[i].Text = roster[(i - 1) % #roster + 1][1]
			segs[i].TextColor3 = Color3.fromHex(Atlas.parts[tier][2])
		end
	end
	local function refresh()
		local tier = P.wheelTier(attr("MarketLevel", 1))
		local row = Atlas.parts[tier]
		tierLbl.Text = "Rolls from: " .. row[1]
		tierLbl.TextColor3 = Color3.fromHex(row[2])
		each.Text = string.format("Each of %d Stands: %s", #row[3], pct(100 / #row[3]))
		if not spinning then
			fill(tier)
			spin.Text = "SPIN  (" .. attr("Item_Wheel", 0) .. " tokens)"
		end
	end
	spin.Activated:Connect(function()
		if spinning then return end
		if attr("Item_Wheel", 0) < 1 then
			result.Text = "No tokens: daily streak Day 5/7 or DIO's Tower floor 10"
			result.TextColor3 = Config.Palette.Lavender
			return
		end
		remote:FireServer("SpinWheel")
	end)
	remote.OnClientEvent:Connect(function(kind, data)
		if kind ~= "WheelResult" or type(data) ~= "table" then return end
		spinning = true
		show("Wheel")
		fill(data.tier)
		local k = math.random(1, 8)
		segs[k].Text = Atlas.key(data.tier, data.id)
		result.Text = "Spinning..."
		result.TextColor3 = Config.Palette.OffWhite
		spinner.Rotation %= 360
		local target = 360 * 5 - (k - 0.5) * 45
		local tween = TweenService:Create(spinner, TweenInfo.new(4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Rotation = target })
		tween:Play()
		tween.Completed:Wait()
		spinning = false
		local form = Atlas.forms[data.form]
		result.Text = form[1] .. " " .. Atlas.key(data.tier, data.id) .. "!"
		result.TextColor3 = Color3.fromHex(form[2])
		refresh()
	end)
	for _, a in { "MarketLevel", "Item_Wheel" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	refresh()
	return panel
end

-- Plot pads (shared by the Lab, the Tower team and the level signs) -----------------
local function myPads(): Folder?
	local index = player:GetAttribute("PlotIndex")
	local plots = workspace:FindFirstChild("Plots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. index)
	return plot and plot:FindFirstChild("StandPads") :: Folder?
end

local function padUnit(pad: Instance)
	local family, id, form = pad:GetAttribute("Family"), pad:GetAttribute("Variant"), pad:GetAttribute("Form")
	if not (family and id and form and Atlas.parts[family] and Atlas.forms[form]) then return nil end
	local u = { family = family, id = id, form = form, level = pad:GetAttribute("Level") or 1, grade = pad:GetAttribute("Grade") or 1, trait = pad:GetAttribute("Trait") or 0 }
	u.rate = P.unitRate(u.family, u.form, u.level, u.grade, u.trait)
	return u
end

local function slotUnits()
	local pads, list = myPads(), {}
	if not pads then return list end
	for i = 1, 10 do
		local pad = pads:FindFirstChild("StandPad" .. i)
		local u = pad and padUnit(pad)
		if u then
			u.slot = i
			table.insert(list, u)
		end
	end
	return list
end

local function watchPads(callback: () -> ())
	task.spawn(function()
		local pads
		repeat
			pads = myPads()
			if not pads then task.wait(0.5) end
		until pads
		for _, pad in pads:GetChildren() do
			pad.AttributeChanged:Connect(callback)
		end
		callback()
	end)
end

-- Stand Lab ---------------------------------------------------------------------------
local function buildLab()
	local panel, header, content = newPanel("Lab", "STAND LAB", "Rerolls replace the current result • tick Auto Stop to keep what you want", 400)
	;(header:FindFirstChild("Title") :: TextLabel).Size = UDim2.fromOffset(150, 36)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	local tabs = {
		Grade = button(header, "GradeTab", "GRADE", Config.Palette.GoldBright, UDim2.fromOffset(160, 10), UDim2.fromOffset(100, 32)),
		Trait = button(header, "TraitTab", "TRAIT", Config.Palette.Lavender, UDim2.fromOffset(268, 10), UDim2.fromOffset(100, 32)),
		Mutation = button(header, "MutationTab", "MUTATION", Config.Palette.Lavender, UDim2.fromOffset(376, 10), UDim2.fromOffset(110, 32)),
	}
	-- One row per reroll layer: its item, odds table, pity and row height.
	local KINDS = {
		Grade = { item = "Corpse", rows = P.Grades, pity = P.GradePity, h = 19, prefix = "Grade " },
		Trait = { item = "Rokakaka", rows = P.Traits, pity = P.TraitPity, h = 24, prefix = "" },
		Mutation = { item = "Fragment", rows = P.Mutations, pity = P.MutationPity, h = 15, prefix = "" },
	}
	local list = Instance.new("ScrollingFrame")
	list.Name = "Slots"
	list.Size = UDim2.new(0, 168, 1, 0)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local pane = Instance.new("Frame")
	pane.Name = "Pane"
	pane.BackgroundTransparency = 1
	pane.Position = UDim2.fromOffset(178, 0)
	pane.Size = UDim2.new(1, -178, 1, 0)
	pane.Parent = content
	local selected = label(pane, "Selected", "", 15, Config.UI.Text, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 22))
	local rowsFrame = Instance.new("Frame")
	rowsFrame.Name = "Odds"
	rowsFrame.BackgroundTransparency = 1
	rowsFrame.Position = UDim2.fromOffset(0, 26)
	rowsFrame.Size = UDim2.new(1, 0, 0, 182)
	rowsFrame.Parent = pane
	local pity = {}
	for i = 1, 2 do
		local y = 212 + (i - 1) * 20
		local l = label(pane, "PityLabel" .. i, "", 12, Config.Palette.Lavender, UDim2.fromOffset(0, y), UDim2.new(0.42, 0, 0, 16))
		local _, f = bar(pane, "Pity" .. i, UDim2.new(0.42, 4, 0, y + 4), UDim2.new(0.58, -8, 0, 8), if i == 1 then Config.Palette.GoldBright else Config.Palette.Crimson)
		pity[i] = { label = l, fill = f }
	end
	local roll = button(pane, "RollButton", "ROLL", Config.Palette.Lime, UDim2.fromOffset(0, 258), UDim2.new(0.25, -4, 0, 40), 15)
	local auto = button(pane, "AutoButton", "AUTO: OFF", Config.Palette.Lavender, UDim2.new(0.25, 0, 0, 258), UDim2.new(0.25, -4, 0, 40), 14)
	local buy = button(pane, "BuyButton", "BUY 1", Config.Palette.GoldBright, UDim2.new(0.5, 0, 0, 258), UDim2.new(0.25, -4, 0, 40), 13)
	local deals = button(pane, "DealsButton", "R$ PACKS", Config.Palette.Lavender, UDim2.new(0.75, 0, 0, 258), UDim2.new(0.25, -4, 0, 40), 13)
	deals.Activated:Connect(function() show("Deals") end)

	local kind = "Grade"
	local slot = 0
	local autoOn = false
	local stops = { Grade = { [8] = true, [9] = true }, Trait = { [6] = true, [7] = true }, Mutation = { [9] = true, [10] = true, [11] = true } }
	local oddsRows = {}

	local function itemId() return KINDS[kind].item end
	local function setAuto(on: boolean)
		autoOn = on
		auto.Text = if on then "AUTO: ON" else "AUTO: OFF"
		auto.BackgroundColor3 = if on then Config.Palette.Lime else Config.Palette.Lavender
	end

	local function renderOdds()
		for _, r in oddsRows do r:Destroy() end
		oddsRows = {}
		local rows = KINDS[kind].rows
		local h = KINDS[kind].h
		local textSize = if h < 18 then 12 else 13
		for rank, row in rows do
			local r = box(rowsFrame, "Odds" .. rank, UDim2.fromOffset(0, (rank - 1) * (h + 1)), UDim2.new(1, -4, 0, h), ROW)
			local tick = Instance.new("TextButton")
			tick.Name = "AutoStop"
			tick.Position = UDim2.fromOffset(4, (h - 14) // 2)
			tick.Size = UDim2.fromOffset(14, 14)
			tick.Font = FONT
			tick.TextSize = 11
			tick.TextColor3 = INK
			tick.Parent = r
			round(tick, 3)
			local function paint()
				tick.BackgroundColor3 = if stops[kind][rank] then Config.Palette.Lime else Config.Palette.InkDeep
				tick.Text = if stops[kind][rank] then "✓" else ""
			end
			paint()
			tick.Activated:Connect(function()
				stops[kind][rank] = not stops[kind][rank] or nil
				paint()
			end)
			-- Lighten mutation colours as the Rule Book does: Shadow is near-black on these rows.
			local color = Color3.fromHex(row.color)
			if kind == "Mutation" then color = color:Lerp(Color3.new(1, 1, 1), 0.3) end
			label(r, "Name", KINDS[kind].prefix .. row.id, textSize, color, UDim2.fromOffset(24, 0), UDim2.new(0.5, -24, 1, 0))
			label(r, "Mult", "×" .. row.mult, textSize, Config.Palette.OffWhite, UDim2.new(0.5, 0, 0, 0), UDim2.new(0.22, 0, 1, 0))
			label(r, "Chance", pct(row.chance), textSize, Config.Palette.OffWhite, UDim2.new(0.72, 0, 0, 0), UDim2.new(0.28, -8, 1, 0), Enum.TextXAlignment.Right)
			table.insert(oddsRows, r)
		end
	end

	local function refresh()
		local units = slotUnits()
		for _, child in list:GetChildren() do
			if child:IsA("TextButton") then child:Destroy() end
		end
		local current
		for order, u in units do
			local g, t = P.Grades[u.grade], P.Traits[u.trait]
			local b = button(list, "Slot" .. u.slot, "", if u.slot == slot then Config.Palette.GoldBright else Color3.fromRGB(44, 32, 70), UDim2.new(), UDim2.new(1, -6, 0, 40), 13)
			b.LayoutOrder = order
			b.TextColor3 = if u.slot == slot then INK else Config.Palette.OffWhite
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.TextYAlignment = Enum.TextYAlignment.Center
			b.TextWrapped = true
			b.TextTruncate = Enum.TextTruncate.None
			b.Text = if kind == "Mutation" then string.format("  S%d  %s\n  %s", u.slot, Atlas.key(u.family, u.id), Atlas.forms[u.form][1])
				else string.format("  S%d  %s\n  %s • %s", u.slot, Atlas.key(u.family, u.id), g.id, if t then t.id else "No trait")
			b.Activated:Connect(function()
				slot = u.slot
				setAuto(false)
				refresh()
			end)
			if u.slot == slot then current = u end
		end
		if not current and units[1] then
			slot = units[1].slot
			return refresh()
		end
		if current then
			local value = if kind == "Grade" then P.Grades[current.grade] elseif kind == "Trait" then P.Traits[current.trait] else P.Mutations[current.form]
			selected.Text = string.format("%s  •  %s %s  •  $%.2f/s", Atlas.key(current.family, current.id), kind,
				if value then value.id .. " (×" .. value.mult .. ")" else "none", current.rate)
		else
			selected.Text = "Put a Stand on a slot to use the Lab"
		end
		local pityCfg = KINDS[kind].pity
		for i = 1, 2 do
			local n = attr("Pity" .. kind .. i, 0)
			pity[i].label.Text = string.format("%s pity %d/%d", pityCfg[i].label, n, pityCfg[i].goal)
			pity[i].fill.Size = UDim2.fromScale(math.clamp(n / pityCfg[i].goal, 0, 1), 1)
		end
		local id = itemId()
		roll.Text = string.format("ROLL (%d)", attr("Item_" .. id, 0))
		buy.Text = "BUY " .. P.formatCash(P.itemCost(id, attr("FarmIncome", 0)) or 0)
		for name, tab in tabs do
			tab.BackgroundColor3 = if kind == name then Config.Palette.GoldBright else Config.Palette.Lavender
		end
	end

	local function stopList()
		local out = {}
		for rank in stops[kind] do table.insert(out, rank) end
		return out
	end
	roll.Activated:Connect(function()
		if slot > 0 then remote:FireServer("LabRoll", kind, { slot = slot }) end
	end)
	buy.Activated:Connect(function() remote:FireServer("BuyItem", itemId(), 1) end)
	auto.Activated:Connect(function()
		if autoOn then setAuto(false) return end
		if slot == 0 then return end
		setAuto(true)
		task.spawn(function()
			while autoOn and panel.Parent do
				if attr("Item_" .. itemId(), 0) < 1 then
					setAuto(false)
					break
				end
				remote:FireServer("LabRoll", kind, { slot = slot, auto = true, stops = stopList() })
				task.wait(0.4)
			end
		end)
	end)
	for name, tab in tabs do
		tab.Activated:Connect(function()
			kind = name
			setAuto(false)
			renderOdds()
			refresh()
		end)
	end
	remote.OnClientEvent:Connect(function(k, data)
		if type(data) ~= "table" then return end
		if k == "LabStop" then
			setAuto(false)
		elseif k == "LabResult" and data.kind == kind and autoOn and stops[kind][data.rank] then
			setAuto(false)
			banner("AUTO STOP: " .. KINDS[kind].prefix .. KINDS[kind].rows[data.rank].id, Config.Palette.Lime)
		end
	end)
	for _, a in { "Item_Corpse", "Item_Rokakaka", "Item_Fragment", "PityGrade1", "PityGrade2", "PityTrait1", "PityTrait2", "PityMutation1", "PityMutation2", "FarmIncome" } do
		player:GetAttributeChangedSignal(a):Connect(function() if panel.Visible then refresh() end end)
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then refresh() else setAuto(false) end
	end)
	watchPads(function() if panel.Visible then refresh() end end)
	renderOdds()
	refresh()
	return panel
end

-- Pucci's Black Market --------------------------------------------------------------
local function buildMarket()
	local panel, header, content = newPanel("Market", "PUCCI'S BLACK MARKET", "Three pre-rolled Stands • each one once per restock", 360)
	;(header:FindFirstChild("Title") :: TextLabel).Size = UDim2.fromOffset(280, 36)
	local timer = label(header, "Restock", "", 15, Config.Palette.Lavender, UDim2.new(1, -228, 0, 16), UDim2.fromOffset(170, 20), Enum.TextXAlignment.Right)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	local cards = {}
	for i = 1, 3 do
		local c = box(content, "Offer" .. i, UDim2.fromOffset((i - 1) * 192, 0), UDim2.fromOffset(184, 256), ROW, Config.UI.Frame)
		local tier = label(c, "Tier", "", 14, Config.UI.Text, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 18), Enum.TextXAlignment.Center)
		local name = label(c, "StandName", "", 18, Config.Palette.OffWhite, UDim2.fromOffset(8, 30), UDim2.new(1, -16, 0, 48), Enum.TextXAlignment.Center)
		name.TextWrapped = true
		name.TextTruncate = Enum.TextTruncate.None
		local mut = label(c, "Mutation", "", 17, Config.UI.Text, UDim2.fromOffset(10, 84), UDim2.new(1, -20, 0, 22), Enum.TextXAlignment.Center)
		local income = label(c, "Income", "", 14, Config.Palette.Lime, UDim2.fromOffset(10, 110), UDim2.new(1, -20, 0, 18), Enum.TextXAlignment.Center)
		local price = label(c, "Price", "", 20, Config.Palette.GoldBright, UDim2.fromOffset(10, 150), UDim2.new(1, -20, 0, 26), Enum.TextXAlignment.Center)
		local buy = button(c, "BuyButton", "BUY", Config.Palette.Lime, UDim2.new(0, 14, 1, -52), UDim2.new(1, -28, 0, 38), 17)
		buy.Activated:Connect(function() remote:FireServer("MarketBuy", i) end)
		cards[i] = { tier = tier, name = name, mut = mut, income = income, price = price, buy = buy, frame = c }
	end
	local function refresh()
		local rot = workspace:GetAttribute("MarketRotation") or P.marketRotation()
		local offers = P.marketOffers(rot, attr("MarketLevel", 1))
		local sold = string.split(attr("MarketBought", "0,0,0"), ",")
		for i, o in offers do
			local c = cards[i]
			local row, form = Atlas.parts[o.tier], Atlas.forms[o.form]
			c.tier.Text = row[1] .. " TIER"
			c.tier.TextColor3 = Color3.fromHex(row[2])
			c.name.Text = Atlas.key(o.tier, o.id)
			c.mut.Text = form[1] .. "  ×" .. form[3]
			c.mut.TextColor3 = Color3.fromHex(form[2])
			c.income.Text = string.format("$%.2f/s at Lv. 1", Atlas.rate(o.tier, o.form))
			c.price.Text = P.formatCash(o.price)
			local isSold = sold[i] == "1"
			c.buy.Text = if isSold then "SOLD" else "BUY"
			c.buy.BackgroundColor3 = if isSold then Color3.fromRGB(90, 96, 120) else Config.Palette.Lime
			c.buy.AutoButtonColor = not isSold
		end
	end
	player:GetAttributeChangedSignal("MarketBought"):Connect(refresh)
	player:GetAttributeChangedSignal("MarketLevel"):Connect(refresh)
	workspace:GetAttributeChangedSignal("MarketRotation"):Connect(refresh)
	task.spawn(function()
		while panel.Parent do
			local at = workspace:GetAttribute("MarketNextAt")
			timer.Text = if at then "Restock in " .. clock(at - now()) else ""
			task.wait(1)
		end
	end)
	refresh()
	return panel
end

-- DIO's Tower -------------------------------------------------------------------------
local function isModal(child)
	return child:IsA("Frame") and (child.Name:sub(-5) == "Panel" or child.Name == "PurchasePreview" or child.Name == "ZaWarudoOverlay")
end

local function menuOpen()
	for _, child in gui:GetChildren() do
		if isModal(child) and child.Visible then return true end
	end
	return false
end

local function buildTower()
	local panel, header, content = newPanel("Tower", "DIO'S TOWER", "Your best 4 slotted Stands fight • rewards grow with your income", 400)
	;(header:FindFirstChild("Title") :: TextLabel).Size = UDim2.fromOffset(200, 36)
	local bestLbl = label(header, "Best", "", 15, Config.Palette.Lavender, UDim2.new(1, -228, 0, 16), UDim2.fromOffset(170, 20), Enum.TextXAlignment.Right)
	content.ScrollingEnabled = false
	content.AutomaticCanvasSize = Enum.AutomaticSize.None
	content.ScrollBarThickness = 0
	label(content, "TeamHead", "YOUR TEAM", 13, Config.Palette.Lavender, UDim2.fromOffset(2, 0), UDim2.fromOffset(200, 16))
	local team = {}
	for i = 1, P.Tower.TEAM do
		local c = box(content, "Member" .. i, UDim2.fromOffset((i - 1) * 143, 18), UDim2.fromOffset(135, 62), ROW, Config.UI.Frame)
		local n = label(c, "StandName", "Empty", 14, Config.Palette.OffWhite, UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 18))
		local m = label(c, "Mutation", "", 12, Config.Palette.Lavender, UDim2.fromOffset(8, 24), UDim2.new(1, -16, 0, 16))
		local r = label(c, "Power", "", 12, Config.Palette.Lime, UDim2.fromOffset(8, 40), UDim2.new(1, -16, 0, 16))
		team[i] = { name = n, mut = m, power = r }
	end
	local arena = box(content, "Arena", UDim2.fromOffset(0, 90), UDim2.new(1, -4, 0, 150), Color3.fromRGB(36, 16, 30), Config.Palette.Crimson)
	local floorLbl = label(arena, "Floor", "FLOOR 1", 30, Config.Palette.GoldBright, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 36), Enum.TextXAlignment.Center)
	local ink = Instance.new("UIStroke")
	ink.Color = Config.UI.TextStroke
	ink.Thickness = 2
	ink.Parent = floorLbl
	local teamLbl = label(arena, "TeamPower", "", 13, Config.Palette.Lime, UDim2.fromOffset(16, 52), UDim2.new(1, -32, 0, 16))
	local _, teamFill = bar(arena, "TeamBar", UDim2.fromOffset(16, 70), UDim2.new(1, -32, 0, 12), Config.Palette.Lime)
	local enemyLbl = label(arena, "EnemyPower", "", 13, Config.Palette.Crimson, UDim2.fromOffset(16, 90), UDim2.new(1, -32, 0, 16))
	local _, enemyFill = bar(arena, "EnemyBar", UDim2.fromOffset(16, 108), UDim2.new(1, -32, 0, 12), Config.Palette.Crimson)
	local log = label(arena, "Log", "", 13, Config.Palette.OffWhite, UDim2.new(0, 16, 1, -24), UDim2.new(1, -32, 0, 18), Enum.TextXAlignment.Center)
	local climb = button(content, "ClimbButton", "CLIMB", Config.Palette.Lime, UDim2.fromOffset(0, 250), UDim2.new(0.25, -6, 0, 42), 17)
	local autoB = button(content, "AutoButton", "AUTO: OFF", Config.Palette.Lavender, UDim2.new(0.25, 0, 0, 250), UDim2.new(0.25, -6, 0, 42), 15)
	local hide = button(content, "HideButton", "HIDE", Config.Palette.GoldBright, UDim2.new(0.5, 0, 0, 250), UDim2.new(0.25, -6, 0, 42), 15)
	local quit = button(content, "QuitButton", "QUIT", Config.Palette.Crimson, UDim2.new(0.75, 0, 0, 250), UDim2.new(0.25, -6, 0, 42), 15)
	quit.TextColor3 = Config.Palette.OffWhite

	local over = box(content, "Result", UDim2.fromOffset(0, 90), UDim2.new(1, -4, 0, 150), Config.UI.Panel, Config.Palette.GoldBright)
	over.ZIndex = 15
	over.Visible = false
	over:GetPropertyChangedSignal("Visible"):Connect(function()
		arena.Visible = not over.Visible
	end)
	local ended = label(over, "Ended", "", 24, Config.UI.Text, UDim2.fromOffset(10, 12), UDim2.new(1, -20, 0, 30), Enum.TextXAlignment.Center)
	local bestLine = label(over, "BestLine", "", 18, Config.Palette.GoldBright, UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 24), Enum.TextXAlignment.Center)
	local earned = label(over, "Earned", "", 15, Config.Palette.Lime, UDim2.fromOffset(10, 72), UDim2.new(1, -20, 0, 20), Enum.TextXAlignment.Center)
	local again = button(over, "AgainButton", "CLIMB AGAIN", Config.Palette.Lime, UDim2.new(0, 16, 1, -48), UDim2.new(0.5, -22, 0, 38), 15)
	local okB = button(over, "OkButton", "OK", Config.Palette.Lavender, UDim2.new(0.5, 6, 1, -48), UDim2.new(0.5, -22, 0, 38), 15)
	for _, d in over:GetDescendants() do
		if d:IsA("GuiObject") then d.ZIndex = 16 end
	end

	-- Hidden-run chip so a hidden climb can be reopened.
	local chip = Instance.new("TextButton")
	chip.Name = "TowerChip"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 236)
	chip.Size = UDim2.fromOffset(240, 30)
	chip.BackgroundColor3 = Color3.fromRGB(36, 16, 30)
	chip.Font = FONT
	chip.TextSize = 14
	chip.TextColor3 = Config.Palette.GoldBright
	chip.Visible = false
	chip.Parent = gui
	round(chip, 10, Config.Palette.Crimson, 2)
	chip.Activated:Connect(function() show("Tower") end)

	local autoWanted = false
	local function state() return attr("TowerState", "idle") end
	local function refreshTeam()
		local units = slotUnits()
		table.sort(units, function(a, b) return a.rate > b.rate end)
		local total = 0
		for i = 1, P.Tower.TEAM do
			local u = units[i]
			if u then
				total += u.rate
				team[i].name.Text = Atlas.key(u.family, u.id)
				team[i].mut.Text = Atlas.forms[u.form][1] .. " • Lv. " .. u.level
				team[i].mut.TextColor3 = Color3.fromHex(Atlas.forms[u.form][2])
				team[i].power.Text = string.format("Power %.1f", u.rate)
			else
				team[i].name.Text = "Empty slot"
				team[i].mut.Text = ""
				team[i].power.Text = ""
			end
		end
		return total
	end
	local function refresh()
		local st = state()
		local total = if st == "fighting" or st == "paused" then attr("TowerTeam", 0) else refreshTeam()
		local floor = attr("TowerFloor", 1)
		local enemy = if st == "fighting" or st == "paused" then attr("TowerEnemy", P.enemyPower(1)) else P.enemyPower(1)
		floorLbl.Text = "FLOOR " .. (if st == "idle" or st == "ended" then 1 else floor)
		teamLbl.Text = string.format("Team power %.1f", total)
		enemyLbl.Text = string.format("Enemy power %.1f", enemy)
		local top = math.max(total, enemy, 1)
		teamFill.Size = UDim2.fromScale(total / top, 1)
		enemyFill.Size = UDim2.fromScale(enemy / top, 1)
		bestLbl.Text = "BEST FLOOR " .. attr("TowerBest", 0)
		climb.Text = if st == "paused" then "NEXT FLOOR" elseif st == "fighting" then "FIGHTING..." else "CLIMB"
		climb.BackgroundColor3 = if st == "fighting" then Color3.fromRGB(90, 96, 120) else Config.Palette.Lime
		local on = if st == "fighting" or st == "paused" then attr("TowerAuto", false) else autoWanted
		autoB.Text = if on then "AUTO: ON" else "AUTO: OFF"
		autoB.BackgroundColor3 = if on then Config.Palette.Lime else Config.Palette.Lavender
		quit.Visible = st == "fighting" or st == "paused"
		chip.Visible = (st == "fighting" or st == "paused") and not menuOpen()
		chip.Text = "DIO'S TOWER  •  FLOOR " .. floor
		if st == "fighting" then log.Text = "Fighting floor " .. floor .. "..." end
	end
	climb.Activated:Connect(function()
		local st = state()
		over.Visible = false
		if st == "paused" then
			remote:FireServer("TowerNext")
		elseif st ~= "fighting" then
			remote:FireServer("TowerStart", autoWanted)
		end
	end)
	autoB.Activated:Connect(function()
		local st = state()
		if st == "fighting" or st == "paused" then
			remote:FireServer("TowerAuto", not attr("TowerAuto", false))
		else
			autoWanted = not autoWanted
			refresh()
		end
	end)
	hide.Activated:Connect(function() panel.Visible = false end)
	quit.Activated:Connect(function() remote:FireServer("TowerStop") end)
	okB.Activated:Connect(function() over.Visible = false end)
	again.Activated:Connect(function()
		over.Visible = false
		remote:FireServer("TowerStart", autoWanted)
	end)
	remote.OnClientEvent:Connect(function(kind, data)
		if type(data) ~= "table" then return end
		if kind == "TowerFloor" then
			log.Text = string.format("Floor %d cleared  •  +%s%s", data.floor, P.formatCash(data.reward), if data.bonus then "  •  " .. data.bonus else "")
		elseif kind == "TowerEnd" then
			ended.Text = "ENDED AT FLOOR " .. data.floor
			bestLine.Text = "BEST " .. data.best
			earned.Text = "Earned this climb: " .. P.formatCash(data.earned)
			over.Visible = true
			log.Text = "Defeated on floor " .. data.floor
			if not panel.Visible then banner("DIO's Tower: ended at Floor " .. data.floor .. "  •  Best " .. data.best, Config.Palette.GoldBright) end
		end
	end)
	for _, a in { "TowerState", "TowerFloor", "TowerEnemy", "TowerTeam", "TowerAuto", "TowerBest" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	local function watchModal(child)
		if isModal(child) then child:GetPropertyChangedSignal("Visible"):Connect(refresh) end
	end
	for _, child in gui:GetChildren() do watchModal(child) end
	gui.ChildAdded:Connect(watchModal)
	watchPads(refresh)
	refresh()
	return panel
end

-- Robux deals -------------------------------------------------------------------------
local function buildDeals()
	local panel, _, content = newPanel("Deals", "ROBUX DEALS", "Every purchase opens a preview first, then Roblox's own prompt", 400)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content
	for order, p in Products.Dev do
		local row = box(content, "Deal_" .. p.key, UDim2.new(), UDim2.new(1, -10, 0, 58), ROW, Config.UI.Frame)
		row.LayoutOrder = order
		label(row, "DealName", p.name, 16, Config.Palette.OffWhite, UDim2.fromOffset(12, 6), UDim2.new(1, -150, 0, 20))
		local d = label(row, "Desc", p.desc, 12, Config.Palette.Lavender, UDim2.fromOffset(12, 26), UDim2.new(1, -150, 0, 28))
		d.TextWrapped = true
		d.TextTruncate = Enum.TextTruncate.None
		d.TextYAlignment = Enum.TextYAlignment.Top
		local b = button(row, "PriceButton", "R$ " .. p.robux, Config.Palette.GoldBright, UDim2.new(1, -124, 0.5, -18), UDim2.fromOffset(112, 36), 16)
		b.Activated:Connect(function() Features.preview(p) end)
	end
	return panel
end

-- Level-up signs in front of each placed Stand --------------------------------------
local function buildLevelSigns()
	task.spawn(function()
		local pads
		repeat
			pads = myPads()
			if not pads then task.wait(0.5) end
		until pads
		local playerGui = player:WaitForChild("PlayerGui")
		local signs = {}
		for i = 1, 10 do
			local pad = pads:FindFirstChild("StandPad" .. i)
			local anchor = pad and pad:FindFirstChild("StandAnchor") :: BasePart?
			if not anchor then continue end
			local old = playerGui:FindFirstChild("LevelSign" .. i)
			if old then old:Destroy() end
			-- Use projected screen coordinates for both drawing and GuiButton hit testing.
			-- Billboard-local rectangles can be zero or overlap unrelated world signs.
			local sign = Instance.new("ScreenGui")
			sign.Name = "LevelSign" .. i
			sign.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
			sign.DisplayOrder = gui.DisplayOrder + 1
			sign.ResetOnSpawn = false
			sign.Enabled = false
			local card = box(sign, "Card", UDim2.fromOffset(0, 0), UDim2.fromOffset(196, 76), Config.UI.Panel, Config.UI.Frame)
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			local info = label(card, "Info", "", 14, Config.UI.Text, UDim2.fromOffset(8, 4), UDim2.new(1, -16, 0, 22), Enum.TextXAlignment.Center)
			info.TextScaled = true
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 15
			limit.Parent = info
			local buttons = {}
			for k, spec in { { "x1", 1 }, { "x10", 10 }, { "MAX", "max" } } do
				local b = button(card, "Level" .. spec[1], spec[1], if spec[1] == "MAX" then Config.Palette.GoldBright else Config.Palette.Lime,
					UDim2.new((k - 1)/3, 8 - (k - 1)*10/3, 0, 30), UDim2.new(1/3, -28/3, 0, 38), 15)
				b.Activated:Connect(function()
					if sign.Enabled and b.Interactable then remote:FireServer("LevelUp", i, spec[2]) end
				end)
				buttons[k] = b
			end
			card.ZIndex = 4
			for _, d in card:GetDescendants() do
				if d:IsA("GuiObject") then d.ZIndex = 5 end
			end
			local entry = { sign = sign, card = card, anchor = anchor, has = false }
			table.insert(signs, entry)
			local function refresh()
				local u = padUnit(pad)
				entry.has = u ~= nil
				if not u then return end
				local cost = P.levelCost(u.family, u.level)
				info.Text = if cost then string.format("Lv. %d  →  %s", u.level, P.formatCash(cost)) else string.format("Lv. %d  •  MAX", u.level)
				for _, b in buttons do
					b.Interactable = cost ~= nil
					b.AutoButtonColor = cost ~= nil
				end
			end
			pad.AttributeChanged:Connect(refresh)
			refresh()
		end
		-- Only mount the nearest fully visible card. Update after camera movement
		-- so its input region follows the same pad without a polling delay.
		local active = nil
		local function selectSign(entry)
			if active == entry then return end
			if active then
				active.sign.Enabled = false
				active.sign.Parent = nil
			end
			active = entry
			if active then
				active.sign.Parent = playerGui
				active.sign.Enabled = true
			end
		end
		local connection = game:GetService("RunService").RenderStepped:Connect(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local camera = workspace.CurrentCamera
			if not camera or not root or not gui.Enabled then return selectSign(nil) end
			for _, child in gui:GetChildren() do
				if child:IsA("Frame") and child.Visible and (child.Name:sub(-5) == "Panel"
					or child.Name == "PurchasePreview" or child.Name == "ZaWarudoOverlay") then
					return selectSign(nil)
				end
			end
			local best, bestDist, position = nil, 36, nil
			local size = camera.ViewportSize
			for _, e in signs do
				if not e.has or not e.anchor.Parent then continue end
				local dist = (root.Position - e.anchor.Position).Magnitude
				if dist >= bestDist then continue end
				local world = e.anchor.Position + e.anchor.CFrame.LookVector * 4.5 + Vector3.new(0, 0.3, 0)
				local point, visible = camera:WorldToViewportPoint(world)
				if visible and point.X >= 104 and point.X <= size.X - 104
					and point.Y >= 46 and point.Y <= size.Y - 46 then
					best, bestDist = e, dist
					position = UDim2.fromOffset(math.round(point.X), math.round(point.Y))
				end
			end
			if best and position then
				-- Compare in viewport coordinates; the HUD respects the top inset.
				local inset = game:GetService("GuiService"):GetGuiInset()
				local x, y = position.X.Offset, position.Y.Offset
				local function clear(px, py)
					if px < 104 or px > size.X-104 or py < 44+inset.Y or py > size.Y-44 then return false end
					for _, name in {"TimeStopChip","TowerChip","WeatherChip","TopBar","QuestTracker","CashDisplay","MultiplierDisplay","LeftMenu","ToastBanner"} do
						local item = gui:FindFirstChild(name)
						if not item or not item.Visible then continue end
						local a = item.AbsolutePosition + inset
						local b = a + item.AbsoluteSize
						if px+102 > a.X and px-102 < b.X and py+42 > a.Y and py-42 < b.Y then return false end
					end
					return true
				end
				-- Keep all three touch targets away from the dynamic thumbstick.
				-- Do not jump between targets when a purchase toast appears.
				local landscape = gui.AbsoluteSize.Y < 460 and size.X > size.Y
				local width = landscape and math.min(346, math.floor(size.X * 0.47)) or 196
				if best.card.Size.X.Offset ~= width then best.card.Size = UDim2.fromOffset(width,76) end
				if landscape then
					x = math.round(size.X * 0.48)
					y = inset.Y + math.min(150, math.round(gui.AbsoluteSize.Y * 0.46))
				elseif not clear(x,y) then
					local found = false
					for _, dy in {-48,48,-88,88,-128,128} do
						if clear(x,y+dy) then y += dy found = true break end
					end
					if not found then
						for _, px in {size.X*0.5, size.X*0.32, size.X*0.68} do
							if clear(px,size.Y*0.48) then x,y = px,size.Y*0.48 break end
						end
					end
				end
				best.card.Position = UDim2.fromOffset(x,y)
			end
			selectSign(best)
		end)
		gui.Destroying:Connect(function()
			connection:Disconnect()
			selectSign(nil)
			for _, e in signs do e.sign:Destroy() end
		end)
	end)
end

-- ZA WARUDO -------------------------------------------------------------------------------
local function buildEvents()
	local overlay = Instance.new("Frame")
	overlay.Name = "ZaWarudoOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.Visible = false
	overlay.ZIndex = 40
	overlay.Parent = gui
	local sphere = Instance.new("Frame")
	sphere.Name = "Sphere"
	sphere.AnchorPoint = Vector2.new(0.5, 0.5)
	sphere.Position = UDim2.fromScale(0.5, 0.5)
	sphere.Size = UDim2.fromOffset(0, 0)
	sphere.BackgroundColor3 = Color3.fromRGB(255, 214, 110)
	sphere.BackgroundTransparency = 0.35
	sphere.ZIndex = 40
	sphere.Parent = overlay
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0.5, 0)
	sc.Parent = sphere
	local title = label(overlay, "Title", "ZA WARUDO!", 80, Config.Palette.GoldBright, UDim2.new(0, 20, 0.36, 0), UDim2.new(1, -40, 0, 96), Enum.TextXAlignment.Center)
	title.TextScaled = true
	title.ZIndex = 42
	local tInk = Instance.new("UIStroke")
	tInk.Color = Config.UI.TextStroke
	tInk.Thickness = 4
	tInk.Parent = title
	local sub = label(overlay, "Sub", "Time has stopped  •  2x crate cash", 22, Config.Palette.OffWhite, UDim2.new(0, 20, 0.36, 100), UDim2.new(1, -40, 0, 30), Enum.TextXAlignment.Center)
	sub.ZIndex = 42
	local skip = button(overlay, "SkipButton", "SKIP ›", Config.Palette.GoldBright, UDim2.new(1, -150, 1, -80), UDim2.fromOffset(130, 44), 18)
	skip.ZIndex = 43

	local chip = Instance.new("TextLabel")
	chip.Name = "TimeStopChip"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 196)
	chip.Size = UDim2.fromOffset(300, 30)
	chip.BackgroundColor3 = Color3.fromRGB(40, 34, 18)
	chip.Font = FONT
	chip.TextSize = 15
	chip.TextColor3 = Config.Palette.GoldBright
	chip.Visible = false
	chip.Parent = gui
	round(chip, 10, Config.Palette.GoldBright, 2)

	local tint = Lighting:FindFirstChild("TimeStopTint") :: ColorCorrectionEffect?
	if not tint then
		tint = Instance.new("ColorCorrectionEffect")
		tint.Name = "TimeStopTint"
		tint.Enabled = false
		tint.Parent = Lighting
	end
	local cinematicToken = 0
	local function endCinematic(mine: number)
		if cinematicToken ~= mine then return end
		cinematicToken += 1
		overlay.Visible = false
		sphere.Size = UDim2.fromOffset(0, 0)
	end
	skip.Activated:Connect(function() endCinematic(cinematicToken) end)

	local function play(start: number, cinematic: number)
		cinematicToken += 1
		local mine = cinematicToken
		overlay.Visible = true
		tint.Enabled = true
		tint.Saturation, tint.Contrast, tint.TintColor = 0, 0, Color3.new(1, 1, 1)
		TweenService:Create(tint, TweenInfo.new(1.2), { Saturation = -0.85, Contrast = 0.25, TintColor = Color3.fromRGB(220, 214, 255) }):Play()
		sphere.Size = UDim2.fromOffset(0, 0)
		sphere.BackgroundTransparency = 0.25
		local span = math.max(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) * 2.4
		TweenService:Create(sphere, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(span, span), BackgroundTransparency = 1 }):Play()
		title.TextTransparency = 1
		TweenService:Create(title, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
		task.delay(math.max(0.5, start + cinematic - now()), function() endCinematic(mine) end)
	end

	task.spawn(function()
		while gui.Parent do
			local t = now()
			local start = workspace:GetAttribute("ZaWarudoStart") or 0
			local untilAt = workspace:GetAttribute("ZaWarudoUntil") or 0
			local active = t < untilAt
			if active and not tint.Enabled then
				tint.Enabled = true
				tint.Saturation, tint.Contrast, tint.TintColor = -0.85, 0.25, Color3.fromRGB(220, 214, 255)
			end
			if not active and tint.Enabled and not overlay.Visible then
				tint.Enabled = false
			end
			local windowOpen = active and t >= start + P.Events.cinematic
			chip.Visible = windowOpen and not menuOpen()
			if windowOpen then chip.Text = "TIME STOPPED  •  2x CASH  •  " .. clock(untilAt - t) end
			task.wait(0.25)
		end
	end)
	remote.OnClientEvent:Connect(function(kind, data)
		if kind == "ZaWarudo" and type(data) == "table" then
			play(data.start, data.cinematic)
		elseif kind == "Banner" and type(data) == "string" then
			banner(data)
		end
	end)
end

-- Weather Report's rain: a countdown chip above the multipliers, rain around the camera
-- and cooler light while it lasts. Everything here is local; the server owns the clock.
local function buildWeather()
	local RunService = game:GetService("RunService")
	local chip = Instance.new("TextLabel")
	chip.Name = "WeatherChip"
	chip.Size = UDim2.fromOffset(204, 28)
	chip.BackgroundColor3 = Color3.fromRGB(22, 34, 52)
	chip.Font = FONT
	chip.TextSize = 14
	chip.TextColor3 = Color3.fromRGB(170, 215, 255)
	chip.Visible = false
	chip.Parent = gui
	round(chip, 10, Color3.fromRGB(110, 170, 240), 2)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = chip

	local tint = Lighting:FindFirstChild("WeatherTint") :: ColorCorrectionEffect?
	if not tint then
		tint = Instance.new("ColorCorrectionEffect")
		tint.Name = "WeatherTint"
		tint.Parent = Lighting
	end
	tint.Enabled = false
	tint.TintColor = Color3.fromRGB(210, 225, 255)
	tint.Brightness = -0.05
	tint.Saturation = -0.15

	local cloud = Instance.new("Part")
	cloud.Name = "RainCloud"
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.CastShadow = false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(40, 1, 40)
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "Drops"
	drops.Enabled = false
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	-- Dense, slow and bright enough to read as rain against the light plots.
	drops.Rate = 1400
	drops.Lifetime = NumberRange.new(1.3, 1.7)
	drops.Speed = NumberRange.new(40, 50)
	drops.Size = NumberSequence.new(0.14)
	drops.Squash = NumberSequence.new(-3)
	drops.Transparency = NumberSequence.new(0.1)
	drops.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	drops.LightEmission = 1
	drops.Parent = cloud
	cloud.Parent = workspace.CurrentCamera

	local follow: RBXScriptConnection? = nil
	task.spawn(function()
		while gui.Parent do
			local t = now()
			local untilAt = workspace:GetAttribute("WeatherUntil") or 0
			local nextAt = workspace:GetAttribute("NextWeatherAt")
			local raining = t < untilAt
			if raining ~= drops.Enabled then
				drops.Enabled = raining
				tint.Enabled = raining
				if raining and not follow then
					follow = RunService.RenderStepped:Connect(function()
						local camera = workspace.CurrentCamera
						if camera and cloud.Parent ~= camera then cloud.Parent = camera end
						if camera then
							-- Drop it just ahead of the camera so the streaks fall through the view.
							local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
							local ahead = if flat.Magnitude > 0.01 then flat.Unit * 14 else Vector3.zero
							cloud.CFrame = CFrame.new(camera.CFrame.Position + ahead + Vector3.new(0, 24, 0))
						end
					end)
				elseif not raining and follow then
					follow:Disconnect()
					follow = nil
				end
			end
			local mult = gui:FindFirstChild("MultiplierDisplay") :: Frame?
			if mult then
				chip.AnchorPoint = mult.AnchorPoint
				local scale = (mult:FindFirstChild("Fit") :: UIScale?)
				fit.Scale = if scale then scale.Scale else 1
				chip.Position = mult.Position + UDim2.fromOffset(0, -math.ceil(mult.AbsoluteSize.Y + 6))
			end
			chip.Text = if raining then string.format("RAIN  •  LUCK +%gx  •  %s", P.Weather.luck, clock(untilAt - t))
				elseif nextAt then "Next rain in " .. clock(nextAt - t) else ""
			chip.Visible = (raining or nextAt ~= nil) and mult ~= nil and not menuOpen()
			task.wait(0.25)
		end
	end)
end

-- Hub countdown board (world SurfaceGui, text drawn locally) ------------------------------
local function driveBoard()
	task.spawn(function()
		local map = workspace:WaitForChild("Map", 30)
		local plaza = map and map:WaitForChild("Plaza", 30)
		local board = plaza and plaza:WaitForChild("UpdateBoard", 30)
		if not board then return end
		while board.Parent do
			local t = now()
			local at = workspace:GetAttribute("UpdateAt")
			local ev = workspace:GetAttribute("NextEventAt")
			local untilAt = workspace:GetAttribute("ZaWarudoUntil") or 0
			for _, d in board:GetDescendants() do
				if d:IsA("TextLabel") then
					if d.Name == "UpdateName" then
						d.Text = workspace:GetAttribute("UpdateName") or "Next update"
					elseif d.Name == "Countdown" then
						d.Text = if at and at > t then clock(at - t) else "OUT NOW!"
					elseif d.Name == "EventCountdown" then
						d.Text = if t < untilAt then "ZA WARUDO  •  TIME IS STOPPED" elseif ev then "Next ZA WARUDO in " .. clock(ev - t) else ""
					end
				end
			end
			task.wait(1)
		end
	end)
end

-- Stalls open with their ProximityPrompt (E); nothing opens on touch. ----------------------
local function wireStalls()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local target = prompt:GetAttribute("OpenPanel")
		if typeof(target) == "string" then show(target) end
	end)
end

-- Store panel: previews instead of "coming soon", plus the Robux deals list.
local function wireStore()
	local store = gui:FindFirstChild("StorePanel")
	if not store or store:FindFirstChild("DealsButton") then return end
	local content = store:FindFirstChild("Content")
	if content then
		for _, card in content:GetChildren() do
			local btn = card:FindFirstChild("PreviewPrice")
			if btn and btn:IsA("GuiButton") then
				btn.Interactable = true
				btn.AutoButtonColor = true
			end
		end
	end
	for _, child in store:GetChildren() do
		if child:IsA("TextLabel") and string.find(child.Text, "coming soon", 1, true) then
			child.Visible = false
		end
	end
	local deals = button(store, "DealsButton", "MORE ROBUX DEALS ›", Config.Palette.GoldBright, UDim2.new(0.5, -120, 1, -40), UDim2.fromOffset(240, 30), 15)
	deals.ZIndex = 12
	deals.Activated:Connect(function() show("Deals") end)
end

-- One login popup at most: Speedwagon greets brand-new players (HUD, at 3 s); everyone
-- else sees the daily streak if today's reward is unclaimed.
local function loginPopup()
	-- Remember even a welcome panel dismissed before the streak timer fires.
	local quests = gui:FindFirstChild("QuestsPanel")
	local greeted = false
	local watch
	if quests and quests:IsA("Frame") then
		greeted = quests.Visible
		watch = quests:GetPropertyChangedSignal("Visible"):Connect(function()
			if quests.Visible then greeted = true end
		end)
	end
	task.delay(4.5, function()
		if watch then watch:Disconnect() end
		if greeted or not gui.Parent or attr("StreakClaimed", true) then return end
		for _, child in gui:GetChildren() do
			if child:IsA("Frame") and string.sub(child.Name, -5) == "Panel" and child.Visible then return end
		end
		show("Streak")
	end)
end

-- API used by HUD ---------------------------------------------------------------------
function Features.build(screen: ScreenGui, helpers)
	gui = screen
	kit = helpers
	remote = RS:WaitForChild("Features") :: RemoteEvent
	if not gui:FindFirstChild("EventBanner") then
		local b = Instance.new("Frame")
		b.Name = "EventBanner"
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, 0, 0, 118)
		b.Size = UDim2.fromOffset(460, 40)
		b.BackgroundColor3 = Color3.fromRGB(46, 20, 40)
		b.Visible = false
		b.ZIndex = 25
		b.Parent = gui
		round(b, 12, Config.Palette.GoldBright, 2)
		local m = label(b, "Message", "", 18, Config.UI.Text, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), Enum.TextXAlignment.Center)
		m.ZIndex = 26
	end
	buildPreview()
	buildRuleBook()
	buildStreak()
	buildWheel()
	buildLab()
	buildMarket()
	buildTower()
	buildDeals()
	buildLevelSigns()
	buildEvents()
	buildWeather()
	driveBoard()
	wireStalls()
	wireStore()
	return Features.PANELS
end

function Features.wire(open: (Frame?) -> ())
	openOnly = open
	loginPopup()
end

return Features
