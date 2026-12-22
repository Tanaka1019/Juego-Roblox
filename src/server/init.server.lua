-- Servidor: el jugador aparece en una plataforma escondida, lejos de la arena; la pelea la
-- monta y la reproduce cada cliente (src/client).
local spawn = Instance.new("SpawnLocation")
spawn.Name = "Espera"
spawn.Anchored = true
spawn.Size = Vector3.new(12, 1, 12)
spawn.CFrame = CFrame.new(0, 300, 600)
spawn.Transparency = 1
spawn.CanCollide = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = workspace
