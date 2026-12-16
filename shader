--====================================================
-- SHADER INJECT v7  |  Liquid Glass UI (ringan + stabil)
--====================================================
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer
local Terrain = workspace:FindFirstChildOfClass("Terrain")
local TAG = "SI_"
local kp = NumberSequenceKeypoint.new

local G = (getgenv and getgenv()) or _G
if G.__SI_STOP then pcall(G.__SI_STOP) end
for _, n in ipairs({"ShaderInject", "ShaderInjectFX"}) do
	pcall(function() game:GetService("CoreGui")[n]:Destroy() end)
	pcall(function() LP.PlayerGui[n]:Destroy() end)
end
for _, o in ipairs(Lighting:GetChildren()) do
	if o.Name:sub(1, 3) == TAG then pcall(function() o:Destroy() end) end
end
for _, n in ipairs({"Sky", "Aurora"}) do pcall(function() workspace[TAG .. n]:Destroy() end) end

local FILE, OLDFILE = "ShaderInject_v7.json", "ShaderInject_v6.json"
local HAS_FS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local alive = true
local conns = {}
local function track(c) conns[#conns + 1] = c return c end
local EXCL = select(2, pcall(function() return Enum.RaycastFilterType.Exclude end))
if typeof(EXCL) ~= "EnumItem" then EXCL = Enum.RaycastFilterType.Blacklist end

--====================================================
-- ORIGINAL STATE
--====================================================
local orig = {
	Brightness = Lighting.Brightness,
	ExposureCompensation = Lighting.ExposureCompensation,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	ShadowSoftness = Lighting.ShadowSoftness,
	GlobalShadows = Lighting.GlobalShadows,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
}
local origWater = {}
if Terrain then
	origWater = {
		WaterReflectance = Terrain.WaterReflectance,
		WaterTransparency = Terrain.WaterTransparency,
		WaterWaveSize = Terrain.WaterWaveSize,
		WaterWaveSpeed = Terrain.WaterWaveSpeed,
	}
end
local origTech
pcall(function() origTech = gethiddenproperty(Lighting, "Technology") end)

--====================================================
-- CONFIG
--====================================================
local DEFAULT = {
	sat = 0.35, contrast = 0.18, exposure = 0.3, brightness = 2.5,
	tr = 1, tg = 0.96, tb = 0.9,
	bloom = 0.6, bloomSize = 28, bloomThr = 1.6,
	sharp = 0.12, ao = 0.5, shadow = 0.6,
	dofFar = 0.25, dofFocus = 40, atmo = 0.28, haze = 1.2,
	reflect = 0.08, water = 0.6, sunrays = 0.08, vignette = 0.45,
	time = Lighting.ClockTime,
	-- langit
	cloudCover = 0.6, cloudDensity = 0.6, cloudHue = 0.6, cloudSat = 0, cloudVal = 1,
	cloudAlt = 320, cloudSize = 1, cloudSpeed = 1, wind = 4,
	starCount = 3000, moonSize = 14,
	auroraInt = 0.8, auroraSpeed = 1, auroraHue = 0.38, auroraAlt = 380,
	meteorGap = 2, cometGap = 20, skyDist = 350,
	rainAmt = 80, rainSpeed = 1, rainShape = 0.8, rainDark = 0.25,
	thunderGap = 8, thunderFlash = 0.6, snowAmt = 70,
	wetRefl = 0.5, puddles = 16, dryTime = 90,
	-- spesial
	camDist = 8, camHeight = 1.5, camAngle = 0, camFov = 70,
	camTap = 0, camBtnSize = 74, camPX = 0.88, camPY = 0.5, zoomMax = 400,
	-- sistem
	quality = 0.6, uiScale = 1, animUI = 1,
}
local FXK, SKYK = {}, {}
for k in string.gmatch("sat contrast exposure brightness tr tg tb bloom bloomSize bloomThr sharp ao shadow dofFar dofFocus atmo haze reflect water sunrays vignette", "%S+") do FXK[k] = true end
for k in string.gmatch("cloudCover cloudDensity cloudHue cloudSat cloudVal cloudAlt cloudSize cloudSpeed wind starCount moonSize auroraInt auroraSpeed auroraHue auroraAlt meteorGap cometGap skyDist rainAmt rainSpeed rainShape rainDark thunderGap thunderFlash snowAmt wetRefl puddles dryTime", "%S+") do SKYK[k] = true end

local saved
if HAS_FS then
	pcall(function()
		if isfile(FILE) then
			saved = HttpService:JSONDecode(readfile(FILE))
		elseif isfile(OLDFILE) then
			saved = HttpService:JSONDecode(readfile(OLDFILE))
			saved.v = 6
		end
	end)
end
if type(saved) ~= "table" then saved = nil end

local cfg = {}
for k, v in pairs(DEFAULT) do cfg[k] = v end
local states = {}
local keepOn, autoSave, curPreset = true, true, nil
if saved then
	if type(saved.cfg) == "table" then
		for k, v in pairs(saved.cfg) do
			if DEFAULT[k] ~= nil and type(v) == "number" then cfg[k] = v end
		end
	end
	if saved.keep ~= nil then keepOn = saved.keep == true end
	if saved.auto ~= nil then autoSave = saved.auto == true end
	if saved.v == 7 and type(saved.preset) == "number" then curPreset = saved.preset end
	cfg.puddles = math.min(cfg.puddles, 40)
end

local saveTok = 0
local function saveNow()
	if not HAS_FS then return false end
	return (pcall(function()
		writefile(FILE, HttpService:JSONEncode({v = 7, cfg = cfg, on = states, keep = keepOn, auto = autoSave, preset = curPreset}))
	end))
end
local function scheduleSave()
	if not autoSave then return end
	saveTok = saveTok + 1
	local t = saveTok
	task.delay(0.8, function() if t == saveTok and alive then saveNow() end end)
end

--====================================================
-- HELPERS (satu ColorCorrection untuk semua efek warna)
--====================================================
local function fx(class, name, props)
	local o = Lighting:FindFirstChild(TAG .. name)
	if not o or o.ClassName ~= class then
		if o then o:Destroy() end
		o = Instance.new(class)
		o.Name = TAG .. name
		o.Parent = Lighting
	end
	for k, v in pairs(props or {}) do pcall(function() o[k] = v end) end
	return o
end
local function kill(name)
	local o = Lighting:FindFirstChild(TAG .. name)
	if o then o:Destroy() end
end
local function aoCols()
	local a = cfg.ao
	return Color3.fromRGB(math.floor(90 - 50 * a), math.floor(90 - 50 * a), math.floor(95 - 50 * a)),
		Color3.fromRGB(math.floor(120 - 50 * a), math.floor(120 - 50 * a), math.floor(130 - 50 * a))
end
local function tintC() return Color3.new(cfg.tr, cfg.tg, cfg.tb) end
local function ccNeed() return states.hdr or states.grade or states.sharp or states.rain end
local function ccUpdate()
	if not ccNeed() then kill("CC") return end
	local sat, con, bri = 0, 0, 0
	local tr, tg, tb = 1, 1, 1
	if states.hdr then sat = sat + cfg.sat con = con + cfg.contrast bri = bri + 0.02 end
	if states.grade then tr, tg, tb = cfg.tr, cfg.tg, cfg.tb sat = sat + 0.05 con = con + 0.04 end
	if states.sharp then con = con + cfg.sharp * 0.6 end
	if states.rain then
		local d = cfg.rainDark
		sat = sat - d * 0.5
		bri = bri - d * 0.12
		tr, tg, tb = tr * 0.82, tg * 0.88, tb * 0.95
	end
	fx("ColorCorrectionEffect", "CC", {
		Saturation = math.clamp(sat, -1, 1.5), Contrast = math.clamp(con, -1, 1),
		Brightness = math.clamp(bri, -1, 1), TintColor = Color3.new(tr, tg, tb)})
end
local function ccOK() return (not ccNeed()) or Lighting:FindFirstChild(TAG .. "CC") ~= nil end

--====================================================
-- GUI HELPERS
--====================================================
local WHITE = Color3.new(1, 1, 1)
local TXT = Color3.fromRGB(235, 240, 255)
local TXT2 = Color3.fromRGB(170, 185, 225)
local ACC = Color3.fromRGB(110, 210, 255)
local ACC2 = Color3.fromRGB(190, 140, 255)
local ON = Color3.fromRGB(90, 230, 170)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
local function circle(o) return new("UICorner", {CornerRadius = UDim.new(0.5, 0)}, o) end
local function rim(o, thick, a)
	a = a or 0.35
	local s = new("UIStroke", {Color = WHITE, Thickness = thick or 1, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
	new("UIGradient", {Rotation = 45, Transparency = NumberSequence.new({
		kp(0, a), kp(0.5, 0.9), kp(1, math.min(a + 0.25, 1))})}, s)
	return s
end
local function soft(o, tr)
	return new("UIStroke", {Color = WHITE, Thickness = 1, Transparency = tr or 0.86, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
end
local function sheen(o, a, b)
	return new("UIGradient", {Rotation = 115, Transparency = NumberSequence.new({kp(0, a or 0), kp(1, b or 0.3)})}, o)
end
local function label(parent, props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextColor3 = props.TextColor3 or TXT
	props.TextSize = props.TextSize or 12
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return new("TextLabel", props, parent)
end
local function parentGui(g)
	local ok = pcall(function() g.Parent = game:GetService("CoreGui") end)
	if not ok or not g.Parent then g.Parent = LP:WaitForChild("PlayerGui") end
end

local FX = new("ScreenGui", {Name = "ShaderInjectFX", ResetOnSpawn = false, DisplayOrder = 9990,
	IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
parentGui(FX)

local vig, blurOrig, atmoOrig = {}, {}, {}

--====================================================
-- WORLD ENGINE (semua efek langit ada di dalam map)
--====================================================
local skyFolder
local function getSkyFolder()
	if not skyFolder or not skyFolder.Parent then
		skyFolder = Instance.new("Folder")
		skyFolder.Name = TAG .. "Sky"
		skyFolder.Parent = workspace
	end
	return skyFolder
end
local function camPos()
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.new()
end
local function camPitch()
	local cam = workspace.CurrentCamera
	if not cam then return 0 end
	return math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
end
local function lookYaw()
	local cam = workspace.CurrentCamera
	if not cam then return 0 end
	local lv = cam.CFrame.LookVector
	return math.atan2(lv.Z, lv.X)
end

local PTEX = "rbxasset://textures/particles/smoke_main.dds"
local WX = {rigs = {}, off = {}, covered = false, wet = 0, wetApplied = 0,
	pud = {}, placed = {}, splash = {}, splashI = 0, terr = {}}
local rpWX = RaycastParams.new()
rpWX.FilterType = EXCL
local function wxIgnore()
	local t = {getSkyFolder()}
	if LP.Character then t[#t + 1] = LP.Character end
	rpWX.FilterDescendantsInstances = t
end
local function groundAt(x, y, z)
	local res = workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -140, 0), rpWX)
	if res and res.Material ~= Enum.Material.Water then return res end
	return nil
end
function WX.q() return 0.4 + 0.6 * cfg.quality end

local function ensureRig(name, size, yOff)
	local p = WX.rigs[name]
	WX.off[name] = yOff
	if p and p.Parent then return p end
	p = Instance.new("Part")
	p.Name = TAG .. name
	p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	local cp = camPos()
	p.Position = Vector3.new(cp.X, cp.Y + yOff, cp.Z)
	p.Parent = getSkyFolder()
	WX.rigs[name] = p
	return p
end
local function dropRig(name)
	local p = WX.rigs[name]
	if p then pcall(function() p:Destroy() end) end
	WX.rigs[name], WX.off[name] = nil, nil
end
local function emitter(parent, name, props)
	local e = parent:FindFirstChild(name)
	local fresh = false
	if not e then
		e = Instance.new("ParticleEmitter")
		e.Name = name
		fresh = true
	end
	for k, v in pairs(props) do pcall(function() e[k] = v end) end
	if fresh then e.Parent = parent end
	return e, fresh
end

--====================================================
-- REFLEKSI + PERMUKAAN BASAH (satu sistem, ringan)
--====================================================
local SF = {cache = setmetatable({}, {__mode = "k"}), chars = setmetatable({}, {__mode = "k"}),
	conn = nil, scanTok = 0, rapTok = 0, lastRap = 0, rapWait = false}
SF.GLOSSY = {
	[Enum.Material.Metal] = 1.6, [Enum.Material.DiamondPlate] = 1.5,
	[Enum.Material.Foil] = 1.8, [Enum.Material.Glass] = 1.3,
	[Enum.Material.Ice] = 1.4, [Enum.Material.Marble] = 1.2,
	[Enum.Material.Granite] = 1.1, [Enum.Material.SmoothPlastic] = 1,
	[Enum.Material.Pavement] = 0.8, [Enum.Material.Slate] = 0.8,
	[Enum.Material.Concrete] = 0.7, [Enum.Material.Plastic] = 0.7,
	[Enum.Material.Brick] = 0.5, [Enum.Material.Cobblestone] = 0.5,
	[Enum.Material.Wood] = 0.5, [Enum.Material.WoodPlanks] = 0.5,
}
function SF.inChar(p)
	local a = p.Parent
	while a and a ~= workspace do
		if a:IsA("Model") then
			local c = SF.chars[a]
			if c == nil then
				c = a:FindFirstChildOfClass("Humanoid") ~= nil
				SF.chars[a] = c
			end
			if c then return true end
		end
		a = a.Parent
	end
	return false
end
function SF.mult(p)
	local m = p.Material
	if m == Enum.Material.Neon or m == Enum.Material.ForceField then return nil end
	return SF.GLOSSY[m] or 0.6
end
function SF.ok(p)
	if p:IsA("Terrain") or p.Transparency >= 0.95 then return false end
	if skyFolder and p:IsDescendantOf(skyFolder) then return false end
	if SF.inChar(p) then return false end
	return SF.mult(p) ~= nil
end
function SF.target(base, m)
	local t = base
	if states.ssr then t = t + cfg.reflect * m end
	if states.wet and WX.wet > 0.01 then t = t + WX.wet * cfg.wetRefl * m end
	return math.clamp(t, 0, 1)
end
function SF.apply(p)
	if not SF.ok(p) then return end
	local base = SF.cache[p]
	if base == nil then base = p.Reflectance SF.cache[p] = base end
	local t = SF.target(base, SF.mult(p))
	if p.Reflectance ~= t then pcall(function() p.Reflectance = t end) end
end
function SF.scan()
	SF.scanTok = SF.scanTok + 1
	local tok = SF.scanTok
	task.spawn(function()
		local n = 0
		for _, p in ipairs(workspace:GetDescendants()) do
			if not alive or tok ~= SF.scanTok then return end
			if p:IsA("BasePart") then SF.apply(p) end
			n = n + 1
			if n % 250 == 0 then task.wait() end
		end
	end)
end
function SF.reapply()
	local now = os.clock()
	if now - SF.lastRap < 1 then
		if not SF.rapWait then
			SF.rapWait = true
			task.delay(1.05 - (now - SF.lastRap), function()
				SF.rapWait = false
				if alive then SF.reapply() end
			end)
		end
		return
	end
	SF.lastRap = now
	SF.rapTok = SF.rapTok + 1
	local tok = SF.rapTok
	local list = {}
	for p in pairs(SF.cache) do list[#list + 1] = p end
	task.spawn(function()
		for i, p in ipairs(list) do
			if not alive or tok ~= SF.rapTok then return end
			if p.Parent then SF.apply(p) end
			if i % 300 == 0 then task.wait() end
		end
	end)
end
function SF.start()
	if SF.conn then return end
	SF.conn = workspace.DescendantAdded:Connect(function(p)
		if (states.ssr or states.wet) and p:IsA("BasePart") and p.Parent ~= skyFolder then
			task.defer(SF.apply, p)
		end
	end)
	SF.scan()
end
function SF.stop()
	SF.scanTok = SF.scanTok + 1
	SF.rapTok = SF.rapTok + 1
	if SF.conn then SF.conn:Disconnect() SF.conn = nil end
	local list = {}
	for p, o in pairs(SF.cache) do list[#list + 1] = {p, o} end
	for _, it in ipairs(list) do
		SF.cache[it[1]] = nil
		pcall(function() it[1].Reflectance = it[2] end)
	end
end
function SF.release()
	if states.ssr or states.wet then SF.reapply() else SF.stop() end
end
function SF.verify()
	if not SF.conn then return false end
	local c = 0
	for p, base in pairs(SF.cache) do
		if p.Parent then
			local m = SF.mult(p)
			if m and math.abs(p.Reflectance - SF.target(base, m)) > 0.01 then return false end
			c = c + 1
			if c >= 20 then break end
		end
	end
	return true
end

--====================================================
-- SKYBOX: BINTANG JATUH, KOMET, PETIR
--====================================================
local SKY = {bodies = {}}
local function sph(az, el, r)
	return Vector3.new(math.cos(el) * math.cos(az) * r, math.sin(el) * r, math.cos(el) * math.sin(az) * r)
end
function SKY.mk(headSize, tail, c1, c2, dur, az0, az1, el0, el1, sparkle)
	local head = Instance.new("Part")
	head.Name = TAG .. "Body"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(headSize, headSize, headSize)
	head.Material = Enum.Material.Neon
	head.Color = c1
	head.Anchored = true head.CanCollide = false head.CanQuery = false head.CanTouch = false head.CastShadow = false
	local glow = head:Clone()
	glow.Size = head.Size * 2.6
	glow.Transparency = 0.65
	glow.Color = c2
	local a0 = Instance.new("Attachment") a0.Parent = head
	local a1 = Instance.new("Attachment") a1.Position = Vector3.new(0, 0, tail) a1.Parent = head
	local function beam(w, tr0, col)
		local b = Instance.new("Beam")
		b.Attachment0 = a0 b.Attachment1 = a1
		b.Width0 = w b.Width1 = 0
		b.Color = col
		b.Transparency = NumberSequence.new({kp(0, tr0), kp(1, 1)})
		b.LightEmission = 1 b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		b.Parent = head
		return b
	end
	local w1, w2 = headSize * 1.5, headSize * 4
	local b1 = beam(w1, 0, ColorSequence.new(c1, c2))
	local b2 = beam(w2, 0.6, ColorSequence.new(c2, c2))
	if sparkle then
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 24
		pe.Lifetime = NumberRange.new(1.5, 2.5)
		pe.Speed = NumberRange.new(2, 10)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({kp(0, headSize * 0.28), kp(1, 0)})
		pe.Transparency = NumberSequence.new({kp(0, 0.2), kp(1, 1)})
		pe.LightEmission = 1
		pe.Color = ColorSequence.new(c1, c2)
		pe.Parent = head
	end
	local folder = getSkyFolder()
	head.Parent = folder
	glow.Parent = folder
	SKY.bodies[#SKY.bodies + 1] = {head = head, glow = glow, b1 = b1, b2 = b2, w1 = w1, w2 = w2,
		t0 = os.clock(), dur = dur, az0 = az0, az1 = az1, el0 = el0, el1 = el1}
end
function SKY.meteor()
	local k = cfg.skyDist / 350
	local az0 = lookYaw() + (math.random() - 0.5) * 2
	local el0 = math.clamp(math.max(camPitch(), 0) + 0.3 + math.random() * 0.35, 0.2, 1.25)
	local el1 = math.max(0.1, el0 - (0.2 + math.random() * 0.3))
	SKY.mk(2.6 * k, 90 * k, WHITE, Color3.fromRGB(120, 200, 255), 0.8 + math.random() * 0.7,
		az0, az0 + (math.random() - 0.5) * 0.7, el0, el1, false)
end
function SKY.comet()
	local k = cfg.skyDist / 350
	local dir = math.random() < 0.5 and -1 or 1
	local az0 = lookYaw() + (math.random() - 0.5) * 1.2
	local el0 = math.clamp(math.max(camPitch(), 0) + 0.3 + math.random() * 0.25, 0.25, 1.2)
	SKY.mk(13 * k, 300 * k, Color3.fromRGB(215, 240, 255), Color3.fromRGB(150, 90, 255),
		12 + math.random() * 4, az0, az0 + dir * (0.5 + math.random() * 0.5), el0, el0 - 0.12, true)
end
function SKY.flash(power)
	local cc = fx("ColorCorrectionEffect", "Flash", {Brightness = power})
	TweenService:Create(cc, TweenInfo.new(0.4), {Brightness = 0}):Play()
	task.delay(0.8, function()
		local o = Lighting:FindFirstChild(TAG .. "Flash")
		if o and o.Brightness < 0.01 then o:Destroy() end
	end)
end
function SKY.strike()
	local cp = camPos()
	local ang = lookYaw() + (math.random() - 0.5) * 2.4
	local rad = math.random(250, 700)
	local gx, gz = cp.X + math.cos(ang) * rad, cp.Z + math.sin(ang) * rad
	local folder = getSkyFolder()
	wxIgnore()
	local ground = cp.Y - 5
	local hit = workspace:Raycast(Vector3.new(gx, cp.Y + 500, gz), Vector3.new(0, -1200, 0), rpWX)
	if hit then ground = hit.Position.Y end
	local top = Vector3.new(gx + (math.random() - 0.5) * 120, cp.Y + 520, gz + (math.random() - 0.5) * 120)
	local bottom = Vector3.new(gx, ground, gz)
	local pts = {top}
	local segs = 10
	for i = 1, segs - 1 do
		local a = i / segs
		local base = top:Lerp(bottom, a)
		local j = 55 * (1 - a * 0.5)
		pts[#pts + 1] = base + Vector3.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
	end
	pts[#pts + 1] = bottom
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local p = Instance.new("Part")
		p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(225, 235, 255)
		p.Size = Vector3.new(6, 6, (b - a).Magnitude)
		p.CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b)
		p.Parent = folder
		TweenService:Create(p, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.15), {Transparency = 1}):Play()
		task.delay(0.8, function() pcall(function() p:Destroy() end) end)
	end
	local power = cfg.thunderFlash * (rad < 400 and 0.7 or 0.45)
	SKY.flash(power)
	task.delay(0.12, function() if alive then SKY.flash(power * 0.6) end end)
end

--====================================================
-- HUJAN / SALJU 3D, SPLASH, GENANGAN, TANAH BASAH
--====================================================
function WX.rainRate() return WX.covered and 0 or math.floor(cfg.rainAmt * 5 * WX.q()) end
function WX.snowRate() return WX.covered and 0 or math.floor(cfg.snowAmt * 2.5 * WX.q()) end
function WX.rainApply()
	local s = cfg.rainSpeed
	local part = ensureRig("Rain", Vector3.new(100, 2, 100), 46)
	WX.rainE = emitter(part, "Rain", {
		Texture = PTEX,
		Color = ColorSequence.new(Color3.fromRGB(205, 220, 242)),
		Size = NumberSequence.new(1),
		Squash = NumberSequence.new(cfg.rainShape),
		Transparency = NumberSequence.new(0.3),
		Lifetime = NumberRange.new(0.8 / s, 0.95 / s),
		Speed = NumberRange.new(90 * s, 105 * s),
		Rate = WX.rainRate(),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(1.5, 1.5),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.2, LightInfluence = 0.5,
		Acceleration = Vector3.new(cfg.wind * 3, 0, 0),
		Rotation = NumberRange.new(0), RotSpeed = NumberRange.new(0), Drag = 0,
	})
end
function WX.snowApply()
	local part = ensureRig("Snow", Vector3.new(100, 2, 100), 50)
	WX.snowE = emitter(part, "Snow", {
		Texture = PTEX,
		Color = ColorSequence.new(Color3.fromRGB(242, 246, 255)),
		Size = NumberSequence.new(0.55),
		Transparency = NumberSequence.new(0.15),
		Lifetime = NumberRange.new(8, 10),
		Speed = NumberRange.new(6, 9),
		Rate = WX.snowRate(),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(22, 22),
		Orientation = Enum.ParticleOrientation.FacingCamera,
		LightEmission = 0.3, LightInfluence = 0.6,
		Acceleration = Vector3.new(cfg.wind * 0.8, 0, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), Drag = 0.2,
	})
end
function WX.coverCheck()
	wxIgnore()
	local hit = workspace:Raycast(camPos(), Vector3.new(0, 80, 0), rpWX)
	local cov = hit ~= nil and hit.Instance.Transparency < 0.9
	if cov ~= WX.covered then
		WX.covered = cov
		if WX.rainE and WX.rainE.Parent then WX.rainE.Rate = WX.rainRate() end
		if WX.snowE and WX.snowE.Parent then WX.snowE.Rate = WX.snowRate() end
	end
end

function WX.splashAt(pos)
	WX.splashI = WX.splashI % 12 + 1
	local p = WX.splash[WX.splashI]
	if not p or not p.Parent then
		p = Instance.new("Part")
		p.Name = TAG .. "Splash"
		p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.Parent = getSkyFolder()
		emitter(p, "S", {
			Texture = PTEX,
			Color = ColorSequence.new(Color3.fromRGB(215, 230, 250)),
			Size = NumberSequence.new({kp(0, 0.25), kp(1, 0.9)}),
			Transparency = NumberSequence.new({kp(0, 0.4), kp(1, 1)}),
			Lifetime = NumberRange.new(0.25, 0.45),
			Speed = NumberRange.new(4, 9),
			Rate = 0,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, -35, 0),
			LightEmission = 0.3, LightInfluence = 0.6,
		})
		WX.splash[WX.splashI] = p
	end
	p.Position = pos
	local e = p:FindFirstChild("S")
	if e then e:Emit(2) end
end
function WX.splashClear()
	for i, p in pairs(WX.splash) do
		pcall(function() p:Destroy() end)
		WX.splash[i] = nil
	end
end

function WX.wetVis() return math.clamp((WX.wet - 0.12) / 0.88, 0, 1) end
function WX.pudMake()
	local p = Instance.new("Part")
	p.Name = TAG .. "Puddle"
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Glass
	p.Color = Color3.fromRGB(16, 26, 42)
	p.Reflectance = 0.7
	p.Transparency = 1
	p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
	p.Size = Vector3.new(0.06, 8, 8)
	p.Parent = getSkyFolder()
	return p
end
function WX.pudReset(p, cp)
	for _ = 1, 4 do
		local a = math.random() * math.pi * 2
		local r = 8 + math.random() * 50
		local res = groundAt(cp.X + math.cos(a) * r, cp.Y, cp.Z + math.sin(a) * r)
		if res and res.Normal.Y > 0.93 then
			p.Size = Vector3.new(0.06, 5 + math.random() * 9, 5 + math.random() * 9)
			p.CFrame = CFrame.new(res.Position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.random() * 6.28, math.rad(90))
			return true
		end
	end
	return false
end
function WX.pudClear()
	for _, p in ipairs(WX.pud) do pcall(function() p:Destroy() end) end
	WX.pud, WX.placed = {}, {}
end
function WX.pudUpdate()
	if not states.wet then return end
	wxIgnore()
	local cp = camPos()
	local want = math.floor(cfg.puddles)
	while #WX.pud < want do WX.pud[#WX.pud + 1] = WX.pudMake() end
	while #WX.pud > want do
		local p = table.remove(WX.pud)
		WX.placed[p] = nil
		pcall(function() p:Destroy() end)
	end
	local vis = WX.wetVis()
	local tr = 1 - vis * 0.58
	local refl = math.clamp(0.4 + cfg.wetRefl * 0.5, 0, 1)
	local placedN = 0
	for _, p in ipairs(WX.pud) do
		local far = false
		if WX.placed[p] then
			local dx, dz = p.Position.X - cp.X, p.Position.Z - cp.Z
			far = dx * dx + dz * dz > 78 * 78
		end
		if (not WX.placed[p] or far) and vis > 0 and placedN < 2 then
			WX.placed[p] = WX.pudReset(p, cp)
			placedN = placedN + 1
		end
		local t = WX.placed[p] and tr or 1
		if p.Transparency ~= t then p.Transparency = t end
		if p.Reflectance ~= refl then p.Reflectance = refl end
	end
end
function WX.ripple()
	local list = {}
	for _, p in ipairs(WX.pud) do if WX.placed[p] then list[#list + 1] = p end end
	if #list == 0 then return end
	local p = list[math.random(#list)]
	local pos = p.Position + Vector3.new((math.random() - 0.5) * p.Size.Y * 0.6, 0.03, (math.random() - 0.5) * p.Size.Z * 0.6)
	local r = Instance.new("Part")
	r.Shape = Enum.PartType.Cylinder
	r.Material = Enum.Material.SmoothPlastic
	r.Color = Color3.fromRGB(235, 242, 255)
	r.Transparency = 0.55
	r.Anchored = true r.CanCollide = false r.CanQuery = false r.CanTouch = false r.CastShadow = false
	r.Size = Vector3.new(0.03, 0.4, 0.4)
	r.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	r.Parent = getSkyFolder()
	TweenService:Create(r, TweenInfo.new(0.9), {Size = Vector3.new(0.03, 3.2, 3.2), Transparency = 1}):Play()
	task.delay(1, function() pcall(function() r:Destroy() end) end)
end

WX.TMATS = {Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Mud,
	Enum.Material.Sand, Enum.Material.Sandstone, Enum.Material.Rock, Enum.Material.Slate,
	Enum.Material.Asphalt, Enum.Material.Concrete, Enum.Material.Pavement, Enum.Material.Cobblestone,
	Enum.Material.Limestone, Enum.Material.Basalt}
function WX.terrWet(w)
	if not Terrain then return end
	for _, m in ipairs(WX.TMATS) do
		pcall(function()
			if not WX.terr[m] then WX.terr[m] = Terrain:GetMaterialColor(m) end
			Terrain:SetMaterialColor(m, WX.terr[m]:Lerp(Color3.fromRGB(20, 26, 36), w * 0.4))
		end)
	end
end
function WX.terrDry()
	if not Terrain then return end
	for m, c in pairs(WX.terr) do pcall(function() Terrain:SetMaterialColor(m, c) end) end
	WX.terr = {}
end
function WX.wetApply(force)
	if not states.wet then return end
	local st = math.floor(WX.wet * 4 + 0.5) / 4
	if not force and st == WX.wetApplied then return end
	WX.wetApplied = st
	WX.terrWet(st)
	SF.reapply()
end

--====================================================
-- AURORA (ringan: 3 tirai, update 10 Hz)
--====================================================
local AUR = {N = 3, S = 10, R = 900, parts = {}, stripes = {}, conn = nil, t = 0, acc = 0, hue = -1}
function AUR.colors()
	local h = cfg.auroraHue
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHSV((h + 0.28) % 1, 0.75, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromHSV((h + 0.08) % 1, 0.65, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV(h % 1, 0.8, 1)),
	})
end
function AUR.build()
	if AUR.folder and AUR.folder.Parent and #AUR.parts == AUR.N then return end
	if AUR.folder then pcall(function() AUR.folder:Destroy() end) end
	AUR.parts, AUR.stripes = {}, {}
	local folder = Instance.new("Folder")
	folder.Name = TAG .. "Aurora"
	folder.Parent = workspace
	AUR.folder = folder
	for i = 1, AUR.N do
		local part = Instance.new("Part")
		part.Name = "Curtain"
		part.Anchored = true part.CanCollide = false part.CanQuery = false part.CanTouch = false part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(1800, 380, 0.5)
		part.Parent = folder
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(600, 130)
		sg.LightInfluence = 0
		sg.Brightness = 2
		sg.Adornee = part
		sg.Parent = part
		local row = {}
		for j = 1, AUR.S do
			local fr = Instance.new("Frame")
			fr.Size = UDim2.new(1 / AUR.S, 1, 1, 0)
			fr.Position = UDim2.new((j - 1) / AUR.S, 0, 0, 0)
			fr.BackgroundColor3 = WHITE
			fr.BorderSizePixel = 0
			fr.BackgroundTransparency = 0.5
			fr.Parent = sg
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = NumberSequence.new({kp(0, 1), kp(0.45, 0.85), kp(0.85, 0.15), kp(1, 0.7)})
			g.Color = AUR.colors()
			g.Parent = fr
			row[j] = {fr, g}
		end
		AUR.parts[i] = part
		AUR.stripes[i] = row
	end
	AUR.hue = cfg.auroraHue
end
function AUR.step(dt)
	local cam = workspace.CurrentCamera
	if not cam or #AUR.parts ~= AUR.N then return end
	local cp = cam.CFrame.Position
	local center = Vector3.new(cp.X, cp.Y + cfg.auroraAlt, cp.Z)
	for i, part in ipairs(AUR.parts) do
		local a = (i - 1) * (math.pi * 2 / AUR.N)
		part.CFrame = CFrame.lookAt(center + Vector3.new(math.cos(a) * AUR.R, 0, math.sin(a) * AUR.R), center)
	end
	AUR.acc = AUR.acc + dt
	if AUR.acc < 0.1 then return end
	AUR.t = AUR.t + AUR.acc * cfg.auroraSpeed
	AUR.acc = 0
	local recolor = AUR.hue ~= cfg.auroraHue
	if recolor then AUR.hue = cfg.auroraHue end
	local cs = recolor and AUR.colors() or nil
	for i, row in ipairs(AUR.stripes) do
		for j, s in ipairs(row) do
			local ph = AUR.t * 1.2 + j * 0.62 + i * 1.9
			local v = 0.5 + 0.5 * math.sin(ph)
			local w = 0.5 + 0.5 * math.sin(ph * 0.43 + j * 0.9)
			local a = (0.25 + 0.75 * v * w) * cfg.auroraInt
			s[1].BackgroundTransparency = math.clamp(1 - a, 0, 1)
			s[2].Offset = Vector2.new(0, 0.1 * math.sin(ph * 0.8))
			if cs then s[2].Color = cs end
		end
	end
end

--====================================================
-- KAMERA DEPAN (tombol tahan)
--====================================================
local CAM = {held = false, move = false, input = nil, blend = 0, startCF = nil, type0 = nil,
	fov0 = 70, parts = {}, partsT = 0, dragInput = nil, dragStart = nil, startPos = nil}
local camBtn = new("TextButton", {Name = "CamBtn", Size = UDim2.new(0, cfg.camBtnSize, 0, cfg.camBtnSize),
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(cfg.camPX, 0, cfg.camPY, 0),
	BackgroundColor3 = ACC2, BackgroundTransparency = 0.45, Text = "KAMERA\nDEPAN", TextColor3 = WHITE,
	Font = Enum.Font.GothamBold, TextSize = 10, TextWrapped = true, AutoButtonColor = false,
	Visible = false, ZIndex = 20, BorderSizePixel = 0}, FX)
circle(camBtn) rim(camBtn, 1.5, 0.15) sheen(camBtn, 0, 0.4)

function CAM.visual()
	local s = cfg.camBtnSize
	camBtn.Size = UDim2.new(0, s, 0, s)
	camBtn.TextSize = math.max(8, math.floor(s / 7))
	if CAM.move then
		camBtn.Text = "GESER"
		camBtn.BackgroundColor3 = Color3.fromRGB(255, 170, 80)
		camBtn.BackgroundTransparency = 0.35
	elseif CAM.held then
		camBtn.Text = "MELIHAT"
		camBtn.BackgroundColor3 = ON
		camBtn.BackgroundTransparency = 0.3
	else
		camBtn.Text = "KAMERA\nDEPAN"
		camBtn.BackgroundColor3 = ACC2
		camBtn.BackgroundTransparency = 0.45
	end
end
function CAM.step(dt)
	local cam = workspace.CurrentCamera
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not cam or not hrp then return end
	if cam.CameraType ~= Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Scriptable end
	local head = char:FindFirstChild("Head")
	local focus = head and head.Position or (hrp.Position + Vector3.new(0, 1.5, 0))
	local lv = hrp.CFrame.LookVector
	local flat = Vector3.new(lv.X, 0, lv.Z)
	flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
	local dirv = CFrame.Angles(0, math.rad(cfg.camAngle), 0):VectorToWorldSpace(flat)
	local want = focus + dirv * cfg.camDist + Vector3.new(0, cfg.camHeight, 0)
	local rp = RaycastParams.new()
	rp.FilterType = EXCL
	rp.FilterDescendantsInstances = {char}
	local ray = want - focus
	if ray.Magnitude > 0.1 then
		local res = workspace:Raycast(focus, ray, rp)
		if res then want = res.Position + (focus - want).Unit * 0.6 end
	end
	CAM.blend = math.min(1, CAM.blend + dt / 0.18)
	local e = CAM.blend * CAM.blend * (3 - 2 * CAM.blend)
	cam.CFrame = CAM.startCF:Lerp(CFrame.lookAt(want, focus), e)
	cam.FieldOfView = CAM.fov0 + (cfg.camFov - CAM.fov0) * e
	if os.clock() - CAM.partsT > 0.5 then
		CAM.parts = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then CAM.parts[#CAM.parts + 1] = d end
		end
		CAM.partsT = os.clock()
	end
	for _, d in ipairs(CAM.parts) do d.LocalTransparencyModifier = 0 end
end
function CAM.stop()
	if not CAM.held then return end
	CAM.held = false
	pcall(function() RunService:UnbindFromRenderStep("SI_FrontCam") end)
	local cam = workspace.CurrentCamera
	if cam then
		pcall(function() cam.CameraType = CAM.type0 or Enum.CameraType.Custom end)
		pcall(function() cam.FieldOfView = CAM.fov0 or 70 end)
	end
	CAM.visual()
end
function CAM.start()
	if CAM.held then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	CAM.held = true
	CAM.type0 = cam.CameraType
	CAM.fov0 = cam.FieldOfView
	CAM.startCF = cam.CFrame
	CAM.blend = 0
	CAM.partsT = 0
	pcall(function() RunService:UnbindFromRenderStep("SI_FrontCam") end)
	RunService:BindToRenderStep("SI_FrontCam", Enum.RenderPriority.Last.Value, CAM.step)
	CAM.visual()
end
track(camBtn.InputBegan:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
	if CAM.move then
		CAM.dragInput = i
		CAM.dragStart = i.Position
		CAM.startPos = Vector2.new(camBtn.AbsolutePosition.X + camBtn.AbsoluteSize.X / 2, camBtn.AbsolutePosition.Y + camBtn.AbsoluteSize.Y / 2)
	else
		CAM.input = i
		if cfg.camTap >= 0.5 then
			if CAM.held then CAM.stop() else CAM.start() end
		else
			CAM.start()
		end
	end
end))
track(UIS.InputChanged:Connect(function(i)
	local d = CAM.dragInput
	if d and (i == d or (i.UserInputType == Enum.UserInputType.MouseMovement and d.UserInputType == Enum.UserInputType.MouseButton1)) then
		local dl = i.Position - CAM.dragStart
		camBtn.Position = UDim2.new(0, CAM.startPos.X + dl.X, 0, CAM.startPos.Y + dl.Y)
	end
end))
track(UIS.InputEnded:Connect(function(i)
	if CAM.input and i == CAM.input then
		CAM.input = nil
		if cfg.camTap < 0.5 then CAM.stop() end
	end
	local d = CAM.dragInput
	if d and (i == d or (i.UserInputType == Enum.UserInputType.MouseButton1 and d.UserInputType == Enum.UserInputType.MouseButton1)) then
		CAM.dragInput = nil
		local sz = FX.AbsoluteSize
		if sz.X > 0 and sz.Y > 0 then
			cfg.camPX = math.clamp((camBtn.AbsolutePosition.X + camBtn.AbsoluteSize.X / 2) / sz.X, 0.04, 0.96)
			cfg.camPY = math.clamp((camBtn.AbsolutePosition.Y + camBtn.AbsoluteSize.Y / 2) / sz.Y, 0.04, 0.96)
			camBtn.Position = UDim2.new(cfg.camPX, 0, cfg.camPY, 0)
			scheduleSave()
		end
	end
end))
track(LP.CharacterRemoving:Connect(function() CAM.stop() end))

--====================================================
-- FEATURES
--====================================================
local features, byKey, depMap = {}, {}, {}
local curGroup = "fx"
local FS = {mGen = 0, cGen = 0, tGen = 0}
local function add(key, name, deps, on, off, chk, heavy)
	local f = {key = key, name = name, on = on, off = off, chk = chk, heavy = heavy, group = curGroup}
	features[#features + 1] = f
	byKey[key] = f
	states[key] = false
	for d in string.gmatch(deps, "%S+") do
		depMap[d] = depMap[d] or {}
		table.insert(depMap[d], f)
	end
end
function FS.tdiff()
	local d = math.abs(Lighting.ClockTime - cfg.time % 24)
	return math.min(d, 24 - d)
end

------------------------ VISUAL ------------------------
add("hdr", "HDR + Vibrance", "sat contrast exposure",
	function() ccUpdate() Lighting.ExposureCompensation = cfg.exposure end,
	function() ccUpdate() Lighting.ExposureCompensation = orig.ExposureCompensation end,
	function() return ccOK() and math.abs(Lighting.ExposureCompensation - cfg.exposure) < 0.01 end)

add("light", "Realistic Lighting", "brightness",
	function()
		Lighting.Brightness = cfg.brightness
		Lighting.EnvironmentDiffuseScale = 1
		Lighting.EnvironmentSpecularScale = 1
		Lighting.GlobalShadows = true
	end,
	function()
		Lighting.Brightness = orig.Brightness
		Lighting.EnvironmentDiffuseScale = orig.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = orig.EnvironmentSpecularScale
	end,
	function() return math.abs(Lighting.Brightness - cfg.brightness) < 0.05 and Lighting.EnvironmentSpecularScale == 1 end)

add("atmo", "Atmosphere + Haze", "atmo haze tr tg tb",
	function()
		fx("Atmosphere", "Atmo", {
			Density = cfg.atmo, Offset = 0.25,
			Color = Color3.fromRGB(199, 215, 255):Lerp(tintC(), 0.35),
			Decay = Color3.fromRGB(255, 225, 190):Lerp(tintC(), 0.5),
			Glare = 0.3, Haze = cfg.haze,
		})
		for _, o in ipairs(Lighting:GetChildren()) do
			if o:IsA("Atmosphere") and o.Name:sub(1, 3) ~= TAG then
				if not atmoOrig[o] then atmoOrig[o] = {o.Density, o.Haze} end
				o.Density = 0 o.Haze = 0
			end
		end
	end,
	function()
		kill("Atmo")
		for o, v in pairs(atmoOrig) do pcall(function() o.Density = v[1] o.Haze = v[2] end) end
		atmoOrig = {}
	end,
	function() return Lighting:FindFirstChild(TAG .. "Atmo") ~= nil end)

add("ssr", "Reflections (semua permukaan)", "reflect",
	function()
		Lighting.EnvironmentSpecularScale = 1
		SF.start()
		SF.reapply()
	end,
	function()
		if not states.light then Lighting.EnvironmentSpecularScale = orig.EnvironmentSpecularScale end
		SF.release()
	end,
	function() return SF.verify() and Lighting.EnvironmentSpecularScale == 1 end, true)

add("water", "Water Shader", "water",
	function()
		if not Terrain then return end
		Terrain.WaterReflectance = cfg.water
		Terrain.WaterTransparency = 0.7
		Terrain.WaterWaveSize = 0.35
		Terrain.WaterWaveSpeed = 14
	end,
	function()
		if not Terrain then return end
		for k, v in pairs(origWater) do pcall(function() Terrain[k] = v end) end
	end,
	function() return (not Terrain) or math.abs(Terrain.WaterReflectance - cfg.water) < 0.02 end)

add("ao", "Ambient Occlusion (approx)", "ao",
	function() local a, b = aoCols() Lighting.Ambient = a Lighting.OutdoorAmbient = b end,
	function() Lighting.Ambient = orig.Ambient Lighting.OutdoorAmbient = orig.OutdoorAmbient end,
	function() local a = aoCols() return Lighting.Ambient == a end)

add("shadow", "Soft Shadows", "shadow",
	function() Lighting.ShadowSoftness = cfg.shadow Lighting.GlobalShadows = true end,
	function() Lighting.ShadowSoftness = orig.ShadowSoftness Lighting.GlobalShadows = orig.GlobalShadows end,
	function() return math.abs(Lighting.ShadowSoftness - cfg.shadow) < 0.02 end)

add("bloom", "Bloom", "bloom bloomSize bloomThr",
	function() fx("BloomEffect", "Bloom", {Intensity = cfg.bloom, Size = cfg.bloomSize, Threshold = cfg.bloomThr}) end,
	function() kill("Bloom") end,
	function() return Lighting:FindFirstChild(TAG .. "Bloom") ~= nil end)

add("grade", "Color Grading", "tr tg tb",
	function() ccUpdate() end,
	function() ccUpdate() end,
	ccOK)

add("sharp", "Kejernihan (Sharpen)", "sharp",
	function() ccUpdate() end,
	function() ccUpdate() end,
	ccOK)

add("dof", "Depth of Field", "dofFar dofFocus",
	function() fx("DepthOfFieldEffect", "DOF", {FarIntensity = cfg.dofFar, FocusDistance = cfg.dofFocus, InFocusRadius = 60, NearIntensity = 0}) end,
	function() kill("DOF") end,
	function() return Lighting:FindFirstChild(TAG .. "DOF") ~= nil end)

add("rays", "Sun Rays / Glow", "sunrays",
	function() fx("SunRaysEffect", "Rays", {Intensity = cfg.sunrays, Spread = 0.6}) end,
	function() kill("Rays") end,
	function() return Lighting:FindFirstChild(TAG .. "Rays") ~= nil end)

add("vig", "Vignette", "vignette",
	function()
		for _, v in ipairs(vig) do
			v.Visible = true
			v.UIGradient.Transparency = NumberSequence.new({kp(0, 1 - cfg.vignette), kp(1, 1)})
		end
	end,
	function() for _, v in ipairs(vig) do v.Visible = false end end,
	function() return vig[1] ~= nil and vig[1].Visible end)

add("time", "Kunci Waktu (ClockTime)", "time",
	function()
		Lighting.ClockTime = cfg.time % 24
		if not FS.timeConn then
			FS.timeConn = Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
				if states.time and FS.tdiff() > 0.02 then Lighting.ClockTime = cfg.time % 24 end
			end)
		end
	end,
	function() if FS.timeConn then FS.timeConn:Disconnect() FS.timeConn = nil end end,
	function() return FS.timeConn ~= nil and FS.tdiff() < 0.1 end)

add("noblur", "Hapus Blur/DOF Bawaan Game", "",
	function()
		for _, o in ipairs(Lighting:GetChildren()) do
			if (o:IsA("BlurEffect") or o:IsA("DepthOfFieldEffect")) and o.Name:sub(1, 3) ~= TAG and o.Enabled then
				blurOrig[o] = true
				o.Enabled = false
			end
		end
	end,
	function()
		for o in pairs(blurOrig) do pcall(function() o.Enabled = true end) end
		blurOrig = {}
	end,
	function()
		for _, o in ipairs(Lighting:GetChildren()) do
			if (o:IsA("BlurEffect") or o:IsA("DepthOfFieldEffect")) and o.Name:sub(1, 3) ~= TAG and o.Enabled then return false end
		end
		return true
	end)

add("future", "Future Lighting (BERAT di HP)", "",
	function() pcall(function() sethiddenproperty(Lighting, "Technology", Enum.Technology.Future) end) end,
	function() if origTech then pcall(function() sethiddenproperty(Lighting, "Technology", origTech) end) end end,
	nil)

------------------------ LANGIT ------------------------
curGroup = "sky"

do
	local LAYERS = {
		{name = "Cloud1", y = 0, size = 240, life = 100, speed = 5, cnt = 40, mul = 0.82},
		{name = "Cloud2", y = 160, size = 340, life = 130, speed = 3, cnt = 30, mul = 1},
	}
	local function apply()
		local h, s, v = cfg.cloudHue, cfg.cloudSat, cfg.cloudVal
		local tr = 0.28 + (1 - cfg.cloudDensity) * 0.55
		local q = 0.5 + 0.5 * cfg.quality
		for _, L in ipairs(LAYERS) do
			local part = ensureRig(L.name, Vector3.new(2600, 2, 2600), cfg.cloudAlt + L.y)
			local sz = L.size * cfg.cloudSize
			local n = cfg.cloudCover * L.cnt * q
			local e, fresh = emitter(part, "Puff", {
				Texture = PTEX,
				Color = ColorSequence.new(Color3.fromHSV(h, s, math.clamp(v * L.mul, 0, 1))),
				Size = NumberSequence.new(sz, sz * 1.15),
				Transparency = NumberSequence.new({kp(0, 1), kp(0.15, tr), kp(0.85, tr), kp(1, 1)}),
				Lifetime = NumberRange.new(L.life * 0.8, L.life * 1.2),
				Speed = NumberRange.new(L.speed * cfg.cloudSpeed * 0.6, L.speed * cfg.cloudSpeed * 1.2),
				EmissionDirection = Enum.NormalId.Front,
				SpreadAngle = Vector2.new(6, 6),
				Rate = math.max(0.01, n / L.life),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-1.5, 1.5),
				LightEmission = 0, LightInfluence = 1,
				Orientation = Enum.ParticleOrientation.FacingCamera,
				Acceleration = Vector3.new(cfg.wind * 0.12, 0, 0), Drag = 0,
				LockedToPart = true,
				Enabled = cfg.cloudCover > 0.02,
			})
			if fresh then e:Emit(math.floor(n)) end
		end
	end
	add("clouds", "Awan Puff 3D (ikut kamera)", "cloudCover cloudDensity cloudHue cloudSat cloudVal cloudAlt cloudSize cloudSpeed wind quality",
		apply,
		function() for _, L in ipairs(LAYERS) do dropRig(L.name) end end,
		function() local p = WX.rigs.Cloud1 return p ~= nil and p.Parent ~= nil end)
end

add("tclouds", "Awan Volumetrik (bawaan engine)", "cloudCover cloudDensity cloudHue cloudSat cloudVal",
	function()
		if not Terrain then return end
		local c = Terrain:FindFirstChildOfClass("Clouds")
		if not c then
			c = Instance.new("Clouds")
			c.Name = TAG .. "Clouds"
			c.Parent = Terrain
			FS.cloudMade = true
		elseif not FS.cloudMade and not FS.cloudOrig then
			FS.cloudOrig = {c, c.Enabled, c.Cover, c.Density, c.Color}
		end
		FS.cloudObj = c
		c.Enabled = true
		c.Cover = cfg.cloudCover
		c.Density = cfg.cloudDensity
		c.Color = Color3.fromHSV(cfg.cloudHue, cfg.cloudSat, cfg.cloudVal)
	end,
	function()
		if FS.cloudMade and FS.cloudObj then pcall(function() FS.cloudObj:Destroy() end) end
		if FS.cloudOrig then
			local o = FS.cloudOrig
			pcall(function() o[1].Enabled = o[2] o[1].Cover = o[3] o[1].Density = o[4] o[1].Color = o[5] end)
		end
		FS.cloudObj, FS.cloudMade, FS.cloudOrig = nil, false, nil
	end,
	function() return FS.cloudObj ~= nil and FS.cloudObj.Parent ~= nil and math.abs(FS.cloudObj.Cover - cfg.cloudCover) < 0.01 end)

add("stars", "Bintang & Bulan Besar", "starCount moonSize",
	function()
		local s = Lighting:FindFirstChildOfClass("Sky")
		if not s then
			s = Instance.new("Sky")
			s.Name = TAG .. "Sky"
			s.Parent = Lighting
			FS.skyMade = true
		elseif not FS.skyMade and not FS.skyOrig then
			FS.skyOrig = {s, s.StarCount, s.MoonAngularSize, s.CelestialBodiesShown}
		end
		FS.skyObj = s
		s.CelestialBodiesShown = true
		s.StarCount = math.floor(cfg.starCount)
		s.MoonAngularSize = cfg.moonSize
	end,
	function()
		if FS.skyMade and FS.skyObj then pcall(function() FS.skyObj:Destroy() end) end
		if FS.skyOrig then
			local o = FS.skyOrig
			pcall(function() o[1].StarCount = o[2] o[1].MoonAngularSize = o[3] o[1].CelestialBodiesShown = o[4] end)
		end
		FS.skyObj, FS.skyMade, FS.skyOrig = nil, false, nil
	end,
	function() return FS.skyObj ~= nil and FS.skyObj.Parent ~= nil and FS.skyObj.StarCount == math.floor(cfg.starCount) end)

add("aurora", "Aurora", "",
	function()
		AUR.build()
		if not AUR.conn then AUR.conn = RunService.Heartbeat:Connect(AUR.step) end
	end,
	function()
		if AUR.conn then AUR.conn:Disconnect() AUR.conn = nil end
		if AUR.folder then pcall(function() AUR.folder:Destroy() end) end
		AUR.folder, AUR.parts, AUR.stripes = nil, {}, {}
	end,
	function() return AUR.conn ~= nil and AUR.folder ~= nil and AUR.folder.Parent ~= nil end)

add("meteor", "Bintang Jatuh (skybox)", "",
	function()
		if FS.meteor then return end
		FS.meteor = true
		FS.mGen = FS.mGen + 1
		local g = FS.mGen
		task.spawn(function()
			while alive and FS.meteor and g == FS.mGen do
				task.wait(math.max(0.2, cfg.meteorGap * (0.5 + math.random())))
				if alive and FS.meteor and g == FS.mGen then pcall(SKY.meteor) end
			end
		end)
	end,
	function() FS.meteor = false FS.mGen = FS.mGen + 1 end,
	function() return FS.meteor == true end)

add("comet", "Komet (skybox)", "",
	function()
		if FS.comet then return end
		FS.comet = true
		FS.cGen = FS.cGen + 1
		local g = FS.cGen
		task.spawn(function()
			task.wait(1.5)
			while alive and FS.comet and g == FS.cGen do
				pcall(SKY.comet)
				task.wait(math.max(5, cfg.cometGap * (0.7 + math.random() * 0.6)))
			end
		end)
	end,
	function() FS.comet = false FS.cGen = FS.cGen + 1 end,
	function() return FS.comet == true end)

add("rain", "Hujan 3D di Map", "rainAmt rainSpeed rainShape wind rainDark quality",
	function() ccUpdate() WX.rainApply() end,
	function()
		dropRig("Rain")
		WX.rainE = nil
		WX.splashClear()
		ccUpdate()
	end,
	function() return WX.rainE ~= nil and WX.rainE.Parent ~= nil and ccOK() end)

add("thunder", "Petir + Kilat", "",
	function()
		if FS.thunder then return end
		FS.thunder = true
		FS.tGen = FS.tGen + 1
		local g = FS.tGen
		task.spawn(function()
			while alive and FS.thunder and g == FS.tGen do
				task.wait(math.max(1.5, cfg.thunderGap * (0.5 + math.random())))
				if alive and FS.thunder and g == FS.tGen then pcall(SKY.strike) end
			end
		end)
	end,
	function() FS.thunder = false FS.tGen = FS.tGen + 1 kill("Flash") end,
	function() return FS.thunder == true end)

add("snow", "Salju 3D di Map", "snowAmt wind quality",
	function() WX.snowApply() end,
	function() dropRig("Snow") WX.snowE = nil end,
	function() return WX.snowE ~= nil and WX.snowE.Parent ~= nil end)

add("wet", "Jalan Basah + Genangan", "wetRefl puddles",
	function()
		SF.start()
		WX.wetApply(true)
		WX.pudUpdate()
	end,
	function()
		WX.pudClear()
		WX.terrDry()
		WX.wetApplied = 0
		SF.release()
	end,
	function() return SF.conn ~= nil end, true)

------------------------ SPESIAL ------------------------
curGroup = "spec"

add("frontcam", "Kamera Depan (tombol tahan)", "camBtnSize",
	function() camBtn.Visible = true CAM.visual() end,
	function() CAM.stop() CAM.move = false camBtn.Visible = false CAM.visual() end,
	function() return camBtn.Visible and camBtn.Parent ~= nil end)

add("zoom", "Buka Kunci Zoom Kamera", "zoomMax",
	function()
		if not FS.zoomOrig then FS.zoomOrig = {LP.CameraMaxZoomDistance, LP.CameraMinZoomDistance, LP.CameraMode} end
		pcall(function() LP.CameraMaxZoomDistance = cfg.zoomMax end)
		pcall(function() LP.CameraMinZoomDistance = 0.5 end)
		pcall(function() LP.CameraMode = Enum.CameraMode.Classic end)
	end,
	function()
		if FS.zoomOrig then
			local o = FS.zoomOrig
			pcall(function() LP.CameraMaxZoomDistance = o[1] end)
			pcall(function() LP.CameraMinZoomDistance = o[2] end)
			pcall(function() LP.CameraMode = o[3] end)
			FS.zoomOrig = nil
		end
	end,
	function() return LP.CameraMaxZoomDistance >= cfg.zoomMax - 1 end)

--====================================================
-- GUI ROOT
--====================================================
local Gui = new("ScreenGui", {Name = "ShaderInject", ResetOnSpawn = false, DisplayOrder = 9999,
	IgnoreGuiInset = true, ZIndex = 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
parentGui(Gui)

for _, s in ipairs({
	{UDim2.new(1, 0, 0.3, 0), UDim2.new(0, 0, 0, 0), 90},
	{UDim2.new(1, 0, 0.3, 0), UDim2.new(0, 0, 0.7, 0), 270},
	{UDim2.new(0.25, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0},
	{UDim2.new(0.25, 0, 1, 0), UDim2.new(0.75, 0, 0, 0), 180},
}) do
	local f = new("Frame", {Size = s[1], Position = s[2], BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0, Visible = false, Active = false}, Gui)
	new("UIGradient", {Rotation = s[3]}, f)
	table.insert(vig, f)
end

local W, H = 350, 460
local Main = new("Frame", {Size = UDim2.new(0, W, 0, H), Position = UDim2.new(0, 12, 0, 60),
	BackgroundColor3 = Color3.fromRGB(16, 20, 38), BackgroundTransparency = 0.32,
	BorderSizePixel = 0, ClipsDescendants = true}, Gui)
corner(Main, 22)
sheen(Main, 0, 0.35).Color = ColorSequence.new(WHITE, Color3.fromRGB(170, 160, 255))
local UISc = new("UIScale", {Scale = cfg.uiScale}, Main)

local mainStroke = new("UIStroke", {Color = WHITE, Thickness = 1.6, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, Main)
local mainGrad = new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 220, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(190, 140, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 140, 210))}),
	Transparency = NumberSequence.new({kp(0, 0.05), kp(0.5, 0.65), kp(1, 0.05)}),
}, mainStroke)

local blobTw = {}
do
	local blobs = {
		{Color3.fromRGB(80, 200, 255), UDim2.new(-0.15, 0, -0.05, 0), UDim2.new(0.55, 0, 0.1, 0), 170},
		{Color3.fromRGB(170, 110, 255), UDim2.new(0.6, 0, 0.35, 0), UDim2.new(0.2, 0, 0.5, 0), 200},
		{Color3.fromRGB(255, 120, 200), UDim2.new(0.0, 0, 0.8, 0), UDim2.new(0.5, 0, 0.6, 0), 180},
	}
	for i, b in ipairs(blobs) do
		local f = new("Frame", {Size = UDim2.new(0, b[4], 0, b[4]), Position = b[2], BackgroundColor3 = b[1],
			BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 1}, Main)
		corner(f, 999)
		new("UIGradient", {Rotation = 60 * i, Transparency = NumberSequence.new({kp(0, 0.1), kp(1, 1)})}, f)
		local tw = TweenService:Create(f, TweenInfo.new(6 + i * 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {Position = b[3]})
		tw:Play()
		blobTw[#blobTw + 1] = tw
	end
	local spec = new("Frame", {Size = UDim2.new(1, -40, 0, 1), Position = UDim2.new(0, 20, 0, 2),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3}, Main)
	new("UIGradient", {Transparency = NumberSequence.new({kp(0, 1), kp(0.5, 0.25), kp(1, 1)})}, spec)
end

local TitleBar = new("Frame", {Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, ZIndex = 3}, Main)
label(TitleBar, {Size = UDim2.new(1, -110, 0, 20), Position = UDim2.new(0, 16, 0, 6), Text = "✦ Shader Inject",
	Font = Enum.Font.GothamBold, TextSize = 14, ZIndex = 4})
local subTxt = label(TitleBar, {Size = UDim2.new(1, -110, 0, 14), Position = UDim2.new(0, 16, 0, 26),
	Text = "Liquid Glass", TextSize = 10, TextColor3 = TXT2, ZIndex = 4})

local function topBtn(x, txt, tint)
	local b = new("TextButton", {Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(1, x, 0, 10),
		BackgroundColor3 = tint, BackgroundTransparency = 0.6, Text = txt, TextColor3 = WHITE,
		Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, ZIndex = 5}, TitleBar)
	corner(b, 14) rim(b, 1, 0.3)
	return b
end
local MinB = topBtn(-70, "—", WHITE)
local HideB = topBtn(-38, "✕", Color3.fromRGB(255, 90, 110))

do
	local dragging, dInput, dStart, fStart
	track(TitleBar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true dInput = i dStart = i.Position fStart = Main.Position
		end
	end))
	track(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dInput or (i.UserInputType == Enum.UserInputType.MouseMovement and dInput.UserInputType == Enum.UserInputType.MouseButton1)) then
			local d = i.Position - dStart
			Main.Position = UDim2.new(fStart.X.Scale, fStart.X.Offset + d.X, fStart.Y.Scale, fStart.Y.Offset + d.Y)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if dragging and (i == dInput or (i.UserInputType == Enum.UserInputType.MouseButton1 and dInput.UserInputType == Enum.UserInputType.MouseButton1)) then
			dragging = false
		end
	end))
end

local TabBar = new("Frame", {Size = UDim2.new(1, -20, 0, 32), Position = UDim2.new(0, 10, 0, 50),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 3}, Main)
corner(TabBar, 12) soft(TabBar, 0.7)

local Body = new("Frame", {Size = UDim2.new(1, 0, 0, H - 92), Position = UDim2.new(0, 0, 0, 90),
	BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3}, Main)

local tabBtns, pages = {}, {}
do
	local tabNames = {"Efek", "Atur", "Preset", "Langit", "Spesial", "Sistem"}
	local NT = #tabNames
	for i, n in ipairs(tabNames) do
		local b = new("TextButton", {Size = UDim2.new(1 / NT, -4, 1, -6), Position = UDim2.new((i - 1) / NT, 2, 0, 3),
			BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = n, Font = Enum.Font.GothamBold,
			TextSize = 10, TextColor3 = TXT2, AutoButtonColor = false, ZIndex = 4}, TabBar)
		corner(b, 9)
		tabBtns[i] = b
		local p = new("ScrollingFrame", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.5,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(0, 0, 0, 0),
			Visible = (i == 1), ZIndex = 4}, Body)
		new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 12)}, p)
		if i == 3 then
			new("UIGridLayout", {CellSize = UDim2.new(0.5, -4, 0, 38), CellPadding = UDim2.new(0, 8, 0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder}, p)
		else
			new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, p)
		end
		pages[i] = p
	end
end
local function switchTab(idx)
	for i, b in ipairs(tabBtns) do
		pages[i].Visible = (i == idx)
		b.BackgroundTransparency = (i == idx) and 0.72 or 1
		b.TextColor3 = (i == idx) and WHITE or TXT2
	end
end
for i, b in ipairs(tabBtns) do track(b.MouseButton1Click:Connect(function() switchTab(i) end)) end
switchTab(1)

--====================================================
-- CORE LOGIC
--====================================================
local refreshers, pending = {}, {}
local activeS, activeInput

local function setFeature(key, v)
	local f = byKey[key]
	if not f then return end
	states[key] = v
	local ok, err = pcall(v and f.on or f.off)
	if not ok then warn("[ShaderInject] " .. key .. ": " .. tostring(err)) end
	if refreshers[key] then refreshers[key]() end
	scheduleSave()
end
local function markDirty(k)
	local l = depMap[k]
	if l then for _, f in ipairs(l) do pending[f.key] = true end end
end
local function setGroup(group, v, skip)
	for _, f in ipairs(features) do
		if f.group == group and not (skip and skip[f.key]) then setFeature(f.key, v) end
	end
end

--====================================================
-- UI COMPONENTS
--====================================================
local function switchRow(parent, order, name, get, set, reg)
	local row = new("TextButton", {Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9,
		Text = "", AutoButtonColor = false, LayoutOrder = order, BorderSizePixel = 0}, parent)
	corner(row, 11) soft(row)
	label(row, {Size = UDim2.new(1, -66, 1, 0), Position = UDim2.new(0, 12, 0, 0), Text = name, ZIndex = 2,
		TextTruncate = Enum.TextTruncate.AtEnd})
	local sw = new("Frame", {Size = UDim2.new(0, 40, 0, 20), Position = UDim2.new(1, -52, 0.5, -10),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.8, BorderSizePixel = 0}, row)
	corner(sw, 10)
	local knob = new("Frame", {Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 3, 0.5, -7),
		BackgroundColor3 = WHITE, BorderSizePixel = 0}, sw)
	corner(knob, 7)
	local function refresh()
		local on = get()
		TweenService:Create(sw, TweenInfo.new(0.18), {BackgroundColor3 = on and ON or WHITE, BackgroundTransparency = on and 0.25 or 0.8}):Play()
		TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {Position = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)}):Play()
		row.BackgroundTransparency = on and 0.82 or 0.9
	end
	refresh()
	track(row.MouseButton1Click:Connect(function() set(not get()) refresh() end))
	if reg then refreshers[reg] = refresh end
end

local function glassBtn(parent, order, text, cb, tint)
	local b = new("TextButton", {Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = tint or ACC, BackgroundTransparency = 0.72,
		Text = text, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false,
		LayoutOrder = order, BorderSizePixel = 0}, parent)
	corner(b, 11) rim(b, 1, 0.3) sheen(b, 0, 0.4)
	track(b.MouseButton1Click:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.08), {BackgroundTransparency = 0.5}):Play()
		task.delay(0.14, function() TweenService:Create(b, TweenInfo.new(0.15), {BackgroundTransparency = 0.72}):Play() end)
		cb(b)
	end))
	return b
end

local function header(parent, order, text)
	label(parent, {Size = UDim2.new(1, 0, 0, 18), Text = "  " .. string.upper(text), TextSize = 10,
		Font = Enum.Font.GothamBold, TextColor3 = ACC, LayoutOrder = order})
end
local function note(parent, order, text, h)
	label(parent, {Size = UDim2.new(1, 0, 0, h or 48), Text = text, TextSize = 10, TextColor3 = TXT2,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = order})
end
local function frow(page, order, key)
	local f = byKey[key]
	switchRow(page, order, f.name, function() return states[key] end, function(v) setFeature(key, v) end, key)
end

--====================================================
-- SLIDER ENGINE
--====================================================
local sliderVis = {}
local function makeSlider(page, order, name, key, mn, mx, step, fmt)
	local fr = new("Frame", {Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9,
		BorderSizePixel = 0, LayoutOrder = order}, page)
	corner(fr, 11) soft(fr)
	label(fr, {Size = UDim2.new(0.68, 0, 0, 16), Position = UDim2.new(0, 12, 0, 5), Text = name, TextSize = 11,
		TextTruncate = Enum.TextTruncate.AtEnd})
	local vl = label(fr, {Size = UDim2.new(0.32, -12, 0, 16), Position = UDim2.new(0.68, 0, 0, 5), TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = ACC, Font = Enum.Font.GothamBold})
	local bar = new("Frame", {Size = UDim2.new(1, -24, 0, 6), Position = UDim2.new(0, 12, 0, 31),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.8, BorderSizePixel = 0}, fr)
	corner(bar, 3)
	local fill = new("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0}, bar)
	corner(fill, 3)
	new("UIGradient", {Color = ColorSequence.new(ACC, ACC2)}, fill)
	local knob = new("Frame", {Size = UDim2.new(0, 16, 0, 16), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2}, bar)
	corner(knob, 8)
	local hit = new("Frame", {Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 20),
		BackgroundTransparency = 1, Active = true, ZIndex = 3}, fr)

	local function visual()
		local a = math.clamp((cfg[key] - mn) / (mx - mn), 0, 1)
		fill.Size = UDim2.new(a, 0, 1, 0)
		knob.Position = UDim2.new(a, 0, 0.5, 0)
		if fmt == "%d" then vl.Text = string.format("%d", math.floor(cfg[key] + 0.5))
		else vl.Text = string.format(fmt or "%.2f", cfg[key]) end
	end
	visual()
	sliderVis[key] = visual

	local function setV(v)
		v = math.clamp(v, mn, mx)
		v = math.floor(v / step + 0.5) * step
		v = math.clamp(math.floor(v * 10000 + 0.5) / 10000, mn, mx)
		cfg[key] = v
		visual()
		markDirty(key)
		scheduleSave()
	end
	local function fromX(x)
		setV(mn + (mx - mn) * math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1))
	end
	track(hit.InputBegan:Connect(function(i)
		if not activeS and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			activeS = {fromX = fromX, page = page}
			activeInput = i
			page.ScrollingEnabled = false
			fromX(i.Position.X)
		end
	end))
end
track(UIS.InputChanged:Connect(function(i)
	if activeS and (i == activeInput or (i.UserInputType == Enum.UserInputType.MouseMovement and activeInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		activeS.fromX(i.Position.X)
	end
end))
track(UIS.InputEnded:Connect(function(i)
	if activeS and (i == activeInput or (i.UserInputType == Enum.UserInputType.MouseButton1 and activeInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		activeS.page.ScrollingEnabled = true
		activeS, activeInput = nil, nil
		scheduleSave()
	end
end))

--====================================================
-- TAB EFEK
--====================================================
local PRESET_SKIP = {future = true, noblur = true}
do
	local pg, o = pages[1], 0
	for _, f in ipairs(features) do
		if f.group == "fx" then o = o + 1 frow(pg, o, f.key) end
	end
	local allOn = false
	glassBtn(pg, 100, "Aktifkan / Matikan Semua (tanpa Future)", function()
		allOn = not allOn
		setGroup("fx", allOn, {future = true})
	end, ACC2)
	note(pg, 101, "Future Lighting membuat bayangan dan cahaya lebih bagus tapi sangat berat di HP. Nyalakan hanya kalau HP kuat. Kalau tidak bisa dikembalikan ke asal, masuk ulang ke game.", 52)
end

--====================================================
-- TAB ATUR
--====================================================
do
	local pg = pages[2]
	local sl = {
		{"#", "Warna & Cahaya"},
		{"Saturasi", "sat", -1, 1.5, 0.01},
		{"Kontras", "contrast", 0, 0.6, 0.01},
		{"Exposure", "exposure", -1.5, 2, 0.05},
		{"Brightness", "brightness", 0, 6, 0.1},
		{"Tint Merah", "tr", 0, 1, 0.01},
		{"Tint Hijau", "tg", 0, 1, 0.01},
		{"Tint Biru", "tb", 0, 1, 0.01},
		{"#", "Bloom"},
		{"Bloom Intensity", "bloom", 0, 2.5, 0.05},
		{"Bloom Size", "bloomSize", 0, 56, 1, "%d"},
		{"Bloom Threshold", "bloomThr", 0.3, 3, 0.05},
		{"#", "Detail & Bayangan"},
		{"Kejernihan (Sharpen)", "sharp", 0, 0.5, 0.01},
		{"Ambient Occlusion", "ao", 0, 1, 0.05},
		{"Soft Shadow", "shadow", 0, 1, 0.05},
		{"#", "Kedalaman & Atmosfer"},
		{"DOF Blur", "dofFar", 0, 1, 0.05},
		{"DOF Fokus (stud)", "dofFocus", 5, 300, 5, "%d"},
		{"Atmosphere Density", "atmo", 0, 0.7, 0.01},
		{"Haze", "haze", 0, 5, 0.1},
		{"#", "Refleksi & Efek"},
		{"Refleksi Objek", "reflect", 0, 0.8, 0.01},
		{"Refleksi Air", "water", 0, 1, 0.05},
		{"Sun Rays", "sunrays", 0, 0.4, 0.01},
		{"Vignette", "vignette", 0, 1, 0.05},
		{"#", "Waktu"},
		{"ClockTime (aktifkan Kunci Waktu)", "time", 0, 24, 0.25},
	}
	for i, s in ipairs(sl) do
		if s[1] == "#" then header(pg, i, s[2])
		else makeSlider(pg, i, s[1], s[2], s[3], s[4], s[5], s[6]) end
	end
	glassBtn(pg, 500, "Reset Slider ke Default", function()
		for k in pairs(FXK) do
			cfg[k] = DEFAULT[k]
			if sliderVis[k] then sliderVis[k]() end
			markDirty(k)
		end
		scheduleSave()
	end, Color3.fromRGB(255, 100, 120))
end

--====================================================
-- TAB PRESET (39 preset visual)
--====================================================
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local presets = {
	{"Realistic HD", C(110,210,255), {sat=.25,contrast=.16,exposure=.15,brightness=2.4,bloom=.45,sharp=.14,ao=.6,shadow=.7,reflect=.07,atmo=.22,haze=1,vignette=.3,tr=1,tg=.97,tb=.93}, "hdr light atmo ssr water ao shadow bloom grade sharp vig"},
	{"Cinematic", C(255,190,120), {sat=.15,contrast=.24,exposure=.1,bloom=.5,tr=1,tg=.92,tb=.82,vignette=.55,dofFar=.3,atmo=.3}, "hdr light atmo ssr ao shadow bloom grade sharp dof vig"},
	{"Vibrant HD", C(255,120,200), {sat=.65,contrast=.2,exposure=.3,bloom=.8,tr=1,tg=.97,tb=.92,sharp=.18,sunrays=.12}, "hdr light bloom grade sharp rays shadow water"},
	{"Glossy Mirror", C(150,220,255), {sat=.3,contrast=.2,reflect=.25,water=.95,bloom=.7,sharp=.15,exposure=.25,tr=.97,tg=.98,tb=1}, "hdr light ssr water bloom sharp shadow atmo grade"},
	{"Golden Hour", C(255,200,90), {sat=.4,contrast=.2,tr=1,tg=.85,tb=.65,time=17.5,bloom=.9,sunrays=.15,haze=2,vignette=.4}, "hdr light atmo bloom grade rays shadow vig time"},
	{"Neon Night", C(190,90,255), {sat=.55,contrast=.25,exposure=.2,bloom=1.3,bloomThr=1.1,tr=.85,tg=.9,tb=1,time=22,reflect=.18,vignette=.6}, "hdr light bloom ssr water vig sharp shadow grade time"},
	{"Dreamy Soft", C(255,170,230), {sat=.2,contrast=.08,bloom=1.4,bloomThr=1,tr=1,tg=.93,tb=.97,dofFar=.5,haze=3,atmo=.4,sunrays=.2}, "hdr bloom grade dof rays atmo shadow"},
	{"Ringan (FPS)", C(120,255,160), {sat=.3,contrast=.15,bloom=.5,tr=1,tg=1,tb=1}, "hdr bloom grade sharp"},
	{"Cyberpunk", C(255,60,200), {sat=.7,contrast=.3,bloom=1.2,bloomThr=1,tr=.9,tg=.75,tb=1,time=21,reflect=.22,water=.9,vignette=.55,haze=1.5,atmo=.3}, "hdr light atmo ssr water bloom grade sharp vig time shadow"},
	{"Horror Dark", C(160,40,50), {sat=-.3,contrast=.35,exposure=-.5,brightness=1.2,tr=.8,tg=.85,tb=.9,vignette=.85,atmo=.45,haze=2.5,ao=1,time=0}, "hdr light atmo ao shadow grade vig time sharp"},
	{"Sunset Orange", C(255,130,60), {sat=.5,contrast=.18,tr=1,tg=.78,tb=.55,time=18,bloom=.8,sunrays=.2,haze=2.2}, "hdr light atmo bloom grade rays shadow vig time"},
	{"Arctic Cold", C(160,230,255), {sat=.1,contrast=.2,exposure=.3,tr=.82,tg=.92,tb=1,atmo=.3,haze=1.5,bloom=.6,reflect=.15}, "hdr light atmo ssr bloom grade sharp shadow"},
	{"Tropical", C(60,230,200), {sat=.8,contrast=.2,exposure=.3,tr=1,tg=1,tb=.9,water=1,bloom=.6,reflect=.1,sunrays=.15}, "hdr light ssr water bloom grade sharp rays shadow"},
	{"Vintage Film", C(210,170,110), {sat=-.15,contrast=.15,tr=1,tg=.9,tb=.72,bloom=.5,vignette=.7,sharp=.05}, "hdr bloom grade vig shadow"},
	{"Noir B/W", C(200,200,210), {sat=-1,contrast=.45,exposure=0,bloom=.3,vignette=.7,tr=1,tg=1,tb=1}, "hdr bloom grade vig sharp shadow"},
	{"Matrix Green", C(60,255,90), {sat=.2,contrast=.3,tr=.6,tg=1,tb=.65,bloom=1,bloomThr=1.2,vignette=.6,time=23}, "hdr bloom grade vig sharp light shadow time"},
	{"Fantasy Magic", C(200,130,255), {sat=.6,contrast=.15,tr=1,tg=.88,tb=1,bloom=1.3,bloomThr=1,dofFar=.3,haze=2,atmo=.35,sunrays=.2}, "hdr light atmo bloom grade dof rays shadow"},
	{"Anime Bright", C(255,220,90), {sat=.9,contrast=.1,exposure=.5,brightness=3,tr=1,tg=1,tb=1,bloom=.7,bloomThr=1.4,sharp=.2,shadow=.2}, "hdr light bloom grade sharp shadow"},
	{"Misty Morning", C(190,210,230), {sat=.05,contrast=.05,exposure=.2,tr=.95,tg=.97,tb=1,atmo=.5,haze=3.5,bloom=.6,time=7,dofFar=.35,sunrays=.15}, "hdr light atmo bloom grade dof rays time shadow"},
	{"Desert Heat", C(255,160,70), {sat=.45,contrast=.22,exposure=.4,tr=1,tg=.88,tb=.65,bloom=.8,haze=1.8,sunrays=.2,time=13}, "hdr light atmo bloom grade rays sharp shadow time"},
	{"Underwater", C(60,160,255), {sat=.4,contrast=.1,exposure=-.1,tr=.55,tg=.85,tb=1,atmo=.55,haze=3,bloom=.5,dofFar=.5,vignette=.5}, "hdr light atmo bloom grade dof vig shadow"},
	{"Moonlight", C(150,170,255), {sat=-.05,contrast=.2,exposure=-.2,brightness=1.5,tr=.75,tg=.85,tb=1,time=0,bloom=.8,bloomThr=1.2,vignette=.5,atmo=.3}, "hdr light atmo bloom grade vig time shadow sharp"},
	{"Ultra Clarity", C(255,255,255), {sat=.3,contrast=.22,exposure=.2,sharp=.3,bloom=.35,ao=.5,tr=1,tg=1,tb=1}, "hdr light bloom grade sharp ao shadow ssr"},
	{"Soft Pastel", C(255,200,220), {sat=-.1,contrast=.02,exposure=.3,tr=1,tg=.94,tb=.98,bloom=1,bloomThr=1.1,haze=2}, "hdr bloom grade rays atmo shadow"},
	{"Retro Synthwave", C(255,90,220), {sat=.8,contrast=.28,tr=1,tg=.7,tb=1,time=20,bloom=1.4,vignette=.6}, "hdr light bloom grade vig time sharp"},
	{"Joevan x Maxey", C(255,190,140), {sat=.45,contrast=.22,exposure=.35,brightness=2.6,tr=1,tg=.86,tb=.78,bloom=1.1,bloomSize=36,bloomThr=1.1,sharp=.16,ao=.55,shadow=.75,dofFar=.3,dofFocus=60,atmo=.38,haze=2.4,reflect=.3,water=1,sunrays=.22,vignette=.5}, "hdr light atmo ssr water ao shadow bloom grade sharp dof rays vig"},
	{"Pink Sunset Mirror", C(255,170,190), {sat=.3,contrast=.15,exposure=.4,brightness=2.4,tr=1,tg=.82,tb=.85,time=17.8,bloom=1,bloomSize=40,bloomThr=1.1,sharp=.1,shadow=.6,dofFar=.35,dofFocus=80,atmo=.5,haze=3.2,reflect=.28,water=1,sunrays=.28,vignette=.35}, "hdr light atmo ssr water shadow bloom grade dof rays vig time"},
	{"Ocean Dusk", C(80,170,255), {sat=.5,contrast=.2,exposure=.25,tr=.8,tg=.9,tb=1,time=18.3,bloom=.9,bloomThr=1.1,atmo=.45,haze=2.6,reflect=.3,water=1,sunrays=.22,vignette=.45,dofFar=.3,dofFocus=80}, "hdr light atmo ssr water shadow bloom grade sharp dof rays vig time"},
	{"Cherry Blossom", C(255,170,200), {sat=.45,contrast=.12,exposure=.4,brightness=2.8,tr=1,tg=.85,tb=.92,bloom=1.2,bloomThr=1,haze=2.4,atmo=.4,sunrays=.2,reflect=.15,dofFar=.35}, "hdr light atmo ssr bloom grade dof rays shadow"},
	{"Volcano Ember", C(255,90,40), {sat=.7,contrast=.35,exposure=-.1,brightness=1.8,tr=1,tg=.6,tb=.4,time=19.5,bloom=1.3,bloomThr=1,haze=2.8,atmo=.5,vignette=.65,ao=.8,reflect=.2}, "hdr light atmo ssr ao shadow bloom grade sharp vig time"},
	{"Emerald Forest", C(70,220,120), {sat=.7,contrast=.2,exposure=.2,tr=.85,tg=1,tb=.85,time=9,bloom=.7,sunrays=.3,haze=2.2,atmo=.35,ao=.6,shadow=.8,reflect=.12}, "hdr light atmo ssr ao shadow bloom grade sharp rays time"},
	{"Blade Runner", C(255,120,60), {sat=.5,contrast=.35,exposure=0,tr=1,tg=.72,tb=.55,time=20.5,bloom=1.2,bloomThr=1,haze=3.5,atmo=.55,vignette=.65,reflect=.35,water=1,dofFar=.3}, "hdr light atmo ssr water bloom grade sharp dof vig time shadow"},
	{"Golden City Mirror", C(255,210,120), {sat=.45,contrast=.25,exposure=.35,brightness=2.7,tr=1,tg=.88,tb=.7,time=16.5,bloom=1,bloomSize=34,bloomThr=1.1,sharp=.18,reflect=.45,water=1,haze=2,atmo=.35,sunrays=.2,vignette=.4}, "hdr light atmo ssr water ao shadow bloom grade sharp rays vig time"},
	{"Frozen Crystal", C(170,235,255), {sat=.2,contrast=.25,exposure=.4,brightness=2.6,tr=.8,tg=.93,tb=1,bloom=.9,bloomThr=1.1,sharp=.25,reflect=.5,water=1,atmo=.3,haze=1.6,ao=.4}, "hdr light atmo ssr water bloom grade sharp shadow ao"},
	{"Lavender Haze", C(200,160,255), {sat=.35,contrast=.12,exposure=.3,tr=.95,tg=.85,tb=1,time=18,bloom=1.3,bloomThr=1,haze=3.2,atmo=.45,sunrays=.25,reflect=.25,water=.9,dofFar=.4,vignette=.4}, "hdr light atmo ssr water bloom grade dof rays shadow vig time"},
	{"Rainy Night City", C(90,130,200), {sat=.15,contrast=.3,exposure=-.2,brightness=1.6,tr=.75,tg=.85,tb=1,time=23,bloom=1.1,bloomThr=1,haze=2.5,atmo=.4,reflect=.5,water=1,vignette=.6,sharp=.15}, "hdr light atmo ssr water bloom grade sharp vig time shadow"},
	{"Blood Moon", C(220,40,60), {sat=.3,contrast=.35,exposure=-.3,brightness=1.4,tr=1,tg=.55,tb=.55,time=0,bloom=1,bloomThr=1.1,haze=3,atmo=.5,vignette=.75,ao=.8,reflect=.2}, "hdr light atmo ssr ao shadow bloom grade sharp vig time"},
	{"Chrome Glass", C(210,225,255), {sat=.2,contrast=.3,exposure=.3,brightness=2.6,tr=.97,tg=.98,tb=1,bloom=.7,sharp=.3,reflect=.8,water=1,ao=.5,atmo=.2,haze=1}, "hdr light atmo ssr water bloom grade sharp shadow ao"},
	{"Dawn Gold", C(255,215,140), {sat=.4,contrast=.18,exposure=.3,tr=1,tg=.9,tb=.75,time=6.3,bloom=1,sunrays=.3,haze=2.8,atmo=.45,reflect=.25,water=1,dofFar=.3,vignette=.35}, "hdr light atmo ssr water bloom grade dof rays shadow vig time"},
}

local presetBtns = {}
local function updateSub()
	subTxt.Text = "Liquid Glass  •  " .. ((curPreset and presets[curPreset]) and presets[curPreset][1] or "Custom")
	for i, pb in ipairs(presetBtns) do
		pb.BackgroundTransparency = (i == curPreset) and 0.6 or 0.9
	end
end
local function presetIndex(name)
	for i, p in ipairs(presets) do if p[1] == name then return i end end
	return nil
end
local function applyPreset(idx)
	local p = presets[idx]
	if not p then return end
	for k in pairs(FXK) do cfg[k] = DEFAULT[k] end
	for k, v in pairs(p[3]) do cfg[k] = v end
	for k in pairs(cfg) do if sliderVis[k] then sliderVis[k]() end end
	local set = {}
	for k in string.gmatch(p[4], "%S+") do set[k] = true end
	for _, f in ipairs(features) do
		if f.group == "fx" and not PRESET_SKIP[f.key] then setFeature(f.key, set[f.key] == true) end
	end
	curPreset = idx
	updateSub()
	scheduleSave()
end
do
	for i, p in ipairs(presets) do
		local b = new("TextButton", {BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, Text = "",
			AutoButtonColor = false, LayoutOrder = i, BorderSizePixel = 0}, pages[3])
		corner(b, 11) soft(b, 0.8)
		local dot = new("Frame", {Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(0, 10, 0.5, -5),
			BackgroundColor3 = p[2], BorderSizePixel = 0}, b)
		corner(dot, 5)
		label(b, {Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 26, 0, 0), Text = p[1], TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd})
		presetBtns[i] = b
		track(b.MouseButton1Click:Connect(function() applyPreset(i) end))
	end
end

--====================================================
-- TAB LANGIT
--====================================================
local skyPresets = {
	{"Aurora Borealis", C(90,255,170), {time=0,starCount=3500,moonSize=12,auroraInt=.9,auroraSpeed=1,auroraHue=.38,auroraAlt=380,cloudCover=.2,cloudDensity=.3,cloudHue=.6,cloudSat=.2,cloudVal=.55}, "time stars aurora clouds"},
	{"Ice Aurora", C(120,230,255), {time=1,starCount=4000,moonSize=16,auroraInt=.85,auroraSpeed=.8,auroraHue=.5,auroraAlt=340,snowAmt=45,cloudCover=.25,cloudVal=.6}, "time stars aurora snow clouds"},
	{"Meteor Shower", C(255,255,255), {time=0,starCount=5000,moonSize=10,meteorGap=.7}, "time stars meteor"},
	{"Comet Night", C(170,120,255), {time=1,starCount=4500,moonSize=22,cometGap=12,meteorGap=3,cloudCover=.2,cloudVal=.5}, "time stars comet meteor clouds"},
	{"Thunderstorm", C(150,160,200), {time=19,cloudCover=1,cloudDensity=1,cloudHue=.62,cloudSat=.15,cloudVal=.4,rainAmt=110,rainSpeed=1.2,rainDark=.55,thunderGap=6,thunderFlash=.9,wetRefl=.6,puddles=24}, "time clouds rain thunder wet"},
	{"Heavy Rain", C(120,160,220), {cloudCover=.9,cloudDensity=.9,cloudHue=.6,cloudSat=.1,cloudVal=.55,rainAmt=150,rainSpeed=1.3,rainDark=.4,wetRefl=.6,puddles=24}, "clouds rain wet"},
	{"Hujan Malam Kota", C(100,150,220), {time=22,cloudCover=.9,cloudDensity=.9,cloudHue=.62,cloudSat=.1,cloudVal=.4,rainAmt=120,rainDark=.45,wetRefl=.7,puddles=28}, "time clouds rain wet"},
	{"Snowfall Night", C(230,240,255), {time=22,starCount=2500,snowAmt=100,cloudCover=.5,cloudDensity=.5,cloudHue=.6,cloudSat=.1,cloudVal=.85}, "time stars snow clouds"},
	{"Cotton Candy", C(255,170,220), {cloudCover=.85,cloudDensity=.8,cloudHue=.92,cloudSat=.45,cloudVal=1}, "clouds"},
	{"Blood Storm", C(220,50,60), {time=20,cloudCover=1,cloudDensity=1,cloudHue=0,cloudSat=.85,cloudVal=.55,rainAmt=70,rainDark=.4,thunderGap=7,thunderFlash=.8,wetRefl=.5,puddles=20}, "time clouds rain thunder wet"},
	{"Golden Clouds", C(255,200,110), {cloudCover=.75,cloudDensity=.7,cloudHue=.11,cloudSat=.6,cloudVal=1}, "clouds"},
}
local function applySkyPreset(idx)
	local p = skyPresets[idx]
	if not p then return end
	for k in pairs(SKYK) do cfg[k] = DEFAULT[k] end
	for k, v in pairs(p[3]) do cfg[k] = v end
	for k in pairs(cfg) do if sliderVis[k] then sliderVis[k]() end end
	local set = {}
	for k in string.gmatch(p[4], "%S+") do set[k] = true end
	for _, f in ipairs(features) do
		if f.group == "sky" then setFeature(f.key, set[f.key] == true) end
	end
	if set.time then setFeature("time", true) end
	scheduleSave()
end

do
	local pg, o = pages[4], 0
	local function nx() o = o + 1 return o end

	header(pg, nx(), "Preset Langit")
	local rows = math.ceil(#skyPresets / 2)
	local grid = new("Frame", {Size = UDim2.new(1, 0, 0, rows * 36 + (rows - 1) * 6), BackgroundTransparency = 1, LayoutOrder = nx()}, pg)
	new("UIGridLayout", {CellSize = UDim2.new(0.5, -4, 0, 36), CellPadding = UDim2.new(0, 8, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, grid)
	for i, p in ipairs(skyPresets) do
		local b = new("TextButton", {BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, Text = "",
			AutoButtonColor = false, LayoutOrder = i, BorderSizePixel = 0}, grid)
		corner(b, 11) soft(b, 0.8)
		local dot = new("Frame", {Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(0, 10, 0.5, -5),
			BackgroundColor3 = p[2], BorderSizePixel = 0}, b)
		corner(dot, 5)
		label(b, {Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 26, 0, 0), Text = p[1], TextSize = 11,
			TextTruncate = Enum.TextTruncate.AtEnd})
		track(b.MouseButton1Click:Connect(function() applySkyPreset(i) end))
	end
	note(pg, nx(), "Semua efek langit adalah objek 3D di dalam map. Bintang, aurora, dan komet paling jelas saat malam. Preset bertema malam otomatis menyalakan Kunci Waktu.", 52)

	header(pg, nx(), "Angin")
	makeSlider(pg, nx(), "Angin (timur - barat)", "wind", -30, 30, 1, "%d")

	header(pg, nx(), "Awan")
	frow(pg, nx(), "clouds")
	makeSlider(pg, nx(), "Jumlah Awan", "cloudCover", 0, 1, 0.01)
	makeSlider(pg, nx(), "Ketebalan Awan", "cloudDensity", 0, 1, 0.01)
	makeSlider(pg, nx(), "Tinggi Awan", "cloudAlt", 120, 900, 10, "%d")
	makeSlider(pg, nx(), "Ukuran Awan", "cloudSize", 0.5, 2, 0.05)
	makeSlider(pg, nx(), "Kecepatan Awan", "cloudSpeed", 0, 4, 0.1, "%.1f")
	makeSlider(pg, nx(), "Warna Awan (Hue)", "cloudHue", 0, 1, 0.01)
	makeSlider(pg, nx(), "Warna Awan (Saturasi)", "cloudSat", 0, 1, 0.01)
	makeSlider(pg, nx(), "Warna Awan (Terang)", "cloudVal", 0, 1, 0.01)
	frow(pg, nx(), "tclouds")

	header(pg, nx(), "Bintang & Bulan")
	frow(pg, nx(), "stars")
	makeSlider(pg, nx(), "Jumlah Bintang", "starCount", 0, 5000, 100, "%d")
	makeSlider(pg, nx(), "Ukuran Bulan", "moonSize", 5, 60, 1, "%d")

	header(pg, nx(), "Aurora")
	frow(pg, nx(), "aurora")
	makeSlider(pg, nx(), "Intensitas Aurora", "auroraInt", 0, 1, 0.05)
	makeSlider(pg, nx(), "Kecepatan Aurora", "auroraSpeed", 0.2, 3, 0.1)
	makeSlider(pg, nx(), "Warna Aurora (Hue)", "auroraHue", 0, 1, 0.01)
	makeSlider(pg, nx(), "Tinggi Aurora", "auroraAlt", 100, 700, 10, "%d")

	header(pg, nx(), "Skybox: Bintang Jatuh & Komet")
	makeSlider(pg, nx(), "Jarak Skybox (kecil kalau berkabut)", "skyDist", 150, 700, 10, "%d")
	frow(pg, nx(), "meteor")
	makeSlider(pg, nx(), "Jeda Bintang Jatuh (detik)", "meteorGap", 0.3, 10, 0.1, "%.1f")
	glassBtn(pg, nx(), "Hujan Meteor (burst)", function()
		task.spawn(function()
			for _ = 1, 12 do
				if not alive then return end
				pcall(SKY.meteor)
				task.wait(0.08 + math.random() * 0.25)
			end
		end)
	end, ACC)
	frow(pg, nx(), "comet")
	makeSlider(pg, nx(), "Jeda Komet (detik)", "cometGap", 5, 60, 1, "%d")
	glassBtn(pg, nx(), "Munculkan Komet Sekarang", function() pcall(SKY.comet) end, ACC2)

	header(pg, nx(), "Hujan & Petir")
	frow(pg, nx(), "rain")
	makeSlider(pg, nx(), "Jumlah Hujan", "rainAmt", 10, 150, 5, "%d")
	makeSlider(pg, nx(), "Kecepatan Hujan", "rainSpeed", 0.5, 2, 0.05)
	makeSlider(pg, nx(), "Bentuk Tetes (ubah tanda kalau gepeng)", "rainShape", -1, 1, 0.05)
	makeSlider(pg, nx(), "Gelap Saat Hujan", "rainDark", 0, 1, 0.05)
	frow(pg, nx(), "thunder")
	makeSlider(pg, nx(), "Jeda Petir (detik)", "thunderGap", 3, 30, 1, "%d")
	makeSlider(pg, nx(), "Kekuatan Kilat", "thunderFlash", 0.2, 1, 0.05)
	glassBtn(pg, nx(), "Petir Sekarang", function() pcall(SKY.strike) end, Color3.fromRGB(255, 210, 90))

	header(pg, nx(), "Jalan Basah & Genangan")
	frow(pg, nx(), "wet")
	makeSlider(pg, nx(), "Refleksi Basah", "wetRefl", 0, 0.8, 0.05)
	makeSlider(pg, nx(), "Jumlah Genangan", "puddles", 0, 40, 2, "%d")
	makeSlider(pg, nx(), "Lama Kering (detik)", "dryTime", 10, 300, 5, "%d")
	glassBtn(pg, nx(), "Basahi Sekarang", function() WX.wet = 1 WX.wetApply(true) WX.pudUpdate() end, ACC)
	glassBtn(pg, nx(), "Keringkan Sekarang", function() WX.wet = 0 WX.wetApply(true) WX.pudUpdate() end, Color3.fromRGB(255, 170, 80))
	note(pg, nx(), "Jalan makin basah selama hujan, lalu mengering pelan setelah hujan berhenti. Genangan memantulkan langit.", 40)

	header(pg, nx(), "Salju")
	frow(pg, nx(), "snow")
	makeSlider(pg, nx(), "Jumlah Salju", "snowAmt", 10, 150, 5, "%d")

	glassBtn(pg, nx(), "Matikan Semua Efek Langit", function() setGroup("sky", false) end, Color3.fromRGB(255, 100, 120))
end

--====================================================
-- TAB SPESIAL
--====================================================
do
	local pg, o = pages[5], 0
	local function nx() o = o + 1 return o end

	header(pg, nx(), "Kamera Depan")
	frow(pg, nx(), "frontcam")
	note(pg, nx(), "Setelah dinyalakan, tombol KAMERA DEPAN muncul di layar. Tahan tombolnya untuk melihat karakter dari depan, lepas untuk kembali normal.", 40)
	switchRow(pg, nx(), "Mode ketuk (ketuk = nyala / mati)", function() return cfg.camTap >= 0.5 end,
		function(v) cfg.camTap = v and 1 or 0 if not v then CAM.stop() end scheduleSave() end)
	switchRow(pg, nx(), "Geser tombol (mode pindah)", function() return CAM.move end,
		function(v) CAM.move = v if v then CAM.stop() end CAM.visual() end)
	makeSlider(pg, nx(), "Jarak Kamera", "camDist", 3, 25, 0.5, "%.1f")
	makeSlider(pg, nx(), "Tinggi Kamera", "camHeight", -2, 8, 0.1, "%.1f")
	makeSlider(pg, nx(), "Sudut (0 depan, 180 belakang)", "camAngle", 0, 360, 5, "%d")
	makeSlider(pg, nx(), "FOV Kamera Depan", "camFov", 30, 100, 1, "%d")
	makeSlider(pg, nx(), "Ukuran Tombol", "camBtnSize", 50, 120, 2, "%d")
	glassBtn(pg, nx(), "Reset Posisi Tombol", function()
		cfg.camPX, cfg.camPY = DEFAULT.camPX, DEFAULT.camPY
		camBtn.Position = UDim2.new(cfg.camPX, 0, cfg.camPY, 0)
		scheduleSave()
	end, ACC)

	header(pg, nx(), "Zoom Kamera")
	frow(pg, nx(), "zoom")
	makeSlider(pg, nx(), "Batas Zoom Maksimal", "zoomMax", 20, 1000, 10, "%d")
	note(pg, nx(), "Membuka batas zoom bawaan game. Kalau game mengunci ulang, script memasang lagi otomatis.", 36)
end

--====================================================
-- TAB SISTEM
--====================================================
local info
do
	local pg = pages[6]
	header(pg, 1, "Persisten")
	switchRow(pg, 2, "Selalu Aktif (pasang ulang otomatis)", function() return keepOn end, function(v) keepOn = v scheduleSave() end)
	switchRow(pg, 3, "Auto Simpan Setting", function() return autoSave end, function(v) autoSave = v if v then saveNow() end end)
	header(pg, 4, "Performa")
	switchRow(pg, 5, "Animasi Menu (matikan biar ringan)", function() return cfg.animUI >= 0.5 end,
		function(v) cfg.animUI = v and 1 or 0 scheduleSave() end)
	makeSlider(pg, 6, "Kualitas Partikel (turunkan kalau lag)", "quality", 0.2, 1, 0.05)
	makeSlider(pg, 7, "Ukuran Menu", "uiScale", 0.6, 1.2, 0.05)
	header(pg, 8, "Aksi")
	glassBtn(pg, 9, "Simpan Sekarang", function(b)
		b.Text = saveNow() and "Tersimpan ✓" or "Executor tidak support simpan"
		task.delay(1.5, function() b.Text = "Simpan Sekarang" end)
	end, ON)
	glassBtn(pg, 10, "Matikan Semua Efek", function()
		for _, f in ipairs(features) do setFeature(f.key, false) end
		curPreset = nil updateSub()
	end, Color3.fromRGB(255, 170, 80))
	glassBtn(pg, 11, "Hapus Script (Restore Total)", function()
		if G.__SI_STOP then G.__SI_STOP() end
	end, Color3.fromRGB(255, 90, 110))
	header(pg, 12, "Info")
	info = label(pg, {Size = UDim2.new(1, 0, 0, 64), Text = "", TextSize = 11, TextColor3 = TXT2,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 13})
	note(pg, 14, "Tombol ✕ hanya menyembunyikan menu (efek tetap aktif). Ketuk orb ✦ untuk membuka lagi. Kalau game pindah server, taruh script di folder autoexec executor supaya jalan otomatis.", 72)
end

--====================================================
-- MIN / HIDE / ORB
--====================================================
local minimized = false
track(MinB.MouseButton1Click:Connect(function()
	minimized = not minimized
	TabBar.Visible = not minimized
	Body.Visible = not minimized
	TweenService:Create(Main, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, W, 0, minimized and 48 or H)}):Play()
end))
local Orb = new("TextButton", {Size = UDim2.new(0, 46, 0, 46), Position = Main.Position, BackgroundColor3 = Color3.fromRGB(16, 20, 38),
	BackgroundTransparency = 0.3, Text = "✦", TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 20,
	AutoButtonColor = false, Visible = false, BorderSizePixel = 0}, Gui)
corner(Orb, 23) rim(Orb, 1.5, 0.1) sheen(Orb, 0, 0.4)
track(HideB.MouseButton1Click:Connect(function()
	Orb.Position = Main.Position
	Main.Visible = false
	Orb.Visible = true
end))
track(Orb.MouseButton1Click:Connect(function()
	Main.Position = Orb.Position
	Orb.Visible = false
	Main.Visible = true
end))

--====================================================
-- LOOPS (dibuat sedikit & jarang supaya ringan)
--====================================================
-- 1) scheduler perubahan slider
task.spawn(function()
	while alive do
		task.wait(0.1)
		if next(pending) then
			for fk in pairs(pending) do
				local f = byKey[fk]
				if f and not (f.heavy and activeS) then
					pending[fk] = nil
					if states[fk] then pcall(f.on) end
				end
			end
		end
	end
end)

-- 2) rig cuaca + benda skybox mengikuti kamera
track(RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local cp = cam.CFrame.Position
	for name, part in pairs(WX.rigs) do
		if part.Parent then
			part.Position = Vector3.new(cp.X, cp.Y + (WX.off[name] or 0), cp.Z)
		end
	end
	local bodies = SKY.bodies
	if #bodies == 0 then return end
	local now = os.clock()
	local R = cfg.skyDist
	for i = #bodies, 1, -1 do
		local b = bodies[i]
		local t = (now - b.t0) / b.dur
		if t >= 1 or not b.head.Parent then
			pcall(function() b.head:Destroy() b.glow:Destroy() end)
			table.remove(bodies, i)
		else
			local az = b.az0 + (b.az1 - b.az0) * t
			local el = b.el0 + (b.el1 - b.el0) * t
			local t2 = math.min(1.2, t + 0.02)
			local az2 = b.az0 + (b.az1 - b.az0) * t2
			local el2 = b.el0 + (b.el1 - b.el0) * t2
			local pos = cp + sph(az, el, R)
			local nxt = cp + sph(az2, el2, R)
			if (nxt - pos).Magnitude > 0.01 then
				b.head.CFrame = CFrame.lookAt(pos, nxt)
				b.glow.CFrame = b.head.CFrame
			end
			local a = t < 0.1 and (1 - t / 0.1) or (t > 0.88 and (t - 0.88) / 0.12 or 0)
			b.head.Transparency = a
			b.glow.Transparency = 0.65 + 0.35 * a
			b.b1.Width0 = b.w1 * (1 - a)
			b.b2.Width0 = b.w2 * (1 - a)
		end
	end
end))

-- 3) cuaca (cek atap, kebasahan, genangan, riak, percikan)
task.spawn(function()
	while alive do
		task.wait(0.3)
		if states.rain or states.snow then pcall(WX.coverCheck) end
		if states.rain then
			WX.wet = math.min(1, WX.wet + 0.3 / 45)
		elseif WX.wet > 0 then
			WX.wet = math.max(0, WX.wet - 0.3 / math.max(5, cfg.dryTime))
		end
		if states.wet then
			pcall(WX.wetApply, false)
			pcall(WX.pudUpdate)
			if states.rain and not WX.covered and WX.wetVis() > 0.2 then pcall(WX.ripple) end
		end
		if states.rain and not WX.covered and WX.rainE then
			pcall(function()
				local cp = camPos()
				wxIgnore()
				local n = 1 + math.floor(cfg.rainAmt / 60 * cfg.quality * 2)
				for _ = 1, n do
					local a = math.random() * math.pi * 2
					local r = 3 + math.random() * 30
					local res = groundAt(cp.X + math.cos(a) * r, cp.Y, cp.Z + math.sin(a) * r)
					if res then WX.splashAt(res.Position + res.Normal * 0.08) end
				end
			end)
		end
	end
end)

-- 4) UI ringan + FPS
local fps, acc, frames, uiAcc, animOn = 60, 0, 0, 0, true
track(RunService.Heartbeat:Connect(function(dt)
	acc = acc + dt frames = frames + 1
	if acc >= 0.5 then fps = math.floor(frames / acc + 0.5) acc, frames = 0, 0 end
	uiAcc = uiAcc + dt
	if uiAcc >= 0.08 then
		local want = cfg.animUI >= 0.5
		if want and Main.Visible and not minimized then
			mainGrad.Rotation = (mainGrad.Rotation + uiAcc * 25) % 360
		end
		if want ~= animOn then
			animOn = want
			for _, tw in ipairs(blobTw) do
				if want then tw:Play() else tw:Pause() end
			end
		end
		if UISc.Scale ~= cfg.uiScale then UISc.Scale = cfg.uiScale end
		uiAcc = 0
	end
	if CAM.held and CAM.input and CAM.input.UserInputState == Enum.UserInputState.End then
		CAM.input = nil
		if cfg.camTap < 0.5 then CAM.stop() end
	end
end))

-- 5) penjaga "selalu aktif" (1 detik, hanya cek yang perlu)
task.spawn(function()
	local n = 0
	while alive do
		task.wait(1)
		n = n + 1
		if keepOn then
			for _, f in ipairs(features) do
				if states[f.key] and not (f.heavy and activeS) then
					local ok = true
					if f.chk then
						local s, r = pcall(f.chk)
						ok = s and r
					end
					if not ok then pcall(f.on) end
				end
			end
		end
		if n % 30 == 0 then
			for p in pairs(SF.cache) do if not p.Parent then SF.cache[p] = nil end end
		end
		if n % 2 == 0 and Main.Visible and pages[6].Visible then
			local cnt = 0
			for _, v in pairs(states) do if v then cnt = cnt + 1 end end
			info.Text = string.format("FPS: %d\nEfek aktif: %d / %d\nKebasahan jalan: %d%%\nAuto-Keep: %s  |  Simpan file: %s",
				fps, cnt, #features, math.floor(WX.wet * 100 + 0.5), keepOn and "AKTIF" or "MATI", HAS_FS and "didukung" or "tidak")
		end
	end
end))

--====================================================
-- STOP / RESTORE
--====================================================
G.__SI_STOP = function()
	alive = false
	CAM.stop()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, f in ipairs(features) do pcall(f.off) end
	pcall(SF.stop)
	pcall(WX.terrDry)
	pcall(function() kill("CC") kill("Flash") end)
	for k, v in pairs(orig) do pcall(function() Lighting[k] = v end) end
	pcall(function() if skyFolder then skyFolder:Destroy() end end)
	pcall(function() FX:Destroy() end)
	pcall(function() Gui:Destroy() end)
	G.__SI_STOP = nil
end

--====================================================
-- STARTUP
--====================================================
if saved and type(saved.on) == "table" then
	for k, v in pairs(saved.on) do
		if byKey[k] then setFeature(k, v == true) end
	end
	updateSub()
else
	applyPreset(presetIndex("Ringan (FPS)") or 1)
end
print("Shader Inject v7 loaded")