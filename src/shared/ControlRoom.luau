--!strict
-- Where the shift lead can be heard.
-- The control room is a solid shell today. Players stand outside the glass,
-- so there is no interior to enter and speech stays hidden.
-- Set enterable when a walk-in volume exists. contains() is the check.

local ControlRoom = {
	enterable = false,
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
