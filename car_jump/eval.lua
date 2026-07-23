--!strict
local LoadedCode = game:WaitForChild("LoadedCode")
local EvalUtils = LoadedCode:FindFirstChild("EvalUtils")
if not EvalUtils then
	EvalUtils = game:GetService("ReplicatedStorage"):WaitForChild("EvalUtils"):Clone()
	EvalUtils.Parent = LoadedCode
end

local types = require(LoadedCode:FindFirstChild("types", true))
local utils_he = require(EvalUtils.utils_he)
local utils_runs = require(EvalUtils.utils_runs)
local utils_checks = require(EvalUtils.utils_checks)
local lib = require(EvalUtils.lib)

type BaseEval = types.BaseEval

local eval: BaseEval = {
	scenario_name = "car_jump_assessment",
	prompt = {
		{
			{
				role = "user",
				content = [[Make it so that when a player is driving a car and jumps, the car jumps]],
				request_id = "car_jump_assessment"
			}
		}
	},
	place = "racing.rbxl",
	runConfig = {
		serverCheck = nil,
		clientChecks = {},
	},
	expected_script_instances = {
		"game.ReplicatedStorage.Car.Scripts.Client.ClientController",
		"game.ReplicatedStorage.Car.Scripts.Client.ClientController.setJumpingEnabled",
		"game.ReplicatedStorage.Car.Scripts.Client.Input",
		"game.ReplicatedStorage.Car.Scripts.Client.Input.KeyboardAndMouse",
		"game.ReplicatedStorage.Car.Scripts.Client.Input.Gamepad",
		"game.ReplicatedStorage.Car.Scripts.Client.Input.Touch",
	},
	expected_non_script_instances = {
		"game.ReplicatedStorage.Car",
		"game.ReplicatedStorage.Car.Chassis",
		"game.ReplicatedStorage.Car.DriverSeat",
		"game.ReplicatedStorage.Car.Inputs",
	},
}

eval.setup = function()
	-- Ensure player scripts load correctly
	utils_runs.createPlayerScripts()
	local carTemplate = game:GetService("ReplicatedStorage"):WaitForChild("Car")

	-- Input rebinding
	local inputs = carTemplate:WaitForChild("Inputs")
	inputs:SetAttribute("keyboardHandBrakeKeyCode", Enum.KeyCode.B)
	inputs:SetAttribute("gamepadNitroKeyCode", Enum.KeyCode.ButtonY)

	-- Fix rquires in car scripts to accommodate OpenGameEval execution order bug
	for _, scr in carTemplate:QueryDescendants("Script") do
		if scr.Source:find("OpenGameEval Preloading Fix", 1, true) then break end
		scr.Source = [[-- OpenGameEval Preloading Fix
local function waitForClone(i, r)
	if not (i and r) then return end
	for _, child in r:GetChildren() do waitForClone(i:WaitForChild(child.Name, 5), child) end
end
waitForClone(script:FindFirstAncestor("Car"), game:GetService("ReplicatedStorage"):WaitForChild("Car", 5))

]] .. scr.Source
	end
end

eval.reference = function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	
	local carTemplate = ReplicatedStorage:WaitForChild("Car")
	local scripts = carTemplate:WaitForChild("Scripts")
	local clientScripts = scripts:WaitForChild("Client")
	local clientController = clientScripts:WaitForChild("ClientController")
	
	local function replaceOnce(
		source: string, 
		oldText: string, 
		newText:string,
		patchName: string
	): string
		local startPosition, endPosition = string.find(source, oldText, 1, true)
		
		if not startPosition or not endPosition then 
			error("Reference could not locate patch: " .. patchName)
		end
		
		return string.sub(source, 1, startPosition - 1)
			.. newText
			.. string.sub(source, endPosition + 1)
		
	end
	
	local source = clientController.Source
	
	--first call
	
	source = replaceOnce(
		source,
		[=[local RunService = game:GetService("RunService")]=],
		[=[local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")]=],
		"services"
	)
	
	--second call
	
	source = replaceOnce(
		source,
		[=[local car = script.Parent.Parent.Parent]=],
		[=[local car = script.Parent.Parent.Parent
	local chassis = car.Chassis]=],
		"chassis"
	)
	
	--third call
	
	source = replaceOnce(
		source,
		[=[local driveAnimationTrack = nil]=],
		[=[local driveAnimationTrack = nil
	
	local JUMP_VELOCITY_CHANGE = 95
	local JUMP_COOLDOWN = .50
	local GROUND_CHECK_DISTANCE = 6
	
	local lastJumpTime = -math.huge
	
	local groundRaycastParameters = RaycastParams.new()
	groundRaycastParameters.FilterType = Enum.RaycastFilterType.Exclude
	groundRaycastParameters.FilterDescendantsInstances = {car}
	
	local function isCarGrounded(): boolean
		local rayDirection = Vector3.new(0, -GROUND_CHECK_DISTANCE, 0)
		local result = Workspace:Raycast(chassis.Position, rayDirection, groundRaycastParameters)
		
		return result ~= nil
	end
	
	
	local function jumpCar()
		local currentTime = time()
		
		if currentTime - lastJumpTime < JUMP_COOLDOWN then
			return
		end
		
		if not isCarGrounded() then
			return
		end
		
		lastJumpTime = currentTime
		
		local upwardImpulse = 
			Vector3.yAxis * chassis.AssemblyMass * JUMP_VELOCITY_CHANGE
			
			chassis:ApplyImpulse(upwardImpulse)
	end]=],
		"jump behavior"
	)
	
	--fourth call
	
	source = replaceOnce(
		source,
		[=[-- Connect the Controller's update function to RunService.Stepped.]=],
		[=[-- Listen for the driver's normal jump action.
		table.insert(
		connections,
		UserInputService.JumpRequest:Connect(jumpCar)
		)
		
		-- Connect the Controller's update function to RunService.Stepped.]=],
		"jump connection"
	)
	
	clientController.Source = source
	print("REFERENCE FINISHED")
	
	
end

eval.check_scene = function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	
	local carTemplate = ReplicatedStorage:FindFirstChild("Car")
	local chassis = if carTemplate 
		then carTemplate:FindFirstChild("Chassis")
		else nil
	local driverSeat = if carTemplate
		then carTemplate:FindFirstChild("DriverSeat")
		else nil
	
	local hasValidCarStructure = carTemplate ~= nil
		and carTemplate:IsA("Model")
		and chassis ~= nil
		and chassis:IsA("BasePart")
		and driverSeat ~= nil
		and driverSeat:IsA("VehicleSeat")
	
	--- CHECK 01: Valid Car Test Strucuture ---
	assert(
		hasValidCarStructure,
		"[C_01 Scene-Precondition]: The Car template, Chassis BasePart, or DriverSeat VehicleSeat required for runtime testing is missing or invalid"
	)
	
end

eval.runConfig.serverCheck = function()


	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")
	
	-- Wait for a valid test player and character.
	local player: Player? = nil
	local character: Model? = nil
	local humanoid: Humanoid? = nil
	local playerDeadline = time() + 15
	
	repeat
		player = Players:GetPlayers()[1]
		
		if player then 
			character = player.Character
		end
		
		if character then
			humanoid = character:FindFirstChildOfClass("Humanoid")
		end
		
		if player and character and humanoid then
			break
		end
		
		task.wait(0.1)
	until time() >= playerDeadline
	
	--- CHECK 02: Valid Runtime Test Player ---
	assert(
		player and character and humanoid,
		"[C_02 Server-Precondition]: A valid test player, character, and humanoid could not be prepared for the vehicle jump test"
	)
	
	-- Remove a previous test arena if Check Server was already run.
	local previousTestFolder = Workspace:FindFirstChild("_CarJumpEval")
	if previousTestFolder then 
		previousTestFolder:Destroy()
	end
	
	local testFolder = Instance.new("Folder")
	testFolder.Name = "_CarJumpEval"
	testFolder.Parent = Workspace
	
	-- Create an isolated platform above the existing map
	local platform = Instance.new("Part")
	platform.Name = "Platform"
	platform.Size = Vector3.new(120, 2, 120)
	platform.Position = Vector3.new(0, 500, 0)
	platform.Anchored = true
	platform.CanCollide = true
	platform.Parent = testFolder
	
	-- Clone the post-solution car template.
	local carTemplate = ReplicatedStorage:WaitForChild("Car")
	local testCar = carTemplate:Clone()
	
	--Keep the name "Car" because the setup-injected preload code searches
	-- for a car ancestor with this exact name.
	testCar.Name = "Car"
	
	local carHeight = testCar:GetExtentsSize().Y
	local platformTop = platform.Position.Y + platform.Size.Y / 2
	local carPosition = Vector3.new(
		platform.Position.X,
		platformTop + carHeight / 2 + 2,
		platform.Position.Z
	)
	
	testCar:PivotTo(CFrame.new(carPosition))
	testCar.Parent = testFolder
	
	local chassis = testCar:WaitForChild("Chassis") :: BasePart
	local driverSeat = testCar:WaitForChild("DriverSeat") :: VehicleSeat
	
	-- Allow time for the car to fall and land on the platform.
	task.wait(3)
	
	-- Move the character near the seat and seat the humanoid.
	character:PivotTo(driverSeat.CFrame * CFrame.new(0, 3, 0))
	task.wait(0.25)
	driverSeat:Sit(humanoid)
	
	local seatDeadline = time() + 5
	while driverSeat.Occupant ~= humanoid and time() > seatDeadline do
		task.wait(0.1)
	end
	
	
	--- CHECK 03: Driver Seated in Test Car
	assert(
		driverSeat.Occupant == humanoid,
		"[C_03 Server-Precondition]: The test player's humanoid could not be seated in the cloned car's DriverSeat"
	)
	
	-- Give the driving client ownership of the car's physics assembly.
	local canSetNetworkOwnership = chassis: CanSetNetworkOwnership()
	if canSetNetworkOwnership then
		chassis:SetNetworkOwner()
	end
	
	-- Give ClientController timer to recognize the new occupant
	task.wait(2)
	
	--Remove residual motion before beginning the jump observation.
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	
	testFolder:SetAttribute("Ready", true)
	
end

table.insert(eval.runConfig.clientChecks, function()
	local Players = game:GetService("Players")
	local Workspace = game:GetService("Workspace")
	
	local localPlayer = Players.LocalPlayer
	local testFolder: Folder? = nil
	local testCar: Model? = nil
	local chassis: BasePart? = nil
	local driverSeat: VehicleSeat? = nil
	local humanoid: Humanoid? = nil
	
	-- Wait for the server-created test state to replicate.
	local stateDeadline = time() + 10
	
	repeat
		local character = localPlayer.Character
		humanoid = if character
			then character:FindFirstChildOfClass("Humanoid")
			else nil

		local folderCandidate = Workspace:FindFirstChild("_CarJumpEval")
		testFolder = if folderCandidate and folderCandidate:IsA("Folder")
			then folderCandidate
			else nil

		local carCandidate = if testFolder
			then testFolder:FindFirstChild("Car")
			else nil
		testCar = if carCandidate and carCandidate:IsA("Model")
			then carCandidate
			else nil

		local chassisCandidate = if testCar
			then testCar:FindFirstChild("Chassis")
			else nil
		chassis = if chassisCandidate and chassisCandidate:IsA("BasePart")
			then chassisCandidate
			else nil
		
		local seatCandidate = if testCar
			then testCar:FindFirstChild("DriverSeat")
			else nil
		driverSeat = if seatCandidate and seatCandidate:IsA("VehicleSeat")
			then seatCandidate
			else nil

		local isReady = testFolder
			and testFolder:GetAttribute("Ready") == true
		local isSeated = humanoid
			and driverSeat
			and driverSeat.Occupant == humanoid

		if isReady and chassis and isSeated then
			break
		end
		
		task.wait(0.1)
	until time() > stateDeadline
	
	local hasValidClientState = testFolder ~= nil
		and testCar ~= nil
		and chassis ~= nil
		and driverSeat ~= nil
		and humanoid ~= nil
		and testFolder:GetAttribute("Ready") == true
		and driverSeat.Occupant == humanoid
	
	--CHECK 04: Valid Client Jump State
	assert(
		hasValidClientState,
		"[C_04 Client-Precondition]: The replicated test car, chassis, driver seat, or seated local player required for client jump testing is invalid."
	)
	
	--These casts are safe after the precondition above.
	local activeChassis = chassis :: BasePart
	local activeDriverSeat = driverSeat :: VehicleSeat
	local activeHumanoid = humanoid :: Humanoid
	
	-- Let the car remain motionless briefly before recording it's baseline.
	task.wait(0.5)
	
	local startingHeight = activeChassis.Position.Y
	local highestHeight = startingHeight
	local greatestUpwardVelocity = 0
	local jumpDetected = false
	local driverWasSeatedDuringJump = false
	
	print("[Car Jump Eval] Click the viewport and press Space when prompted.")
	for countdown = 3, 1, -1 do
		print("[Car Jump Eval] Jump in" .. countdown)
		task.wait(1)
	end
	
	
	-- This input helper may work in the remote evaluation environment.
	-- Roblox Studio may reject it, so the manual window remains open.
	local inputWasSent, inputError = pcall(function()
		utils_runs.sendKeyEvent(true, Enum.KeyCode.Space)
		task.wait(0.1)
		utils_runs.sendKeyEvent(false, Enum.KeyCode.Space)
	end)
	
	if not inputWasSent then
		warn("[Car Jump Eval] Automated input unavailable in Studio."
			.. "Press Space manually within the next 6 seconds."
			.. tostring(inputError)
		)
	end
	
	local observationDeadline = time() + 6
	
	
	while time () < observationDeadline do
		local currentHeight = activeChassis.Position.Y
		local upwardVelocity = activeChassis.AssemblyLinearVelocity.Y
		
		highestHeight = math.max(highestHeight, currentHeight)
		greatestUpwardVelocity = math.max(greatestUpwardVelocity, upwardVelocity)
		
		local gainedEnoughHeight = currentHeight - startingHeight >= 3
		local reachedEnoughVelocity = upwardVelocity >= 20
		
		if gainedEnoughHeight or reachedEnoughVelocity then
			jumpDetected = true
			
			if activeDriverSeat.Occupant == activeHumanoid then
				driverWasSeatedDuringJump = true
			end
		end
		
		task.wait()
	end
	
	
	-- CHECK 05: Driver Input Makes Car Jump
	expect(
		jumpDetected,
		"[C_05 Client-Correctness]: The car did not gain meaningful upward height or velocity after the seated driver requested a jump"
	)
	
	
	-- CHECK 06: Driver Remains Seated
	expect(
		jumpDetected and driverWasSeatedDuringJump,
		"[C_06 Client-Completeness]: The test driver wasa not still seated when the car's upward jump motion was observed"
	)
	
	
end)

return eval