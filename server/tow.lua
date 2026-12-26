local prepared = {}
local function carFor(source, veh)
    return veh ~= 0 and DoesEntityExist(veh) and GetEntityType(veh) == 2
        and GetVehicleType(veh) == 'automobile' and GetEntityRoutingBucket(veh) == GetPlayerRoutingBucket(source)
end

lib.callback.register('cortex-atmrobbery:prepare', function(source)
    if not Config.Tow.enabled or Robbery.working[source] then return false end
    local ped = GetPlayerPed(source)
    if ped == 0 or GetEntityHealth(ped) <= 0 or Robbery.restrained(source) then return false end
    local veh = GetVehiclePedIsIn(ped, false)
    if not carFor(source, veh) or GetPedInVehicleSeat(veh, -1) ~= ped or GetEntitySpeed(veh) > 1.0 then return false end
    local net = NetworkGetNetworkIdFromEntity(veh)
    if net == 0 then return false end
    prepared[source] = { veh = veh, net = net, untilAt = GetGameTimer() + 60000 }
    return net
end)

lib.framework.onUnloaded(function(src) prepared[src] = nil end)

function Robbery.rig(source, net, at, heading)
    local p = prepared[source]
    if not p or p.net ~= net or p.untilAt < GetGameTimer() or not carFor(source, p.veh) then return end
    local veh = p.veh
    if NetworkGetNetworkIdFromEntity(veh) ~= net or GetPedInVehicleSeat(veh, -1) ~= 0 or GetEntitySpeed(veh) > 1.0 then return end
    for _, m in pairs(Robbery.machines) do
        if m.tow and m.tow.net == net then return end
    end
    local rad = math.rad(heading)
    local out = vector3(math.sin(rad), -math.cos(rad), 0.0)
    local pos = GetEntityCoords(veh)
    local v = pos - at
    local length = v.x * out.x + v.y * out.y
    if length < 3.25 or #v > Config.Tow.attachRadius or math.abs(v.z) > 2.0 or #v > length * 1.25 then return end
    prepared[source] = nil
    local strength = Config.Tow.pullDistance * (0.94 + math.random() * 0.12)
    return { veh = veh, net = net, pos = pos, length = length, out = out, strength = strength, bias = math.random() * 2 - 1 }
end

local function settle(m, center, rot, recovery)
    local frame = Geo.frame(center, rot)
    local chassis = CxAtmRob.Chassis[m.model]
    local base = center - frame.up * chassis.center
    local at = Geo.frame(base, rot, CxAtmRob.Machines[m.model].bay).at
    local wall = -Geo.frame(m.at, m.rot).forward
    local loose = frame.forward.z > -0.48 or Geo.dot(at - m.at, wall) < 0.3
    local yaw = m.rot.z
    if loose then
        local dir = vector3(-frame.up.x, -frame.up.y, 0.0)
        if #dir < 0.25 then dir = -Geo.frame(m.at, m.rot).forward end
        dir = Geo.norm(dir)
        if Geo.dot(center - m.at + dir * 1.35, wall) < 0.5 then dir = wall end
        at = center + dir * 1.35
        yaw = math.deg(math.atan(dir.x, -dir.y))
    end
    m.workAt = at
    m.drop = { x = base.x, y = base.y, z = base.z, rot = rot, bias = m.flight.bias, loose = loose, recovery = recovery, at = at, yaw = yaw }
    m.flight, m.rest, m.readyAt = nil, nil, nil
    m.drawer = true
    Robbery.broadcast(m)
end

RegisterNetEvent('cortex-atmrobbery:server:motion', function(id, center, rot, quiet, strapped, impact)
    local src = source
    local m = type(id) == 'number' and Robbery.machines[id]
    local f = m and m.flight
    if not f or f.owner ~= src or m.bucket ~= GetPlayerRoutingBucket(src) then return end
    local elapsed = GetGameTimer() - m.stageAt
    if f.sample and elapsed - f.sample.time < 62 then return end
    if type(center) ~= 'vector3' or type(rot) ~= 'vector3' or not (#rot <= 630) then return end
    local delta = center - m.at
    local axial = Geo.dot(delta, f.dir)
    local cross = math.abs(delta.x * f.dir.y - delta.y * f.dir.x)
    if not (Geo.dot(delta, -Geo.frame(m.at, m.rot).forward) >= 0.09
        and axial >= 0.0 and axial <= math.min(12.0, (f.speed + 2.5) * elapsed * 0.001 + 1.2)
        and cross < 3.8 and delta.z > -1.35 and delta.z < 2.5) then return end
    local ped = GetPlayerPed(src)
    if ped == 0 or #(GetEntityCoords(ped) - m.at) > 145.0 then return end
    local previous = f.sample
    if previous and #(previous.center - center) > 0.65 + 0.015 * (elapsed - previous.time) then return end
    f.sample = { center = center, rot = rot, time = elapsed, strapped = strapped == true and elapsed <= 850, impact = impact == true }
    Robbery.effect(m, 'motion', f.sample)
    if quiet ~= true or elapsed < 600 then
        m.rest = nil
        return
    end
    local pose = Geo.frame(center, rot)
    if not m.rest or #(m.rest.center - center) > 0.09 or Geo.dot(m.rest.up, pose.up) < 0.985
        or Geo.dot(m.rest.forward, pose.forward) < 0.985 or elapsed - m.rest.time > 650 then
        m.rest = { center = center, up = pose.up, forward = pose.forward, time = elapsed }
    elseif elapsed - m.rest.time >= 180 then
        settle(m, center, rot)
    end
end)

local function detach(m, rig, src, v, speed)
    local dir = Geo.norm(vector3(v.x, v.y, 0.0))
    local sideways = dir.x * -rig.out.y + dir.y * rig.out.x
    local twist = Geo.clamp(sideways * 1.6 + rig.bias * 0.35, -1, 1)
    local launch = Geo.clamp(2.35 + speed * 0.47, 2.6, 6.4)
    local flight = {
        owner = src, net = rig.net, dir = dir, speed = launch, twist = twist,
        pitch = 1.15 + launch * 0.31 + math.random() * 0.23,
        lift = 0.16 + 0.36 * math.random(), bias = rig.bias,
    }
    m.tow, m.flight = nil, flight
    m.stage = 'cassette'
    m.stageAt = GetGameTimer()
    m.readyAt = m.stageAt + 9000
    for i = 1, CxAtmRob.PryPoints do m.pry[i] = true end
    for i = 1, CxAtmRob.ScrewCount do m.screws[i] = true end
    m.bolt, m.unpowered, m.dye = true, true, true
    SetTimeout(8500, function()
        if Robbery.machines[m.id] ~= m or m.flight ~= flight then return end
        local last = flight.sample
        if last and last.impact and GetGameTimer() - m.stageAt - last.time < 600
            and math.abs(last.center.z - m.at.z) < 1.35 and Geo.frame(last.center, last.rot).forward.z < -0.48 then
            settle(m, last.center, last.rot)
            return
        end
        local center = m.at + dir * (0.85 + launch * 0.46) + vector3(0.0, 0.0, CxAtmRob.Wall[m.model])
        local yaw = math.deg(math.atan(dir.x, -dir.y)) + twist * 14.0
        settle(m, center, vector3(-90.0, 0.0, yaw), true)
    end)
    Robbery.tripAlarm(src, m)
    if Robbery.machines[m.id] ~= m then return end
    if m.worker == src then Robbery.release(src) end
    Robbery.audit(src, 'vehicle pull', m, ('%.1f m/s, cassette dyed'):format(speed))
end

local function progress(m, rig, src)
    local veh, ped = rig.veh, GetPlayerPed(src)
    if ped == 0 or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= m.bucket then return false end
    if not carFor(src, veh) or NetworkGetNetworkIdFromEntity(veh) ~= rig.net then return false end
    local driver = GetPedInVehicleSeat(veh, -1)
    local pos = GetEntityCoords(veh)
    local v = pos - m.at
    local d = v.x * rig.out.x + v.y * rig.out.y
    if math.abs(v.z) > 2.5 or d < 1.0 or #v > d * 1.45 or #(pos - rig.pos) > 4.5 then return false end
    rig.pos = pos
    if driver == 0 then
        rig.driving = nil
        return d < rig.length + 0.75 and #(GetEntityCoords(ped) - m.at) < Config.Tow.attachRadius + 4.0
    end
    if driver ~= ped then return false end
    if GetVehiclePedIsIn(ped, false) ~= veh then return d < rig.length + 0.75 end
    rig.driving = rig.driving or GetGameTimer()
    local speed = Geo.dot(GetEntityVelocity(veh), rig.out)
    local strain = d - rig.length + Geo.clamp(speed * 0.068, 0.0, 0.58)
    if d > rig.length + rig.strength + 3.0 then return false end
    if strain >= rig.strength and (speed > 0.35 or d >= rig.length + rig.strength) and GetGameTimer() - rig.driving >= 250 then
        if Robbery.restrained(src) then return false end
        detach(m, rig, src, v, speed)
        return false
    end
    return true
end

function Robbery.watchTow(m, rig)
    local src = m.worker
    m.tow = rig
    local deadline = GetGameTimer() + Config.Tow.timeout * 1000
    CreateThread(function()
        while Robbery.machines[m.id] == m and m.tow == rig and m.worker == src do
            if GetGameTimer() > deadline or not progress(m, rig, src) then
                if m.tow == rig then Robbery.release(src) end
                return
            end
            Wait(80)
        end
    end)
end
