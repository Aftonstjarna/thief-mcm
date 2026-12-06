-- Mod Configuration Menu (MCM) Persistence Store & Startup Hook
-- Loaded by base.kpf:menu/main.rml on Main Menu startup (and by mcm.rml).
-- Stores user-modified Dark Engine config overrides in the archived KEX cvar
-- g_region (saved to cfgs/kexengine.cfg by thief.save_config()) and re-applies
-- them once per boot so changes persist across game restarts.

mcm_store = mcm_store or {
    CVAR_NAME = "g_region",
    PREFIX = "MCM1|",
    MAX_LEN = 960,
    overrides = {},
    loaded = false,
    boot_applied = false
}

function mcm_store.is_valid_var(name)
    return type(name) == "string" and string.match(name, "^[A-Za-z0-9_]+$") ~= nil
end

function mcm_store.is_valid_val(val)
    if val == nil then
        return false
    end
    local s = tostring(val)
    return #s > 0 and string.match(s, "^[^%s\"';|\r\n]+$") ~= nil
end

function mcm_store.parse(raw)
    local out = {}
    if type(raw) ~= "string" then
        return out
    end
    local plen = #mcm_store.PREFIX
    if string.sub(raw, 1, plen) ~= mcm_store.PREFIX then
        return out
    end
    local body = string.sub(raw, plen + 1)
    for tok in string.gmatch(body, "[^;]+") do
        if string.sub(tok, 1, 1) == "~" then
            local k = string.sub(tok, 2)
            if mcm_store.is_valid_var(k) then
                out[k] = false
            end
        else
            local k, v = string.match(tok, "^([A-Za-z0-9_]+)=(.+)$")
            if k and mcm_store.is_valid_var(k) and mcm_store.is_valid_val(v) then
                out[k] = v
            end
        end
    end
    return out
end

function mcm_store.serialize(tbl)
    local keys = {}
    for k, v in pairs(tbl or {}) do
        if mcm_store.is_valid_var(k) and (v == false or mcm_store.is_valid_val(v)) then
            table.insert(keys, k)
        end
    end
    if #keys == 0 then
        return ""
    end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
        local v = tbl[k]
        if v == false then
            table.insert(parts, "~" .. k)
        else
            table.insert(parts, k .. "=" .. tostring(v))
        end
    end
    return mcm_store.PREFIX .. table.concat(parts, ";")
end

function mcm_store.load()
    local raw = ""
    if kex and kex.cvar_get then
        local v = kex.cvar_get(mcm_store.CVAR_NAME)
        if type(v) == "string" then
            raw = v
        end
    end
    mcm_store.overrides = mcm_store.parse(raw)
    mcm_store.loaded = true
    return mcm_store.overrides
end

function mcm_store.apply_all()
    if not mcm_store.loaded then
        mcm_store.load()
    end
    if not (kex and kex.execute) then
        return
    end
    local keys = {}
    for k, _ in pairs(mcm_store.overrides) do
        if mcm_store.is_valid_var(k) then
            table.insert(keys, k)
        end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local val = mcm_store.overrides[k]
        if val == false then
            kex.execute("unset " .. k)
        else
            kex.execute("set " .. k .. " " .. tostring(val))
        end
    end
end

function mcm_store.boot_apply()
    if mcm_store.boot_applied then
        return
    end
    mcm_store.boot_applied = true
    mcm_store.apply_all()
end

function mcm_store.flush()
    if not (kex and kex.cvar_set) then
        return false, "cvar_set unavailable"
    end
    local serialized = mcm_store.serialize(mcm_store.overrides)
    if #serialized > mcm_store.MAX_LEN then
        return false, "Too many saved overrides (limit reached)"
    end
    local cur = ""
    if kex.cvar_get then
        local v = kex.cvar_get(mcm_store.CVAR_NAME)
        if type(v) == "string" then
            cur = v
        end
    end
    if serialized ~= "" or string.sub(cur, 1, #mcm_store.PREFIX) == mcm_store.PREFIX then
        kex.cvar_set(mcm_store.CVAR_NAME, serialized)
    end
    return true
end

function mcm_store.set(var, val)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    if not mcm_store.is_valid_var(var) or not mcm_store.is_valid_val(val) then
        return false, "Invalid setting key or value"
    end
    local prev = mcm_store.overrides[var]
    mcm_store.overrides[var] = tostring(val)
    local ok, err = mcm_store.flush()
    if not ok then
        mcm_store.overrides[var] = prev
        return false, err
    end
    return true
end

function mcm_store.unset(var)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    if not mcm_store.is_valid_var(var) then
        return false, "Invalid setting key"
    end
    local prev = mcm_store.overrides[var]
    mcm_store.overrides[var] = false
    local ok, err = mcm_store.flush()
    if not ok then
        mcm_store.overrides[var] = prev
        return false, err
    end
    return true
end

function mcm_store.clear_vars(var_list)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    for _, v in ipairs(var_list or {}) do
        mcm_store.overrides[v] = nil
    end
    return mcm_store.flush()
end

if kex and kex.cvar_get and kex.execute then
    mcm_store.boot_apply()
end
