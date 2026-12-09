--[[
    ThemeManager for Obsidian + Linoria UI Library
    - Applies Obsidian base theme & Linoria gray/black border colors
    - Provides ColorPickers for UI Accent, Background, Groupbox, Text,
      Emoji Color, and Mobile Toggle Button Color
]]

local HttpService = game:GetService("HttpService")

local ThemeManager = {}
ThemeManager.__index = ThemeManager

local function ColorToHex(c)
    return string.format(
        "#%02X%02X%02X",
        math.round(c.R * 255),
        math.round(c.G * 255),
        math.round(c.B * 255)
    )
end

local function HexToColor(hex)
    hex = tostring(hex or ""):gsub("#", "")
    if #hex ~= 6 then
        return Color3.fromRGB(88, 101, 242)
    end
    return Color3.fromRGB(
        tonumber(hex:sub(1, 2), 16) or 88,
        tonumber(hex:sub(3, 4), 16) or 101,
        tonumber(hex:sub(5, 6), 16) or 242
    )
end

function ThemeManager.new(library)
    local self = setmetatable({}, ThemeManager)
    self.Library = library
    self.Folder = "ObsidianLinoriaUI/Themes"
    self.Presets = {
        ["Obsidian Default"] = {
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
        },
        ["Obsidian Crimson"] = {
            BackgroundColor = Color3.fromRGB(15, 14, 17),
            SecondaryColor = Color3.fromRGB(22, 19, 24),
            GroupboxColor = Color3.fromRGB(18, 16, 21),
            ElementColor = Color3.fromRGB(28, 24, 31),
            AccentColor = Color3.fromRGB(224, 62, 92),
            FontColor = Color3.fromRGB(242, 238, 242),
            MutedTextColor = Color3.fromRGB(158, 148, 160),
            OutlineOuter = Color3.fromRGB(8, 7, 9),
            OutlineGray = Color3.fromRGB(62, 52, 60),
            OutlineInner = Color3.fromRGB(30, 25, 30),
            EmojiColor = Color3.fromRGB(255, 130, 155),
            MobileToggleColor = Color3.fromRGB(224, 62, 92),
        },
        ["Obsidian Emerald"] = {
            BackgroundColor = Color3.fromRGB(14, 18, 17),
            SecondaryColor = Color3.fromRGB(19, 25, 23),
            GroupboxColor = Color3.fromRGB(16, 21, 20),
            ElementColor = Color3.fromRGB(24, 32, 29),
            AccentColor = Color3.fromRGB(46, 204, 135),
            FontColor = Color3.fromRGB(236, 245, 241),
            MutedTextColor = Color3.fromRGB(145, 165, 158),
            OutlineOuter = Color3.fromRGB(7, 9, 9),
            OutlineGray = Color3.fromRGB(48, 62, 58),
            OutlineInner = Color3.fromRGB(24, 32, 30),
            EmojiColor = Color3.fromRGB(115, 235, 180),
            MobileToggleColor = Color3.fromRGB(46, 204, 135),
        },
    }
    self._Controls = {}
    return self
end

function ThemeManager:ApplyPreset(presetName)
    local preset = self.Presets[presetName]
    if not preset then return end
    self.Library:UpdateTheme(preset)

    for flag, ctrl in pairs(self._Controls) do
        if preset[flag] and ctrl and ctrl.SetValue then
            ctrl:SetValue(preset[flag])
        end
    end
end

function ThemeManager:GetThemeTable()
    local out = {}
    for k, v in pairs(self.Library.Theme) do
        if typeof(v) == "Color3" then
            out[k] = ColorToHex(v)
        elseif type(v) == "boolean" or type(v) == "string" or type(v) == "number" then
            out[k] = v
        end
    end
    return out
end

function ThemeManager:LoadThemeTable(tbl)
    if type(tbl) ~= "table" then return end
    local updates = {}
    for k, v in pairs(tbl) do
        if type(v) == "string" and v:match("^#?%x%x%x%x%x%x$") then
            updates[k] = HexToColor(v)
        elseif type(v) == "boolean" or type(v) == "number" then
            updates[k] = v
        end
    end
    self.Library:UpdateTheme(updates)
end

function ThemeManager:ApplyToGroupbox(groupbox)
    local lib = self.Library
    local presetNames = {}
    for name in pairs(self.Presets) do
        table.insert(presetNames, name)
    end
    table.sort(presetNames)

    groupbox:AddDropdown("ThemePreset", {
        Text = "Theme Preset",
        Values = presetNames,
        Default = "Obsidian Default",
        Callback = function(val)
            self:ApplyPreset(val)
        end,
    })

    -- UI Accent ColorPicker
    self._Controls.AccentColor = groupbox:AddColorPicker("Theme_AccentColor", {
        Text = "UI Accent Color",
        Default = lib.Theme.AccentColor,
        Callback = function(col)
            lib:UpdateTheme({ AccentColor = col })
        end,
    })

    -- Emoji ColorPicker (Top Main Tab Emoji)
    self._Controls.EmojiColor = groupbox:AddColorPicker("Theme_EmojiColor", {
        Text = "Emoji Color",
        Default = lib.Theme.EmojiColor,
        Callback = function(col)
            lib:SetEmojiColor(col)
        end,
    })

    groupbox:AddToggle("Theme_SyncEmojiAccent", {
        Text = "Sync Emoji w/ Accent",
        Default = lib.Theme.SyncEmojiWithAccent,
        Callback = function(state)
            lib:UpdateTheme({ SyncEmojiWithAccent = state })
        end,
    })

    -- Mobile Toggle Button ColorPicker
    self._Controls.MobileToggleColor = groupbox:AddColorPicker("Theme_MobileToggleColor", {
        Text = "Mobile Toggle Color",
        Default = lib.Theme.MobileToggleColor,
        Callback = function(col)
            lib:SetMobileToggleColor(col)
        end,
    })

    groupbox:AddToggle("Theme_SyncToggleAccent", {
        Text = "Sync Toggle w/ Accent",
        Default = lib.Theme.SyncMobileToggleWithAccent,
        Callback = function(state)
            lib:UpdateTheme({ SyncMobileToggleWithAccent = state })
        end,
    })

    -- Background & Groupbox Colors
    self._Controls.BackgroundColor = groupbox:AddColorPicker("Theme_BackgroundColor", {
        Text = "Main BG Color",
        Default = lib.Theme.BackgroundColor,
        Callback = function(col)
            lib:UpdateTheme({ BackgroundColor = col })
        end,
    })

    self._Controls.GroupboxColor = groupbox:AddColorPicker("Theme_GroupboxColor", {
        Text = "Groupbox Color",
        Default = lib.Theme.GroupboxColor,
        Callback = function(col)
            lib:UpdateTheme({ GroupboxColor = col })
        end,
    })

    self._Controls.FontColor = groupbox:AddColorPicker("Theme_FontColor", {
        Text = "Text Color",
        Default = lib.Theme.FontColor,
        Callback = function(col)
            lib:UpdateTheme({ FontColor = col })
        end,
    })
end

return ThemeManager
