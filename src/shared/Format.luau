--!strict
-- Display helpers shared by the server ticker and the client HMI.

local Format = {}

function Format.round(value: number, places: number): number
	local scale = 10 ^ places
	return math.floor(value * scale + 0.5) / scale
end

function Format.grouped(value: number): string
	local negative = value < 0
	local whole = math.floor(math.abs(value) + 0.5)
	local digits = tostring(whole)
	local parts = {}
	while #digits > 3 do
		table.insert(parts, 1, string.sub(digits, -3))
		digits = string.sub(digits, 1, -4)
	end
	table.insert(parts, 1, digits)
	local text = table.concat(parts, ",")
	if negative then
		return "-" .. text
	end
	return text
end

function Format.money(value: number): string
	local negative = value < 0
	local body = "$" .. Format.grouped(math.abs(value))
	if negative then
		return "-" .. body
	end
	return body
end

-- Shown beside an alarm action. Zero is free. A positive number is what that choice costs.
function Format.repairCost(cost: number): string
	if typeof(cost) ~= "number" or cost ~= cost or cost <= 0 then
		return "FREE"
	end
	return Format.money(cost)
end

-- In-game dollar effect of an alarm choice. Not Robux.
-- Zero (or noise) is FREE. Losses are amber in the HMI, gains are green.
function Format.impact(dollars: number): string
	if typeof(dollars) ~= "number" or dollars ~= dollars or math.abs(dollars) < 500 then
		return "FREE"
	end
	local sign = if dollars < 0 then "-" else "+"
	local absDollars = math.abs(dollars)
	local body = if absDollars >= 10000
		then string.format("$%dk", math.floor(absDollars / 1000 + 0.5))
		else Format.money(absDollars)
	return sign .. body .. " est."
end

function Format.deltaMoney(value: number): string
	if value >= 0 then
		return "+" .. Format.money(value)
	end
	return Format.money(value)
end

function Format.price(value: number): string
	return string.format("$%.2f", value)
end

function Format.mw(value: number): string
	return string.format("%.0f MW", value)
end

function Format.clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds + 0.5))
	local minutes = math.floor(whole / 60)
	local remain = whole % 60
	return string.format("%d:%02d", minutes, remain)
end

-- Hour 1 is midnight–1am (hour-ending 01). Labels stay in plain clock time.
function Format.hourName(hourIndex: number): string
	local hour = (hourIndex - 1) % 24
	local suffix = if hour < 12 then "am" else "pm"
	local hour12 = hour % 12
	if hour12 == 0 then
		hour12 = 12
	end
	return string.format("%d%s", hour12, suffix)
end

return Format
