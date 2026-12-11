--!strict
-- Profile merge and the session lock. DataStore calls stay in Persistence.
-- A lock held by another server for under 90 seconds blocks this save.

local ProfileRecord = {}

export type Lock = {
	jobId: string,
	at: number,
}

function ProfileRecord.locked(old: any, jobId: string, now: number): boolean
	if typeof(old) ~= "table" or typeof(old.sessionLock) ~= "table" then
		return false
	end
	local lock = old.sessionLock
	if lock.jobId == jobId then
		return false
	end
	if typeof(lock.at) ~= "number" then
		return false
	end
	return now - lock.at < 90
end

function ProfileRecord.utcDay(now: number): string
	return os.date("!%Y%m%d", now)
end

local function readNumber(value: any): number?
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

function ProfileRecord.readAchievements(value: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if typeof(value) ~= "table" then
		return set
	end
	for _, id in value do
		if typeof(id) == "string" and id ~= "" then
			set[id] = true
		end
	end
	return set
end

function ProfileRecord.achievementList(set: { [string]: boolean }): { string }
	local list = {}
	for id, on in set do
		if on then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

-- Returns nil when another live session holds the lock. Otherwise the merged record.
function ProfileRecord.merge(old: any, incoming: any, jobId: string, now: number): any?
	if ProfileRecord.locked(old, jobId, now) then
		return nil
	end
	local merged = {
		bestProfit = nil :: number?,
		tutorialSeen = false,
		roundsCompleted = 0,
		displayName = "",
		lateStartHours = 0,
		xp = 0,
		lifetimeEarnings = 0,
		daysPlayed = 0,
		bestCaptureRate = 0,
		tripsAvoided = 0,
		achievements = {} :: { string },
		forecastTease = "",
		hintsSeen = {} :: { string },
		sessionLock = { jobId = jobId, at = now },
	}
	if typeof(old) == "table" then
		local oldBest = readNumber(old.bestProfit)
		if oldBest and oldBest > 0 then
			merged.bestProfit = oldBest
		end
		merged.tutorialSeen = old.tutorialSeen == true
		local rounds = readNumber(old.roundsCompleted)
		if rounds and rounds > 0 then
			merged.roundsCompleted = math.floor(rounds)
		end
		if typeof(old.displayName) == "string" then
			merged.displayName = old.displayName
		end
		local late = readNumber(old.lateStartHours)
		if late and late > 0 then
			merged.lateStartHours = math.floor(late)
		end
		local xp = readNumber(old.xp)
		if xp and xp > 0 then
			merged.xp = xp
		end
		local life = readNumber(old.lifetimeEarnings)
		if life and life > 0 then
			merged.lifetimeEarnings = life
		end
		local days = readNumber(old.daysPlayed)
		if days and days > 0 then
			merged.daysPlayed = math.floor(days)
		end
		local capture = readNumber(old.bestCaptureRate)
		if capture and capture > 0 then
			merged.bestCaptureRate = capture
		end
		local avoided = readNumber(old.tripsAvoided)
		if avoided and avoided > 0 then
			merged.tripsAvoided = math.floor(avoided)
		end
		merged.achievements = ProfileRecord.achievementList(ProfileRecord.readAchievements(old.achievements))
		merged.hintsSeen = ProfileRecord.achievementList(ProfileRecord.readAchievements(old.hintsSeen))
		if typeof(old.forecastTease) == "string" then
			merged.forecastTease = old.forecastTease
		end
	end
	if typeof(incoming) ~= "table" then
		return merged
	end
	if incoming.resetTutorial == true then
		merged.tutorialSeen = false
	elseif incoming.tutorialSeen == true then
		merged.tutorialSeen = true
	end
	local best = readNumber(incoming.bestProfit)
	if best and best > 0 and (merged.bestProfit == nil or best > merged.bestProfit) then
		merged.bestProfit = best
	end
	local roundsIn = readNumber(incoming.roundsCompleted)
	if roundsIn and roundsIn > merged.roundsCompleted then
		merged.roundsCompleted = math.floor(roundsIn)
	end
	if typeof(incoming.displayName) == "string" and incoming.displayName ~= "" then
		merged.displayName = incoming.displayName
	end
	local lateIn = readNumber(incoming.lateStartHours)
	if lateIn then
		merged.lateStartHours = math.max(0, math.floor(lateIn))
	end
	local xpIn = readNumber(incoming.xp)
	if xpIn and xpIn > merged.xp then
		merged.xp = xpIn
	end
	local lifeIn = readNumber(incoming.lifetimeEarnings)
	if lifeIn and lifeIn > merged.lifetimeEarnings then
		merged.lifetimeEarnings = lifeIn
	end
	local daysIn = readNumber(incoming.daysPlayed)
	if daysIn and daysIn > merged.daysPlayed then
		merged.daysPlayed = math.floor(daysIn)
	end
	local captureIn = readNumber(incoming.bestCaptureRate)
	if captureIn and captureIn > merged.bestCaptureRate then
		merged.bestCaptureRate = captureIn
	end
	local avoidedIn = readNumber(incoming.tripsAvoided)
	if avoidedIn and avoidedIn > merged.tripsAvoided then
		merged.tripsAvoided = math.floor(avoidedIn)
	end
	local combined = ProfileRecord.readAchievements(merged.achievements)
	for id, on in ProfileRecord.readAchievements(incoming.achievements) do
		if on then
			combined[id] = true
		end
	end
	merged.achievements = ProfileRecord.achievementList(combined)
	local seen = ProfileRecord.readAchievements(merged.hintsSeen)
	for id, on in ProfileRecord.readAchievements(incoming.hintsSeen) do
		if on then
			seen[id] = true
		end
	end
	if incoming.resetTutorial == true then
		seen.walkthroughOffer = nil
	end
	merged.hintsSeen = ProfileRecord.achievementList(seen)
	if typeof(incoming.forecastTease) == "string" then
		merged.forecastTease = incoming.forecastTease
	end
	return merged
end

return ProfileRecord
