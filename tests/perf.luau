--!strict
-- Print the plant instance budget. Run with: lune run tests/perf.luau

local bench = require("./plant-count")
local built = bench.count()
local classes = built.classes
local names = {}
for className in classes do
	table.insert(names, className)
end
table.sort(names)
print(string.format("parts %d", built.parts))
print(string.format("instances %d", built.instances))
for _, className in names do
	print(string.format("%s %d", className, classes[className]))
end
