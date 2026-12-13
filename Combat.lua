
-- Minekralex Combat Training
-- Für NPCs im eigenen Roblox-Erlebnis

Hub:Bind("Combat", function()

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")

    local Camera = workspace.CurrentCamera
    local TargetsFolder = workspace:WaitForChild("TrainingTargets")

    local Tab = Hub.Tabs["Combat"]
    local AimSection = Tab:Section("NPC Aim Training")
    local Settings = Tab:Section("Target Prediction")

    local enabled = false
    local predictionEnabled = true
    local predictionTime = 0.15
    local radius = 150
    local connection

    local function GetTarget()
        local closest = nil
        local shortest = radius

        for _, model in ipairs(TargetsFolder:GetChildren()) do
            if model:IsA("Model") then
                local humanoid = model:FindFirstChildOfClass("Humanoid")
                local root = model:FindFirstChild("HumanoidRootPart")

                if humanoid and root and humanoid.Health > 0 then
                    local screenPosition, visible =
                        Camera:WorldToViewportPoint(root.Position)

                    if visible then
                        local center = Camera.ViewportSize / 2
                        local distance = (
                            Vector2.new(screenPosition.X, screenPosition.Y)
                            - center
                        ).Magnitude

                        if distance < shortest then
                            shortest = distance
                            closest = root
                        end
                    end
                end
            end
        end

        return closest
    end

    local function GetPredictedPosition(target)
        local position = target.Position

        if predictionEnabled then
            position += target.AssemblyLinearVelocity * predictionTime
        end

        return position
    end

    AimSection:Toggle("NPC Aim Assist", false, function(value)
        enabled = value

        if connection then
            connection:Disconnect()
            connection = nil
        end

        if enabled then
            connection = RunService.RenderStepped:Connect(function()
                if not UIS:IsMouseButtonPressed(
                    Enum.UserInputType.MouseButton2
                ) then
                    return
                end

                local target = GetTarget()
                if not target then return end

                local position = GetPredictedPosition(target)

                -- Nur Kamerabewegung im eigenen Training.
                Camera.CFrame = CFrame.lookAt(
                    Camera.CFrame.Position,
                    position
                )
            end)
        end
    end)

    Settings:Toggle("Target Prediction", true, function(value)
        predictionEnabled = value
    end)

    Settings:Slider("Prediction Time", 0, 100, 15, function(value)
        predictionTime = value / 100
    end)

    Settings:Slider("Target Radius", 25, 500, 150, function(value)
        radius = value
    end)

    AimSection:Button("Find Current Target", function()
        local target = GetTarget()

        if target then
            Hub:Notify("Target Found", target.Parent.Name)
        else
            Hub:Notify("No Target", "Kein NPC im Erfassungsradius.")
        end
    end)

end)
