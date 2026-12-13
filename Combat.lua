local Combat = {}
Combat.Name = "Combat"            -- optional, sonst der Dateiname

function Combat.Init(Hub)         -- Init, Load oder Build werden erkannt
    local tab = Hub:CreateTab("Combat")
    tab:AddSection("Allgemein")
    tab:AddToggle("Aktiv", false, function(state) end)
    tab:AddSlider("Reichweite", 5, 50, 15, function(v) end)
end

function Combat.Unload() end      -- optional
return Combat
