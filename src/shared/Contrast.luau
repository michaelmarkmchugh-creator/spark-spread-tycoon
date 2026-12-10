--!strict
-- Contrast for the status bar. The word is large. The subline is 14 px,
-- so every pair has to clear 4.5:1, the normal-text bar.

local Contrast = {}

Contrast.MinimumRatio = 4.5
Contrast.MinimumTapPx = 44
Contrast.MinimumBodyPx = 13

local function channel(value: number): number
	local unit = math.clamp(value, 0, 1)
	if unit <= 0.04045 then
		return unit / 12.92
	end
	return ((unit + 0.055) / 1.055) ^ 2.4
end

function Contrast.luminance(red: number, green: number, blue: number): number
	return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
end

function Contrast.ratio(foreground: { number }, background: { number }): number
	local front = Contrast.luminance(foreground[1], foreground[2], foreground[3])
	local back = Contrast.luminance(background[1], background[2], background[3])
	local lighter = math.max(front, back)
	local darker = math.min(front, back)
	return (lighter + 0.05) / (darker + 0.05)
end

function Contrast.passes(foreground: { number }, background: { number }): boolean
	return Contrast.ratio(foreground, background) + 1e-6 >= Contrast.MinimumRatio
end

function Contrast.tap(width: number, height: number): boolean
	return width + 1e-6 >= Contrast.MinimumTapPx and height + 1e-6 >= Contrast.MinimumTapPx
end

-- RGB in 0..1, matching the faceplate status fills.
function Contrast.statusPairs(): { { name: string, ink: { number }, fill: { number } } }
	local white = { 1, 1, 1 }
	local ink = { 23 / 255, 20 / 255, 10 / 255 }
	return {
		{ name = "Standby", ink = white, fill = { 43 / 255, 62 / 255, 90 / 255 } },
		{ name = "Running", ink = white, fill = { 29 / 255, 107 / 255, 67 / 255 } },
		{ name = "Derated", ink = ink, fill = { 232 / 255, 184 / 255, 46 / 255 } },
		{ name = "Off", ink = white, fill = { 32 / 255, 36 / 255, 42 / 255 } },
		{ name = "Tripped", ink = white, fill = { 92 / 255, 18 / 255, 24 / 255 } },
		{ name = "Restarting", ink = white, fill = { 92 / 255, 18 / 255, 24 / 255 } },
	}
end

return Contrast
