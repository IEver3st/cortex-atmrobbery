Nui = { ready = false, focused = false }

local queue = {}
local last = {}
local DEDUPE = { hover = true, gauge = true, tools = true, stage = true, strikes = true, notebook = true }

local function rounded(v)
    if type(v) == 'number' then return math.floor(v * 1000 + 0.5) / 1000 end
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = rounded(x) end
    return out
end

local function matches(sent, v)
    if type(v) == 'number' then return type(sent) == 'number' and math.floor(v * 1000 + 0.5) / 1000 == sent end
    if type(v) ~= 'table' then return sent == v end
    if type(sent) ~= 'table' then return false end
    for k, x in pairs(v) do
        if not matches(sent[k], x) then return false end
    end
    for k in pairs(sent) do
        if v[k] == nil then return false end
    end
    return true
end

local RING = '{"x":%.3f,"y":%.3f,"kind":"%s","hot":%s,"taken":%s}'

local function rings(list)
    local out = {}
    for i = 1, #list do
        local t = list[i]
        out[i] = RING:format(t.x, t.y, t.kind, t.hot and 'true' or 'false', t.taken and 'true' or 'false')
    end
    local text = '{"type":"targets","list":[' .. table.concat(out, ',') .. ']}'
    if last.targets == text then return end
    last.targets = text
    SendNuiMessage(text)
end

local LEVER = '{"type":"gauge","gauge":{"kind":"lever","x":%.3f,"y":%.3f,"value":%.3f,"low":%.3f,"high":%.3f,"slip":%.3f,"hold":%.3f}}'

function Nui.lever(x, y, value, low, high, slip, hold)
    if not Nui.ready then return end
    local text = LEVER:format(x, y, value, low, high, slip, hold)
    if last.gauge == text then return end
    last.gauge = text
    SendNuiMessage(text)
end

function Nui.send(msg)
    if msg.type == 'targets' and Nui.ready then return rings(msg.list) end
    if DEDUPE[msg.type] then
        if matches(last[msg.type], msg) then return end
        msg = rounded(msg)
        last[msg.type] = msg
    end
    if not Nui.ready then
        if msg.type ~= 'sound' and msg.type ~= 'alarm' and #queue < 64 then queue[#queue + 1] = msg end
        return
    end
    SendNUIMessage(msg)
end

function Nui.reset()
    last = {}
end

function Nui.focus(on)
    if Nui.focused == on then return end
    Nui.focused = on
    SetNuiFocus(on, on)
    SetNuiFocusKeepInput(false)
end

RegisterNUICallback('ready', function(_, cb)
    cb({ ok = true })
    Nui.ready = true
    SendNUIMessage({ type = 'locale', strings = LocaleGroup('hud.'), colours = CxAtmRob.Wiring.hex })
    for _, msg in ipairs(queue) do SendNUIMessage(msg) end
    queue = {}
end)

RegisterNUICallback('input', function(data, cb)
    cb({ ok = true })
    if type(data) ~= 'table' then return end
    if Session and Session.input then Session.input(data) end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= Rob.resource then return end
    pcall(SetNuiFocus, false, false)
end)
