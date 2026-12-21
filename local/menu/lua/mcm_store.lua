-- Mod Configuration Menu (MCM) Persistence Store & Startup Hook
-- Loaded by local/menu/main.rml (after any FM's lua/modscript.lua) and mcm.rml.
-- Uses a dedicated filename so Fan Mission modscript.lua overrides never shadow MCM.
-- Stores user-modified Dark Engine config overrides in the archived KEX cvar
-- g_region (saved to cfgs/kexengine.cfg by thief.save_config()) and re-applies
-- them once per boot so changes persist across game restarts.

mcm_store = mcm_store or {
    CVAR_NAME = "g_region",
    PREFIX = "MCM1|",
    MAX_LEN = 960,
    overrides = {},
    loaded = false,
    boot_applied = false,
    fm_boot_applied = false,
    NON_CFG_VARS = {
        mcm_default_fm = true,
        mcm_last_fm = true,
        mcm_show_cfg_details = true
    }
}
mcm_store.fm_boot_applied = (mcm_store.fm_boot_applied == true)
if mcm_store.vmm_standalone then
    mcm_store.vmm_standalone = nil
    mcm_store.loaded = false
    mcm_store.boot_applied = (mcm_store.boot_applied == true)
end
mcm_store.NON_CFG_VARS = mcm_store.NON_CFG_VARS or {}
mcm_store.NON_CFG_VARS.mcm_default_fm = true
mcm_store.NON_CFG_VARS.mcm_last_fm = true
mcm_store.NON_CFG_VARS.mcm_show_cfg_details = true
mcm_store.NON_CFG_VARS["vmm_profiles_v1"] = true
mcm_store.pre_campaign_hooks = mcm_store.pre_campaign_hooks or {}
mcm_store.post_campaign_hooks = mcm_store.post_campaign_hooks or {}

function mcm_store.encode_token(str)
    local s = tostring(str or "")
    s = string.gsub(s, "%%", "%%25")
    s = string.gsub(s, '[%s"\';|\r\n]', function(ch)
        return string.format("%%%02X", string.byte(ch))
    end)
    return s
end

function mcm_store.decode_token(str)
    if type(str) ~= "string" then
        return nil
    end
    return (string.gsub(str, "%%([0-9A-Fa-f][0-9A-Fa-f])", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

local function read_token_var(var)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    local raw = mcm_store.overrides[var]
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    local decoded = mcm_store.decode_token(raw)
    if decoded == nil or decoded == "" then
        return nil
    end
    return decoded
end

local function write_token_var(var, name)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    if name == nil or name == "" then
        mcm_store.overrides[var] = nil
        return mcm_store.flush()
    end
    local encoded = mcm_store.encode_token(tostring(name))
    return mcm_store.set(var, encoded)
end

function mcm_store.get_default_fm()
    return read_token_var("mcm_default_fm")
end

function mcm_store.set_default_fm(name)
    return write_token_var("mcm_default_fm", name)
end

function mcm_store.get_last_fm()
    return read_token_var("mcm_last_fm")
end

function mcm_store.set_last_fm(name)
    return write_token_var("mcm_last_fm", name)
end

function mcm_store.get_show_cfg_details()
    if not mcm_store.loaded then
        mcm_store.load()
    end
    return mcm_store.overrides["mcm_show_cfg_details"] == "1"
end

function mcm_store.set_show_cfg_details(enabled)
    if not mcm_store.loaded then
        mcm_store.load()
    end
    if enabled then
        return mcm_store.set("mcm_show_cfg_details", "1")
    end
    mcm_store.overrides["mcm_show_cfg_details"] = nil
    return mcm_store.flush()
end

function mcm_store.is_valid_var(name)
    return type(name) == "string" and string.match(name, "^[A-Za-z0-9_]+$") ~= nil
end

function mcm_store.is_non_cfg_var(name)
    if type(name) ~= "string" then
        return false
    end
    if mcm_store.NON_CFG_VARS and mcm_store.NON_CFG_VARS[name] then
        return true
    end
    return string.sub(name, 1, 4) == "vmm_"
end

function mcm_store.register_non_cfg_var(name)
    if not mcm_store.is_valid_var(name) then
        return false
    end
    mcm_store.NON_CFG_VARS = mcm_store.NON_CFG_VARS or {}
    mcm_store.NON_CFG_VARS[name] = true
    return true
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
    mcm_store.overrides["mcm_show_modpath_status"] = nil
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
        if not mcm_store.is_non_cfg_var(k) then
            local val = mcm_store.overrides[k]
            if val == false then
                kex.execute("unset " .. k)
            else
                kex.execute("set " .. k .. " " .. tostring(val))
            end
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

function mcm_store.with_probe_host(doc, fn)
    if doc == nil or not (rmlui and rmlui.contexts and rmlui.contexts.main) then
        return false
    end
    local host = doc.GetElementById and doc:GetElementById("mcm_probe_host") or nil
    local temp_host = false
    local temp_parent = nil
    if host == nil and doc.CreateElement ~= nil then
        local ok_cr, created = pcall(function()
            return doc:CreateElement("div")
        end)
        if ok_cr and created ~= nil then
            temp_parent = (doc.QuerySelector and doc:QuerySelector("body")) or doc.document_element or doc
            if temp_parent ~= nil and temp_parent.AppendChild ~= nil then
                local ok_ap, attached = pcall(function()
                    return temp_parent:AppendChild(created)
                end)
                if ok_ap and attached ~= nil then
                    host = attached
                    temp_host = true
                    if host.SetAttribute ~= nil then
                        pcall(function() host:SetAttribute("style", "display: none;") end)
                    end
                end
            end
        end
    end
    if host == nil then
        return false
    end

    local ok = pcall(fn, host)
    pcall(function() host.inner_rml = "" end)
    if temp_host and temp_parent ~= nil and temp_parent.RemoveChild ~= nil then
        pcall(function() temp_parent:RemoveChild(host) end)
    end
    return ok
end

function mcm_store.is_workshop_fm(name)
    return type(name) == "string" and string.sub(string.lower(name), 1, 9) == "workshop:"
end

function mcm_store.probe_campaigns(doc)
    if doc == nil or not (thief and thief.build_campaign_list) then
        return {}, nil
    end
    pcall(thief.build_campaign_list)

    local list = {}
    local active_name = nil
    local seen = {}
    mcm_store.with_probe_host(doc, function(host)
        host.inner_rml = '<div data-model="campaigns"><span class="mcm_fm_probe" data-for="available_campaigns" data-attr-fmname="it.name" data-attr-display="it.displayName" data-class-selected="it.name == selected_campaign.name"></span></div>'
        rmlui.contexts.main:Update()
        local spans = host:GetElementsByTagName("span")
        for _, ele in ipairs(spans or {}) do
            local fmname = ele.attributes and ele.attributes.fmname
            if type(fmname) == "string" and fmname ~= "" then
                local display = ele.attributes and ele.attributes.display
                if type(display) ~= "string" or display == "" then
                    display = fmname
                end
                local selected = (ele.IsClassSet ~= nil and ele:IsClassSet("selected") == true)
                if selected then
                    active_name = fmname
                end
                if not seen[fmname] then
                    seen[fmname] = true
                    table.insert(list, {
                        name = fmname,
                        display = display,
                        selected = selected
                    })
                end
            end
        end
    end)
    return list, active_name
end

function mcm_store.probe_cfg_fm(doc, list)
    if doc == nil or not (kex and kex.execute) or not (rmlui and rmlui.contexts and rmlui.contexts.main) then
        return false, nil
    end

    kex.execute("unset _mcm_fm_sw")
    kex.execute("unset _mcm_fm_sb")
    kex.execute("ifdef bob_factor set _mcm_fm_sw 1")
    kex.execute("ifdef bob_factor eval bob_factor set _mcm_fm_sb %s")

    local probed_val = nil
    mcm_store.with_probe_host(doc, function(host)
        kex.execute("set bob_factor 0")
        if list == nil then
            kex.execute("ifdef fm set bob_factor 1")
        else
            kex.execute("ifdef fm set bob_factor -1")
            kex.execute("ifdef fm eval fm set _mcm_fm_%s 1")
            for idx, c in ipairs(list) do
                if type(c.name) == "string" and c.name ~= "" then
                    local candidates = { c.name }
                    local stem = string.gsub(c.name, "%.[Kk][Pp][Ff]$", "")
                    if stem == c.name then
                        stem = string.gsub(c.name, "%.[Zz][Ii][Pp]$", "")
                    end
                    if stem ~= c.name and stem ~= "" then
                        table.insert(candidates, stem)
                    end
                    for _, cand in ipairs(candidates) do
                        if #cand <= 54 and not string.find(cand, "%s") then
                            kex.execute("ifdef _mcm_fm_" .. cand .. " set bob_factor " .. tostring(idx))
                        end
                    end
                end
            end
            kex.execute("ifdef fm eval fm unset _mcm_fm_%s")
        end

        host.inner_rml = '<div data-model="thief_options"><span id="mcm_fm_p" data-attr-v="bob_factor"></span></div>'
        rmlui.contexts.main:Update()
        local p = (doc.GetElementById and doc:GetElementById("mcm_fm_p")) or (host:GetElementsByTagName("span") or {})[1]
        if p ~= nil and p.attributes ~= nil then
            local num = tonumber(p.attributes.v)
            if num ~= nil then
                probed_val = math.floor(num + 0.5)
            end
        end
    end)

    kex.execute("unset bob_factor")
    kex.execute("ifdef _mcm_fm_sw eval _mcm_fm_sb set bob_factor %s")
    kex.execute("unset _mcm_fm_sw")
    kex.execute("unset _mcm_fm_sb")

    if probed_val == nil or probed_val == 0 then
        return false, nil
    end
    if list ~= nil and probed_val >= 1 and list[probed_val] ~= nil then
        return true, list[probed_val]
    end
    return true, nil
end

local BASE_MISSION_MAP = "1 2 3 4 5 15 6 7 16 9 17 10 11 12 13 14 18"

function mcm_store.clear_fm_mission_cfg()
    if not (kex and kex.execute) then
        return
    end
    kex.execute("unset starting_mission")
    kex.execute("unset starting_mission_id")
    kex.execute("set mission_map " .. BASE_MISSION_MAP)
end

local function register_campaign_hook(list, id, fn)
    if type(id) ~= "string" or id == "" or type(fn) ~= "function" then
        return false
    end
    for _, entry in ipairs(list) do
        if entry.id == id then
            entry.fn = fn
            return true
        end
    end
    table.insert(list, { id = id, fn = fn })
    return true
end

local function run_campaign_hooks(list, label, doc, fmname, source)
    for _, entry in ipairs(list or {}) do
        if type(entry.fn) == "function" then
            local ok, err = pcall(entry.fn, doc, fmname, source)
            if not ok then
                pcall(print, "[MCM] " .. label .. " hook '" .. tostring(entry.id) .. "' failed: " .. tostring(err))
            end
        end
    end
end

function mcm_store.register_pre_campaign_hook(id, fn)
    return register_campaign_hook(mcm_store.pre_campaign_hooks, id, fn)
end

function mcm_store.register_post_campaign_hook(id, fn)
    return register_campaign_hook(mcm_store.post_campaign_hooks, id, fn)
end

function mcm_store.run_pre_campaign_hooks(doc, fmname, source)
    run_campaign_hooks(mcm_store.pre_campaign_hooks, "pre-campaign", doc, fmname, source)
end

function mcm_store.run_post_campaign_hooks(doc, fmname, source)
    run_campaign_hooks(mcm_store.post_campaign_hooks, "post-campaign", doc, fmname, source)
end

local function switch_campaign_on_boot(doc, campaign_name)
    pcall(function()
        thief.select_campaign(campaign_name)
        mcm_store.run_pre_campaign_hooks(doc, campaign_name, "boot")
        mcm_store.clear_fm_mission_cfg()
        thief.load_campaign()
        mcm_store.run_post_campaign_hooks(doc, campaign_name, "boot")
        if kex and kex.cvar_get and kex.execute and not (thief and thief._mcm_load_campaign_wrapped) then
            mcm_store.boot_applied = false
            mcm_store.boot_apply()
        end
        if kex and kex.reload_all_documents then
            kex.reload_all_documents()
        end
    end)
end

function mcm_store.on_campaign_loaded(fmname)
    if type(fmname) == "string" and fmname ~= "" then
        mcm_store.set_last_fm(fmname)
        pcall(print, "[MCM] Saved Last Played FM: " .. fmname)
    end
    if kex and kex.cvar_get and kex.execute and not (thief and thief._mcm_load_campaign_wrapped) then
        mcm_store.boot_applied = false
        mcm_store.boot_apply()
    end
    if thief and thief.save_config then
        pcall(thief.save_config)
    end
end

function mcm_store.apply_default_fm_on_boot(doc)
    if mcm_store.fm_boot_applied then
        return
    end
    mcm_store.fm_boot_applied = true

    if not (thief and thief.select_campaign and thief.load_campaign) then
        return
    end

    local default_fm = mcm_store.get_default_fm()
    local last_fm = mcm_store.get_last_fm()
    local desired = default_fm or last_fm
    local mode_label = default_fm and "Default Startup FM" or "Last Played FM"

    if desired == nil or desired == "" then
        local fm_set = mcm_store.probe_cfg_fm(doc, nil)
        if not fm_set then
            return
        end
        local list = mcm_store.probe_campaigns(doc)
        local _, cfg_fm = mcm_store.probe_cfg_fm(doc, list)
        if cfg_fm ~= nil and mcm_store.is_workshop_fm(cfg_fm.name) then
            pcall(print, "[MCM] Last Played Workshop FM: mounting " .. cfg_fm.name)
            switch_campaign_on_boot(doc, cfg_fm.name)
        end
        return
    end

    local list, active = mcm_store.probe_campaigns(doc)
    local matched = nil
    for _, c in ipairs(list) do
        if c.name == desired then
            matched = c
            break
        end
    end
    if matched == nil then
        local t_lower = string.lower(desired)
        for _, c in ipairs(list) do
            if string.lower(c.name) == t_lower then
                matched = c
                break
            end
        end
    end
    if matched == nil then
        pcall(print, "[MCM] " .. mode_label .. ": '" .. tostring(desired) .. "' not found")
        return
    end

    if not mcm_store.is_workshop_fm(matched.name) then
        local fm_set, cfg_fm = mcm_store.probe_cfg_fm(doc, list)
        local is_base_match = (not fm_set) and (active ~= nil and string.lower(active) == string.lower(matched.name))
        local is_local_fm_match = (cfg_fm ~= nil and string.lower(cfg_fm.name) == string.lower(matched.name))
        if is_base_match or is_local_fm_match then
            return
        end
    end

    pcall(print, "[MCM] " .. mode_label .. ": loading " .. matched.name)
    switch_campaign_on_boot(doc, matched.name)
end

if kex and kex.cvar_get and kex.execute then
    mcm_store.boot_apply()
end

if thief ~= nil and type(thief.load_campaign) == "function" and not thief._mcm_load_campaign_wrapped then
    local orig_load_campaign = thief.load_campaign
    thief._mcm_load_campaign_wrapped = true
    thief.load_campaign = function(...)
        local res = { orig_load_campaign(...) }
        if kex and kex.cvar_get and kex.execute then
            mcm_store.boot_applied = true
            pcall(mcm_store.apply_all)
        end
        return (table.unpack or unpack)(res)
    end
end

if main ~= nil and type(main.on_show) == "function" and not main._mcm_fm_wrapped then
    local orig_on_show = main.on_show
    main._mcm_fm_wrapped = true
    main.on_show = function(doc)
        orig_on_show(doc)
        mcm_store.apply_default_fm_on_boot(doc)
    end
end
