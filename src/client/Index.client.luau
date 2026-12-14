local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local index = gui:WaitForChild("StandIndex")
local hud = gui:WaitForChild("MainHUD")
local shade = index.Shade
local root = shade.Index
local panel = root.Panel
local Atlas = require(RS:WaitForChild("Shared"):WaitForChild("Atlas"))
local bank = RS:WaitForChild("StandModels")
local book = player:WaitForChild("Discoveries")
local remote = RS:WaitForChild("Farm")
local hex = Color3.fromHex
local family, form = 1, 1
local favorites = {}
local total = #Atlas.parts * #Atlas.forms * #Atlas.odds
local function fit()
	local size = index.AbsoluteSize
	root.Fit.Scale = math.min(1.15,(size.X-14)/960,(size.Y-12)/600)
	index.Notice.Size=UDim2.fromOffset(math.min(550,size.X-24),math.min(35,size.Y*.07))
end
fit()
index:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

local function portrait(view,model,open)
	view:ClearAllChildren()
	local camera=Instance.new("Camera")
	camera.FieldOfView=32
	camera.CFrame=CFrame.lookAt(Vector3.new(0,3.9,-13.9),Vector3.new(0,3.3,0))
	camera.Parent=view
	view.CurrentCamera=camera
	local clone=model:Clone()
	for _,part in clone:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		if not open then
			part.Material=Enum.Material.SmoothPlastic
			part.Color=Color3.new()
		elseif part.Name=="Flux" or part.Name=="Satellite" then
			part.Color=hex(Atlas.forms[form][2])
		end
	end
	view.Ambient = open and hex("DAD2EF") or Color3.new()
	view.LightColor = open and hex("FFF8ED") or Color3.new()
	clone.Parent=view
end

local function draw()
	if not shade.Visible then return end
	local count,ready=0,false
	local discoveries = book:GetAttributes()
	local function progress(parent,n,color)
		parent.Track.Fill.Size=UDim2.fromScale(n/#Atlas.odds,1)
		parent.Track.Fill.BackgroundColor3=color
	end
	for i,group in Atlas.parts do
		local q=panel.Families["Family"..i]
		local color=hex(group[2])
		q.Edge.Color=i==family and hex("FFFFFF") or color
		q.Edge.Thickness=i==family and 3 or 1.5
		for j in Atlas.forms do
			local found=0
			for k in group[3] do
				if discoveries[Atlas.token(i,k,j)] then found+=1 end
			end
			count+=found
			if found == #group[3] and not discoveries["Set"..i.."_"..j] then ready=true end
			if form==j then
				local fraction=found.."/"..#group[3]
				q.Count.Text=fraction
				progress(q,found,color)
				if family==i then
					panel.Summary.Count.Text=fraction.." collected"
					progress(panel.Summary,found,color)
				end
			end
		end
	end
	for j in Atlas.forms do
		root.Forms["Form"..j].Edge.Color=hex(j==form and "FFFFFF" or "0B0917")
		root.Forms["Form"..j].Edge.Thickness=j==form and 3 or 2
	end
	local group=Atlas.parts[family]
	local mut=Atlas.forms[form]
	local accent=hex(group[2])
	local bg=hex("0C0A22"):Lerp(accent,.24)
	panel.Summary.GroupTitle.Text=group[1]
	panel.Summary.GroupTitle.TextColor3=accent
	panel.Summary.Edge.Color=accent
	panel.Summary.BackgroundColor3=bg
	panel.Summary.Sub.Text="Part "..family.." of "..#Atlas.parts.."  •  "..mut[1]
	for k,duo in group[3] do
		local q=panel.Grid["Card"..k]
		local token=Atlas.token(family,k,form)
		local open=discoveries[token]==true
		q.BackgroundColor3=bg
		q.Edge.Color=accent
		q.Lock.Visible=not open
		q.Odds.Visible=not open
		local d=q.Details
		d.Visible=open
		d.Stand.Text=duo[1]
		d.User.Text=duo[2]
		d.Form.Text=mut[1].."  ×"..mut[3]
		d.Family.Text=group[1]
		d.Family.TextColor3=accent
		d.Favorite.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
		portrait(q.Portrait,bank[Atlas.key(family,k)],open)
	end
	panel.Header.Total.Text=count.."/"..total.." Stands Collected"
	panel.Header.Percent.Text=math.floor(100*count/total).."% Completed ("..count.."/"..total..")"
	root.Bonus.Text=string.format("Current bonus  ×%.2f",1+.02*(discoveries.Claims or 0))
	root.Claim.Active=ready
	root.Claim.BackgroundColor3=hex(ready and "00BDE4" or "524E65")
	root.Claim.Title.TextColor3=hex(ready and "FFFFFF" or "B1AFC0")
end

for i in Atlas.parts do
	panel.Families["Family"..i].Activated:Connect(function()
		family=i
		panel.Grid.CanvasPosition=Vector2.zero
		draw()
	end)
end
for i in Atlas.forms do
	root.Forms["Form"..i].Activated:Connect(function()
		form=i
		panel.Grid.CanvasPosition=Vector2.zero
		draw()
	end)
end
for i in Atlas.odds do
	local fav=panel.Grid["Card"..i].Details.Favorite
	fav.Activated:Connect(function()
		local token=Atlas.token(family,i,form)
		favorites[token]=not favorites[token]
		fav.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
	end)
end
root.Claim.Activated:Connect(function()
	if root.Claim.Active then remote:FireServer("Claim") end
end)
book.AttributeChanged:Connect(draw)
hud.LeftMenu.IndexButton.Activated:Connect(function()
	for _,name in {"InventoryPanel","ShopPanel","StorePanel"} do hud[name].Visible=false end
	hud.Enabled=false
	index.Notice.Visible=false
	shade.Visible=true
	draw()
end)
panel.Header.Close.Activated:Connect(function()
	shade.Visible=false
	hud.Enabled=true
	for i in Atlas.odds do panel.Grid["Card"..i].Portrait:ClearAllChildren() end
end)
local ticket=0
remote.OnClientEvent:Connect(function(message)
	ticket+=1
	local current=ticket
	index.Notice.Text=message
	index.Notice.Visible=not shade.Visible
	task.delay(2.6,function()
		if ticket==current then index.Notice.Visible=false end
	end)
end)
