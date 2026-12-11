campaign = {}

-- Select or load a campaign
function campaign.select(ele)
    if ele:IsClassSet("selected") then
        local fmname = ele.attributes and ele.attributes["fmname"]
        if mcm_store and mcm_store.clear_fm_mission_cfg then
            mcm_store.clear_fm_mission_cfg()
        end
        thief.load_campaign()
        if mcm_store and mcm_store.on_campaign_loaded then
            mcm_store.on_campaign_loaded(fmname)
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
