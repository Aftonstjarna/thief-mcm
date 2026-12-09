-- Mod Configuration Menu (MCM) Controller
-- Reads/writes cam_user.cfg variables via HK_ALL config commands and RmlUi's
-- built-in thief_options config bindings, and edits user.bnd keybinds via
-- native <shock2_bind> widgets.

mcm = {
    active_mod_idx = 1,
    visible_mods = {},
    enabled_mods = nil,
    probed_mods = {},
    rendered_sig = nil,
    SKIP_PROBE_MODS = {
        ["t1fixed"] = true,
        ["thiefee"] = true,
        ["t1rsfx"] = true,
        ["thief-mcm"] = true,
        ["ae-mcm"] = true
    },
    MOD_PATH_LIMIT = 255,
    MOD_PATH_WARN_CHARS = 215,
    MOD_PATH_CRIT_CHARS = 240,
    STOCK_HIDDEN_MODS = {
        { slug = "t1rsfx", key = "t1rsfx", flag = "t1rsfx_enabled", raw = "kpf:/mods/t1rsfx" },
        { slug = "thiefee", key = "thiefee", flag = "thiefee_enabled", raw = "kpf:/mods/thiefee" },
        { slug = "t1fixed", key = "t1fixed", flag = nil, raw = "kpf:/mods/t1fixed" }
    },
    mod_path_status = nil,
    vars = {},
    var_index = {},
    values = {},
    var_rows = {},
    section_headers = {},
    subtitles = {},
    search_queries = {},
    search_index = {},
    capture_attached = false,
    dirty = false,
    syncing = false,
    pending_confirm = nil,
    PROBE_SLOTS = {
        "bob_factor",
        "fov",
        "inv_item_timeout"
    }
}

function mcm.normalize_mod_slug(raw_name)
    if type(raw_name) ~= "string" or raw_name == "" then
        return nil, false, false
    end
    local s = raw_name
    local disabled_prefix = false
    if string.sub(s, 1, 1) == "*" then
        disabled_prefix = true
        s = string.sub(s, 2)
    end
    local is_kpf = false
    local lower = string.lower(s)
    if string.sub(lower, 1, 10) == "kpf:/mods/" then
        is_kpf = true
        s = string.sub(s, 11)
    elseif string.sub(lower, 1, 5) == "mods/" then
        is_kpf = true
        s = string.sub(s, 6)
    end
    lower = string.lower(s)
    if string.sub(lower, -4) == ".kpf" or string.sub(lower, -4) == ".zip" then
        is_kpf = true
        s = string.sub(s, 1, -5)
    end
    if s == "" or not string.match(s, "^[A-Za-z0-9_%-]+$") then
        return nil, false, false
    end
    return s, disabled_prefix, is_kpf
end

local function format_mod_name_list(items, fmt_fn)
    local parts = {}
    local limit = math.min(#items, 2)
    for i = 1, limit do
        table.insert(parts, fmt_fn(items[i]))
    end
    local out = table.concat(parts, ", ")
    if #items > 2 then
        out = out .. string.format(" (+%d more)", #items - 2)
    end
    return out
end

function mcm.is_truncated_mod_fragment(raw, display)
    if type(raw) ~= "string" or raw == "" then
        return true
    end
    local s = (string.sub(raw, 1, 1) == "*") and string.sub(raw, 2) or raw
    if s == "" then
        return true
    end
    local lower = string.lower(s)
    if #lower <= 10 and string.sub("kpf:/mods/", 1, #lower) == lower then
        return true
    end
    if string.sub(lower, 1, 4) == "kpf:" and string.sub(lower, 1, 10) ~= "kpf:/mods/" then
        return true
    end
    if #lower <= 9 and string.sub("workshop:", 1, #lower) == lower then
        return true
    end
    if string.sub(lower, 1, 9) == "workshop:" and not string.match(lower, "^workshop:%d+$") then
        return true
    end
    if lower == "./mods/" or display == "" then
        return true
    end
    return false
end

function mcm.analyze_mod_path(installed_raw, available_raw, stock_state)
    stock_state = stock_state or {}
    installed_raw = installed_raw or {}
    available_raw = available_raw or {}

    local present_stock = {}
    for _, entry in ipairs(installed_raw) do
        local raw = type(entry) == "table" and entry.raw or ""
        local slug = mcm.normalize_mod_slug(raw)
        if slug ~= nil then
            present_stock[string.lower(slug)] = true
        end
    end

    local entry_lens = {}
    for _, stock in ipairs(mcm.STOCK_HIDDEN_MODS) do
        if not present_stock[stock.slug] then
            local enabled = (stock.flag == nil) or (stock_state[stock.flag] ~= false)
            table.insert(entry_lens, #stock.raw + (enabled and 0 or 1))
        end
    end

    local disabled_count = 0
    for _, entry in ipairs(installed_raw) do
        local raw = type(entry) == "table" and entry.raw or ""
        if raw ~= "" then
            local has_star = (string.sub(raw, 1, 1) == "*")
            local is_disabled = (entry.enabled == false) or has_star
            if is_disabled then
                disabled_count = disabled_count + 1
            end
            table.insert(entry_lens, #raw + ((is_disabled and not has_star) and 1 or 0))
        end
    end

    local used_chars = (#entry_lens > 1) and (#entry_lens - 1) or 0
    for _, len in ipairs(entry_lens) do
        used_chars = used_chars + len
    end
    local remaining_chars = math.max(0, mcm.MOD_PATH_LIMIT - used_chars)

    local avail_list = {}
    for _, a in ipairs(available_raw) do
        local araw = type(a) == "table" and (a.raw or a.name) or ""
        if araw ~= "" then
            local astripped = (string.sub(araw, 1, 1) == "*") and string.sub(araw, 2) or araw
            local alower = string.lower(astripped)
            if alower ~= "" then
                local aslug = mcm.normalize_mod_slug(astripped)
                table.insert(avail_list, {
                    raw = araw,
                    lower = alower,
                    slug = aslug,
                    display = a.display
                })
            end
        end
    end

    local function find_prefix_match(stripped_lower)
        if #stripped_lower < 4 then
            return nil
        end
        for _, avail in ipairs(avail_list) do
            if #stripped_lower < #avail.lower and string.sub(avail.lower, 1, #stripped_lower) == stripped_lower then
                return avail.slug or avail.display or avail.raw
            end
        end
        return nil
    end

    local truncated = {}
    local missing_modinfo = {}
    local total_entries = #installed_raw
    for idx, entry in ipairs(installed_raw) do
        local raw = type(entry) == "table" and entry.raw or ""
        if raw ~= "" then
            local stripped = (string.sub(raw, 1, 1) == "*") and string.sub(raw, 2) or raw
            local stripped_lower = string.lower(stripped)
            local is_malformed = mcm.is_truncated_mod_fragment(raw, entry.display)
            local missing_info = (entry.has_modinfo == false)
            local prefix_match = (is_malformed or missing_info) and find_prefix_match(stripped_lower) or nil
            local is_tail_cutoff = missing_info and (idx == total_entries) and (used_chars >= mcm.MOD_PATH_CRIT_CHARS)

            if is_malformed or prefix_match ~= nil or is_tail_cutoff then
                table.insert(truncated, {
                    raw = raw,
                    likely = prefix_match
                })
            elseif missing_info then
                table.insert(missing_modinfo, {
                    raw = raw
                })
            end
        end
    end

    local severity = "ok"
    local title = ""
    local detail = ""

    if #truncated > 0 then
        severity = "error"
        title = string.format("MOD_PATH TRUNCATED (%d/%d chars)", used_chars, mcm.MOD_PATH_LIMIT)
        local names = format_mod_name_list(truncated, function(it)
            if it.likely ~= nil then
                return it.raw .. " (cut off from " .. it.likely .. ")"
            end
            return it.raw
        end)
        detail = "Truncated entry: " .. names .. ". Shorten .kpf filenames, remove unused/disabled mods in Extras -> Mods, and clean broken entries from mod_path in cam_mod.ini & cam_user.cfg."
    elseif used_chars >= mcm.MOD_PATH_LIMIT then
        severity = "error"
        title = string.format("MOD_PATH LIMIT REACHED (%d/%d chars)", used_chars, mcm.MOD_PATH_LIMIT)
        if disabled_count > 0 then
            detail = string.format("Adding or disabling another mod will truncate mod names. Shorten .kpf filenames or remove some of the %d disabled mods in Extras -> Mods.", disabled_count)
        else
            detail = "Adding or disabling another mod will truncate mod names. Shorten .kpf filenames or remove unused mods in Extras -> Mods."
        end
    elseif used_chars >= mcm.MOD_PATH_CRIT_CHARS then
        severity = "error"
        title = string.format("MOD_PATH ALMOST FULL (%d/%d chars, %d left)", used_chars, mcm.MOD_PATH_LIMIT, remaining_chars)
        detail = "Enabling or disabling another mod will likely truncate mod_path. Shorten .kpf filenames or remove unused/disabled mods in Extras -> Mods."
    elseif used_chars >= mcm.MOD_PATH_WARN_CHARS then
        severity = "warn"
        title = string.format("MOD_PATH NEARING LIMIT (%d/%d chars, %d left)", used_chars, mcm.MOD_PATH_LIMIT, remaining_chars)
        detail = "Shorten .kpf filenames or remove disabled/unused mods in Extras -> Mods to stay under 255 chars."
    elseif #missing_modinfo > 0 then
        severity = "warn"
        title = string.format("UNRESOLVED MOD ENTRY (%d/%d chars)", used_chars, mcm.MOD_PATH_LIMIT)
        local names = format_mod_name_list(missing_modinfo, function(it)
            return it.raw
        end)
        detail = "Missing modinfo.json / possibly truncated: " .. names .. ". Check mods/ or clean mod_path in cam_mod.ini & cam_user.cfg."
    else
        title = string.format("MOD_PATH STATUS (%d/%d chars, %d left)", used_chars, mcm.MOD_PATH_LIMIT, remaining_chars)
        if disabled_count > 0 then
            detail = string.format("Within 255-char BuildModsList limit (%d disabled mod(s) still count toward mod_path). No truncated names detected.", disabled_count)
        else
            detail = "Within 255-char BuildModsList limit. No truncated mod names detected."
        end
    end

    return {
        severity = severity,
        used_chars = used_chars,
        limit = mcm.MOD_PATH_LIMIT,
        remaining_chars = remaining_chars,
        disabled_count = disabled_count,
        truncated = truncated,
        missing_modinfo = missing_modinfo,
        title = title,
        detail = detail
    }
end

function mcm.is_modpath_always_shown()
    if mcm_store and mcm_store.get_show_modpath_status then
        return mcm_store.get_show_modpath_status() == true
    end
    return false
end

function mcm.update_mod_path_banner(doc)
    if doc == nil then
        return
    end
    local banner = doc:GetElementById("mcm_modpath_banner")
    if banner == nil then
        return
    end
    local title_ele = doc:GetElementById("mcm_modpath_title")
    local detail_ele = doc:GetElementById("mcm_modpath_detail")
    local st = mcm.mod_path_status
    local should_show = (st ~= nil) and (
        st.severity == "warn"
        or st.severity == "error"
        or (st.severity == "ok" and mcm.is_modpath_always_shown())
    )
    if not should_show then
        banner:SetClass("mcm_hidden", true)
        banner:SetClass("severity_ok", false)
        banner:SetClass("severity_warn", false)
        banner:SetClass("severity_error", false)
        if title_ele ~= nil then
            title_ele.inner_rml = ""
        end
        if detail_ele ~= nil then
            detail_ele.inner_rml = ""
        end
        return
    end
    banner:SetClass("mcm_hidden", false)
    banner:SetClass("severity_ok", st.severity == "ok")
    banner:SetClass("severity_warn", st.severity == "warn")
    banner:SetClass("severity_error", st.severity == "error")
    if title_ele ~= nil then
        title_ele.inner_rml = mcm.escape_xml(st.title)
    end
    if detail_ele ~= nil then
        detail_ele.inner_rml = mcm.escape_xml(st.detail)
    end
end

function mcm.probe_installed_mods(doc)
    if doc == nil
        or not (shock2 and shock2.mods_enable)
        or not (rmlui and rmlui.contexts and rmlui.contexts.main) then
        return nil, {}, nil
    end
    pcall(shock2.mods_enable, "")

    local probe_host = doc:GetElementById("mcm_probe_host")
    if probe_host == nil then
        return nil, {}, nil
    end

    local enabled_map = {}
    local enabled_list = {}
    local installed_raw = {}
    local available_raw = {}
    local stock_state = {
        thiefee_enabled = true,
        t1rsfx_enabled = true
    }

    local ok = pcall(function()
        probe_host.inner_rml = '<div data-model="shock2_mods">'
            .. '<span class="mcm_mod_probe" data-for="installed_mods" data-attr-modname="it.name" data-attr-display="it.displayName" data-class-enabled="it.enabled"></span>'
            .. '<span class="mcm_avail_probe" data-for="available_mods" data-attr-modname="it.name" data-attr-display="it.displayName"></span>'
            .. '</div>'
            .. '<div data-model="thief_options">'
            .. '<span class="mcm_hd_probe" data-attr-thiefee="thiefee" data-attr-t1rsfx="t1rsfx"></span>'
            .. '</div>'
        rmlui.contexts.main:Update()
        local spans = probe_host:GetElementsByTagName("span")
        for _, ele in ipairs(spans or {}) do
            local attrs = ele.attributes or {}
            if ele.IsClassSet ~= nil and ele:IsClassSet("mcm_hd_probe") then
                if attrs.thiefee ~= nil then
                    local tv = string.lower(tostring(attrs.thiefee))
                    stock_state.thiefee_enabled = not (tv == "0" or tv == "false")
                end
                if attrs.t1rsfx ~= nil then
                    local rv = string.lower(tostring(attrs.t1rsfx))
                    stock_state.t1rsfx_enabled = not (rv == "0" or rv == "false")
                end
            elseif ele.IsClassSet ~= nil and ele:IsClassSet("mcm_avail_probe") then
                local raw = attrs.modname
                if type(raw) == "string" and raw ~= "" then
                    table.insert(available_raw, {
                        raw = raw,
                        display = attrs.display
                    })
                end
            else
                local raw = attrs.modname
                if type(raw) == "string" and raw ~= "" then
                    local is_enabled = (ele.IsClassSet ~= nil and ele:IsClassSet("enabled") == true)
                    local slug, disabled_prefix, is_kpf = mcm.normalize_mod_slug(raw)
                    table.insert(installed_raw, {
                        raw = raw,
                        display = attrs.display,
                        enabled = is_enabled and not disabled_prefix,
                        has_modinfo = nil
                    })
                    if slug ~= nil and is_enabled and not disabled_prefix then
                        local key = string.lower(slug)
                        if not enabled_map[key] then
                            enabled_map[key] = true
                            table.insert(enabled_list, {
                                slug = slug,
                                key = key,
                                is_kpf = is_kpf
                            })
                        end
                    end
                end
            end
        end
    end)

    probe_host.inner_rml = ""
    if not ok then
        return nil, {}, nil
    end

    if shock2 and type(shock2.mods_select) == "function" and #installed_raw > 0 then
        local prev_sel = ""
        if type(shock2.mods_get_selected) == "function" then
            local ok_prev, sel = pcall(shock2.mods_get_selected)
            if ok_prev and type(sel) == "string" then
                prev_sel = sel
            end
        end
        for _, entry in ipairs(installed_raw) do
            local ok_sel, has_info = pcall(shock2.mods_select, entry.raw)
            if ok_sel and type(has_info) == "boolean" then
                entry.has_modinfo = has_info
            end
        end
        if prev_sel ~= "" then
            pcall(shock2.mods_select, prev_sel)
        end
    end

    local status = mcm.analyze_mod_path(installed_raw, available_raw, stock_state)
    return enabled_map, enabled_list, status
end

function mcm.load_dynamic_addons(enabled_list)
    local ctx = rmlui and rmlui.contexts and rmlui.contexts.main or nil
    for _, entry in ipairs(enabled_list or {}) do
        if not mcm.SKIP_PROBE_MODS[entry.key] and not mcm.probed_mods[entry.key] then
            mcm.probed_mods[entry.key] = true
            mcm_registry._loading_mod = entry.key

            if entry.is_kpf and ctx ~= nil and ctx.LoadDocument ~= nil then
                local ok, addon_doc = pcall(function()
                    return ctx:LoadDocument("mods/" .. entry.slug .. "/mcm.rml")
                end)
                if ok and addon_doc ~= nil then
                    if ctx.UnloadDocument ~= nil then
                        pcall(function() ctx:UnloadDocument(addon_doc) end)
                    elseif addon_doc.Close ~= nil then
                        pcall(function() addon_doc:Close() end)
                    end
                end
            end

            local mod_req = "mcm_" .. entry.slug
            if package and package.loaded then
                package.loaded[mod_req] = nil
                if entry.key ~= entry.slug then
                    package.loaded["mcm_" .. entry.key] = nil
                end
            end
            pcall(require, mod_req)
            if entry.key ~= entry.slug then
                pcall(require, "mcm_" .. entry.key)
            end

            mcm_registry._loading_mod = nil
        end
    end
end

function mcm.is_mod_visible(mod_def, enabled_map)
    if mod_def.always_visible == true or mod_def.mod_kpf == nil or enabled_map == nil then
        return true
    end
    if type(mod_def.mod_kpf) == "string" then
        return enabled_map[string.lower(mod_def.mod_kpf)] == true
    end
    if type(mod_def.mod_kpf) == "table" then
        for _, kpf in ipairs(mod_def.mod_kpf) do
            if type(kpf) == "string" and enabled_map[string.lower(kpf)] == true then
                return true
            end
        end
    end
    return false
end

function mcm.rebuild_visible_mods(enabled_map)
    mcm.sort_mods()
    local vis = {}
    local sig_parts = {}
    for _, mod_def in ipairs(mcm_registry.mods) do
        if mcm.is_mod_visible(mod_def, enabled_map) then
            table.insert(vis, mod_def)
            table.insert(sig_parts, tostring(mod_def.id) .. ":" .. tostring(mod_def.title) .. ":" .. tostring(#(mod_def.items or {})))
        end
    end
    mcm.visible_mods = vis
    return table.concat(sig_parts, "|")
end

function mcm.escape_xml(s)
    local str = tostring(s or "")
    str = string.gsub(str, "&", "&amp;")
    str = string.gsub(str, "<", "&lt;")
    str = string.gsub(str, ">", "&gt;")
    str = string.gsub(str, '"', "&quot;")
    str = string.gsub(str, "'", "&apos;")
    return str
end

function mcm.sort_mods()
    table.sort(mcm_registry.mods, function(a, b)
        local ap = (a.pinned == true)
        local bp = (b.pinned == true)
        if ap ~= bp then
            return ap
        end
        if ap then
            local ao = a.pin_order or 0
            local bo = b.pin_order or 0
            if ao ~= bo then
                return ao < bo
            end
        end
        return string.lower(tostring(a.title or "")) < string.lower(tostring(b.title or ""))
    end)
end

function mcm.resolve_default_fm_idx(options)
    local saved = (mcm_store and mcm_store.get_default_fm) and mcm_store.get_default_fm() or nil
    if saved == nil or saved == "" or not options then
        return 1
    end
    for i, opt in ipairs(options) do
        if opt[1] == saved then
            return i
        end
    end
    local saved_lower = string.lower(saved)
    for i, opt in ipairs(options) do
        if type(opt[1]) == "string" and string.lower(opt[1]) == saved_lower then
            return i
        end
    end
    return 1
end

function mcm.build_var_table()
    mcm.vars = {}
    mcm.var_index = {}
    mcm.values = {}
    mcm.var_rows = {}

    for _, mod_def in ipairs(mcm.visible_mods) do
        if mod_def.items then
            for _, item in ipairs(mod_def.items) do
                if item.var and (item.type == "bool" or item.type == "flag" or item.type == "int" or item.type == "enum" or item.type == "choice" or item.type == "default_fm") then
                    if not mcm.var_index[item.var] then
                        local idx = #mcm.vars + 1
                        mcm.var_index[item.var] = idx
                        mcm.vars[idx] = {
                            var = item.var,
                            type = item.type,
                            default = item.default or 0,
                            default_idx = item.default_idx or 1,
                            options = item.options,
                            non_cfg = (item.non_cfg == true)
                        }
                        if item.var == "mcm_show_cfg_details" then
                            mcm.values[idx] = mcm.is_advanced_enabled() and 1 or 0
                        elseif item.var == "mcm_show_modpath_status" then
                            mcm.values[idx] = mcm.is_modpath_always_shown() and 1 or 0
                        elseif item.type == "default_fm" then
                            mcm.values[idx] = mcm.resolve_default_fm_idx(item.options)
                        elseif item.type == "choice" then
                            mcm.values[idx] = item.default_idx or 1
                        else
                            mcm.values[idx] = item.default or 0
                        end
                        mcm.var_rows[idx] = {}
                    end
                end
            end
        end
    end
end

function mcm.format_value(item, val)
    if (item.type == "choice" or item.type == "default_fm") and item.options then
        if val ~= nil and val >= 1 and val <= #item.options and item.options[val] then
            return tostring(item.options[val][2])
        end
        return "Custom"
    end
    if item.type == "enum" and item.options then
        for _, opt in ipairs(item.options) do
            if opt[1] == val then
                return tostring(opt[2])
            end
        end
        return tostring(val or item.default or 0)
    end
    local num = (val ~= nil) and val or (item.default or 0)
    if item.zero_label and num == 0 then
        return tostring(item.zero_label)
    end
    return tostring(item.prefix or "") .. tostring(num) .. tostring(item.suffix or "")
end

function mcm.update_var_ui(doc, var_idx)
    if doc == nil or not var_idx then
        return
    end
    local val = mcm.values[var_idx]
    local rows = mcm.var_rows[var_idx]
    if rows == nil then
        return
    end
    for _, ref in ipairs(rows) do
        local mod_def = mcm.visible_mods[ref.mod_idx]
        local item = mod_def and mod_def.items and mod_def.items[ref.item_idx]
        if item ~= nil then
            if item.type == "bool" or item.type == "flag" then
                local row = doc:GetElementById(ref.row_id)
                if row ~= nil then
                    row:SetClass("checked", val ~= nil and val ~= 0)
                end
            elseif ref.val_id ~= nil then
                local val_ele = doc:GetElementById(ref.val_id)
                if val_ele ~= nil then
                    val_ele.inner_rml = mcm.escape_xml(mcm.format_value(item, val))
                end
            end
        end
    end
end

function mcm.update_ui(doc)
    for i = 1, #mcm.vars do
        mcm.update_var_ui(doc, i)
    end
end

function mcm.sync_vars(doc, indices)
    if doc == nil or indices == nil or #indices == 0 or mcm.syncing then
        return
    end

    local cfg_indices = {}
    for _, var_idx in ipairs(indices) do
        local entry = mcm.vars[var_idx]
        if entry ~= nil then
            if entry.var == "mcm_show_cfg_details" then
                mcm.values[var_idx] = mcm.is_advanced_enabled() and 1 or 0
            elseif entry.var == "mcm_show_modpath_status" then
                mcm.values[var_idx] = mcm.is_modpath_always_shown() and 1 or 0
            elseif entry.type == "default_fm" then
                mcm.values[var_idx] = mcm.resolve_default_fm_idx(entry.options)
            else
                table.insert(cfg_indices, var_idx)
            end
        end
    end

    if #cfg_indices == 0 then
        for _, var_idx in ipairs(indices) do
            mcm.update_var_ui(doc, var_idx)
        end
        return
    end

    local probe_host = doc:GetElementById("mcm_probe_host")
    if probe_host == nil then
        for _, var_idx in ipairs(indices) do
            local entry = mcm.vars[var_idx]
            if entry ~= nil and (entry.type == "default_fm" or entry.var == "mcm_show_cfg_details" or entry.var == "mcm_show_modpath_status") then
                mcm.update_var_ui(doc, var_idx)
            end
        end
        return
    end

    mcm.syncing = true
    local slot_count = math.min(#cfg_indices, #mcm.PROBE_SLOTS)
    local backup_map = {}

    local function restore_slots()
        for s = 1, slot_count do
            local slot = mcm.PROBE_SLOTS[s]
            local sw = "_mcm_sw_" .. s
            local sb = "_mcm_sb_" .. s
            kex.execute("unset " .. slot)
            kex.execute("ifdef " .. sw .. " eval " .. sb .. " set " .. slot .. " %s")
            kex.execute("unset " .. sw)
            kex.execute("unset " .. sb)
        end
    end

    local ok, err = pcall(function()
        for s = 1, slot_count do
            local slot = mcm.PROBE_SLOTS[s]
            local sw = "_mcm_sw_" .. s
            local sb = "_mcm_sb_" .. s
            kex.execute("unset " .. sw)
            kex.execute("unset " .. sb)
            kex.execute("ifdef " .. slot .. " set " .. sw .. " 1")
            kex.execute("ifdef " .. slot .. " eval " .. slot .. " set " .. sb .. " %s")
            backup_map[slot] = sb
        end

        local i = 1
        while i <= #cfg_indices do
            local batch = {}
            local spans = {}
            for k = 1, slot_count do
                local pos = i + k - 1
                if pos > #cfg_indices then
                    break
                end
                local var_idx = cfg_indices[pos]
                local entry = mcm.vars[var_idx]
                local slot = mcm.PROBE_SLOTS[k]
                if entry ~= nil then
                    batch[k] = var_idx
                    local src = backup_map[entry.var] or entry.var
                    if entry.type == "flag" then
                        kex.execute("set " .. slot .. " 0")
                        kex.execute("ifdef " .. src .. " set " .. slot .. " 1")
                    elseif entry.type == "bool" then
                        kex.execute("set " .. slot .. " " .. tostring(entry.default))
                        kex.execute("ifdef " .. src .. " set " .. slot .. " 1")
                        kex.execute("ifdef " .. src .. " eval " .. src .. " set _mcm_m_%s 1")
                        kex.execute("ifdef _mcm_m_0 set " .. slot .. " 0")
                        kex.execute("ifdef " .. src .. " eval " .. src .. " unset _mcm_m_%s")
                    elseif entry.type == "choice" then
                        kex.execute("set " .. slot .. " " .. tostring(entry.default_idx or 1))
                        kex.execute("ifdef " .. src .. " set " .. slot .. " 0")
                        kex.execute("ifdef " .. src .. " eval " .. src .. " set _mcm_m_%s 1")
                        for opt_i, opt in ipairs(entry.options or {}) do
                            if opt[1] ~= nil then
                                local cands = { tostring(opt[1]) }
                                if opt.aliases then
                                    for _, a in ipairs(opt.aliases) do
                                        table.insert(cands, tostring(a))
                                    end
                                end
                                for _, cand in ipairs(cands) do
                                    kex.execute("ifdef _mcm_m_" .. cand .. " set " .. slot .. " " .. tostring(opt_i))
                                end
                            end
                        end
                        kex.execute("ifdef " .. src .. " eval " .. src .. " unset _mcm_m_%s")
                    else
                        kex.execute("set " .. slot .. " " .. tostring(entry.default))
                        kex.execute("ifdef " .. src .. " eval " .. src .. " set " .. slot .. " %s")
                    end
                    table.insert(spans, '<span id="mcm_p_' .. k .. '" data-attr-v="' .. slot .. '"></span>')
                end
            end

            if #spans > 0 then
                probe_host.inner_rml = '<div data-model="thief_options">' .. table.concat(spans, "") .. '</div>'
                rmlui.contexts.main:Update()
                for k, var_idx in pairs(batch) do
                    local p = doc:GetElementById("mcm_p_" .. k)
                    if p ~= nil and p.attributes ~= nil then
                        local num = tonumber(p.attributes.v)
                        if num ~= nil then
                            mcm.values[var_idx] = math.floor(num + 0.5)
                        end
                    end
                end
                probe_host.inner_rml = ""
            end

            i = i + slot_count
        end
    end)

    probe_host.inner_rml = ""
    restore_slots()
    mcm.syncing = false

    if ok then
        for _, var_idx in ipairs(indices) do
            mcm.update_var_ui(doc, var_idx)
        end
    else
        error(err)
    end
end

function mcm.sync_from_cfg(doc)
    local all_indices = {}
    for i = 1, #mcm.vars do
        all_indices[i] = i
    end
    mcm.sync_vars(doc, all_indices)
end

function mcm.set_status(doc, text)
    if doc == nil then
        return
    end
    local ele = doc:GetElementById("mcm_status")
    if ele ~= nil then
        ele.inner_rml = mcm.escape_xml(text)
    end
end

function mcm.is_advanced_enabled()
    if mcm_store and mcm_store.get_show_cfg_details then
        return mcm_store.get_show_cfg_details() == true
    end
    return false
end

function mcm.format_section_label(label, show_adv)
    local s = tostring(label or "")
    if show_adv then
        return s
    end
    s = string.gsub(s, "%s+%([A-Za-z0-9_%-%./]+%.cfg%)$", "")
    s = string.gsub(s, "%s+%([A-Za-z0-9_%-%./]+%.bnd%)$", "")
    s = string.gsub(s, "%s+%([A-Za-z0-9_%-%./]+%.ini%)$", "")
    return s
end

function mcm.format_subtitle(text, show_adv)
    local s = tostring(text or "")
    if show_adv then
        return s
    end
    s = string.gsub(s, "%s+in%s+[A-Za-z0-9_%-%./]+%.cfg$", "")
    s = string.gsub(s, "%s+in%s+[A-Za-z0-9_%-%./]+%.bnd$", "")
    return s
end

function mcm.refresh_advanced_ui(doc)
    if doc == nil then
        return
    end
    local show_adv = mcm.is_advanced_enabled()
    local body = doc:GetElementById("mcm_body")
    if body ~= nil then
        body:SetClass("advanced_cfg", show_adv)
    end
    for _, entry in ipairs(mcm.section_headers or {}) do
        local ele = doc:GetElementById(entry.id)
        if ele ~= nil then
            ele.inner_rml = mcm.escape_xml(mcm.format_section_label(entry.label, show_adv))
        end
    end
    for _, entry in ipairs(mcm.subtitles or {}) do
        local ele = doc:GetElementById(entry.id)
        if ele ~= nil then
            ele.inner_rml = mcm.escape_xml(mcm.format_subtitle(entry.text, show_adv))
        end
    end
    if not mcm.dirty then
        mcm.set_status(doc, show_adv and "Edits cam_user.cfg & user.bnd live" or "")
    end
    if not mcm.is_panel_focused(doc) then
        local active_mod = mcm.visible_mods[mcm.active_mod_idx]
        local desc_ele = doc:GetElementById("mcm_desc")
        if desc_ele ~= nil and active_mod ~= nil then
            desc_ele.inner_rml = mcm.escape_xml(mcm.format_subtitle(active_mod.subtitle or "", show_adv))
        end
    end
    local key_ele = doc:GetElementById("mcm_cfgkey")
    if key_ele ~= nil then
        if not show_adv then
            key_ele.inner_rml = ""
        else
            local focused = (rmlui and rmlui.contexts and rmlui.contexts.main) and rmlui.contexts.main.focus_element or nil
            if focused ~= nil then
                mcm.show_desc(focused)
            end
        end
    end
end

function mcm.set_var(doc, var_entry, new_val)
    if var_entry.var == "mcm_show_cfg_details" or var_entry.var == "mcm_show_modpath_status" then
        local ok, err = true, nil
        local enabled = (new_val ~= 0)
        if var_entry.var == "mcm_show_cfg_details" then
            if mcm_store and mcm_store.set_show_cfg_details then
                ok, err = mcm_store.set_show_cfg_details(enabled)
            end
        elseif mcm_store and mcm_store.set_show_modpath_status then
            ok, err = mcm_store.set_show_modpath_status(enabled)
        end
        local var_idx = mcm.var_index[var_entry.var]
        if var_idx then
            mcm.values[var_idx] = enabled and 1 or 0
            mcm.update_var_ui(doc, var_idx)
        end
        mcm.dirty = true
        if var_entry.var == "mcm_show_cfg_details" then
            mcm.refresh_advanced_ui(doc)
        else
            mcm.update_mod_path_banner(doc)
        end
        if ok == false then
            mcm.set_status(doc, err or "Active now, but save limit reached")
        else
            mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
        end
        return
    end

    local ok, err = true, nil
    if var_entry.type == "flag" then
        if new_val ~= 0 then
            kex.execute("set " .. var_entry.var .. " 1")
            if mcm_store then
                ok, err = mcm_store.set(var_entry.var, "1")
            end
        else
            kex.execute("unset " .. var_entry.var)
            if mcm_store then
                ok, err = mcm_store.unset(var_entry.var)
            end
        end
    else
        kex.execute("set " .. var_entry.var .. " " .. tostring(new_val))
        if mcm_store then
            ok, err = mcm_store.set(var_entry.var, tostring(new_val))
        end
    end
    mcm.dirty = true
    mcm.sync_vars(doc, { mcm.var_index[var_entry.var] })
    if ok == false then
        mcm.set_status(doc, err or "Active now, but save limit reached")
    else
        mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
    end
end

function mcm.set_choice(doc, var_entry, opt_idx)
    local opts = var_entry.options or {}
    local opt = opts[opt_idx]
    if not opt then
        return
    end
    local ok, err = true, nil
    if opt[1] == nil then
        kex.execute("unset " .. var_entry.var)
        if mcm_store then
            ok, err = mcm_store.unset(var_entry.var)
        end
    else
        kex.execute("set " .. var_entry.var .. " " .. tostring(opt[1]))
        if mcm_store then
            ok, err = mcm_store.set(var_entry.var, tostring(opt[1]))
        end
    end
    mcm.dirty = true
    mcm.sync_vars(doc, { mcm.var_index[var_entry.var] })
    if ok == false then
        mcm.set_status(doc, err or "Active now, but save limit reached")
    else
        mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
    end
end

function mcm.set_default_fm(doc, var_entry, opt_idx)
    local opts = var_entry.options or {}
    local opt = opts[opt_idx]
    if not opt then
        return
    end
    local ok, err = true, nil
    if mcm_store and mcm_store.set_default_fm then
        ok, err = mcm_store.set_default_fm(opt[1])
    end
    local var_idx = mcm.var_index[var_entry.var]
    if var_idx then
        mcm.values[var_idx] = opt_idx
        mcm.update_var_ui(doc, var_idx)
    end
    mcm.dirty = true
    if ok == false then
        mcm.set_status(doc, err or "Save limit reached")
    else
        mcm.set_status(doc, "Default FM saved (applies on next launch; auto-saves on Back)")
    end
end

function mcm.get_item_from_element(ele)
    if ele == nil then
        return nil, nil
    end
    local mod_idx = tonumber(ele.attributes["mcm-mod"])
    local item_idx = tonumber(ele.attributes["mcm-item"])
    if not mod_idx or not item_idx then
        return nil, nil
    end
    local mod_def = mcm.visible_mods[mod_idx]
    if not mod_def or not mod_def.items then
        return nil, nil
    end
    return mod_def, mod_def.items[item_idx]
end

function mcm.is_editing_bind(doc, focused)
    if focused ~= nil and focused.Matches ~= nil and focused:Matches(":editing") then
        return true
    end
    if doc ~= nil and doc:QuerySelector("shock2_bind:editing") ~= nil then
        return true
    end
    return false
end

function mcm.is_in_panel(ele)
    local cur = ele
    while cur ~= nil do
        if cur.tag_name == "mcm_panels" or cur.tag_name == "mcm_panel" then
            return true
        end
        cur = cur.parent_node
    end
    return false
end

function mcm.set_panel_focus(doc, in_panel)
    if doc == nil then
        return
    end
    local body = doc:GetElementById("mcm_body")
    if body ~= nil then
        body:SetClass("in_panel", in_panel == true)
    end
end

function mcm.is_panel_focused(doc)
    if doc == nil then
        return false
    end
    local body = doc:GetElementById("mcm_body")
    return body ~= nil and body.IsClassSet ~= nil and body:IsClassSet("in_panel")
end

function mcm.on_panel_focus(ele)
    if ele ~= nil and ele.owner_document ~= nil then
        mcm.set_panel_focus(ele.owner_document, true)
    end
    mcm.show_desc(ele)
end

local function format_bind_config_line(item, ele)
    local keys = {}
    if ele ~= nil and ele.QuerySelectorAll ~= nil then
        local ok, key_eles = pcall(function()
            return ele:QuerySelectorAll("shock2_bindkey")
        end)
        if ok and type(key_eles) == "table" then
            for _, k_ele in ipairs(key_eles) do
                local raw = tostring(k_ele.inner_rml or "")
                local txt = string.gsub(raw, "<[^>]*>", "")
                txt = string.match(txt, "^%s*(.-)%s*$") or ""
                if txt ~= "" then
                    table.insert(keys, txt)
                end
            end
        end
    end
    local key_str = (#keys > 0) and table.concat(keys, ", ") or "<key>"
    local cmd = tostring(item.command or "")
    local cmd_str = string.find(cmd, "%s") and ('"' .. cmd .. '"') or cmd
    return "user.bnd: bind " .. key_str .. " " .. cmd_str
end

function mcm.format_config_line(item, ele)
    if item == nil then
        return ""
    end
    if item.type == "bind" then
        return format_bind_config_line(item, ele)
    end

    local var_name = item.var
    if not var_name then
        return ""
    end
    local idx = mcm.var_index[var_name]
    local cur = idx and mcm.values[idx] or nil

    if item.type == "default_fm" then
        local opts = item.options or {}
        local opt = cur and opts[cur] or nil
        if opt and opt[1] ~= nil then
            return "kexengine.cfg: " .. tostring(var_name) .. "=" .. tostring(opt[1]) .. " (default Last Played)"
        end
        return "kexengine.cfg: ; " .. tostring(var_name) .. " (unset, default Last Played)"
    end

    if item.non_cfg == true then
        local val = (cur ~= nil) and cur or (item.default or 0)
        return "kexengine.cfg: " .. tostring(var_name) .. "=" .. tostring(val) .. " (default " .. tostring(item.default or 0) .. ")"
    end

    if item.type == "flag" then
        local active = (cur ~= nil) and cur or (item.default or 0)
        local def_str = ((item.default or 0) ~= 0) and "1" or "unset"
        if active ~= 0 then
            return "cam_user.cfg: " .. tostring(var_name) .. " 1 (default " .. def_str .. ")"
        end
        return "cam_user.cfg: ; " .. tostring(var_name) .. " (unset, default " .. def_str .. ")"
    end

    if item.type == "choice" then
        local opts = item.options or {}
        local opt = cur and opts[cur] or nil
        local def_opt = opts[item.default_idx or 1]
        local def_str = (def_opt and def_opt[1] ~= nil) and tostring(def_opt[1]) or "unset"
        if opt and opt[1] ~= nil then
            return "cam_user.cfg: " .. tostring(var_name) .. " " .. tostring(opt[1]) .. " (default " .. def_str .. ")"
        end
        return "cam_user.cfg: ; " .. tostring(var_name) .. " (unset, default " .. def_str .. ")"
    end

    local val = (cur ~= nil) and cur or (item.default or 0)
    return "cam_user.cfg: " .. tostring(var_name) .. " " .. tostring(val) .. " (default " .. tostring(item.default or 0) .. ")"
end

function mcm.show_desc(ele)
    if ele == nil then
        return
    end
    local doc = ele.owner_document
    if doc == nil then
        return
    end
    local _, item = mcm.get_item_from_element(ele)
    if item == nil then
        return
    end

    local desc_ele = doc:GetElementById("mcm_desc")
    if desc_ele ~= nil then
        desc_ele.inner_rml = mcm.escape_xml(item.desc or "")
    end

    local key_ele = doc:GetElementById("mcm_cfgkey")
    if key_ele ~= nil then
        if mcm.is_advanced_enabled() then
            key_ele.inner_rml = mcm.escape_xml(mcm.format_config_line(item, ele))
        else
            key_ele.inner_rml = ""
        end
    end
end

function mcm.should_confirm(item, cur_val, next_val)
    if type(item) ~= "table" or type(item.confirm) ~= "table" then
        return false
    end
    local when = item.confirm.when or "nonzero"
    if when == "always" then
        return next_val ~= cur_val
    elseif when == "enable" then
        return (cur_val == nil or cur_val == 0) and (next_val ~= nil and next_val ~= 0)
    end
    return (next_val ~= nil and next_val ~= 0) and next_val ~= cur_val
end

function mcm.open_confirm(doc, row, item, var_entry, next_val, mode)
    mcm.pending_confirm = {
        doc = doc,
        row = row,
        item = item,
        var_entry = var_entry,
        next_val = next_val,
        mode = mode
    }
    thief.meta_snd_play("select")
    kex.open_dialog("dialog_mcm_confirm.rml")
end

function mcm.on_confirm_show(dialog_doc)
    local p = mcm.pending_confirm
    if p == nil or p.item == nil or type(p.item.confirm) ~= "table" then
        kex.close_dialog()
        return
    end
    local cfg = p.item.confirm
    local title_ele = dialog_doc:GetElementById("mcm_confirm_title")
    if title_ele ~= nil then
        title_ele.inner_rml = mcm.escape_xml(cfg.title or "Are You Sure?")
    end
    local msg_ele = dialog_doc:GetElementById("mcm_confirm_message")
    if msg_ele ~= nil then
        msg_ele.inner_rml = mcm.escape_xml(cfg.message or "")
    end
    local ok_ele = dialog_doc:GetElementById("mcm_confirm_ok")
    if ok_ele ~= nil and type(cfg.confirm_label) == "string" and cfg.confirm_label ~= "" then
        ok_ele.inner_rml = mcm.escape_xml(cfg.confirm_label)
    end
    local cancel_ele = dialog_doc:GetElementById("mcm_confirm_cancel")
    if cancel_ele ~= nil and type(cfg.cancel_label) == "string" and cfg.cancel_label ~= "" then
        cancel_ele.inner_rml = mcm.escape_xml(cfg.cancel_label)
    end
end

function mcm.confirm_accept()
    local p = mcm.pending_confirm
    mcm.pending_confirm = nil
    kex.close_dialog()
    if p == nil then
        return
    end
    thief.meta_snd_play("select")
    if p.mode == "choice" then
        mcm.set_choice(p.doc, p.var_entry, p.next_val)
    else
        mcm.set_var(p.doc, p.var_entry, p.next_val)
    end
    if p.row ~= nil then
        mcm.show_desc(p.row)
        if p.row.Focus ~= nil then
            p.row:Focus()
        end
    end
end

function mcm.confirm_cancel()
    local p = mcm.pending_confirm
    mcm.pending_confirm = nil
    kex.close_dialog()
    thief.meta_snd_play("tick")
    if p ~= nil and p.row ~= nil and p.row.Focus ~= nil then
        p.row:Focus()
    end
end

function mcm.toggle_bool(ele)
    local _, item = mcm.get_item_from_element(ele)
    if not item or not item.var then
        return
    end
    local idx = mcm.var_index[item.var]
    local var_entry = mcm.vars[idx]
    if not var_entry then
        return
    end

    local cur = mcm.values[idx]
    if cur == nil then
        cur = var_entry.default or 0
    end
    local next_val = (cur ~= 0) and 0 or 1

    if mcm.should_confirm(item, cur, next_val) then
        mcm.open_confirm(ele.owner_document, ele, item, var_entry, next_val, "var")
        return
    end

    thief.meta_snd_play("select")
    mcm.set_var(ele.owner_document, var_entry, next_val)
    mcm.show_desc(ele)
end

function mcm.step_row(row, dir)
    local _, item = mcm.get_item_from_element(row)
    if not item or not item.var then
        return
    end
    local idx = mcm.var_index[item.var]
    local var_entry = mcm.vars[idx]
    if not var_entry then
        return
    end

    local cur = mcm.values[idx]
    if (item.type == "choice" or item.type == "default_fm") and item.options and #item.options > 0 then
        local opts = item.options
        local next_idx
        if cur == nil or cur == 0 then
            next_idx = (dir > 0) and (item.default_idx or 1) or #opts
        else
            next_idx = ((cur - 1 + dir) % #opts) + 1
        end
        if item.type == "choice" then
            local cur_opt_val = (cur and opts[cur]) and opts[cur][1] or nil
            local next_opt_val = opts[next_idx] and opts[next_idx][1] or nil
            if mcm.should_confirm(item, cur_opt_val, next_opt_val) then
                mcm.open_confirm(row.owner_document, row, item, var_entry, next_idx, "choice")
                return
            end
        end
        thief.meta_snd_play("select")
        if item.type == "default_fm" then
            mcm.set_default_fm(row.owner_document, var_entry, next_idx)
        else
            mcm.set_choice(row.owner_document, var_entry, next_idx)
        end
        mcm.show_desc(row)
        return
    end

    if cur == nil then
        cur = var_entry.default or 0
    end

    local next_val = cur
    if item.type == "enum" and item.options and #item.options > 0 then
        local opts = item.options
        local found_idx = nil
        for i, opt in ipairs(opts) do
            if opt[1] == cur then
                found_idx = i
                break
            end
        end
        if found_idx == nil then
            next_val = opts[1][1]
        else
            local new_idx = ((found_idx - 1 + dir) % #opts) + 1
            next_val = opts[new_idx][1]
        end
    elseif item.type == "int" then
        local step = item.step or 1
        local min_v = item.min or 0
        local max_v = item.max or 100
        next_val = cur + dir * step
        if next_val < min_v then
            next_val = min_v
        elseif next_val > max_v then
            next_val = max_v
        end
    else
        return
    end

    if next_val ~= cur then
        if mcm.should_confirm(item, cur, next_val) then
            mcm.open_confirm(row.owner_document, row, item, var_entry, next_val, "var")
            return
        end
        thief.meta_snd_play("select")
        mcm.set_var(row.owner_document, var_entry, next_val)
    else
        thief.meta_snd_play("tick")
    end
    mcm.show_desc(row)
end

function mcm.step_arrow(arrow_ele, dir, ev)
    if ev ~= nil then
        ev:StopPropagation()
    end
    if arrow_ele == nil or arrow_ele.parent_node == nil or arrow_ele.parent_node.parent_node == nil then
        return
    end
    local row = arrow_ele.parent_node.parent_node
    row:Focus()
    mcm.step_row(row, dir)
end

function mcm.is_search_input(ele)
    return ele ~= nil
        and ele.tag_name == "input"
        and ele.IsClassSet ~= nil
        and ele:IsClassSet("mcm_search_input")
end

function mcm.set_input_value(input_ele, val)
    if input_ele == nil then
        return
    end
    local str = tostring(val or "")
    if Element ~= nil and Element.As ~= nil and Element.As.ElementFormControlInput ~= nil then
        local ok, casted = pcall(Element.As.ElementFormControlInput, input_ele)
        if ok and casted ~= nil then
            casted.value = str
            return
        end
    end
    if input_ele.SetAttribute ~= nil then
        input_ele:SetAttribute("value", str)
    elseif input_ele.attributes ~= nil then
        input_ele.attributes["value"] = str
    end
end

function mcm.build_item_haystack(item, section_label)
    local parts = {}
    local function add(v)
        if v ~= nil and v ~= "" then
            table.insert(parts, tostring(v))
        end
    end
    add(item.label)
    add(item.var)
    add(item.command)
    add(item.desc)
    add(section_label)
    if (item.type == "enum" or item.type == "choice") and item.options then
        for _, opt in ipairs(item.options) do
            add(opt[1])
            add(opt[2])
        end
    end
    return string.lower(table.concat(parts, " "))
end

function mcm.apply_search_filter(doc, mod_id, query)
    if mod_id == nil then
        return
    end
    local q = tostring(query or "")
    mcm.search_queries[mod_id] = q
    local entry = mcm.search_index[mod_id]
    if doc == nil or entry == nil then
        return
    end

    local tokens = {}
    for tok in string.gmatch(string.lower(q), "%S+") do
        table.insert(tokens, tok)
    end

    local total_visible = 0
    for _, sec in ipairs(entry.sections or {}) do
        local sec_visible = 0
        for _, it in ipairs(sec.items or {}) do
            local matched = true
            for _, tok in ipairs(tokens) do
                if string.find(it.haystack, tok, 1, true) == nil then
                    matched = false
                    break
                end
            end
            local row = doc:GetElementById(it.row_id)
            if row ~= nil then
                row:SetClass("mcm_hidden", not matched)
            end
            if matched then
                sec_visible = sec_visible + 1
                total_visible = total_visible + 1
            end
        end
        if sec.header_id ~= nil then
            local sec_ele = doc:GetElementById(sec.header_id)
            if sec_ele ~= nil then
                sec_ele:SetClass("mcm_hidden", sec_visible == 0)
            end
        end
    end

    local count_ele = doc:GetElementById("mcm_search_count_" .. mod_id)
    if count_ele ~= nil then
        if #tokens == 0 then
            count_ele.inner_rml = ""
        else
            count_ele.inner_rml = mcm.escape_xml(tostring(total_visible) .. " / " .. tostring(entry.total_items))
        end
    end

    local clear_ele = doc:GetElementById("mcm_search_clear_" .. mod_id)
    if clear_ele ~= nil then
        clear_ele:SetClass("mcm_hidden", q == "")
    end

    local empty_ele = doc:GetElementById("mcm_search_empty_" .. mod_id)
    if empty_ele ~= nil then
        empty_ele:SetClass("mcm_hidden", total_visible > 0)
    end
end

function mcm.find_first_visible_row(panel)
    if panel == nil then
        return nil
    end
    if panel.QuerySelectorAll ~= nil then
        local candidates = panel:QuerySelectorAll("mcm_row, .mcm_bind_wrap")
        for _, ele in ipairs(candidates or {}) do
            local hidden = ele.IsClassSet ~= nil and ele:IsClassSet("mcm_hidden")
            if not hidden then
                if ele.tag_name ~= "mcm_row" and ele.QuerySelector ~= nil then
                    local inner_bind = ele:QuerySelector("shock2_bind")
                    if inner_bind ~= nil then
                        return inner_bind
                    end
                end
                return ele
            end
        end
        return nil
    end
    local fallback = panel:QuerySelector("mcm_row, shock2_bind")
    if fallback ~= nil and fallback.IsClassSet ~= nil and fallback:IsClassSet("mcm_hidden") then
        return nil
    end
    return fallback
end

function mcm.focus_first_visible_row(doc, mod_def)
    if doc == nil or mod_def == nil then
        return false
    end
    local panel = doc:GetElementById("mcm_panel_" .. mod_def.id)
    local first = mcm.find_first_visible_row(panel)
    if first ~= nil then
        first:Focus()
        mcm.set_panel_focus(doc, true)
        return true
    end
    return false
end

function mcm.on_search_focus(ele)
    if ele == nil then
        return
    end
    local doc = ele.owner_document
    if doc == nil then
        return
    end
    mcm.set_panel_focus(doc, true)
    local desc_ele = doc:GetElementById("mcm_desc")
    if desc_ele ~= nil then
        desc_ele.inner_rml = mcm.escape_xml("Type to filter settings. Press Down or Enter to jump to results.")
    end
    local key_ele = doc:GetElementById("mcm_cfgkey")
    if key_ele ~= nil then
        key_ele.inner_rml = ""
    end
end

function mcm.on_search_change(ev, doc)
    if ev == nil then
        return
    end
    local target = ev.target_element
    local mod_id = target and target.attributes and target.attributes["mcm-mod-id"] or nil
    if mod_id == nil then
        return
    end
    local query = ev.parameters and ev.parameters["value"]
    if query == nil and target ~= nil then
        if Element ~= nil and Element.As ~= nil and Element.As.ElementFormControlInput ~= nil then
            local ok, casted = pcall(Element.As.ElementFormControlInput, target)
            if ok and casted ~= nil and casted.value ~= nil then
                query = casted.value
            end
        end
        if query == nil and target.attributes ~= nil then
            query = target.attributes["value"]
        end
    end
    mcm.apply_search_filter(doc, mod_id, query or "")
    local lb = ev.parameters and ev.parameters["linebreak"]
    if lb == true or lb == 1 then
        for _, mod_def in ipairs(mcm.visible_mods) do
            if mod_def.id == mod_id then
                mcm.focus_first_visible_row(doc, mod_def)
                break
            end
        end
    end
end

function mcm.clear_search(doc, mod_id, refocus_input)
    if mod_id == nil then
        return
    end
    mcm.search_queries[mod_id] = ""
    local input_ele = doc and doc:GetElementById("mcm_search_" .. mod_id) or nil
    if input_ele ~= nil then
        mcm.set_input_value(input_ele, "")
    end
    mcm.apply_search_filter(doc, mod_id, "")
    if refocus_input and input_ele ~= nil then
        input_ele:Focus()
        mcm.set_panel_focus(doc, true)
    end
end

function mcm.clear_all_searches(doc)
    local ids = {}
    for mod_id, _ in pairs(mcm.search_index) do
        ids[mod_id] = true
    end
    for mod_id, _ in pairs(mcm.search_queries) do
        ids[mod_id] = true
    end
    for mod_id, _ in pairs(ids) do
        mcm.clear_search(doc, mod_id, false)
    end
end

function mcm.render_ui(doc)
    local sidebar = doc:GetElementById("mcm_sidebar")
    local panels = doc:GetElementById("mcm_panels")
    if sidebar == nil or panels == nil then
        return
    end

    local show_adv = mcm.is_advanced_enabled()
    mcm.section_headers = {}
    mcm.subtitles = {}
    mcm.search_index = {}
    for i = 1, #mcm.vars do
        mcm.var_rows[i] = {}
    end

    local side_parts = {}
    local panel_parts = {}

    local prev_pinned = false
    for m_idx, mod_def in ipairs(mcm.visible_mods) do
        local is_pinned = (mod_def.pinned == true)
        if prev_pinned and not is_pinned then
            table.insert(side_parts, '<mcm_sidebar_sep></mcm_sidebar_sep>')
        end
        prev_pinned = is_pinned

        local safe_id = mcm.escape_xml(mod_def.id)
        local safe_title = mcm.escape_xml(mod_def.title)
        local af = (m_idx == 1) and ' autofocus="autofocus"' or ""
        table.insert(side_parts,
            '<mcm_mod_item id="mcm_tab_' .. safe_id .. '"'
            .. ' mcm-mod="' .. m_idx .. '"'
            .. af
            .. ' onclick="mcm.select_mod(document, ' .. m_idx .. ', true)"'
            .. ' onfocus="mcm.select_mod(document, ' .. m_idx .. ', false)">'
            .. '<span>' .. safe_title .. '</span>'
            .. '</mcm_mod_item>'
        )

        local rows = {}
        if mod_def.subtitle then
            local sub_id = "mcm_sub_" .. m_idx
            table.insert(mcm.subtitles, { id = sub_id, text = mod_def.subtitle })
            table.insert(rows, '<mcm_subtitle id="' .. sub_id .. '">' .. mcm.escape_xml(mcm.format_subtitle(mod_def.subtitle, show_adv)) .. '</mcm_subtitle>')
        end

        local searchable = (mod_def.searchable == true)
        local s_index = nil
        local cur_section = nil
        local cur_section_added = false
        local function add_search_item(row_id, item)
            if not searchable then
                return
            end
            if not cur_section_added then
                table.insert(s_index.sections, cur_section)
                cur_section_added = true
            end
            table.insert(cur_section.items, {
                row_id = row_id,
                haystack = mcm.build_item_haystack(item, cur_section.label)
            })
            s_index.total_items = s_index.total_items + 1
        end

        if searchable then
            s_index = { sections = {}, total_items = 0 }
            cur_section = { header_id = nil, label = "", items = {} }
            local init_q = mcm.escape_xml(mcm.search_queries[mod_def.id] or "")
            table.insert(rows,
                '<mcm_search_bar id="mcm_search_bar_' .. safe_id .. '">'
                .. '<input id="mcm_search_' .. safe_id .. '"'
                .. ' class="mcm_search_input"'
                .. ' type="text"'
                .. ' maxlength="64"'
                .. ' mcm-mod="' .. m_idx .. '"'
                .. ' mcm-mod-id="' .. safe_id .. '"'
                .. ' placeholder="Search settings..."'
                .. ' value="' .. init_q .. '"'
                .. ' onchange="mcm.on_search_change(event, document)"'
                .. ' onfocus="mcm.on_search_focus(element)" />'
                .. '<mcm_search_count id="mcm_search_count_' .. safe_id .. '"></mcm_search_count>'
                .. '<mcm_search_clear id="mcm_search_clear_' .. safe_id .. '"'
                .. ' class="mcm_hidden"'
                .. ' mcm-mod-id="' .. safe_id .. '"'
                .. ' onclick="mcm.clear_search(document, \'' .. safe_id .. '\', true)">Clear</mcm_search_clear>'
                .. '</mcm_search_bar>'
            )
        end

        for i_idx, item in ipairs(mod_def.items or {}) do
            if item.type == "header" then
                local sec_id = "mcm_sec_" .. m_idx .. "_" .. i_idx
                table.insert(mcm.section_headers, { id = sec_id, label = item.label })
                table.insert(rows, '<mcm_section id="' .. sec_id .. '">' .. mcm.escape_xml(mcm.format_section_label(item.label, show_adv)) .. '</mcm_section>')
                if searchable then
                    cur_section = {
                        header_id = sec_id,
                        label = item.label or "",
                        items = {}
                    }
                    table.insert(s_index.sections, cur_section)
                    cur_section_added = true
                end
            elseif item.type == "bind" then
                local filter = mcm.escape_xml(item.filter or "kbm")
                local label = mcm.escape_xml(item.label or "")
                local command = mcm.escape_xml(item.command or "")
                local row_id = "mcm_row_" .. m_idx .. "_" .. i_idx
                table.insert(rows,
                    '<div id="' .. row_id .. '" class="mcm_bind_wrap"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' onmouseover="mcm.show_desc(element)"'
                    .. ' onfocus="mcm.on_panel_focus(element)">'
                    .. '<shock2_bind filter="' .. filter .. '" label="' .. label .. '" command="' .. command .. '" />'
                    .. '</div>'
                )
                add_search_item(row_id, item)
            elseif item.type == "bool" or item.type == "flag" then
                local var_idx = mcm.var_index[item.var]
                local row_id = "mcm_row_" .. m_idx .. "_" .. i_idx
                table.insert(mcm.var_rows[var_idx], {
                    row_id = row_id,
                    mod_idx = m_idx,
                    item_idx = i_idx
                })
                table.insert(rows,
                    '<mcm_row id="' .. row_id .. '" class="mcm_bool"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' onclick="mcm.toggle_bool(element)"'
                    .. ' onfocus="mcm.on_panel_focus(element)"'
                    .. ' onmouseover="mcm.show_desc(element)">'
                    .. '<mcm_label>' .. mcm.escape_xml(item.label) .. '</mcm_label>'
                    .. '<mcm_bool_text>'
                    .. '<span class="on_lbl">ON</span>'
                    .. '<span class="off_lbl">OFF</span>'
                    .. '</mcm_bool_text>'
                    .. '<mcm_checkbox>'
                    .. '<div class="unchecked"></div>'
                    .. '<div class="checked"></div>'
                    .. '</mcm_checkbox>'
                    .. '</mcm_row>'
                )
                add_search_item(row_id, item)
            elseif item.type == "int" or item.type == "enum" or item.type == "choice" or item.type == "default_fm" then
                local var_idx = mcm.var_index[item.var]
                local row_id = "mcm_row_" .. m_idx .. "_" .. i_idx
                local val_id = "mcm_val_" .. m_idx .. "_" .. i_idx
                table.insert(mcm.var_rows[var_idx], {
                    row_id = row_id,
                    val_id = val_id,
                    mod_idx = m_idx,
                    item_idx = i_idx
                })
                local initial_text = mcm.escape_xml(mcm.format_value(item, mcm.values[var_idx]))
                local row_cls = (item.type == "default_fm") and "mcm_step mcm_default_fm" or "mcm_step"
                table.insert(rows,
                    '<mcm_row id="' .. row_id .. '" class="' .. row_cls .. '"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' onclick="mcm.step_row(element, 1)"'
                    .. ' onfocus="mcm.on_panel_focus(element)"'
                    .. ' onmouseover="mcm.show_desc(element)">'
                    .. '<mcm_label>' .. mcm.escape_xml(item.label) .. '</mcm_label>'
                    .. '<mcm_stepper>'
                    .. '<mcm_arrow class="dec" onclick="mcm.step_arrow(element, -1, event)"></mcm_arrow>'
                    .. '<mcm_value id="' .. val_id .. '">' .. initial_text .. '</mcm_value>'
                    .. '<mcm_arrow class="inc" onclick="mcm.step_arrow(element, 1, event)"></mcm_arrow>'
                    .. '</mcm_stepper>'
                    .. '</mcm_row>'
                )
                add_search_item(row_id, item)
            end
        end

        if searchable then
            table.insert(rows, '<mcm_search_empty id="mcm_search_empty_' .. safe_id .. '" class="mcm_hidden">No matching settings.</mcm_search_empty>')
            mcm.search_index[mod_def.id] = s_index
        end

        table.insert(panel_parts,
            '<mcm_panel id="mcm_panel_' .. safe_id .. '">'
            .. table.concat(rows, "\n")
            .. '</mcm_panel>'
        )
    end

    sidebar.inner_rml = table.concat(side_parts, "\n")
    panels.inner_rml = table.concat(panel_parts, "\n")

    for mod_id, _ in pairs(mcm.search_index) do
        local q = mcm.search_queries[mod_id]
        if q ~= nil and q ~= "" then
            mcm.apply_search_filter(doc, mod_id, q)
        end
    end
end

function mcm.select_mod(doc, idx, focus_first)
    if doc == nil or #mcm.visible_mods == 0 then
        return
    end
    if idx < 1 then
        idx = #mcm.visible_mods
    elseif idx > #mcm.visible_mods then
        idx = 1
    end

    local changed = (mcm.active_mod_idx ~= idx)
    mcm.active_mod_idx = idx
    if focus_first and changed then
        thief.meta_snd_play("select")
    end

    local active_mod = mcm.visible_mods[idx]
    for i, mod_def in ipairs(mcm.visible_mods) do
        local tab = doc:GetElementById("mcm_tab_" .. mod_def.id)
        if tab ~= nil then
            tab:SetClass("active", i == idx)
        end
        local panel = doc:GetElementById("mcm_panel_" .. mod_def.id)
        if panel ~= nil then
            panel:SetClass("active", i == idx)
        end
    end

    local title_ele = doc:GetElementById("mcm_active_title")
    if title_ele ~= nil and active_mod ~= nil then
        title_ele.inner_rml = mcm.escape_xml(active_mod.title)
    end

    local desc_ele = doc:GetElementById("mcm_desc")
    local key_ele = doc:GetElementById("mcm_cfgkey")
    if desc_ele ~= nil and active_mod ~= nil then
        desc_ele.inner_rml = mcm.escape_xml(mcm.format_subtitle(active_mod.subtitle or "", mcm.is_advanced_enabled()))
    end
    if key_ele ~= nil then
        key_ele.inner_rml = ""
    end

    if focus_first and active_mod ~= nil then
        local panel = doc:GetElementById("mcm_panel_" .. active_mod.id)
        if panel ~= nil then
            local first = mcm.find_first_visible_row(panel)
            if first == nil and active_mod.searchable == true then
                first = doc:GetElementById("mcm_search_" .. active_mod.id)
            end
            if first ~= nil then
                first:Focus()
                mcm.set_panel_focus(doc, true)
                return
            end
        end
    end
    mcm.set_panel_focus(doc, false)
end

function mcm.focus_active_tab(doc)
    if doc == nil or #mcm.visible_mods == 0 then
        return
    end
    local active_mod = mcm.visible_mods[mcm.active_mod_idx]
    if active_mod ~= nil then
        local tab = doc:GetElementById("mcm_tab_" .. active_mod.id)
        if tab ~= nil then
            tab:Focus()
        end
    end
    mcm.set_panel_focus(doc, false)
end

function mcm.goback(doc)
    local focused = rmlui.contexts.main.focus_element
    if mcm.is_editing_bind(doc, focused) then
        return
    end
    if mcm.is_in_panel(focused) or mcm.is_panel_focused(doc) then
        thief.meta_snd_play("tick")
        mcm.focus_active_tab(doc)
        return
    end
    mcm.close()
end

function mcm.cycle_mod(doc, dir)
    if #mcm.visible_mods == 0 then
        return
    end
    thief.meta_snd_play("select")
    local next_idx = ((mcm.active_mod_idx - 1 + dir) % #mcm.visible_mods) + 1
    mcm.select_mod(doc, next_idx, false)
    local tab = doc:GetElementById("mcm_tab_" .. mcm.visible_mods[next_idx].id)
    if tab ~= nil then
        tab:Focus()
    end
end

function mcm.reset_active_mod(doc)
    local mod_def = mcm.visible_mods[mcm.active_mod_idx]
    if not mod_def or not mod_def.items then
        return
    end
    local mod_indices = {}
    local reset_vars = {}
    local seen = {}
    for _, item in ipairs(mod_def.items) do
        local var_idx = item.var and mcm.var_index[item.var]
        if var_idx then
            local entry = mcm.vars[var_idx]
            if not seen[var_idx] then
                seen[var_idx] = true
                table.insert(mod_indices, var_idx)
                table.insert(reset_vars, entry.var)
            end
            if entry.var == "mcm_show_cfg_details" then
                if mcm_store and mcm_store.set_show_cfg_details then
                    mcm_store.set_show_cfg_details(false)
                end
            elseif entry.var == "mcm_show_modpath_status" then
                if mcm_store and mcm_store.set_show_modpath_status then
                    mcm_store.set_show_modpath_status(false)
                end
            elseif entry.type == "flag" then
                if (item.default or 0) ~= 0 then
                    kex.execute("set " .. entry.var .. " 1")
                else
                    kex.execute("unset " .. entry.var)
                end
            elseif entry.type == "default_fm" then
                if mcm_store and mcm_store.set_default_fm then
                    mcm_store.set_default_fm(nil)
                end
            elseif entry.type == "choice" then
                local opts = item.options or {}
                local def_opt = opts[item.default_idx or 1]
                if def_opt and def_opt[1] ~= nil then
                    kex.execute("set " .. entry.var .. " " .. tostring(def_opt[1]))
                else
                    kex.execute("unset " .. entry.var)
                end
            else
                kex.execute("set " .. entry.var .. " " .. tostring(item.default or 0))
            end
        end
    end
    if mcm_store then
        mcm_store.clear_vars(reset_vars)
    end
    thief.meta_snd_play("select")
    mcm.dirty = true
    mcm.sync_vars(doc, mod_indices)
    mcm.refresh_advanced_ui(doc)
    mcm.update_mod_path_banner(doc)
    local focused = (rmlui and rmlui.contexts and rmlui.contexts.main) and rmlui.contexts.main.focus_element or nil
    if focused ~= nil then
        mcm.show_desc(focused)
    end
    mcm.set_status(doc, "Reset " .. mod_def.title .. " defaults (auto-saves on Back)")
end

function mcm.save(doc)
    local ok, err = true, nil
    if mcm_store then
        ok, err = mcm_store.flush()
    end
    thief.save_config()
    thief.meta_snd_play("select")
    mcm.dirty = false
    if ok == false then
        mcm.set_status(doc, err or "Too many saved overrides (limit reached)")
    else
        mcm.set_status(doc, "Saved settings & keybinds")
    end
end

function mcm.close()
    if mcm_store then
        mcm_store.flush()
    end
    thief.save_config()
    mcm.dirty = false
    kex.pop_menu()
end

function mcm.attach_sounds(doc)
    for _, tag in ipairs({ "mcm_mod_item", "mcm_row", "mcm_arrow", "mcm_action_btn", "mcm_search_clear" }) do
        local eles = doc:GetElementsByTagName(tag)
        for _, ele in ipairs(eles) do
            gscript.hover_tick(ele)
        end
    end
end

function mcm.refresh_default_fm_options(doc)
    local list = (mcm_store and mcm_store.probe_campaigns) and mcm_store.probe_campaigns(doc) or {}
    local opts = {
        { nil, "Last Played (Default)" }
    }
    local seen = {}
    for _, c in ipairs(list) do
        table.insert(opts, { c.name, c.display })
        seen[string.lower(c.name)] = true
    end

    local saved = (mcm_store and mcm_store.get_default_fm) and mcm_store.get_default_fm() or nil
    if saved ~= nil and saved ~= "" and not seen[string.lower(saved)] then
        table.insert(opts, { saved, saved .. " (Not Installed)" })
    end

    local sig_parts = {}
    for _, opt in ipairs(opts) do
        table.insert(sig_parts, tostring(opt[1]) .. "=" .. tostring(opt[2]))
    end

    for _, mod_def in ipairs(mcm_registry.mods) do
        if mod_def.items then
            for _, item in ipairs(mod_def.items) do
                if item.type == "default_fm" then
                    item.options = opts
                    local idx = item.var and mcm.var_index[item.var]
                    if idx and mcm.vars[idx] then
                        mcm.vars[idx].options = opts
                    end
                end
            end
        end
    end

    return table.concat(sig_parts, ",")
end

function mcm.discover_and_refresh(doc)
    local prev_mod = mcm.visible_mods[mcm.active_mod_idx]
    local prev_id = prev_mod and prev_mod.id or nil

    local enabled_map, enabled_list, mod_path_status = mcm.probe_installed_mods(doc)
    mcm.enabled_mods = enabled_map
    mcm.mod_path_status = mod_path_status
    mcm.update_mod_path_banner(doc)
    mcm.load_dynamic_addons(enabled_list)
    local fm_sig = mcm.refresh_default_fm_options(doc)
    local sig = mcm.rebuild_visible_mods(enabled_map) .. "##" .. (fm_sig or "")

    if sig ~= mcm.rendered_sig then
        mcm.rendered_sig = sig
        mcm.build_var_table()
        mcm.render_ui(doc)
        mcm.attach_sounds(doc)
        mcm.update_ui(doc)

        local next_idx = 1
        if prev_id ~= nil then
            for i, mod_def in ipairs(mcm.visible_mods) do
                if mod_def.id == prev_id then
                    next_idx = i
                    break
                end
            end
        end
        mcm.active_mod_idx = next_idx
    end
end

function mcm.on_capture_keydown(ev, doc)
    if ev == nil or doc == nil then
        return
    end
    local focused = rmlui.contexts.main.focus_element
    if not mcm.is_search_input(focused) then
        return
    end
    local key = ev.parameters and ev.parameters["key_identifier"]
    if key == rmlui.key_identifier["ESCAPE"] then
        ev:StopPropagation()
        thief.meta_snd_play("tick")
        mcm.focus_active_tab(doc)
        return
    elseif key == rmlui.key_identifier["DOWN"] or key == rmlui.key_identifier["RETURN"] then
        local active_mod = mcm.visible_mods[mcm.active_mod_idx]
        if active_mod ~= nil and mcm.focus_first_visible_row(doc, active_mod) then
            ev:StopPropagation()
        end
        return
    end
end

function mcm.on_load(doc)
    if mcm_store and not mcm_store.boot_applied then
        mcm_store.boot_apply()
    end
    local init_enabled = (shock2 and shock2.mods_enable) and {} or nil
    mcm.enabled_mods = init_enabled
    mcm.rendered_sig = mcm.rebuild_visible_mods(init_enabled) .. "##"
    mcm.build_var_table()
    mcm.render_ui(doc)
    mcm.attach_sounds(doc)
    mcm.update_ui(doc)
    local body = doc:GetElementById("mcm_body")
    if body ~= nil and body.AddEventListener ~= nil and not mcm.capture_attached then
        mcm.capture_attached = true
        body:AddEventListener("keydown", function(ev)
            mcm.on_capture_keydown(ev, doc)
        end, nil, true)
    end
    mcm.select_mod(doc, mcm.active_mod_idx or 1, false)
    mcm.refresh_advanced_ui(doc)
end

function mcm.on_show(doc)
    mcm.discover_and_refresh(doc)
    mcm.clear_all_searches(doc)
    mcm.sync_from_cfg(doc)
    mcm.select_mod(doc, mcm.active_mod_idx or 1, false)
    if mcm.dirty then
        mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
    else
        mcm.set_status(doc, mcm.is_advanced_enabled() and "Edits cam_user.cfg & user.bnd live" or "")
    end
    mcm.refresh_advanced_ui(doc)
    gscript.autofocus(doc)
end

function mcm.on_keydown(ev, doc)
    local focused = rmlui.contexts.main.focus_element
    if mcm.is_editing_bind(doc, focused) then
        return
    end
    if focused ~= nil and focused.tag_name == "shock2_bind" then
        return
    end

    local key = ev.parameters["key_identifier"]
    if mcm.is_search_input(focused) then
        if key == rmlui.key_identifier["ESCAPE"] then
            ev:StopPropagation()
            thief.meta_snd_play("tick")
            mcm.focus_active_tab(doc)
        elseif key == rmlui.key_identifier["DOWN"] or key == rmlui.key_identifier["RETURN"] then
            local active_mod = mcm.visible_mods[mcm.active_mod_idx]
            if active_mod ~= nil and mcm.focus_first_visible_row(doc, active_mod) then
                ev:StopPropagation()
            end
        end
        return
    end

    local ctrl = ev.parameters["ctrl_key"]
    if (ctrl == 1 or ctrl == true) and key == rmlui.key_identifier["F"] then
        local active_mod = mcm.visible_mods[mcm.active_mod_idx]
        if active_mod ~= nil and active_mod.searchable == true then
            local search_ele = doc:GetElementById("mcm_search_" .. active_mod.id)
            if search_ele ~= nil then
                ev:StopPropagation()
                search_ele:Focus()
                mcm.set_panel_focus(doc, true)
                return
            end
        end
    end

    if key == rmlui.key_identifier["PRIOR"] or key == rmlui.key_identifier["JOY_LEFTSHOULDER"] then
        mcm.cycle_mod(doc, -1)
        return
    elseif key == rmlui.key_identifier["NEXT"] or key == rmlui.key_identifier["JOY_RIGHTSHOULDER"] then
        mcm.cycle_mod(doc, 1)
        return
    elseif key == rmlui.key_identifier["BACK"] or key == rmlui.key_identifier["JOY_FACE_UP"] then
        mcm.reset_active_mod(doc)
        return
    elseif key == rmlui.key_identifier["F5"] or key == rmlui.key_identifier["JOY_FACE_LEFT"] then
        mcm.save(doc)
        return
    end

    if focused == nil then
        return
    end

    if focused.tag_name == "mcm_row" then
        if focused:IsClassSet("mcm_bool") then
            if key == rmlui.key_identifier["RETURN"]
                or key == rmlui.key_identifier["SPACE"]
                or key == rmlui.key_identifier["LEFT"]
                or key == rmlui.key_identifier["RIGHT"] then
                ev:StopPropagation()
                mcm.toggle_bool(focused)
            end
        elseif focused:IsClassSet("mcm_step") then
            if key == rmlui.key_identifier["LEFT"] then
                ev:StopPropagation()
                mcm.step_row(focused, -1)
            elseif key == rmlui.key_identifier["RIGHT"]
                or key == rmlui.key_identifier["RETURN"]
                or key == rmlui.key_identifier["SPACE"] then
                ev:StopPropagation()
                mcm.step_row(focused, 1)
            end
        end
    elseif focused.tag_name == "mcm_mod_item" then
        if key == rmlui.key_identifier["RETURN"]
            or key == rmlui.key_identifier["SPACE"]
            or key == rmlui.key_identifier["RIGHT"] then
            local mod_idx = tonumber(focused.attributes["mcm-mod"])
            if mod_idx then
                ev:StopPropagation()
                mcm.select_mod(doc, mod_idx, true)
            end
        end
    elseif focused.tag_name == "mcm_search_clear" then
        if key == rmlui.key_identifier["RETURN"]
            or key == rmlui.key_identifier["SPACE"] then
            local mod_id = focused.attributes and focused.attributes["mcm-mod-id"] or nil
            if mod_id ~= nil then
                ev:StopPropagation()
                thief.meta_snd_play("tick")
                mcm.clear_search(doc, mod_id, true)
            end
        end
    end
end
