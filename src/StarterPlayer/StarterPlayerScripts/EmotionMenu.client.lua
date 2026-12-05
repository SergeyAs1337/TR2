-- StarterPlayer/StarterPlayerScripts/EmotionMenu  (LocalScript)  v1 — меню эмоций
-- Заменяет StarterGui/EmotionGui и StarterPlayerScripts/ewq (оба удалить). Стиль админ-панели.
--   * открывается клавишей G или маленькой круглой кнопкой 💃 в верхней панели рядом с кнопками
--     Roblox (на ПК и на телефоне). Место берётся из GuiService.TopbarInset — это свободная
--     часть верхней панели, поэтому кнопка не налезает на меню и чат Roblox;
--   * все танцы из ReplicatedStorage.Dances сеткой, текущий подсвечен;
--   * остановить: кнопка в меню, пробел, прыжок или B на геймпаде. Событие на сервер уходит,
--     только если игрок действительно танцует (раньше — на каждый прыжок).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local UILib = require(ReplicatedStorage:WaitForChild("UILib"))
local THEME = UILib.THEME

local player = Players.LocalPlayer
local dancesFolder = ReplicatedStorage:WaitForChild("Dances")
local DanceRequest = ReplicatedStorage:WaitForChild("DanceRequest")
local StopDance = ReplicatedStorage:WaitForChild("DanceEnded")

local win
win = UILib.window({
	name = "Emotes",
	guiName = "EmotionGui",
	title = "💃  Эмоции",
	size = Vector2.new(480, 420),
	player = player,
	onOpen = function()
		win.refresh()
		if win.onToggled then
			win.onToggled()
		end
	end,
	onClose = function()
		if win.onToggled then
			win.onToggled()
		end
	end,
})
local body = win.body

UILib.text(body, "Клавиша G — открыть меню · пробел или прыжок — остановить", {
	Name = "Hint",
	Size = UDim2.new(1, 0, 0, 18),
	TextSize = 12,
	TextColor3 = THEME.muted,
	Font = THEME.fontBody,
	TextXAlignment = Enum.TextXAlignment.Left,
})

local grid = UILib.make("ScrollingFrame", {
	Name = "DanceList",
	Position = UDim2.new(0, 0, 0, 26),
	Size = UDim2.new(1, 0, 1, -76),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = THEME.row,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
UILib.make("UIGridLayout", {
	CellSize = UDim2.new(1 / 3, -6, 0, 40),
	CellPadding = UDim2.new(0, 6, 0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, grid)

local stopButton = UILib.actionButton(body, {
	name = "StopButton",
	text = "Остановить",
	color = "bad",
	anchor = Vector2.new(0, 1),
	position = UDim2.new(0, 0, 1, 0),
	size = UDim2.new(1, 0, 0, 40),
	onClick = function()
		if player:GetAttribute("Dancing") then
			StopDance:FireServer()
		end
	end,
})

local buttons = {} -- buttons[имя] = кнопка

local function highlight()
	local current = player:GetAttribute("Dancing")
	for name, button in buttons do
		button.setColor(name == current and "accent" or "neutral")
	end
	stopButton.setEnabled(current ~= nil)
end

local function build()
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	buttons = {}
	local dances = {}
	for _, item in dancesFolder:GetChildren() do
		if item:IsA("Animation") then
			table.insert(dances, item.Name)
		end
	end
	table.sort(dances)
	for index, name in dances do
		buttons[name] = UILib.actionButton(grid, {
			name = "Dance" .. index,
			text = name,
			color = "neutral",
			layoutOrder = index,
			textSize = 14,
			onClick = function()
				DanceRequest:FireServer(name)
				win.close()
			end,
		})
	end
	highlight()
end

function win.refresh()
	build()
end

player:GetAttributeChangedSignal("Dancing"):Connect(highlight)

-- ===== Маленькая кнопка в верхней панели =====
local TOP_BUTTON_SIZE = 44 -- как кнопки Roblox в верхней панели
local topGui = UILib.screenGui("EmoteTopButton", 20, player)
topGui.IgnoreGuiInset = true -- координаты от самого верха экрана, прямо в верхней панели

local topButton = UILib.make("TextButton", {
	Name = "EmoteButton",
	Size = UDim2.new(0, TOP_BUTTON_SIZE, 0, TOP_BUTTON_SIZE),
	Position = UDim2.new(0, 104, 0, 4),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
	Text = "💃",
	TextSize = 22,
	Font = THEME.font,
	TextColor3 = THEME.text,
	AutoButtonColor = false,
}, topGui)
UILib.corner(topButton, TOP_BUTTON_SIZE // 2)
local topStroke = UILib.stroke(topButton, 2, UILib.palette("accent").face)
topStroke.Transparency = 1

-- Ставим кнопку в свободную часть верхней панели (справа от кнопок Roblox)
local function placeTopButton()
	local ok, inset = pcall(function()
		return GuiService.TopbarInset
	end)
	local minX, minY, height = 104, 0, 52
	if ok and inset then
		local min = inset.Min
		minX = (min and min.X) or minX
		minY = (min and min.Y) or minY
		height = inset.Height or height
	end
	local size = math.clamp(height - 8, 32, TOP_BUTTON_SIZE)
	topButton.Size = UDim2.new(0, size, 0, size)
	topButton.Position = UDim2.new(0, minX + 6, 0, minY + math.max(0, (height - size) / 2))
end
placeTopButton()
pcall(function()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeTopButton)
end)

topButton.Activated:Connect(function()
	win.toggle()
end)
topButton.MouseEnter:Connect(function()
	topButton.BackgroundTransparency = 0.15
end)
topButton.MouseLeave:Connect(function()
	topButton.BackgroundTransparency = 0.3
end)

-- Обводка подсвечивает кнопку, пока меню открыто или игрок танцует
local function updateTopButton()
	local active = win.isOpen() or player:GetAttribute("Dancing") ~= nil
	topStroke.Transparency = active and 0 or 1
end
player:GetAttributeChangedSignal("Dancing"):Connect(updateTopButton)
win.onToggled = function()
	task.defer(updateTopButton)
end

-- G — открыть/закрыть
ContextActionService:BindAction("ToggleEmotionMenu", function(_, state)
	if state == Enum.UserInputState.Begin then
		win.toggle()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.G)

-- Остановка: пробел / B на геймпаде / прыжок. Прыжку не мешаем (Pass).
local function stopIfDancing()
	if player:GetAttribute("Dancing") then
		StopDance:FireServer()
	end
end

ContextActionService:BindAction("StopDanceKey", function(_, state)
	if state == Enum.UserInputState.Begin then
		stopIfDancing()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)

local function onCharacterAdded(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.Jumping:Connect(function(active)
			if active ~= false then
				stopIfDancing()
			end
		end)
	end
end
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end
