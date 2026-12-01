local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local PlaceIds = require(RS:WaitForChild("PlaceIds"))
local remote = RS:WaitForChild("LobbyRemote")

local TICK = 0.25
local COUNTDOWN = 20
local FULL_COUNTDOWN = 3
local MAX_SIZE = 4

local pads = {}
for _, pad in workspace:WaitForChild("QueuePads"):GetChildren() do
	if pad:IsA("BasePart") then
		pads[pad] = { members = {}, host = nil, size = nil, timer = COUNTDOWN, launching = false }
	end
end

local function insidePad(pad, player)
	if player:GetAttribute("Launching") then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return false end
	local rel = pad.CFrame:PointToObjectSpace(root.Position)
	return math.abs(rel.X) <= pad.Size.X / 2 + 1 and math.abs(rel.Z) <= pad.Size.Z / 2 + 1 and rel.Y > -2 and rel.Y < 10
end

local function pushOut(pad, player)
	player:SetAttribute("AllowExit", os.clock())
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		player:SetAttribute("LastUnboard", os.clock())
		if hum then

			local seat = hum.SeatPart
			if seat then
				for _, w in seat:GetChildren() do
					if w:IsA("Weld") and w.Name == "SeatWeld" then w:Destroy() end
				end
			end
			hum.Sit = false
		end
		task.spawn(function()
			for _ = 1, 10 do
				if not hum or not hum.SeatPart then break end
				task.wait()
			end
			if char.Parent and not (hum and hum.SeatPart) then
				local back = pad.CFrame:PointToWorldSpace(Vector3.new(0, 0, -(pad.Size.Z / 2 + 20)))
				char:PivotTo(CFrame.lookAt(Vector3.new(back.X, 3, back.Z), Vector3.new(back.X, 3, back.Z) + (Vector3.new(back.X, 0, back.Z) - Vector3.new(pad.Position.X, 0, pad.Position.Z))))
				local r = char:FindFirstChild("HumanoidRootPart")
				if r then r.AssemblyLinearVelocity = Vector3.zero end
			end
		end)
	end
end

local function setStatus(pad, title, status)
	local info = pad:FindFirstChild("Info")
	if not info then return end
	local t = info:FindFirstChild("Title", true)
	local s = info:FindFirstChild("Status", true)
	if title and t then t.Text = title end
	if status and s then s.Text = status end
end

local function reset(state)
	for _, p in state.members do
		if p.Parent == Players then remote:FireClient(p, "PartyClosed") end
	end
	state.members = {}
	state.host = nil
	state.size = nil
	state.friendsOnly = false
	state.timer = COUNTDOWN
end

local function sendUI(pad, state)
	for _, p in state.members do
		local list = {}
		for _, m in state.members do
			table.insert(list, { id = m.UserId, name = m.DisplayName, host = m == state.host })
		end
		remote:FireClient(p, "PartyUI", {
			pad = pad,
			truck = pad.Name:gsub("PartyPad", "EVAC-0"),
			isHost = p == state.host,
			count = #state.members,
			size = state.size,
			timer = state.size and math.max(0, math.ceil(state.timer)) or nil,
			members = list,
			friendsOnly = state.friendsOnly == true,
		})
	end
end


local CONVOY_GAP = 3.5
local nextDepart = 0

local function launch(pad, state)
	state.launching = true
	local nowT = workspace:GetServerTimeNow()
	local wait = math.max(0, nextDepart - nowT)
	local driveAt = nowT + 0.8 + wait
	nextDepart = driveAt + CONVOY_GAP
	local group = table.clone(state.members)
	local size = state.size or #group
	for _, p in group do
		p:SetAttribute("Launching", true)
		remote:FireClient(p, "PartyClosed")
		remote:FireClient(p, "Launch", size == 1 and "Solo" or "Squad", wait)
	end
	setStatus(pad, "PARTY", "LEAVING...")
	local departing = game:GetService("ServerStorage"):FindFirstChild("TruckDeparting")
	if departing then task.delay(wait, function() departing:Fire(pad.Name) end) end

	local truck = workspace.LobbyTrucks:FindFirstChild((pad.Name:gsub("PartyPad", "EvacTruck")))
	if truck then
		truck:SetAttribute("Away", true)
		task.delay(16 + wait, function() truck:SetAttribute("Away", nil) end)
	end
	local fx = game:GetService("ReplicatedStorage"):FindFirstChild("LobbyFX")
	if fx then fx:FireAllClients("TruckDrive", pad.Name, driveAt) end
	task.wait(6.5 + wait)

	for i = #group, 1, -1 do
		if group[i].Parent ~= Players then table.remove(group, i) end
	end
	local ok, err = false, "empty group"
	if #group > 0 then
		ok, err = pcall(function()


			local opts = Instance.new("TeleportOptions")
			local party = {}
			for _, p in group do table.insert(party, p.UserId) end
			opts:SetTeleportData({ fromLobby = true, mode = size == 1 and "Solo" or "Squad", party = party, size = size })
			TeleportService:TeleportAsync(PlaceIds.Classic, group, opts)
		end)
	end
	if not ok then
		warn("[Lobby] teleport failed:", err)
		for _, p in group do
			p:SetAttribute("Launching", nil)
			remote:FireClient(p, "Failed", "Couldn't start the run. Try again!")
		end
	end
	state.members = {}
	state.host = nil
	state.size = nil
	state.friendsOnly = false
	state.timer = COUNTDOWN
	task.delay(3, function() state.launching = false end)
end

local friendCache = {}
local function isFriend(host, p)
	local key = host.UserId .. ":" .. p.UserId
	local v = friendCache[key]
	if v == nil then
		friendCache[key] = "pending"
		task.spawn(function()
			local ok, res = pcall(function() return p:IsFriendsWith(host.UserId) end)
			friendCache[key] = ok and res or false
		end)
		return nil
	elseif v == "pending" then
		return nil
	end
	return v
end

local function findState(player)
	for pad, state in pads do
		if table.find(state.members, player) then return pad, state end
	end
end

remote.OnServerEvent:Connect(function(player, action, arg)
	local pad, state = findState(player)
	if not pad or state.launching then return end
	if action == "SetSize" and player == state.host and typeof(arg) == "number" then
		local n = math.clamp(math.floor(arg), 1, MAX_SIZE)
		if n < #state.members then n = #state.members end
		state.size = n
		state.timer = COUNTDOWN
	elseif action == "FriendsOnly" and player == state.host then
		state.friendsOnly = not state.friendsOnly
		if state.friendsOnly then
			for i = #state.members, 1, -1 do
				local m = state.members[i]
				if m ~= state.host and isFriend(state.host, m) == false then
					table.remove(state.members, i)
					remote:FireClient(m, "PartyClosed")
					remote:FireClient(m, "Failed", "This party is now FRIENDS ONLY.")
					pushOut(pad, m)
				end
			end
		end
	elseif action == "StartNow" and player == state.host and state.size then
		state.timer = 0
	elseif action == "Leave" then
		local i = table.find(state.members, player)
		if i then table.remove(state.members, i) end
		remote:FireClient(player, "PartyClosed")
		pushOut(pad, player)
	end
end)

TeleportService.TeleportInitFailed:Connect(function(player, result, msg)
	warn("[Lobby] TeleportInitFailed", player.Name, result, msg)
	player:SetAttribute("Launching", nil)
	remote:FireClient(player, "Failed", "Teleport failed (" .. tostring(result) .. "). Step in again!")
end)

Players.PlayerRemoving:Connect(function(player)
	for _, state in pads do
		local i = table.find(state.members, player)
		if i then table.remove(state.members, i) end
	end
end)

while true do
	task.wait(TICK)
	for pad, state in pads do
		if state.launching then continue end

		for i = #state.members, 1, -1 do
			local p = state.members[i]
			if p.Parent ~= Players or not insidePad(pad, p) then
				table.remove(state.members, i)
				if p.Parent == Players then remote:FireClient(p, "PartyClosed") end
			end
		end
		if #state.members == 0 then
			if state.host or state.size then reset(state) end
		elseif not table.find(state.members, state.host) then
			state.host = state.members[1] 
		end

		for _, p in Players:GetPlayers() do
			if table.find(state.members, p) or findState(p) or not insidePad(pad, p) then continue end
			if #state.members == 0 then
				table.insert(state.members, p)
				state.host = p
				state.size = nil
			elseif state.size and #state.members < state.size then
				if state.friendsOnly then
					local f = isFriend(state.host, p)
					if f == true then
						table.insert(state.members, p)
					elseif f == false then
						remote:FireClient(p, "Failed", "This party is FRIENDS ONLY.")
						pushOut(pad, p)
					end
				else
					table.insert(state.members, p)
				end
			else
				pushOut(pad, p)
			end
		end

		local n = #state.members
		if n == 0 then
			setStatus(pad, "EVAC TRUCK · PARTY", "WALK INTO THE YELLOW BOX TO BOARD")
		elseif not state.size then
			setStatus(pad, string.upper(state.host.DisplayName) .. "'S PARTY", "HOST IS CHOOSING SIZE...")
		else
			if n >= state.size then state.timer = math.min(state.timer, FULL_COUNTDOWN) end
			state.timer -= TICK
			local secs = math.max(0, math.ceil(state.timer))
			setStatus(pad, string.upper(state.host.DisplayName) .. "'S PARTY" .. (state.friendsOnly and " · FRIENDS ONLY" or ""), ("%d/%d · LEAVING IN %d"):format(n, state.size, secs))
			if state.timer <= 0 then task.spawn(launch, pad, state) end
		end
		if n > 0 and not state.launching then sendUI(pad, state) end
	end
end
