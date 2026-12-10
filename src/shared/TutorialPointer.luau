--!strict
-- Where the tutorial bubble sits relative to a target rectangle.
-- The hole is the bright, clickable gap. The bubble stays outside that hole.

local TutorialPointer = {}

export type Placement = {
	holeX: number,
	holeY: number,
	holeW: number,
	holeH: number,
	bubbleX: number,
	bubbleY: number,
	bubbleW: number,
	bubbleH: number,
	side: string,
}

function TutorialPointer.place(
	viewW: number,
	viewH: number,
	x: number,
	y: number,
	w: number,
	h: number,
	bubbleW: number,
	bubbleH: number
): Placement
	local pad = 8
	local gap = 16
	local holeX = math.max(0, x - pad)
	local holeY = math.max(0, y - pad)
	local holeW = math.min(viewW - holeX, w + pad * 2)
	local holeH = math.min(viewH - holeY, h + pad * 2)
	local maxX = math.max(8, viewW - bubbleW - 8)
	local bubbleX = math.clamp(x + w * 0.5 - bubbleW * 0.5, 8, maxX)
	local below = holeY + holeH + gap
	local side = "below"
	local bubbleY = below
	if below + bubbleH > viewH - 8 then
		side = "above"
		bubbleY = holeY - gap - bubbleH
	end
	if bubbleY < 8 then
		bubbleY = math.clamp(y + h * 0.5 - bubbleH * 0.5, 8, math.max(8, viewH - bubbleH - 8))
		if x + w * 0.5 < viewW * 0.5 then
			side = "right"
			bubbleX = math.min(maxX, holeX + holeW + gap)
		else
			side = "left"
			bubbleX = math.max(8, holeX - gap - bubbleW)
		end
	end
	bubbleX = math.clamp(bubbleX, 8, maxX)
	bubbleY = math.clamp(bubbleY, 8, math.max(8, viewH - bubbleH - 8))
	return {
		holeX = holeX,
		holeY = holeY,
		holeW = holeW,
		holeH = holeH,
		bubbleX = bubbleX,
		bubbleY = bubbleY,
		bubbleW = bubbleW,
		bubbleH = bubbleH,
		side = side,
	}
end

function TutorialPointer.overlaps(
	ax: number,
	ay: number,
	aw: number,
	ah: number,
	bx: number,
	by: number,
	bw: number,
	bh: number
): boolean
	return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

return TutorialPointer
