-- Read-only check that the running session is this repo's build.
-- lune run scripts/verify/doctor.luau

local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local port = tonumber(process.env.VERIFY_PORT) or 8791
local response = net.request({
	url = string.format("http://127.0.0.1:%d/health", port),
	method = "GET",
})
if response.statusCode ~= 200 then
	error("health returned " .. tostring(response.statusCode))
end
local health = serde.decode("json", response.body)
local sha = process.exec("git", { "rev-parse", "HEAD" })
local head = if sha.ok then string.gsub(sha.stdout, "%s+$", "") else ""
if health.ok ~= true then
	error("session is not ready")
end
if health.sha ~= head then
	error(string.format("session sha %s is not HEAD %s", tostring(health.sha), head))
end
local sawState = false
local sawPlan = false
for _, name in health.remotes do
	if name == "State" then
		sawState = true
	end
	if name == "SetSchedule" then
		sawPlan = true
	end
end
if not sawState or not sawPlan then
	error("SparkRemotes is missing State or SetSchedule")
end
if health.phase ~= "DayAhead" and health.phase ~= "RealTime" then
	error("unexpected phase " .. tostring(health.phase))
end
print(string.format("doctor ok sha=%s phase=%s", head, tostring(health.phase)))
