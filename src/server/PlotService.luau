-- Assigns each of the 6 plots to a player, spawns them there, and handles
-- the top-bar teleport buttons (Sell / Home / Plaza).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PlotService = {}
local Farm = require(script.Parent.Farm)
local ProgressionService = require(script.Parent.ProgressionService)

local plotsFolder: Folder
local playerPlot: { [Player]: Model } = {}
local lastTeleport: { [Player]: number } = {}

local function formatMoney(amount: number): string
	if amount >= 1e9 then
		return string.format("$%.2fB", amount / 1e9)
	elseif amount >= 1e6 then
		return string.format("$%.2fM", amount / 1e6)
	elseif amount >= 1e3 then
		return string.format("$%.1fK", amount / 1e3)
	end
	return "$" .. tostring(math.floor(amount))
end

local function refreshLeaderboard()
	local map = workspace:FindFirstChild("Map")
	local plaza = map and map:FindFirstChild("Plaza")
	local board = plaza and plaza:FindFirstChild("Leaderboard")
	if not board then
		return
	end
	-- Global top 5 from the OrderedDataStore when it is available; this server otherwise.
	local entries = {}
	local seen = {}
	for _, row in ProgressionService.globalTop() or {} do
		table.insert(entries, { name = row.name, cash = row.cash })
		seen[row.name] = #entries
	end
	for _, player in Players:GetPlayers() do
		local ls = player:FindFirstChild("leaderstats")
		local cash = ls and ls:FindFirstChild("Cash") :: IntValue?
		if cash then
			local at = seen[player.Name]
			if at then
				entries[at].cash = math.max(entries[at].cash, cash.Value)
			else
				table.insert(entries, { name = player.DisplayName, cash = cash.Value })
			end
		end
	end
	board:SetAttribute("Scope", if ProgressionService.globalTop() then "ALL SERVERS" else "THIS SERVER")
	table.sort(entries, function(a, b)
		return a.cash > b.cash
	end)
	for _, gui in board:GetDescendants() do
		if gui:IsA("SurfaceGui") and gui.Name == "Artwork" then
			for rank = 1, 5 do
				local row = gui:FindFirstChild("Place" .. rank)
				if row then
					local nameSlot = row:FindFirstChild("NameSlot") :: TextLabel?
					local scoreSlot = row:FindFirstChild("ScoreSlot") :: TextLabel?
					local entry = entries[rank]
					if nameSlot then
						nameSlot.Text = entry and entry.name or "—"
					end
					if scoreSlot then
						scoreSlot.Text = entry and formatMoney(entry.cash) or "—"
					end
				end
			end
		end
	end
end

local function getRemotes(): Folder
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	return remotes
end

local function setOwnerLabel(plot: Model, text: string)
	local post = plot:FindFirstChild("SignPost")
	local sign = post and post:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("OwnerLabel")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- PlotSpawn is a marker, not a SpawnLocation. Bind the engine's spawn
-- before farm setup, including on subsequent character resets.
local function bindSpawn(player: Player, plot: Model)
	local marker = plot:FindFirstChild("PlotSpawn")
	if not marker or not marker:IsA("BasePart") then return end
	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Name = "OwnerSpawn"
	spawnPoint.Anchored = true
	spawnPoint.CanCollide = false
	spawnPoint.CanQuery = false
	spawnPoint.CanTouch = false
	spawnPoint.Transparency = 1
	spawnPoint.Neutral = true
	spawnPoint.Duration = 0
	spawnPoint.Size = Vector3.new(2, 0.2, 2)
	local pos = marker.Position
	local station = plot:FindFirstChild("ArrowStation")
	local facing = station and station:GetPivot().Position
	spawnPoint.CFrame = if facing and (facing - pos).Magnitude > 1
		then CFrame.lookAt(pos, Vector3.new(facing.X, pos.Y, facing.Z))
		else marker.CFrame
	spawnPoint.Parent = plot
	player.RespawnLocation = spawnPoint
end

local function claimPlot(player: Player): Model?
	for i = 1, Config.PLOT_COUNT do
		local plot = plotsFolder:FindFirstChild("Plot" .. i)
		local ownerId = plot and plot:GetAttribute("OwnerUserId")
		if plot and (ownerId == 0 or ownerId == nil) then
			plot:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("PlotIndex", i)
			setOwnerLabel(plot, player.DisplayName .. "'s Plot")
			playerPlot[player] = plot
			bindSpawn(player, plot)
			return plot
		end
	end
	-- The local file has no matchmaking settings. Never share an occupied plot.
	player:Kick("All six plots are taken. Please join another server.")
	return nil
end

local function resetPlot(plot: Model)
	local spawnPoint = plot:FindFirstChild("OwnerSpawn")
	if spawnPoint and spawnPoint:IsA("SpawnLocation") then spawnPoint:Destroy() end
	plot:SetAttribute("OwnerUserId", 0)
	setOwnerLabel(plot, "Unclaimed Plot")
	local standPads = plot:FindFirstChild("StandPads")
	if standPads then
		for _, pad in standPads:GetChildren() do
			pad:SetAttribute("StandId", "")
		end
	end
end

local function releasePlot(player: Player)
	local plot = playerPlot[player]
	if plot then
		resetPlot(plot)
	end
	playerPlot[player] = nil
	lastTeleport[player] = nil
end

local function targetCFrame(player: Player, target: string): CFrame?
	if target == "Home" then
		local plot = playerPlot[player]
		local spawnPart = plot and (plot:FindFirstChild("OwnerSpawn") or plot:FindFirstChild("PlotSpawn"))
		if spawnPart and spawnPart:IsA("BasePart") then
			return spawnPart.CFrame
		end
	elseif target == "Plaza" then
		-- Use the entrance marker so the scoreboard and shop signs stay in view.
		local map = workspace:FindFirstChild("Map")
		local plaza = map and map:FindFirstChild("Plaza")
		local arrival = plaza and plaza:FindFirstChild("PlazaSpawn")
		if arrival and arrival:IsA("SpawnLocation") then
			return arrival.CFrame
		end
		return Config.PLAZA_CFRAME * CFrame.new(0, 3, 8)
	elseif target == "Sell" then
		local plot = playerPlot[player]
		local station = plot and plot:FindFirstChild("ArrowStation")
		local seller = station and station:FindFirstChild("Sell")
		if seller and seller:IsA("BasePart") then
			return seller.CFrame * CFrame.new(0, -3.6, -5) * CFrame.Angles(0, math.pi, 0)
		end
	end
	return nil
end

local function teleport(player: Player, target: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid and humanoid.Health > 0) then
		return
	end
	local cf = targetCFrame(player, target)
	if cf then
		character:PivotTo(cf + Vector3.new(0, humanoid.HipHeight + 3, 0))
	end
end

function PlotService.getPlot(player: Player): Model?
	return playerPlot[player]
end

function PlotService.start(plots: Folder)
	plotsFolder = plots
	ProgressionService.onTopChanged = refreshLeaderboard

	for i = 1, Config.PLOT_COUNT do
		local plot = plotsFolder:FindFirstChild("Plot" .. i)
		if plot and plot:IsA("Model") then
			resetPlot(plot)
		end
	end

	local remotes = getRemotes()
	local teleportRemote = remotes:FindFirstChild("Teleport") :: RemoteEvent?
	if not teleportRemote then
		local r = Instance.new("RemoteEvent")
		r.Name = "Teleport"
		r.Parent = remotes
		teleportRemote = r
	end

	(teleportRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, target: unknown)
		if typeof(target) ~= "string" or not table.find(Config.TeleportTargets, target) then
			return
		end
		local now = os.clock()
		if lastTeleport[player] and now - lastTeleport[player] < Config.TELEPORT_COOLDOWN then
			return
		end
		lastTeleport[player] = now
		teleport(player, target)
	end)

	local function onPlayerAdded(player: Player)
		if playerPlot[player] or player.Parent ~= Players or not claimPlot(player) then
			return
		end
		if not player:FindFirstChild("leaderstats") then
			local leaderstats = Instance.new("Folder")
			leaderstats.Name = "leaderstats"
			local cash = Instance.new("IntValue")
			cash.Name = "Cash"
			cash.Value = 0
			cash.Parent = leaderstats
			leaderstats.Parent = player
			cash.Changed:Connect(refreshLeaderboard)
		else
			local cash = player.leaderstats:FindFirstChild("Cash") :: IntValue?
			if cash then
				cash.Changed:Connect(refreshLeaderboard)
			end
		end

		-- Handle players already loading at the plaza when the server started.
		local function placeAtHome(character: Model)
			local root = character:WaitForChild("HumanoidRootPart", 10)
			if not root then return end
			task.defer(function()
				if player.Character == character and playerPlot[player] and character.Parent then
					teleport(player, "Home")
				end
			end)
		end
		player.CharacterAdded:Connect(placeAtHome)
		if player.Character then task.spawn(placeAtHome, player.Character) end
		Farm.attach(player, playerPlot[player])
		refreshLeaderboard()
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		releasePlot(player)
		task.defer(refreshLeaderboard)
	end)
	refreshLeaderboard()
end


return PlotService
