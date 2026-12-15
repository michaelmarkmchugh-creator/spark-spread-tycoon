-- Run the tutorial journey against the session launch.luau is serving.
-- lune run scripts/verify/drive.luau

local net = require("@lune/net")
local process = require("@lune/process")

local port = tonumber(process.env.VERIFY_PORT) or 8791
local response = net.request({
	url = string.format("http://127.0.0.1:%d/drive/tutorial", port),
	method = "POST",
	body = "{}",
})
print(response.body)
if response.statusCode ~= 200 then
	error("tutorial journey failed with HTTP " .. tostring(response.statusCode))
end
print("drive ok evidence=verify-evidence/tutorial-journey.json")
