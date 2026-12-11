--!strict
-- Desktop faceplate bounds. The mockup is a framed board, not a full-screen scroll.
-- Design size is 1280 by 720. UIScale shrinks it so the plant stays visible around it.

local FaceLayout = {}

FaceLayout.DesktopMinWidth = 1000
FaceLayout.DesignWidth = 1280
FaceLayout.DesignHeight = 720
FaceLayout.Margin = 48

function FaceLayout.usesDesktop(width: number): boolean
	return typeof(width) == "number" and width >= FaceLayout.DesktopMinWidth
end

function FaceLayout.scale(viewportWidth: number, viewportHeight: number): number
	local width = if typeof(viewportWidth) == "number" then viewportWidth else FaceLayout.DesignWidth
	local height = if typeof(viewportHeight) == "number" then viewportHeight else FaceLayout.DesignHeight
	local fitW = math.max(width - FaceLayout.Margin, 1) / FaceLayout.DesignWidth
	local fitH = math.max(height - FaceLayout.Margin, 1) / FaceLayout.DesignHeight
	return math.clamp(math.min(fitW, fitH), 0.45, 1)
end

function FaceLayout.pixelSize(viewportWidth: number, viewportHeight: number): (number, number)
	local factor = FaceLayout.scale(viewportWidth, viewportHeight)
	return FaceLayout.DesignWidth * factor, FaceLayout.DesignHeight * factor
end

return FaceLayout
