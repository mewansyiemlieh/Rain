-- ============================================================
-- ThunderstormLocalScript.lua  —  FINAL ULTIMATE EDITION
-- StarterPlayer > StarterPlayerScripts  (LocalScript)
-- ============================================================
--  FEATURES IN THIS BUILD
--  ─────────────────────────────────────────────────────────
--  RAIN
--   • Constant seamless rain — drops fully recycle, zero gaps
--   • Density scales live with storm phase (drizzle → downpour)
--   • Wind-angle updates every frame (gusts tilt rain in real time)
--
--  CLOUDS
--   • 6 layered volumetric cloud planes with per-patch turbulence
--   • Parallax scrolling: each layer moves at a different speed
--   • Patches pulse darker during gusts
--   • Clouds follow camera height so they never drift away
--
--  FOG
--   • 8 ground-fog planes that drift and wrap around the player
--   • Density thickens during wind gusts
--   • Lighting FogEnd/FogStart also shift with intensity
--
--  LIGHTNING
--   • Fractal bolt: main shaft + 4 branches + 2 sub-branches
--   • Ground-strike glow disk + PointLight at impact
--   • Multi-flash sequence with random timing between flashes
--   • Frequency doubles during peak storm phase
--
--  THUNDER
--   • Crack sound delayed by simulated distance
--   • Tail volume fades out over ~3 s
--   • Distant echo rumble follows 1–2 s after initial crack
--   • Low-pass pitch variation (PlaybackSpeed) per strike
--
--  WIND
--   • Periodic gusts (8–20 s apart, 3–7 s long)
--   • Gusts tilt rain, accelerate clouds/fog, swell wind sound,
--     darken atmosphere, and increase screen water blur
--   • Gust fades in/out smoothly via TweenService
--
--  PUDDLES
--   • Each puddle: dark reflective base + neon gloss sheen
--   • 3 staggered ripple rings with expanding + fading animation
--   • Continuous splash impacts: ring + spike + arcing droplet
--   • Puddles grow in radius over time (capped at PuddleMaxRadius)
--   • Sheen shimmers (sine-wave transparency)
--
--  GROUND SPLATS
--   • Random raindrops hit the ground near the player constantly
--   • Rate scales with storm intensity
--
--  SCREEN EFFECTS
--   • Rain streaks always fall on screen (intensity-scaled count)
--   • Looking up = extra dense drops + wider spread
--   • Water-blur frosted overlay fades in when looking up / peak rain
--   • Per-drop: streak + rounded blob tip, random width/length/speed
--   • All screen UI cleaned up on script removal
--
--  CHARACTER
--   • Wet darkening + reflectance boost applied to all body parts
--   • Restored cleanly on character removal / script destroy
--
--  STORM PHASES
--   • drizzle → building → peak → taper → loops
--   • Every system (rain, fog, sound, screen) lerps to phase target
-- ============================================================

local Players       = game:GetService("Players")
local RunService    = game:GetService("RunService")
local TweenService  = game:GetService("TweenService")
local Lighting      = game:GetService("Lighting")
local SoundService  = game:GetService("SoundService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ============================================================
-- CONFIGURATION
-- ============================================================
local CFG = {
    -- Rain
    RainDensity     = 1200,
    RainSpeed       = 70,
    RainLength      = 2.5,
    RainSpread      = 145,
    RainHeight      = 100,
    RainWindAngle   = 15,       -- base degrees of slant
    RainColor       = Color3.fromRGB(148, 180, 215),
    RainMinAlpha    = 0.26,

    -- Storm phases
    PhaseDurations  = { 35, 55, 85, 45 },           -- seconds per phase
    PhaseNames      = { "drizzle","building","peak","taper" },
    PhaseDensity    = { 280, 620, 1200, 480 },       -- visible drops per phase
    PhaseWindMult   = { 0.35, 0.65, 1.0, 0.55 },
    PhaseIntensity  = { 0.15, 0.50, 1.0, 0.42 },    -- 0..1

    -- Lightning
    LightningMinDelay   = 5,
    LightningMaxDelay   = 16,
    LightningFlashes    = 4,
    LightningBrightness = 10,

    -- Thunder audio (free Roblox IDs)
    ThunderIds = {
        "rbxassetid://9119713951",   -- distant rumble
        "rbxassetid://9119714203",   -- close crack
        "rbxassetid://9119713636",   -- medium roll
    },
    RainAmbientId = "rbxassetid://9125402735",
    WindAmbientId = "rbxassetid://9119713951",      -- repitched as howl

    -- Lighting
    FogColor        = Color3.fromRGB(24, 30, 48),
    FogEnd          = 300,
    FogStart        = 25,
    AmbientColor    = Color3.fromRGB(13, 17, 32),
    OutdoorAmbient  = Color3.fromRGB(19, 25, 44),

    -- Volumetric Clouds
    CloudLayers     = 6,
    CloudSpread     = 240,
    CloudLayerGap   = 22,
    CloudBaseH      = 60,
    CloudScrollXZ   = Vector2.new(7.5, 3.2),
    CloudDark       = Color3.fromRGB(11, 14, 23),
    CloudMid        = Color3.fromRGB(19, 23, 37),
    CloudPatches    = 35,
    CloudMinSz      = 20,
    CloudMaxSz      = 92,

    -- Fog planes
    FogPlanes       = 8,
    FogPlaneMaxH    = 8,
    FogPlaneColor   = Color3.fromRGB(16, 24, 42),
    FogScrollXZ     = Vector2.new(3.8, 1.4),

    -- Puddles
    PuddleCount     = 24,
    PuddleRadius    = 100,
    PuddleColor     = Color3.fromRGB(14, 26, 50),
    PuddleRefl      = 0.88,
    PuddleAlpha     = 0.14,
    RippleRate      = 0.60,
    SplashRate      = 0.18,
    PuddleGrowth    = 0.010,    -- radius studs/s during rain
    PuddleMaxR      = 10,

    -- Wind
    WindBase        = Vector3.new(9.5, 0, 2.8),
    GustInterval    = Vector2.new(8, 22),
    GustDuration    = Vector2.new(3, 8),
    GustStrength    = Vector2.new(1.6, 3.2),

    -- Ground splats
    SplatRadius     = 20,
    SplatRate       = 0.038,

    -- Screen drops
    MaxScreenDrops  = 50,
    DropSpawnRate   = 0.055,
    LookUpThresh    = 0.08,     -- lower = triggers looking-up sooner
    BlurMaxOpacity  = 0.22,     -- 0=fully clear, 1=fully opaque overlay

    -- Wet character
    WetDarken       = 0.28,
    WetRefl         = 0.48,
}

-- ============================================================
-- STORM STATE
-- ============================================================
local storm = {
    phase        = 1,
    intensity    = CFG.PhaseIntensity[1],
    windMult     = CFG.PhaseWindMult[1],
    gustActive   = false,
    gustStrength = 1.0,
    tick         = 0,
}

-- ============================================================
-- LIGHTING
-- ============================================================
Lighting.FogColor        = CFG.FogColor
Lighting.FogEnd          = CFG.FogEnd
Lighting.FogStart        = CFG.FogStart
Lighting.Ambient         = CFG.AmbientColor
Lighting.OutdoorAmbient  = CFG.OutdoorAmbient
Lighting.Brightness      = 0.50
Lighting.ClockTime       = 14
Lighting.GeographicLatitude = 41.7

local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
atmo.Density = 0.82; atmo.Offset = 0.22
atmo.Color   = Color3.fromRGB(24, 32, 52)
atmo.Decay   = Color3.fromRGB(13, 17, 32)
atmo.Glare   = 0; atmo.Haze = 3.2

local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect", Lighting)
cc.Saturation = -0.42; cc.Contrast = 0.26; cc.Brightness = -0.18
cc.TintColor  = Color3.fromRGB(190, 204, 226)

local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting)
bloom.Intensity = 0.30; bloom.Size = 20; bloom.Threshold = 0.88; bloom.Enabled = true

local lensBlur = Lighting:FindFirstChildOfClass("BlurEffect") or Instance.new("BlurEffect", Lighting)
lensBlur.Size = 0; lensBlur.Enabled = true

-- ============================================================
-- SOUND
-- ============================================================
local sndFolder = Instance.new("Folder")
sndFolder.Name   = "StormSounds"
sndFolder.Parent = SoundService

local function makeSound(id, vol, looped, pitch)
    local s = Instance.new("Sound")
    s.SoundId = id; s.Volume = vol; s.Looped = looped
    s.PlaybackSpeed = pitch or 1
    s.RollOffMaxDistance = 10000
    s.Parent = sndFolder
    return s
end

local rainSnd  = makeSound(CFG.RainAmbientId, 0.45, true)
local windSnd  = makeSound(CFG.WindAmbientId, 0.00, true, 0.52)
rainSnd:Play(); windSnd:Play()

local thunderPool = {}
for i, id in ipairs(CFG.ThunderIds) do
    thunderPool[i] = makeSound(id, 0, false)
end
-- Dedicated echo sound (very slow pitch for distant rumble)
local echoSnd = makeSound(CFG.ThunderIds[1], 0, false, 0.42)
echoSnd.Name = "ThunderEcho"

-- ============================================================
-- HELPER — RAYCAST GROUND
-- ============================================================
local rp_exclude = {}   -- populated after folders exist

local function groundY(x, z)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = rp_exclude
    params.FilterType = Enum.RaycastFilterType.Exclude
    local res = workspace:Raycast(Vector3.new(x, 500, z), Vector3.new(0, -1000, 0), params)
    return res and (res.Position.Y + 0.05) or nil
end

-- ============================================================
-- RAIN SYSTEM
-- ============================================================
local rainFolder = Instance.new("Folder")
rainFolder.Name = "Rain"; rainFolder.Parent = workspace

local drops   = {}
local windRad = math.rad(CFG.RainWindAngle)

local function newDrop()
    local p = Instance.new("Part")
    p.Anchored    = true; p.CanCollide = false; p.CanTouch = false
    p.CanQuery    = false; p.CastShadow = false
    p.Size        = Vector3.new(0.045, CFG.RainLength, 0.045)
    p.Color       = CFG.RainColor
    p.Material    = Enum.Material.Neon
    p.Transparency = CFG.RainMinAlpha
    p.Parent      = rainFolder
    return p
end

local function randRainCF(camPos)
    local rx = (math.random() - 0.5) * CFG.RainSpread * 2
    local rz = (math.random() - 0.5) * CFG.RainSpread * 2
    local ry = camPos.Y + (math.random() * CFG.RainHeight * 2) - CFG.RainHeight * 0.5
    return CFrame.new(camPos.X + rx, ry, camPos.Z + rz) * CFrame.Angles(windRad, 0, 0)
end

for _ = 1, CFG.RainDensity do
    local d = newDrop()
    d.CFrame = randRainCF(camera.CFrame.Position)
    drops[#drops + 1] = { p = d, on = true }
end

local function syncRainDensity(intensity)
    local want = math.floor(CFG.PhaseDensity[1] + (CFG.PhaseDensity[3] - CFG.PhaseDensity[1]) * intensity)
    for i, d in ipairs(drops) do
        local should = (i <= want)
        if should ~= d.on then
            d.on = should
            d.p.Transparency = should and CFG.RainMinAlpha or 1
        end
    end
end

-- ============================================================
-- VOLUMETRIC CLOUD SYSTEM
-- ============================================================
local cloudFolder = Instance.new("Folder")
cloudFolder.Name = "Clouds"; cloudFolder.Parent = workspace

local cloudLayers = {}

local function mkPatch(x, y, z, sx, sz, col, alpha)
    local p = Instance.new("Part")
    p.Anchored   = true; p.CanCollide = false; p.CanTouch = false
    p.CanQuery   = false; p.CastShadow = false
    p.Size       = Vector3.new(sx, math.random(3, 10), sz)
    p.Color      = col; p.Material = Enum.Material.SmoothPlastic
    p.Transparency = alpha; p.CFrame = CFrame.new(x, y, z)
    p.Parent     = cloudFolder
    return p
end

do
    local camPos = camera.CFrame.Position
    for L = 1, CFG.CloudLayers do
        local lh = camPos.Y + CFG.CloudBaseH + (L - 1) * CFG.CloudLayerGap
        local t  = (L - 1) / math.max(CFG.CloudLayers - 1, 1)
        local col= CFG.CloudDark:Lerp(CFG.CloudMid, 1 - t)
        local sp = CFG.CloudSpread
        local sm = 0.50 + L * 0.20
        local patches = {}

        for _ = 1, CFG.CloudPatches do
            local px  = camPos.X + (math.random() - 0.5) * sp * 2
            local pz  = camPos.Z + (math.random() - 0.5) * sp * 2
            local psz = CFG.CloudMinSz + math.random() * (CFG.CloudMaxSz - CFG.CloudMinSz)
            local pz2 = psz * (0.4 + math.random() * 0.7)
            local al  = 0.50 + math.random() * 0.34
            patches[#patches+1] = {
                p   = mkPatch(px, lh, pz, psz, pz2, col, al),
                ba  = al,
                wo  = math.random() * math.pi * 2,
            }
        end
        cloudLayers[#cloudLayers+1] = {
            patches = patches, h = lh,
            sx = CFG.CloudScrollXZ.X * sm,
            sz = CFG.CloudScrollXZ.Y * sm,
        }
    end
end

-- ============================================================
-- VOLUMETRIC FOG PLANES
-- ============================================================
local fogFolder = Instance.new("Folder")
fogFolder.Name = "Fog"; fogFolder.Parent = workspace

local fogPlanes = {}

do
    local camPos = camera.CFrame.Position
    for i = 1, CFG.FogPlanes do
        local ho  = (i / CFG.FogPlanes) * CFG.FogPlaneMaxH
        local al  = 0.66 + (i / CFG.FogPlanes) * 0.24
        local sz  = 290 - i * 14
        local sm  = 0.30 + i * 0.16
        local fp  = Instance.new("Part")
        fp.Anchored  = true; fp.CanCollide = false; fp.CanTouch = false
        fp.CanQuery  = false; fp.CastShadow = false
        fp.Size      = Vector3.new(sz, 0.4, sz)
        fp.Color     = CFG.FogPlaneColor
        fp.Material  = Enum.Material.SmoothPlastic
        fp.Transparency = al
        fp.CFrame    = CFrame.new(camPos.X, camPos.Y - 10 + ho, camPos.Z)
        fp.Parent    = fogFolder
        fogPlanes[#fogPlanes+1] = { p = fp, sx = CFG.FogScrollXZ.X * sm,
            sz = CFG.FogScrollXZ.Y * sm, ho = ho, ba = al }
    end
end

-- Now populate raycast exclusion list
rp_exclude = { rainFolder, cloudFolder, fogFolder }
-- puddle folder will be added below

-- ============================================================
-- SPLASH HELPER
-- ============================================================
local puddleFolder = Instance.new("Folder")
puddleFolder.Name = "Puddles"; puddleFolder.Parent = workspace
table.insert(rp_exclude, puddleFolder)

local function spawnSplash(x, y, z, r)
    r = r or 0.5
    -- Expanding ring
    local ring = Instance.new("Part")
    ring.Anchored=true; ring.CanCollide=false; ring.CanTouch=false
    ring.CanQuery=false; ring.CastShadow=false
    ring.Size        = Vector3.new(0.1, 0.02, 0.1)
    ring.Color       = Color3.fromRGB(100, 155, 208)
    ring.Material    = Enum.Material.Neon
    ring.Transparency = 0.30
    ring.CFrame      = CFrame.new(x, y + 0.04, z)
    ring.Parent      = puddleFolder

    -- Vertical spike
    local spike = Instance.new("Part")
    spike.Anchored=true; spike.CanCollide=false; spike.CanTouch=false
    spike.CanQuery=false; spike.CastShadow=false
    spike.Size        = Vector3.new(0.06, 0.28, 0.06)
    spike.Color       = Color3.fromRGB(135, 180, 225)
    spike.Material    = Enum.Material.Neon
    spike.Transparency = 0.22
    spike.CFrame      = CFrame.new(x, y + 0.14, z)
    spike.Parent      = puddleFolder

    -- Arcing droplet
    local arc = Instance.new("Part")
    arc.Anchored=true; arc.CanCollide=false; arc.CanTouch=false
    arc.CanQuery=false; arc.CastShadow=false
    arc.Shape        = Enum.PartType.Ball
    arc.Size         = Vector3.new(0.08, 0.08, 0.08)
    arc.Color        = Color3.fromRGB(145, 190, 235)
    arc.Material     = Enum.Material.Neon
    arc.Transparency = 0.38
    arc.CFrame       = CFrame.new(x, y + 0.18, z)
    arc.Parent       = puddleFolder

    local a  = math.random() * math.pi * 2
    local ad = r * 0.95

    TweenService:Create(ring, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.new(r * 2.6, 0.02, r * 2.6), Transparency = 1 }):Play()
    TweenService:Create(spike, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.new(0.03, 0.03, 0.03), Transparency = 1 }):Play()
    TweenService:Create(arc, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { CFrame = CFrame.new(x + math.cos(a)*ad, y + 0.02, z + math.sin(a)*ad),
          Transparency = 1 }):Play()

    task.delay(0.52, function()
        if ring.Parent  then ring:Destroy()  end
        if spike.Parent then spike:Destroy() end
        if arc.Parent   then arc:Destroy()   end
    end)
end

-- ============================================================
-- PUDDLE SYSTEM
-- ============================================================
local puddles = {}

local function spawnPuddle(x, z)
    local gy = groundY(x, z)
    if not gy then return end

    local r = 1.4 + math.random() * 3.0   -- start radius

    local base = Instance.new("Part")
    base.Anchored=true; base.CanCollide=false; base.CanTouch=false
    base.CanQuery=false; base.CastShadow=false
    base.Size        = Vector3.new(r*2, 0.04, r*1.4)
    base.Color       = CFG.PuddleColor
    base.Material    = Enum.Material.SmoothPlastic
    base.Reflectance = CFG.PuddleRefl
    base.Transparency= CFG.PuddleAlpha
    base.CFrame      = CFrame.new(x, gy, z)
    base.Parent      = puddleFolder

    local sheen = Instance.new("Part")
    sheen.Anchored=true; sheen.CanCollide=false; sheen.CanTouch=false
    sheen.CanQuery=false; sheen.CastShadow=false
    sheen.Size        = Vector3.new(r*1.85, 0.01, r*1.18)
    sheen.Color       = Color3.fromRGB(148, 188, 238)
    sheen.Material    = Enum.Material.Neon
    sheen.Transparency= 0.80
    sheen.CFrame      = CFrame.new(x, gy + 0.03, z)
    sheen.Parent      = puddleFolder

    local ripples = {}
    for i = 1, 3 do
        local rp = Instance.new("Part")
        rp.Anchored=true; rp.CanCollide=false; rp.CanTouch=false
        rp.CanQuery=false; rp.CastShadow=false
        rp.Size        = Vector3.new(0.1, 0.02, 0.1)
        rp.Color       = Color3.fromRGB(82, 136, 200)
        rp.Material    = Enum.Material.Neon
        rp.Transparency= 1
        rp.CFrame      = CFrame.new(x, gy + 0.055, z)
        rp.Parent      = puddleFolder
        ripples[i]     = { p = rp, ph = (i-1)/3, on = false }
    end

    puddles[#puddles+1] = {
        base    = base, sheen = sheen, ripples = ripples,
        x = x, z = z, gy = gy, r = r,
        ripT = math.random() * CFG.RippleRate,
        splT = math.random() * CFG.SplashRate,
    }
end

local function initPuddles()
    local char = player.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos = root.Position
    for _ = 1, CFG.PuddleCount do
        local a = math.random() * math.pi * 2
        local d = math.random(5, CFG.PuddleRadius)
        spawnPuddle(pos.X + math.cos(a)*d, pos.Z + math.sin(a)*d)
    end
end

local function clearPuddles()
    for _, pd in ipairs(puddles) do
        if pd.base.Parent  then pd.base:Destroy()  end
        if pd.sheen.Parent then pd.sheen:Destroy() end
        for _, rd in ipairs(pd.ripples) do
            if rd.p.Parent then rd.p:Destroy() end
        end
    end
    puddles = {}
end

-- ============================================================
-- GROUND SPLAT SYSTEM
-- ============================================================
local splatT = 0

local function doGroundSplat()
    local char = player.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos = root.Position
    local a   = math.random() * math.pi * 2
    local d   = math.random(1, CFG.SplatRadius)
    local gy  = groundY(pos.X + math.cos(a)*d, pos.Z + math.sin(a)*d)
    if gy then
        spawnSplash(pos.X + math.cos(a)*d, gy, pos.Z + math.sin(a)*d, 0.38)
    end
end

-- ============================================================
-- SCREEN RAIN + WATER OVERLAY
-- ============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "ScreenRain"; gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true; gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player.PlayerGui

-- Full-screen frosted water overlay
local overlay = Instance.new("Frame")
overlay.Size    = UDim2.new(1,0,1,0)
overlay.BackgroundColor3 = Color3.fromRGB(135, 172, 218)
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0; overlay.ZIndex = 3
overlay.Parent = gui

local ovGrad = Instance.new("UIGradient")
ovGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0,   Color3.fromRGB(115,155,208)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(155,192,232)),
    ColorSequenceKeypoint.new(1,   Color3.fromRGB(100,142,200)),
})
ovGrad.Rotation = 48; ovGrad.Parent = overlay

-- Larger persistent "stuck" water drops on screen (don't fall, just sit)
local stuckDrops = {}
local function addStuckDrop()
    if #stuckDrops >= 12 then return end
    local f = Instance.new("Frame")
    f.Size   = UDim2.new(0, math.random(5,14), 0, math.random(6,18))
    f.Position = UDim2.new(math.random(), 0, math.random(), 0)
    f.BackgroundColor3 = Color3.fromRGB(160, 205, 240)
    f.BackgroundTransparency = 0.35 + math.random() * 0.30
    f.BorderSizePixel = 0; f.ZIndex = 4; f.Parent = gui
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1,0); c.Parent = f
    -- Subtle downward gravity-drip: very slow
    stuckDrops[#stuckDrops+1] = { f = f, vy = 0.004 + math.random()*0.008, py = f.Position.Y.Scale }
    task.delay(4 + math.random()*6, function()
        for i = #stuckDrops,1,-1 do
            if stuckDrops[i].f == f then table.remove(stuckDrops,i) end
        end
        TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency=1 }):Play()
        task.delay(0.65, function() if f.Parent then f:Destroy() end end)
    end)
end

-- Falling streaks
local fallingDrops = {}
local dropTimer    = 0
local overlayAlpha = 1   -- 1 = fully transparent (invisible)

local function spawnFallingDrop(lookingUp)
    if #fallingDrops >= CFG.MaxScreenDrops then return end
    local h   = math.random(20, lookingUp and 110 or 80)
    local w   = math.random(1, lookingUp and 4 or 3)
    local s   = Instance.new("Frame")
    s.Size    = UDim2.new(0, w, 0, h)
    s.Position= UDim2.new(math.random(), math.random(-5,5)/100, -0.18, 0)
    s.BackgroundColor3 = Color3.fromRGB(172, 210, 242)
    s.BackgroundTransparency = 0.12 + math.random() * 0.38
    s.BorderSizePixel = 0; s.ZIndex = 10; s.Rotation = math.random(-6,6)
    s.Parent  = gui

    local c1 = Instance.new("UICorner"); c1.CornerRadius = UDim.new(0,1); c1.Parent = s

    local blob = Instance.new("Frame")
    blob.Size  = UDim2.new(0, math.random(5,10), 0, math.random(4,8))
    blob.Position = UDim2.new(0.5,-5,1,-4)
    blob.BackgroundColor3 = Color3.fromRGB(152,200,238)
    blob.BackgroundTransparency = 0.30; blob.BorderSizePixel = 0
    blob.ZIndex = 11; blob.Parent = s
    local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(1,0); c2.Parent = blob

    fallingDrops[#fallingDrops+1] = {
        s = s, blob = blob,
        py    = -0.18,
        speed = (lookingUp and 0.38 or 0.24) + math.random()*0.28,
        sa    = s.BackgroundTransparency,
        dead  = false,
    }
end

local function updateScreen(dt, intensity)
    -- spawn stuck drops occasionally at peak rain
    if intensity > 0.6 and math.random() < dt * 0.4 then
        addStuckDrop()
    end

    -- update stuck drops (slow gravity drip)
    for _, sd in ipairs(stuckDrops) do
        sd.py = sd.py + sd.vy * dt
        sd.f.Position = UDim2.new(sd.f.Position.X.Scale, 0, sd.py, 0)
    end

    -- spawn falling drops
    local camUp    = camera.CFrame.LookVector.Y
    local lookingUp= camUp > CFG.LookUpThresh
    local rate     = CFG.DropSpawnRate * (lookingUp and 0.55 or 1.0)
                     / math.max(intensity, 0.1)
    dropTimer = dropTimer - dt
    if dropTimer <= 0 then
        dropTimer = rate
        spawnFallingDrop(lookingUp)
    end

    -- update falling drops
    for i = #fallingDrops, 1, -1 do
        local d = fallingDrops[i]
        if d.dead or not d.s.Parent then
            table.remove(fallingDrops, i)
        else
            d.py = d.py + d.speed * dt
            local fadeT = math.clamp((d.py - 0.70) / 0.30, 0, 1)
            d.s.BackgroundTransparency    = d.sa + fadeT * (1 - d.sa)
            d.blob.BackgroundTransparency = math.min(0.30 + fadeT * 0.70, 0.99)
            d.s.Position = UDim2.new(d.s.Position.X.Scale, 0, d.py, 0)
            if d.py > 1.18 then
                d.s:Destroy(); d.dead = true
                table.remove(fallingDrops, i)
            end
        end
    end

    -- Overlay: thicken when looking up or during heavy rain
    local upFactor  = math.max(0, camUp - CFG.LookUpThresh) / (1 - CFG.LookUpThresh)
    local targetAlpha = 1 - math.clamp(intensity * 0.14 + upFactor * 0.68, 0, CFG.BlurMaxOpacity)
    overlayAlpha = overlayAlpha + (targetAlpha - overlayAlpha) * math.min(dt * 2.2, 1)
    overlay.BackgroundTransparency = math.clamp(overlayAlpha, 1 - CFG.BlurMaxOpacity, 1)

    -- Lens blur: subtle during heavy rain
    lensBlur.Size = intensity * 2.5 * (lookingUp and 2 or 1)
end

-- ============================================================
-- WET CHARACTER EFFECT
-- ============================================================
local wetData = {}; local isWet = false

local function setWet(char, wet)
    if wet == isWet then return end
    isWet = wet
    if wet then
        wetData = {}
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                wetData[#wetData+1] = { p=p, oc=p.Color, or_=p.Reflectance }
                p.Color       = p.Color:Lerp(Color3.fromRGB(18,28,48), CFG.WetDarken)
                p.Reflectance = math.min(p.Reflectance + CFG.WetRefl, 0.92)
            end
        end
    else
        for _, d in ipairs(wetData) do
            if d.p and d.p.Parent then
                d.p.Color = d.oc; d.p.Reflectance = d.or_
            end
        end
        wetData = {}
    end
end

-- ============================================================
-- LIGHTNING SYSTEM
-- ============================================================
local boltActive = false

local function flashLightning(lx, lz)
    if boltActive then return end
    boltActive = true

    local bh  = math.random(55, 100)
    local gy  = groundY(lx, lz) or 0
    local topY= gy + bh
    local parts= {}

    local function mkSeg(x1, y1, z1, x2, y2, z2, thick, alpha)
        local mid = Vector3.new((x1+x2)/2, (y1+y2)/2, (z1+z2)/2)
        local len = (Vector3.new(x2,y2,z2) - Vector3.new(x1,y1,z1)).Magnitude
        if len < 1 then return end
        local p = Instance.new("Part")
        p.Anchored=true; p.CanCollide=false; p.CanTouch=false
        p.CanQuery=false; p.CastShadow=false
        p.Size     = Vector3.new(thick, len, thick)
        p.Color    = Color3.fromRGB(215, 230, 255)
        p.Material = Enum.Material.Neon
        p.Transparency = alpha
        -- point from pt1 to pt2
        local dir  = (Vector3.new(x2,y2,z2) - Vector3.new(x1,y1,z1)).Unit
        p.CFrame   = CFrame.new(mid, mid + dir) * CFrame.Angles(math.pi/2, 0, 0)
        p.Parent   = workspace
        parts[#parts+1] = p
    end

    -- Main shaft (segmented zigzag)
    local sx, sz = lx, lz
    local prevX, prevZ = lx, lz
    local segs = math.random(3, 5)
    for i = 1, segs do
        local t   = i / segs
        local ny  = gy + bh * (1 - t)
        local ox  = (math.random() - 0.5) * 5
        local oz  = (math.random() - 0.5) * 5
        mkSeg(prevX, ny + bh/segs, prevZ, sx+ox, ny, sz+oz, 0.18, 0.0)
        prevX = sx+ox; prevZ = sz+oz
    end

    -- 4 branches
    for b = 1, 4 do
        local startY = gy + bh * (0.30 + b * 0.13)
        local blen   = bh * (0.18 + math.random() * 0.20)
        local bx2    = lx + math.random(-10, 10)
        local bz2    = lz + math.random(-10, 10)
        mkSeg(lx, startY, lz, bx2, startY - blen, bz2, 0.10 - b*0.01, 0.08 + b*0.09)

        -- sub-branch off 2nd branch
        if b == 2 then
            local sblen = blen * 0.45
            mkSeg(bx2, startY - blen, bz2,
                bx2 + math.random(-6,6), startY - blen - sblen, bz2 + math.random(-6,6),
                0.06, 0.25)
        end
    end

    -- Ground glow disk
    local glow = Instance.new("Part")
    glow.Anchored=true; glow.CanCollide=false; glow.CanTouch=false
    glow.CanQuery=false; glow.CastShadow=false
    glow.Size      = Vector3.new(10, 0.1, 10)
    glow.Color     = Color3.fromRGB(200, 220, 255)
    glow.Material  = Enum.Material.Neon; glow.Transparency = 0.22
    glow.CFrame    = CFrame.new(lx, gy + 0.06, lz)
    glow.Parent    = workspace; parts[#parts+1] = glow

    -- Strike PointLight
    local pl = Instance.new("PointLight")
    pl.Brightness = 8; pl.Range = 80
    pl.Color = Color3.fromRGB(200, 220, 255); pl.Parent = glow

    -- Flash sequence
    local function doFlash(n)
        if n <= 0 then
            TweenService:Create(cc, TweenInfo.new(0.38), { Brightness=-0.18, Saturation=-0.42 }):Play()
            TweenService:Create(bloom, TweenInfo.new(0.38), { Intensity=0.30 }):Play()
            Lighting.Brightness = 0.50
            task.wait(0.42)
            for _, pp in ipairs(parts) do if pp.Parent then pp:Destroy() end end
            boltActive = false
            return
        end
        cc.Brightness    = 1.10
        cc.Saturation    = 0.20
        bloom.Intensity  = 5.5
        Lighting.Brightness = CFG.LightningBrightness
        task.wait(0.036 + math.random()*0.015)
        cc.Brightness    = -0.06
        Lighting.Brightness = 0.80
        task.wait(0.045 + math.random()*0.085)
        doFlash(n - 1)
    end
    doFlash(CFG.LightningFlashes)

    -- Thunder: crack + echo
    local dist = math.random(2, 11)
    task.delay(dist * 0.10, function()
        local s = thunderPool[math.random(#thunderPool)]
        s.Volume        = math.clamp(1.7 - dist*0.09, 0.18, 1.4)
        s.PlaybackSpeed = math.random(88, 112) / 100
        s:Play()
        task.delay(0.45, function()
            TweenService:Create(s, TweenInfo.new(3.2), { Volume = 0 }):Play()
        end)
    end)

    -- Distant rolling echo
    task.delay(dist * 0.10 + 1.0 + math.random() * 2.0, function()
        echoSnd.Volume        = math.clamp(0.65 - dist*0.04, 0.08, 0.65)
        echoSnd.PlaybackSpeed = 0.40 + math.random()*0.12
        echoSnd:Play()
        task.delay(0.9, function()
            TweenService:Create(echoSnd, TweenInfo.new(4.5), { Volume = 0 }):Play()
        end)
    end)
end

-- ============================================================
-- ASYNC LOOPS
-- ============================================================
task.spawn(function()  -- Lightning loop
    while true do
        local wait = CFG.LightningMinDelay + math.random() * (CFG.LightningMaxDelay - CFG.LightningMinDelay)
        if storm.phase == 3 then wait = wait * 0.50 end  -- more frequent at peak
        task.wait(wait)
        local char = player.Character
        if char then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                local a  = math.random() * math.pi * 2
                local d  = math.random(22, 105)
                local pos= root.Position
                flashLightning(pos.X + math.cos(a)*d, pos.Z + math.sin(a)*d)
            end
        end
    end
end)

task.spawn(function()  -- Phase cycle loop
    while true do
        task.wait(CFG.PhaseDurations[storm.phase])
        storm.phase = storm.phase % 4 + 1
        print("[Storm] Phase →", CFG.PhaseNames[storm.phase])
    end
end)

task.spawn(function()  -- Wind gust loop
    task.wait(4)        -- initial calm
    while true do
        local waitT = CFG.GustInterval.X + math.random() * (CFG.GustInterval.Y - CFG.GustInterval.X)
        task.wait(waitT)
        local dur = CFG.GustDuration.X + math.random() * (CFG.GustDuration.Y - CFG.GustDuration.X)
        local str = CFG.GustStrength.X + math.random() * (CFG.GustStrength.Y - CFG.GustStrength.X)
        storm.gustActive   = true
        storm.gustStrength = str
        -- Wind howl swell
        TweenService:Create(windSnd,  TweenInfo.new(1.4), { Volume = 0.58 * str / CFG.GustStrength.Y }):Play()
        TweenService:Create(atmo,     TweenInfo.new(1.8), { Density = 0.90 }):Play()
        -- Rain leans harder during gust (handled in render loop via gustWindRad)
        task.wait(dur)
        storm.gustActive   = false
        storm.gustStrength = 1.0
        TweenService:Create(windSnd,  TweenInfo.new(3.5), { Volume = 0.06 }):Play()
        TweenService:Create(atmo,     TweenInfo.new(3.5), { Density = 0.82 }):Play()
    end
end)

-- Soft wind fade-in at start
task.delay(2, function()
    TweenService:Create(windSnd, TweenInfo.new(5), { Volume = 0.06 }):Play()
end)

-- ============================================================
-- MAIN RENDER LOOP
-- ============================================================
RunService.RenderStepped:Connect(function(dt)
    storm.tick = storm.tick + dt

    -- Lerp intensity toward phase target
    local targetI = CFG.PhaseIntensity[storm.phase]
    storm.intensity = storm.intensity + (targetI - storm.intensity) * dt * 0.28
    local I = storm.intensity   -- shorthand

    -- Wind multipliers
    local gM = storm.gustActive and storm.gustStrength or 1.0
    local pM = CFG.PhaseWindMult[storm.phase]
    local eWind = CFG.WindBase * pM * gM
    local windX, windZ = eWind.X * dt, eWind.Z * dt
    local wRad  = math.rad(CFG.RainWindAngle * pM * gM)

    local camCF  = camera.CFrame
    local camPos = camCF.Position

    -- Sound
    rainSnd.Volume = 0.38 + I * 0.58

    -- Dynamic fog
    Lighting.FogEnd   = CFG.FogEnd   - I * 60 - (storm.gustActive and 30 or 0)
    Lighting.FogStart = CFG.FogStart + I * 5

    -- Rain density
    syncRainDensity(I)

    -- ── Rain drops ──────────────────────────────────────────
    for _, d in ipairs(drops) do
        if not d.on then continue end
        local pos = d.p.Position
        local nx  = pos.X + windX
        local nz  = pos.Z + windZ
        local ny  = pos.Y - CFG.RainSpeed * dt

        if ny < camPos.Y - CFG.RainHeight * 0.58 then
            nx = camPos.X + (math.random()-0.5) * CFG.RainSpread * 2
            nz = camPos.Z + (math.random()-0.5) * CFG.RainSpread * 2
            ny = camPos.Y + CFG.RainHeight * 0.92
        end
        if math.abs(nx - camPos.X) > CFG.RainSpread * 1.06 then
            nx = camPos.X + (math.random()-0.5) * CFG.RainSpread * 2
            nz = camPos.Z + (math.random()-0.5) * CFG.RainSpread * 2
        end
        if math.abs(nz - camPos.Z) > CFG.RainSpread * 1.06 then
            nx = camPos.X + (math.random()-0.5) * CFG.RainSpread * 2
            nz = camPos.Z + (math.random()-0.5) * CFG.RainSpread * 2
        end
        d.p.CFrame = CFrame.new(nx, ny, nz) * CFrame.Angles(wRad, 0, 0)
    end

    -- ── Volumetric clouds ────────────────────────────────────
    for li, layer in ipairs(cloudLayers) do
        local targetH = camPos.Y + CFG.CloudBaseH + (li-1) * CFG.CloudLayerGap
        layer.h = layer.h + (targetH - layer.h) * 0.012

        for _, pd in ipairs(layer.patches) do
            local pp  = pd.p
            local pos = pp.Position
            local nx  = pos.X + layer.sx * gM * dt
            local nz  = pos.Z + layer.sz * gM * dt
            local wobble = math.sin(storm.tick * 0.38 + pd.wo) * 1.4
            local ny  = layer.h + wobble

            local sp = CFG.CloudSpread
            if math.abs(nx - camPos.X) > sp then
                nx = camPos.X + (math.random()-0.5) * sp * 2
                nz = camPos.Z + (math.random()-0.5) * sp * 2
            end
            if math.abs(nz - camPos.Z) > sp then
                nx = camPos.X + (math.random()-0.5) * sp * 2
                nz = camPos.Z + (math.random()-0.5) * sp * 2
            end
            pp.CFrame = CFrame.new(nx, ny, nz)

            -- Pulse opacity on gusts
            if storm.gustActive then
                local gp = math.sin(storm.tick * 3.8) * 0.045
                pp.Transparency = math.clamp(pd.ba - gp, 0.44, 0.93)
            end
        end
    end

    -- ── Fog planes ───────────────────────────────────────────
    local char    = player.Character
    local rootPos = camPos
    if char then
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then rootPos = root.Position end
    end

    for _, fp in ipairs(fogPlanes) do
        local nx = fp.p.Position.X + fp.sx * gM * dt
        local nz = fp.p.Position.Z + fp.sz * gM * dt
        local ny = rootPos.Y + fp.ho

        local sz = 148
        if math.abs(nx - camPos.X) > sz then
            nx = camPos.X + (math.random()-0.5) * sz * 2
            nz = camPos.Z + (math.random()-0.5) * sz * 2
        end
        if math.abs(nz - camPos.Z) > sz then
            nx = camPos.X + (math.random()-0.5) * sz * 2
            nz = camPos.Z + (math.random()-0.5) * sz * 2
        end
        fp.p.CFrame = CFrame.new(nx, ny, nz)

        local tgt = fp.ba - (storm.gustActive and 0.07 or 0) - I * 0.04
        fp.p.Transparency = fp.p.Transparency + (tgt - fp.p.Transparency) * dt * 1.6
    end

    -- ── Puddles ──────────────────────────────────────────────
    for _, pd in ipairs(puddles) do
        -- Grow
        if pd.r < CFG.PuddleMaxR then
            pd.r = math.min(pd.r + CFG.PuddleGrowth * I * dt, CFG.PuddleMaxR)
            pd.base.Size  = Vector3.new(pd.r*2, 0.04, pd.r*1.4)
            pd.sheen.Size = Vector3.new(pd.r*1.85, 0.01, pd.r*1.18)
        end

        -- Splashes
        pd.splT = pd.splT - dt * (0.5 + I)
        if pd.splT <= 0 then
            pd.splT = CFG.SplashRate + math.random()*0.22
            local sx = pd.x + (math.random()-0.5) * pd.r * 1.7
            local sz = pd.z + (math.random()-0.5) * pd.r * 1.1
            spawnSplash(sx, pd.gy, sz, pd.r * 0.28)
        end

        -- Ripples
        pd.ripT = pd.ripT - dt
        if pd.ripT <= 0 then
            pd.ripT = CFG.RippleRate * (0.45 + (1-I)*0.55) + math.random()*0.28
            for _, rd in ipairs(pd.ripples) do rd.on = true end
        end
        for _, rd in ipairs(pd.ripples) do
            if rd.on and rd.p and rd.p.Parent then
                rd.ph = rd.ph + dt / (CFG.RippleRate * 0.88)
                if rd.ph > 1 then rd.ph = 0; rd.on = false end
                local t  = math.clamp(rd.ph, 0, 1)
                local r  = pd.r * t * 1.65
                rd.p.Size        = Vector3.new(r*2, 0.02, r*1.4)
                rd.p.Transparency= 0.30 + t * 0.67
                rd.p.CFrame      = CFrame.new(pd.x, pd.gy + 0.06, pd.z)
            end
        end

        -- Sheen shimmer
        if pd.sheen and pd.sheen.Parent then
            pd.sheen.Transparency = 0.74 + math.sin(storm.tick * 2.9 + pd.x * 0.12) * 0.08
        end
    end

    -- ── Ground splats ────────────────────────────────────────
    splatT = splatT - dt * I
    if splatT <= 0 then
        splatT = CFG.SplatRate + math.random() * 0.055
        doGroundSplat()
    end

    -- ── Screen effects ───────────────────────────────────────
    updateScreen(dt, I)
end)

-- ============================================================
-- CHARACTER EVENTS
-- ============================================================
local function onCharAdded(char)
    task.wait(1.2)
    clearPuddles(); initPuddles()
    task.wait(1.8); setWet(char, true)
end

player.CharacterAdded:Connect(onCharAdded)
player.CharacterRemoving:Connect(function(char) setWet(char, false) end)
if player.Character then
    task.spawn(function() onCharAdded(player.Character) end)
end

-- ============================================================
-- CLEANUP
-- ============================================================
script.Destroying:Connect(function()
    rainFolder:Destroy(); cloudFolder:Destroy()
    fogFolder:Destroy();  puddleFolder:Destroy()
    sndFolder:Destroy()
    if gui and gui.Parent then gui:Destroy() end
    if player.Character then setWet(player.Character, false) end
    Lighting.Brightness     = 1
    Lighting.Ambient        = Color3.fromRGB(70,70,70)
    Lighting.OutdoorAmbient = Color3.fromRGB(70,70,70)
    Lighting.FogEnd         = 100000; Lighting.FogStart = 0
    lensBlur.Size           = 0
end)

print("[Thunderstorm FINAL] Loaded — constant rain, gust system, fractal lightning, volumetric clouds/fog, realistic puddles, screen water effects active.")
