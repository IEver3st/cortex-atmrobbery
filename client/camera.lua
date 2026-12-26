Camera = {}

local VIEWS = {
    door = { pos = vector3(0.04, -0.66, 0.10), target = vector3(0.0, 0.0, 0.0) },
    plate = { pos = vector3(0.0, -0.54, 0.07), target = vector3(0.0, 0.01, 0.0) },
    wires = { pos = vector3(-0.015, -0.40, 0.085), target = vector3(-0.02, 0.05, 0.025) },
    cassette = { pos = vector3(0.0, -0.50, 0.20), target = vector3(0.0, -0.10, -0.07) },
    done = { pos = vector3(0.0, -0.62, 0.16), target = vector3(0.0, -0.06, -0.04) },
}
local SWAY = 0.010
local GLIDE_MS = 650
local SEEN = 0.00025
local LAMP = vector3(0.0, 0.0, 0.06)

local cam
local rec
local current = { pos = nil, target = nil, fov = nil }
local glide
local sway = { x = 0.0, y = 0.0, gx = 0.0, gy = 0.0 }
local anchor = {}
local light = true
local shown = {}

function Camera.setLight(on) light = on == true end

local reducedCached = nil

local function refreshReduced()
    local ok, value = pcall(lib.getSetting, 'reducedMotion')
    reducedCached = ok and value == true
    return reducedCached
end

local function reduced()
    if reducedCached == nil then return refreshReduced() end
    return reducedCached
end

AddEventHandler('cortex-lib:settingChanged', function(key, value)
    if key == 'reducedMotion' then reducedCached = value == true end
end)

local function viewFor(stage)
    if stage == 'door' or stage == 'plate' or stage == 'wires' or stage == 'cassette' then return VIEWS[stage] end
    return VIEWS.done
end

local function scaled(view)
    local d = Config.Camera.distance / 0.50
    local pos = vector3(view.pos.x, view.target.y + (view.pos.y - view.target.y) * d, view.pos.z)
    return pos, view.target
end

local function worldOf(localPos)
    return World.point(rec, localPos.x, localPos.y, localPos.z)
end

local function apply(pos, target, fov)
    if not cam then return end
    local view = Geo.setView(pos, target, fov)
    local invert = rec.snap.drop and not rec.snap.drop.loose
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    if invert then view.right, view.up = -view.right, -view.up end
    SetCamRot(cam, view.pitch, invert and 180.0 or 0.0, view.yaw, 2)
    if shown.fov ~= fov then
        shown.fov = fov
        SetCamFov(cam, fov)
    end
end

function Camera.active() return cam ~= nil end

function Camera.enter(r, stage)
    Camera.exit(true)
    refreshReduced()
    Geo.screen = nil
    rec = r
    local lp, lt = scaled(viewFor(stage))
    if rec.snap.drop and rec.snap.drop.loose then
        lp, lt = vector3(0.0, -0.31, 0.44), vector3(0.0, -0.04, -0.05)
    end
    local pos, target = worldOf(lp), worldOf(lt)
    local fov = Config.Camera.fov + 0.0
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, fov, false, 2)
    shown = {}
    sway.at = nil
    current = { pos = pos, target = target, fov = fov, localPos = lp, localTarget = lt }
    apply(pos, target, fov)
    SetCamActive(cam, true)
    local ease = not rec.snap.drop and not reduced()
    RenderScriptCams(true, ease, ease and 700 or 0, true, false)
    Camera.readyAt = GetGameTimer() + (ease and 760 or 60)
end

function Camera.stage(stage)
    if not cam or (rec.snap.drop and rec.snap.drop.loose) then return end
    local lp, lt = scaled(viewFor(stage))
    glide = { started = GetGameTimer(), ms = reduced() and 0 or GLIDE_MS, fromPos = current.localPos, fromTarget = current.localTarget, toPos = lp, toTarget = lt }
end

function Camera.focus(localPos, localTarget, ms)
    if not cam then return end
    glide = { started = GetGameTimer(), ms = reduced() and 0 or (ms or GLIDE_MS), fromPos = current.localPos, fromTarget = current.localTarget,
        toPos = localPos, toTarget = localTarget }
end

function Camera.moving() return glide ~= nil end

function Camera.sway(nx, ny)
    sway.gx = Geo.clamp((nx - 0.5) * 2.0, -1.0, 1.0)
    sway.gy = Geo.clamp((ny - 0.5) * 2.0, -1.0, 1.0)
end

function Camera.shake(kind, amount)
    if cam then ShakeCam(cam, kind or 'SMALL_EXPLOSION_SHAKE', (amount or 0.08) + 0.0) end
end

local function rebase(lp, lt)
    local bay = rec.bay
    anchor.pos, anchor.target = worldOf(lp), worldOf(lt)
    anchor.right, anchor.up = bay.right, bay.up
end

function Camera.frame(at)
    if not cam then return end
    local still = reduced()
    local moved = glide ~= nil or shown.bay ~= rec.bay or shown.still ~= still
    if glide then
        local t = glide.ms > 0 and Geo.clamp((at - glide.started) / glide.ms, 0.0, 1.0) or 1.0
        local k = Geo.ease(t)
        current.localPos = glide.fromPos + (glide.toPos - glide.fromPos) * k
        current.localTarget = glide.fromTarget + (glide.toTarget - glide.fromTarget) * k
        if t >= 1.0 then glide = nil end
    end
    if moved then
        rebase(current.localPos, current.localTarget)
        shown.bay, shown.still = rec.bay, still
    end
    local settling = sway.x ~= sway.gx or sway.y ~= sway.gy
    if settling then
        local k = 1.0 - math.exp(-0.006 * (at - (sway.at or at)))
        local dx, dy = sway.gx - sway.x, sway.gy - sway.y
        sway.x = (dx < 0.004 and dx > -0.004) and sway.gx or sway.x + dx * k
        sway.y = (dy < 0.004 and dy > -0.004) and sway.gy or sway.y + dy * k
    end
    sway.at = at
    if moved or settling then
        local ox, oz = still and 0.0 or sway.x * SWAY, still and 0.0 or -sway.y * SWAY * 0.6
        local rested = sway.x == sway.gx and sway.y == sway.gy
        if moved or rested or math.abs(ox - shown.ox) > SEEN or math.abs(oz - shown.oz) > SEEN then
            shown.ox, shown.oz = ox, oz
            local offset = anchor.right * ox + anchor.up * oz
            current.pos, current.target = anchor.pos + offset, anchor.target + offset * 0.35
            apply(current.pos, current.target, current.fov)
            current.lamp = current.pos + LAMP
        end
    end
    SetEntityLocallyInvisible(Camera.ped or PlayerPedId())
    HideHudAndRadarThisFrame()
    if light and Config.Camera.workLight then
        local above = current.lamp
        DrawLightWithRange(above.x, above.y, above.z, 255, 241, 224, 1.1, 1.6)
    end
end

function Camera.exit(instant)
    if not cam then return end
    local old, dropped = cam, rec.snap.drop
    cam, rec, glide = nil, nil, nil
    Camera.ped = nil
    Geo.view = nil
    local ease = not instant and not dropped and not reduced()
    RenderScriptCams(false, ease, ease and 600 or 0, true, false)
    if ease then
        SetTimeout(650, function() if DoesCamExist(old) then DestroyCam(old, false) end end)
    else
        DestroyCam(old, false)
    end
end

AddEventHandler('onResourceStop', function(name)
    if name ~= Rob.resource or not cam then return end
    pcall(RenderScriptCams, false, false, 0, true, false)
    pcall(DestroyCam, cam, false)
end)
