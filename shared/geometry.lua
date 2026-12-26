Geo = {}

function Geo.v3(t)
    if not t then return nil end
    return vector3((t.x or 0) + 0.0, (t.y or 0) + 0.0, (t.z or 0) + 0.0)
end

function Geo.dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

function Geo.cross(a, b)
    return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

function Geo.norm(v)
    local l = #v
    if l < 1e-6 then return vector3(0.0, 1.0, 0.0) end
    return v / l
end

function Geo.clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function Geo.lerp(a, b, t) return a + (b - a) * t end

function Geo.ease(t)
    t = Geo.clamp(t, 0.0, 1.0)
    return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2
end

local function rotationAxes(rot)
    local p, r, y = math.rad(rot.x), math.rad(rot.y), math.rad(rot.z)
    local cp, sp, cr, sr, cy, sy = math.cos(p), math.sin(p), math.cos(r), math.sin(r), math.cos(y), math.sin(y)
    local right = vector3(cr * cy - sr * sp * sy, cr * sy + sr * sp * cy, -sr * cp)
    local forward = vector3(-cp * sy, cp * cy, sp)
    local up = vector3(sr * cy + cr * sp * sy, sr * sy - cr * sp * cy, cr * cp)
    return right, forward, up
end

function Geo.frame(coords, rot, origin)
    local right, forward, up = rotationAxes(rot)
    local base = Geo.v3(coords)
    local o = origin or vector3(0.0, 0.0, 0.0)
    local at = base + right * o.x + forward * o.y + up * o.z
    return { at = at, right = right, forward = forward, up = up, rot = Geo.v3(rot), base = base, origin = o }
end

function Geo.toWorld(f, x, y, z)
    return f.at + f.right * x + f.forward * y + f.up * z
end

function Geo.toLocal(f, p)
    local d = p - f.at
    return vector3(Geo.dot(d, f.right), Geo.dot(d, f.forward), Geo.dot(d, f.up))
end

function Geo.dirToWorld(f, x, y, z)
    return f.right * x + f.forward * y + f.up * z
end

