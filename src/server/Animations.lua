-- Animations: cambia las animaciones de andar, correr, saltar y estar quieto por
-- las de los paquetes oficiales de Roblox (gratis y de uso libre), que quedan
-- mucho más naturales que las de por defecto:
--  * quieto: paquete Caballero (postura firme, de guerrero)
--  * andar: paquete Elegante
--  * correr, saltar, caer y trepar: paquete Ninja (carrera inclinada de anime)
-- Los golpes con arma los anima el cliente en CharacterAnimator.lua.

local Players = game:GetService("Players")

local Animations = {}

local IDS = {
	idle = { Animation1 = 657595757, Animation2 = 657568135 },
	walk = { WalkAnim = 616146177 },
	run = { RunAnim = 656118852 },
	jump = { JumpAnim = 656117878 },
	fall = { FallAnim = 656115606 },
	climb = { ClimbAnim = 656114359 },
}

local function apply(character: Model)
	local animate = character:WaitForChild("Animate", 10)
	if not animate then
		return
	end
	for folderName, anims in IDS do
		local folder = animate:FindFirstChild(folderName)
		if folder then
			for name, id in anims do
				local anim = folder:FindFirstChild(name)
				if anim and anim:IsA("Animation") then
					anim.AnimationId = "rbxassetid://" .. id
				end
			end
		end
	end
end

function Animations.Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(apply)
		-- el aspecto del avatar puede traer sus propias animaciones: se vuelven a poner
		player.CharacterAppearanceLoaded:Connect(apply)
		if player.Character then
			task.spawn(apply, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Animations
