local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local index = gui:WaitForChild("StandIndex")
local hud = gui:WaitForChild("MainHUD")
local shade = index.Shade
local root = shade.Index
local panel = root.Panel
local Atlas = require(RS:WaitForChild("Shared"):WaitForChild("Atlas"))
local FX = require(script.Parent:WaitForChild("StandVisuals"))
local bank = RS:WaitForChild("StandModels")
local book = player:WaitForChild("Discoveries")
local remote = RS:WaitForChild("Farm")
local hex = Color3.fromHex
local family, form = 1, 1
local favorites = {}
local run = game:GetService("RunService")
local inspect = root.Inspect
local fusionMode = false
local selected, spinning, angle = nil,true,0
local motions = {}
local inspectMotion
local gearId
local gear = {
	{bank.AjaStone,"Red Stone","Production","Collect these in your crate."},
	{bank.CarryCrate,"Treasure Crate","Inventory","Polish for a 30% sale bonus."},
}
for i,group in Atlas.parts do
	table.insert(gear,{bank.Arrows["Arrow"..i],group[1].." Arrow","Conveyor","Awakens one of "..#group[3].." Stands in this tier."})
end
local function fit()
	local size=index.AbsoluteSize
	root.Fit.Scale=math.max(.1,math.min((size.X-24)/960,(size.Y-24)/600))
	index.Notice.Size=UDim2.fromOffset(math.min(650,size.X-24),math.min(40,size.Y*.08))
end
fit()
index:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

local function clear(view)
	motions[view]=nil
	for _,child in view:GetChildren() do
		if child:IsA("Camera") or child:IsA("Model") then child:Destroy() end
	end
end

local function portrait(view,id,open,large,item)
	clear(view)
	local template=item or bank[Atlas.key(family,id)].Stand
	local clone=template:Clone()
	local bounds,size=clone:GetBoundingBox()
	clone:PivotTo(bounds:Inverse()*clone:GetPivot())
	local camera=Instance.new("Camera")
	camera.FieldOfView=32
	local aspect = view.Size.X.Offset / view.Size.Y.Offset
	local distance = math.max(size.Y * 2.28, (size.X + .25 * size.Z) / aspect * 2.12) + size.Z * .48
	if not item and form > 1 then distance *= 1.10 end
	if large then distance = math.max(distance, math.max(size.Z, size.X) * 2.15) end
	camera.CFrame=CFrame.lookAt(Vector3.new(.13,.083,-1)*distance,Vector3.zero)
	camera.Parent=view
	view.CurrentCamera=camera
	view.Ambient=hex("9586A8")
	view.LightColor=hex("FFF0D3")
	view.LightDirection=Vector3.new(-.76,-.73,.48)
	view.ImageColor3=hex(open and "FFFFFF" or "665F78")
	clone.Parent=view
	local motion=item and function() end or FX.apply(clone,form,false)
	if large then
		angle=.12
		inspectMotion=function(t,dt)
			if spinning then angle+=dt*.54 end
			camera.CFrame=CFrame.lookAt(Vector3.new(math.sin(angle),.07,-math.cos(angle))*distance,Vector3.zero)
			motion(t)
		end
	else
		motions[view]=motion
	end
end

local last=0
run.PreRender:Connect(function()
	if not shade.Visible then return end
	local t=os.clock()
	local dt=t-last
	if dt<1/30 then return end
	last=t
	if inspectMotion then
		inspectMotion(t,math.min(dt,.1))
	else
		for view,move in motions do
			local y=view.AbsolutePosition.Y-panel.Grid.AbsolutePosition.Y
			if y>-view.AbsoluteSize.Y and y<panel.Grid.AbsoluteSize.Y then move(t) end
		end
	end
end)

local function closePreview()
	inspectMotion=nil
	selected=nil
	gearId=nil
	inspect.Visible=false
	clear(inspect.Portrait)
end

local function showPreview(id)
	local group,mut=Atlas.parts[family],Atlas.forms[form]
	if not Atlas.allowed(family,id,form) then return end
	local row=group[3][id]
	local found=book:GetAttribute(Atlas.token(family,id,form))
	selected=id
	inspect.Visible=true
	inspect.Stand.Text=row[1]
	inspect.User.Text="User  •  "..row[2]
	inspect.Family.Text=group[1].."  •  "..mut.tier
	inspect.Family.TextColor3=hex(group[2])
	inspect.Form.Text=mut[1].."   ×"..mut[3].." cash"
	inspect.Form.TextColor3=hex(mut[2])
	inspect.Portrait.Edge.Color=hex(mut[2])
	inspect.Portrait.BackgroundColor3=hex("110D23"):Lerp(hex(mut[2]),.17)
	local slotsBought = 0
	local plotIdx = player:GetAttribute("PlotIndex")
	local plotModel = plotIdx and workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. tostring(plotIdx))
	local padsFolder = plotModel and plotModel:FindFirstChild("StandPads")
	if padsFolder then
		for _, pad in padsFolder:GetChildren() do
			if pad:GetAttribute("Bought") then slotsBought += 1 end
		end
	end
	local how
	if mut.recipe then
		local r1, r2 = Atlas.forms[mut.recipe[1]], Atlas.forms[mut.recipe[2]]
		local ok1 = book:GetAttribute(Atlas.token(family, id, mut.recipe[1])) == true
		local ok2 = book:GetAttribute(Atlas.token(family, id, mut.recipe[2])) == true
		how = string.format("Fusion House  •  Slots %d/10\nRecipe: %s (%s) + %s (%s)",
			slotsBought, r1[1], ok1 and "Have" or "Need", r2[1], ok2 and "Have" or "Need")
	elseif mut.cost then
		local foundMut = 0
		for j = 2, #Atlas.formWeights do
			if book:GetAttribute(Atlas.token(family, id, j)) then foundMut += 1 end
		end
		how = string.format("Fusion House  •  Slots %d/10\nExclusive unlock: %d/3 mutations found", slotsBought, foundMut)
	else
		how = string.format("%.6g%% per roll  •  1 in %s", mut.chance, string.format("%d", math.floor(100/mut.chance+.5)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
	end
	inspect.Description.Text=row[3].."\n\n"..mut.description.."\n"..how
	inspect.Count.Text=string.format("%s   •   $%.2f/s",found and "Collected" or "Undiscovered",Atlas.rate(family,form,book:GetAttribute("Claims")))
	inspect.Evolve.Visible=mut.cost~=nil and not found
	if inspect.Evolve.Visible then
		local ready=Atlas.canEvolve(book,family,id,form)
		inspect.Evolve.Title.Text=(ready and "Evolve" or "Missing ingredients").."  •  $"..mut.cost
		inspect.Evolve.BackgroundColor3=hex(ready and "AF2163" or "564870")
	end
	portrait(inspect.Portrait,id,true,true)
end
local function showGear(i)
	closePreview()
	gearId=i
	local item=gear[i]
	inspect.Visible=true
	inspect.Evolve.Visible=false
	inspect.Family.Text="ITEM INDEX"
	inspect.Stand.Text=item[2]
	inspect.User.Text=item[3]
	inspect.Form.Text=""
	inspect.Description.Text=item[4]
	inspect.Count.Text=i.." / "..#gear
	portrait(inspect.Portrait,nil,true,true,item[1])
end
root.Gear.Activated:Connect(function() showGear(1) end)
local function step(dir)
	if gearId then showGear((gearId-1+dir)%#gear+1) return end
	if not selected then return end
	local n=#Atlas.parts[family][3]
	for k=1,n do
		local id=(selected-1+dir*k)%n+1
		if Atlas.allowed(family,id,form) then showPreview(id) return end
	end
end
inspect.Next.Activated:Connect(function() step(1) end)
inspect.Previous.Activated:Connect(function() step(-1) end)
inspect.Back.Activated:Connect(closePreview)
inspect.Spin.Activated:Connect(function()
	spinning=not spinning
	inspect.Spin.Title.Text=spinning and "Pause turntable" or "Resume turntable"
end)
inspect.Evolve.Activated:Connect(function()
	if selected and Atlas.canEvolve(book,family,selected,form) then
		remote:FireServer("Evolve",{family,selected,form})
	end
end)

local function available(i,j)
	for id in Atlas.parts[i][3] do
		if Atlas.allowed(i,id,j) then return true end
	end
	return false
end

local function draw()
	if not shade.Visible then return end
	local count,total,ready=0,0,false
	local discoveries=book:GetAttributes()
	local group,mut=Atlas.parts[family],Atlas.forms[form]
	for i,tier in Atlas.parts do
		local q=panel.Families["Family"..i]
		local color=hex(tier[2])
		q.Edge.Color=i==family and hex("FFFFFF") or color
		q.Edge.Thickness=i==family and 3.5 or 2
		for j in Atlas.forms do
			local n,found=0,0
			for k in tier[3] do
				if not Atlas.allowed(i,k,j) then continue end
				n+=1
				if discoveries[Atlas.token(i,k,j)] then found+=1 end
			end
			total+=n
			count+=found
			if n>0 and found==n and not discoveries["Set"..i.."_"..j] then ready=true end
			if j==form then
				q.Count.Text=n==0 and "—" or found.."/"..n
				q.Track.Fill.Size=UDim2.fromScale(found/math.max(1,n),1)
				q.Track.Fill.BackgroundColor3=color
			end
		end
	end
	local pos=6
	for j,m in Atlas.forms do
		local button=root.Forms["Form"..j]
		button.Visible=(not fusionMode or m.cost~=nil) and available(family,j)
		if button.Visible then
			button.Position=UDim2.fromOffset(6,pos)
			button.Edge.Color=hex(j==form and "FFFFFF" or "0B0917")
			button.Edge.Thickness=j==form and 3.5 or 2.5
			pos+=59
		end
	end
	root.Forms.CanvasSize=UDim2.fromOffset(0,pos+3)
	panel.Summary.GroupTitle.Text='<font color="#'..group[2]..'">'..group[1]..'</font>  •  <font color="#'..(form>1 and mut[2] or "F8F8F2")..'">'..mut[1]..'</font>'
	root.Items.Title.Text=fusionMode and "All forms" or "Fusions"
	root.Foot.Text=fusionMode and "Fusion House  •  Unlock 10 slots  •  Keep both originals" or "Inspect any card  •  Complete sets for +2% cash"
	local order=0
	for k=1,12 do
		local card=panel.Grid["Card"..k]
		local row=group[3][k]
		card.Visible=row~=nil and Atlas.allowed(family,k,form)
		if not card.Visible then clear(card.Portrait) continue end
		card.Position=UDim2.fromOffset(7+171*(order%3),5+232*math.floor(order/3))
		order+=1
		local token=Atlas.token(family,k,form)
		local open=discoveries[token]==true
		card.Lock.Visible=not open
		local dt=card.Details
		dt.Visible=open
		dt.Stand.Text=row[1]
		dt.User.Text=string.format("$%.2f/s",Atlas.rate(family,form,discoveries.Claims)):gsub("%.00/","/")
		dt.Form.Text=mut[1]
		dt.Family.Text=group[1]
		dt.Favorite.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
		portrait(card.Portrait,k,open,false)
	end
	panel.Grid.CanvasSize=UDim2.fromOffset(0,232*math.ceil(order/3)+6)
	panel.Header.Percent.Text=math.floor(100*count/total).."% Completed ("..count.."/"..total..")"
	root.Bonus.Text=string.format("Current bonus  ×%.2f",1+.02*(discoveries.Claims or 0))
	root.Claim.Active=ready
	root.Claim.BackgroundColor3=hex(ready and "00BDE4" or "524E65")
	if selected then showPreview(selected) end
end

local function chooseTier(i)
	family=i
	if not available(i,form) or (fusionMode and not Atlas.forms[form].cost) then
		form=fusionMode and #Atlas.forms-9 or 1
	end
	panel.Grid.CanvasPosition=Vector2.zero
	draw()
end
for i in Atlas.parts do panel.Families["Family"..i].Activated:Connect(function() chooseTier(i) end) end
for j in Atlas.forms do
	root.Forms["Form"..j].Activated:Connect(function()
		form=j
		panel.Grid.CanvasPosition=Vector2.zero
		draw()
	end)
end
for id=1,12 do
	local q=panel.Grid["Card"..id]
	q.Hit.Activated:Connect(function() showPreview(id) end)
	q.Details.Favorite.Activated:Connect(function()
		local token=Atlas.token(family,id,form)
		favorites[token]=not favorites[token]
		q.Details.Favorite.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
	end)
end
root.Claim.Activated:Connect(function()
	if root.Claim.Active then remote:FireServer("Claim") end
end)
local queued=false
book.AttributeChanged:Connect(function()
	if queued or not shade.Visible then return end
	queued=true
	task.defer(function() queued=false draw() end)
end)
local function openIndex(fusing)
	closePreview()
	for _,name in {"InventoryPanel","ShopPanel","StorePanel"} do hud[name].Visible=false end
	hud.Enabled=false
	index.Notice.Visible=false
	shade.Visible=true
	fusionMode=fusing
	form=fusing and #Atlas.forms-9 or 1
	root.Forms.CanvasPosition=Vector2.zero
	chooseTier(family)
	if fusionMode then
		local targetY = math.max(0, (root.Forms["Form"..form].Position.Y.Offset - 6) * root.Fit.Scale)
		root.Forms.CanvasPosition = Vector2.new(0, targetY)
	end
end
root.Items.Activated:Connect(function() openIndex(not fusionMode) end)
hud.LeftMenu.IndexButton.Activated:Connect(function() openIndex(false) end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt,who)
	if prompt.Name=="OpenFusion" and who==player then openIndex(true) end
end)
panel.Header.Close.Activated:Connect(function()
	closePreview()
	shade.Visible=false
	hud.Enabled=true
	for i=1,12 do clear(panel.Grid["Card"..i].Portrait) end
end)

local output=Instance.new("AudioDeviceOutput",gui)
local function chime(indexId)
	local mut=Atlas.forms[indexId]
	-- Each announced tier gets its own motif; Transcendent forms keep the longest fanfare.
	local motifs={
		Mythical={.8,1,1.2},
		Divine={1,1.26,1.5,1.26,1.5},
		Exclusive={.7,.94,1.26,1.5},
		Fusion={.6,.8,.6,1.2},
	}
	local notes=motifs[mut.tier]
	if mut.tier=="Transcendent" then
		notes=mut.effect=="heaven" and {1,1.26,1.5,2,2.5,3} or {.94,.74,.56,.38,.28,.2}
	end
	for j,speed in (notes or {1,1.26}) do
		task.delay(j*.14,function()
			local sound=Instance.new("AudioPlayer")
			sound.Asset="rbxasset://sounds/volume_slider.ogg"
			sound.PlaybackSpeed=speed
			sound.Volume=.6
			local wire=Instance.new("Wire",sound)
			wire.SourceInstance=sound
			wire.TargetInstance=output
			sound.Parent=output
			sound:Play()
			game:GetService("Debris"):AddItem(sound,4)
		end)
	end
end
local ticket=0
remote.OnClientEvent:Connect(function(message,announcement)
	ticket+=1
	local current=ticket
	index.Notice.Text=message
	index.Notice.Visible=true
	if announcement then chime(announcement) end
	task.delay(announcement and 6 or 2.6,function()
		if ticket==current then index.Notice.Visible=false end
	end)
end)
