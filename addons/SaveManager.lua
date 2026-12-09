--[[
    SaveManager for Obsidian + Linoria UI Library
    - Supports Create Config, Save Config, Delete Config, Config list, Load Config
    - Works seamlessly on executors with file APIs (writefile/readfile/isfile/makefolder/listfiles)
      and automatically falls back to in-memory storage if file APIs are restricted.
]]

local HttpService = game:GetService("HttpService")

local SaveManager = {}
SaveManager.__index = SaveManager

local MemoryConfigs = {}

local function HasFileSystem()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
        and type(makefolder) == "function"
        and type(listfiles) == "function"
end

function SaveManager.new(library, themeManager)
    local self = setmetatable({}, SaveManager)
    self.Library = library
    self.ThemeManager = themeManager
    self.Folder = "ObsidianLinoriaUI/Configs"
    self.SelectedConfig = ""
    self._Dropdown = nil
    self._Input = nil
    self:EnsureFolder()
    return self
end

function SaveManager:EnsureFolder()
    if not HasFileSystem() then return end
    local parts = string.split(self.Folder, "/")
    local current = ""
    for _, part in ipairs(parts) do
        current = current == "" and part or (current .. "/" .. part)
        pcall(function()
            if not isfolder(current) then
                makefolder(current)
            end
        end)
    end
end

function SaveManager:GetConfigPath(name)
    local safe = tostring(name or "default"):gsub("[^%w%-%_]", "_")
    return self.Folder .. "/" .. safe .. ".json"
end

function SaveManager:GetConfigList()
    local names = {}
    if HasFileSystem() then
        self:EnsureFolder()
        local ok, files = pcall(listfiles, self.Folder)
        if ok and type(files) == "table" then
            for _, fullPath in ipairs(files) do
                local fileName = tostring(fullPath):match("([^/\\]+)%.json$")
                if fileName then
                    table.insert(names, fileName)
                end
            end
        end
    else
        for k in pairs(MemoryConfigs) do
            table.insert(names, k)
        end
    end
    table.sort(names)
    return names
end

function SaveManager:RefreshConfigList(selectName)
    local list = self:GetConfigList()
    if self._Dropdown then
        self._Dropdown:Refresh(list, false)
        if selectName and table.find(list, selectName) then
            self.SelectedConfig = selectName
            self._Dropdown:SetValue(selectName)
        elseif #list > 0 then
            self.SelectedConfig = list[1]
            self._Dropdown:SetValue(list[1])
        else
            self.SelectedConfig = ""
            self._Dropdown:SetValue("")
        end
    end
end

function SaveManager:SerializeCurrentState()
    local serializedFlags = {}
    for k, v in pairs(self.Library.Flags) do
        if type(v) == "table" then
            local arr = {}
            for subK, subV in pairs(v) do
                if type(subK) == "number" then
                    table.insert(arr, subV)
                elseif subV == true then
                    table.insert(arr, subK)
                end
            end
            serializedFlags[k] = arr
        elseif typeof(v) == "Color3" then
            serializedFlags[k] = string.format(
                "#%02X%02X%02X",
                math.round(v.R * 255),
                math.round(v.G * 255),
                math.round(v.B * 255)
            )
        else
            serializedFlags[k] = v
        end
    end

    return {
        Flags = serializedFlags,
        Theme = self.ThemeManager and self.ThemeManager:GetThemeTable() or {},
        SavedAt = os.time(),
    }
end

function SaveManager:ApplyStateData(data)
    if type(data) ~= "table" then return end

    if type(data.Theme) == "table" and self.ThemeManager then
        self.ThemeManager:LoadThemeTable(data.Theme)
    end

    if type(data.Flags) == "table" then
        for _, win in ipairs(self.Library._Windows) do
            for _, tab in ipairs(win.Tabs) do
                for _, gb in ipairs(tab.Groupboxes) do
                    for flag, ctrl in pairs(gb.Controls) do
                        if data.Flags[flag] ~= nil and ctrl and ctrl.SetValue then
                            pcall(function()
                                ctrl:SetValue(data.Flags[flag])
                            end)
                        end
                    end
                end
            end
        end
        for k, v in pairs(data.Flags) do
            self.Library.Flags[k] = v
        end
    end
end

function SaveManager:CreateConfig(name)
    name = tostring(name or ""):match("^%s*(.-)%s*$")
    if name == "" then
        self.Library:Notify("Config Error", "Enter a config name first.", 3)
        return false
    end
    return self:SaveConfig(name, true)
end

function SaveManager:SaveConfig(name, isCreate)
    name = tostring(name or self.SelectedConfig or ""):match("^%s*(.-)%s*$")
    if name == "" then
        self.Library:Notify("Config Warning", "No config name selected.", 3)
        return false
    end

    local payload = self:SerializeCurrentState()
    local encoded = HttpService:JSONEncode(payload)

    if HasFileSystem() then
        self:EnsureFolder()
        local ok, err = pcall(writefile, self:GetConfigPath(name), encoded)
        if not ok then
            self.Library:Notify("Save Failed", tostring(err), 3.5)
            return false
        end
    else
        MemoryConfigs[name] = encoded
    end

    self.SelectedConfig = name
    self:RefreshConfigList(name)
    self.Library:Notify(
        isCreate and "Config Created" or "Config Saved",
        "Saved config: " .. name,
        2.8
    )
    return true
end

function SaveManager:LoadConfig(name)
    name = tostring(name or self.SelectedConfig or ""):match("^%s*(.-)%s*$")
    if name == "" then
        self.Library:Notify("Load Warning", "Select a config from list.", 3)
        return false
    end

    local raw = nil
    if HasFileSystem() then
        local path = self:GetConfigPath(name)
        local okExists, exists = pcall(isfile, path)
        if okExists and exists then
            local okRead, content = pcall(readfile, path)
            if okRead then
                raw = content
            end
        end
    else
        raw = MemoryConfigs[name]
    end

    if not raw then
        self.Library:Notify("Load Failed", "Config not found: " .. name, 3)
        return false
    end

    local okDecode, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not okDecode or type(decoded) ~= "table" then
        self.Library:Notify("Load Failed", "Corrupted JSON in " .. name, 3)
        return false
    end

    self:ApplyStateData(decoded)
    self.SelectedConfig = name
    self.Library:Notify("Config Loaded", "Loaded config: " .. name, 2.8)
    return true
end

function SaveManager:DeleteConfig(name)
    name = tostring(name or self.SelectedConfig or ""):match("^%s*(.-)%s*$")
    if name == "" then
        self.Library:Notify("Delete Warning", "Select a config to delete.", 3)
        return false
    end

    if HasFileSystem() then
        local path = self:GetConfigPath(name)
        if type(delfile) == "function" then
            pcall(delfile, path)
        else
            pcall(writefile, path, "")
        end
    else
        MemoryConfigs[name] = nil
    end

    if self.SelectedConfig == name then
        self.SelectedConfig = ""
    end
    self:RefreshConfigList()
    self.Library:Notify("Config Deleted", "Deleted config: " .. name, 2.8)
    return true
end

function SaveManager:BuildConfigSection(groupbox)
    local initialList = self:GetConfigList()
    if #initialList > 0 then
        self.SelectedConfig = initialList[1]
    end

    self._Input = groupbox:AddInput("ConfigNameInput", {
        Text = "Config Name",
        Placeholder = "e.g. default_legit",
        Default = self.SelectedConfig,
        Callback = function(txt)
            local trimmed = tostring(txt or ""):match("^%s*(.-)%s*$")
            if trimmed ~= "" then
                self.SelectedConfig = trimmed
            end
        end,
    })

    self._Dropdown = groupbox:AddDropdown("ConfigListDropdown", {
        Text = "Config list",
        Values = initialList,
        Default = self.SelectedConfig,
        Callback = function(val)
            self.SelectedConfig = tostring(val or "")
            if self._Input and self.SelectedConfig ~= "" then
                self._Input:SetValue(self.SelectedConfig)
            end
        end,
    })

    groupbox:AddButton({
        Text = "Create Config",
        Callback = function()
            local typedName = self._Input and self._Input:GetValue() or self.SelectedConfig
            self:CreateConfig(typedName)
        end,
    })

    groupbox:AddButton({
        Text = "Save Config",
        Callback = function()
            local typedName = self._Input and self._Input:GetValue() or self.SelectedConfig
            self:SaveConfig(typedName, false)
        end,
    })

    groupbox:AddButton({
        Text = "Load Config",
        Callback = function()
            self:LoadConfig(self.SelectedConfig)
        end,
    })

    groupbox:AddButton({
        Text = "Delete Config",
        Callback = function()
            self:DeleteConfig(self.SelectedConfig)
        end,
    })
end

return SaveManager
