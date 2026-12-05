-- StarterPlayer/StarterPlayerScripts/WeatherClient  (LocalScript)  v1 — дождь у игрока
-- Сервер (событие «Дождь» в EventManager) ставит Workspace.Raining = true/false.
-- Здесь, только у этого игрока:
--   * плавно темнеет: ниже яркость, сероватая дымка (Atmosphere), плотные тучи (Clouds),
--     холодный оттенок экрана. После дождя всё возвращается как было;
--   * капли идут вокруг камеры, где бы игрок ни был (раньше эмиттер висел в одном месте карты).
--     Вид капель берётся с эмиттера RainFall на карте, если он есть;
--   * звук дождя — Sound с именем RainSound в ReplicatedStorage или SoundService, если он есть;
--   * молния: вспышка на экране и гром (Sound ThunderSound) с задержкой по расстоянию.
-- На телефонах капель меньше, чтобы не просела частота кадров.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

-- ===== Настройки =====
local FADE_TIME = 4 -- секунд на «нахмуривание» неба и обратно
local RAIN_RATE_PC = 500 -- больше одна система частиц всё равно не выпускает
local RAIN_RATE_MOBILE = 250
local RAIN_AREA = 120 -- размер области с каплями вокруг камеры, studs
local RAIN_HEIGHT = 45 -- на какой высоте над камерой появляются капли
local RAIN_VOLUME = 0.5
local LOOK = { -- как выглядит дождливый мир
	Brightness = 0.55, -- множитель текущей яркости
	ExposureCompensation = -0.35,
	AtmosphereDensity = 0.42,
	AtmosphereHaze = 2.6,
	AtmosphereColor = Color3.fromRGB(150, 158, 170),
	CloudCover = 0.9,
	CloudDensity = 0.85,
	CloudColor = Color3.fromRGB(110, 115, 125),
	Tint = Color3.fromRGB(215, 225, 240),
	Saturation = -0.3,
}
local FLASH_BRIGHTNESS = 0.55
local THUNDER_MAX_DELAY = 2.5

local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function tween(instance, goals, time)
	if not instance then
		return
	end
	TweenService:Create(instance, TweenInfo.new(time or FADE_TIME, Enum.EasingStyle.Sine), goals):Play()
end

-- ===== Капли вокруг камеры =====
local rainPart = Instance.new("Part")
rainPart.Name = "LocalRain"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.CastShadow = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(RAIN_AREA, 1, RAIN_AREA)

local function makeEmitter()
	local template = Workspace:FindFirstChild("RainFall", true)
	template = template and template:FindFirstChildOfClass("ParticleEmitter")
	local emitter
	if template then
		emitter = template:Clone() -- вид капель как у дождя, который настроен на карте
	else
		emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(190, 210, 235))
		emitter.Transparency = NumberSequence.new(0.35)
		emitter.Size = NumberSequence.new(0.12)
		emitter.Squash = NumberSequence.new(2.5) -- положительное значение вытягивает: капли-штрихи
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.LightEmission = 0.2
		emitter.Speed = NumberRange.new(95, 115)
		emitter.Lifetime = NumberRange.new(0.5, 0.65)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.SpreadAngle = Vector2.new(4, 4)
	end
	emitter.Name = "Drops"
	emitter.Rate = isMobile and RAIN_RATE_MOBILE or RAIN_RATE_PC
	emitter.Enabled = false
	emitter.Parent = rainPart
	return emitter
end
local drops = makeEmitter()

local follow = nil
local function startDrops()
	rainPart.Parent = Workspace
	drops.Enabled = true
	if follow then
		return
	end
	follow = RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera then
			rainPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, RAIN_HEIGHT, 0))
		end
	end)
end

local function stopDrops()
	drops.Enabled = false
	if follow then
		follow:Disconnect()
		follow = nil
	end
	-- капли, что уже летят, долетают; потом убираем деталь
	task.delay(1.5, function()
		if not drops.Enabled then
			rainPart.Parent = nil
		end
	end)
end

-- ===== Небо =====
local saved = nil -- исходные значения, чтобы вернуть после дождя
local created = {} -- что создали сами (уберём после дождя)

local function findOrCreate(parent, className, name)
	local existing = parent:FindFirstChildOfClass(className)
	if existing then
		return existing, false
	end
	local instance = Instance.new(className)
	instance.Name = name
	instance.Parent = parent
	return instance, true
end

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "RainTint"
tint.Enabled = true
local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Parent = Lighting

local function darken()
	if not saved then
		saved = {
			Brightness = Lighting.Brightness,
			ExposureCompensation = Lighting.ExposureCompensation,
		}
		local atmosphere, newAtmosphere = findOrCreate(Lighting, "Atmosphere", "RainAtmosphere")
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		local clouds, newClouds = nil, false
		if terrain then
			clouds, newClouds = findOrCreate(terrain, "Clouds", "RainClouds")
		end
		saved.atmosphere = atmosphere
		saved.clouds = clouds
		if newAtmosphere then
			atmosphere.Density = 0
			atmosphere.Haze = 0
			table.insert(created, atmosphere)
		end
		if newClouds then
			clouds.Cover = 0
			table.insert(created, clouds)
		end
		saved.atmosphereProps = { Density = atmosphere.Density, Haze = atmosphere.Haze, Color = atmosphere.Color }
		saved.cloudProps = clouds and { Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color }
	end

	tint.TintColor = Color3.new(1, 1, 1)
	tint.Saturation = 0
	tint.Parent = Lighting
	tween(Lighting, {
		Brightness = saved.Brightness * LOOK.Brightness,
		ExposureCompensation = saved.ExposureCompensation + LOOK.ExposureCompensation,
	})
	tween(saved.atmosphere, { Density = LOOK.AtmosphereDensity, Haze = LOOK.AtmosphereHaze, Color = LOOK.AtmosphereColor })
	tween(saved.clouds, { Cover = LOOK.CloudCover, Density = LOOK.CloudDensity, Color = LOOK.CloudColor })
	tween(tint, { TintColor = LOOK.Tint, Saturation = LOOK.Saturation })
end

local function brighten()
	if not saved then
		return
	end
	local restore = saved
	saved = nil
	tween(Lighting, { Brightness = restore.Brightness, ExposureCompensation = restore.ExposureCompensation })
	tween(restore.atmosphere, restore.atmosphereProps)
	if restore.clouds and restore.cloudProps then
		tween(restore.clouds, restore.cloudProps)
	end
	tween(tint, { TintColor = Color3.new(1, 1, 1), Saturation = 0 })
	local toRemove = created
	created = {}
	task.delay(FADE_TIME + 0.1, function()
		if saved then
			return -- дождь начался снова, пока светлело
		end
		tint.Parent = nil
		for _, instance in toRemove do
			instance:Destroy()
		end
	end)
end

-- ===== Звук =====
local function findSound(name)
	local sound = ReplicatedStorage:FindFirstChild(name) or SoundService:FindFirstChild(name)
	return sound and sound:IsA("Sound") and sound or nil
end

local rainSound = nil
local function startSound()
	local template = findSound("RainSound")
	if not template then
		return
	end
	if not rainSound then
		rainSound = template:Clone()
		rainSound.Looped = true
		rainSound.Volume = 0
		rainSound.Parent = SoundService
	end
	rainSound:Play()
	tween(rainSound, { Volume = RAIN_VOLUME })
end

local function stopSound()
	if rainSound then
		tween(rainSound, { Volume = 0 })
		local sound = rainSound
		task.delay(FADE_TIME, function()
			if not Workspace:GetAttribute("Raining") then
				sound:Stop()
			end
		end)
	end
end

-- ===== Включение по атрибуту =====
local raining = false
local function update()
	local now = Workspace:GetAttribute("Raining") == true
	if now == raining then
		return
	end
	raining = now
	if raining then
		darken()
		startDrops()
		startSound()
	else
		brighten()
		stopDrops()
		stopSound()
	end
end
Workspace:GetAttributeChangedSignal("Raining"):Connect(update)
update()

-- ===== Молния =====
task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("LightningStrike", 60)
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(position)
		if typeof(position) ~= "Vector3" then
			return
		end
		local camera = Workspace.CurrentCamera
		local distance = camera and (camera.CFrame.Position - position).Magnitude or 0
		local strength = math.clamp(1 - distance / 800, 0.25, 1)

		flash.Brightness = FLASH_BRIGHTNESS * strength
		tween(flash, { Brightness = 0 }, 0.35)

		local thunder = findSound("ThunderSound")
		if thunder then
			task.delay(math.min(distance / 1000, THUNDER_MAX_DELAY), function()
				local clone = thunder:Clone()
				clone.Volume = thunder.Volume * (0.4 + 0.6 * strength)
				clone.Parent = SoundService
				clone:Play()
				task.delay(math.max(clone.TimeLength or 0, 6), function()
					clone:Destroy()
				end)
			end)
		end
	end)
end)
