--!strict
-- Faceplate preferences. Reduced motion stops the profit roll-up and the
-- flow-dot speedup. Colorblind adds a shape so status is not color alone.

local Settings = {
	reducedMotion = false,
	colorblind = false,
}

function Settings.flowPace(outputMW: number, reduced: boolean): number
	if reduced then
		return 0.15
	end
	local fraction = 0
	if outputMW == outputMW then
		fraction = math.clamp(outputMW / 300, 0, 1)
	end
	return 0.15 + fraction * 1.4
end

function Settings.shownProfit(shown: number, target: number, dt: number, reduced: boolean): number
	if reduced or dt ~= dt then
		return target
	end
	return shown + (target - shown) * math.clamp(dt * 5, 0, 1)
end

function Settings.statusWord(title: string, colorblind: boolean): string
	if not colorblind then
		return title
	end
	local mark = "●"
	if title == "STANDBY" then
		mark = "○"
	elseif title == "DERATED" then
		mark = "▲"
	elseif title == "OFF" then
		mark = "–"
	elseif title == "TRIPPED" then
		mark = "✕"
	elseif title == "RESTARTING" then
		mark = "↻"
	end
	return title .. "  " .. mark
end

return Settings
