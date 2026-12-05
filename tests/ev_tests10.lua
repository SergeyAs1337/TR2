do
print("--- RN. Дождь: молнии на сервере и погода у игрока")
local oldEnum = Enum
Enum = setmetatable({}, {__index = function(_, a) return setmetatable({}, {__index = function(_, b) return a .. "." .. b end}) end})
local function count(name) local n = 0; for _, c in ipairs(methods.GetChildren(Workspace)) do if c.Name == name or c.ClassName == name then n += 1 end end return n end

resetWorld(); groundFn = flat10
local E = loadEvents(); loadedEvents = E
local players = {}
for i = 1, 4 do local p = mkPlayer("Wet" .. i, v3(i * 5, 10, 0)); table.insert(players, p) end
check("RN1. дождь стартует", E.Start("Дождь") == true and Workspace:GetAttribute("Raining") == true)
local remote = ReplicatedStorage:FindFirstChild("LightningStrike")
check("RN1. есть событие LightningStrike для вспышек у клиентов", remote ~= nil)
local warned = false
for i = 1, 140 do runFor(0.1); if count("LightningWarning") > 0 then warned = true; break end end
check("RN2. перед ударом на земле появляется круг-предупреждение (за 5–12 с)", warned)
check("RN2. пока круг горит, урона нет", (function() for _, p in ipairs(players) do if p.Character:FindFirstChildOfClass("Humanoid").Health < 100 then return false end end return true end)())
runFor(1.5)
local fired = remote._p.allFired and remote._p.allFired[1]
check("RN3. удар: круг исчез, вспышка ушла всем клиентам, есть взрыв-толчок", count("LightningWarning") == 0 and fired ~= nil and typeof(fired[1]) == "Vector3" and count("Explosion") >= 1)
local hit = fired and fired[1] or v3(0, 0, 0)
local consistent, near = true, false
for _, p in ipairs(players) do
	local h = p.Character:FindFirstChildOfClass("Humanoid")
	local d = (p.Character:FindFirstChild("HumanoidRootPart").Position - hit).Magnitude
	if d <= 8 then near = true; if h.Health ~= 40 then consistent = false end elseif h.Health ~= 100 then consistent = false end
end
check(("RN4. урон 60 только тем, кто в радиусе 8 от удара (рядом был: %s)"):format(tostring(near)), consistent)
local nearest = math.huge
for _, p in ipairs(players) do nearest = math.min(nearest, (p.Character:FindFirstChild("HumanoidRootPart").Position - hit).Magnitude) end
check("RN4. молния бьёт рядом с игроком (не дальше 28 studs от кого-то)", nearest <= 29)
E.Stop()
local before = #remote._p.allFired
runFor(30)
check("RN5. после остановки молнии больше не бьют", #remote._p.allFired == before and Workspace:GetAttribute("Raining") == false)

-- клиент
resetWorld()
local cp = mkPlayer("Client", v3(0, 0, 0)); PlayersSvc.LocalPlayer = cp; LocalPlayerRef = cp
LightingSvc.Brightness = 2; LightingSvc.ExposureCompensation = 0
for _, c in ipairs(methods.GetChildren(LightingSvc)) do c.Parent = nil end
local lr = newInst("RemoteEvent", "LightningStrike"); lr.Parent = ReplicatedStorage
local rs = newInst("Sound", "RainSound"); rs.Volume = 1; rs.Parent = ReplicatedStorage
local th = newInst("Sound", "ThunderSound"); th.Volume = 1; th.Parent = ReplicatedStorage
RUN.weatherClient()
check("UI-RN1. без дождя ничего не меняется", LightingSvc.Brightness == 2 and Workspace:FindFirstChild("LocalRain") == nil)
Workspace:SetAttribute("Raining", true); runFor(5)
local atm = LightingSvc:FindFirstChildOfClass("Atmosphere")
check("UI-RN2. дождь: стало темнее, появилась дымка и холодный оттенок", LightingSvc.Brightness < 2 and atm ~= nil and atm.Density > 0.3 and LightingSvc:FindFirstChild("RainTint") ~= nil)
local lrPart = Workspace:FindFirstChild("LocalRain")
check("UI-RN2. капли вокруг камеры включены, звук дождя играет", lrPart ~= nil and lrPart:FindFirstChild("Drops").Enabled == true and SoundSvc:FindFirstChild("RainSound") ~= nil and SoundSvc:FindFirstChild("RainSound").Volume > 0)
lr.OnClientEvent:Fire(v3(0, 0, 0))
check("UI-RN3. молния: вспышка на экране", LightingSvc:FindFirstChild("LightningFlash").Brightness > 0)
runFor(1)
check("UI-RN3. гром играет, вспышка погасла", LightingSvc:FindFirstChild("LightningFlash").Brightness == 0 and (function() for _, c in ipairs(methods.GetChildren(SoundSvc)) do if c.Name == "ThunderSound" then return true end end return false end)())
lr.OnClientEvent:Fire("мусор")
Workspace:SetAttribute("Raining", false); runFor(6)
check("UI-RN4. дождь кончился: яркость вернулась, дымка и оттенок убраны, капель нет", LightingSvc.Brightness == 2 and LightingSvc:FindFirstChildOfClass("Atmosphere") == nil and LightingSvc:FindFirstChild("RainTint") == nil and Workspace:FindFirstChild("LocalRain") == nil)
Enum = oldEnum
end
