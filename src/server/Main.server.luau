-- Server entry point. Core loop systems are added here in week 1.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
print(("[%s] server started"):format(Config.GameName))
