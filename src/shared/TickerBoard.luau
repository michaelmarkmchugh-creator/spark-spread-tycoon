--!strict
-- Four cells on the control-room sign.
-- H.E. is the hour ending. R.T.P. is the real-time clearing price.
-- Load is output as a percent of the unit's current available capacity.
-- Nil fields are the idle board (dashes). Zero output during the hour is 0%, not a dash.

local Strings = require(script.Parent:WaitForChild("Strings"))

local TickerBoard = {}

export type Board = {
	hourEnding: number?,
	price: number?,
	loadPercent: number?,
	outputMW: number?,
	spiked: boolean,
	summary: boolean,
	announceWord: string?,
	announceSub: string?,
}

local function finite(value: number?): number?
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

function TickerBoard.blank(): Board
	return {
		hourEnding = nil,
		price = nil,
		loadPercent = nil,
		outputMW = nil,
		spiked = false,
		summary = false,
	}
end

-- 0 when the unit is offline or the available capacity is gone. Caps at 100.
function TickerBoard.loadPercent(outputMW: number, capacityMW: number): number
	local output = finite(outputMW)
	local capacity = finite(capacityMW)
	if output == nil or output <= 0 or capacity == nil or capacity <= 0 then
		return 0
	end
	return math.clamp(output / capacity * 100, 0, 100)
end

function TickerBoard.hourText(hourEnding: number?): string
	local hour = finite(hourEnding)
	if hour == nil or hour < 1 then
		return Strings.Ticker.hourBlank
	end
	return string.format(Strings.Ticker.hour, math.clamp(math.floor(hour), 1, 24))
end

function TickerBoard.loadText(loadPercent: number?): string
	local load = finite(loadPercent)
	if load == nil then
		return Strings.Ticker.loadBlank
	end
	local pct = math.clamp(math.floor(load + 0.5), 0, 100)
	return string.format(Strings.Ticker.load, pct)
end

function TickerBoard.priceText(price: number?): string
	local value = finite(price)
	if value == nil then
		return Strings.Ticker.priceBlank
	end
	return string.format(Strings.Ticker.price, value)
end

function TickerBoard.outputText(outputMW: number?): string
	local mw = finite(outputMW)
	if mw == nil then
		return Strings.Ticker.outputBlank
	end
	return string.format(Strings.Ticker.output, math.max(0, mw))
end

function TickerBoard.cells(board: Board): (string, string, string, string)
	if typeof(board.announceWord) == "string" and board.announceWord ~= "" then
		local subline = if typeof(board.announceSub) == "string" then board.announceSub else ""
		return board.announceWord, subline, TickerBoard.priceText(board.price), TickerBoard.outputText(board.outputMW)
	end
	return TickerBoard.hourText(board.hourEnding),
		TickerBoard.loadText(board.loadPercent),
		TickerBoard.priceText(board.price),
		TickerBoard.outputText(board.outputMW)
end

-- Stable while the four cells and the spike/summary flags are unchanged.
function TickerBoard.signature(board: Board): string
	local hourLine, loadLine, priceLine, outputLine = TickerBoard.cells(board)
	return hourLine
		.. "|"
		.. loadLine
		.. "|"
		.. priceLine
		.. "|"
		.. outputLine
		.. "|"
		.. (if board.spiked then "1" else "0")
		.. "|"
		.. (if board.summary then "1" else "0")
end

return TickerBoard
