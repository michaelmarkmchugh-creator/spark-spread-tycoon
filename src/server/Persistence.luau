--!strict
-- Player profile + global best-day scores.
-- Every DataStore call is pcall'd. If Studio API access is off, play continues
-- and the in-server board still updates.

local DataStoreService = game:GetService("DataStoreService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ProfileRecord = require(Shared:WaitForChild("ProfileRecord"))

local Persistence = {}

export type Profile = {
	bestProfit: number?,
	tutorialSeen: boolean,
	roundsCompleted: number,
	displayName: string,
	lateStartHours: number,
	xp: number,
	lifetimeEarnings: number,
	daysPlayed: number,
	bestCaptureRate: number,
	tripsAvoided: number,
	achievements: { string },
	forecastTease: string,
	hintsSeen: { string },
	resetTutorial: boolean?,
}

export type ScoreRow = {
	userId: number,
	profit: number,
}

local cachedProfile: GlobalDataStore? = nil
local cachedOrdered: OrderedDataStore? = nil
local announced = false

local function noteFailure(err: any)
	if announced then
		return
	end
	announced = true
	print(
		"[Spark Spread] DataStores are off ("
			.. tostring(err)
			.. "). The leaderboard shows this server only. Enable Studio Access to API Services to save scores."
	)
end

local function keyFor(userId: number): string
	return "u" .. tostring(userId)
end

local function profileStore(): GlobalDataStore?
	if cachedProfile then
		return cachedProfile
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(Config.dataStoreName("PlayerProfile"))
	end)
	if not ok then
		noteFailure(store)
		return nil
	end
	cachedProfile = store
	return store
end

local function orderedStore(): OrderedDataStore?
	if cachedOrdered then
		return cachedOrdered
	end
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.dataStoreName("Leaderboard"))
	end)
	if not ok then
		noteFailure(store)
		return nil
	end
	cachedOrdered = store
	return store
end

local function blank(displayName: string): Profile
	return {
		bestProfit = nil,
		tutorialSeen = false,
		roundsCompleted = 0,
		displayName = displayName,
		lateStartHours = 0,
		xp = 0,
		lifetimeEarnings = 0,
		daysPlayed = 0,
		bestCaptureRate = 0,
		tripsAvoided = 0,
		achievements = {},
		forecastTease = "",
		hintsSeen = {},
	}
end

local function readNumber(value: any): number?
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

function Persistence.load(userId: number, displayName: string): Profile
	local profile = blank(displayName)
	if userId == 0 then
		return profile
	end
	local store = profileStore()
	if not store then
		return profile
	end
	local ok, data = pcall(function()
		return store:GetAsync(keyFor(userId))
	end)
	if not ok then
		noteFailure(data)
		return profile
	end
	if typeof(data) ~= "table" then
		return profile
	end
	local best = readNumber(data.bestProfit)
	if best and best > 0 then
		profile.bestProfit = best
	end
	profile.tutorialSeen = data.tutorialSeen == true
	local rounds = readNumber(data.roundsCompleted)
	if rounds and rounds > 0 then
		profile.roundsCompleted = math.floor(rounds)
	end
	if typeof(data.displayName) == "string" and data.displayName ~= "" then
		profile.displayName = data.displayName
	end
	local late = readNumber(data.lateStartHours)
	if late and late > 0 then
		profile.lateStartHours = math.floor(late)
	end
	local xp = readNumber(data.xp)
	if xp and xp > 0 then
		profile.xp = xp
	end
	local life = readNumber(data.lifetimeEarnings)
	if life and life > 0 then
		profile.lifetimeEarnings = life
	end
	local days = readNumber(data.daysPlayed)
	if days and days > 0 then
		profile.daysPlayed = math.floor(days)
	end
	local capture = readNumber(data.bestCaptureRate)
	if capture and capture > 0 then
		profile.bestCaptureRate = capture
	end
	local avoided = readNumber(data.tripsAvoided)
	if avoided and avoided > 0 then
		profile.tripsAvoided = math.floor(avoided)
	end
	profile.achievements = ProfileRecord.achievementList(ProfileRecord.readAchievements(data.achievements))
	if typeof(data.forecastTease) == "string" then
		profile.forecastTease = data.forecastTease
	end
	profile.hintsSeen = ProfileRecord.achievementList(ProfileRecord.readAchievements(data.hintsSeen))
	return profile
end

function Persistence.save(userId: number, profile: Profile): boolean
	if userId == 0 then
		return false
	end
	local store = profileStore()
	if not store then
		return false
	end
	local jobId = game.JobId
	if jobId == "" then
		jobId = "studio"
	end
	local now = os.time()
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			return store:UpdateAsync(keyFor(userId), function(old)
				return ProfileRecord.merge(old, profile, jobId, now)
			end)
		end)
		if ok then
			return err ~= nil
		end
		noteFailure(err)
		if attempt < 3 then
			task.wait(0.4 * attempt)
		end
	end
	return false
end

local function retryWrite(write: () -> ()): boolean
	for attempt = 1, 3 do
		local ok, err = pcall(write)
		if ok then
			return true
		end
		noteFailure(err)
		if attempt < 3 then
			task.wait(0.4 * attempt)
		end
	end
	return false
end

function Persistence.submitScore(userId: number, profit: number): boolean
	if userId == 0 or profit <= 0 then
		return false
	end
	local store = orderedStore()
	if not store then
		return false
	end
	local stored = math.floor(profit + 0.5)
	if stored <= 0 then
		return false
	end
	return retryWrite(function()
		store:UpdateAsync(keyFor(userId), function(old)
			local previous = if typeof(old) == "number" then old else 0
			if stored <= previous then
				return nil
			end
			return stored
		end)
	end)
end

function Persistence.submitOrdered(storeName: string, userId: number, profit: number): boolean
	if userId == 0 or profit <= 0 or storeName == "" then
		return false
	end
	local okStore, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(storeName)
	end)
	if not okStore or store == nil then
		noteFailure(store)
		return false
	end
	local stored = math.floor(profit + 0.5)
	if stored <= 0 then
		return false
	end
	return retryWrite(function()
		store:UpdateAsync(keyFor(userId), function(old)
			local previous = if typeof(old) == "number" then old else 0
			if stored <= previous then
				return nil
			end
			return stored
		end)
	end)
end

function Persistence.topOrdered(storeName: string): { ScoreRow }?
	local okStore, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(storeName)
	end)
	if not okStore or store == nil then
		noteFailure(store)
		return nil
	end
	local okPages, pages = pcall(function()
		return store:GetSortedAsync(false, 8)
	end)
	if not okPages or pages == nil then
		noteFailure(pages)
		return nil
	end
	local okPage, page = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not okPage or typeof(page) ~= "table" then
		noteFailure(page)
		return nil
	end
	local rows = {}
	for _, entry in page do
		if typeof(entry) == "table" then
			local key = if typeof(entry.key) == "string"
				then entry.key
				elseif typeof(entry.Key) == "string" then entry.Key
				else nil
			local value = if typeof(entry.value) == "number"
				then entry.value
				elseif typeof(entry.Value) == "number" then entry.Value
				else nil
			if key and value then
				local digits = string.match(key, "^u(%-?%d+)$")
				local userId = if digits then tonumber(digits) else nil
				if userId and value > 0 then
					table.insert(rows, { userId = userId, profit = value })
				end
			end
		end
	end
	return rows
end

function Persistence.topScores(): { ScoreRow }?
	local store = orderedStore()
	if not store then
		return nil
	end
	local okPages, pages = pcall(function()
		return store:GetSortedAsync(false, 10)
	end)
	if not okPages or pages == nil then
		noteFailure(pages)
		return nil
	end
	local okPage, page = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not okPage or typeof(page) ~= "table" then
		noteFailure(page)
		return nil
	end
	local rows = {}
	for _, entry in page do
		if typeof(entry) == "table" then
			local key = if typeof(entry.key) == "string"
				then entry.key
				elseif typeof(entry.Key) == "string" then entry.Key
				else nil
			local value = if typeof(entry.value) == "number"
				then entry.value
				elseif typeof(entry.Value) == "number" then entry.Value
				else nil
			if key and value then
				local digits = string.match(key, "^u(%-?%d+)$")
				local userId = if digits then tonumber(digits) else nil
				if userId and value > 0 then
					table.insert(rows, { userId = userId, profit = value })
				end
			end
		end
	end
	return rows
end

return Persistence
