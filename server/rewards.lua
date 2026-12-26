Robbery = Robbery or {}
local FW = lib.framework

if type(FW) ~= 'table' or (tonumber(FW.version) or 0) < 2 then
    error('^1[cortex-atmrobbery] cortex-lib framework bridge v2+ is required. Update cortex-lib.^0')
end

function Robbery.hasTool(source, tool)
    local item = Config.Tools[tool]
    if item == false then return true end
    return FW.items.count(source, item) > 0
end

function Robbery.toolLabel(tool)
    local item = Config.Tools[tool]
    if not item then return '' end
    local def = FW.items.definition(item)
    if type(def) == 'table' and def.label then return def.label end
    return item
end

function Robbery.bundleValue(dyed)
    local value = Config.Reward.perBundle
    if dyed then value = math.floor(value * Config.Reward.dyedShare + 0.5) end
    return math.max(0, value)
end

function Robbery.payBundle(source, dyed)
    local amount = Robbery.bundleValue(dyed)
    if amount <= 0 then return true, 0 end
    local item = Config.Reward.item
    local inv = FW.inventory()
    if inv ~= 'ox' then
        if item == 'black_money' and FW.kind() == 'esx' then
            local ok, code = FW.money.add(source, 'black_money', amount, 'atm_robbery')
            if ok then return true, amount end
            return false, 'carry', code == 'unknown'
        end
        if item == 'money' or item == 'cash' or (item == 'black_money' and FW.kind() == 'qb' and not FW.items.definition('black_money')) then
            local ok, code = FW.money.add(source, 'cash', amount, 'atm_robbery')
            if ok then return true, amount end
            return false, 'carry', code == 'unknown'
        end
    end
    if not FW.items.canCarry(source, item, amount) then return false, 'carry' end
    local added, code = FW.items.add(source, item, amount)
    if not added then return false, 'carry', code == 'unknown' end
    return true, amount
end
