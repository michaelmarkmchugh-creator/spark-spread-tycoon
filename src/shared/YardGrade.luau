--!strict
-- Where the yard meets the ground.
-- Equipment feet sit at GRADE. A ground slab is THICKNESS studs deep, so its
-- center has to be below GRADE. A slab centered at Y = 0 sticks up through the plant.

local YardGrade = {}

YardGrade.GRADE = 0
YardGrade.THICKNESS = 20

function YardGrade.baseplateCenterY(thickness: number): number
	return YardGrade.GRADE - thickness / 2
end

function YardGrade.groundTop(centerY: number, thickness: number): number
	return centerY + thickness / 2
end

-- SpawnLocation's Position is its center. The bottom face rests on the grade
-- so the player stands on the ground instead of inside the slab.
function YardGrade.spawnCenterY(height: number): number
	return YardGrade.GRADE + height / 2
end

return YardGrade
