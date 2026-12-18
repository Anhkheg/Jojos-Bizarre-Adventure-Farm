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
-- Extend templates only where the roster exceeds the original Index capacity.
local function template(parent,prefix,i,source)
	local item = parent:FindFirstChild(prefix..i)
	if not item then
		item = parent[prefix..source]:Clone()
		item.Name = prefix..i
		item.Parent = parent
	end
	return item
end
for i,group in Atlas.parts do
	local q = template(panel.Families,"Family",i,6)
	q.Visible = true
	q.Position = UDim2.fromOffset(6,6+(i-1)*65)
	q:FindFirstChild("Name").Text = group[1]
	local color = hex(group[2])
	q.Paint.Color = ColorSequence.new(color,color:Lerp(hex("251745"),.62))
end
panel.Families.CanvasSize = UDim2.fromOffset(0,#Atlas.parts*65+5)
-- Keep the header lettering inside the ribbon, before its angled end.
panel.Header.SFX.Position = UDim2.fromOffset(231,9)
panel.Header.SFX.Size = UDim2.fromOffset(80,53)
local ROW_STEP = 232
local function gridCanvasHeight(count: number, cardHeight: number): number
	if count <= 0 then
		return 0
	end
	local rows = math.ceil(count / 3)
	-- Use the real card height, not ROW_STEP: step is spacing, height is 223.
	return 5 + ROW_STEP * (rows - 1) + cardHeight + 12
end
for k=1,Atlas.maxGroup do
	local card = template(panel.Grid,"Card",k,12)
	-- Clones start Visible; hide extras until draw() places the active roster.
	if k > 12 then
		card.Visible = false
		card.Position = UDim2.fromOffset(7,5)
	end
end
-- Place file still ships a 3-row canvas (690) while cards 10–12 sit on row 4.
local cardHeight = panel.Grid.Card1.Size.Y.Offset
panel.Grid.CanvasSize = UDim2.fromOffset(0, gridCanvasHeight(12, cardHeight))
panel.Grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
root.Forms.AutomaticCanvasSize = Enum.AutomaticSize.Y
-- Use the clear band between the name and income. Keep the discovery
-- badge visible without masking the middle of the Stand.
for k=1,Atlas.maxGroup do
	local card = panel.Grid["Card"..k]
	card.Portrait.Position = UDim2.fromOffset(1,29)
	card.Portrait.Size = UDim2.fromOffset(160,114)
	card.Lock.Position = UDim2.fromOffset(7,33)
	local badge = card.Lock:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	badge.Scale = .32
	badge.Parent = card.Lock
end
for _,q in root.Forms:GetChildren() do
	local j = tonumber(q.Name:match("^Form(%d+)$"))
	if not j then continue end
	local m = Atlas.forms[j]
	if not m then
		q:Destroy()
		continue
	end
	q.Title.Text = m[1]
	q.Factor.Text = string.format("%.2f%%  •  ×%.2f",m.chance,m[3])
	local color = hex(m[2])
	q.Paint.Color = ColorSequence.new(color,color:Lerp(hex("180A31"),.6))
end
root.Items.Title.Text = "Stats"
root.Claim.Title.Text = "Mutation Lab"
root.Claim.BackgroundColor3 = hex("047EA4")
root.Claim.Active = true
root.Foot.Text = "Inspect any card  •  Choose a tier and mutation"
root.Bonus.Text = "One mutation per Stand  •  No stacking"
-- A page inside the existing Index, using its responsive Fit and color system.
local lab = root:FindFirstChild("Economy") or Instance.new("Frame")
lab.Name = "Economy"
lab.Position = inspect.Position
lab.Size = inspect.Size
lab.ZIndex = 9
lab.BackgroundColor3 = hex("160F2C")
lab.BorderSizePixel = 0
lab.Visible = false
lab.Parent = root
local function round(node, radius, color)
	local corner = Instance.new("UICorner",node)
	corner.CornerRadius = UDim.new(0,radius)
	if color then
		local stroke = Instance.new("UIStroke",node)
		stroke.Color = hex(color)
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
end
round(lab,18,"A96BFC")
local function box(parent,class,name,x,y,w,h,bg)
	local v = Instance.new(class)
	v.Name = name
	v.Position = UDim2.fromOffset(x,y)
	v.Size = UDim2.fromOffset(w,h)
	v.BorderSizePixel = 0
	v.BackgroundTransparency = bg and 0 or 1
	if bg then v.BackgroundColor3 = hex(bg) end
	v.Parent = parent
	return v
end
local function label(p,name,x,y,w,h,str,color,size)
	local v = box(p,"TextLabel",name,x,y,w,h)
	v.Font = Enum.Font.FredokaOne
	v.TextColor3 = hex(color or "FAF7FF")
	v.TextScaled = true
	v.Text = str
	local limit = Instance.new("UITextSizeConstraint",v)
	limit.MaxTextSize = size or 18
	return v
end
local function button(p,name,x,y,w,h,str,cb)
	local v = box(p,"TextButton",name,x,y,w,h,"642BAC")
	v.Text = ""
	round(v,9,"0C081B")
	label(v,"Title",6,3,w-12,h-6,str,nil,21)
	v.Activated:Connect(cb)
	return v
end
local function input(p,name,x,y,w,h,value)
	local v = box(p,"TextBox",name,x,y,w,h,"110B24")
	round(v,6,"675192")
	v.Text = tostring(value)
	v.TextSize = 18
	v.TextColor3 = hex("83F7F0")
	v.Font = Enum.Font.FredokaOne
	v.ClearTextOnFocus = true
	return v
end
local function fmt(n, decimals)
	local s = string.format("%."..(decimals or 2).."f",n)
	local whole, tail = s:match("^(%d+)(.*)$")
	whole = whole:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
	return whole..(tail == ".00" and "" or tail)
end
local function money(value) return "$"..fmt(value) end
local function pct(p)
	if p < 1 and p >= .99995 then return ">99.99%" end
	return string.format("%.2f%%",100*p)
end
local function number(boxInput,previous,low,high)
	local n = tonumber(boxInput.Text)
	if not n or n%1 ~= 0 or n<low or n>high then n = previous end
	boxInput.Text = tostring(n)
	return n
end
local mutation = Atlas.mutation
local forms, tiers = Atlas.forms, Atlas.parts
local maxRate = Atlas.rate(#tiers,#forms)
local titleBand = box(lab,"Frame","Ribbon",12,11,920,51,"60279C")
round(titleBand,12)
local gradient = Instance.new("UIGradient",titleBand)
titleBand.BackgroundColor3 = Color3.new(1,1,1)
gradient.Color = ColorSequence.new(hex("963DE9"),hex("381659"))
label(titleBand,"Title",14,4,230,42,"MUTATION LAB",nil,30)
label(titleBand,"Stats",252,8,592,35,string.format("%d Stands   /   %d variants     •     %.4f× average     •     +%.2f%%",Atlas.count,Atlas.variants,mutation.mean,(mutation.mean-1)*100),"FFE49B",21)
local tabs = {}
local pages = {"Odds","Tiers","Income / s","Roll spend","Simulate","Farm","Checks"}
local body = box(lab,"Frame","Data",12,117,920,446)
local page = 1
local draws, sampleSize, results = 1000, 0, {}
local forecast = {}
local simRng = Random.new()
local modelCount = 0
for _,tier in tiers do
	for _,row in tier[3] do
		local model = bank:FindFirstChild(row[1])
		if model and model:FindFirstChild("Stand") and model.Stand:FindFirstChildWhichIsA("BasePart",true) then modelCount+=1 end
	end
end
local function readFarm()
	for i in tiers do forecast[i] = table.create(#forms,0) end
	local inventory = player:FindFirstChild("OwnedStands")
	if inventory then
		for _,node in inventory:GetChildren() do
			if (node:GetAttribute("Slot") or 0)>0 then
				forecast[node:GetAttribute("Family")][node:GetAttribute("Form")] += 1
			end
		end
	end
end
readFarm()
local function total()
	local sum = 0
	for i,group in forecast do
		for j,n in group do sum += math.round(Atlas.rate(i,j)*100)*n end
	end
	return sum/100
end
local function row(y,h,i)
	local frame = box(body,"Frame","Row"..i,0,y,920,h,i%2==0 and "2F204E" or "24193D")
	round(frame,7)
	return frame
end
local function cell(r,x,width,value,tint)
	return label(r,"Cell"..x,x+4,2,width-8,r.Size.Y.Offset-4,tostring(value),tint,17)
end
local function line(r,widths,values,color)
	local x = 0
	for k,w in widths do
		cell(r,x,w,values[k],k==1 and color or nil)
		x+=w
	end
end
local function message(str)
	return label(body,"Summary",2,0,916,38,str,"97F6E6",20)
end
local function footer(str)
	return label(body,"Note",2,414,916,30,str,"D7C8FF",17)
end
local function display(id)
	page = id
	for i,q in tabs do q.BackgroundColor3 = hex(i==id and "008B9E" or "54278A") end
	body:ClearAllChildren()
	if id==7 then
		local checks = Atlas.validate()
		table.insert(checks,{"Stand models in game",modelCount==Atlas.count,modelCount.." / "..Atlas.count.." models with a Stand rig"})
		local passed = 0
		for _,c in checks do if c[2] then passed += 1 end end
		message(string.format("%d / %d checks passed   •   derived live from the shared configuration",passed,#checks))
		local widths = {80,330,510}
		for i,c in checks do
			local r = row(41+(i-1)*26,24,i)
			line(r,widths,{c[2] and "PASS" or "FAIL",c[1],c[3]},c[2] and "7CFF9B" or "FF5C7A")
		end
		return
	end
	if id==2 then
		local level = player:GetAttribute("UnlockedTier") or 1
		message("Tier progression   •   Unlock at the conveyor, then select a tier before rolling")
		local widths = {185,90,120,180,150,195}
		line(row(43,34,0),widths,{"Tier","Stands","Base / s","Unlock","Per roll","Status"})
		for i,g in tiers do
			local status = i==(player:GetAttribute("RollTier") or 1) and "Selected" or i<=level and "Unlocked" or i==level+1 and "Next" or "Locked"
			line(row(82+(i-1)*47,43,i),widths,{i.."   "..g[1],#g[3],money(g.base),money(g.unlock),money(g.roll),status},g[2])
		end
		local ok = modelCount==Atlas.count
		footer(string.format("%d/%d models   •   %d tiers   •   %s total weight   •   %s",modelCount,Atlas.count,#tiers,fmt(mutation.total),ok and "Roster, prices & odds valid" or "Missing models"))
		return
	end
	local matrix = id==3 or id==4 or id==6
	local widths = id==1 and {165,85,135,130,130,130,145} or {165,124,135,146,160,190}
	local farmSum
	if id==1 then
		message(string.format("%s Normal   •   %s mutated   •   %s tickets   •   %s max / s",pct(forms[1].p),pct(1-forms[1].p),fmt(mutation.total),money(maxRate)))
		line(row(41,29,0),widths,{"Mutation","Rank","Weight","P / roll","Income","Avg rolls","Odds"})
		footer("Rank increases with rarity and payout. All tiers use one distribution totaling "..pct(forms[#forms].upper/mutation.total)..".")
	elseif id==5 then
		label(body,"Prompt",0,0,95,36,"Rolls")
		local entry = input(body,"RollCount",98,2,128,32,draws)
		local function commit() draws = number(entry,draws,1,1000000) end
		entry.FocusLost:Connect(function() commit() end)
		button(body,"Calculate",240,1,140,34,"Calculate",function()
			commit()
			display(5)
		end)
		local runButton
		runButton = button(body,"Run",392,1,155,34,"Simulate",function()
			if not runButton.Active then return end
			commit()
			runButton.Active = false
			local n,counts = draws,table.create(#forms,0)
			for i=1,n do
				counts[mutation.roll(simRng)] += 1
				if i%10000==0 then
					runButton.Title.Text = math.floor(i/n*100).."%"
					task.wait()
					if not runButton.Parent or not lab.Visible then return end
				end
			end
			results,sampleSize,draws = counts,n,n
			display(5)
		end)
		label(body,"Limit",557,0,360,36,"1 to 1,000,000   •   No cash spent","96FAE4")
		line(row(41,29,0),widths,{"Mutation","P / roll","At least 1","Expected hits","Simulated hits","Simulated %"})
		local fit = "Run a sample to compare"
		if sampleSize > 0 then
			local chi, df = mutation.chiSquare(results,sampleSize)
			-- 18.307 is the chi-square 95th percentile at 10 degrees of freedom (reliable once n·p ≥ 5, n ≥ 50,000).
			fit = string.format("Sample %s  •  χ² = %.2f (%d df, %s 18.31)",fmt(sampleSize),chi,df,chi<=18.307 and "fits, ≤" or "above")
		end
		footer("Chance & expected hits: "..fmt(draws).." rolls   •   "..fit)
	else
		if id==6 then
			farmSum = label(body,"Forecast",0,0,386,36,"Plan: "..money(total()).."/s","8BFEE0",22)
			button(body,"Load",396,1,172,34,"Load active",function() readFarm() display(6) end)
			button(body,"Reset",579,1,113,34,"Clear",function()
				for i in tiers do forecast[i]=table.create(#forms,0) end
				display(6)
			end)
			label(body,"Active",697,1,223,34,"Live: "..money(player:GetAttribute("FarmIncome") or 0).."/s","FFCF61")
			footer("Enter a quantity from 0 to 999 per combination. Planning does not change your equipped Stands.")
		else
			message(id==3 and "Income per active Stand   •   Base income × one mutation multiplier" or "Average roll spend to see a mutation   •   Roll price ÷ probability")
			footer(id==3 and "Use Farm to sum any combination of active Stands." or "Unlock costs excluded. An average is not a guaranteed drop.")
		end
		local head = row(41,29,0)
		cell(head,0,150,"Mutation")
		for i,g in tiers do cell(head,150+(i-1)*110,110,g[1],g[2]) end
	end
	for j,m in forms do
		local r = row(73+(j-1)*31,29,j)
		local tint = hex(m[2]):Lerp(Color3.new(1,1,1),.39):ToHex()
		if matrix then
			cell(r,0,150,m[1],tint)
			for i,g in tiers do
				local x = 150+(i-1)*110
				if id==6 then
					local field = input(r,"Count"..i,x+8,3,94,23,forecast[i][j])
					field.FocusLost:Connect(function()
						forecast[i][j] = number(field,forecast[i][j],0,999)
						farmSum.Text = "Plan: "..money(total()).."/s"
					end)
				else
					cell(r,x,110,money(id==3 and Atlas.rate(i,j) or mutation.expectedSpend(j,g.roll)))
				end
			end
		elseif id==1 then
			line(r,widths,{m[1],m.rank,fmt(m.weight),pct(m.p),string.format("%.2f×",m[3]),fmt(m.expected),"1 in "..fmt(m.expected)},tint)
			-- Linear distribution bar under the probability column (minimum 2 px so every outcome shows).
			box(r,"Share",389,25,math.max(2,math.round(122*m.p)),3,m[2])
		else
			line(r,widths,{m[1],pct(m.p),pct(mutation.atLeastOne(j,draws)),fmt(m.p*draws),results[j] and fmt(results[j]) or "—",results[j] and string.format("%.4f%%",100*results[j]/sampleSize) or "—"},tint)
		end
	end
end
for i,name in pages do
	tabs[i] = button(lab,"Tab"..i,13+(i-1)*132,70,126,40,name,function() display(i) end)
end
local function showLab(open)
	lab.Visible = open
	for _,v in {panel,root.Forms,root.Items,root.Gear,root.Foot,root.Bonus,root.Claim} do v.Visible = not open end
	if open then display(page) else body:ClearAllChildren() end
end
button(titleBand,"Back",847,6,67,39,"Back",function() showLab(false) end)
player:GetAttributeChangedSignal("FarmIncome"):Connect(function()
	if lab.Visible and page==6 and body:FindFirstChild("Active") then
		body:FindFirstChild("Active").Text = "Live: "..money(player:GetAttribute("FarmIncome") or 0).."/s"
	end
end)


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
	local source = item
	if not source then
		local pair = bank:FindFirstChild(Atlas.key(family,id))
		source = pair and pair:FindFirstChild("Stand")
	end
	if not source then
		return
	end
	local template=source
	local clone=template:Clone()
	local bounds,size=clone:GetBoundingBox()
	clone:PivotTo(bounds:Inverse()*clone:GetPivot())
	local camera=Instance.new("Camera")
	camera.FieldOfView=32
	local aspect = view.Size.X.Offset / view.Size.Y.Offset
	-- Show the tops of flatter rigs, including aircraft and tracked vehicles.
	local elevation = not item and size.Y < size.Z * .8 and .38 or .083
	local distance
	if large then
		local diameter = math.sqrt(size.X^2 + size.Z^2)
		distance = math.max(size.Y + elevation * diameter, diameter / aspect) * 1.92 + diameter * .5
	else
		local height = size.Y + elevation * size.Z
		local width = size.X + .13 * size.Z
		distance = math.max(height,width/aspect) * 1.94 + (size.Z + .13 * size.X + elevation * size.Y) * .5
	end
	if not item and form > 1 then distance *= 1.10 end
	camera.CFrame=CFrame.lookAt(Vector3.new(.13,elevation,-1).Unit*distance,Vector3.zero)
	camera.Parent=view
	view.CurrentCamera=camera
	view.Ambient=hex("9586A8")
	view.LightColor=hex("FFF0D3")
	view.LightDirection=Vector3.new(-.76,-.73,.48)
	view.ImageColor3=hex(open and "FFFFFF" or "C0B7D4")
	clone.Parent=view
	local motion=item and function() end or FX.apply(clone,form,false)
	if large then
		angle=.12
		inspectMotion=function(t,dt)
			if spinning then angle+=dt*.54 end
			camera.CFrame=CFrame.lookAt(Vector3.new(math.sin(angle),elevation,-math.cos(angle)).Unit*distance,Vector3.zero)
			motion(t)
		end
	else
		motions[view]=motion
	end
end

local last=0
run.PreRender:Connect(function()
	if not shade.Visible or lab.Visible then return end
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

-- The full-size viewer replaces the grid; don't draw cards behind it.
local function setPreviewVisible(open)
	inspect.Visible = open
	for _,v in {panel,root.Forms,root.Items,root.Gear,root.Foot,root.Bonus,root.Claim} do
		v.Visible = not open and not lab.Visible
	end
end

local function closePreview()
	inspectMotion=nil
	selected=nil
	gearId=nil
	setPreviewVisible(false)
	clear(inspect.Portrait)
end

local function showPreview(id)
	local group,mut=Atlas.parts[family],Atlas.forms[form]
	local row=group[3][id]
	local found=book:GetAttribute(Atlas.token(family,id,form))
	selected=id
	setPreviewVisible(true)
	inspect.Stand.Text=row[1]
	inspect.User.Text="User  •  "..row[2]
	inspect.Family.Text=group[1].."  •  ".."Rank "..mut.rank
	inspect.Family.TextColor3=hex(group[2])
	inspect.Form.Text=mut[1].."   ×"..mut[3].." cash"
	inspect.Form.TextColor3=hex(mut[2])
	inspect.Portrait.Edge.Color=hex(mut[2])
	inspect.Portrait.BackgroundColor3=hex("110D23"):Lerp(hex(mut[2]),.17)
	local how = string.format("%.2f%% per roll  •  1 in %s  •  %s per roll",mut.chance,fmt(mut.expected),money(group.roll))
	inspect.Description.Text=row[3].."\n\n"..mut.description.."\n"..how
	inspect.Count.Text=string.format("%s   •   $%.2f/s",found and "Collected" or "Undiscovered",Atlas.rate(family,form))
	inspect.Evolve.Visible=false
	portrait(inspect.Portrait,id,found == true,true)
end
local function showGear(i)
	closePreview()
	gearId=i
	local item=gear[i]
	setPreviewVisible(true)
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
	showPreview((selected-1+dir)%n+1)
end
inspect.Next.Activated:Connect(function() step(1) end)
inspect.Previous.Activated:Connect(function() step(-1) end)
inspect.Back.Activated:Connect(closePreview)
inspect.Spin.Activated:Connect(function()
	spinning=not spinning
	inspect.Spin.Title.Text=spinning and "Pause turntable" or "Resume turntable"
end)
local function draw()
	if not shade.Visible then return end
	local count,total=0,0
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
				n+=1
				if discoveries[Atlas.token(i,k,j)] then found+=1 end
			end
			total+=n
			count+=found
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
		button.Visible=true
		if button.Visible then
			button.Position=UDim2.fromOffset(6,pos)
			button.Edge.Color=hex(j==form and "FFFFFF" or "0B0917")
			button.Edge.Thickness=j==form and 3.5 or 2.5
			pos+=59
		end
	end
	root.Forms.CanvasSize=UDim2.fromOffset(0,pos+3)
	panel.Summary.GroupTitle.Text='<font color="#'..group[2]..'">'..group[1]..'</font>  •  <font color="#'..(form>1 and mut[2] or "F8F8F2")..'">'..mut[1]..'</font>'
	local order=0
	for k=1,Atlas.maxGroup do
		local card=panel.Grid["Card"..k]
		local row=group[3][k]
		card.Visible=row~=nil
		if not card.Visible then
			-- Keep pooled cards inside the shorter canvas after changing tiers.
			card.Position=UDim2.fromOffset(7,5)
			clear(card.Portrait)
			continue
		end
		card.Position=UDim2.fromOffset(7+171*(order%3),5+ROW_STEP*math.floor(order/3))
		order+=1
		local token=Atlas.token(family,k,form)
		local open=discoveries[token]==true
		card.Lock.Visible=not open
		local dt=card.Details
		dt.Visible=true
		dt.Stand.Text=row[1]
		dt.User.Text=string.format("$%.2f/s",Atlas.rate(family,form)):gsub("%.00/","/")
		dt.Form.Text=mut[1]
		dt.Family.Text=group[1]
		dt.Favorite.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
		portrait(card.Portrait,k,open,false)
	end
	panel.Grid.CanvasSize=UDim2.fromOffset(0,gridCanvasHeight(order,panel.Grid.Card1.Size.Y.Offset))
	panel.Header.Percent.Text=math.floor(100*count/total).."% Completed ("..count.."/"..total..")"
	if selected then showPreview(selected) end
end

local function chooseTier(i)
	family=i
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
for id=1,Atlas.maxGroup do
	local q=panel.Grid["Card"..id]
	q.Hit.Activated:Connect(function() showPreview(id) end)
	q.Details.Favorite.Activated:Connect(function()
		local token=Atlas.token(family,id,form)
		favorites[token]=not favorites[token]
		q.Details.Favorite.Star.TextColor3=hex(favorites[token] and "FFCA42" or "B6A8AB")
	end)
end
root.Claim.Activated:Connect(function() showLab(true) end)
root.Items.Activated:Connect(function() showLab(true) end)
local queued=false
book.AttributeChanged:Connect(function()
	if queued or not shade.Visible then return end
	queued=true
	task.defer(function() queued=false draw() end)
end)
local function openIndex(stats)
	closePreview()
	for _,name in {"InventoryPanel","ShopPanel","StorePanel"} do hud[name].Visible=false end
	hud.Enabled=false
	index.Notice.Visible=false
	shade.Visible=true
	showLab(false)
	form=1
	root.Forms.CanvasPosition=Vector2.zero
	chooseTier(family)
	if stats then showLab(true) end
end
hud.LeftMenu.IndexButton.Activated:Connect(function() openIndex(false) end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt,who)
	if prompt.Name=="OpenFusion" and who==player then openIndex(true) end
end)
panel.Header.Close.Activated:Connect(function()
	closePreview()
	shade.Visible=false
	hud.Enabled=true
	for i=1,Atlas.maxGroup do clear(panel.Grid["Card"..i].Portrait) end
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
	if message=="OpenLab" then openIndex(true) return end
	ticket+=1
	local current=ticket
	index.Notice.Text=message
	-- HUD already displays Farm messages. Keep the legacy fallback and rare chimes.
	local hud = index.Parent:FindFirstChild("MainHUD")
	index.Notice.Visible = not (hud and hud.Enabled and hud:FindFirstChild("ToastBanner"))
	if announcement then chime(announcement) end
	task.delay(announcement and 6 or 2.6,function()
		if ticket==current then index.Notice.Visible=false end
	end)
end)