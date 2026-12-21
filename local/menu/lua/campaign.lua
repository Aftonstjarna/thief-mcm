campaign = {}

-- Select or load a campaign
function campaign.select(ele)
    if ele:IsClassSet("selected") then
        local fmname = ele.attributes and ele.attributes["fmname"]
        local top = kex and kex.get_document_from_top and kex.get_document_from_top(0) or nil
        local doc = top and top.document or nil
        if vmm_core and vmm_core.before_campaign_load then
            local ok, why = pcall(function()
                if not doc then error("Campaign dialog missing") end
                local ready, err = vmm_core.before_campaign_load(doc, fmname)
                if not ready then error(err or "Profile switch blocked") end
            end)
            if not ok then
                pcall(print, "[MCM] VMM profile switch failed; native load continues: " .. tostring(why))
                if vmm_core.switch_fallback then
                    local cleared, err = pcall(vmm_core.switch_fallback, fmname)
                    if not cleared then
                        pcall(print, "[MCM] VMM switch fallback failed: " .. tostring(err))
                    end
                end
            end
        end
        if mcm_store and mcm_store.run_pre_campaign_hooks then
            mcm_store.run_pre_campaign_hooks(doc, fmname, "manual")
        end
        if mcm_store and mcm_store.clear_fm_mission_cfg then
            mcm_store.clear_fm_mission_cfg()
        end
        thief.load_campaign()
        if mcm_store and mcm_store.on_campaign_loaded then
            mcm_store.on_campaign_loaded(fmname)
        end
        if vmm_core and vmm_core.after_campaign_load then
            local ok, err = pcall(vmm_core.after_campaign_load, fmname)
            if not ok then
                pcall(print, "[MCM] VMM after_campaign_load failed: " .. tostring(err))
            end
        end
        if mcm_store and mcm_store.run_post_campaign_hooks then
            mcm_store.run_post_campaign_hooks(doc, fmname, "manual")
        end
        kex.pop_menu()
        kex.reload_all_documents()
    else
        local fmname = ele.attributes["fmname"]
        thief.select_campaign(fmname)
    end
end

-- Cancel the extraction process
function campaign.cancel_extract()
    thief.cancel_extract()
end

-- When the campaign list is loaded
function campaign.on_load()
    thief.build_campaign_list()
end

-- When the campaign list is shown
function campaign.on_show()
    local doc = kex.get_document_from_top(0)
    local ele = doc.document:QuerySelector("campaign.selected")
    if ele then
        ele:Focus()
    end
end
