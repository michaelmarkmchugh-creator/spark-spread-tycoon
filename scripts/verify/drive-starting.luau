-- Cold-start journey. Requires a fresh launch still in day-ahead.
-- lune run scripts/verify/drive-starting.luau

local net = require("@lune/net")
local process = require("@lune/process")

local port = tonumber(process.env.VERIFY_PORT) or 8791
local response = net.request({
	url = string.format("http://127.0.0.1:%d/drive/starting", port),
	method = "POST",
	body = "{}",
})
print(response.body)
if response.statusCode ~= 200 then
	error("starting journey failed with HTTP " .. tostring(response.statusCode))
end
print("drive ok evidence=verify-evidence/starting-journey.json")
