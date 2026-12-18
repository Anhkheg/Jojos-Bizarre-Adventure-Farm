-- Inventory value lives in the farm session. Tools and the display crate are
-- projections of that state and never determine how much a player is paid.
local Atlas = require(game:GetService("ReplicatedStorage").Shared.Atlas)
local Crates = {}

local function boosted(raw)
	return math.round(raw * (100 + Atlas.polishPercent) / 100)
end

local function sellValue(s, raw, polished)
	return math.round((raw + boosted(polished)) * (s.cashMult or 1))
end

local function resize(a, amount)
	if a:GetAttribute("StoredCash") == amount then return end
	local crate = a.CollectionCrate
	local base = crate:GetPivot()
	local height = math.min(Atlas.crateHeightLimit, 2.3 + math.sqrt(amount) * .15)
	for _, part in crate:GetChildren() do
		if part:GetAttribute("Extend") then
			local offset = base:PointToObjectSpace(part.Position)
			part.Size = Vector3.new(part.Size.X, height, part.Size.Z)
			part.CFrame = base * CFrame.new(offset.X, height/2, offset.Z)
		end
	end
	crate.Rim:PivotTo(base * CFrame.new(0, height, 0))
	a.Crown.CFrame = base * CFrame.new(0, height + 3.45, 0)
	a:SetAttribute("StoredCash", amount)
	a:SetAttribute("CrateHeight", height)
	for i, gem in crate.Rim.Treasure:GetChildren() do
		local visible = amount >= (i-1)*50 + 1
		for _, p in gem:GetChildren() do
			p.Transparency = visible and 0 or 1
		end
	end
	a.ValueSign.Face.Amount.Text = "Crate  •  $" .. amount
	a.Bank.Collect.ObjectText = "$" .. amount
end

local function removeTool(s)
	if s.tool then
		s.tool:Destroy()
		s.tool = nil
	end
end

local function equip(s)
	local character = s.owner.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local bag = s.owner:FindFirstChildOfClass("Backpack")
	if s.closed or s.busy or not bag or not hum or hum.Health <= 0 then return end
	if s.raw + s.polished == 0 then return end
	removeTool(s)
	local tool = Instance.new("Tool")
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Name = "Crate $" .. sellValue(s, s.raw, s.polished)
	tool.ToolTip = s.raw > 0 and "Polish for +30% or sell to Zia" or "Polished • Sell to Zia"
	tool:SetAttribute("FarmCrate", true)
	tool:SetAttribute("Polished", s.raw == 0)
	tool.Parent = bag
	s.tool = tool
	hum:EquipTool(tool)
end

function Crates.attach(s)
	s.raw, s.polished = 0, 0
	table.insert(s.connections, s.owner.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		s.owner:WaitForChild("Backpack", 10)
		if character == s.owner.Character then equip(s) end
	end))
end

function Crates.refresh(s)
	local a = s.station
	local amount = math.floor(s.bank)
	resize(a, amount)
	local current = sellValue(s, s.raw, s.polished)
	local quote = sellValue(s, 0, s.polished + s.raw)
	local panel = a.HamonPolisher.Quote.Face
	panel.Before.Text = "$" .. current
	panel.After.Text = "$" .. quote
	a.Bank.Collect.Enabled = amount > 0 and not s.busy
	a.Sell.Sell.Enabled = not s.busy
	a.Sell.Sell.ObjectText = current > 0 and ("Zia Mori  •  $" .. current) or "Zia Mori"
	a.Enhance.Enhance.Enabled = not s.busy
	a.Enhance.Enhance.ActionText = s.raw == 0 and current > 0 and "Already polished" or "Polish Crates"
	a.HamonPolisher.Title.Face.Title.Text = s.busy and "POLISHING..." or "HAMON POLISHER"
	s.owner:SetAttribute("CrateValue", current)
	local status = if current == 0 then "Empty" elseif s.busy then "Polishing"
		elseif s.raw > 0 and s.polished > 0 then "Partly polished"
		elseif s.raw > 0 then "Unpolished" else "Polished"
	s.owner:SetAttribute("CrateStatus", status)
end

function Crates.use(s, action, tell)
	if s.busy then return end
	if action == "Collect" then
		local amount = math.floor(s.bank)
		if amount < 1 then return end
		s.bank -= amount
		s.raw += amount
		equip(s)
		tell(s, "Crate picked up • Polish for +30% or sell to Zia")
	elseif s.raw + s.polished == 0 then
		tell(s, "Take a crate from your collection box first")
	elseif action == "Sell" then
		local cash = sellValue(s, s.raw, s.polished)
		s.raw, s.polished = 0, 0
		removeTool(s)
		s.cash.Value += cash
		tell(s, "Zia bought your crates for $" .. cash)
	elseif action == "Enhance" then
		if s.raw == 0 then
			tell(s, "Already polished • Ready to sell")
			return
		end
		s.busy = true
		removeTool(s)
		local a = s.station
		a:SetAttribute("PolishStarted", workspace:GetServerTimeNow())
		task.delay(Atlas.polishTime * (s.polishMult or 1), function()
			if s.closed then return end
			s.polished += s.raw
			s.raw, s.busy = 0, false
			a:SetAttribute("PolishStarted", nil)
			equip(s)
			Crates.refresh(s)
			tell(s, "Polished +30% • Sell to Zia for $" .. sellValue(s, 0, s.polished))
		end)
	end
end

-- A saved crate the player was carrying comes back as the same tool.
function Crates.restore(s, raw, polished)
	s.raw, s.polished = raw, polished
	equip(s)
end

function Crates.detach(s)
	s.closed = true
	s.raw, s.polished, s.busy = 0, 0, false
	s.station:SetAttribute("PolishStarted", nil)
	removeTool(s)
end

return Crates
