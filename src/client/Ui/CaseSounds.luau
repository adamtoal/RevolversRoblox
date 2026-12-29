--!strict
-- Every sound of a case opening except the gunshots, and the shop's two. All real recordings (Pro Sound Effects, Creator Store).
-- One Sound per name, so a sound cuts itself off instead of piling up.
--   from = where in the recording it starts, hold = seconds at full volume, fade = seconds to silence after that

local TweenService = game:GetService("TweenService")

local Downloads = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Downloads") :: ModuleScript) :: any
local QuietShots = require(script.Parent:WaitForChild("QuietShots") :: ModuleScript) :: any

type Clip = { id: number, from: number, hold: number, fade: number, volume: number, speed: number }
local function clip(id: number, from: number, hold: number, fade: number, volume: number, speed: number): Clip
	return { id = id, from = from, hold = hold, fade = fade, volume = volume, speed = speed }
end

local TICK_GAP = 0.045 -- seconds; the wheel starts too fast to hear every card
local WIN_QUIET = 0.7 -- seconds gunshots are turned down for a win

local CLIPS: { [string]: Clip } = {
	Tick = clip(9116785204, 0.1, 0.04, 0.03, 0.22, 1), -- small ratchet
	Land = clip(9116357355, 0.09, 0.5, 0.4, 0.22, 1), -- gun bolt
	Boom = clip(9125484367, 0.02, 0.5, 1.6, 0.2, 1),
	Cock = clip(9114004212, 0.27, 0.3, 0.1, 0.16, 0.85),
	Whoosh = clip(9120972444, 0, 0.5, 0.1, 0.7, 0.9),
	Suck = clip(9119707271, 0, 0.9, 0.1, 0.3, 0.75),
	Lights = clip(9114543969, 0.07, 0.4, 0.2, 0.6, 0.7), -- a fuse box switch
	Noon = clip(9113804175, 0, 2, 1.2, 0.35, 0.75), -- a single church bell
	Fuse = clip(9118881160, 0.6, 2.4, 0.2, 0.18, 1),
	-- the shop
	Tab = clip(9120880067, 0, 0.12, 0.1, 0.7, 1.1), -- muffled wood
	Swish = clip(9113842150, 0.85, 0.35, 0.35, 0.7, 1.1), -- cloth
}

local CaseSounds = {}

local sounds: { [string]: Sound } = {}
local plays: { [string]: number } = {}
local fades: { [string]: Tween } = {}
local tickedAt = 0

local function stop(name: string)
	plays[name] = (plays[name] or 0) + 1
	if fades[name] then fades[name]:Cancel() end
	sounds[name]:Stop()
end

-- loud and pitch multiply the clip's own volume and speed.
function CaseSounds.play(name: string, pitch: number?, loud: number?)
	local sound, c = sounds[name], CLIPS[name]
	if sound == nil then return end
	stop(name)
	local id = plays[name]
	sound.Volume, sound.PlaybackSpeed = c.volume * (loud or 1), c.speed * (pitch or 1)
	sound:Play()
	sound.TimePosition = c.from
	task.delay(c.hold, function()
		if plays[name] ~= id then return end
		fades[name] = TweenService:Create(sound, TweenInfo.new(c.fade), { Volume = 0 })
		fades[name]:Play()
		task.wait(c.fade)
		if plays[name] == id then sound:Stop() end
	end)
end

function CaseSounds.tick()
	if os.clock() - tickedAt < TICK_GAP then return end
	tickedAt = os.clock()
	CaseSounds.play("Tick", 0.96 + 0.08 * math.random())
end

-- The big moment. power: 0.7 for a Rare to 1.6 for a Legendary; bigger wins are deeper and louder.
function CaseSounds.win(power: number)
	QuietShots(WIN_QUIET)
	CaseSounds.play("Boom", 1.25 - 0.3 * power, 0.65 * power)
end

function CaseSounds.stopAll()
	for name in sounds do stop(name) end
end

-- The Sounds stay parented: Roblox unloads a recording nothing uses, and the next play would start late.
function CaseSounds.build(parent: Instance)
	local all: { Instance } = {}
	for name, c in CLIPS do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Parent = "Case" .. name, `rbxassetid://{c.id}`, parent
		sounds[name] = sound
		table.insert(all, sound)
	end
	Downloads.later(Downloads.MENUS, all)
end

return CaseSounds
