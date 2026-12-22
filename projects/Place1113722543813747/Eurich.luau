--#ServerScriptService.Archives.EurichTest
--!strict

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local LogService = game:GetService("LogService")
local StudioService = game:GetService("StudioService")

local Utils = require(script.Utils)

local Connections: { [number]: RBXScriptConnection } = {}
local Objects: { [number]: Instance } = {}

-- Functions

local function update_preview(SyntaxLabel: TextLabel, TextBox: TextBox)
	if Utils.state.PreviewMode then
		SyntaxLabel.TextTransparency = 0
		TextBox.TextTransparency = 1
	else
		SyntaxLabel.TextTransparency = 1
		TextBox.TextTransparency = 0
	end
end

local function wrapWithStyle(rawText: string, styleKey: string): string
	local template = Utils.stylesheet[styleKey] or Utils.stylesheet["PLAIN_TEXT"]
	local prefix, suffix = template:match("^(.-)%.(.-)$")
	if not prefix or not suffix then
		return rawText
	end
	return `{prefix}{rawText}{suffix}`
end

local function classifyWord(word: string, followedByCall: boolean): string
	local cfg = Utils.getLanguageConfig()

	local mappedKeyword = cfg.keywords[word]
	if mappedKeyword then
		return mappedKeyword
	elseif word == "true" or word == "false" then
		return "BOOL"
	elseif word == "nil" then
		return "NIL"
	end

	local mappedSpecial = cfg.specialWords[word]
	if mappedSpecial then
		return mappedSpecial
	end

	if followedByCall then
		return "FUNC"
	end

	return "PLAIN_TEXT"
end

local function luauSyntaxHighlighter(text: string): string
	local lines = text:split("\n")
	local outputLines = table.create(#lines, "")

	for lineIndex, line in ipairs(lines) do
		if line:sub(-1) == "\r" then
			line = line:sub(1, -2)
		end

		local rebuiltParts: { string } = {}
		local i = 1
		local len = #line

		while i <= len do
			-- Keep existing RichText tags untouched
			if line:sub(i, i) == "<" then
				local tagEnd = line:find(">", i, true)
				if tagEnd then
					table.insert(rebuiltParts, line:sub(i, tagEnd))
					i = tagEnd + 1
					continue
				end
			end

			local ch = line:sub(i, i)

			-- Whitespace
			if ch:match("%s") then
				local wsEnd = line:find("%S", i)
				local sliceEnd = if wsEnd then wsEnd - 1 else len
				table.insert(rebuiltParts, line:sub(i, sliceEnd))
				i = sliceEnd + 1

				-- Quoted strings ("..." or '...')
			elseif ch == '"' or ch == "'" then
				local quoteChar = ch
				local cursor = i + 1
				local closed = false

				while cursor <= len do
					local c = line:sub(cursor, cursor)
					if c == "\\" then
						cursor += 2
						continue
					elseif c == quoteChar then
						closed = true
						break
					end
					cursor += 1
				end

				local sliceEnd = if closed then cursor else len
				local strLiteral = line:sub(i, sliceEnd)
				table.insert(rebuiltParts, wrapWithStyle(strLiteral, "STRING"))
				i = sliceEnd + 1

				-- Numbers (integers, decimals, hex/scientific chars)
			elseif ch:match("%d") then
				local cursor = i + 1
				while cursor <= len do
					local nextCh = line:sub(cursor, cursor)
					if nextCh:match("[%w_.]") then
						cursor += 1
					elseif (nextCh == "+" or nextCh == "-") and line:sub(cursor - 1, cursor - 1):match("[eEpP]") then
						cursor += 1
					else
						break
					end
				end
				local numStr = line:sub(i, cursor - 1)
				table.insert(rebuiltParts, wrapWithStyle(numStr, "NUMBER"))
				i = cursor

				-- Identifiers / keywords / special words / function calls
			elseif ch:match("[%a_]") then
				local cursor = i + 1
				while cursor <= len and line:sub(cursor, cursor):match("[%w_]") do
					cursor += 1
				end
				local word = line:sub(i, cursor - 1)

				-- Check if immediately followed by '('
				local nextCh = line:sub(cursor, cursor)
				local followedByCall = (nextCh == "(")

				local styleKey = classifyWord(word, followedByCall)
				table.insert(rebuiltParts, wrapWithStyle(word, styleKey))
				i = cursor

				-- Everything else to PLAIN_TEXT
			else
				table.insert(rebuiltParts, wrapWithStyle(ch, "PLAIN_TEXT"))
				i += 1
			end
		end

		outputLines[lineIndex] = table.concat(rebuiltParts)
	end

	return table.concat(outputLines, "\n")
end

local function createOptions(gui: ScreenGui, options: { [number]: { text: string, callback: () -> () } })
	if Utils.cache["OptionCool"] and Utils.cache["OptionCool"]:IsA("Frame") then
		Utils.cache["OptionCool"]:Destroy()
	end
	local frame = Instance.new("Frame", gui)
	Utils.cache["OptionCool"] = frame
	frame.Size = UDim2.fromOffset(0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1

	local UIListLayout = Instance.new("UIListLayout", frame)
	UIListLayout.Parent = frame

	for i, opt in options do
		local button = Instance.new("ImageButton", frame)
		button.AutomaticSize = Enum.AutomaticSize.Y
		button.Size = UDim2.fromOffset(160, 0)
		button.ImageTransparency = 1
		button.Name = `Option_{i}`
		button.BackgroundColor3 = Color3.new(0.564706, 0.564706, 0.564706)

		local context = Instance.new("TextLabel", button)
		context.AutomaticSize = Enum.AutomaticSize.Y
		context.Size = UDim2.fromScale(1, 0)
		context.RichText = true
		context.Text = opt.text
		context.TextSize = 8
		context.TextWrapped = true
		context.TextXAlignment = Enum.TextXAlignment.Left
		context.TextYAlignment = Enum.TextYAlignment.Top
		context.BackgroundTransparency = 1
		context.BorderSizePixel = 0

		local UIPadding = Instance.new("UIPadding", button)
		UIPadding.PaddingTop = UDim.new(0, 2)
		UIPadding.PaddingBottom = UDim.new(0, 2)
		UIPadding.PaddingLeft = UDim.new(0, 2)
		UIPadding.PaddingRight = UDim.new(0, 2)

		button.Activated:Connect(function()
			opt.callback()
			frame:Destroy()
		end)
	end

	return frame
end

local function DestroyAll(code: string)
	plugin:SetSetting("code", code)

	local connections = 0
	for _, connection in Connections do
		connection:Disconnect()
		connections += 1
	end

	local ui = 0
	for _, gui in CoreGui:GetChildren() do
		if gui.Name:sub(1, 6) == "Eurich" then
			gui:Destroy()
			ui += 1
		end
	end

	local objects = 0
	for _, object in Objects do
		object:Destroy()
		objects += 1
	end

	print(`[Eurich]: Disconnected {connections} connections, destroyed {ui} UI elements and {objects} objects.`)
end

-- UI Build

do
	local capture = CoreGui:FindFirstChild("Eurich") :: ScreenGui?
	if capture ~= nil then
		capture:Destroy()
	end
end

local ScreenGui = Instance.new("ScreenGui", CoreGui)
ScreenGui.Name = "Eurich"
ScreenGui.IgnoreGuiInset = true
table.insert(Objects, ScreenGui)

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
MainFrame.Size = UDim2.new(1, 0, 1, 0)

local close_button = Instance.new("ImageButton", MainFrame)
close_button.Size = UDim2.fromOffset(30, 30)
close_button.AnchorPoint = Vector2.new(1, 0)
close_button.Position = UDim2.new(1, 0, 0, 0)
close_button.BackgroundTransparency = 1
close_button.Image = "rbxassetid://130629964514885"

-- Capture code

local text = ""
do
	local saved_data = plugin:GetSetting("code") :: string?

	if saved_data ~= nil then
		if typeof(saved_data) ~= "table" then
			text = saved_data
		end
	else
		text = [[local Question = Can assembly be syntaxed\nprint( Question )]]
	end
end

-- End of Capture code

local TextBox = Instance.new("TextBox", MainFrame)
TextBox.BackgroundTransparency = 1
TextBox.BorderSizePixel = 0
TextBox.Size = UDim2.new(1, -20, 1, -45)
TextBox.AnchorPoint = Vector2.new(0.5, 1)
TextBox.Position = UDim2.new(0.5, 0, 1, 0)
TextBox.TextColor3 = Color3.new(1, 1, 1)
TextBox.TextXAlignment = Enum.TextXAlignment.Left
TextBox.TextYAlignment = Enum.TextYAlignment.Top
TextBox.TextSize = 16
TextBox.RichText = false
TextBox.TextWrapped = true
TextBox.Font = Enum.Font.Code
TextBox.Active = true
TextBox.MultiLine = true
TextBox.ClearTextOnFocus = false
TextBox.ShowNativeInput = true
TextBox.TextEditable = true
TextBox.Interactable = true
TextBox.Text = text

table.insert(
	Connections,
	close_button.Activated:Connect(function(_input: InputObject)
		print(DestroyAll)
		DestroyAll(TextBox.Text)
	end)
)

local SyntaxLabel = Instance.new("TextLabel", MainFrame)
SyntaxLabel.BackgroundTransparency = 1
SyntaxLabel.Size = TextBox.Size
SyntaxLabel.AnchorPoint = TextBox.AnchorPoint
SyntaxLabel.Position = TextBox.Position
SyntaxLabel.TextColor3 = Color3.new(1, 1, 1)
SyntaxLabel.TextXAlignment = TextBox.TextXAlignment
SyntaxLabel.TextYAlignment = TextBox.TextYAlignment
SyntaxLabel.TextSize = TextBox.TextSize
SyntaxLabel.RichText = true
SyntaxLabel.TextWrapped = TextBox.TextWrapped
SyntaxLabel.Font = TextBox.Font
SyntaxLabel.TextTransparency = 1
SyntaxLabel.Text = luauSyntaxHighlighter(text)

table.insert(
	Connections,
	TextBox:GetPropertyChangedSignal("Text"):Connect(function()
		SyntaxLabel.Text = luauSyntaxHighlighter(TextBox.Text)
	end)
)

local ActionBar = Instance.new("Frame", MainFrame)
ActionBar.BackgroundTransparency = 1
ActionBar.Size = UDim2.new(1, -20, 0, 40)
ActionBar.AnchorPoint = Vector2.new(1, 0)
ActionBar.Position = UDim2.new(1, 0, 0, 0)

local UIListLayout = Instance.new("UIListLayout", ActionBar)
UIListLayout.Padding = UDim.new(0, 10)
UIListLayout.FillDirection = Enum.FillDirection.Horizontal
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center

local FileFrame = Instance.new("TextButton")
FileFrame.Name = "FileButton"
FileFrame.AutoButtonColor = false
FileFrame.Position = UDim2.fromOffset(0, 0)
FileFrame.Size = UDim2.fromOffset(52, 24)
FileFrame.BackgroundColor3 = Color3.fromRGB(55, 55, 71)
FileFrame.BackgroundTransparency = 1
FileFrame.BorderSizePixel = 0
FileFrame.AutoButtonColor = true
FileFrame.Text = "File"
FileFrame.TextColor3 = Color3.fromRGB(225, 225, 235)
FileFrame.TextSize = 13
FileFrame.Font = Enum.Font.Code
FileFrame.Parent = ActionBar

FileFrame.MouseEnter:Connect(function()
	FileFrame.BackgroundTransparency = 0.5
end)

FileFrame.MouseLeave:Connect(function()
	FileFrame.BackgroundTransparency = 1
end)

local function external_file(text_box: TextBox)
	local file = StudioService:PromptImportFileAsync()
	if file == nil then
		print("No file selected")
		return
	end

	local success, result = pcall(function()
		local importedFile = file :: File
		return importedFile:GetBinaryContents()
	end)

	if not success then
		warn("Failed to read file:", result)
		return
	end

	if result:len() >= 200000 then
		result = result:sub(1, 200000 - 1)
	end

	text_box.Text = result
end

local count = 0
FileFrame.MouseButton1Click:Connect(function()
	count += 1

	if count % 2 == 0 then
		if Utils.cache["OptionCool"] then
			Utils.cache["OptionCool"]:Destroy()
			return
		end
	end

	local options = {
		{
			text = "Hello world",
			callback = function()
				print("hello world")
			end,
		},
		{
			text = "Open External File",
			callback = function()
				external_file(TextBox)
			end,
		},
		{
			text = "Clear (Ctrl + L)",
			callback = function()
				TextBox.Text = ""
			end,
		},
	}

	local frame = createOptions(ScreenGui, options)
	local xRatio = (FileFrame.AbsolutePosition.X + FileFrame.AbsoluteSize.X / 2) / ScreenGui.AbsoluteSize.X
	local yRation = (FileFrame.AbsolutePosition.Y + FileFrame.AbsoluteSize.Y) / ScreenGui.AbsoluteSize.Y

	frame.Position = UDim2.fromScale(xRatio, yRation)
end)

-- End of UI Build

local DEBOUNCES = {
	["RUN"] = false,
	["PREVIEW"] = false,
}

table.insert(
	Connections,
	RunService.RenderStepped:Connect(function()
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and UserInputService:IsKeyDown(Enum.KeyCode.R) then
			local function releaseRunDebounce()
				task.delay(0.5, function()
					DEBOUNCES["RUN"] = false
				end)
			end

			if DEBOUNCES["RUN"] or not Utils.state.can_run then
				return
			end

			DEBOUNCES["RUN"] = true

			local source_code = TextBox.Text

			local m = source_code:match("^%s*(.-)%s*$")
			if m == "clear" then
				LogService:ClearOutput()
				releaseRunDebounce()
				return
			end

			local fn, err_msg = loadstring(source_code)
			if not fn then
				warn("Compile Error: " .. tostring(err_msg))
				releaseRunDebounce()
				return
			end

			local success, result = pcall(fn)
			if not success then
				warn("Runtime Error: " .. tostring(result))
			elseif result ~= nil then
				print(result)
			end

			releaseRunDebounce()
		elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and UserInputService:IsKeyDown(Enum.KeyCode.O) then
			if DEBOUNCES["PREVIEW"] or not Utils.state.can_preview then
				return
			end
			DEBOUNCES["PREVIEW"] = true
			Utils.state.PreviewMode = not Utils.state.PreviewMode

			update_preview(SyntaxLabel, TextBox)

			task.delay(0.5, function()
				DEBOUNCES["PREVIEW"] = false
			end)
		end
	end)
)

plugin.Unloading:Connect(function()
	DestroyAll(TextBox.Text)
end)