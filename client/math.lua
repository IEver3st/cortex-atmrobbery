Geo.view = nil

local dotProduct = dot or Geo.dot
local lens = { fov = nil, tan = 1.0 }

function Geo.setView(pos, target, fov)
    local d = target - pos
    local flat = math.sqrt(d.x * d.x + d.y * d.y)
    local yaw = math.deg(math.atan(-d.x, d.y))
    local pitch = math.deg(math.atan(d.z, flat))
    local forward = Geo.norm(d)
    local rx, ry = 0.0, 1.0
    if flat > 1e-6 then rx, ry = d.y / flat, -d.x / flat end
    local right = vector3(rx, ry, 0.0)
    local up = vector3(ry * forward.z, -rx * forward.z, rx * forward.y - ry * forward.x)
    if fov ~= lens.fov then lens.fov, lens.tan = fov, math.tan(math.rad(fov) * 0.5) end
    local screen = Geo.screen
    if not screen then
        local sw, sh = GetActiveScreenResolution()
        screen = { w = sw, h = sh }
        Geo.screen = screen
    end
    local w, h = screen.w, screen.h
    Geo.view = {
        pos = pos, target = target, fov = fov, pitch = pitch, yaw = yaw,
        forward = forward, right = right, up = up,
        tan = lens.tan, aspect = w / math.max(1, h), w = w, h = h,
    }
    return Geo.view
end

function Geo.project(p)
    local v = Geo.view
    if not v then return nil end
    local d = p - v.pos
    local f, r, u = v.forward, v.right, v.up
    local depth = dotProduct(d, f)
    if depth < 0.02 then return nil end
    local half = 0.5 / (depth * v.tan)
    return 0.5 + dotProduct(d, r) * half / v.aspect, 0.5 - dotProduct(d, u) * half, depth
end

function Geo.placed(item)
    local v = Geo.view
    if item.view ~= v then
        item.view = v
        item.sx, item.sy = Geo.project(item.at)
    end
    return item.sx, item.sy
end

function Geo.placedPoint(path, i)
    local v = Geo.view
    local views = path.views
    if not views then
        views = {}
        path.views, path.xs, path.ys = views, {}, {}
    end
    if views[i] ~= v then
        local sx, sy = Geo.project(path[i])
        views[i], path.xs[i], path.ys[i] = v, sx or false, sy or false
    end
    return path.xs[i], path.ys[i]
end

function Geo.ray(sx, sy)
    local v = Geo.view
    if not v then return nil end
    local x = (sx - 0.5) * 2.0 * v.tan * v.aspect
    local y = (0.5 - sy) * 2.0 * v.tan
    return v.pos, Geo.norm(v.forward + v.right * x + v.up * y)
end

function Geo.hitPlane(origin, dir, point, normal)
    local denom = Geo.dot(dir, normal)
    if math.abs(denom) < 1e-5 then return nil end
    local t = Geo.dot(point - origin, normal) / denom
    if t < 0 then return nil end
    return origin + dir * t
end

function Geo.pixels(ax, ay, bx, by)
    local v = Geo.view
    local w, h = v and v.w or 1920, v and v.h or 1080
    local dx, dy = (ax - bx) * w, (ay - by) * h
    return math.sqrt(dx * dx + dy * dy)
end

function Geo.segmentPixels(px, py, ax, ay, bx, by)
    local v = Geo.view
    local w, h = v and v.w or 1920, v and v.h or 1080
    px, py, ax, ay, bx, by = px * w, py * h, ax * w, ay * h, bx * w, by * h
    local vx, vy = bx - ax, by - ay
    local len = vx * vx + vy * vy
    local t = len > 0 and Geo.clamp(((px - ax) * vx + (py - ay) * vy) / len, 0.0, 1.0) or 0.0
    local cx, cy = ax + vx * t, ay + vy * t
    return math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2), t
end

function Geo.scale()
    local v = Geo.view
    return (v and v.h or 1080) / 1080
end
