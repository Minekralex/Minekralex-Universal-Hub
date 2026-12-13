local Movement = {}

Movement.Name = "Movement"

function Movement.Init(UI)
    local Tab = UI:CreateTab({
        Name = "Movement",
        Icon = "◇"
    })

    local Section = Tab:CreateSection("Settings")

    Section:CreateToggle({
        Name = "Example",
        Default = false,
        Callback = function(value)
            print(value)
        end
    })
end

return Movement
