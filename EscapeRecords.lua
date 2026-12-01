local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local VERSION = "v1"
local ordered = {
	Solo = DataStoreService:GetOrderedDataStore("Escape_Solo_" .. VERSION),
	Team = DataStoreService:GetOrderedDataStore("Escape_Team_" .. VERSION),
	Hard = DataStoreService:GetOrderedDataStore("Escape_Hard_" .. VERSION),
}
local teamNames = DataStoreService:GetDataStore("Escape_TeamNames_" .. VERSION)

local M = {}

local function retry(fn)
	for i = 1, 3 do
		local ok, res = pcall(fn)
		if ok then return true, res end
		task.wait(i * 2)
	end
	return false
end


function M.Submit(players, seconds, mode)
	local store = ordered[mode]
	if not store or #players == 0 then return end
	local t = math.max(1, math.floor(seconds))
	if mode == "Solo" then
		local key = tostring(players[1].UserId)
		retry(function()
			store:UpdateAsync(key, function(old)
				if old and old <= t then return nil end
				return t
			end)
		end)
	else
		local ids, names = {}, {}
		for _, p in players do
			table.insert(ids, p.UserId)
			table.insert(names, p.DisplayName)
		end
		table.sort(ids)
		local key = "T" .. table.concat(ids, "_")
		if #key > 49 then key = "R" .. HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 30) end
		local improved = false
		retry(function()
			store:UpdateAsync(key, function(old)
				if old and old <= t then return nil end
				improved = true
				return t
			end)
		end)
		if improved then
			retry(function() teamNames:SetAsync(key, names) end)
		end
	end
end

local nameCache = {}
local function soloName(userId)
	if nameCache[userId] then return nameCache[userId] end
	local ok, n = pcall(function() return game:GetService("Players"):GetNameFromUserIdAsync(userId) end)
	n = ok and n or "Survivor"
	nameCache[userId] = n
	return n
end

local teamCache = {}
local function teamName(key)
	if teamCache[key] then return teamCache[key] end
	local ok, list = pcall(function() return teamNames:GetAsync(key) end)
	local s = (ok and type(list) == "table" and #list > 0) and table.concat(list, ", ") or "Unknown team"
	teamCache[key] = s
	return s
end


function M.Top(mode, count)
	local store = ordered[mode]
	if not store then return {} end
	local ok, pages = retry(function() return store:GetSortedAsync(true, count) end)
	if not ok or not pages then return nil end
	local out = {}
	for _, e in pages:GetCurrentPage() do
		local name = mode == "Solo" and soloName(tonumber(e.key)) or teamName(e.key)
		table.insert(out, { name = name, seconds = e.value })
	end
	return out
end

function M.Format(sec)
	sec = math.floor(sec)
	local h = sec // 3600
	local m = (sec % 3600) // 60
	local s = sec % 60
	if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
	return ("%d:%02d"):format(m, s)
end

return M
