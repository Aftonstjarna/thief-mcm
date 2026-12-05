-- Mod Configuration Menu (MCM) Controller
-- Reads/writes cam_user.cfg variables via the Dark Engine quest-stat bridge
-- and edits user.bnd keybinds via native <shock2_bind> widgets.

mcm = {
    active_mod_idx = 1,
    vars = {},
    var_index = {},
    dirty = false
}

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

function mcm.build_var_table()
    mcm.vars = {}
    mcm.var_index = {}

    for _, mod_def in ipairs(mcm_registry.mods) do
        if mod_def.items then
            for _, item in ipairs(mod_def.items) do
                if item.var and (item.type == "bool" or item.type == "flag" or item.type == "int" or item.type == "enum" or item.type == "choice") then
                    if not mcm.var_index[item.var] then
                        local idx = #mcm.vars + 1
                        mcm.var_index[item.var] = idx
                        mcm.vars[idx] = {
                            var = item.var,
                            type = item.type,
                            default = item.default or 0,
                            default_idx = item.default_idx or 1,
                            options = item.options
                        }
                    end
                end
            end
        end
    end
end

function mcm.sync_from_cfg()
    for i, entry in ipairs(mcm.vars) do
        local q = "_mcm_v_" .. i
        kex.execute("quest_delete " .. q)
        if entry.type == "flag" then
            kex.execute("ifdef " .. entry.var .. " quest_create " .. q .. ",1")
            kex.execute("ifndef " .. entry.var .. " quest_create " .. q .. ",0")
        elseif entry.type == "choice" then
            kex.execute("ifndef " .. entry.var .. " quest_create " .. q .. "," .. tostring(entry.default_idx or 1))
            kex.execute("ifdef " .. entry.var .. " quest_create " .. q .. ",0")
            kex.execute("ifdef " .. entry.var .. " eval " .. entry.var .. " set _mcm_m_%s 1")
            for opt_i, opt in ipairs(entry.options or {}) do
                if opt[1] ~= nil then
                    local cands = { tostring(opt[1]) }
                    if opt.aliases then
                        for _, a in ipairs(opt.aliases) do
                            table.insert(cands, tostring(a))
                        end
                    end
                    for _, cand in ipairs(cands) do
                        kex.execute("ifdef _mcm_m_" .. cand .. " quest_delete " .. q)
                        kex.execute("ifdef _mcm_m_" .. cand .. " quest_create " .. q .. "," .. tostring(opt_i))
                    end
                end
            end
            kex.execute("ifdef " .. entry.var .. " eval " .. entry.var .. " unset _mcm_m_%s")
        else
            kex.execute("ifdef " .. entry.var .. " eval " .. entry.var .. " quest_create " .. q .. ",%s")
            kex.execute("ifndef " .. entry.var .. " quest_create " .. q .. "," .. tostring(entry.default))
        end
    end

    -- stats[0] is reserved as _mcm_zero (always 0) so hidden tpl_sim / sim_map
    -- elements watching stats[0].value != 0 can never trigger accidentally.
    thief.clear_stats()
    thief.push_stat("_mcm_zero")
    for i = 1, #mcm.vars do
        thief.push_stat("_mcm_v_" .. i)
    end
    thief.refresh_stats()

    for i = 1, #mcm.vars do
        kex.execute("quest_delete _mcm_v_" .. i)
    end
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

function mcm.set_var(doc, var_entry, new_val)
    if var_entry.type == "flag" then
        if new_val ~= 0 then
            kex.execute("set " .. var_entry.var .. " 1")
        else
            kex.execute("unset " .. var_entry.var)
        end
    else
        kex.execute("set " .. var_entry.var .. " " .. tostring(new_val))
    end
    mcm.dirty = true
    mcm.sync_from_cfg()
    mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
end

function mcm.set_choice(doc, var_entry, opt_idx)
    local opts = var_entry.options or {}
    local opt = opts[opt_idx]
    if not opt then
        return
    end
    if opt[1] == nil then
        kex.execute("unset " .. var_entry.var)
    else
        kex.execute("set " .. var_entry.var .. " " .. tostring(opt[1]))
    end
    mcm.dirty = true
    mcm.sync_from_cfg()
    mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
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
    local mod_def = mcm_registry.mods[mod_idx]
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

function mcm.on_panel_focus(ele)
    if ele ~= nil and ele.owner_document ~= nil then
        mcm.set_panel_focus(ele.owner_document, true)
    end
    mcm.show_desc(ele)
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
        if item.type == "bind" then
            key_ele.inner_rml = mcm.escape_xml("user.bnd: " .. tostring(item.command or ""))
        elseif item.var then
            local def_label = tostring(item.default or 0)
            if item.type == "choice" and item.options then
                local def_opt = item.options[item.default_idx or 1]
                if def_opt and def_opt[2] then
                    def_label = tostring(def_opt[2])
                end
            end
            key_ele.inner_rml = mcm.escape_xml("cam_user.cfg: " .. tostring(item.var) .. " (default " .. def_label .. ")")
        else
            key_ele.inner_rml = ""
        end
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

    local cur = tonumber(ele.attributes.cur)
    if cur == nil then
        cur = var_entry.default or 0
    end
    local next_val = (cur ~= 0) and 0 or 1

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

    local cur = tonumber(row.attributes.cur)
    if item.type == "choice" and item.options and #item.options > 0 then
        local opts = item.options
        local next_idx
        if cur == nil or cur == 0 then
            next_idx = (dir > 0) and (item.default_idx or 1) or #opts
        else
            next_idx = ((cur - 1 + dir) % #opts) + 1
        end
        thief.meta_snd_play("select")
        mcm.set_choice(row.owner_document, var_entry, next_idx)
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

function mcm.build_stepper_value_rml(item, stat_idx)
    local val_expr = "stats[" .. stat_idx .. "].value"
    if item.type == "choice" and item.options then
        local parts = { '<span data-if="' .. val_expr .. ' == 0">Custom</span>' }
        for opt_i, opt in ipairs(item.options) do
            local ol = mcm.escape_xml(opt[2])
            table.insert(parts, '<span data-if="' .. val_expr .. ' == ' .. opt_i .. '">' .. ol .. '</span>')
        end
        return table.concat(parts, "")
    end
    if item.type == "enum" and item.options then
        local parts = {}
        local known_conds = {}
        for _, opt in ipairs(item.options) do
            local ov = opt[1]
            local ol = mcm.escape_xml(opt[2])
            table.insert(parts, '<span data-if="' .. val_expr .. ' == ' .. ov .. '">' .. ol .. '</span>')
            table.insert(known_conds, val_expr .. " != " .. ov)
        end
        if #known_conds > 0 then
            table.insert(parts, '<span data-if="' .. table.concat(known_conds, " &amp;&amp; ") .. '">{{ ' .. val_expr .. ' }}</span>')
        end
        return table.concat(parts, "")
    end

    local prefix = mcm.escape_xml(item.prefix or "")
    local suffix = mcm.escape_xml(item.suffix or "")
    if item.zero_label then
        local zlbl = mcm.escape_xml(item.zero_label)
        return '<span data-if="' .. val_expr .. ' == 0">' .. zlbl .. '</span>'
            .. '<span data-if="' .. val_expr .. ' != 0">' .. prefix .. '{{ ' .. val_expr .. ' }}' .. suffix .. '</span>'
    end
    return '<span>' .. prefix .. '{{ ' .. val_expr .. ' }}' .. suffix .. '</span>'
end

function mcm.render_ui(doc)
    local sidebar = doc:GetElementById("mcm_sidebar")
    local panels = doc:GetElementById("mcm_panels")
    if sidebar == nil or panels == nil then
        return
    end

    local side_parts = {}
    local panel_parts = {}

    local prev_pinned = false
    for m_idx, mod_def in ipairs(mcm_registry.mods) do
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
            table.insert(rows, '<mcm_subtitle>' .. mcm.escape_xml(mod_def.subtitle) .. '</mcm_subtitle>')
        end

        for i_idx, item in ipairs(mod_def.items or {}) do
            if item.type == "header" then
                table.insert(rows, '<mcm_section>' .. mcm.escape_xml(item.label) .. '</mcm_section>')
            elseif item.type == "bind" then
                local filter = mcm.escape_xml(item.filter or "kbm")
                local label = mcm.escape_xml(item.label or "")
                local command = mcm.escape_xml(item.command or "")
                table.insert(rows,
                    '<div class="mcm_bind_wrap"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' onmouseover="mcm.show_desc(element)"'
                    .. ' onfocus="mcm.on_panel_focus(element)">'
                    .. '<shock2_bind filter="' .. filter .. '" label="' .. label .. '" command="' .. command .. '" />'
                    .. '</div>'
                )
            elseif item.type == "bool" or item.type == "flag" then
                local stat_idx = mcm.var_index[item.var]
                local val_expr = "stats[" .. stat_idx .. "].value"
                table.insert(rows,
                    '<mcm_row class="mcm_bool"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' data-attr-cur="' .. val_expr .. '"'
                    .. ' data-class-checked="' .. val_expr .. ' != 0"'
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
            elseif item.type == "int" or item.type == "enum" or item.type == "choice" then
                local stat_idx = mcm.var_index[item.var]
                local val_expr = "stats[" .. stat_idx .. "].value"
                local val_rml = mcm.build_stepper_value_rml(item, stat_idx)
                table.insert(rows,
                    '<mcm_row class="mcm_step"'
                    .. ' mcm-mod="' .. m_idx .. '"'
                    .. ' mcm-item="' .. i_idx .. '"'
                    .. ' data-attr-cur="' .. val_expr .. '"'
                    .. ' onclick="mcm.step_row(element, 1)"'
                    .. ' onfocus="mcm.on_panel_focus(element)"'
                    .. ' onmouseover="mcm.show_desc(element)">'
                    .. '<mcm_label>' .. mcm.escape_xml(item.label) .. '</mcm_label>'
                    .. '<mcm_stepper>'
                    .. '<mcm_arrow class="dec" onclick="mcm.step_arrow(element, -1, event)"></mcm_arrow>'
                    .. '<mcm_value>' .. val_rml .. '</mcm_value>'
                    .. '<mcm_arrow class="inc" onclick="mcm.step_arrow(element, 1, event)"></mcm_arrow>'
                    .. '</mcm_stepper>'
                    .. '</mcm_row>'
                )
            end
        end

        table.insert(panel_parts,
            '<mcm_panel id="mcm_panel_' .. safe_id .. '">'
            .. table.concat(rows, "\n")
            .. '</mcm_panel>'
        )
    end

    sidebar.inner_rml = table.concat(side_parts, "\n")
    panels.inner_rml = table.concat(panel_parts, "\n")
end

function mcm.select_mod(doc, idx, focus_first)
    if doc == nil or #mcm_registry.mods == 0 then
        return
    end
    if idx < 1 then
        idx = #mcm_registry.mods
    elseif idx > #mcm_registry.mods then
        idx = 1
    end

    local changed = (mcm.active_mod_idx ~= idx)
    mcm.active_mod_idx = idx
    if focus_first and changed then
        thief.meta_snd_play("select")
    end

    local active_mod = mcm_registry.mods[idx]
    for i, mod_def in ipairs(mcm_registry.mods) do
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
        desc_ele.inner_rml = mcm.escape_xml(active_mod.subtitle or "")
    end
    if key_ele ~= nil then
        key_ele.inner_rml = ""
    end

    if focus_first and active_mod ~= nil then
        local panel = doc:GetElementById("mcm_panel_" .. active_mod.id)
        if panel ~= nil then
            local first = panel:QuerySelector("mcm_row, shock2_bind")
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
    if doc == nil or #mcm_registry.mods == 0 then
        return
    end
    local active_mod = mcm_registry.mods[mcm.active_mod_idx]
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
    if mcm.is_in_panel(focused) then
        thief.meta_snd_play("tick")
        mcm.focus_active_tab(doc)
        return
    end
    mcm.close()
end

function mcm.cycle_mod(doc, dir)
    if #mcm_registry.mods == 0 then
        return
    end
    thief.meta_snd_play("select")
    local next_idx = ((mcm.active_mod_idx - 1 + dir) % #mcm_registry.mods) + 1
    mcm.select_mod(doc, next_idx, false)
    local tab = doc:GetElementById("mcm_tab_" .. mcm_registry.mods[next_idx].id)
    if tab ~= nil then
        tab:Focus()
    end
end

function mcm.reset_active_mod(doc)
    local mod_def = mcm_registry.mods[mcm.active_mod_idx]
    if not mod_def or not mod_def.items then
        return
    end
    for _, item in ipairs(mod_def.items) do
        if item.var and mcm.var_index[item.var] then
            local entry = mcm.vars[mcm.var_index[item.var]]
            if entry.type == "flag" then
                if (item.default or 0) ~= 0 then
                    kex.execute("set " .. entry.var .. " 1")
                else
                    kex.execute("unset " .. entry.var)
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
    thief.meta_snd_play("select")
    mcm.dirty = true
    mcm.sync_from_cfg()
    mcm.set_status(doc, "Reset " .. mod_def.title .. " defaults (auto-saves on Back)")
end

function mcm.save(doc)
    thief.save_config()
    thief.meta_snd_play("select")
    mcm.dirty = false
    mcm.set_status(doc, "Saved to cam_user.cfg & user.bnd")
end

function mcm.close()
    thief.save_config()
    mcm.dirty = false
    thief.clear_stats()
    thief.refresh_stats()
    kex.pop_menu()
end

function mcm.attach_sounds(doc)
    for _, tag in ipairs({ "mcm_mod_item", "mcm_row", "mcm_arrow", "mcm_action_btn" }) do
        local eles = doc:GetElementsByTagName(tag)
        for _, ele in ipairs(eles) do
            gscript.hover_tick(ele)
        end
    end
end

function mcm.on_load(doc)
    mcm.sort_mods()
    mcm.build_var_table()
    mcm.render_ui(doc)
    mcm.attach_sounds(doc)
    mcm.sync_from_cfg()
    mcm.select_mod(doc, mcm.active_mod_idx or 1, false)
end

function mcm.on_show(doc)
    mcm.sync_from_cfg()
    mcm.select_mod(doc, mcm.active_mod_idx or 1, false)
    if mcm.dirty then
        mcm.set_status(doc, "Changes active immediately (auto-saves on Back)")
    else
        mcm.set_status(doc, "Edits cam_user.cfg & user.bnd live")
    end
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
    end
end
