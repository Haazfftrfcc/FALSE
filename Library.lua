--[[
    Obsidian + Linoria Border UI Library (Mobile & Executor Ready)
    - Outer & Inner Linoria-style Black/Gray Borders
    - Top Main Tab Bar with Emoji/Icon + Live Emoji Color Sync
    - Groupboxes with 250x250 Default Size & Linoria Borders
    - Full Controls: Label, Button, Toggle, Slider, Dropdown, Input, Keybind, ColorPicker
    - Animated Mobile Open/Close Toggle Button (Color synced with Accent / Emoji / Custom)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

local Library = {
    Version = "2.4.0-ObsidianLinoria",
    Flags = {},
    Signals = {},
    Theme = {
        BackgroundColor = Color3.fromRGB(16, 16, 20),
        SecondaryColor = Color3.fromRGB(22, 22, 28),
        GroupboxColor = Color3.fromRGB(19, 19, 24),
        ElementColor = Color3.fromRGB(27, 27, 34),
        AccentColor = Color3.fromRGB(88, 101, 242),
        FontColor = Color3.fromRGB(238, 238, 245),
        MutedTextColor = Color3.fromRGB(150, 152, 166),
        OutlineOuter = Color3.fromRGB(8, 8, 10),
        OutlineGray = Color3.fromRGB(54, 54, 62),
        OutlineInner = Color3.fromRGB(28, 28, 34),
        EmojiColor = Color3.fromRGB(130, 170, 255),
        MobileToggleColor = Color3.fromRGB(88, 101, 242),
        MobileToggleTextColor = Color3.fromRGB(255, 255, 255),
        SyncEmojiWithAccent = false,
        SyncMobileToggleWithAccent = true,
        Font = Enum.Font.GothamMedium,
        BoldFont = Enum.Font.GothamBold,
        MonoFont = Enum.Font.RobotoMono,
    },
    _Registry = {
        Backgrounds = {},
        Secondaries = {},
        Groupboxes = {},
        Elements = {},
        Accents = {},
        Fonts = {},
        MutedFonts = {},
        OuterBorders = {},
        GrayBorders = {},
        InnerBorders = {},
        Emojis = {},
        MobileToggles = {},
        ToggleIndicators = {},
        SliderFills = {},
    },
    _Windows = {},
    _KeybindListeners = {},
    _ActiveDropdownClose = nil,
    _ActiveColorPickerClose = nil,
    _ScreenGui = nil,
    _MobileGui = nil,
    _MobileButton = nil,
    _MobileRing = nil,
    _MobileLabel = nil,
    _UIScale = nil,
}

Library.__index = Library

-- ============================================================================
-- UTILITY & EXECUTOR COMPATIBILITY HELPERS
-- ============================================================================

local function SafeParentGui(gui)
    local ok = pcall(function()
        if gethui then
            gui.Parent = gethui()
            return
        end
        gui.Parent = CoreGui
    end)
    if not ok or not gui.Parent then
        local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if playerGui then
            gui.Parent = playerGui
        end
    end
end

local function CreateInstance(className, props, children)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then
            inst[k] = v
        end
    end
    for _, child in ipairs(children or {}) do
        if typeof(child) == "Instance" then
            child.Parent = inst
        end
    end
    if props and props.Parent then
        inst.Parent = props.Parent
    end
    return inst
end

local function Tween(inst, duration, goal, style, dir)
    if not inst or not inst.Parent then return end
    local info = TweenInfo.new(
        duration or 0.16,
        style or Enum.EasingStyle.Quad,
        dir or Enum.EasingDirection.Out
    )
    local tween = TweenService:Create(inst, info, goal)
    tween:Play()
    return tween
end

local function RegisterSignal(conn)
    table.insert(Library.Signals, conn)
    return conn
end

local function ClampColor(c)
    return Color3.new(
        math.clamp(c.R, 0, 1),
        math.clamp(c.G, 0, 1),
        math.clamp(c.B, 0, 1)
    )
end

local function ColorToHex(c)
    return string.format(
        "%02X%02X%02X",
        math.round(c.R * 255),
        math.round(c.G * 255),
        math.round(c.B * 255)
    )
end

local function HexToColor(hex)
    hex = tostring(hex or ""):gsub("#", "")
    if #hex ~= 6 then
        return Color3.fromRGB(255, 255, 255)
    end
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 255
    local b = tonumber(hex:sub(5, 6), 16) or 255
    return Color3.fromRGB(r, g, b)
end

local function IsMobileDevice()
    return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function MakeDraggable(dragHandle, targetFrame)
    local dragging = false
    local dragInput = nil
    local dragStart = Vector2.zero
    local startPos = targetFrame.Position

    RegisterSignal(dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
            dragInput = input

            local endedConn
            endedConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if endedConn then
                        endedConn:Disconnect()
                    end
                end
            end)
        end
    end))

    RegisterSignal(dragHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    RegisterSignal(UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))
end

-- ============================================================================
-- LINORIA-STYLE OBSIDIAN BORDER SYSTEM
-- ============================================================================

--[[
    Applies LinoriaLib-inspired double/triple frame borders:
    Outer Black (#08080a) -> Middle Gray (#36363e) -> Inner Dark (#1c1c22)
]]
function Library:ApplyLinoriaBorder(target, options)
    options = options or {}
    local cornerRadius = options.CornerRadius or 0
    local showInner = (options.Inner ~= false)

    local outerStroke = CreateInstance("UIStroke", {
        Name = "LinoriaOuterBlack",
        Color = self.Theme.OutlineOuter,
        Thickness = options.OuterThickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = target,
    })
    table.insert(self._Registry.OuterBorders, outerStroke)

    local grayWrapper = CreateInstance("Frame", {
        Name = "LinoriaGrayBorderFrame",
        Size = UDim2.new(1, 4, 1, 4),
        Position = UDim2.new(0, -2, 0, -2),
        BackgroundTransparency = 1,
        ZIndex = math.max(1, (target.ZIndex or 1) - 1),
        Parent = target,
    })

    if cornerRadius > 0 then
        CreateInstance("UICorner", { CornerRadius = UDim.new(0, cornerRadius + 1), Parent = grayWrapper })
    end

    local grayStroke = CreateInstance("UIStroke", {
        Name = "LinoriaMiddleGray",
        Color = self.Theme.OutlineGray,
        Thickness = options.GrayThickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = grayWrapper,
    })
    table.insert(self._Registry.GrayBorders, grayStroke)

    local innerStroke = nil
    if showInner then
        innerStroke = CreateInstance("UIStroke", {
            Name = "LinoriaInnerLine",
            Color = self.Theme.OutlineInner,
            Thickness = options.InnerThickness or 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Inset,
            Parent = target,
        })
        table.insert(self._Registry.InnerBorders, innerStroke)
    end

    return {
        Outer = outerStroke,
        GrayWrapper = grayWrapper,
        Gray = grayStroke,
        Inner = innerStroke,
    }
end

function Library:GetEffectiveEmojiColor()
    if self.Theme.SyncEmojiWithAccent then
        return self.Theme.AccentColor
    end
    return self.Theme.EmojiColor
end

function Library:GetEffectiveMobileToggleColor()
    if self.Theme.SyncMobileToggleWithAccent then
        return self.Theme.AccentColor
    end
    return self.Theme.MobileToggleColor
end

function Library:UpdateTheme(newValues)
    for k, v in pairs(newValues or {}) do
        self.Theme[k] = v
    end

    for _, obj in ipairs(self._Registry.Backgrounds) do
        if obj and obj.Parent then
            obj.BackgroundColor3 = self.Theme.BackgroundColor
        end
    end

    for _, obj in ipairs(self._Registry.Secondaries) do
        if obj and obj.Parent then
            obj.BackgroundColor3 = self.Theme.SecondaryColor
        end
    end

    for _, obj in ipairs(self._Registry.Groupboxes) do
        if obj and obj.Parent then
            obj.BackgroundColor3 = self.Theme.GroupboxColor
        end
    end

    for _, obj in ipairs(self._Registry.Elements) do
        if obj and obj.Parent then
            obj.BackgroundColor3 = self.Theme.ElementColor
        end
    end

    for _, item in ipairs(self._Registry.Accents) do
        if item.Instance and item.Instance.Parent then
            item.Instance[item.Prop] = self.Theme.AccentColor
        end
    end

    for _, obj in ipairs(self._Registry.Fonts) do
        if obj and obj.Parent then
            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                obj.TextColor3 = self.Theme.FontColor
            end
        end
    end

    for _, obj in ipairs(self._Registry.MutedFonts) do
        if obj and obj.Parent then
            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                obj.TextColor3 = self.Theme.MutedTextColor
            end
        end
    end

    for _, stroke in ipairs(self._Registry.OuterBorders) do
        if stroke and stroke.Parent then
            stroke.Color = self.Theme.OutlineOuter
        end
    end

    for _, stroke in ipairs(self._Registry.GrayBorders) do
        if stroke and stroke.Parent then
            stroke.Color = self.Theme.OutlineGray
        end
    end

    for _, stroke in ipairs(self._Registry.InnerBorders) do
        if stroke and stroke.Parent then
            stroke.Color = self.Theme.OutlineInner
        end
    end

    local emojiColor = self:GetEffectiveEmojiColor()
    for _, lbl in ipairs(self._Registry.Emojis) do
        if lbl and lbl.Parent then
            Tween(lbl, 0.15, { TextColor3 = emojiColor })
        end
    end

    self:RefreshMobileToggleVisuals()
end

function Library:SetEmojiColor(color)
    if typeof(color) == "Color3" then
        self.Theme.EmojiColor = color
        local effective = self:GetEffectiveEmojiColor()
        for _, lbl in ipairs(self._Registry.Emojis) do
            if lbl and lbl.Parent then
                Tween(lbl, 0.15, { TextColor3 = effective })
            end
        end
    end
end

function Library:SetMobileToggleColor(color)
    if typeof(color) == "Color3" then
        self.Theme.MobileToggleColor = color
        self:RefreshMobileToggleVisuals()
    end
end

function Library:RefreshMobileToggleVisuals()
    local toggleColor = self:GetEffectiveMobileToggleColor()
    local isOpen = self:IsAnyWindowVisible()

    for _, item in ipairs(self._Registry.MobileToggles) do
        if item.Frame and item.Frame.Parent then
            local targetColor = isOpen and toggleColor or Color3.fromRGB(
                math.clamp(toggleColor.R * 255 * 0.65, 25, 255),
                math.clamp(toggleColor.G * 255 * 0.65, 25, 255),
                math.clamp(toggleColor.B * 255 * 0.65, 25, 255)
            )
            Tween(item.Frame, 0.18, { BackgroundColor3 = targetColor })
        end
        if item.Stroke and item.Stroke.Parent then
            Tween(item.Stroke, 0.18, {
                Color = isOpen and Color3.fromRGB(235, 238, 255) or toggleColor
            })
        end
        if item.Badge and item.Badge.Parent then
            item.Badge.BackgroundColor3 = toggleColor
        end
    end
end

function Library:IsAnyWindowVisible()
    for _, win in ipairs(self._Windows) do
        if win.Root and win.Root.Visible then
            return true
        end
    end
    return false
end

function Library:ToggleVisibility(forceState)
    local nextState
    if typeof(forceState) == "boolean" then
        nextState = forceState
    else
        nextState = not self:IsAnyWindowVisible()
    end

    if self._ActiveDropdownClose then
        pcall(self._ActiveDropdownClose)
        self._ActiveDropdownClose = nil
    end
    if self._ActiveColorPickerClose then
        pcall(self._ActiveColorPickerClose)
        self._ActiveColorPickerClose = nil
    end

    for _, win in ipairs(self._Windows) do
        if win.Root then
            if nextState then
                win.Root.Visible = true
                win.Root.Size = UDim2.new(
                    win.TargetSize.X.Scale,
                    win.TargetSize.X.Offset,
                    0,
                    12
                )
                Tween(win.Root, 0.22, { Size = win.TargetSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            else
                local shrink = Tween(win.Root, 0.16, {
                    Size = UDim2.new(win.TargetSize.X.Scale, win.TargetSize.X.Offset, 0, 8)
                }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                if shrink then
                    shrink.Completed:Once(function()
                        if not self:IsAnyWindowVisible() and win.Root then
                            win.Root.Visible = false
                            win.Root.Size = win.TargetSize
                        end
                    end)
                else
                    win.Root.Visible = false
                end
            end
        end
    end

    if self._MobileButton then
        Tween(self._MobileButton, 0.15, {
            Size = nextState and UDim2.fromOffset(50, 50) or UDim2.fromOffset(46, 46)
        })
    end
    if self._MobileLabel then
        self._MobileLabel.Text = nextState and "✕" or "⚡"
        Tween(self._MobileLabel, 0.15, {
            Rotation = nextState and 90 or 0
        })
    end

    self:RefreshMobileToggleVisuals()
end

-- ============================================================================
-- MOBILE FLOATING TOGGLE BUTTON (STYLISH OPEN / CLOSE)
-- ============================================================================

function Library:CreateMobileToggle(options)
    options = options or {}
    if self._MobileGui and self._MobileGui.Parent then
        return self._MobileButton
    end

    local mobileGui = CreateInstance("ScreenGui", {
        Name = "ObsidianLinoriaMobileToggleGui",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 9999,
    })
    SafeParentGui(mobileGui)
    self._MobileGui = mobileGui

    local initColor = self:GetEffectiveMobileToggleColor()

    local holder = CreateInstance("Frame", {
        Name = "MobileToggleHolder",
        Size = UDim2.fromOffset(54, 54),
        Position = options.Position or UDim2.new(0, 18, 0.5, -27),
        BackgroundTransparency = 1,
        Parent = mobileGui,
    })

    local pulseRing = CreateInstance("Frame", {
        Name = "PulseRing",
        Size = UDim2.new(1, 8, 1, 8),
        Position = UDim2.fromOffset(-4, -4),
        BackgroundTransparency = 1,
        Parent = holder,
    })
    CreateInstance("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pulseRing })
    local ringStroke = CreateInstance("UIStroke", {
        Color = initColor,
        Thickness = 1.5,
        Transparency = 0.45,
        Parent = pulseRing,
    })

    local btn = CreateInstance("TextButton", {
        Name = "MobileToggleButton",
        Size = UDim2.fromOffset(48, 48),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = initColor,
        Text = "",
        AutoButtonColor = false,
        Parent = holder,
    })
    CreateInstance("UICorner", { CornerRadius = UDim.new(0, 12), Parent = btn })

    local btnStroke = CreateInstance("UIStroke", {
        Color = Color3.fromRGB(230, 235, 255),
        Thickness = 1.5,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = btn,
    })

    local outerBlack = CreateInstance("UIStroke", {
        Color = self.Theme.OutlineOuter,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = btn,
    })
    table.insert(self._Registry.OuterBorders, outerBlack)

    local iconLabel = CreateInstance("TextLabel", {
        Name = "IconGlyph",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "✕",
        TextColor3 = self.Theme.MobileToggleTextColor,
        TextSize = 20,
        Font = self.Theme.BoldFont,
        Parent = btn,
    })

    local statusBadge = CreateInstance("Frame", {
        Name = "StatusDot",
        Size = UDim2.fromOffset(10, 10),
        Position = UDim2.new(1, -8, 0, -2),
        BackgroundColor3 = initColor,
        Parent = holder,
    })
    CreateInstance("UICorner", { CornerRadius = UDim.new(1, 0), Parent = statusBadge })
    CreateInstance("UIStroke", {
        Color = Color3.fromRGB(12, 12, 16),
        Thickness = 2,
        Parent = statusBadge,
    })

    table.insert(self._Registry.MobileToggles, {
        Frame = btn,
        Stroke = btnStroke,
        Badge = statusBadge,
    })

    MakeDraggable(btn, holder)

    local pressStartPos = nil
    local pressStartTime = 0

    RegisterSignal(btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            pressStartPos = input.Position
            pressStartTime = os.clock()
            Tween(btn, 0.1, { Size = UDim2.fromOffset(42, 42) })
            Tween(ringStroke, 0.15, { Transparency = 0.1, Thickness = 2.2 })
        end
    end))

    RegisterSignal(btn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            Tween(btn, 0.14, { Size = UDim2.fromOffset(48, 48) })
            Tween(ringStroke, 0.2, { Transparency = 0.55, Thickness = 1.5 })

            if pressStartPos then
                local dist = (input.Position - pressStartPos).Magnitude
                local elapsed = os.clock() - pressStartTime
                if dist < 12 and elapsed < 0.6 then
                    self:ToggleVisibility()
                end
            end
            pressStartPos = nil
        end
    end))

    self._MobileButton = btn
    self._MobileRing = pulseRing
    self._MobileLabel = iconLabel
    self:RefreshMobileToggleVisuals()
    return btn
end

-- ============================================================================
-- NOTIFICATION TOASTS
-- ============================================================================

function Library:Notify(title, content, duration)
    if not self._ScreenGui or not self._ScreenGui.Parent then
        return
    end
    duration = duration or 3.5

    local holder = self._ScreenGui:FindFirstChild("NotificationHolder")
    if not holder then
        holder = CreateInstance("Frame", {
            Name = "NotificationHolder",
            Size = UDim2.new(0, 290, 1, -24),
            Position = UDim2.new(1, -304, 0, 12),
            BackgroundTransparency = 1,
            Parent = self._ScreenGui,
        })
        CreateInstance("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            Padding = UDim.new(0, 8),
            Parent = holder,
        })
    end

    local card = CreateInstance("Frame", {
        Name = "ToastCard",
        Size = UDim2.new(1, 0, 0, 62),
        BackgroundColor3 = self.Theme.SecondaryColor,
        ClipsDescendants = false,
        Parent = holder,
    })
    table.insert(self._Registry.Secondaries, card)
    self:ApplyLinoriaBorder(card, { Inner = true })

    local accentBar = CreateInstance("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = self.Theme.AccentColor,
        BorderSizePixel = 0,
        Parent = card,
    })
    table.insert(self._Registry.Accents, { Instance = accentBar, Prop = "BackgroundColor3" })

    local titleLbl = CreateInstance("TextLabel", {
        Size = UDim2.new(1, -16, 0, 20),
        Position = UDim2.fromOffset(10, 6),
        BackgroundTransparency = 1,
        Text = tostring(title or "Notification"),
        TextColor3 = self.Theme.FontColor,
        TextSize = 13,
        Font = self.Theme.BoldFont,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = card,
    })
    table.insert(self._Registry.Fonts, titleLbl)

    local descLbl = CreateInstance("TextLabel", {
        Size = UDim2.new(1, -16, 0, 28),
        Position = UDim2.fromOffset(10, 26),
        BackgroundTransparency = 1,
        Text = tostring(content or ""),
        TextColor3 = self.Theme.MutedTextColor,
        TextSize = 12,
        Font = self.Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        Parent = card,
    })
    table.insert(self._Registry.MutedFonts, descLbl)

    task.delay(duration, function()
        if card and card.Parent then
            local t = Tween(card, 0.2, { BackgroundTransparency = 1 })
            titleLbl.TextTransparency = 1
            descLbl.TextTransparency = 1
            accentBar.BackgroundTransparency = 1
            if card:FindFirstChild("LinoriaGrayBorderFrame") then
                card.LinoriaGrayBorderFrame.Visible = false
            end
            if t then
                t.Completed:Once(function()
                    if card and card.Parent then
                        card:Destroy()
                    end
                end)
            else
                card:Destroy()
            end
        end
    end)
end

-- ============================================================================
-- WINDOW, TOP MAIN TABS (WITH EMOJI) & 250x250 GROUPBOXES
-- ============================================================================

function Library:CreateWindow(config)
    config = config or {}
    local titleText = config.Title or "OBSIDIAN // LINORIA"
    local subtitleText = config.Subtitle or "Mobile & Executor UI"
    local windowSize = config.Size or UDim2.fromOffset(640, 460)
    local toggleKey = config.ToggleKey or Enum.KeyCode.RightShift

    if not self._ScreenGui or not self._ScreenGui.Parent then
        local sg = CreateInstance("ScreenGui", {
            Name = "ObsidianLinoriaMainGui",
            ResetOnSpawn = false,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            DisplayOrder = 999,
        })
        SafeParentGui(sg)
        self._ScreenGui = sg
    end

    -- Responsive scaling for smaller mobile screens
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    local scaleFactor = 1
    if viewport.X < 680 or viewport.Y < 480 then
        scaleFactor = math.clamp(math.min(viewport.X / 700, viewport.Y / 500), 0.65, 1)
    end

    local root = CreateInstance("Frame", {
        Name = "ObsidianWindow",
        Size = windowSize,
        Position = config.Position or UDim2.new(0.5, -windowSize.X.Offset / 2, 0.5, -windowSize.Y.Offset / 2),
        BackgroundColor3 = self.Theme.BackgroundColor,
        BorderSizePixel = 0,
        ClipsDescendants = false,
        Parent = self._ScreenGui,
    })
    table.insert(self._Registry.Backgrounds, root)
    self:ApplyLinoriaBorder(root, { Inner = true })

    local uiScale = CreateInstance("UIScale", {
        Scale = scaleFactor,
        Parent = root,
    })
    self._UIScale = uiScale

    -- Top Header Bar (Title + Subtitle + Minimize/Close)
    local headerHeight = 34
    local header = CreateInstance("Frame", {
        Name = "WindowHeader",
        Size = UDim2.new(1, 0, 0, headerHeight),
        BackgroundColor3 = self.Theme.SecondaryColor,
        BorderSizePixel = 0,
        Parent = root,
    })
    table.insert(self._Registry.Secondaries, header)

    local headerBottomLine = CreateInstance("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 1, -1),
        BackgroundColor3 = self.Theme.OutlineGray,
        BorderSizePixel = 0,
        Parent = header,
    })
    table.insert(self._Registry.GrayBorders, headerBottomLine)

    local accentStrip = CreateInstance("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = self.Theme.AccentColor,
        BorderSizePixel = 0,
        Parent = header,
    })
    table.insert(self._Registry.Accents, { Instance = accentStrip, Prop = "BackgroundColor3" })

    local titleLabel = CreateInstance("TextLabel", {
        Size = UDim2.new(0.55, -14, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = titleText,
        TextColor3 = self.Theme.FontColor,
        TextSize = 13,
        Font = self.Theme.BoldFont,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = header,
    })
    table.insert(self._Registry.Fonts, titleLabel)

    local subLabel = CreateInstance("TextLabel", {
        Size = UDim2.new(0.4, -36, 1, 0),
        Position = UDim2.new(0.55, 0, 0, 0),
        BackgroundTransparency = 1,
        Text = subtitleText,
        TextColor3 = self.Theme.MutedTextColor,
        TextSize = 11,
        Font = self.Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = header,
    })
    table.insert(self._Registry.MutedFonts, subLabel)

    local hideBtn = CreateInstance("TextButton", {
        Name = "HideButton",
        Size = UDim2.fromOffset(22, 22),
        Position = UDim2.new(1, -28, 0.5, -11),
        BackgroundColor3 = self.Theme.ElementColor,
        Text = "—",
        TextColor3 = self.Theme.FontColor,
        TextSize = 12,
        Font = self.Theme.BoldFont,
        AutoButtonColor = false,
        Parent = header,
    })
    table.insert(self._Registry.Elements, hideBtn)
    table.insert(self._Registry.Fonts, hideBtn)
    CreateInstance("UIStroke", { Color = self.Theme.OutlineGray, Thickness = 1, Parent = hideBtn })

    RegisterSignal(hideBtn.MouseButton1Click:Connect(function()
        self:ToggleVisibility(false)
    end))

    MakeDraggable(header, root)

    -- Top Main Tab Bar (Linoria-style at the very top under header)
    local tabBarHeight = 34
    local tabBar = CreateInstance("ScrollingFrame", {
        Name = "TopMainTabBar",
        Size = UDim2.new(1, 0, 0, tabBarHeight),
        Position = UDim2.fromOffset(0, headerHeight),
        BackgroundColor3 = self.Theme.BackgroundColor,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = self.Theme.OutlineGray,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        Parent = root,
    })
    table.insert(self._Registry.Backgrounds, tabBar)

    local tabListLayout = CreateInstance("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = tabBar,
    })
    CreateInstance("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        Parent = tabBar,
    })

    local tabBarDivider = CreateInstance("Frame", {
        Name = "TabBarBottomBorder",
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.fromOffset(0, headerHeight + tabBarHeight),
        BackgroundColor3 = self.Theme.OutlineGray,
        BorderSizePixel = 0,
        Parent = root,
    })
    table.insert(self._Registry.GrayBorders, tabBarDivider)

    -- Content Area below Top Main Tabs
    local contentContainer = CreateInstance("Frame", {
        Name = "TabContentArea",
        Size = UDim2.new(1, 0, 1, -(headerHeight + tabBarHeight + 1)),
        Position = UDim2.fromOffset(0, headerHeight + tabBarHeight + 1),
        BackgroundColor3 = self.Theme.BackgroundColor,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = root,
    })
    table.insert(self._Registry.Backgrounds, contentContainer)

    local windowObj = {
        Library = self,
        Root = root,
        TargetSize = windowSize,
        Tabs = {},
        ActiveTab = nil,
    }

    table.insert(self._Windows, windowObj)

    -- Always create mobile toggle button by default so mobile users have instant open/close
    if config.ShowMobileToggle ~= false then
        self:CreateMobileToggle({
            Position = config.MobileTogglePosition,
        })
    end

    -- Desktop toggle key
    RegisterSignal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if not gameProcessed and input.KeyCode == toggleKey then
            self:ToggleVisibility()
        end
    end))

    -- ========================================================================
    -- MAIN TAB CREATOR (TOP BAR + EMOJI + LINORIA BORDERS)
    -- ========================================================================
    function windowObj:AddTab(tabConfig)
        if type(tabConfig) == "string" then
            tabConfig = { Name = tabConfig, Emoji = "📌" }
        else
            tabConfig = tabConfig or {}
        end

        local tabName = tabConfig.Name or ("Tab " .. tostring(#self.Tabs + 1))
        local tabEmoji = tabConfig.Emoji or "✦"

        -- Main Tab Button with Linoria gray/black border
        local tabBtn = CreateInstance("TextButton", {
            Name = "MainTab_" .. tabName,
            Size = UDim2.fromOffset(122, 26),
            BackgroundColor3 = Library.Theme.SecondaryColor,
            Text = "",
            AutoButtonColor = false,
            Parent = tabBar,
        })
        table.insert(Library._Registry.Secondaries, tabBtn)

        local tabOuter = CreateInstance("UIStroke", {
            Color = Library.Theme.OutlineOuter,
            Thickness = 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = tabBtn,
        })
        table.insert(Library._Registry.OuterBorders, tabOuter)

        local tabGray = CreateInstance("UIStroke", {
            Color = Library.Theme.OutlineGray,
            Thickness = 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Inset,
            Parent = tabBtn,
        })
        table.insert(Library._Registry.GrayBorders, tabGray)

        local emojiLabel = CreateInstance("TextLabel", {
            Name = "TabEmoji",
            Size = UDim2.fromOffset(22, 1),
            Position = UDim2.new(0, 6, 0, 0),
            BackgroundTransparency = 1,
            Text = tabEmoji,
            TextColor3 = Library:GetEffectiveEmojiColor(),
            TextSize = 13,
            Font = Library.Theme.BoldFont,
            Parent = tabBtn,
        })
        table.insert(Library._Registry.Emojis, emojiLabel)

        local nameLabel = CreateInstance("TextLabel", {
            Name = "TabTitle",
            Size = UDim2.new(1, -32, 1, 0),
            Position = UDim2.fromOffset(28, 0),
            BackgroundTransparency = 1,
            Text = tabName,
            TextColor3 = Library.Theme.MutedTextColor,
            TextSize = 12,
            Font = Library.Theme.BoldFont,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = tabBtn,
        })
        table.insert(Library._Registry.MutedFonts, nameLabel)

        -- Auto-adjust tab width based on text length
        task.defer(function()
            local bounds = nameLabel.TextBounds.X
            tabBtn.Size = UDim2.fromOffset(math.clamp(bounds + 42, 92, 175), 26)
        end)

        -- Scrollable Page for this Main Tab
        local page = CreateInstance("ScrollingFrame", {
            Name = "Page_" .. tabName,
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Library.Theme.BackgroundColor,
            BorderSizePixel = 0,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = Library.Theme.OutlineGray,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            Parent = contentContainer,
        })
        table.insert(Library._Registry.Backgrounds, page)

        -- Wrapping grid/flow layout so 250x250 groupboxes arrange neatly and wrap automatically
        local gridLayout = CreateInstance("UIGridLayout", {
            CellSize = UDim2.fromOffset(250, 250),
            CellPadding = UDim2.fromOffset(14, 14),
            SortOrder = Enum.SortOrder.LayoutOrder,
            StartCorner = Enum.StartCorner.TopLeft,
            FillDirection = Enum.FillDirection.Horizontal,
            Parent = page,
        })

        CreateInstance("UIPadding", {
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12),
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 12),
            Parent = page,
        })

        local tabObj = {
            Name = tabName,
            Emoji = tabEmoji,
            Button = tabBtn,
            EmojiLabel = emojiLabel,
            NameLabel = nameLabel,
            Page = page,
            Groupboxes = {},
        }

        function tabObj:SetEmoji(newEmoji)
            self.Emoji = tostring(newEmoji or "✦")
            emojiLabel.Text = self.Emoji
        end

        function tabObj:Select()
            for _, other in ipairs(windowObj.Tabs) do
                other.Page.Visible = false
                other.NameLabel.TextColor3 = Library.Theme.MutedTextColor
                other.Button.BackgroundColor3 = Library.Theme.SecondaryColor
                local otherGray = other.Button:FindFirstChild("LinoriaMiddleGray")
                if otherGray then
                    otherGray.Color = Library.Theme.OutlineGray
                end
            end

            page.Visible = true
            nameLabel.TextColor3 = Library.Theme.FontColor
            tabBtn.BackgroundColor3 = Library.Theme.ElementColor
            tabGray.Color = Library.Theme.AccentColor
            emojiLabel.TextColor3 = Library:GetEffectiveEmojiColor()
            windowObj.ActiveTab = self
        end

        RegisterSignal(tabBtn.MouseButton1Click:Connect(function()
            tabObj:Select()
        end))

        -- ====================================================================
        -- GROUPBOX CREATOR (DEFAULT 250x250 + LINORIA GRAY/BLACK BORDERS)
        -- ====================================================================
        function tabObj:AddGroupbox(gbConfig)
            if type(gbConfig) == "string" then
                gbConfig = { Title = gbConfig }
            else
                gbConfig = gbConfig or {}
            end

            local gbTitle = gbConfig.Title or "Groupbox"
            local gbEmoji = gbConfig.Emoji or ""
            local gbSize = gbConfig.Size or UDim2.fromOffset(250, 250)

            -- Outer frame with exact default size 250x250
            local gbFrame = CreateInstance("Frame", {
                Name = "Groupbox_" .. gbTitle,
                Size = gbSize,
                BackgroundColor3 = Library.Theme.GroupboxColor,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                Parent = page,
            })
            table.insert(Library._Registry.Groupboxes, gbFrame)
            Library:ApplyLinoriaBorder(gbFrame, { Inner = true })

            -- Groupbox Top Bar with Linoria gray/black separator
            local gbHeader = CreateInstance("Frame", {
                Name = "GroupboxHeader",
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundColor3 = Library.Theme.SecondaryColor,
                BorderSizePixel = 0,
                Parent = gbFrame,
            })
            table.insert(Library._Registry.Secondaries, gbHeader)

            local gbHeaderAccent = CreateInstance("Frame", {
                Size = UDim2.new(1, 0, 0, 1),
                Position = UDim2.new(0, 0, 1, -1),
                BackgroundColor3 = Library.Theme.OutlineGray,
                BorderSizePixel = 0,
                Parent = gbHeader,
            })
            table.insert(Library._Registry.GrayBorders, gbHeaderAccent)

            local gbTitleText = (gbEmoji ~= "" and (gbEmoji .. "  ") or "") .. gbTitle
            local gbTitleLabel = CreateInstance("TextLabel", {
                Size = UDim2.new(1, -12, 1, 0),
                Position = UDim2.fromOffset(8, 0),
                BackgroundTransparency = 1,
                Text = gbTitleText,
                TextColor3 = Library.Theme.FontColor,
                TextSize = 12,
                Font = Library.Theme.BoldFont,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = gbHeader,
            })
            table.insert(Library._Registry.Fonts, gbTitleLabel)

            if gbEmoji ~= "" then
                table.insert(Library._Registry.Emojis, gbTitleLabel)
            end

            -- Inner scrollable list for elements inside 250x250 groupbox
            local gbBody = CreateInstance("ScrollingFrame", {
                Name = "GroupboxContent",
                Size = UDim2.new(1, -8, 1, -32),
                Position = UDim2.fromOffset(4, 28),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = Library.Theme.OutlineGray,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                Parent = gbFrame,
            })

            CreateInstance("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
                Parent = gbBody,
            })

            CreateInstance("UIPadding", {
                PaddingTop = UDim.new(0, 2),
                PaddingBottom = UDim.new(0, 4),
                PaddingLeft = UDim.new(0, 2),
                PaddingRight = UDim.new(0, 2),
                Parent = gbBody,
            })

            local gbObj = {
                Title = gbTitle,
                Frame = gbFrame,
                Body = gbBody,
                Controls = {},
            }

            local function WrapElementWithLinoriaLine(elFrame)
                CreateInstance("UIStroke", {
                    Color = Library.Theme.OutlineOuter,
                    Thickness = 1,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                    Parent = elFrame,
                })
                local innerLine = CreateInstance("UIStroke", {
                    Color = Library.Theme.OutlineGray,
                    Thickness = 1,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Inset,
                    Parent = elFrame,
                })
                table.insert(Library._Registry.GrayBorders, innerLine)
            end

            -- 1. LABEL
            function gbObj:AddLabel(text)
                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, 0, 0, 20),
                    BackgroundTransparency = 1,
                    Text = tostring(text or ""),
                    TextColor3 = Library.Theme.MutedTextColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextWrapped = true,
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.MutedFonts, lbl)
                return {
                    SetText = function(_, t)
                        lbl.Text = tostring(t or "")
                    end,
                }
            end

            -- 2. BUTTON
            function gbObj:AddButton(btnConfig)
                if type(btnConfig) == "function" then
                    btnConfig = { Text = "Button", Callback = btnConfig }
                end
                btnConfig = btnConfig or {}

                local btn = CreateInstance("TextButton", {
                    Size = UDim2.new(1, 0, 0, 26),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Text = btnConfig.Text or "Button",
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 12,
                    Font = Library.Theme.BoldFont,
                    AutoButtonColor = false,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, btn)
                table.insert(Library._Registry.Fonts, btn)
                WrapElementWithLinoriaLine(btn)

                RegisterSignal(btn.MouseEnter:Connect(function()
                    Tween(btn, 0.12, { BackgroundColor3 = Library.Theme.AccentColor })
                end))
                RegisterSignal(btn.MouseLeave:Connect(function()
                    Tween(btn, 0.12, { BackgroundColor3 = Library.Theme.ElementColor })
                end))
                RegisterSignal(btn.MouseButton1Click:Connect(function()
                    if type(btnConfig.Callback) == "function" then
                        task.spawn(btnConfig.Callback)
                    end
                end))

                return {
                    SetText = function(_, txt)
                        btn.Text = tostring(txt)
                    end,
                }
            end

            -- 3. TOGGLE
            function gbObj:AddToggle(flag, tglConfig)
                tglConfig = tglConfig or {}
                local state = (tglConfig.Default == true)
                Library.Flags[flag] = state

                local row = CreateInstance("TextButton", {
                    Size = UDim2.new(1, 0, 0, 26),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Text = "",
                    AutoButtonColor = false,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, row)
                WrapElementWithLinoriaLine(row)

                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, -38, 1, 0),
                    Position = UDim2.fromOffset(8, 0),
                    BackgroundTransparency = 1,
                    Text = tglConfig.Text or flag,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 12,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = row,
                })
                table.insert(Library._Registry.Fonts, lbl)

                local box = CreateInstance("Frame", {
                    Size = UDim2.fromOffset(16, 16),
                    Position = UDim2.new(1, -23, 0.5, -8),
                    BackgroundColor3 = state and Library.Theme.AccentColor or Library.Theme.BackgroundColor,
                    Parent = row,
                })
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = box })

                local checkMark = CreateInstance("TextLabel", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    Text = state and "✓" or "",
                    TextColor3 = Color3.fromRGB(255, 255, 255),
                    TextSize = 12,
                    Font = Library.Theme.BoldFont,
                    Parent = box,
                })

                table.insert(Library._Registry.ToggleIndicators, {
                    Box = box,
                    GetState = function() return state end,
                })

                local function ApplyState(val, fireCallback)
                    state = (val == true)
                    Library.Flags[flag] = state
                    Tween(box, 0.14, {
                        BackgroundColor3 = state and Library.Theme.AccentColor or Library.Theme.BackgroundColor
                    })
                    checkMark.Text = state and "✓" or ""
                    if fireCallback and type(tglConfig.Callback) == "function" then
                        task.spawn(tglConfig.Callback, state)
                    end
                end

                RegisterSignal(row.MouseButton1Click:Connect(function()
                    ApplyState(not state, true)
                end))

                local api = {
                    SetValue = function(_, val) ApplyState(val, true) end,
                    GetValue = function() return state end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            -- 4. SLIDER
            function gbObj:AddSlider(flag, sldConfig)
                sldConfig = sldConfig or {}
                local minVal = sldConfig.Min or 0
                local maxVal = sldConfig.Max or 100
                local decimals = sldConfig.Decimals or 0
                local suffix = sldConfig.Suffix or ""
                local current = math.clamp(sldConfig.Default or minVal, minVal, maxVal)
                Library.Flags[flag] = current

                local container = CreateInstance("Frame", {
                    Size = UDim2.new(1, 0, 0, 38),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, container)
                WrapElementWithLinoriaLine(container)

                local titleLbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(0.65, -8, 0, 18),
                    Position = UDim2.fromOffset(8, 2),
                    BackgroundTransparency = 1,
                    Text = sldConfig.Text or flag,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = container,
                })
                table.insert(Library._Registry.Fonts, titleLbl)

                local valLbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(0.35, -8, 0, 18),
                    Position = UDim2.new(0.65, 0, 0, 2),
                    BackgroundTransparency = 1,
                    Text = tostring(current) .. suffix,
                    TextColor3 = Library.Theme.MutedTextColor,
                    TextSize = 11,
                    Font = Library.Theme.MonoFont,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    Parent = container,
                })
                table.insert(Library._Registry.MutedFonts, valLbl)

                local track = CreateInstance("Frame", {
                    Size = UDim2.new(1, -16, 0, 8),
                    Position = UDim2.fromOffset(8, 23),
                    BackgroundColor3 = Library.Theme.BackgroundColor,
                    Parent = container,
                })
                table.insert(Library._Registry.Backgrounds, track)
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = track })

                local fill = CreateInstance("Frame", {
                    Size = UDim2.fromScale((current - minVal) / math.max(1e-5, maxVal - minVal), 1),
                    BackgroundColor3 = Library.Theme.AccentColor,
                    BorderSizePixel = 0,
                    Parent = track,
                })
                table.insert(Library._Registry.SliderFills, fill)

                local function RoundValue(raw)
                    local mult = 10 ^ decimals
                    return math.round(raw * mult) / mult
                end

                local function SetSliderValue(raw, fireCallback)
                    local clamped = math.clamp(RoundValue(raw), minVal, maxVal)
                    current = clamped
                    Library.Flags[flag] = current
                    local ratio = (current - minVal) / math.max(1e-5, maxVal - minVal)
                    fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
                    valLbl.Text = tostring(current) .. suffix
                    if fireCallback and type(sldConfig.Callback) == "function" then
                        task.spawn(sldConfig.Callback, current)
                    end
                end

                local sliding = false
                local function UpdateFromInput(input)
                    local absPos = track.AbsolutePosition.X
                    local absSize = math.max(1, track.AbsoluteSize.X)
                    local alpha = math.clamp((input.Position.X - absPos) / absSize, 0, 1)
                    SetSliderValue(minVal + (maxVal - minVal) * alpha, true)
                end

                RegisterSignal(track.InputBegan:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                        sliding = true
                        UpdateFromInput(input)
                    end
                end))

                RegisterSignal(UserInputService.InputChanged:Connect(function(input)
                    if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                        UpdateFromInput(input)
                    end
                end))

                RegisterSignal(UserInputService.InputEnded:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                        sliding = false
                    end
                end))

                local api = {
                    SetValue = function(_, v) SetSliderValue(tonumber(v) or minVal, true) end,
                    GetValue = function() return current end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            -- 5. DROPDOWN (SINGLE OR MULTI SELECT)
            function gbObj:AddDropdown(flag, ddConfig)
                ddConfig = ddConfig or {}
                local items = ddConfig.Values or {}
                local multi = (ddConfig.Multi == true)
                local selected = multi and {} or (ddConfig.Default or items[1] or "")
                if multi and type(ddConfig.Default) == "table" then
                    for _, v in ipairs(ddConfig.Default) do
                        selected[v] = true
                    end
                end
                Library.Flags[flag] = multi and selected or selected

                local frame = CreateInstance("Frame", {
                    Size = UDim2.new(1, 0, 0, 42),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, frame)
                WrapElementWithLinoriaLine(frame)

                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, -12, 0, 16),
                    Position = UDim2.fromOffset(8, 2),
                    BackgroundTransparency = 1,
                    Text = ddConfig.Text or flag,
                    TextColor3 = Library.Theme.MutedTextColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = frame,
                })
                table.insert(Library._Registry.MutedFonts, lbl)

                local function FormatSelectedText()
                    if multi then
                        local list = {}
                        for k, active in pairs(selected) do
                            if active then table.insert(list, tostring(k)) end
                        end
                        return #list > 0 and table.concat(list, ", ") or "None"
                    end
                    return tostring(selected ~= "" and selected or "None")
                end

                local dropBtn = CreateInstance("TextButton", {
                    Size = UDim2.new(1, -14, 0, 19),
                    Position = UDim2.fromOffset(7, 20),
                    BackgroundColor3 = Library.Theme.BackgroundColor,
                    Text = FormatSelectedText() .. "  ▼",
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    AutoButtonColor = false,
                    Parent = frame,
                })
                table.insert(Library._Registry.Backgrounds, dropBtn)
                table.insert(Library._Registry.Fonts, dropBtn)
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = dropBtn })

                local popup = nil
                local function ClosePopup()
                    if popup and popup.Parent then
                        popup:Destroy()
                    end
                    popup = nil
                end

                local function RebuildList(newValues)
                    items = newValues or {}
                    dropBtn.Text = FormatSelectedText() .. "  ▼"
                end

                RegisterSignal(dropBtn.MouseButton1Click:Connect(function()
                    if popup and popup.Parent then
                        ClosePopup()
                        return
                    end
                    if Library._ActiveDropdownClose then
                        pcall(Library._ActiveDropdownClose)
                    end

                    popup = CreateInstance("ScrollingFrame", {
                        Name = "DropdownPopup",
                        Size = UDim2.fromOffset(math.max(160, dropBtn.AbsoluteSize.X), math.min(140, math.max(28, #items * 24 + 6))),
                        Position = UDim2.fromOffset(dropBtn.AbsolutePosition.X, dropBtn.AbsolutePosition.Y + dropBtn.AbsoluteSize.Y + 2),
                        BackgroundColor3 = Library.Theme.SecondaryColor,
                        ScrollBarThickness = 3,
                        CanvasSize = UDim2.new(0, 0, 0, 0),
                        AutomaticCanvasSize = Enum.AutomaticSize.Y,
                        ZIndex = 200,
                        Parent = Library._ScreenGui,
                    })
                    Library:ApplyLinoriaBorder(popup, { Inner = false })
                    CreateInstance("UIListLayout", {
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, 2),
                        Parent = popup,
                    })
                    CreateInstance("UIPadding", {
                        PaddingTop = UDim.new(0, 3),
                        PaddingBottom = UDim.new(0, 3),
                        PaddingLeft = UDim.new(0, 3),
                        PaddingRight = UDim.new(0, 3),
                        Parent = popup,
                    })

                    for _, item in ipairs(items) do
                        local itemStr = tostring(item)
                        local isPicked = multi and (selected[itemStr] == true) or (tostring(selected) == itemStr)
                        local optBtn = CreateInstance("TextButton", {
                            Size = UDim2.new(1, 0, 0, 22),
                            BackgroundColor3 = isPicked and Library.Theme.AccentColor or Library.Theme.ElementColor,
                            Text = itemStr,
                            TextColor3 = Library.Theme.FontColor,
                            TextSize = 11,
                            Font = Library.Theme.Font,
                            AutoButtonColor = false,
                            ZIndex = 201,
                            Parent = popup,
                        })
                        RegisterSignal(optBtn.MouseButton1Click:Connect(function()
                            if multi then
                                selected[itemStr] = not (selected[itemStr] == true)
                                Library.Flags[flag] = selected
                            else
                                selected = itemStr
                                Library.Flags[flag] = selected
                            end
                            dropBtn.Text = FormatSelectedText() .. "  ▼"
                            if type(ddConfig.Callback) == "function" then
                                task.spawn(ddConfig.Callback, selected)
                            end
                            if not multi then
                                ClosePopup()
                            else
                                optBtn.BackgroundColor3 = selected[itemStr] and Library.Theme.AccentColor or Library.Theme.ElementColor
                            end
                        end))
                    end

                    Library._ActiveDropdownClose = ClosePopup
                end))

                local api = {
                    SetValue = function(_, val)
                        if multi and type(val) == "table" then
                            selected = {}
                            for _, v in ipairs(val) do selected[tostring(v)] = true end
                        else
                            selected = tostring(val or "")
                        end
                        Library.Flags[flag] = selected
                        dropBtn.Text = FormatSelectedText() .. "  ▼"
                        if type(ddConfig.Callback) == "function" then
                            task.spawn(ddConfig.Callback, selected)
                        end
                    end,
                    Refresh = function(_, newVals, keepCurrent)
                        RebuildList(newVals)
                        if not keepCurrent and not multi then
                            selected = newVals[1] or ""
                            Library.Flags[flag] = selected
                            dropBtn.Text = FormatSelectedText() .. "  ▼"
                        end
                    end,
                    GetValue = function() return selected end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            -- 6. INPUT TEXTBOX
            function gbObj:AddInput(flag, inpConfig)
                inpConfig = inpConfig or {}
                local currentText = tostring(inpConfig.Default or "")
                Library.Flags[flag] = currentText

                local frame = CreateInstance("Frame", {
                    Size = UDim2.new(1, 0, 0, 42),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, frame)
                WrapElementWithLinoriaLine(frame)

                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, -12, 0, 16),
                    Position = UDim2.fromOffset(8, 2),
                    BackgroundTransparency = 1,
                    Text = inpConfig.Text or flag,
                    TextColor3 = Library.Theme.MutedTextColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = frame,
                })
                table.insert(Library._Registry.MutedFonts, lbl)

                local box = CreateInstance("TextBox", {
                    Size = UDim2.new(1, -14, 0, 19),
                    Position = UDim2.fromOffset(7, 20),
                    BackgroundColor3 = Library.Theme.BackgroundColor,
                    Text = currentText,
                    PlaceholderText = inpConfig.Placeholder or "Enter text...",
                    PlaceholderColor3 = Library.Theme.MutedTextColor,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    ClearTextOnFocus = inpConfig.ClearTextOnFocus == true,
                    Parent = frame,
                })
                table.insert(Library._Registry.Backgrounds, box)
                table.insert(Library._Registry.Fonts, box)
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = box })

                RegisterSignal(box.FocusLost:Connect(function(enterPressed)
                    currentText = box.Text
                    Library.Flags[flag] = currentText
                    if type(inpConfig.Callback) == "function" then
                        task.spawn(inpConfig.Callback, currentText, enterPressed)
                    end
                end))

                local api = {
                    SetValue = function(_, val)
                        currentText = tostring(val or "")
                        box.Text = currentText
                        Library.Flags[flag] = currentText
                        if type(inpConfig.Callback) == "function" then
                            task.spawn(inpConfig.Callback, currentText, false)
                        end
                    end,
                    GetValue = function() return currentText end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            -- 7. KEYBIND
            function gbObj:AddKeybind(flag, kbConfig)
                kbConfig = kbConfig or {}
                local currentKey = kbConfig.Default or Enum.KeyCode.F
                Library.Flags[flag] = currentKey.Name

                local frame = CreateInstance("Frame", {
                    Size = UDim2.new(1, 0, 0, 26),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, frame)
                WrapElementWithLinoriaLine(frame)

                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, -78, 1, 0),
                    Position = UDim2.fromOffset(8, 0),
                    BackgroundTransparency = 1,
                    Text = kbConfig.Text or flag,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = frame,
                })
                table.insert(Library._Registry.Fonts, lbl)

                local bindBtn = CreateInstance("TextButton", {
                    Size = UDim2.fromOffset(64, 18),
                    Position = UDim2.new(1, -70, 0.5, -9),
                    BackgroundColor3 = Library.Theme.BackgroundColor,
                    Text = currentKey.Name,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 10,
                    Font = Library.Theme.MonoFont,
                    AutoButtonColor = false,
                    Parent = frame,
                })
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = bindBtn })

                local listening = false
                RegisterSignal(bindBtn.MouseButton1Click:Connect(function()
                    listening = true
                    bindBtn.Text = "..."
                end))

                RegisterSignal(UserInputService.InputBegan:Connect(function(input, gp)
                    if listening and input.UserInputType == Enum.UserInputType.Keyboard then
                        listening = false
                        currentKey = input.KeyCode
                        bindBtn.Text = currentKey.Name
                        Library.Flags[flag] = currentKey.Name
                    elseif not gp and not listening and input.KeyCode == currentKey then
                        if type(kbConfig.Callback) == "function" then
                            task.spawn(kbConfig.Callback)
                        end
                    end
                end))

                local api = {
                    SetValue = function(_, keyName)
                        local kc = Enum.KeyCode[tostring(keyName)]
                        if kc then
                            currentKey = kc
                            bindBtn.Text = kc.Name
                            Library.Flags[flag] = kc.Name
                        end
                    end,
                    GetValue = function() return currentKey.Name end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            -- 8. COLOR PICKER (HSV + HEX INPUT + LIVE PREVIEW)
            function gbObj:AddColorPicker(flag, cpConfig)
                cpConfig = cpConfig or {}
                local defaultColor = cpConfig.Default or Color3.fromRGB(88, 101, 242)
                if type(defaultColor) == "string" then
                    defaultColor = HexToColor(defaultColor)
                end

                local h, s, v = defaultColor:ToHSV()
                local currentColor = defaultColor
                Library.Flags[flag] = "#" .. ColorToHex(currentColor)

                local row = CreateInstance("Frame", {
                    Size = UDim2.new(1, 0, 0, 26),
                    BackgroundColor3 = Library.Theme.ElementColor,
                    Parent = gbBody,
                })
                table.insert(Library._Registry.Elements, row)
                WrapElementWithLinoriaLine(row)

                local lbl = CreateInstance("TextLabel", {
                    Size = UDim2.new(1, -56, 1, 0),
                    Position = UDim2.fromOffset(8, 0),
                    BackgroundTransparency = 1,
                    Text = cpConfig.Text or flag,
                    TextColor3 = Library.Theme.FontColor,
                    TextSize = 11,
                    Font = Library.Theme.Font,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = row,
                })
                table.insert(Library._Registry.Fonts, lbl)

                local swatch = CreateInstance("TextButton", {
                    Size = UDim2.fromOffset(42, 18),
                    Position = UDim2.new(1, -48, 0.5, -9),
                    BackgroundColor3 = currentColor,
                    Text = "",
                    AutoButtonColor = false,
                    Parent = row,
                })
                CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = swatch })

                local pickerWin = nil
                local function ClosePicker()
                    if pickerWin and pickerWin.Parent then
                        pickerWin:Destroy()
                    end
                    pickerWin = nil
                end

                local function ApplyColor(newCol, fireCb)
                    currentColor = ClampColor(newCol)
                    h, s, v = currentColor:ToHSV()
                    swatch.BackgroundColor3 = currentColor
                    Library.Flags[flag] = "#" .. ColorToHex(currentColor)
                    if fireCb and type(cpConfig.Callback) == "function" then
                        task.spawn(cpConfig.Callback, currentColor)
                    end
                end

                RegisterSignal(swatch.MouseButton1Click:Connect(function()
                    if pickerWin and pickerWin.Parent then
                        ClosePicker()
                        return
                    end
                    if Library._ActiveColorPickerClose then
                        pcall(Library._ActiveColorPickerClose)
                    end

                    pickerWin = CreateInstance("Frame", {
                        Name = "ColorPickerPopup",
                        Size = UDim2.fromOffset(220, 178),
                        Position = UDim2.fromOffset(
                            math.clamp(swatch.AbsolutePosition.X - 170, 10, math.max(10, (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 1200) - 235)),
                            math.clamp(swatch.AbsolutePosition.Y + 24, 10, math.max(10, (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 800) - 190))
                        ),
                        BackgroundColor3 = Library.Theme.SecondaryColor,
                        ZIndex = 250,
                        Parent = Library._ScreenGui,
                    })
                    Library:ApplyLinoriaBorder(pickerWin, { Inner = true })

                    -- Saturation / Value Box
                    local svBox = CreateInstance("Frame", {
                        Size = UDim2.fromOffset(166, 114),
                        Position = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = Color3.fromHSV(h, 1, 1),
                        ZIndex = 251,
                        Parent = pickerWin,
                    })
                    CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = svBox })

                    local satGrad = CreateInstance("Frame", {
                        Size = UDim2.fromScale(1, 1),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        ZIndex = 252,
                        Parent = svBox,
                    })
                    CreateInstance("UIGradient", {
                        Transparency = NumberSequence.new({
                            NumberSequenceKeypoint.new(0, 0),
                            NumberSequenceKeypoint.new(1, 1),
                        }),
                        Parent = satGrad,
                    })

                    local valGrad = CreateInstance("Frame", {
                        Size = UDim2.fromScale(1, 1),
                        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                        ZIndex = 253,
                        Parent = svBox,
                    })
                    CreateInstance("UIGradient", {
                        Rotation = 90,
                        Transparency = NumberSequence.new({
                            NumberSequenceKeypoint.new(0, 1),
                            NumberSequenceKeypoint.new(1, 0),
                        }),
                        Parent = valGrad,
                    })

                    local cursor = CreateInstance("Frame", {
                        Size = UDim2.fromOffset(8, 8),
                        Position = UDim2.new(s, -4, 1 - v, -4),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        ZIndex = 255,
                        Parent = svBox,
                    })
                    CreateInstance("UICorner", { CornerRadius = UDim.new(1, 0), Parent = cursor })
                    CreateInstance("UIStroke", { Color = Color3.fromRGB(0, 0, 0), Thickness = 1.5, Parent = cursor })

                    -- Hue Bar
                    local hueBar = CreateInstance("Frame", {
                        Size = UDim2.fromOffset(22, 114),
                        Position = UDim2.fromOffset(184, 8),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        ZIndex = 251,
                        Parent = pickerWin,
                    })
                    CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = hueBar })
                    CreateInstance("UIGradient", {
                        Rotation = 90,
                        Color = ColorSequence.new({
                            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                            ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                            ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                            ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                            ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
                        }),
                        Parent = hueBar,
                    })

                    local hexBox = CreateInstance("TextBox", {
                        Size = UDim2.fromOffset(132, 22),
                        Position = UDim2.fromOffset(8, 130),
                        BackgroundColor3 = Library.Theme.BackgroundColor,
                        Text = "#" .. ColorToHex(currentColor),
                        TextColor3 = Library.Theme.FontColor,
                        TextSize = 11,
                        Font = Library.Theme.MonoFont,
                        ZIndex = 252,
                        Parent = pickerWin,
                    })
                    CreateInstance("UIStroke", { Color = Library.Theme.OutlineGray, Thickness = 1, Parent = hexBox })

                    local closeBtn = CreateInstance("TextButton", {
                        Size = UDim2.fromOffset(66, 22),
                        Position = UDim2.fromOffset(146, 130),
                        BackgroundColor3 = Library.Theme.AccentColor,
                        Text = "Apply",
                        TextColor3 = Color3.fromRGB(255, 255, 255),
                        TextSize = 11,
                        Font = Library.Theme.BoldFont,
                        AutoButtonColor = false,
                        ZIndex = 252,
                        Parent = pickerWin,
                    })

                    local function RefreshSV()
                        svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                        cursor.Position = UDim2.new(math.clamp(s, 0, 1), -4, math.clamp(1 - v, 0, 1), -4)
                        ApplyColor(Color3.fromHSV(h, s, v), true)
                        hexBox.Text = "#" .. ColorToHex(currentColor)
                    end

                    local dragSV = false
                    local dragHue = false

                    RegisterSignal(svBox.InputBegan:Connect(function(inp)
                        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                            dragSV = true
                            s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
                            v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
                            RefreshSV()
                        end
                    end))

                    RegisterSignal(hueBar.InputBegan:Connect(function(inp)
                        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                            dragHue = true
                            h = math.clamp((inp.Position.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
                            RefreshSV()
                        end
                    end))

                    RegisterSignal(UserInputService.InputChanged:Connect(function(inp)
                        if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
                            if dragSV then
                                s = math.clamp((inp.Position.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
                                v = 1 - math.clamp((inp.Position.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
                                RefreshSV()
                            elseif dragHue then
                                h = math.clamp((inp.Position.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
                                RefreshSV()
                            end
                        end
                    end))

                    RegisterSignal(UserInputService.InputEnded:Connect(function(inp)
                        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                            dragSV = false
                            dragHue = false
                        end
                    end))

                    RegisterSignal(hexBox.FocusLost:Connect(function()
                        local parsed = HexToColor(hexBox.Text)
                        ApplyColor(parsed, true)
                        svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                        cursor.Position = UDim2.new(math.clamp(s, 0, 1), -4, math.clamp(1 - v, 0, 1), -4)
                        hexBox.Text = "#" .. ColorToHex(currentColor)
                    end))

                    RegisterSignal(closeBtn.MouseButton1Click:Connect(function()
                        ClosePicker()
                    end))

                    Library._ActiveColorPickerClose = ClosePicker
                end))

                local api = {
                    SetValue = function(_, col)
                        if type(col) == "string" then
                            col = HexToColor(col)
                        end
                        if typeof(col) == "Color3" then
                            ApplyColor(col, true)
                        end
                    end,
                    GetValue = function() return currentColor end,
                }
                gbObj.Controls[flag] = api
                return api
            end

            table.insert(tabObj.Groupboxes, gbObj)
            return gbObj
        end

        table.insert(self.Tabs, tabObj)
        if #self.Tabs == 1 then
            tabObj:Select()
        end
        return tabObj
    end

    return windowObj
end

function Library:Unload()
    for _, conn in ipairs(self.Signals) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(self.Signals)
    if self._ScreenGui then
        self._ScreenGui:Destroy()
    end
    if self._MobileGui then
        self._MobileGui:Destroy()
    end
end

return Library
