-- IZ | Rayfield Edition (Violence District)
-- Press 'K' to Open / Close UI | 'Y' to Toggle Camera FOV | 'P' to Toggle Fullbright | 'G' Cycle All Gens

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")

local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Prevent accidental duplicate execution from creating many loops/UI copies.
if getgenv and getgenv().IzttNickHubRunning then
	warn("[IZ] Already running. Execute only once.")
	return
end
if getgenv then
	getgenv().IzttNickHubRunning = true
end

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local function Notify(title, content, duration)
	Rayfield:Notify({
		Title = title or "IZ",
		Content = content or "",
		Duration = duration or 3,
		Image = 4483362458
	})
end

-- =====================================================================
-- CONFIGURATION & WAYPOINTS SAVE / LOAD
-- =====================================================================
local WAYPOINTS_FILE = "IzttNickHub_Waypoints.json"

local keybinds = {
	Fly = Enum.KeyCode.T,
	Noclip = Enum.KeyCode.N,
	CycleAllGens = Enum.KeyCode.G
}

local savedWaypoints = {}

local function saveWaypoints()
	pcall(function()
		if writefile then
			local encoded = {}
			for name, cf in pairs(savedWaypoints) do
				encoded[name] = {cf:GetComponents()}
			end
			writefile(WAYPOINTS_FILE, HttpService:JSONEncode(encoded))
		end
	end)
end

local function loadWaypoints()
	pcall(function()
		if readfile and isfile and isfile(WAYPOINTS_FILE) then
			local decoded = HttpService:JSONDecode(readfile(WAYPOINTS_FILE))
			if type(decoded) == "table" then
				for name, comps in pairs(decoded) do
					if type(comps) == "table" and #comps == 12 then
						savedWaypoints[name] = CFrame.new(unpack(comps))
					end
				end
			end
		end
	end)
end

loadWaypoints()

-- =====================================================================
-- CREATE RAYFIELD WINDOW & TABS
-- =====================================================================
local Window = Rayfield:CreateWindow({
	Name = "IZ | Rayfield",
	LoadingTitle = "IZ",
	LoadingSubtitle = "Crafted for Performance",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "IzttNickHub",
		FileName = "Config"
	},
	KeySystem = true,
	KeySettings = {
		Title = "IZ | Key System",
		Subtitle = "Access Verification",
		Note = "Enter the key to load IZ Hub.",
		FileName = "IZ_Key",
		SaveKey = false,
		GrabKeyFromSite = false,
		Key = {"HELLOWORLD"}
	},
	Keybind = "K"
})

local Main        = Window:CreateTab("Main", 4483362458)
local Combat      = Window:CreateTab("Combat", 4483362458)
local Visuals     = Window:CreateTab("Visuals", 4483362458)
local Perf        = Window:CreateTab("Performance", 4483362458)
local Cross       = Window:CreateTab("Crosshair", 4483362458)
local TeleportTab = Window:CreateTab("Teleport", 4483362458)
local WaypointTab = Window:CreateTab("Waypoints", 4483362458)
local KeybindTab  = Window:CreateTab("Keybinds", 4483362458)

-- =====================================================================
-- SCRIPT STATES & GAME LOGIC
-- =====================================================================
local character, humanoid, root
local flySpeed, flying = 50, false
local flyConnection, flyVelocity, flyGyro
local noclipEnabled = false
local infJumpEnabled = false
local lowGravityEnabled = false
local normalGravity = workspace.Gravity

-- Violence District Survivor Movement States
local alwaysFastVaultEnabled = true
local fastVaultAnimSpeed = 4.5
local autoDistantEnabled = true
local autoDistantMinRange = 1
local autoDistantMaxRange = 30
local autoDistantDropDepth = 5.5
local autoDistantRiseOffset = 3.2
local baseWalkSpeed = 16

local hitboxExpanderEnabled = false
local hitboxSize = 5

local espEnabled = false
local snaplineEspEnabled = false
local rainbowCrosshair = false

-- Silent Aim states
local silentAimEnabled = false
local silentAimThroughWalls = true
local silentAimFov = 220
local silentAimPart = "Head"

local fullbrightEnabled = false
local fullbrightToggle = nil
local originalLightingSettings = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	GlobalShadows = Lighting.GlobalShadows,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	FogEnd = Lighting.FogEnd
}

local function setFullbright(enabled)
	fullbrightEnabled = enabled and true or false
	if fullbrightEnabled then
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.GlobalShadows = false
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		Lighting.FogEnd = 999999
	else
		Lighting.Brightness = originalLightingSettings.Brightness
		Lighting.ClockTime = originalLightingSettings.ClockTime
		Lighting.GlobalShadows = originalLightingSettings.GlobalShadows
		Lighting.OutdoorAmbient = originalLightingSettings.OutdoorAmbient
		Lighting.FogEnd = originalLightingSettings.FogEnd
	end
end

local fullbrightRefresh = 0
RunService.Heartbeat:Connect(function(dt)
	if not fullbrightEnabled then return end
	fullbrightRefresh += dt
	if fullbrightRefresh >= 0.5 then
		fullbrightRefresh = 0
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.GlobalShadows = false
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		Lighting.FogEnd = 999999
	end
end)

local highlights = {}
local billboards = {}
local snaplineObjects = {}

local espColor = Color3.fromRGB(255, 40, 40)
local snaplineColor = Color3.fromRGB(255, 255, 255)

-- =====================================================================
-- ASYMMETRIC / MAP / STATUS ESP STATE & LOGIC
-- =====================================================================
local ESP = {
	Survivor = true,
	Killer = true,
	Generator = true,
	Pallet = true,
	Window = true,
	Vault = true,
	Zombie = true,
	BearTrap = true,
	Gate = true,
	Distance = 1000
}

local ESPStatus = {
	Enabled = false,
	ShowName = true,
	ShowDistance = true,
	ShowHealth = false,
	Radius = 1000
}

local TeamColors = {
	Killer = Color3.fromRGB(255, 60, 60),
	Survivor = Color3.fromRGB(60, 140, 255)
}

local GeneratorColor = Color3.fromRGB(60, 255, 120)
local PalletColor = Color3.fromRGB(255, 235, 0)
local WindowColor = Color3.fromRGB(255, 145, 0)
local VaultColor = Color3.fromRGB(255, 235, 0)
local ZombieColor = Color3.fromRGB(45, 235, 110)
local BearTrapColor = Color3.fromRGB(255, 120, 35)
local GateColor = Color3.fromRGB(45, 235, 110)

local function getRoot()
	if root and root.Parent then
		return root
	end
	if LP.Character then
		root = LP.Character:FindFirstChild("HumanoidRootPart")
		return root
	end
	return nil
end

local Cached = {
	Generators = {},
	Windows = {},
	Pallets = {},
	Vaults = {},
	Zombies = {},
	BearTraps = {},
	Gates = {}
}

local function GetGameValue(obj, name)
	if not obj then return nil end

	local attr = obj:GetAttribute(name)
	if attr ~= nil then return attr end

	local child = obj:FindFirstChild(name)
	if child then
		local success, val = pcall(function() return child.Value end)
		if success then return val end
	end

	return nil
end

local function getObjectCFrame(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		local ok, cf = pcall(function() return obj:GetPivot() end)
		if ok then return cf end
		local primary = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
		if primary then return primary.CFrame end
	else
		local part = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart", true)
		if part then return part.CFrame end
	end
	return nil
end

local function teleportLocalToCFrame(targetCF, offset)
	local currentRoot = getRoot()
	local currentChar = LP.Character or character
	if not targetCF then return false end
	local finalCF = targetCF * (offset or CFrame.new(0, 3.5, 0))
	local ok = pcall(function()
		if currentChar then
			currentChar:PivotTo(finalCF)
		elseif currentRoot then
			currentRoot.CFrame = finalCF
		end
	end)
	return ok
end

local function isGeneratorCompleted(gen)
	local percent = GetGameValue(gen, "RepairProgress")
		or GetGameValue(gen, "Progress")
		or 0
	local num = tonumber(percent)
	return (num ~= nil and num >= 100)
end

local function getGeneratorEntries()
	local list = {}
	local map = {}
	local currentRoot = getRoot()
	local index = 0

	for gen in pairs(Cached.Generators) do
		if gen and gen.Parent then
			index += 1
			local cf = getObjectCFrame(gen)
			local distText = ""
			if cf and currentRoot then
				distText = string.format(" [%d studs]", math.floor((cf.Position - currentRoot.Position).Magnitude))
			end
			local label = string.format("Gen #%d%s", index, distText)
			table.insert(list, label)
			map[label] = gen
		end
	end

	if #list == 0 then
		table.insert(list, "No Generators Found")
	end
	return list, map
end

local function movePlayerCharacterTo(targetPlayer, targetCF)
	local targetChar = targetPlayer and targetPlayer.Character
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	if not targetChar or not targetRoot then return false end

	local ok = pcall(function()
		for _, part in ipairs(targetChar:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
		targetChar:PivotTo(targetCF)
		targetRoot.CFrame = targetCF
		targetRoot.AssemblyLinearVelocity = Vector3.zero
	end)
	return ok
end

local ESPObjects = {}
local WorldESPLabels = {}

local function removeESP(obj)
	if ESPObjects[obj] then
		ESPObjects[obj]:Destroy()
		ESPObjects[obj] = nil
	end
end

local function removeVaultBillboard(obj)
	if not obj then return end
	local bb = obj:FindFirstChild("VaultESP")
	if bb then
		bb:Destroy()
	end
end

local function createVaultBillboard(text, color)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "VaultESP"
	billboard.Size = UDim2.new(0, 100, 0, 26)
	billboard.StudsOffset = Vector3.new(0, 2, 0)
	billboard.AlwaysOnTop = true

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.Parent = billboard

	return billboard
end

local function createESP(obj, color)
	if not obj then return end

	if ESPObjects[obj] then
		ESPObjects[obj].FillColor = color
		ESPObjects[obj].OutlineColor = color
		return
	end

	local h = Instance.new("Highlight")
	h.FillColor = color
	h.OutlineColor = color
	h.FillTransparency = 0.9
	h.OutlineTransparency = 0.3
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = obj

	ESPObjects[obj] = h

	obj.AncestryChanged:Connect(function(_, parent)
		if not parent then
			removeESP(obj)
			removeVaultBillboard(obj)
		end
	end)
end

local function ApplyGenHighlight(object, color)
	local h = object:FindFirstChild("GenHighlight") or Instance.new("Highlight")
	h.Name = "GenHighlight"
	h.Adornee = object
	h.FillColor = color
	h.OutlineColor = color
	h.FillTransparency = 0.9
	h.OutlineTransparency = 0.3
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = object
end

local function CreateBillboard(text, color)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "GenESP"
	billboard.Size = UDim2.new(0, 100, 0, 30)
	billboard.AlwaysOnTop = true

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.Parent = billboard

	return billboard
end

local function UpdateGenerator(generator, currentRoot)
	if not generator or not generator.Parent then return end

	local pos
	if generator:IsA("Model") then
		pos = generator:GetPivot().Position
	elseif generator:IsA("BasePart") then
		pos = generator.Position
	end
	local withinRange = (not currentRoot) or (not pos) or ((pos - currentRoot.Position).Magnitude <= ESP.Distance)

	if not ESP.Generator or not withinRange then
		local old = generator:FindFirstChild("GenESP")
		if old then old:Destroy() end

		local h = generator:FindFirstChild("GenHighlight")
		if h then h:Destroy() end
		return
	end

	local percent =
		GetGameValue(generator, "RepairProgress") or
		GetGameValue(generator, "Progress") or 0

	local billboard = generator:FindFirstChild("GenESP")

	if percent >= 100 then
		if billboard then billboard:Destroy() end
		return
	end

	local text = string.format("[%.0f%%]", percent)

	if not billboard then
		billboard = CreateBillboard(text, GeneratorColor)
		billboard.Adornee = generator
		billboard.Parent = generator
	else
		local lbl = billboard:FindFirstChildOfClass("TextLabel")
		if lbl then
			lbl.Text = text
			lbl.TextColor3 = GeneratorColor
		end
	end

	ApplyGenHighlight(generator, GeneratorColor)
end

local function updateVaultESP(obj, currentRoot)
	if not obj or not obj.Parent or not currentRoot then
		removeVaultBillboard(obj)
		return
	end

	local pos
	if obj:IsA("Model") then
		pos = obj:GetPivot().Position
	elseif obj:IsA("BasePart") then
		pos = obj.Position
	else
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then pos = part.Position end
	end

	if not pos then
		removeVaultBillboard(obj)
		return
	end

	local distance = (pos - currentRoot.Position).Magnitude
	if ESP.Vault and distance <= ESP.Distance then
		createESP(obj, VaultColor)
		local bb = obj:FindFirstChild("VaultESP")
		if not bb then
			bb = createVaultBillboard("[Vault]", VaultColor)
			bb.Adornee = obj
			bb.Parent = obj
		else
			local lbl = bb:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = "[Vault]"
				lbl.TextColor3 = VaultColor
			end
		end
	else
		removeESP(obj)
		removeVaultBillboard(obj)
	end
end

local function UpdateMapESP(obj, currentRoot)
	if not obj or not currentRoot then return end

	local pos
	if obj:IsA("Model") then
		pos = obj:GetPivot().Position
	elseif obj:IsA("BasePart") then
		pos = obj.Position
	end

	if not pos then return end

	local distance = (pos - currentRoot.Position).Magnitude
	local lowerName = string.lower(obj.Name)

	if obj.Name == "Window" then
		if ESP.Window and distance <= ESP.Distance then
			createESP(obj, WindowColor)
		else
			removeESP(obj)
		end
	end

	if obj.Name == "Pallet" or obj.Name == "Palletwrong" then
		if ESP.Pallet and distance <= ESP.Distance then
			createESP(obj, PalletColor)
		else
			removeESP(obj)
		end
	end

	if string.find(lowerName, "zombie", 1, true) then
		if ESP.Zombie and distance <= ESP.Distance then
			createESP(obj, ZombieColor)
		else
			removeESP(obj)
		end
	end

	if string.find(lowerName, "gate", 1, true) or string.find(lowerName, "exit", 1, true) then
		if ESP.Gate and distance <= ESP.Distance then
			createESP(obj, GateColor)
		else
			removeESP(obj)
		end
	end
end

local StatusESP = {}

local function removeStatusESP(char)
	if StatusESP[char] then
		StatusESP[char]:Destroy()
		StatusESP[char] = nil
	end
end

local function createStatusESP(player, char, currentRoot)
	if not ESPStatus.Enabled then
		removeStatusESP(char)
		return
	end

	if not currentRoot then return end

	local head = char:FindFirstChild("Head")
	local hum = char:FindFirstChildOfClass("Humanoid")

	if not head or not hum then return end

	local isDown =
		hum.Health <= 0
		or hum.Health < 2
		or char:GetAttribute("Downed") == true
		or char:GetAttribute("IsDown") == true
		or char:GetAttribute("Knocked") == true

	local dist = (head.Position - currentRoot.Position).Magnitude

	if dist > ESPStatus.Radius then
		removeStatusESP(char)
		return
	end

	local text = ""
	if isDown then text = "🔻 DOWN\n" end
	if ESPStatus.ShowName then text = text .. player.Name .. "\n" end
	if ESPStatus.ShowDistance then text = text .. string.format("Dist: %.0f\n", dist) end
	if ESPStatus.ShowHealth then text = text .. string.format("HP: %.0f\n", hum.Health) end

	if text == "" then
		removeStatusESP(char)
		return
	end

	local teamColor = Color3.new(1, 1, 1)
	if player.Team then
		if player.Team.Name == "Killer" then
			teamColor = TeamColors.Killer
		elseif player.Team.Name == "Survivors" then
			teamColor = TeamColors.Survivor
		end
	end
	if isDown then
		teamColor = TeamColors.Killer
	end

	local billboard = StatusESP[char]
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.new(0, 120, 0, 50)
		billboard.AlwaysOnTop = true

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.TextColor3 = teamColor
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.Text = text
		label.Parent = billboard

		billboard.Adornee = head
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.Parent = char
		StatusESP[char] = billboard
	else
		local label = billboard:FindFirstChildOfClass("TextLabel")
		if label then
			label.Text = text
			label.TextColor3 = teamColor
		end
	end
end

local function removeWorldESPLabel(obj)
	local label = WorldESPLabels[obj]
	if label then
		label:Destroy()
		WorldESPLabels[obj] = nil
	end
end

-- NPC-style label for map hazards and NPC zombies (name + distance).
local function updateWorldObjectESP(obj, currentRoot, enabled, labelText, color)
	if not obj or not obj.Parent or not currentRoot then
		removeWorldESPLabel(obj)
		return
	end
	local cf = getObjectCFrame(obj)
	if not enabled or not cf or (cf.Position - currentRoot.Position).Magnitude > ESP.Distance then
		removeESP(obj)
		removeWorldESPLabel(obj)
		return
	end

	createESP(obj, color)
	local billboard = WorldESPLabels[obj]
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "IZWorldESP"
		billboard.Size = UDim2.fromOffset(150, 34)
		billboard.StudsOffset = Vector3.new(0, 3, 0)
		billboard.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBold
		label.TextSize = 13
		label.Parent = billboard
		billboard.Adornee = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart", true)
		billboard.Parent = obj
		WorldESPLabels[obj] = billboard
	end
	local label = billboard:FindFirstChild("Label")
	if label then
		local distance = math.floor((cf.Position - currentRoot.Position).Magnitude)
		label.Text = string.format("[%s]  %d studs", labelText, distance)
		label.TextColor3 = color
	end
end

local function cacheObject(obj)
	if obj.Name == "Generator" then
		Cached.Generators[obj] = true
	elseif obj.Name == "Window" then
		Cached.Windows[obj] = true
	elseif obj.Name == "Pallet" or obj.Name == "Palletwrong" then
		Cached.Pallets[obj] = true
	else
		local lowerName = string.lower(obj.Name)
		if string.find(lowerName, "vault", 1, true) then
			Cached.Vaults[obj] = true
		elseif string.find(lowerName, "zombie", 1, true) then
			Cached.Zombies[obj] = true
		elseif string.find(lowerName, "bear", 1, true) and string.find(lowerName, "trap", 1, true) then
			Cached.BearTraps[obj] = true
		elseif string.find(lowerName, "gate", 1, true) or string.find(lowerName, "exit", 1, true) then
			Cached.Gates[obj] = true
		end
	end
end

local function removeCache(obj)
	Cached.Generators[obj] = nil
	Cached.Windows[obj] = nil
	Cached.Pallets[obj] = nil
	Cached.Vaults[obj] = nil
	Cached.Zombies[obj] = nil
	Cached.BearTraps[obj] = nil
	Cached.Gates[obj] = nil
	removeWorldESPLabel(obj)
	removeESP(obj)
	removeVaultBillboard(obj)
end

for _, obj in ipairs(workspace:GetDescendants()) do
	cacheObject(obj)
end

workspace.DescendantAdded:Connect(cacheObject)
workspace.DescendantRemoving:Connect(removeCache)

local lastESPUpdate = 0
RunService.RenderStepped:Connect(function()
	local currentRoot = getRoot()
	if not currentRoot then return end

	local now = tick()
	if now - lastESPUpdate >= 0.05 then
		lastESPUpdate = now

		for _, p in pairs(Players:GetPlayers()) do
			if p ~= LP and p.Character then
				local char = p.Character
				local hum = char:FindFirstChildOfClass("Humanoid")

				if hum and hum.Health > 0 then
					local hrp = char:FindFirstChild("HumanoidRootPart")
					if hrp then
						local distance = (hrp.Position - currentRoot.Position).Magnitude
						if distance <= ESP.Distance then
							if ESP.Survivor and p.Team and p.Team.Name == "Survivors" then
								createESP(char, TeamColors.Survivor)
							elseif ESP.Killer and p.Team and p.Team.Name == "Killer" then
								createESP(char, TeamColors.Killer)
							else
								removeESP(char)
							end
						else
							removeESP(char)
						end
					end
					createStatusESP(p, char, currentRoot)
				else
					removeESP(char)
					removeStatusESP(char)
				end
			end
		end

		for gen in pairs(Cached.Generators) do
			UpdateGenerator(gen, currentRoot)
		end

		for obj in pairs(Cached.Windows) do UpdateMapESP(obj, currentRoot) end
		for obj in pairs(Cached.Pallets) do UpdateMapESP(obj, currentRoot) end
		for obj in pairs(Cached.Vaults) do updateVaultESP(obj, currentRoot) end
		for obj in pairs(Cached.Zombies) do
			UpdateMapESP(obj, currentRoot)
			updateWorldObjectESP(obj, currentRoot, ESP.Zombie, "Zombie NPC", ZombieColor)
		end
		for obj in pairs(Cached.BearTraps) do
			updateWorldObjectESP(obj, currentRoot, ESP.BearTrap, "Bear Trap", BearTrapColor)
		end
		for obj in pairs(Cached.Gates) do UpdateMapESP(obj, currentRoot) end
	end
end)

-- =====================================================================
-- VIOLENCE DISTRICT: FAST CLIMB/VAULT ANIMATION & AUTO DISTANT
-- =====================================================================
local isUndergroundByAutoDistant = false
local savedGroundY = nil
local savedCanCollide = {}

local function speedUpVaultAnimations(char)
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then return end

	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local animName = string.lower(tostring(track.Name))
		if string.find(animName, "climb", 1, true)
			or string.find(animName, "vault", 1, true)
			or string.find(animName, "window", 1, true)
			or string.find(animName, "ledge", 1, true) then
			if track.Speed < fastVaultAnimSpeed then
				pcall(function()
					track:AdjustSpeed(fastVaultAnimSpeed)
				end)
			end
		end
	end
end

local function getNearestKillerInRange(currentRoot, minRange, maxRange)
	if not currentRoot then return nil, math.huge end
	local nearestKillerRoot = nil
	local bestDist = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LP and player.Team and player.Team.Name == "Killer" then
			local kChar = player.Character
			local kHum = kChar and kChar:FindFirstChildOfClass("Humanoid")
			local kRoot = kChar and kChar:FindFirstChild("HumanoidRootPart")
			if kHum and kHum.Health > 0 and kRoot then
				local dist = (kRoot.Position - currentRoot.Position).Magnitude
				if dist >= minRange and dist <= maxRange and dist < bestDist then
					bestDist = dist
					nearestKillerRoot = kRoot
				end
			end
		end
	end

	return nearestKillerRoot, bestDist
end

local function findGroundYAt(pos)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if character then table.insert(ignoreList, character) end
	if LP.Character then table.insert(ignoreList, LP.Character) end
	rayParams.FilterDescendantsInstances = ignoreList
	rayParams.IgnoreWater = true

	local origin = Vector3.new(pos.X, pos.Y + 12, pos.Z)
	local result = workspace:Raycast(origin, Vector3.new(0, -45, 0), rayParams)
	if result then
		return result.Position.Y
	end
	return nil
end

local function setCharacterCollision(char, canCollide)
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if not canCollide then
				if savedCanCollide[part] == nil then
					savedCanCollide[part] = part.CanCollide
				end
				part.CanCollide = false
			else
				if noclipEnabled then
					part.CanCollide = false
				elseif savedCanCollide[part] ~= nil then
					part.CanCollide = savedCanCollide[part]
				else
					part.CanCollide = true
				end
			end
		end
	end
	if canCollide then
		table.clear(savedCanCollide)
	end
end

local function pullCharacterUnderground(currentRoot, currentHum)
	local groundY = findGroundYAt(currentRoot.Position)
	if groundY then
		savedGroundY = groundY
	end
	local targetY = (savedGroundY or currentRoot.Position.Y) - autoDistantDropDepth
	isUndergroundByAutoDistant = true
	setCharacterCollision(character, false)
	currentHum.PlatformStand = false
	currentRoot.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	local _, yRot, zRot = currentRoot.CFrame:ToEulerAnglesXYZ()
	currentRoot.CFrame = CFrame.new(currentRoot.Position.X, targetY, currentRoot.Position.Z) * CFrame.Angles(0, yRot, zRot)
end

local function bringCharacterAboveGround(currentRoot, currentHum)
	if not isUndergroundByAutoDistant then return end
	local groundY = findGroundYAt(currentRoot.Position) or savedGroundY or (currentRoot.Position.Y + autoDistantDropDepth)
	local targetY = groundY + autoDistantRiseOffset
	isUndergroundByAutoDistant = false
	savedGroundY = nil
	setCharacterCollision(character, true)
	currentHum.PlatformStand = false
	currentRoot.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	local _, yRot, zRot = currentRoot.CFrame:ToEulerAnglesXYZ()
	currentRoot.CFrame = CFrame.new(currentRoot.Position.X, targetY, currentRoot.Position.Z) * CFrame.Angles(0, yRot, zRot)
end

RunService.Heartbeat:Connect(function(dt)
	local currentRoot = getRoot()
	local currentHum = humanoid or (character and character:FindFirstChildOfClass("Humanoid"))
	if not currentRoot or not currentHum or currentHum.Health <= 0 then
		isUndergroundByAutoDistant = false
		savedGroundY = nil
		table.clear(savedCanCollide)
		return
	end

	if currentHum.WalkSpeed >= 12 and currentHum.WalkSpeed <= 32 then
		baseWalkSpeed = currentHum.WalkSpeed
	end

	-- Fast Climb/Vault: the game still requires the player to press Space.
	-- This only speeds up an active climb/vault animation; it never jumps for the player.
	if alwaysFastVaultEnabled and not flying and not isUndergroundByAutoDistant then
		speedUpVaultAnimations(character or LP.Character)
	end


	-- Auto Distant: fall inside ground when Killer is inside range, rise back outside ground when outside range
	if autoDistantEnabled and not flying then
		local killerRoot, dist = getNearestKillerInRange(currentRoot, autoDistantMinRange, autoDistantMaxRange)
		if killerRoot and dist <= autoDistantMaxRange then
			pullCharacterUnderground(currentRoot, currentHum)
		else
			bringCharacterAboveGround(currentRoot, currentHum)
		end
	else
		bringCharacterAboveGround(currentRoot, currentHum)
	end
end)

-- =====================================================================
-- AUTO SKILL CHECK
-- =====================================================================
local autoSkillCheckEnabled = false
local skillCheckBusy = false
local skillCheckConnection = nil
local SkillCheckTouchID = 8822
local SkillCheckActionPath = "Survivor-mob.Controls.action.check"

local function pressSkillCheckSpace()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
	task.wait()
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
end

local function getSkillCheckActionTarget()
	local playerGui = LP:FindFirstChild("PlayerGui")
	if not playerGui then return nil end

	local current = playerGui
	for segment in string.gmatch(SkillCheckActionPath, "[^%.]+") do
		current = current and current:FindFirstChild(segment)
	end
	return current
end

local function triggerSkillCheckMobileButton()
	local btn = getSkillCheckActionTarget()
	if btn and btn:IsA("GuiObject") then
		local pos = btn.AbsolutePosition
		local size = btn.AbsoluteSize
		local inset = GuiService:GetGuiInset()
		local cx = pos.X + (size.X / 2) + inset.X
		local cy = pos.Y + (size.Y / 2) + inset.Y

		pcall(function()
			VirtualInputManager:SendTouchEvent(SkillCheckTouchID, 0, cx, cy)
			task.wait(0.01)
			VirtualInputManager:SendTouchEvent(SkillCheckTouchID, 2, cx, cy)
		end)
	end
end

local function startSkillCheck()
	if skillCheckConnection then
		skillCheckConnection:Disconnect()
		skillCheckConnection = nil
	end

	skillCheckConnection = RunService.RenderStepped:Connect(function()
		if not autoSkillCheckEnabled or skillCheckBusy then return end

		local playerGui = LP:FindFirstChild("PlayerGui")
		if not playerGui then return end

		local prompt = playerGui:FindFirstChild("SkillCheckPromptGui")
		if not prompt then return end

		local check = prompt:FindFirstChild("Check")
		if not check or not check.Visible then return end

		local line = check:FindFirstChild("Line")
		local goal = check:FindFirstChild("Goal")
		if not line or not goal then return end

		local lr = line.Rotation % 360
		local gr = goal.Rotation % 360

		local startRange = (gr + 102) % 360
		local endRange = (gr + 116) % 360

		local success =
			(startRange > endRange and (lr >= startRange or lr <= endRange))
			or (lr >= startRange and lr <= endRange)

		if success then
			skillCheckBusy = true
			task.spawn(function()
				if UIS.TouchEnabled then
					triggerSkillCheckMobileButton()
				else
					pressSkillCheckSpace()
				end
				task.wait(0.05)
				skillCheckBusy = false
			end)
		end
	end)
end

local function stopSkillCheck()
	autoSkillCheckEnabled = false
	skillCheckBusy = false
	if skillCheckConnection then
		skillCheckConnection:Disconnect()
		skillCheckConnection = nil
	end
end

-- =====================================================================
-- ANTI-AFK & AUTO REJOIN
-- =====================================================================
local autoRejoinEnabled = false

LP.Idled:Connect(function()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

GuiService.ErrorMessageChanged:Connect(function()
	if autoRejoinEnabled then
		task.wait(2)
		TeleportService:Teleport(game.PlaceId, LP)
	end
end)

-- =====================================================================
-- CAMERA FOV & AIMBOT STATE
-- =====================================================================
local autoAimEnabled = false
local aimbotHold = false
local aimPart = "Head"
local fovRadius = 150
local showFOV = false
local aimSmoothness = 0.2
local teamCheck = true

local cameraFovEnabled = true
local cameraFovValue = 120
local originalCameraFov = (workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70
if workspace.CurrentCamera then
	workspace.CurrentCamera.FieldOfView = cameraFovValue
end

UIS.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Y then
		cameraFovEnabled = not cameraFovEnabled
		local currentCamera = workspace.CurrentCamera
		if currentCamera then
			currentCamera.FieldOfView = cameraFovEnabled and cameraFovValue or originalCameraFov
		end
		Notify("Camera FOV", cameraFovEnabled and ("FOV ON — " .. tostring(cameraFovValue)) or "FOV OFF", 2)
	end
end)

local FOVCircle
pcall(function()
	if Drawing and Drawing.new then
		FOVCircle = Drawing.new("Circle")
		FOVCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
		FOVCircle.Radius = fovRadius
		FOVCircle.Color = Color3.fromRGB(0, 255, 255)
		FOVCircle.Thickness = 1.5
		FOVCircle.Filled = false
		FOVCircle.Visible = false
	end
end)

-- =====================================================================
-- SILENT AIM (SHOOT KILLER THROUGH WALL)
-- =====================================================================
local function getKillerTarget(maxFov, partName, allowThroughWall)
	local cam = workspace.CurrentCamera or Camera
	if not cam then return nil end

	local closestPart = nil
	local shortestDist = maxFov or 220
	local mousePos = UIS:GetMouseLocation()

	for _, player in ipairs(Players:GetPlayers()) do
		if player == LP then continue end
		if player.Team and player.Team.Name ~= "Killer" then continue end

		local char = player.Character
		if not char then continue end

		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then continue end

		local targetPart = char:FindFirstChild(partName or "Head")
			or char:FindFirstChild("HumanoidRootPart")
			or char:FindFirstChild("Torso")
			or char:FindFirstChild("UpperTorso")

		if not targetPart then continue end

		if not allowThroughWall then
			local origin = cam.CFrame.Position
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = {LP.Character, char}
			params.IgnoreWater = true
			local hit = workspace:Raycast(origin, targetPart.Position - origin, params)
			if hit then continue end
		end

		local screenPos, onScreen = cam:WorldToViewportPoint(targetPart.Position)
		if onScreen then
			local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
			if dist <= shortestDist then
				shortestDist = dist
				closestPart = targetPart
			end
		end
	end

	return closestPart
end

pcall(function()
	if not hookmetamethod then return end
	local oldNamecall
	oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
		local method = getnamecallmethod()
		if silentAimEnabled and not checkcaller() then
			local targetPart = getKillerTarget(silentAimFov, silentAimPart, silentAimThroughWalls)
			if targetPart then
				local args = {...}
				if method == "FireServer" or method == "InvokeServer" then
					local lowerName = string.lower(tostring(self.Name))
					if string.find(lowerName, "shoot")
						or string.find(lowerName, "fire")
						or string.find(lowerName, "hit")
						or string.find(lowerName, "attack")
						or string.find(lowerName, "damage")
						or string.find(lowerName, "projectile")
						or string.find(lowerName, "bullet")
						or string.find(lowerName, "throw") then
						for i, arg in ipairs(args) do
							if typeof(arg) == "Vector3" then
								args[i] = targetPart.Position
							elseif typeof(arg) == "CFrame" then
								args[i] = CFrame.new(targetPart.Position)
							elseif typeof(arg) == "Instance" and arg:IsA("BasePart") then
								args[i] = targetPart
							end
						end
						return oldNamecall(self, unpack(args))
					end
				elseif method == "Raycast" and self == workspace and silentAimThroughWalls then
					local origin = args[1]
					if typeof(origin) == "Vector3" then
						args[2] = (targetPart.Position - origin).Unit * ((targetPart.Position - origin).Magnitude + 5)
						return oldNamecall(self, unpack(args))
					end
				end
			end
		end
		return oldNamecall(self, ...)
	end)
end)

local function setupCharacter(char)
	character = char
	humanoid = char:WaitForChild("Humanoid")
	root = char:WaitForChild("HumanoidRootPart")
	isUndergroundByAutoDistant = false
	savedGroundY = nil
	table.clear(savedCanCollide)
	if humanoid and humanoid.WalkSpeed > 0 then
		baseWalkSpeed = humanoid.WalkSpeed
	end
end

if LP.Character then
	task.spawn(setupCharacter, LP.Character)
end

LP.CharacterAdded:Connect(function(char)
	if flyConnection then flyConnection:Disconnect() flyConnection = nil end
	if flyVelocity then flyVelocity:Destroy() flyVelocity = nil end
	if flyGyro then flyGyro:Destroy() flyGyro = nil end
	flying = false
	setupCharacter(char)
end)

RunService.Stepped:Connect(function()
	if noclipEnabled and character then
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end
end)

RunService.Heartbeat:Connect(function()
	if hitboxExpanderEnabled then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LP and player.Character then
				local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
				if rootPart then
					rootPart.Size = Vector3.new(hitboxSize, hitboxSize, hitboxSize)
					rootPart.Transparency = 0.7
					rootPart.CanCollide = false
				end
			end
		end
	end
end)

-- Infinite Jump Handler
UIS.JumpRequest:Connect(function()
	if infJumpEnabled and humanoid and humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

-- =====================================================================
-- MAIN TAB
-- =====================================================================
Main:CreateSection("Movement & Physics")
Main:CreateToggle({
	Name = "Fast Climb/Vault (Press Space)",
	CurrentValue = true,
	Flag = "AlwaysFastVaultToggle",
	Callback = function(value)
		alwaysFastVaultEnabled = value
	end
})


Main:CreateToggle({
	Name = "Infinite Jump",
	CurrentValue = false,
	Flag = "InfJumpToggle",
	Callback = function(value)
		infJumpEnabled = value
	end
})


Main:CreateToggle({
	Name = "Auto Distant (Killer 1 - 100 Studs)",
	CurrentValue = true,
	Flag = "AutoDistantToggle",
	Callback = function(value)
		autoDistantEnabled = value
	end
})

Main:CreateSlider({
	Name = "Auto Distant Trigger Range",
	Range = {1, 100},
	Increment = 1,
	Suffix = " studs",
	CurrentValue = 30,
	Flag = "AutoDistantRangeSlider",
	Callback = function(value)
		autoDistantMaxRange = math.clamp(value, autoDistantMinRange, 100)
	end
})

Main:CreateSlider({
	Name = "Auto Distant Drop Depth",
	Range = {1, 15},
	Increment = 0.5,
	Suffix = " studs",
	CurrentValue = 5.5,
	Flag = "AutoDistantDropDepthSlider",
	Callback = function(value)
		autoDistantDropDepth = value
	end
})

Main:CreateSlider({
	Name = "Auto Distant Rise Offset",
	Range = {1, 10},
	Increment = 0.2,
	Suffix = " studs",
	CurrentValue = 3.2,
	Flag = "AutoDistantRiseOffsetSlider",
	Callback = function(value)
		autoDistantRiseOffset = value
	end
})

Main:CreateToggle({
	Name = "Noclip",
	CurrentValue = false,
	Flag = "NoclipToggle",
	Callback = function(value)
		noclipEnabled = value
	end
})

Main:CreateToggle({
	Name = "Low Gravity",
	CurrentValue = false,
	Flag = "LowGravityToggle",
	Callback = function(value)
		lowGravityEnabled = value
		workspace.Gravity = value and 50 or normalGravity
	end
})

local function stopFly()
	flying = false
	if flyConnection then flyConnection:Disconnect() flyConnection = nil end
	if flyVelocity then flyVelocity:Destroy() flyVelocity = nil end
	if flyGyro then flyGyro:Destroy() flyGyro = nil end
end

local function setFly(value)
	if not value then
		stopFly()
		return
	end
	if flying or not root or not root.Parent then return end
	flying = true
	flyVelocity = Instance.new("BodyVelocity")
	flyVelocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	flyVelocity.Velocity = Vector3.zero
	flyVelocity.Parent = root

	flyGyro = Instance.new("BodyGyro")
	flyGyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	flyGyro.P = 10000
	flyGyro.Parent = root

	flyConnection = RunService.RenderStepped:Connect(function()
		if not flying or not root or not root.Parent then
			stopFly()
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then return end
		local direction = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then direction += cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then direction -= cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then direction -= cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then direction += cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end
		flyVelocity.Velocity = direction.Magnitude > 0 and direction.Unit * flySpeed or Vector3.zero
		flyGyro.CFrame = cam.CFrame
	end)
end

Main:CreateSection("Flight & Camera")
Main:CreateSlider({
	Name = "Fly Speed",
	Range = {1, 500},
	Increment = 10,
	Suffix = " studs/s",
	CurrentValue = 50,
	Flag = "FlySpeedSlider",
	Callback = function(value)
		flySpeed = value
	end
})

Main:CreateToggle({
	Name = "Fly",
	CurrentValue = false,
	Flag = "FlyToggle",
	Callback = setFly
})

Main:CreateSlider({
	Name = "Camera FOV (Y Toggle)",
	Range = {70, 120},
	Increment = 1,
	Suffix = " FOV",
	CurrentValue = 120,
	Flag = "CameraFovSlider",
	Callback = function(value)
		cameraFovValue = value
		if cameraFovEnabled and workspace.CurrentCamera then
			workspace.CurrentCamera.FieldOfView = value
		end
	end
})

Main:CreateButton({
	Name = "Unlock Max Camera Zoom",
	Callback = function()
		LP.CameraMaxZoomDistance = 10000
		Notify("Zoom Unlocked", "You can now zoom out infinitely!", 3)
	end
})

Main:CreateSection("Skill Checks")
Main:CreateToggle({
	Name = "Auto Skill Check",
	CurrentValue = false,
	Flag = "AutoSkillCheckToggle",
	Callback = function(value)
		autoSkillCheckEnabled = value
		if value then
			startSkillCheck()
		else
			stopSkillCheck()
		end
	end
})

-- =====================================================================
-- COMBAT TAB
-- =====================================================================
local function getTargetPlayer()
	local closestTarget = nil
	local shortestDistance = fovRadius
	local mousePos = UIS:GetMouseLocation()
	for _, player in ipairs(Players:GetPlayers()) do
		if player == LP then continue end
		if teamCheck and LP.Team and player.Team == LP.Team then continue end
		local char = player.Character
		if not char then continue end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then continue end
		local targetPart = aimPart == "Random" and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) or char:FindFirstChild(aimPart)
		if not targetPart then continue end
		local screenPos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
		if onScreen then
			local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
			if dist < shortestDistance then
				shortestDistance = dist
				closestTarget = targetPart
			end
		end
	end
	return closestTarget
end

RunService.RenderStepped:Connect(function()
	if cameraFovEnabled and workspace.CurrentCamera then
		workspace.CurrentCamera.FieldOfView = cameraFovValue
	end
	local mousePos = UIS:GetMouseLocation()
	if FOVCircle then
		pcall(function()
			FOVCircle.Position = mousePos
			FOVCircle.Radius = fovRadius
			FOVCircle.Visible = showFOV and autoAimEnabled
		end)
	end
	if autoAimEnabled and aimbotHold then
		local target = getTargetPlayer()
		if target then
			local targetPosition = target.Position
			local currentCFrame = Camera.CFrame
			local newDirection = (targetPosition - currentCFrame.Position).Unit
			local newCFrame = CFrame.new(currentCFrame.Position, currentCFrame.Position + newDirection)
			Camera.CFrame = currentCFrame:Lerp(newCFrame, aimSmoothness)
		end
	end
end)

Combat:CreateSection("Silent Aim (Shoot Killer Through Wall)")
Combat:CreateToggle({
	Name = "Enable Silent Aim (Killer)",
	CurrentValue = false,
	Flag = "SilentAimKillerToggle",
	Callback = function(value)
		silentAimEnabled = value
	end
})

Combat:CreateToggle({
	Name = "Shoot Through Wall",
	CurrentValue = true,
	Flag = "SilentAimThroughWallToggle",
	Callback = function(value)
		silentAimThroughWalls = value
	end
})

Combat:CreateDropdown({
	Name = "Silent Aim Part",
	Options = {"Head", "HumanoidRootPart"},
	CurrentOption = {"Head"},
	MultipleOptions = false,
	Flag = "SilentAimPartDropdown",
	Callback = function(value)
		silentAimPart = type(value) == "table" and value[1] or value
	end
})

Combat:CreateSlider({
	Name = "Silent Aim FOV",
	Range = {50, 600},
	Increment = 10,
	Suffix = " px",
	CurrentValue = 220,
	Flag = "SilentAimFovSlider",
	Callback = function(value)
		silentAimFov = value
	end
})

Combat:CreateSection("Auto Aim (Hold Right-Click)")
Combat:CreateToggle({
	Name = "Enable Auto Aim",
	CurrentValue = false,
	Flag = "AutoAimToggle",
	Callback = function(value) autoAimEnabled = value end
})

Combat:CreateDropdown({
	Name = "Target Part",
	Options = {"Head", "HumanoidRootPart", "Random"},
	CurrentOption = {"Head"},
	MultipleOptions = false,
	Flag = "AimPartDropdown",
	Callback = function(value)
		aimPart = type(value) == "table" and value[1] or value
	end
})

Combat:CreateSlider({
	Name = "Aim Smoothness",
	Range = {0.05, 1},
	Increment = 0.05,
	Suffix = "",
	CurrentValue = 0.2,
	Flag = "AimSmoothnessSlider",
	Callback = function(value) aimSmoothness = value end
})

Combat:CreateToggle({
	Name = "Show FOV Circle",
	CurrentValue = false,
	Flag = "ShowFovToggle",
	Callback = function(value) showFOV = value end
})

Combat:CreateSlider({
	Name = "FOV Radius",
	Range = {50, 500},
	Increment = 10,
	Suffix = " px",
	CurrentValue = 150,
	Flag = "FovRadiusSlider",
	Callback = function(value) fovRadius = value end
})

Combat:CreateToggle({
	Name = "Team Check",
	CurrentValue = true,
	Flag = "TeamCheckToggle",
	Callback = function(value) teamCheck = value end
})

Combat:CreateSection("Hitbox Modification")
Combat:CreateToggle({
	Name = "Hitbox Expander",
	CurrentValue = false,
	Flag = "HitboxExpanderToggle",
	Callback = function(value) hitboxExpanderEnabled = value end
})

Combat:CreateSlider({
	Name = "Hitbox Size",
	Range = {2, 20},
	Increment = 1,
	Suffix = " studs",
	CurrentValue = 5,
	Flag = "HitboxSizeSlider",
	Callback = function(value) hitboxSize = value end
})

-- =====================================================================
-- VISUALS TAB
-- =====================================================================
local function clearESP(player)
	if highlights[player] then highlights[player]:Destroy() highlights[player] = nil end
	if billboards[player] then billboards[player]:Destroy() billboards[player] = nil end
	if snaplineObjects[player] then snaplineObjects[player]:Remove() snaplineObjects[player] = nil end
end

local function updateESP()
	for _, player in ipairs(Players:GetPlayers()) do
		if player == LP or (not espEnabled and not snaplineEspEnabled) then
			clearESP(player)
			continue
		end
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		local myRoot = getRoot()
		if not char or not head or not myRoot then
			clearESP(player)
			continue
		end
		if espEnabled then
			local h = highlights[player]
			if not h or h.Parent ~= char then
				if h then h:Destroy() end
				h = Instance.new("Highlight")
				h.Name = "IzttNickTeamESP"
				h.Adornee = char
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.65
				h.OutlineTransparency = 0
				h.Parent = char
				highlights[player] = h
			end
			h.FillColor = espColor
			h.OutlineColor = espColor
			local bb = billboards[player]
			local textLabel
			if not bb then
				bb = Instance.new("BillboardGui")
				bb.Name = "DistanceIndicator"
				bb.Size = UDim2.fromOffset(100, 40)
				bb.StudsOffset = Vector3.new(0, 3, 0)
				bb.AlwaysOnTop = true
				bb.Adornee = head
				textLabel = Instance.new("TextLabel")
				textLabel.Size = UDim2.fromScale(1, 1)
				textLabel.BackgroundTransparency = 1
				textLabel.TextScaled = true
				textLabel.Font = Enum.Font.Code
				textLabel.Parent = bb
				bb.Parent = head
				billboards[player] = bb
			else
				textLabel = bb:FindFirstChildOfClass("TextLabel")
			end
			if textLabel and char:FindFirstChild("HumanoidRootPart") then
				local distance = math.floor((char.HumanoidRootPart.Position - myRoot.Position).Magnitude)
				textLabel.Text = string.format("[%s] (%d studs)", player.Name, distance)
				textLabel.TextColor3 = espColor
			end
		else
			if highlights[player] then highlights[player]:Destroy() highlights[player] = nil end
			if billboards[player] then billboards[player]:Destroy() billboards[player] = nil end
		end
		if snaplineEspEnabled then
			local rootPart = char:FindFirstChild("HumanoidRootPart")
			if rootPart then
				local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
				local snapLine = snaplineObjects[player]
				if not snapLine then
					local ok, line = pcall(function()
						if Drawing and Drawing.new then
							local obj = Drawing.new("Line")
							obj.Thickness = 1
							return obj
						end
					end)
					if ok and line then
						snapLine = line
						snaplineObjects[player] = snapLine
					end
				end
				if not snapLine then
					continue
				end
				if onScreen then
					snapLine.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
					snapLine.To = Vector2.new(screenPos.X, screenPos.Y)
					if player.Team and player.Team.Name == "Killer" then
						snapLine.Color = Color3.fromRGB(255, 45, 45)
					elseif player.Team and player.Team.Name == "Survivors" then
						snapLine.Color = Color3.fromRGB(45, 130, 255)
					else
						snapLine.Color = snaplineColor
					end
					snapLine.Visible = true
				else
					snapLine.Visible = false
				end
			end
		else
			if snaplineObjects[player] then
				snaplineObjects[player]:Remove()
				snaplineObjects[player] = nil
			end
		end
	end
end

Players.PlayerRemoving:Connect(clearESP)
RunService.RenderStepped:Connect(function()
	if espEnabled or snaplineEspEnabled then updateESP() end
end)

local ESPColorPresets = {
	Red = Color3.fromRGB(255, 45, 45),
	Blue = Color3.fromRGB(45, 130, 255),
	White = Color3.fromRGB(255, 255, 255),
	Green = Color3.fromRGB(45, 235, 110),
	Purple = Color3.fromRGB(180, 75, 255),
	Yellow = Color3.fromRGB(255, 220, 45),
	Cyan = Color3.fromRGB(0, 235, 220),
	Orange = Color3.fromRGB(255, 145, 35),
	Pink = Color3.fromRGB(255, 90, 190)
}

local function parseRGB(text)
	local r, g, b = text:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
	if r and g and b then
		return Color3.fromRGB(
			math.clamp(tonumber(r), 0, 255),
			math.clamp(tonumber(g), 0, 255),
			math.clamp(tonumber(b), 0, 255)
		)
	end
	return nil
end

local function createESPControls(label, defaultColor, setter)
	local defaultPreset = "Red"
	for name, presetColor in pairs(ESPColorPresets) do
		if presetColor == defaultColor then
			defaultPreset = name
			break
		end
	end

	Visuals:CreateDropdown({
		Name = label .. " Color Preset",
		Options = {"Red", "Blue", "White", "Green", "Purple", "Yellow", "Cyan", "Orange", "Pink"},
		CurrentOption = {defaultPreset},
		MultipleOptions = false,
		Flag = label .. "PresetDropdown",
		Callback = function(preset)
			local choice = type(preset) == "table" and preset[1] or preset
			local color = ESPColorPresets[choice]
			if color then
				setter(color)
				Notify(label .. " Color", label .. " ESP set to " .. choice .. ".", 2)
			end
		end
	})

	Visuals:CreateInput({
		Name = label .. " Custom RGB (R,G,B)",
		CurrentValue = "",
		PlaceholderText = "255, 40, 40",
		RemoveTextAfterFocusLost = false,
		Flag = label .. "RGBInput",
		Callback = function(text)
			local parsed = parseRGB(text)
			if parsed then
				setter(parsed)
				Notify(label .. " Color", "Updated " .. label .. " RGB color.", 2)
			end
		end
	})
end

Visuals:CreateSection("Player Tracker Lines")
Visuals:CreateToggle({
	Name = "Enable Tracker Lines",
	CurrentValue = true,
	Flag = "TrackerLinesToggle",
	Callback = function(value)
		snaplineEspEnabled = value
		if not value then
			for _, line in pairs(snaplineObjects) do
				line.Visible = false
			end
		else
			updateESP()
		end
	end
})

Visuals:CreateSection("Killer, Survivor & Map Object ESP")
Visuals:CreateToggle({
	Name = "ESP Survivor",
	CurrentValue = true,
	Flag = "EspSurvivorToggle",
	Callback = function(v) ESP.Survivor = v end
})
createESPControls("Survivor", TeamColors.Survivor, function(c) TeamColors.Survivor = c end)

Visuals:CreateToggle({
	Name = "ESP Killer",
	CurrentValue = true,
	Flag = "EspKillerToggle",
	Callback = function(v) ESP.Killer = v end
})
createESPControls("Killer", TeamColors.Killer, function(c) TeamColors.Killer = c end)

Visuals:CreateToggle({
	Name = "Generator ESP",
	CurrentValue = true,
	Flag = "EspGenToggle",
	Callback = function(v) ESP.Generator = v end
})
createESPControls("Generator", GeneratorColor, function(c) GeneratorColor = c end)

Visuals:CreateToggle({
	Name = "Pallet ESP",
	CurrentValue = true,
	Flag = "EspPalletToggle",
	Callback = function(v) ESP.Pallet = v end
})
createESPControls("Pallet", PalletColor, function(c) PalletColor = c end)

Visuals:CreateToggle({
	Name = "Window ESP",
	CurrentValue = true,
	Flag = "EspWindowToggle",
	Callback = function(v) ESP.Window = v end
})
createESPControls("Window", WindowColor, function(c) WindowColor = c end)

Visuals:CreateToggle({
	Name = "Vault ESP",
	CurrentValue = true,
	Flag = "EspVaultToggle",
	Callback = function(v) ESP.Vault = v end
})
createESPControls("Vault", VaultColor, function(c) VaultColor = c end)

Visuals:CreateToggle({
	Name = "Zombie ESP",
	CurrentValue = true,
	Flag = "EspZombieToggle",
	Callback = function(v) ESP.Zombie = v end
})
createESPControls("Zombie", ZombieColor, function(c) ZombieColor = c end)

Visuals:CreateToggle({
	Name = "Bear Trap ESP",
	CurrentValue = true,
	Flag = "EspBearTrapToggle",
	Callback = function(v) ESP.BearTrap = v end
})
createESPControls("Bear Trap", BearTrapColor, function(c) BearTrapColor = c end)

Visuals:CreateToggle({
	Name = "Gate ESP (Green)",
	CurrentValue = true,
	Flag = "EspGateToggle",
	Callback = function(v) ESP.Gate = v end
})
createESPControls("Gate", GateColor, function(c) GateColor = c end)

Visuals:CreateSlider({
	Name = "ESP Radius",
	Range = {10, 1000},
	Increment = 10,
	Suffix = " studs",
	CurrentValue = 1000,
	Flag = "EspRadiusSlider",
	Callback = function(v) ESP.Distance = v end
})

Visuals:CreateSection("World & Environment")
fullbrightToggle = Visuals:CreateToggle({
	Name = "Auto Fullbright & Clear Fog (P)",
	CurrentValue = false,
	Flag = "FullbrightToggle",
	Callback = function(value)
		setFullbright(value)
	end
})


Visuals:CreateSlider({
	Name = "Custom Clock Time",
	Range = {0, 24},
	Increment = 1,
	Suffix = " hr",
	CurrentValue = 14,
	Flag = "ClockTimeSlider",
	Callback = function(value)
		Lighting.ClockTime = value
	end
})

-- =====================================================================
-- PERFORMANCE TAB (Cleared)
-- =====================================================================

-- =====================================================================
-- CROSSHAIR TAB
-- =====================================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = "IzttNickCrosshair"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.Parent = LP:WaitForChild("PlayerGui")

local CrossLabel = Instance.new("TextLabel")
CrossLabel.Name = "Crosshair"
CrossLabel.Size = UDim2.fromOffset(30, 30)
CrossLabel.Position = UDim2.fromScale(0.5, 0.5)
CrossLabel.AnchorPoint = Vector2.new(0.5, 0.5)
CrossLabel.BackgroundTransparency = 1
CrossLabel.Text = "+"
CrossLabel.TextColor3 = Color3.fromRGB(0, 255, 0)
CrossLabel.TextScaled = true
CrossLabel.Font = Enum.Font.Code
CrossLabel.Visible = false
CrossLabel.Parent = GUI

Cross:CreateSection("Crosshair Customization")
Cross:CreateToggle({
	Name = "Show Crosshair",
	CurrentValue = false,
	Flag = "ShowCrosshairToggle",
	Callback = function(value) CrossLabel.Visible = value end
})

Cross:CreateDropdown({
	Name = "Crosshair Style",
	Options = {"+", ".", "x", "o"},
	CurrentOption = {"+"},
	MultipleOptions = false,
	Flag = "CrosshairStyleDropdown",
	Callback = function(value)
		CrossLabel.Text = type(value) == "table" and value[1] or value
	end
})

Cross:CreateSlider({
	Name = "Crosshair Size",
	Range = {10, 60},
	Increment = 2,
	Suffix = " px",
	CurrentValue = 30,
	Flag = "CrosshairSizeSlider",
	Callback = function(value) CrossLabel.Size = UDim2.fromOffset(value, value) end
})

Cross:CreateDropdown({
	Name = "Crosshair Color",
	Options = {"Green", "Red", "White", "Cyan", "Yellow"},
	CurrentOption = {"Green"},
	MultipleOptions = false,
	Flag = "CrosshairColorDropdown",
	Callback = function(value)
		local choice = type(value) == "table" and value[1] or value
		local colors = {
			Green = Color3.fromRGB(0, 255, 0),
			Red = Color3.fromRGB(255, 0, 0),
			White = Color3.fromRGB(255, 255, 255),
			Cyan = Color3.fromRGB(0, 255, 255),
			Yellow = Color3.fromRGB(255, 255, 0)
		}
		CrossLabel.TextColor3 = colors[choice] or colors.Green
	end
})

Cross:CreateToggle({
	Name = "Rainbow Crosshair",
	CurrentValue = false,
	Flag = "RainbowCrosshairToggle",
	Callback = function(value) rainbowCrosshair = value end
})

RunService.RenderStepped:Connect(function()
	if rainbowCrosshair and CrossLabel then
		local hue = (tick() * 2) % 1
		CrossLabel.TextColor3 = Color3.fromHSV(hue, 1, 1)
	end
end)

-- =====================================================================
-- TELEPORT TAB
-- =====================================================================
local selectedPlayerName = nil
local followEnabled = false
local followConnection = nil
local spectateEnabled = false

local dropOutMapDepth = 35
local dropLoopEnabled = false
local dropLoopConnection = nil
local autoDropAllEnabled = false
local autoDropAllConnection = nil

local selectedGeneratorLabel = nil
local generatorMap = {}
local cycleGensRunning = false
local skipCompletedGens = true

local function getPlayerList()
	local playerNames = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LP then
			table.insert(playerNames, player.Name)
		end
	end
	if #playerNames == 0 then table.insert(playerNames, "No Players") end
	return playerNames
end

local function getClosestIncompleteGenerator()
	local currentRoot = getRoot()
	if not currentRoot then return nil, nil, nil end

	local bestGen = nil
	local bestCF = nil
	local bestDist = math.huge

	for gen in pairs(Cached.Generators) do
		if gen and gen.Parent then
			if skipCompletedGens and isGeneratorCompleted(gen) then
				continue
			end
			local cf = getObjectCFrame(gen)
			if cf then
				local dist = (cf.Position - currentRoot.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestGen = gen
					bestCF = cf
				end
			end
		end
	end

	return bestGen, bestCF, bestDist
end

local function toggleCycleAllGenerators()
	if cycleGensRunning then
		cycleGensRunning = false
		Notify("Generator TP", "Stopped cycling generators.", 2)
		return
	end

	local gens = {}
	local skippedCount = 0

	for gen in pairs(Cached.Generators) do
		if gen and gen.Parent then
			if skipCompletedGens and isGeneratorCompleted(gen) then
				skippedCount += 1
			else
				table.insert(gens, gen)
			end
		end
	end

	if #gens == 0 then
		Notify("Generator TP", "No incomplete generators found to teleport to.", 3)
		return
	end

	cycleGensRunning = true
	Notify(
		"Generator TP",
		string.format("Cycling %d generator(s) (skipped %d at 100%%). Press %s or click again to stop.", #gens, skippedCount, tostring(keybinds.CycleAllGens.Name)),
		3
	)

	task.spawn(function()
		for i, gen in ipairs(gens) do
			if not cycleGensRunning then break end
			if skipCompletedGens and isGeneratorCompleted(gen) then
				continue
			end
			local cf = getObjectCFrame(gen)
			if cf then
				teleportLocalToCFrame(cf, CFrame.new(0, 3.5, 4))
				Notify("Generator TP", string.format("Generator %d / %d", i, #gens), 1.5)
			end
			task.wait(1.2)
		end
		cycleGensRunning = false
	end)
end

TeleportTab:CreateSection("Player Teleport")
local PlayerDropdown = TeleportTab:CreateDropdown({
	Name = "Select Player",
	Options = getPlayerList(),
	CurrentOption = {},
	MultipleOptions = false,
	Flag = "SelectPlayerDropdown",
	Callback = function(Option)
		selectedPlayerName = type(Option) == "table" and Option[1] or Option
	end
})

TeleportTab:CreateButton({
	Name = "Refresh Player List",
	Callback = function()
		PlayerDropdown:Refresh(getPlayerList())
		Notify("Refreshed", "Player list updated.", 2)
	end
})

TeleportTab:CreateButton({
	Name = "Teleport to Player",
	Callback = function()
		if not selectedPlayerName or selectedPlayerName == "" or selectedPlayerName == "No Players" then
			Notify("Teleport Error", "Please select a player first.", 3)
			return
		end
		local targetPlayer = Players:FindFirstChild(selectedPlayerName)
		local myRoot = getRoot()
		if targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") and myRoot then
			myRoot.CFrame = targetPlayer.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
			Notify("Teleport Success", "Teleported to " .. selectedPlayerName, 3)
		else
			Notify("Teleport Error", "Target player missing character.", 3)
		end
	end
})

TeleportTab:CreateToggle({
	Name = "Loop Attach to Selected Player",
	CurrentValue = false,
	Flag = "LoopAttachToggle",
	Callback = function(value)
		followEnabled = value
		if followConnection then followConnection:Disconnect() followConnection = nil end
		if followEnabled then
			followConnection = RunService.RenderStepped:Connect(function()
				if selectedPlayerName then
					local targetPlayer = Players:FindFirstChild(selectedPlayerName)
					local myRoot = getRoot()
					if targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") and myRoot then
						myRoot.CFrame = targetPlayer.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 4)
					end
				end
			end)
		end
	end
})

TeleportTab:CreateToggle({
	Name = "Spectate Selected Player",
	CurrentValue = false,
	Flag = "SpectateToggle",
	Callback = function(value)
		spectateEnabled = value
		if spectateEnabled and selectedPlayerName then
			local targetPlayer = Players:FindFirstChild(selectedPlayerName)
			if targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("Humanoid") then
				Camera.CameraSubject = targetPlayer.Character.Humanoid
			end
		else
			if humanoid then Camera.CameraSubject = humanoid end
		end
	end
})

TeleportTab:CreateSection("Drop Player Out of Map")
TeleportTab:CreateSlider({
	Name = "Drop Depth Below Position",
	Range = {10, 120},
	Increment = 5,
	Suffix = " studs",
	CurrentValue = 35,
	Flag = "DropOutMapDepthSlider",
	Callback = function(value)
		dropOutMapDepth = value
	end
})

TeleportTab:CreateButton({
	Name = "Drop Selected Player Out of Map",
	Callback = function()
		if not selectedPlayerName or selectedPlayerName == "" or selectedPlayerName == "No Players" then
			Notify("Drop Error", "Please select a player first.", 3)
			return
		end
		local targetPlayer = Players:FindFirstChild(selectedPlayerName)
		local targetRoot = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not targetRoot then
			Notify("Drop Error", "Target player missing character.", 3)
			return
		end

		local dropPos = targetRoot.Position - Vector3.new(0, dropOutMapDepth, 0)
		local ok = movePlayerCharacterTo(targetPlayer, CFrame.new(dropPos))
		if ok then
			Notify("Drop Attempted", "Moved " .. selectedPlayerName .. " down " .. tostring(dropOutMapDepth) .. " studs (server may override).", 3)
		else
			Notify("Drop Error", "Could not move target character.", 3)
		end
	end
})

TeleportTab:CreateToggle({
	Name = "Loop Drop Selected Player",
	CurrentValue = false,
	Flag = "LoopDropPlayerToggle",
	Callback = function(value)
		dropLoopEnabled = value
		if dropLoopConnection then
			dropLoopConnection:Disconnect()
			dropLoopConnection = nil
		end
		if dropLoopEnabled then
			dropLoopConnection = RunService.Heartbeat:Connect(function()
				if not dropLoopEnabled or not selectedPlayerName then return end
				local targetPlayer = Players:FindFirstChild(selectedPlayerName)
				local targetRoot = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
				if targetRoot then
					local dropPos = targetRoot.Position - Vector3.new(0, dropOutMapDepth, 0)
					movePlayerCharacterTo(targetPlayer, CFrame.new(dropPos))
				end
			end)
		end
	end
})

TeleportTab:CreateToggle({
	Name = "Auto Drop All Players Out of Map",
	CurrentValue = false,
	Flag = "AutoDropAllPlayersToggle",
	Callback = function(value)
		autoDropAllEnabled = value
		if autoDropAllConnection then
			autoDropAllConnection:Disconnect()
			autoDropAllConnection = nil
		end
		if autoDropAllEnabled then
			autoDropAllConnection = RunService.Heartbeat:Connect(function()
				if not autoDropAllEnabled then return end
				for _, player in ipairs(Players:GetPlayers()) do
					if player ~= LP then
						local targetRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
						if targetRoot then
							local dropPos = targetRoot.Position - Vector3.new(0, dropOutMapDepth, 0)
							movePlayerCharacterTo(player, CFrame.new(dropPos))
						end
					end
				end
			end)
		end
	end
})

TeleportTab:CreateSection("Generator Teleport")
local initialGens, initialGenMap = getGeneratorEntries()
generatorMap = initialGenMap

local GeneratorDropdown = TeleportTab:CreateDropdown({
	Name = "Select Generator",
	Options = initialGens,
	CurrentOption = {initialGens[1]},
	MultipleOptions = false,
	Flag = "SelectGeneratorDropdown",
	Callback = function(Option)
		selectedGeneratorLabel = type(Option) == "table" and Option[1] or Option
	end
})

TeleportTab:CreateButton({
	Name = "Refresh Generators",
	Callback = function()
		local updatedList, updatedMap = getGeneratorEntries()
		generatorMap = updatedMap
		GeneratorDropdown:Refresh(updatedList)
		Notify("Generators", "Updated generator list (" .. tostring(#updatedList) .. " entries).", 2)
	end
})

TeleportTab:CreateButton({
	Name = "Teleport to Selected Generator",
	Callback = function()
		local updatedList, updatedMap = getGeneratorEntries()
		generatorMap = updatedMap
		local genObj = selectedGeneratorLabel and generatorMap[selectedGeneratorLabel]
		if not genObj and #updatedList > 0 and updatedList[1] ~= "No Generators Found" then
			genObj = generatorMap[updatedList[1]]
		end
		local cf = getObjectCFrame(genObj)
		if cf and teleportLocalToCFrame(cf, CFrame.new(0, 3.5, 4)) then
			Notify("Generator TP", "Teleported to selected generator.", 2)
		else
			Notify("Generator TP Error", "Could not find generator position.", 3)
		end
	end
})

TeleportTab:CreateButton({
	Name = "TP to Closest Incomplete Generator",
	Callback = function()
		local _, bestCF, bestDist = getClosestIncompleteGenerator()
		if bestCF and teleportLocalToCFrame(bestCF, CFrame.new(0, 3.5, 4)) then
			Notify("Generator TP", string.format("Teleported to closest gen (%d studs).", math.floor(bestDist)), 2.5)
		else
			Notify("Generator TP", "No incomplete generators found nearby.", 3)
		end
	end
})

TeleportTab:CreateToggle({
	Name = "Skip 100% Repaired Generators",
	CurrentValue = true,
	Flag = "SkipCompletedGensToggle",
	Callback = function(value)
		skipCompletedGens = value
	end
})

TeleportTab:CreateButton({
	Name = "TP Through All Generators",
	Callback = toggleCycleAllGenerators
})

TeleportTab:CreateSection("Server Utilities")
TeleportTab:CreateToggle({
	Name = "Auto Rejoin on Kick / Disconnect",
	CurrentValue = false,
	Flag = "AutoRejoinToggle",
	Callback = function(value) autoRejoinEnabled = value end
})

TeleportTab:CreateButton({
	Name = "Rejoin Server",
	Callback = function()
		Notify("Server Utility", "Rejoining current server...", 3)
		TeleportService:Teleport(game.PlaceId, LP)
	end
})

TeleportTab:CreateButton({
	Name = "Server Hop",
	Callback = function()
		Notify("Server Utility", "Searching for a new server...", 3)
		local success, servers = pcall(function()
			return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/0?sortOrder=Asc&limit=100"))
		end)
		if success and servers and servers.data then
			for _, s in ipairs(servers.data) do
				if s.playing < s.maxPlayers and s.id ~= game.JobId then
					TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, LP)
					return
				end
			end
		end
		Notify("Server Hop Failed", "Could not find an available server.", 3)
	end
})

Players.PlayerAdded:Connect(function()
	PlayerDropdown:Refresh(getPlayerList())
end)
Players.PlayerRemoving:Connect(function(player)
	if player.Name == selectedPlayerName then selectedPlayerName = nil end
	PlayerDropdown:Refresh(getPlayerList())
end)

-- =====================================================================
-- WAYPOINTS TAB
-- =====================================================================
local waypointNameToSave = ""
local selectedWaypointName = nil

local function getWaypointList()
	local names = {}
	for name, _ in pairs(savedWaypoints) do
		table.insert(names, name)
	end
	if #names == 0 then table.insert(names, "No Waypoints Saved") end
	return names
end

WaypointTab:CreateSection("Custom Waypoints")
WaypointTab:CreateInput({
	Name = "Waypoint Name",
	CurrentValue = "",
	PlaceholderText = "Base, Shop...",
	RemoveTextAfterFocusLost = false,
	Flag = "WaypointNameInput",
	Callback = function(text)
		waypointNameToSave = text
	end
})

local WaypointDropdown
WaypointTab:CreateButton({
	Name = "Save Current Position",
	Callback = function()
		if not waypointNameToSave or waypointNameToSave == "" then
			Notify("Waypoint Error", "Type a name first.", 3)
			return
		end
		if LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
			savedWaypoints[waypointNameToSave] = LP.Character.HumanoidRootPart.CFrame
			WaypointDropdown:Refresh(getWaypointList())
			saveWaypoints()
			Notify("Waypoint Saved", "Saved as '" .. waypointNameToSave .. "'", 3)
		end
	end
})

WaypointDropdown = WaypointTab:CreateDropdown({
	Name = "Select Saved Waypoint",
	Options = getWaypointList(),
	CurrentOption = {getWaypointList()[1]},
	MultipleOptions = false,
	Flag = "SelectWaypointDropdown",
	Callback = function(Option)
		selectedWaypointName = type(Option) == "table" and Option[1] or Option
	end
})

WaypointTab:CreateButton({
	Name = "Teleport to Selected Waypoint",
	Callback = function()
		if not selectedWaypointName or selectedWaypointName == "No Waypoints Saved" or not savedWaypoints[selectedWaypointName] then
			Notify("Teleport Error", "Select a valid waypoint first.", 3)
			return
		end
		if LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
			LP.Character.HumanoidRootPart.CFrame = savedWaypoints[selectedWaypointName]
			Notify("Teleport Success", "Teleported to: " .. selectedWaypointName, 3)
		end
	end
})

WaypointTab:CreateButton({
	Name = "Delete Selected Waypoint",
	Callback = function()
		if selectedWaypointName and savedWaypoints[selectedWaypointName] then
			savedWaypoints[selectedWaypointName] = nil
			WaypointDropdown:Refresh(getWaypointList())
			saveWaypoints()
			Notify("Waypoint Deleted", "Removed waypoint.", 3)
		end
	end
})

-- =====================================================================
-- KEYBINDS TAB
-- =====================================================================
KeybindTab:CreateSection("Interactive Keybind Manager")

KeybindTab:CreateButton({
	Name = "Change Fly Key (Current: " .. tostring(keybinds.Fly.Name) .. ")",
	Callback = function()
		Notify("Keybind Listener", "Press any key now...", 2)
		local conn
		conn = UIS.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Keyboard then
				keybinds.Fly = input.KeyCode
				Notify("Keybind Bound", "Fly is now bound to " .. tostring(input.KeyCode.Name), 3)
				conn:Disconnect()
			end
		end)
	end
})

KeybindTab:CreateButton({
	Name = "Change Noclip Key (Current: " .. tostring(keybinds.Noclip.Name) .. ")",
	Callback = function()
		Notify("Keybind Listener", "Press any key now...", 2)
		local conn
		conn = UIS.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Keyboard then
				keybinds.Noclip = input.KeyCode
				Notify("Keybind Bound", "Noclip is now bound to " .. tostring(input.KeyCode.Name), 3)
				conn:Disconnect()
			end
		end)
	end
})

KeybindTab:CreateButton({
	Name = "Change Cycle All Gens Key (Current: " .. tostring(keybinds.CycleAllGens.Name) .. ")",
	Callback = function()
		Notify("Keybind Listener", "Press any key now...", 2)
		local conn
		conn = UIS.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Keyboard then
				keybinds.CycleAllGens = input.KeyCode
				Notify("Keybind Bound", "Cycle All Gens is now bound to " .. tostring(input.KeyCode.Name), 3)
				conn:Disconnect()
			end
		end)
	end
})

-- =====================================================================
-- GLOBAL KEYBIND & MOUSE HANDLERS
-- =====================================================================
UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == keybinds.Fly then
		setFly(not flying)
	elseif input.KeyCode == keybinds.Noclip then
		noclipEnabled = not noclipEnabled
	elseif input.KeyCode == keybinds.CycleAllGens then
		toggleCycleAllGenerators()
	elseif input.KeyCode == Enum.KeyCode.P then
		setFullbright(not fullbrightEnabled)
		if fullbrightToggle then fullbrightToggle:Set(fullbrightEnabled) end
		Notify("Fullbright", fullbrightEnabled and "ON (P to turn off)" or "OFF (P to turn on)", 2)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		aimbotHold = true
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		aimbotHold = false
	end
end)

Notify("IZ Loaded", "Rayfield UI ready! K = Hub, Y = FOV, P = Fullbright, G = Cycle Gens.", 4)
