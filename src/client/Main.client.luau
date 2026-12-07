-- Client entry point. HMI and revenue meter UI are added here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
print(("[%s] client started"):format(Config.GameName))
