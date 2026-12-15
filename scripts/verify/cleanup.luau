-- Stop the session this harness started. Evidence files are left in place.
-- lune run scripts/verify/cleanup.luau

local net = require("@lune/net")
local process = require("@lune/process")

local port = tonumber(process.env.VERIFY_PORT) or 8791
pcall(function()
	net.request({
		url = string.format("http://127.0.0.1:%d/shutdown", port),
		method = "POST",
		body = "{}",
	})
end)

local found = process.exec("bash", {
	"-lc",
	string.format("lsof -t -iTCP:%d -sTCP:LISTEN || true", port),
})
if found.ok and string.gsub(found.stdout, "%s+", "") ~= "" then
	for pid in string.gmatch(found.stdout, "%d+") do
		process.exec("kill", { pid })
	end
end
print("cleanup stopped the verify session. verify-evidence/ was not deleted.")
