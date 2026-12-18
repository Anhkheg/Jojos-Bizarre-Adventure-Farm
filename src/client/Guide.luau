-- Client-side guidance on the player's own plot:
--   * a Beam from the character to the current quest target that stays until the step is done
--   * highlights on empty slots while an Arrow is held
--   * live "$X READY" / "SELL $X" signs over the crate and Zia Mori
-- It only reads replicated state; it never decides rewards.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Guide = {}

local GOLD = Color3.fromHex("F1C40F")
local LIME = Color3.fromHex("7CFF00")
local CYAN = Color3.fromHex("00E5FF")
local INK = Color3.fromHex("0A0A0D")
local PANEL = Color3.fromHex("0D0D12")

local function plot(): Model?
	local index = player:GetAttribute("PlotIndex")
	local plots = workspace:FindFirstChild("Plots")
	return index and plots and plots:FindFirstChild("Plot" .. index) :: Model?
end

local function station(): Model?
	local p = plot()
	return p and p:FindFirstChild("ArrowStation") :: Model?
end

local function pads(): { Model }
	local p = plot()
	local folder = p and p:FindFirstChild("StandPads")
	local list = {}
	if folder then
		for i = 1, 10 do
			local pad = folder:FindFirstChild("StandPad" .. i)
			if pad then table.insert(list, pad) end
		end
	end
	return list
end

local function isEmpty(pad: Instance): boolean
	local id = pad:GetAttribute("StandId")
	return id == nil or id == ""
end

-- Resolves a quest target name to a BasePart on the player's plot.
local function resolve(target: string, stat: string?): BasePart?
	if target == "Slot" then
		local list = pads()
		local pick
		if stat == "Slots" then
			for _, pad in list do
				if not pad:GetAttribute("Bought") then pick = pad break end
			end
		else
			for _, pad in list do
				if pad:GetAttribute("Bought") and isEmpty(pad) then pick = pad break end
			end
			if not pick then
				for _, pad in list do
					if not pad:GetAttribute("Bought") then pick = pad break end
				end
			end
		end
		pick = pick or list[1]
		local anchor = pick and pick:FindFirstChild("StandAnchor")
		return anchor and anchor:IsA("BasePart") and anchor or nil
	end
	local a = station()
	local part = a and a:FindFirstChild(target)
	return part and part:IsA("BasePart") and part or nil
end

------------------------------------------------------------------ beam
local beamState = { target = nil :: string?, stat = nil :: string?, part = nil :: BasePart? }
local beam: Beam? = nil
local fromAttachment: Attachment? = nil
local toAttachment: Attachment? = nil
local marker: BillboardGui? = nil

local function clearBeam()
	if beam then beam:Destroy() beam = nil end
	if fromAttachment then fromAttachment:Destroy() fromAttachment = nil end
	if toAttachment then toAttachment:Destroy() toAttachment = nil end
	if marker then marker:Destroy() marker = nil end
	beamState.part = nil
end

local function buildMarker(part: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "GuideMarker"
	gui.Adornee = part
	gui.AlwaysOnTop = false
	gui.Size = UDim2.fromOffset(120, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	gui.MaxDistance = 400
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Name = "Here"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = PANEL
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 24
	label.TextColor3 = LIME
	label.Text = "HERE!"
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = LIME
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label
	TweenService:Create(gui, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ StudsOffsetWorldSpace = Vector3.new(0, 8.2, 0) }):Play()
	-- Lives on the target part (client-only), so it is never an off-screen HUD element.
	gui.Parent = part
	return gui
end

local function attachBeam()
	local target = beamState.target
	if not target then clearBeam() return end
	local part = resolve(target, beamState.stat)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not part or not root then clearBeam() return end
	if beamState.part == part and beam and fromAttachment and fromAttachment.Parent == root then return end
	clearBeam()
	beamState.part = part
	fromAttachment = Instance.new("Attachment")
	fromAttachment.Name = "GuideFrom"
	fromAttachment.Position = Vector3.new(0, -1.5, 0)
	fromAttachment.Parent = root
	toAttachment = Instance.new("Attachment")
	toAttachment.Name = "GuideTo"
	toAttachment.Parent = part
	local b = Instance.new("Beam")
	b.Name = "GuideBeam"
	b.Attachment0 = fromAttachment
	b.Attachment1 = toAttachment
	b.Width0 = 0.9
	b.Width1 = 0.9
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 20
	b.CurveSize0 = 4
	b.CurveSize1 = -4
	b.Color = ColorSequence.new(GOLD, LIME)
	b.Transparency = NumberSequence.new(0.15)
	b.Parent = root
	beam = b
	marker = buildMarker(part)
end

-- Points the guide beam at a quest target; nil (or a UI:... target) clears it.
function Guide.point(target: string?, stat: string?)
	if target and string.sub(target, 1, 3) == "UI:" then target = nil end
	if beamState.target == target and beamState.stat == stat then
		attachBeam()
		return
	end
	beamState.target, beamState.stat = target, stat
	clearBeam()
	attachBeam()
end

function Guide.isPointing(): boolean
	return beamState.target ~= nil
end

------------------------------------------------------------------ world signs
local function makeSign(name: string, size: Vector2): (BillboardGui, TextLabel, TextLabel, UIStroke)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.AlwaysOnTop = false
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.MaxDistance = 260
	gui.ResetOnSpawn = false
	gui.Enabled = false
	-- Child is named Card (not Frame). Probes should FindFirstChild("Card") or FindFirstChildWhichIsA("Frame").
	-- Use offset sizes (not scale) so TextFits works when BillboardGui AbsoluteSize reports 0.
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(math.max(40, size.X - 8), math.max(28, size.Y - 8))
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.08
	frame.ClipsDescendants = true
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	local big = Instance.new("TextLabel")
	big.Name = "Amount"
	big.BackgroundTransparency = 1
	big.Position = UDim2.fromOffset(10, 6)
	big.Size = UDim2.new(1, -20, 0, 28)
	big.Font = Enum.Font.FredokaOne
	big.TextSize = 18
	big.TextColor3 = GOLD
	big.TextTruncate = Enum.TextTruncate.AtEnd
	big.TextXAlignment = Enum.TextXAlignment.Center
	big.TextYAlignment = Enum.TextYAlignment.Center
	big.ClipsDescendants = true
	big.Parent = frame
	local bigInk = Instance.new("UIStroke")
	bigInk.Color = INK
	bigInk.Thickness = 1
	bigInk.Parent = big
	local small = Instance.new("TextLabel")
	small.Name = "Hint"
	small.BackgroundTransparency = 1
	small.AnchorPoint = Vector2.new(0.5, 1)
	small.Position = UDim2.new(0.5, 0, 1, -8)
	small.Size = UDim2.new(1, -20, 0, 22)
	small.Font = Enum.Font.FredokaOne
	small.TextSize = 12
	small.TextColor3 = Color3.fromHex("F8F8F2")
	small.TextTruncate = Enum.TextTruncate.AtEnd
	small.TextXAlignment = Enum.TextXAlignment.Center
	small.TextYAlignment = Enum.TextYAlignment.Center
	small.ClipsDescendants = true
	small.Parent = frame
	return gui, big, small, stroke
end

local function money(n: number): string
	if n >= 1e9 then return string.format("$%.2fB", n / 1e9) end
	if n >= 1e6 then return string.format("$%.2fM", n / 1e6) end
	if n >= 1e4 then return string.format("$%.1fK", n / 1e3) end
	return "$" .. tostring(math.floor(n))
end

local function startSigns()
	local crateSign, crateAmount, crateHint, crateStroke = makeSign("CrateReadySign", Vector2.new(300, 86))
	local sellSign, sellAmount, sellHint, sellStroke = makeSign("ZiaSellSign", Vector2.new(300, 86))
	local pulse = 0
	RunService.Heartbeat:Connect(function(dt)
		pulse += dt
		local glow = 0.5 + 0.5 * math.sin(pulse * 5)
		local a = station()
		if not a then
			crateSign.Enabled = false
			sellSign.Enabled = false
			return
		end
		-- Crate: unclaimed gems waiting in the collection box.
		local crown = a:FindFirstChild("Crown")
		local bank = a:FindFirstChild("Bank")
		crateSign.Adornee = if crown and crown:IsA("BasePart") then crown else bank
		-- Keep under PlayerGui so AbsoluteSize / TextFits (and inspect_ui audits) work.
		if crateSign.Parent ~= playerGui then crateSign.Parent = playerGui end
		crateSign.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
		local stored = a:GetAttribute("StoredCash") or 0
		crateSign.Enabled = stored > 0 and crateSign.Adornee ~= nil
		crateAmount.Text = money(stored) .. " READY"
		crateHint.Text = "Press E · pick up crate"
		crateStroke.Color = GOLD:Lerp(LIME, glow)
		-- Zia: what the carried crate sells for right now.
		local zia = a:FindFirstChild("ZiaMori")
		local head = zia and zia:FindFirstChild("Head", true)
		local sell = a:FindFirstChild("Sell")
		sellSign.Adornee = if head and head:IsA("BasePart") then head else sell
		if sellSign.Parent ~= playerGui then sellSign.Parent = playerGui end
		-- The Sell part sits at Zia's chest; lift the sign clear of her head.
		sellSign.StudsOffsetWorldSpace = Vector3.new(0, if sellSign.Adornee == sell then 7 else 3.4, 0)
		local value = player:GetAttribute("CrateValue") or 0
		local status = player:GetAttribute("CrateStatus")
		sellSign.Enabled = sellSign.Adornee ~= nil
		if value > 0 and status ~= "Polishing" then
			sellAmount.Text = "SELL " .. money(value)
			sellAmount.TextColor3 = LIME
			sellHint.Text = "Zia buys your crate"
			sellStroke.Color = LIME:Lerp(GOLD, glow)
			sellStroke.Thickness = 3
		else
			sellAmount.Text = "ZIA MORI"
			sellAmount.TextColor3 = GOLD
			sellHint.Text = if status == "Polishing" then "Polish finishing…" else "Sells gem crates"
			sellStroke.Color = GOLD
			sellStroke.Thickness = 2
		end
	end)
end

------------------------------------------------------------------ slot highlights
local highlights: { [Instance]: Highlight } = {}

local function refreshHighlights()
	local holding = player:GetAttribute("ArrowFamily") ~= nil
	local wanted: { [Instance]: Color3 } = {}
	if holding then
		local list = pads()
		local any = false
		for _, pad in list do
			if pad:GetAttribute("Bought") and isEmpty(pad) then
				wanted[pad] = LIME
				any = true
			end
		end
		-- Every slot is full: point at the next one to buy, or any slot to replace.
		if not any then
			for _, pad in list do
				if not pad:GetAttribute("Bought") then wanted[pad] = GOLD any = true break end
			end
		end
		if not any then
			for _, pad in list do wanted[pad] = CYAN end
		end
	end
	for pad, h in highlights do
		if not wanted[pad] or not pad.Parent then
			h:Destroy()
			highlights[pad] = nil
		end
	end
	for pad, color in wanted do
		local h = highlights[pad]
		if not h then
			h = Instance.new("Highlight")
			h.Name = "EmptySlotHighlight"
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.FillTransparency = 0.65
			h.OutlineTransparency = 0
			h.Adornee = pad
			h.Parent = pad
			highlights[pad] = h
		end
		h.FillColor = color
		h.OutlineColor = color
	end
end

function Guide.start()
	startSigns()
	task.spawn(function()
		while true do
			refreshHighlights()
			if beamState.target then attachBeam() end
			task.wait(0.4)
		end
	end)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		clearBeam()
		attachBeam()
	end)
end

return Guide
