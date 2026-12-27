-- stupid anticheat bypass below --
-- github.com/swish-hub/rivals-ac
-- this is a BETA anti-cheat. If you wish to contribute on this, add jckie_swish on Discord
-- open source because i felt like it
-- skidded by mintt and also PLEASE DONT EDIT THE KVDB IF YOU GOT THIS I BEG

local plrs = game:GetService("Players")
local rf = game:GetService("ReplicatedFirst")
local lp = plrs.LocalPlayer

print("bypass started")

local fake = Instance.new("RemoteEvent")
fake.Name = "ClientAlert"
fake.Parent = lp

local pmt = getrawmetatable(lp)
local oldnc = pmt.__namecall
setreadonly(pmt, false)
pmt.__namecall = newcclosure(function(self, ...)
if getnamecallmethod() == "WaitForChild" and select(1, ...) == "ClientAlert" then
return fake
end
return oldnc(self, ...)
end)
setreadonly(pmt, true)

local mt = getrawmetatable(game)
local old = mt.__namecall
setreadonly(mt, false)
mt.__namecall = newcclosure(function(self, ...)
local m = getnamecallmethod()

if self == lp and (m == "Kick" or m == "kick") then return end
if m:lower():find("kick") or m == "Shutdown" then return end
if m == "FireServer" and self == fake then
return
end
return old(self, ...)
end)
setreadonly(mt, true)

local ls3 = rf:WaitForChild("LocalScript3", 10)
local c = 0
local scanStart = os.clock()
for _, f in getgc(false) do
if os.clock() - scanStart > 1.5 then break end
if typeof(f) == "function" then
local ok, e = pcall(getfenv, f)
if ok and e then
local scr = rawget(e, "script")
if scr and (scr == ls3 or tostring(scr):find("LoadingScreen")) then
local ok2, cs = pcall(debug.getconstants, f)
if ok2 then
for _, k in cs do
if typeof(k) == "string" and (k:find("TakeTheL") or k:find("ban") or k:find("kick")) then
pcall(hookfunction, f, function() end)
c = c + 1
break
end
end
end
end
end
end
end
print("bypass hooks:", c)

-- stupid unlock all below --
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local playerScripts = player.PlayerScripts
local controllers = playerScripts.Controllers
local LITE = getgenv().UA_LITE == true
local VERSION = "1.1.1"
local BUILD = "2026-12-27"
getgenv().UA_VERSION = VERSION
local FighterController
local ReplicatedClass
local EnumLibrary = require(ReplicatedStorage.Modules:WaitForChild("EnumLibrary", 10))
if EnumLibrary then EnumLibrary:WaitForEnumBuilder() end
local CosmeticLibrary = require(ReplicatedStorage.Modules:WaitForChild("CosmeticLibrary", 10))
local ItemLibrary = require(ReplicatedStorage.Modules:WaitForChild("ItemLibrary", 10))
local DataController = require(controllers:WaitForChild("PlayerDataController", 10))
local equipped, favorites = {}, {}
local constructingWeapon, viewingProfile = nil, nil
local lastUsedWeapon = nil
local imageCache = {}
local inventoryProxy
local publishRev = 0

local function cloneCosmetic(name, cosmeticType, options)
    local base = CosmeticLibrary.Cosmetics[name]
    if not base then return nil end
    local data = {}
    for key, value in pairs(base) do data[key] = value end
    data.Name = name
    data.Type = data.Type or cosmeticType
    data.Seed = data.Seed or math.random(1, 1000000)
    if EnumLibrary then
        local success, enumId = pcall(EnumLibrary.ToEnum, EnumLibrary, name)
        if success and enumId then data.Enum, data.ObjectID = enumId, data.ObjectID or enumId end
    end
    if options then
        if options.inverted ~= nil then data.Inverted = options.inverted end
        if options.favoritesOnly ~= nil then data.OnlyUseFavorites = options.favoritesOnly end
    end
    return data
end

local saveFile = "unlockall/config.json"
local function saveConfig()
    if not writefile then return end
    pcall(function()
        local config = {equipped = {}, favorites = favorites}
        for weapon, cosmetics in pairs(equipped) do
            config.equipped[weapon] = {}
            for cosmeticType, cosmeticData in pairs(cosmetics) do
                if cosmeticData and cosmeticData.Name then
                    config.equipped[weapon][cosmeticType] = {
                        name = cosmeticData.Name, seed = cosmeticData.Seed, inverted = cosmeticData.Inverted
                    }
                end
            end
        end
        makefolder("unlockall")
        writefile(saveFile, HttpService:JSONEncode(config))
    end)
end
local function loadConfig()
    if not readfile or not isfile or not isfile(saveFile) then return end
    pcall(function()
        local config = HttpService:JSONDecode(readfile(saveFile))
        if config.equipped then
            for weapon, cosmetics in pairs(config.equipped) do
                equipped[weapon] = {}
                for cosmeticType, cosmeticData in pairs(cosmetics) do
                    local cloned = cloneCosmetic(cosmeticData.name, cosmeticType, {inverted = cosmeticData.inverted})
                    if cloned then cloned.Seed = cosmeticData.seed equipped[weapon][cosmeticType] = cloned end
                end
            end
        end
        favorites = config.favorites or {}
    end)
end

-- ==========================================================
-- HACK-SIDED LAYER (relay v3)
-- Publishes your fake loadout keyed by JobId_UserId and renders peers.
-- Needs an executor with a real request()/http_request(); GET-only = read-only.
-- ==========================================================
local RELAY = (getgenv().UNLOCK_RELAY) or "https://kvdb.io/6R29CYuXxXmB4q8fyrgnmQ"       -- PASTE
local RELAY_KEY = (getgenv().UNLOCK_RELAY_KEY) or "4e3e7c5969779477"               -- PASTE
local ROOM  = (game.JobId ~= "" and game.JobId or tostring(game.PlaceId))
local KEY_PREFIX = ROOM .. "_"
local POLL_INTERVAL = 20
local HEARTBEAT = 150
local STALE_AFTER = 300

local NET = {}
local lastUsed = setmetatable({}, {__mode = "k"})
local peerCount = 0
local lastPollOk, lastWriteCode, lastPollCode = nil, nil, nil

local httpRequest, GET_ONLY
do
    local fn = (syn and syn.request) or (http and http.request) or http_request or request
    if fn then
        httpRequest = function(o)
            local ok, r = pcall(fn, o)
            if ok and r then return r end
            return nil
        end
    elseif game.HttpGet then
        GET_ONLY = true
        httpRequest = function(o)
            local ok, r = pcall(game.HttpGet, game, o.Url)
            if ok and r then return {Body = r, Success = true, StatusCode = 200} end
            return nil
        end
    end
end

local function relayReady()
    return httpRequest ~= nil and type(RELAY) == "string" and RELAY:sub(1, 8) == "https://"
end

local function relayUrl(path, extra)
    local u = RELAY .. "/" .. path
    local parts = {}
    if RELAY_KEY and RELAY_KEY ~= "" and RELAY_KEY ~= "4e3e7c5969779477" then
        parts[#parts + 1] = "key=" .. HttpService:UrlEncode(RELAY_KEY)
    end
    if extra then parts[#parts + 1] = extra end
    if #parts > 0 then u = u .. "?" .. table.concat(parts, "&") end
    return u
end

local function statusCode(r)
    if not r then return nil end
    local code = tonumber(r.StatusCode)
    if code then return code end
    return r.Success and 200 or 0
end

-- ===== BADGE =====
local peerRows, peerList, peerHeader, statusLine, badge

local function guiParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return player:WaitForChild("PlayerGui")
end

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local function paintStatus()
    if not statusLine then return end
    local write
    if not httpRequest then
        write = "NO HTTP FUNCTION"
    elseif GET_ONLY then
        write = "READ-ONLY (executor has no request())"
    elseif RELAY:find("PASTE_BUCKET_ID") then
        write = "no bucket set"
    elseif lastWriteCode == 403 then
        write = "write FAILED 403 - bad write key"
    elseif lastWriteCode == 404 then
        write = "write FAILED 404 - bad bucket id"
    elseif lastWriteCode == 0 then
        write = "write FAILED (network)"
    elseif lastWriteCode and lastWriteCode >= 400 then
        write = "write FAILED " .. lastWriteCode
    elseif lastWriteCode then
        write = "write OK"
    else
        write = "write untested"
    end
    local pollTxt = lastPollOk == nil and "poll --"
        or (lastPollOk and "poll OK" or ("poll FAIL " .. tostring(lastPollCode or "?")))
    statusLine.Text = string.format("%s | %s\npeers %d | job %s", write, pollTxt, peerCount, ROOM:sub(1, 8))
    local good = (not GET_ONLY) and (lastWriteCode ~= nil and lastWriteCode < 400) and lastPollOk ~= false
    statusLine.TextColor3 = good and Color3.fromRGB(150, 220, 160) or Color3.fromRGB(230, 150, 150)
end

local function syncPeers()
    if not peerList then return end
    local seen = {}
    peerCount = 0
    for id, entry in pairs(NET) do
        local plr = plrs:GetPlayerByUserId(id)
        if plr then
            seen[id] = true
            peerCount = peerCount + 1
            local row = peerRows[id]
            if not row then
                row = new("TextLabel", {
                    Size = UDim2.new(1, 0, 0, 13),
                    BackgroundTransparency = 1,
                    Font = Enum.Font.Code,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, peerList)
                peerRows[id] = row
            end
            local their = entry.v
            if their == nil then
                row.Text = plr.Name .. "  pre-stamp"
                row.TextColor3 = Color3.fromRGB(205, 175, 120)
            elseif their ~= VERSION then
                row.Text = plr.Name .. "  v" .. tostring(their)
                row.TextColor3 = Color3.fromRGB(235, 130, 130)
            else
                row.Text = plr.Name .. "  v" .. their
                row.TextColor3 = Color3.fromRGB(150, 210, 160)
            end
        end
    end
    for id, row in pairs(peerRows) do
        if not seen[id] then row:Destroy() peerRows[id] = nil end
    end
    if peerHeader then peerHeader.Text = "peers: " .. peerCount end
end

local function buildBadge()
    return pcall(function()
        local gui = new("ScreenGui", {
            Name = "UAGlobalBadge",
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            DisplayOrder = 9999,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        }, guiParent())
        local frame = new("Frame", {
            Size = UDim2.fromOffset(224, 150),
            Position = UDim2.new(1, -244, 0, 12),
            BackgroundColor3 = Color3.fromRGB(16, 16, 20),
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
        }, gui)
        badge = frame
        new("UICorner", {CornerRadius = UDim.new(0, 8)}, frame)
        new("UIStroke", {Color = Color3.fromRGB(60, 60, 72), Thickness = 1}, frame)
        local head = new("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1}, frame)
        new("TextLabel", {
            Size = UDim2.new(1, -52, 1, 0),
            Position = UDim2.fromOffset(8, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextColor3 = Color3.fromRGB(235, 235, 245),
            Text = "UA-Global  " .. VERSION,
        }, head)
        new("TextLabel", {
            Size = UDim2.new(0, 44, 1, 0),
            Position = UDim2.new(1, -46, 0, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextColor3 = Color3.fromRGB(130, 130, 145),
            Text = BUILD,
        }, head)
        statusLine = new("TextLabel", {
            Size = UDim2.new(1, -16, 0, 32),
            Position = UDim2.fromOffset(8, 26),
            BackgroundTransparency = 1,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Text = "",
        }, frame)
        peerHeader = new("TextLabel", {
            Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(8, 60),
            BackgroundTransparency = 1,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextColor3 = Color3.fromRGB(140, 140, 155),
            Text = "peers: 0",
        }, frame)
        peerList = new("ScrollingFrame", {
            Size = UDim2.new(1, -16, 1, -80),
            Position = UDim2.fromOffset(8, 76),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
        }, frame)
        new("UIListLayout", {Padding = UDim.new(0, 2)}, peerList)
        peerRows = {}

        local UIS = game:GetService("UserInputService")
        local dragging, dragStart, startPos
        head.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, dragStart, startPos = true, input.Position, frame.Position
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
        UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
        UIS.InputBegan:Connect(function(input, gp)
            if gp then return end
            if input.KeyCode == Enum.KeyCode.RightShift and badge then
                badge.Visible = not badge.Visible
            end
        end)
    end)
end
-- ===== END BADGE =====

local function getEquipped(plr, weaponName)
    if not plr then return nil end
    if plr == player then return equipped[weaponName] end
    local entry = NET[plr.UserId]
    return entry and entry.data[weaponName]
end

local function serializePlayer()
    local out = {}
    for weapon, cosmetics in pairs(equipped) do
        local w = {}
        for cType, data in pairs(cosmetics) do
            if data and data.Name then
                w[cType] = {Name = data.Name, Seed = data.Seed, Inverted = data.Inverted}
            end
        end
        if next(w) then out[weapon] = w end
    end
    return out
end

local function decodeManifest(manifest)
    local out = {}
    for weapon, cosmetics in pairs(manifest.weapons or {}) do
        out[weapon] = {}
        for cType, d in pairs(cosmetics) do
            if type(d) == "table" and d.Name then
                local cloned = cloneCosmetic(d.Name, cType, {inverted = d.Inverted})
                if cloned then
                    cloned.Seed = d.Seed or cloned.Seed
                    out[weapon][cType] = cloned
                end
            end
        end
    end
    return out
end

local function refreshFor(userId)
    local plr = plrs:GetPlayerByUserId(userId)
    if not plr or not FighterController then return end
    pcall(function()
        local fighter = FighterController:GetFighter(plr)
        if not fighter or not fighter.Items then return end
        for _, item in pairs(fighter.Items) do
            for _, field in ipairs({"_viewModel", "ViewModel", "ClientViewModel", "_clientViewModel"}) do
                local vm = item[field]
                if vm and vm._UpdateWrap then pcall(function() vm:_UpdateWrap() end) end
            end
        end
    end)
end

local function writeKey(uid, body)
    return httpRequest({
        Url = relayUrl(KEY_PREFIX .. uid),
        Method = "PUT",
        Headers = {["Content-Type"] = "application/json"},
        Body = HttpService:JSONEncode(body),
    })
end

local publishQueued = false
local function publish()
    if not relayReady() or GET_ONLY then return end
    if publishQueued then return end
    publishQueued = true
    task.spawn(function()
        task.wait(0.35)
        publishQueued = false
        publishRev = publishRev + 1
        local r = writeKey(player.UserId, {
            name = player.Name, at = os.time(), rev = publishRev, v = VERSION, weapons = serializePlayer()
        })
        lastWriteCode = statusCode(r) or 0
        paintStatus()
    end)
end

local function poll()
    if not relayReady() then paintStatus() return end
    local r = httpRequest({
        Url = relayUrl("", "prefix=" .. HttpService:UrlEncode(KEY_PREFIX) .. "&values=true&format=json&limit=200"),
        Method = "GET",
        Headers = {["Accept"] = "application/json"},
    })
    lastPollCode = statusCode(r)
    if not r or not r.Body or r.Body == "" or (lastPollCode and lastPollCode >= 400) then
        lastPollOk = false
        paintStatus()
        return
    end
    local ok, tbl = pcall(HttpService.JSONDecode, HttpService, r.Body)
    if not ok or type(tbl) ~= "table" then
        lastPollOk = false
        paintStatus()
        return
    end
    lastPollOk = true
    local seen, now = {}, os.time()
    for _, pair in ipairs(tbl) do
        if type(pair) == "table" and type(pair[1]) == "string" then
            local id = tonumber(pair[1]:sub(#KEY_PREFIX + 1))
            local manifest = pair[2]
            if type(manifest) == "string" then
                local ok2, dec = pcall(HttpService.JSONDecode, HttpService, manifest)
                if ok2 then manifest = dec end
            end
            if id and id ~= player.UserId and type(manifest) == "table" then
                seen[id] = true
                local prev = NET[id]
                if (now - (tonumber(manifest.at) or 0)) > STALE_AFTER then
                    NET[id] = nil
                elseif not prev or prev.rev ~= (manifest.rev or 0) then
                    NET[id] = {data = decodeManifest(manifest), rev = manifest.rev or 0, v = manifest.v}
                    if prev then refreshFor(id) end
                end
            end
        end
    end
    for id in pairs(NET) do
        if not seen[id] then NET[id] = nil end
    end
    paintStatus()
    syncPeers()
end

task.spawn(function()
    task.wait(2)
    while true do
        local ok = pcall(poll)
        if not ok or lastPollOk == false or lastPollCode == 429 then
            task.wait(lastPollCode == 429 and 45 or 5)
        end
        task.wait(POLL_INTERVAL)
    end
end)

task.spawn(function()
    while true do
        task.wait(HEARTBEAT)
        pcall(publish)
    end
end)

plrs.PlayerRemoving:Connect(function(plr)
    NET[plr.UserId] = nil
    syncPeers()
    if not relayReady() or GET_ONLY then return end
    pcall(function()
        httpRequest({Url = relayUrl(KEY_PREFIX .. plr.UserId), Method = "DELETE"})
    end)
end)
-- ==========================================================

CosmeticLibrary.OwnsCosmeticNormally = function() return true end
CosmeticLibrary.OwnsCosmeticUniversally = function() return true end
CosmeticLibrary.OwnsCosmeticForWeapon = function() return true end
local originalOwnsCosmetic = CosmeticLibrary.OwnsCosmetic
CosmeticLibrary.OwnsCosmetic = function(self, inventory, name, weapon)
    if name:find("MISSING_") then return originalOwnsCosmetic(self, inventory, name, weapon) end
    return true
end
local originalGet = DataController.Get
DataController.Get = function(self, key)
    local data = originalGet(self, key)
    if key == "CosmeticInventory" then
        if not inventoryProxy then
            local proxy = {}
            if data then for k, v in pairs(data) do proxy[k] = v end end
            inventoryProxy = setmetatable(proxy, {__index = function() return true end})
        end
        return inventoryProxy
    end
    if key == "FavoritedCosmetics" then
        local result = data and table.clone(data) or {}
        for weapon, favs in pairs(favorites) do
            result[weapon] = result[weapon] or {}
            for name, isFav in pairs(favs) do result[weapon][name] = isFav end
        end
        return result
    end
    return data
end
local originalGetWeaponData = DataController.GetWeaponData
DataController.GetWeaponData = function(self, weaponName)
    local data = originalGetWeaponData(self, weaponName)
    if not data then return nil end
    local merged = {}
    for key, value in pairs(data) do merged[key] = value end
    merged.Name = weaponName
    if equipped[weaponName] then
        for cosmeticType, cosmeticData in pairs(equipped[weaponName]) do merged[cosmeticType] = cosmeticData end
    end
    return merged
end

pcall(function() FighterController = require(controllers:WaitForChild("FighterController", 10)) end)
pcall(function() ReplicatedClass = require(ReplicatedStorage.Modules.ReplicatedClass) end)

if hookmetamethod then
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local dataRemotes = remotes and remotes:FindFirstChild("Data")
    local equipRemote = dataRemotes and dataRemotes:FindFirstChild("EquipCosmetic")
    local favoriteRemote = dataRemotes and dataRemotes:FindFirstChild("FavoriteCosmetic")
    local replicationRemotes = remotes and remotes:FindFirstChild("Replication")
    local fighterRemotes = replicationRemotes and replicationRemotes:FindFirstChild("Fighter")
    local useItemRemote = fighterRemotes and fighterRemotes:FindFirstChild("UseItem")
    if equipRemote then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            if getnamecallmethod() ~= "FireServer" then return oldNamecall(self, ...) end
            if self ~= equipRemote and self ~= favoriteRemote and self ~= useItemRemote then
                return oldNamecall(self, ...)
            end
            local args = {...}
            if self == useItemRemote then
                local objectID = args[1]
                if FighterController then
                    pcall(function()
                        for _, p in ipairs(plrs:GetPlayers()) do
                            local fighter = FighterController:GetFighter(p)
                            if fighter and fighter.Items then
                                for _, item in pairs(fighter.Items) do
                                    if item:Get("ObjectID") == objectID then
                                        lastUsed[p] = item.Name
                                        return
                                    end
                                end
                            end
                        end
                    end)
                end
                return oldNamecall(self, ...)
            end
            if self == equipRemote then
                local weaponName, cosmeticType, cosmeticName, options = args[1], args[2], args[3], args[4] or {}
                if cosmeticName and cosmeticName ~= "None" and cosmeticName ~= "" then
                    local inventory = DataController:Get("CosmeticInventory")
                    if inventory and rawget(inventory, cosmeticName) then return oldNamecall(self, ...) end
                end
                equipped[weaponName] = equipped[weaponName] or {}
                if not cosmeticName or cosmeticName == "None" or cosmeticName == "" then
                    equipped[weaponName][cosmeticType] = nil
                    if not next(equipped[weaponName]) then equipped[weaponName] = nil end
                else
                    local cloned = cloneCosmetic(cosmeticName, cosmeticType, {inverted = options.IsInverted, favoritesOnly = options.OnlyUseFavorites})
                    if cloned then equipped[weaponName][cosmeticType] = cloned end
                end
                task.defer(function()
                    pcall(function() DataController.CurrentData:Replicate("WeaponInventory") end)
                    task.wait(0.2)
                    saveConfig()
                    publish()
                end)
                return
            end
            favorites[args[1]] = favorites[args[1]] or {}
            favorites[args[1]][args[2]] = args[3] or nil
            saveConfig()
            task.spawn(function() pcall(function() DataController.CurrentData:Replicate("FavoritedCosmetics") end) end)
            return
        end)
    end
end

local constructing = setmetatable({}, {__mode = "k"})

local ClientItem
pcall(function() ClientItem = require(player.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem) end)
if ClientItem and ClientItem._CreateViewModel then
    local originalCreateViewModel = ClientItem._CreateViewModel
    ClientItem._CreateViewModel = function(self, viewmodelRef)
        local weaponName = self.Name
        local weaponPlayer = self.ClientFighter and self.ClientFighter.Player
        constructing[self] = weaponName
        local cosmetics = getEquipped(weaponPlayer, weaponName)
        if cosmetics and cosmetics.Skin and viewmodelRef then
            local dataKey, skinKey, nameKey = self:ToEnum("Data"), self:ToEnum("Skin"), self:ToEnum("Name")
            if viewmodelRef[dataKey] then
                viewmodelRef[dataKey][skinKey] = cosmetics.Skin
                viewmodelRef[dataKey][nameKey] = cosmetics.Skin.Name
            elseif viewmodelRef.Data then
                viewmodelRef.Data.Skin = cosmetics.Skin
                viewmodelRef.Data.Name = cosmetics.Skin.Name
            end
        end
        local result = originalCreateViewModel(self, viewmodelRef)
        constructing[self] = nil
        return result
    end
end

local viewModelModule = player.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem:FindFirstChild("ClientViewModel")
if viewModelModule then
    local ClientViewModel = require(viewModelModule)
    if ClientViewModel.GetWrap then
        local originalGetWrap = ClientViewModel.GetWrap
        ClientViewModel.GetWrap = function(self)
            local weaponName = self.ClientItem and self.ClientItem.Name
            local weaponPlayer = self.ClientItem and self.ClientItem.ClientFighter and self.ClientItem.ClientFighter.Player
            local cosmetics = getEquipped(weaponPlayer, weaponName)
            if cosmetics and cosmetics.Wrap then return cosmetics.Wrap end
            return originalGetWrap(self)
        end
    end
    local originalNew = ClientViewModel.new
    ClientViewModel.new = function(replicatedData, clientItem)
        local weaponPlayer = clientItem.ClientFighter and clientItem.ClientFighter.Player
        local weaponName = constructing[clientItem] or clientItem.Name
        local cosmetics = getEquipped(weaponPlayer, weaponName)
        if cosmetics and ReplicatedClass then
            local dataKey = ReplicatedClass:ToEnum("Data")
            replicatedData[dataKey] = replicatedData[dataKey] or {}
            if cosmetics.Skin then replicatedData[dataKey][ReplicatedClass:ToEnum("Skin")] = cosmetics.Skin end
            if cosmetics.Wrap then replicatedData[dataKey][ReplicatedClass:ToEnum("Wrap")] = cosmetics.Wrap end
            if cosmetics.Charm then replicatedData[dataKey][ReplicatedClass:ToEnum("Charm")] = cosmetics.Charm end
        end
        local result = originalNew(replicatedData, clientItem)
        if cosmetics and cosmetics.Wrap and result._UpdateWrap then
            result:_UpdateWrap()
            task.delay(0.1, function() if not result._destroyed then result:_UpdateWrap() end end)
        end
        return result
    end
end

if not LITE then
    local originalGetViewModelImage = ItemLibrary.GetViewModelImageFromWeaponData
    ItemLibrary.GetViewModelImageFromWeaponData = function(self, weaponData, highRes)
        if not weaponData then return originalGetViewModelImage(self, weaponData, highRes) end
        local weaponName = weaponData.Name
        local plr = viewingProfile
        local skin
        if plr == player then
            skin = equipped[weaponName] and equipped[weaponName].Skin
        elseif plr and NET[plr.UserId] then
            local cosmetics = getEquipped(plr, weaponName)
            skin = cosmetics and cosmetics.Skin
            if skin and weaponData.Skin and weaponData.Skin.Name ~= skin.Name then skin = nil end
        end
        if skin then
            local cacheKey = skin.Name .. tostring(highRes)
            local cached = imageCache[cacheKey]
            if cached then return cached end
            local skinInfo = self.ViewModels[skin.Name]
            if skinInfo then
                local image = skinInfo[highRes and "ImageHighResolution" or "Image"] or skinInfo.Image
                if image then imageCache[cacheKey] = image end
                return image
            end
        end
        return originalGetViewModelImage(self, weaponData, highRes)
    end

    pcall(function()
        local ViewProfile = require(player.PlayerScripts.Modules.Pages.ViewProfile)
        if ViewProfile and ViewProfile.Fetch then
            local originalFetch = ViewProfile.Fetch
            ViewProfile.Fetch = function(self, targetPlayer)
                viewingProfile = targetPlayer
                return originalFetch(self, targetPlayer)
            end
        end
    end)

    local ClientEntity
    pcall(function() ClientEntity = require(player.PlayerScripts.Modules.ClientReplicatedClasses.ClientEntity) end)
    if ClientEntity and ClientEntity.ReplicateFromServer then
        local originalReplicateFromServer = ClientEntity.ReplicateFromServer
        ClientEntity.ReplicateFromServer = function(self, action, ...)
            if action == "FinisherEffect" then
                local args = {...}
                local killerName = args[3]
                local decodedKiller = killerName
                if type(killerName) == "userdata" and EnumLibrary and EnumLibrary.FromEnum then
                    local ok, decoded = pcall(EnumLibrary.FromEnum, EnumLibrary, killerName)
                    if ok and decoded then decodedKiller = decoded end
                end
                local killer = plrs:FindFirstChild(tostring(decodedKiller))
                local weapon = killer and lastUsed[killer]
                local cosmetics = killer and weapon and getEquipped(killer, weapon)
                if cosmetics and cosmetics.Finisher then
                    local finisherData = cosmetics.Finisher
                    local finisherEnum = finisherData.Enum
                    if not finisherEnum and EnumLibrary then
                        local ok, result = pcall(EnumLibrary.ToEnum, EnumLibrary, finisherData.Name)
                        if ok and result then finisherEnum = result end
                    end
                    if finisherEnum then
                        args[1] = finisherEnum
                        return originalReplicateFromServer(self, action, unpack(args))
                    end
                end
            end
            return originalReplicateFromServer(self, action, ...)
        end
    end
end

loadConfig()
if not buildBadge() then warn("badge failed to build") end
paintStatus()
syncPeers()
publish()
