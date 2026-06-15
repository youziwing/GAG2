-- ============================================
-- Grow a Garden - 8 Plot Teleporter
-- ============================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game.Workspace

local function findPlots()
    local plots = {}
    local gardensFolder = Workspace:FindFirstChild("Gardens")
    
    if not gardensFolder then
        warn("Gardens folder not found!")
        return plots
    end
    
    for i = 1, 8 do
        local plotName = "Plot" .. i
        local plot = gardensFolder:FindFirstChild(plotName)
        
        if plot then
            local pos = nil
            
            local ok, pivot = pcall(function() return plot:GetPivot() end)
            if ok and pivot then
                pos = Vector3.new(pivot.X, pivot.Y, pivot.Z)
            end
            
            if not pos then
                local ok2, pp = pcall(function() return plot.PrimaryPart end)
                if ok2 and pp then
                    local ok3, ppos = pcall(function() return pp.Position end)
                    if ok3 and ppos then
                        pos = ppos
                    end
                end
            end
            
            if pos then
                table.insert(plots, { name = plotName, pos = pos, instance = plot })
                print("Found " .. plotName .. " at " .. tostring(pos))
            end
        end
    end
    
    return plots
end

local PLOTS = {}
local highlights = {}
local currentPlot = 1
local renderConn = nil
local keyConn = nil
local keybindsEnabled = false

local function getCameraPos()
    local ok, cam = pcall(function() return Workspace.CurrentCamera end)
    if not ok or not cam then
        ok, cam = pcall(function() return Camera end)
    end
    if not ok or not cam then return nil end
    
    local ok2, pos = pcall(function() return cam.Position end)
    if ok2 and pos then return pos end
    
    local ok3, cf = pcall(function() return cam.CFrame end)
    if ok3 and cf then
        return Vector3.new(cf.X, cf.Y, cf.Z)
    end
    
    return nil
end

local function safeWorldToScreen(pos)
    if not pos then return nil, false end
    local ok, result, onScreen = pcall(WorldToScreen, pos)
    if ok and onScreen and result then
        return result, true
    end
    return nil, false
end

local function createHighlight(plot, index)
    local circle = Drawing.new("Circle")
    circle.Radius = 40
    circle.Filled = false
    circle.Thickness = 2
    circle.NumSides = 32
    circle.Transparency = 1
    circle.Visible = false
    circle.ZIndex = 100

    local text = Drawing.new("Text")
    text.Text = plot.name
    text.Size = 16
    text.Font = Drawing.Fonts.SystemBold
    text.Outline = true
    text.Center = true
    text.Visible = false
    text.ZIndex = 101

    return { circle = circle, text = text, plot = plot, index = index }
end

local function startRenderLoop()
    if renderConn then renderConn:Disconnect() end
    
    renderConn = RunService.RenderStepped:Connect(function()
        local camPos = getCameraPos()
        if not camPos then
            for _, hl in ipairs(highlights) do
                hl.circle.Visible = false
                hl.text.Visible = false
            end
            return
        end

        for i, hl in ipairs(highlights) do
            local plotPos = hl.plot.pos
            local screenPos, onScreen = safeWorldToScreen(plotPos)

            if onScreen and screenPos then
                local dx = camPos.X - plotPos.X
                local dy = camPos.Y - plotPos.Y
                local dz = camPos.Z - plotPos.Z
                local dist = math.sqrt(dx*dx + dy*dy + dz*dz)

                hl.circle.Position = screenPos
                hl.circle.Visible = true

                hl.text.Position = Vector2.new(screenPos.X, screenPos.Y - 50)
                hl.text.Visible = true

                if i == currentPlot then
                    hl.text.Text = ">> " .. hl.plot.name .. " << [CURRENT]"
                    hl.text.Size = 20
                    hl.circle.Radius = 50
                    hl.circle.Thickness = 4
                else
                    hl.text.Text = hl.plot.name .. " [" .. i .. "]"
                    hl.text.Size = 16
                    hl.circle.Radius = 40
                    hl.circle.Thickness = 2
                end
            else
                hl.circle.Visible = false
                hl.text.Visible = false
            end
        end
    end)
end

local function teleportToPlot(index)
    local lp = Players.LocalPlayer
    if not lp then
        notify("LocalPlayer not found!", "Error", 2)
        return
    end

    local char = lp.Character
    if not char then
        notify("Character not loaded!", "Error", 2)
        return
    end

    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        notify("HumanoidRootPart not found!", "Error", 2)
        return
    end

    local plot = PLOTS[index]
    if not plot then
        notify("Invalid plot index!", "Error", 2)
        return
    end

    local tpPos = plot.pos + Vector3.new(0, 3, 0)
    hrp.CFrame = CFrame.new(tpPos.X, tpPos.Y, tpPos.Z)

    currentPlot = index
    notify("Teleported to " .. plot.name, "Garden Teleporter", 2)
end

local function setupUI()
    UI.AddTab("Garden Teleporter", function(tab)
        local nav = tab:Section("Navigation", "Left")
        
        nav:Text("F1 = Toggle Keybinds")
        
        nav:Toggle("kb_state", "Keybinds Active", false, function(enabled)
        end)
        
        nav:Button("Toggle Keybinds (F1)", function()
            keybindsEnabled = not keybindsEnabled
            pcall(function()
                UI.SetValue("kb_state", keybindsEnabled)
            end)
            if keybindsEnabled then
                notify("Keybinds ON", "Keybinds", 2)
            else
                notify("Keybinds OFF", "Keybinds", 2)
            end
        end)
        
        nav:Button("Next Plot", function()
            currentPlot = currentPlot % #PLOTS + 1
            teleportToPlot(currentPlot)
        end)
        
        nav:Button("Previous Plot", function()
            currentPlot = currentPlot - 1
            if currentPlot < 1 then currentPlot = #PLOTS end
            teleportToPlot(currentPlot)
        end)
        
        local plots = tab:Section("All Plots", "Right")
        
        for i = 1, 8 do
            if PLOTS[i] then
                plots:Button(PLOTS[i].name .. " [" .. i .. "]", function()
                    teleportToPlot(i)
                end)
            end
        end
    end)
end

local function setupKeybinds()
    local keysDown = {}
    local f1Down = false
    
    keyConn = RunService.RenderStepped:Connect(function()
        local f1Pressed = iskeypressed(0x70)
        if f1Pressed and not f1Down then
            f1Down = true
            keybindsEnabled = not keybindsEnabled
            
            pcall(function()
                UI.SetValue("kb_state", keybindsEnabled)
            end)
            
            if keybindsEnabled then
                notify("Keybinds ON", "F1 Toggle", 2)
            else
                notify("Keybinds OFF", "F1 Toggle", 2)
            end
        elseif not f1Pressed then
            f1Down = false
        end
        
        if not keybindsEnabled then
            for i = 1, 8 do
                keysDown[i] = false
            end
            return
        end
        
        for i = 1, #PLOTS do
            local vk = 0x30 + i
            local pressed = iskeypressed(vk)
            
            if pressed and not keysDown[i] then
                keysDown[i] = true
                teleportToPlot(i)
            elseif not pressed then
                keysDown[i] = false
            end
        end
    end)
end

local function init()
    task.wait(2)
    
    PLOTS = findPlots()
    
    if #PLOTS == 0 then
        notify("No plots found!", "Error", 5)
        return
    end
    
    notify("Found " .. #PLOTS .. " plots! Press F1 to toggle keybinds", "Garden Teleporter", 3)
    
    for i, plot in ipairs(PLOTS) do
        highlights[i] = createHighlight(plot, i)
    end
    
    startRenderLoop()
    setupUI()
    setupKeybinds()
    
    task.delay(1, function()
        teleportToPlot(1)
    end)
end

task.spawn(init)