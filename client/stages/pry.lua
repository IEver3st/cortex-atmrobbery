Pry = {}

local HOVER_PX = 46
local TRAVEL = 0.20
local LIP = 0.002
local HOVER_DEPTH = 0.016
local APPROACH = 0.115

local function points(s)
    local known = s.seams
    local load = s.rec.lever and s.rec.lever.value or 0
    if known and known.bay == s.rec.bay and known.snap == s.rec.snap and known.load == load and known.point == (s.rec.lever and s.rec.lever.point) then return known end
    local door = CxAtmRob.Bay.door
    local frame = World.doorFrame(s.rec)
    local out = known or {}
    out.point = s.rec.lever and s.rec.lever.point
    out.bay, out.snap, out.load, out.frame = s.rec.bay, s.rec.snap, load, frame
    for i, p in ipairs(door.pry) do
        local point = out[i]
        if not point then
            local top = p.z >= door.h * 0.5 - LIP
            point = { top = top, x = p.x + (top and 0 or LIP), z = p.z + (top and LIP or 0) }
            out[i] = point
        end
        point.at = Geo.toWorld(frame, point.x, -LIP, point.z)
        point.edge = point.top and frame.up or frame.right
        point.skip, point.view = s.rec.snap.pry[i], nil
    end
    out.plane = frame.at - frame.forward * HOVER_DEPTH
    s.seams = out
    return out
end

Pry.points = points

local function zoneFor(s, point)
    local z = Config.Pry.zone
    local shift = (math.sin((s.id or 1) * 3.1 + point * 1.7)) * 0.04
    return Geo.clamp(z[1] + shift, 0.2, 0.86), Geo.clamp(z[2] + shift, 0.28, 0.92)
end

function Pry.enter(s)
    s.lever = nil
    World.flexDoor(s.rec)
    Nui.send({ type = 'tools', list = {}, active = false })
end

function Pry.exit(s)
    s.lever = nil
    World.flexDoor(s.rec)
    Nui.send({ type = 'gauge', gauge = false })
    Nui.send({ type = 'targets', list = {} })
    Tools.drop('hand')
end

local function release(s)
    s.lever = nil
    World.flexDoor(s.rec)
    Nui.send({ type = 'gauge', gauge = false })
end

local function slip(s)
    local l = s.lever
    release(s)
    s.slippedAt = GetGameTimer()
    Fx.sound('clang', l and l.at)
    Camera.shake('SMALL_EXPLOSION_SHAKE', 0.06)
    CreateThread(function() Rob.await('strike', s.id, 'slip') end)
    Rob.notify('error', L('pry.slip'))
end

local function pop(s, l)
    release(s)
    CreateThread(function()
        local ok = Rob.await('pry', s.id, l.point)
        if Rob.session ~= s then return end
        if ok then
            Fx.sound('pop', l.at)
            Camera.shake('HAND_SHAKE', 0.25)
        else
            Rob.notify('inform', L('pry.stuck'))
        end
    end)
end

function Pry.live(s) return s.lever ~= nil end

local function holdBar(list, lever, nx, ny)
    local frame = list.frame
    local seam, tip, dir, edge
    if lever then
        seam = list[lever.point]
        tip, edge = seam.at, seam.edge
    else
        tip = Pointer.onPlane(nx, ny, list.plane, -frame.forward) or list.plane
        dir, edge = Tools.handDir(tip, 0.19, 0.34), frame.up
        local distance = APPROACH
        for _, point in ipairs(list) do
            if not point.skip then
                local d = #(point.at - tip)
                if d < distance then seam, distance = point, d end
            end
        end
        if seam then
            local weight = Geo.ease((APPROACH - distance) / (APPROACH - 0.025))
            local grip = seam.top and (-frame.forward + frame.right * 0.24 - frame.up * 0.31)
                or (-frame.forward - frame.right * 0.48 - frame.up * 0.58)
            dir = Geo.lerp(dir, Geo.norm(grip), weight)
            edge = Geo.lerp(edge, seam.edge, weight)
        end
    end
    if lever then
        local pull = lever.value
        if seam.top then
            dir = -frame.forward + frame.right * (0.24 - pull * 0.12) - frame.up * (0.31 + pull * 0.45)
        else
            dir = -frame.forward - frame.right * (0.48 + pull * 0.32) - frame.up * (0.58 + pull * 0.38)
        end
    end
    Tools.hold('hand', 'crowbar', tip, dir, 0.0, nil, Geo.cross(edge, dir))
end

function Pry.frame(s, nx, ny)
    local list
    local l = s.lever
    if l then
        local now = GetGameTimer()
        local raw = (ny - l.startY) / TRAVEL
        local tremor = math.sin(now * 0.031) * 0.012 * Geo.clamp(raw * 1.4, 0.0, 1.0)
        l.value = Geo.clamp(raw + tremor, 0.0, 1.05)
        World.flexDoor(s.rec, l.point, math.floor(math.min(l.value, 1.0) * 64 + 0.5) / 64)
        list = points(s)
        l.at = list[l.point].at
        if l.value >= Config.Pry.slipAt then
            slip(s)
        elseif l.value >= l.low and l.value <= l.high then
            l.inZone = l.inZone or now
            if not l.groaned and now - l.inZone > Config.Pry.holdMs * 0.4 then
                l.groaned = true
                Fx.sound('creak', l.at)
            end
            if now - l.inZone >= Config.Pry.holdMs then
                pop(s, l)
            end
        else
            l.inZone = nil
            l.groaned = false
        end
        if s.lever and s.ui then
            local x, y = Geo.placed(list[l.point])
            local hold = l.inZone and Geo.clamp((now - l.inZone) / Config.Pry.holdMs, 0.0, 1.0) or 0
            Nui.lever(x or nx, y or ny, l.value, l.low, l.high, Config.Pry.slipAt, hold)
        end
    else
        list = points(s)
    end
    if not l and s.ui then
        local hover = Pointer.nearest(nx, ny, list, HOVER_PX)
        if hover ~= s.hover then
            s.hover = hover
            if hover then Fx.sound('tick', nil, 0.35) end
        end
        Nui.send({ type = 'hover', label = hover and L('hud.seam') or false })
    end
    if s.ui then
        local targets = {}
        for i, p in ipairs(list) do
            if p.at and not p.skip then
                local sx, sy = Geo.placed(p)
                if sx then targets[#targets + 1] = { x = sx, y = sy, kind = 'seam', hot = s.hover == i or (s.lever and s.lever.point == i) or false } end
            end
        end
        Nui.send({ type = 'targets', list = targets })
    end

    holdBar(list, s.lever, nx, ny)
end

function Pry.down(s, button, nx, ny)
    if button ~= 0 or s.lever then return end
    if s.slippedAt and GetGameTimer() - s.slippedAt < 500 then return end
    local list = points(s)
    local hover = Pointer.nearest(nx, ny, list, HOVER_PX)
    if not hover then return end
    local low, high = zoneFor(s, hover)
    s.lever = { point = hover, at = list[hover].at, startY = ny, value = 0.0, low = low, high = high }
    Fx.sound('insert', list[hover].at)
end

function Pry.up(s, button)
    if button == 0 and s.lever then release(s) end
end

function Pry.help()
    return {
        { label = L('help.lever'), value = 'LMB' },
        { label = L('help.leave'), value = 'ESC' },
    }
end
