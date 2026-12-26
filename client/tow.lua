Tow = {}
local net, expires
local up = vector3(0.0, 0.0, 1.0)

function Tow.net()
    if net and GetGameTimer() < expires then return net end
    net = nil
end

function Tow.accept(vehicle)
    if net ~= vehicle then return false end
    net = nil
    return true
end

function Tow.attached()
    Rob.notify('inform', L('tow.drive'))
end

if Config.Tow.enabled then
    RegisterCommand('atmstrap', function()
        if Rob.session then return end
        for _, rec in pairs(World.recs) do
            if rec.snap.tow and rec.snap.worker == GetPlayerServerId(PlayerId()) then
                net = nil
                TriggerServerEvent('cortex-atmrobbery:server:leave', rec.id)
                return
            end
        end
        if Tow.net() then
            net = nil
            Rob.notify('inform', L('tow.cancel'))
            return
        end
        local vehicle = Rob.await('prepare')
        if not vehicle then return Rob.notify('error', L('tow.park')) end
        net, expires = vehicle, GetGameTimer() + 60000
        Rob.notify('inform', L('tow.ready'))
    end, false)
    RegisterKeyMapping('atmstrap', L('keymap.strap'), 'keyboard', '')
end

local function triangle(a, b, c)
    DrawPoly(a.x,a.y,a.z, b.x,b.y,b.z, c.x,c.y,c.z, 248,113,21,255)
    DrawPoly(a.x,a.y,a.z, c.x,c.y,c.z, b.x,b.y,b.z, 248,113,21,255)
end

local function vehicle(rig)
    if not NetworkDoesEntityExistWithNetworkId(rig.net) then return end
    local veh = NetToVeh(rig.net)
    if veh ~= 0 and DoesEntityExist(veh) then return veh end
end

local function point(obj, x, y, z)
    return GetOffsetFromEntityInWorldCoords(obj, x, y, z)
end

local function hitch(veh, at)
    local lo, hi = GetModelDimensions(GetEntityModel(veh))
    local side = GetOffsetFromEntityGivenWorldCoords(veh, at.x, at.y, at.z).y
    return point(veh, 0.0, side < 0 and lo.y or hi.y, lo.z + 0.48)
end

local function webbing(rec, endPoint, sag)
    local z = rec.def.bay.z + 0.18 - rec.center
    local a = point(rec.twin, 0.0, -0.48, z)
    local edge = up * 0.029
    for side = -1, 1, 2 do
        local anchor = point(rec.twin, side * 0.49, -0.135, z)
        triangle(anchor - edge, anchor + edge, a + edge)
        triangle(anchor - edge, a + edge, a - edge)
    end
    local d = endPoint - a
    local width = Geo.norm(Geo.cross(d, up)) * 0.032 + up * 0.018
    local prev = a
    for i = 1, 6 do
        local t = i / 6
        local p = a + d * t - up * (4 * sag * t * (1 - t))
        triangle(prev - width, prev + width, p + width)
        triangle(prev - width, p + width, p - width)
        prev = p
    end
end

local function transform(obj, pos, rot)
    SetEntityRotation(obj, rot.x, rot.y, rot.z, 2, false)
    SetEntityCoordsNoOffset(obj, pos.x, pos.y, pos.z, false, false, false)
end

local bits = {'cx_atmrob_chip', 'cx_atmrob_flake', 'cx_atmrob_spall'}
local fractures = {
    {3, 1, 1.56}, {1, 1, 1.26}, {2, 1, 0.76}, {1, 1, 1.87},
    {2, -1, 0.67}, {1, -1, 1.33}, {3, -1, 1.72}, {1, -1, 0.85},
    {1, 1, 0.58}, {2, -1, 1.12}, {1, -1, 1.92}, {1, 1, 1.17}
}

local function dust(at, scale)
    if #(GetFinalRenderedCamCoord() - at) > 45 then return end
    CreateThread(function()
        if not Rob.loadPtfx('core') then return end
        UseParticleFxAsset('core')
        StartParticleFxNonLoopedAtCoord('ent_dst_dust', at.x, at.y, at.z, 0.0, 0.0, 0.0, scale, false, false, false)
    end)
end

local function loadRail(rec, rail, side, pressure, dt)
    if not rail.broken and pressure >= 0.76 then
        rail.broken = true
        local at = point(rec.twin, side * 0.54, 0.0, 0.85 - rec.center)
        Fx.sound('strain', at)
        dust(at, 0.19)
        CreateThread(function() Fx.sparks(at, 0.23) end)
    end
    local target = math.max(0, pressure) * (rail.broken and 0.17 or 0.035)
    rail.v = rail.v + ((target - rail.x) * 240 - rail.v * 19) * dt
    rail.x = Geo.clamp(rail.x + rail.v * dt, 0.0, 0.23)
end

local function tension(rec, twin, rig)
    local left, right = {x = 0, v = 0}, {x = 0, v = 0}
    local base, outward = rec.base, -rec.base.forward
    for _, name in ipairs(bits) do Rob.ready(name) end
    Rob.ready('cx_atmrob_tear')
    Rob.ready('cx_atmrob_frame')
    Rob.ready('cx_atmrob_rubble')
    Rob.ready('cx_atmrob_mount')
    while rec.twin == twin and rec.snap.tow do
        local veh = vehicle(rig)
        if veh and #(GetFinalRenderedCamCoord() - base.base) < 65.0 then
            local delta = GetEntityCoords(veh) - base.base
            local extension = Geo.dot(delta, outward) - rig.length
            local rate = Geo.dot(GetEntityVelocity(veh), outward)
            local load = Geo.clamp((extension + Geo.clamp(rate * 0.068, 0, 0.58)) / rig.strength, 0, 1.12)
            local bias = rig.bias * 0.14 + Geo.dot(Geo.norm(delta), base.right) * 0.43
            local dt = math.min(GetFrameTime(), 0.04)
            loadRail(rec, left, -1, load * (1 - bias), dt)
            loadRail(rec, right, 1, load * (1 + bias), dt)
            local gap = (left.x + right.x) * 0.5
            local yaw = math.deg(math.atan(left.x - right.x, 1.18))
            transform(twin, base.base + up * rec.center + outward * (gap * 1.35), vector3(-gap * 2, 0.0, base.rot.z + yaw))
            webbing(rec, hitch(veh, base.base), Geo.clamp(0.32 - extension * 0.21, 0.012, 0.43))
            if load > 0.05 and GetPedInVehicleSeat(veh, -1) == PlayerPedId() and NetworkHasControlOfEntity(veh) then
                local drag = -Geo.norm(delta) * (load * load * 2.1)
                ApplyForceToEntityCenterOfMass(veh, 0, drag.x, drag.y, 0.0, false, false, true, false)
            end
            Wait(0)
        else
            Wait(250)
        end
    end
    if rec.drawing == twin then rec.drawing = nil end
end

local function stopPhysics(rec)
    if (rec.hull or rec.remote) and rec.twin and DoesEntityExist(rec.twin) then
        FreezeEntityPosition(rec.twin, true)
        SetEntityCollision(rec.twin, true, true)
    end
    rec.remote, rec.hull, rec.falling = nil, nil, nil
end

function Tow.motion(rec, sample)
    if not rec or not rec.snap.flight or rec.snap.flight.owner == GetPlayerServerId(PlayerId()) then return end
    local last = rec.snap.flight.sample
    if last and sample.time <= last.time then return end
    rec.snap.flight.sample = sample
end

local function observe(rec, twin, f)
    rec.remote = true
    SetEntityCollision(twin, false, false)
    local pose = Geo.frame(GetEntityCoords(twin), GetEntityRotation(twin, 2))
    local last, target, start, duration, before, hit
    if not f.sample then Fx.sound('tear', pose.base) end
    while rec.twin == twin and rec.snap.flight do
        local sample = rec.snap.flight.sample
        local now = GetGameTimer()
        if sample and (not last or sample.time > last.time) then
            before, target = pose, Geo.frame(sample.center, sample.rot)
            duration = last and Geo.clamp(sample.time - last.time, 55, 145) or 1
            last, start = sample, now
            if not hit and sample.impact then
                hit = true
                Fx.sound('impact', sample.center)
                dust(sample.center - up * 0.14, 0.54)
                CreateThread(function() Fx.sparks(sample.center, 0.36) end)
            end
        end
        if target then
            local t = Geo.clamp((now - start) / duration, 0, 1)
            local center = Geo.lerp(before.base, target.base, t)
            local forward = Geo.norm(Geo.lerp(before.forward, target.forward, t))
            local right = Geo.norm(Geo.cross(forward, Geo.lerp(before.up, target.up, t)))
            local vertical = Geo.cross(right, forward)
            local p = center
            SetEntityMatrix(twin, forward.x, forward.y, forward.z, right.x, right.y, right.z,
                vertical.x, vertical.y, vertical.z, p.x, p.y, p.z)
            pose = { base = center, up = vertical, forward = forward }
            if last.strapped then
                local veh = vehicle(f)
                if veh then webbing(rec, hitch(veh, center), 0.012) end
            end
        end
        Wait(0)
    end
end

local function flight(rec, twin, f)
    if rec.twin ~= twin or not rec.snap.flight then return end
    if f.owner ~= GetPlayerServerId(PlayerId()) then return observe(rec, twin, f) end
    local dir = Geo.v3(f.dir)
    local origin = GetEntityCoords(twin)
    local gap = Geo.dot(origin - rec.base.base, -rec.base.forward)
    origin = origin - rec.base.forward * math.max(0.0, 0.22 - gap)
    local hull = twin
    rec.hull = hull
    transform(hull, origin, GetEntityRotation(twin, 2))
    FreezeEntityPosition(hull, false)
    SetEntityDynamic(hull, true)
    SetEntityCollision(hull, true, true)
    SetEntityHasGravity(hull, true)
    SetEntityRecordsCollisions(hull, true)
    ActivatePhysics(hull)
    local v = dir * f.speed + up * f.lift
    local spin = rec.base.right * -f.pitch + rec.base.forward * (f.twist * 0.89) - up * (f.twist * 1.74)
    SetEntityVelocity(hull, v.x, v.y, v.z)
    SetEntityAngularVelocity(hull, spin.x, spin.y, spin.z)
    Fx.sound('tear', origin)
    CreateThread(function() Fx.sparks(origin, 0.7) end)
    local start = GetGameTimer()
    local strapped, impact, quiet, last = true, false, nil, 0
    local veh = vehicle(f)
    if not veh then strapped = false end
    local rest = veh and math.max(0.65, #(hitch(veh, origin) - origin) - 1.18) or 0.0
    while rec.hull == hull and rec.snap.flight and DoesEntityExist(hull) do
        local ms = GetGameTimer() - start
        local center, vel = GetEntityCoords(hull), GetEntityVelocity(hull)
        local speed = #vel
        if rec.mount then SetEntityNoCollisionEntity(hull, rec.mount, true) end
        if strapped and veh and DoesEntityExist(veh) then
            local hook = hitch(veh, center)
            local line = hook - point(twin, 0.0, -0.48, rec.def.bay.z + 0.18 - rec.center)
            local n = Geo.norm(line)
            local stretch = #line - rest
            local rate = Geo.dot(GetEntityVelocity(veh) - vel, n)
            local force = n * Geo.clamp(stretch * 5.8 + rate * 1.2, 0.0, 13.0)
            if stretch <= 0 or stretch > 2.65 + f.bias * 0.2 or impact or ms > 470 then
                strapped = false
            else
                webbing(rec, hook, 0.012)
                ApplyForceToEntity(hull, 0, force.x, force.y, force.z, f.twist * 0.42, -0.12, -0.48,
                    0, false, true, true, false, true)
                if NetworkHasControlOfEntity(veh) and GetPedInVehicleSeat(veh, -1) == PlayerPedId() then
                    ApplyForceToEntityCenterOfMass(veh, 0, -force.x * 0.13, -force.y * 0.13, 0.0, false, false, true, false)
                end
            end
        end
        if not impact and ms > 100 and HasEntityCollidedWithAnything(hull) then
            impact = true
            Fx.sound('impact', center)
            dust(center - up * 0.14, Geo.clamp(speed * 0.17, 0.34, 0.8))
            CreateThread(function() Fx.sparks(center - up * 0.14, 0.36) end)
        end
        local spinRate = GetEntityRotationVelocity(hull)
        if ms > 2000 and impact and speed < 1.35 and #spinRate < 3.0 then
            local drag = math.exp(-math.min(GetFrameTime(), 0.05) * math.min(4.0, (ms - 2000) * 0.0016))
            SetEntityVelocity(hull, vel.x * drag, vel.y * drag, vel.z)
            SetEntityAngularVelocity(hull, spinRate.x * drag, spinRate.y * drag, spinRate.z * drag)
        end
        if speed < 0.105 and #spinRate < 0.17 then
            quiet = quiet or ms
        else
            quiet = nil
        end
        if ms - last >= 90 then
            last = ms
            TriggerServerEvent('cortex-atmrobbery:server:motion', rec.id, center, GetEntityRotation(hull, 2),
                quiet ~= nil and ms - quiet > 170, strapped, impact)
        end
        Wait(0)
    end
end

local function hangingSign(rec, twin)
    local spec = CxAtmRob.Chassis[rec.snap.model]
    local wall = Geo.frame(rec.snap.coords, rec.snap.rot)
    local obj = Rob.spawn(spec.sign, wall.base + up * spec.cut)
    if not obj or rec.twin ~= twin then return Rob.delete(obj) end
    rec.sign = obj
    SetEntityRotation(obj, 0.0, 0.0, wall.rot.z, 2, false)
    while rec.sign == obj and rec.snap.tow do Wait(30) end
    if rec.sign ~= obj then return end
    local f = rec.snap.flight
    local state = f or rec.snap.drop
    local angleAtRest = 23 + (state and state.bias or 0.0) * 4
    local live = f and not f.sample
    local lean = live and 0 or 1
    local rate = live and (f.speed * 0.56 + f.twist) or 0
    local depth, speed = lean, live and f.speed * 0.9 or 0
    local function place()
        local angle = math.rad(angleAtRest * lean)
        local x = -0.5 + 0.5 * math.cos(angle) - 0.16 * math.sin(angle)
        local z = spec.cut + 0.16 * (1 - math.cos(angle)) - 0.5 * math.sin(angle)
        transform(obj, Geo.toWorld(wall, x, -0.48 * depth, z), vector3(0.0, angleAtRest * lean, wall.rot.z))
    end
    while rec.sign == obj and (math.abs(lean - 1) + math.abs(rate) + math.abs(depth - 1) + math.abs(speed)) > 0.008 do
        local dt = Geo.clamp(GetFrameTime(), 0.001, 0.04)
        rate = rate + (67 * (1 - lean) - 5.9 * rate) * dt
        speed = speed + (123 * (1 - depth) - 15 * speed) * dt
        lean, depth = lean + rate * dt, depth + speed * dt
        place()
        Wait(0)
    end
    if rec.sign == obj then
        lean, depth = 1, 1
        place()
    end
end

local function scatter(rec, twin, f)
    if not f or rec.twin ~= twin then return end
    local wall = Geo.frame(rec.snap.coords, rec.snap.rot)
    local chips, hashes = {}, {}
    rec.chips = chips
    for i, name in ipairs(bits) do hashes[i] = Rob.model(name) end
    local first = f.twist < 0 and -1 or 1
    for i, site in ipairs(fractures) do
        if i == 5 then Wait(math.floor(320 / f.speed)) end
        if i == 9 then Wait(math.floor(620 / f.speed)) end
        if rec.chips ~= chips or rec.twin ~= twin then return end
        if not rec.snap.flight then break end
        local kind, side = site[1], site[2] * first
        local p = Geo.toWorld(wall, side * (0.66 + math.random() * 0.085), -0.186, site[3] + math.random() * 0.072)
        if i == 1 or i == 5 then dust(p, 0.38 + f.speed * 0.066) end
        local hash = hashes[kind]
        local obj = hash and CreateObjectNoOffset(hash, p.x, p.y, p.z, false, false, true)
        if obj and obj ~= 0 then
            chips[#chips+1] = obj
            SetEntityAsMissionEntity(obj, true, true)
            SetEntityRotation(obj, 55.0 + math.random() * 67, side * 18.0, wall.rot.z, 2, false)
            SetEntityDynamic(obj, true)
            SetEntityHasGravity(obj, true)
            ActivatePhysics(obj)
            SetEntityNoCollisionEntity(obj, twin, false)
            SetEntityNoCollisionEntity(obj, PlayerPedId(), false)
            local scatterSpeed = 1.0 / kind ^ 0.74
            local v = Geo.v3(f.dir) * (f.speed * (0.22 + math.random() * 0.49))
                + wall.right * (side * (math.random() * 1.86 - 0.42)) + up * (math.random() * 1.4 - 0.37)
            v = v * scatterSpeed
            SetEntityVelocity(obj, v.x, v.y, v.z)
            SetEntityAngularVelocity(obj, side * (4.0 + math.random() * 9) * scatterSpeed, math.random() * 13, side * 4.5)
        end
    end
    for _ = 1, 15 do
        Wait(1000)
        if rec.chips ~= chips then return end
        if #(GetFinalRenderedCamCoord() - wall.base) > 38.0 then break end
    end
    local settled = {}
    for _, obj in ipairs(chips) do
        if DoesEntityExist(obj) then
            if #(GetFinalRenderedCamCoord() - wall.base) < 38.0 and #GetEntityVelocity(obj) < 0.15 then
                FreezeEntityPosition(obj, true)
                SetEntityCollision(obj, false, false)
                settled[#settled+1] = obj
            else
                Rob.delete(obj)
            end
        end
    end
    rec.chips = settled
end

local function placeRubble(rec, twin, wall)
    local samples, sum, sx, sy = {}, 0.0, 0.0, 0.0
    for i = -1, 1 do
        for j = -1, 1 do
            local p = Geo.toWorld(wall, i * 1.04, j - 1.23, 0.0)
            local found, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 1.5, false)
            if not found or math.abs(z - p.z) > 1.5 then return end
            samples[#samples + 1] = { x = i * 1.04, y = j, z = z }
            sum, sx, sy = sum + z, sx + i * z, sy + j * z
        end
    end
    local z, dx, dy = sum / 9, sx / (6 * 1.04), sy / 6
    if dx * dx + dy * dy > 0.16 then return end
    for _, p in ipairs(samples) do
        if math.abs(p.z - z - dx * p.x - dy * p.y) > 0.028 then return end
    end
    local right = Geo.norm(wall.right + up * dx)
    local normal = Geo.norm(Geo.cross(right, wall.forward + up * dy))
    local forward = Geo.cross(normal, right)
    local center = wall.base - wall.forward * 1.23
    local pos = vector3(center.x, center.y, z + 0.004) + forward * 1.23
    local rubble = Rob.spawn('cx_atmrob_rubble', pos)
    if not rubble or rec.twin ~= twin then return Rob.delete(rubble) end
    SetEntityMatrix(rubble, forward.x, forward.y, forward.z, right.x, right.y, right.z,
        normal.x, normal.y, normal.z, pos.x, pos.y, pos.z)
    rec.rubble = rubble
end

local function tearCasing(rec, twin)
    if rec.twin ~= twin then return end
    local spec = CxAtmRob.Chassis[rec.snap.model]
    local obj = Rob.spawn('cx_atmrob_tear', GetEntityCoords(twin))
    if not obj or rec.twin ~= twin then return Rob.delete(obj) end
    rec.tear = obj
    AttachEntityToEntity(obj, twin, -1, 0.0, 0.0, spec.cut - spec.center, 0.0, 0.0, 0.0,
        false, false, false, false, 2, true)
end

local function pullFrame(rec, twin, wall, f)
    local frame = Rob.spawn('cx_atmrob_frame', wall.base)
    if not frame or rec.twin ~= twin then return Rob.delete(frame) end
    rec.frame = frame
    local pivot = vector3(-0.5, -0.12, 1.77)
    local anchor = Geo.toWorld(wall, pivot.x, pivot.y, pivot.z)
    local deflection, velocity = 0.0, f and math.min(1.95, f.speed * 0.29) or 0.0
    local gap = 0.415
    while f and rec.frame == frame and rec.snap.flight do
        if gap > 0 then
            local travel = Geo.dot(GetEntityCoords(twin) - wall.base, -wall.forward)
            gap = Geo.clamp(0.635 - travel, 0.0, gap)
        end
        if gap == 0 then
            local dt = math.min(GetFrameTime(), 0.033)
            velocity = velocity - (147 * deflection + 10.7 * velocity) * dt
            deflection = deflection + velocity * dt
            if math.abs(deflection) + math.abs(velocity) < 0.009 then break end
        end
        local rot = vector3(-deflection * 46, 0.0, wall.rot.z + deflection * f.twist * 38)
        local axis = Geo.frame(anchor, rot)
        local pos = anchor - Geo.dirToWorld(axis, pivot.x, pivot.y, pivot.z)
        transform(frame, pos + wall.forward * gap, rot)
        Wait(0)
    end
    if rec.frame == frame then transform(frame, wall.base, vector3(0.0, 0.0, wall.rot.z)) end
end

local function mount(rec, twin)
    local wall = Geo.frame(rec.snap.coords, rec.snap.rot)
    local f = rec.snap.flight
    local fresh = f and not f.sample
    rec.mounting = twin
    CreateThread(function() tearCasing(rec, twin) end)
    CreateThread(function() pullFrame(rec, twin, wall, fresh and f) end)
    CreateThread(function()
        if fresh then Wait(325) end
        if rec.twin == twin then placeRubble(rec, twin, wall) end
    end)
    CreateThread(function()
        local obj = Rob.spawn('cx_atmrob_mount', wall.base)
        if rec.twin ~= twin then return Rob.delete(obj) end
        if not obj then return end
        rec.mount = obj
        SetEntityRotation(obj, 0.0, 0.0, wall.rot.z, 2, false)
        SetEntityCollision(obj, true, true)
    end)
end

function Tow.update(rec, old)
    local twin = rec.twin
    if not twin then return end
    local snap = rec.snap
    if rec.center > 0 and not rec.signTwin then
        rec.signTwin = twin
        CreateThread(function() hangingSign(rec, twin) end)
    end
    if snap.tow and not rec.drawing then
        rec.drawing = twin
        CreateThread(function() tension(rec, twin, snap.tow) end)
    elseif snap.flight or snap.drop then
        if not rec.mount and not rec.mounting then mount(rec, twin) end
        if snap.flight and not rec.falling then
            rec.falling = true
            local released = snap.flight
            if not released.sample and #(GetFinalRenderedCamCoord() - rec.base.base) < 45.0 then
                CreateThread(function() scatter(rec, twin, released) end)
            end
            CreateThread(function() flight(rec, twin, released) end)
        elseif snap.drop and not rec.placed then
            stopPhysics(rec)
            transform(twin, rec.base.base + rec.base.up * rec.center, rec.base.rot)
            rec.placed = true
            if old and old.flight then CreateThread(function() Fx.dye(rec.id, rec.bay.at) end) end
        end
    end
end

function Tow.clear(rec)
    stopPhysics(rec)
    Rob.delete(rec.tear)
    Rob.delete(rec.frame)
    rec.tear, rec.frame = nil, nil
    Rob.delete(rec.mount)
    Rob.delete(rec.sign)
    Rob.delete(rec.rubble)
    for _, obj in ipairs(rec.chips or {}) do Rob.delete(obj) end
    rec.sign, rec.signTwin, rec.rubble, rec.chips = nil, nil, nil, nil
    rec.mount, rec.mounting, rec.drawing, rec.placed = nil, nil, nil, nil
end
