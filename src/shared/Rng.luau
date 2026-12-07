--!strict
-- Tiny deterministic generator so a market day can be replayed from a seed.
-- No Roblox Random, so the same code runs under tests.

local Rng = {}

export type Generator = () -> number

function Rng.new(seed: number): Generator
	local state = math.floor(math.abs(seed)) % 2147483646
	if state < 1 then
		state = 1
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

return Rng
