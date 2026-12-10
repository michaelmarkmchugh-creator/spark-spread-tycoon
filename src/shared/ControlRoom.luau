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
