-- RemoteUtils.lua – wrapper for safe RemoteEvent communication

local RemoteUtils = {}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")

--- Returns a RemoteEvent by name (or raises error if missing)
function RemoteUtils.getRemote(name)
    local remote = RemotesFolder:FindFirstChild(name)
    if not remote then
        error("RemoteEvent '"..name.."' not found in ReplicatedStorage.Remotes")
    end
    return remote
end

--- Server‑side fire to a specific client
function RemoteUtils.fireToPlayer(player, name, ...)
    local remote = RemoteUtils.getRemote(name)
    remote:FireClient(player, ...)
end

--- Server‑side fire to all clients
function RemoteUtils.fireAll(name, ...)
    local remote = RemoteUtils.getRemote(name)
    remote:FireAllClients(...)
end

--- Client‑side connect listener
function RemoteUtils.onClient(name, callback)
    local remote = RemoteUtils.getRemote(name)
    remote.OnClientEvent:Connect(callback)
end

--- Server‑side connect listener (for RemoteEvent from client)
function RemoteUtils.onServer(name, callback)
    local remote = RemoteUtils.getRemote(name)
    remote.OnServerEvent:Connect(callback)
end

return RemoteUtils
