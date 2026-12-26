Pointer = { fake = nil }

local ws = lib.worldScreen
local PILOT_MS = 100
local piloted, checkedAt = false, -1000
local pilotAt, pilotX, pilotY = -1000, nil, nil
local screenW, screenH = 1920, 1080

function Pointer.pos(at)
    if Pointer.fake then return Pointer.fake.x, Pointer.fake.y end
    local now = at or GetGameTimer()
    if now - checkedAt >= 1000 then
        checkedAt = now
        piloted = LocalPlayer.state.cortexPilot == true
        local w, h = GetActiveScreenResolution()
        screenW, screenH = math.max(1, w), math.max(1, h)
        local known = Geo.screen
        if known and (known.w ~= w or known.h ~= h) then Geo.screen = { w = w, h = h } end
    end
    local px, py
    if piloted then
        if not at or now - pilotAt >= PILOT_MS then
            pilotAt = now
            pilotX, pilotY = ws.cursor()
        end
        px, py = pilotX, pilotY
    else
        px, py = GetNuiCursorPosition()
    end
    return (px or screenW * 0.5) / screenW, (py or screenH * 0.5) / screenH
end

function Pointer.onPlane(nx, ny, point, normal)
    local origin, dir = Geo.ray(nx, ny)
    if not origin then return nil end
    return Geo.hitPlane(origin, dir, point, normal)
end

function Pointer.nearest(nx, ny, list, radius)
    local best, bestD
    local limit = radius * Geo.scale()
    for i, item in ipairs(list) do
        if item.at and not item.skip then
            local sx, sy = Geo.placed(item)
            if sx then
                local d = Geo.pixels(nx, ny, sx, sy)
                if d <= limit and (not bestD or d < bestD) then best, bestD = i, d end
            end
        end
    end
    return best, bestD
end

local function window(o, dx, dy, dz, path, spread)
    if math.abs(dy) < 0.05 then return -math.huge, math.huge, -math.huge, math.huge end
    local near, far = (path.near - o.y) / dy, (path.far - o.y) / dy
    if near <= 0.0 or far <= 0.0 then return -math.huge, math.huge, -math.huge, math.huge end
    local pad = spread * math.max(near, far) / math.abs(dy) * 1.5
    local x1, x2, z1, z2 = o.x + dx * near, o.x + dx * far, o.z + dz * near, o.z + dz * far
    return math.min(x1, x2) - pad, math.max(x1, x2) + pad, math.min(z1, z2) - pad, math.max(z1, z2) + pad
end

function Pointer.nearestPath(nx, ny, paths, radius, only, origin, dir)
    local v = Geo.view
    if not v then return nil end
    local best, bestD, bestPoint
    local limit = radius * Geo.scale()
    if not origin then origin, dir = Geo.ray(nx, ny) end
    local spread = limit * 2.0 * v.tan / v.h
    local f = paths.bay
    if paths.view ~= v then
        paths.view, paths.origin = v, Geo.toLocal(f, origin)
    end
    local o = paths.origin
    local dx, dy, dz = Geo.dot(dir, f.right), Geo.dot(dir, f.forward), Geo.dot(dir, f.up)
    local left, right, low, high = window(o, dx, dy, dz, paths, spread)
    for i = only or 1, only or #paths do
        local path = paths[i]
        local flat = path.flat
        if flat and flat[1] then
            if path.minX > right or path.maxX < left or path.minZ > high or path.maxZ < low then goto continue end
            for j = 2, #flat do
                local a, b = flat[j - 1], flat[j]
                local ax, bx, az, bz = a.x, b.x, a.z, b.z
                if (ax >= left or bx >= left) and (ax <= right or bx <= right) and (az >= low or bz >= low) and (az <= high or bz <= high) then
                    local x1, y1 = Geo.placedPoint(path, j - 1)
                    local x2, y2 = Geo.placedPoint(path, j)
                    if x1 and x2 then
                        local d, t = Geo.segmentPixels(nx, ny, x1, y1, x2, y2)
                        if d <= limit and (not bestD or d < bestD) then
                            best, bestD, bestPoint = i, d, path[j - 1] + (path[j] - path[j - 1]) * t
                        end
                    end
                end
            end
        end
        ::continue::
    end
    return best, bestD, bestPoint
end

function Pointer.screen(at)
    local sx, sy = Geo.project(at)
    if not sx then return nil end
    return { x = sx, y = sy }
end
