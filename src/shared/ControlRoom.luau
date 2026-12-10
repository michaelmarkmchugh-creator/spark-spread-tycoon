--!strict
-- Where the shift lead can be heard.
-- The shell has a door on the spawn side. Speech shows only while the player
-- is inside this box. Draft: the look is for Mike to compare with the mockups.

local ControlRoom = {
	enterable = true,
}

local CENTER_X = -18
local CENTER_Y = 4.5
local CENTER_Z = -28
local HALF_X = 9
local HALF_Y = 4
local HALF_Z = 7

-- The walk from the yard into the cream door. A display must not sit in this box.
function ControlRoom.approachBox(): { [string]: number }
	return {
		minX = -20.8,
		minY = 0,
		minZ = -20.7,
		maxX = -15.2,
		maxY = 7.2,
		maxZ = -14,
	}
end

-- Flush on the left pier, beside the door. The outer wall face is z = -21.
function ControlRoom.tickerBox(): { [string]: number }
	return {
		cx = -23.6,
		cy = 5.6,
		cz = -20.9,
		sx = 5.2,
		sy = 3.2,
		sz = 0.16,
	}
end

function ControlRoom.intersectsApproach(cx: number, cy: number, cz: number, sx: number, sy: number, sz: number): boolean
	local box = ControlRoom.approachBox()
	local minX = cx - sx / 2
	local maxX = cx + sx / 2
	local minY = cy - sy / 2
	local maxY = cy + sy / 2
	local minZ = cz - sz / 2
	local maxZ = cz + sz / 2
	return minX < box.maxX
		and maxX > box.minX
		and minY < box.maxY
		and maxY > box.minY
		and minZ < box.maxZ
		and maxZ > box.minZ
end

function ControlRoom.contains(position: Vector3): boolean
	if ControlRoom.enterable ~= true then
		return false
	end
	local dx = math.abs(position.X - CENTER_X)
	local dy = math.abs(position.Y - CENTER_Y)
	local dz = math.abs(position.Z - CENTER_Z)
	return dx <= HALF_X and dy <= HALF_Y and dz <= HALF_Z
end

return ControlRoom
