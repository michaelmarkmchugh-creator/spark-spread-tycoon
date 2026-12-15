-- Start a headless session and serve the doctor/drive endpoints.
-- Run from the repo root: lune run scripts/verify/launch.luau

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Runtime = require("./runtime")
local Journey = require("./journey")

local port = tonumber(process.env.VERIFY_PORT) or 8791
if not fs.isDir(".verify") then
	fs.writeDir(".verify")
end

local session = Runtime.boot()
local state = session.latestState()
local remotes = session.remotes()
if state == nil or #remotes < 6 then
	error("session did not reach a day-ahead snapshot")
end

local sha = process.exec("git", { "rev-parse", "HEAD" })
local health = {
	ok = session.clientError == nil and state.phase == "DayAhead",
	phase = state.phase,
	tutorial = state.tutorial,
	hourIndex = state.hourIndex,
	remotes = remotes,
	clientError = session.clientError,
	sha = if sha.ok then string.gsub(sha.stdout, "%s+$", "") else "",
	port = port,
}
fs.writeFile(".verify/ready.json", serde.encode("json", health, true))
print(string.format("verify session ready on 127.0.0.1:%d phase=%s", port, tostring(state.phase)))

net.serve(port, function(request)
	if request.method == "GET" and request.path == "/health" then
		local live = session.latestState()
		health.phase = live and live.phase or health.phase
		health.hourIndex = live and live.hourIndex or health.hourIndex
		health.tutorial = live and live.tutorial or health.tutorial
		return {
			status = 200,
			headers = { ["content-type"] = "application/json" },
			body = serde.encode("json", health),
		}
	end
	if request.method == "POST" and request.path == "/drive/tutorial" then
		local result = Journey.tutorial(session)
		return {
			status = if result.ok then 200 else 500,
			headers = { ["content-type"] = "application/json" },
			body = serde.encode("json", result.evidence),
		}
	end
	if request.method == "POST" and request.path == "/drive/starting" then
		local result = Journey.starting(session)
		return {
			status = if result.ok then 200 else 500,
			headers = { ["content-type"] = "application/json" },
			body = serde.encode("json", result.evidence),
		}
	end
	if request.method == "POST" and request.path == "/shutdown" then
		session.shutdown()
		return { status = 200, headers = {}, body = "stopped" }
	end
	return { status = 404, headers = {}, body = "not found" }
end)
