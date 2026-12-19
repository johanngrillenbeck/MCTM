local ctx = reaper.ImGui_CreateContext('Track Selector')

local SCRIPT_DIR = nil

local function add_script_dir_to_package_path()
    local info = debug.getinfo(1, 'S')
    if not info or not info.source then return end
    local source = info.source
    local script_dir = source:match("@?(.*[\\/])")
    if not script_dir then return end
    SCRIPT_DIR = script_dir

    -- Repo layout: Actions/ + ../Helpers/. Also tolerate a flat install.
    local roots = {
        script_dir,
        script_dir .. "../Helpers/",
        script_dir .. "Helpers/",
    }
    local parts = {}
    for _, root in ipairs(roots) do
        parts[#parts + 1] = root .. "?.lua;"
        parts[#parts + 1] = root .. "?/init.lua;"
    end
    package.path = table.concat(parts) .. package.path
end
add_script_dir_to_package_path()

local ok, mctm = pcall(require, "jg_MCTM_Helper")
if not ok or not mctm then reaper.ShowConsoleMsg("Could not require 'jg_MCTM_Helper': " .. tostring(mctm) .. "\n") return end

local ok_vepro, V = pcall(require, "jg_MCTM_VEPro")
if not ok_vepro or not V then
    reaper.ShowConsoleMsg("Could not require 'jg_MCTM_VEPro': " .. tostring(V) .. "\n")
    return
end
V.reset_cache()

local ok_ctrlve, C = pcall(require, "jg_MCTM_CTRLVE")
if not ok_ctrlve or not C then
    reaper.ShowConsoleMsg("Could not require 'jg_MCTM_CTRLVE': " .. tostring(C) .. "\n")
    return
end
local selected_groups = {}
local show_window = true  -- Fenster-Status
local last_routing_error_fingerprint = nil
local search_text = ""
local selected_bus_key = "ALL"  -- "ALL", "UNROUTED", or "BUS:<track>"
local focus_search = true

local function trim(s)
    return (s and s:gsub("^%s+", ""):gsub("%s+$", "")) or ""
end

local function canonical_name(name)
    return trim(name):lower()
end

-- Library prefix convention: the first word of the parsed instrument name.
-- Example: "M OTBW Flute 1" -> parsed name "OTBW Flute 1" -> "OTBW".
local function library_prefix_from_name(name)
    local prefix = tostring(name or ""):match("^%s*(%S+)")
    return prefix or ""
end

-- Match every whitespace-separated search word anywhere in the haystack.
local function matches_search(haystack, query)
    if not query or query == "" then return true end
    haystack = tostring(haystack or ""):lower()
    for word in query:gmatch("%S+") do
        if not haystack:find(word:lower(), 1, true) then
            return false
        end
    end
    return true
end

-- Track Group detection (supports multi-audio child A tracks)
local function build_midi_base_set()
    local set = {}
    for i = 0, reaper.CountTracks(0) - 1 do
        local tr = reaper.GetTrack(0, i)
        local _, name = reaper.GetTrackName(tr)
        local parsed = mctm.parse(name)
        if parsed and mctm.is_midi(parsed) then
            local base = trim(parsed.name)
            if base ~= "" then set[base] = true end
        end
    end
    return set
end

local function group_key_from_parsed(parsed, midi_bases)
    if not parsed then return "" end
    local base = trim(parsed.name)
    if base == "" then return "" end

    -- Multi-audio child A tracks are named like: "<child> (<LIB PARENT>)"
    -- Use the inside parentheses as group key only if a matching MIDI base exists.
    if mctm.is_audio(parsed) then
        local inside = base:match("%((.-)%)%s*$")
        if inside then
            inside = trim(inside)
            if inside ~= "" and midi_bases and midi_bases[inside] then
                return inside
            end
        end
    end

    return base
end

local function isRelevantTrack(track)
    local _, name = reaper.GetTrackName(track)
    local parsed = mctm.parse(name)
    -- relevant if it has an A, M or D prefix
    return mctm.is_audio(parsed) or mctm.is_midi(parsed) or mctm.is_disabled(parsed)
end

local function getTrackNameSafe(track)
    if not track then return "" end
    local _, name = reaper.GetTrackName(track)
    return name or ""
end

local function getTrackNumberSafe(track)
    if not track then return 0 end
    -- IP_TRACKNUMBER: 1-based track index
    local n = reaper.GetMediaTrackInfo_Value(track, "IP_TRACKNUMBER")
    return tonumber(n) or 0
end

local function parseTrack(track)
    local name = getTrackNameSafe(track)
    local parsed = mctm.parse(name)
    return name, parsed
end

local function isBusTrack(track)
    local _, parsed = parseTrack(track)
    return (not mctm.is_audio(parsed))
        and (not mctm.is_midi(parsed))
        and (not mctm.is_ctrl(parsed))
        and (not mctm.is_disabled(parsed))
end

local function getBusForAudioTrack(audio_track)
    -- Repo convention:
    -- - busses are tracks without A/M/CTRL prefixes
    -- - bus association is inferred by presence of receiving audio from A tracks
    -- Implementation:
    -- - consider any audio send destination bus-track
    -- - also consider folder parent (P_PARTRACK) if it's a bus-track
    -- - if multiple unique bus-tracks found -> error
    if not audio_track then return nil, nil end

    local bus_set = {}
    local function add_bus_candidate(bus_tr)
        if bus_tr and bus_tr ~= 0 and isBusTrack(bus_tr) then
            bus_set[bus_tr] = true
        end
    end

    local nsends = reaper.GetTrackNumSends(audio_track, 0)
    for s = 0, (nsends or 0) - 1 do
        local srcchan = reaper.GetTrackSendInfo_Value(audio_track, 0, s, "I_SRCCHAN")
        -- only consider sends that carry audio
        if srcchan and srcchan ~= -1 then
            local dest = reaper.GetTrackSendInfo_Value(audio_track, 0, s, "P_DESTTRACK")
            add_bus_candidate(dest)
        end
    end

    local parent = reaper.GetMediaTrackInfo_Value(audio_track, "P_PARTRACK")
    add_bus_candidate(parent)

    local bus_list = {}
    for tr,_ in pairs(bus_set) do
        table.insert(bus_list, tr)
    end

    if #bus_list > 1 then
        table.sort(bus_list, function(a, b)
            return getTrackNumberSafe(a) < getTrackNumberSafe(b)
        end)
        local names = {}
        for _,tr in ipairs(bus_list) do
            table.insert(names, getTrackNameSafe(tr))
        end
        local a_name = getTrackNameSafe(audio_track)
        return nil, string.format("Audio track '%s' routes to multiple busses: %s", a_name, table.concat(names, ", "))
    end

    if #bus_list == 1 then
        return bus_list[1], nil
    end

    return nil, nil
end

local function getTrackGroups()
    -- returns:
    -- - ordered list of canonical group keys
    -- - groups map keyed by canonical group name
    local order = {}
    local groups = {}

    local midi_bases = build_midi_base_set()

    for i = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, i)
        if isRelevantTrack(track) then
            local _, parsed = parseTrack(track)
            if parsed and (mctm.is_audio(parsed) or mctm.is_midi(parsed)) then
                local group_name = group_key_from_parsed(parsed, midi_bases)
                local key = canonical_name(group_name)
                if key ~= "" then
                    local entry = groups[key]
                    if not entry then
                        entry = {
                            key = key,
                            name = group_name,
                            audio_tracks = {},
                            midi_track = nil,
                            disabled = false,
                        }
                        groups[key] = entry
                        table.insert(order, key)
                    end

                    if mctm.is_audio(parsed) then
                        table.insert(entry.audio_tracks, track)
                    end
                    if mctm.is_midi(parsed) then
                        -- Prefer first MIDI track found for this group
                        if not entry.midi_track then entry.midi_track = track end
                    end
                    if mctm.is_disabled(parsed) then entry.disabled = true end
                end
            end
        end
    end

    table.sort(order, function(a, b)
        return (groups[a].name or a):lower() < (groups[b].name or b):lower()
    end)

    return order, groups
end

local function getBusForGroup(group)
    if not group or not group.audio_tracks or #group.audio_tracks == 0 then
        return nil, nil
    end
    local bus = nil
    for _, atr in ipairs(group.audio_tracks) do
        local b, err = getBusForAudioTrack(atr)
        if err then return nil, err end
        if b then
            if not bus then
                bus = b
            elseif bus ~= b then
                local gname = tostring(group.name or group.key)
                return nil, string.format("Group '%s' routes to multiple busses (multi-audio mismatch).", gname)
            end
        end
    end
    return bus, nil
end

local function getDesiredChecked(key, group)
    local v = selected_groups[key]
    if v == nil then
        return not (group and group.disabled)
    end
    return v
end

local function unselectAllTracks()
    -- 40297: Unselect all tracks
    reaper.Main_OnCommand(40297, 0)
end

local function selectTracks(tracks)
    unselectAllTracks()
    for _, tr in ipairs(tracks or {}) do
        if tr then
            reaper.SetTrackSelected(tr, true)
        end
    end
end

local function dofile_in_script_dir(filename)
    if not SCRIPT_DIR then
        return false, "Could not determine SCRIPT_DIR"
    end
    local path = SCRIPT_DIR .. filename
    local ok, err = pcall(dofile, path)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function loop()
    -- Keep the sticky toolbar usable on narrow windows.
    if type(reaper.ImGui_SetNextWindowSizeConstraints) == "function" then
        reaper.ImGui_SetNextWindowSizeConstraints(ctx, 620, 400, 3.402823e38, 3.402823e38)
    end
    reaper.ImGui_SetNextWindowSize(ctx, 980, 600, reaper.ImGui_Cond_FirstUseEver())
    local visible, open = reaper.ImGui_Begin(ctx, 'Track Selector', show_window)
    show_window = open -- Fenster-Flag aktualisieren

    if visible then
        local group_order, group_map = getTrackGroups()

        -- Build bus categories for the sidebar.
        local bus_groups = {}
        local bus_order = {}
        local routing_errors = {}
        local group_bus_name = {}

        local function ensure_bus_group(bus_key)
            if not bus_groups[bus_key] then
                bus_groups[bus_key] = { key = bus_key, items = {} }
                table.insert(bus_order, bus_key)
            end
            return bus_groups[bus_key]
        end

        for _, key in ipairs(group_order) do
            local group_entry = group_map[key]
            local bus_track, err = nil, nil
            if group_entry then
                bus_track, err = getBusForGroup(group_entry)
            end

            if err then
                table.insert(routing_errors, err)
            end

            local bus_key
            if bus_track then
                bus_key = "BUS:" .. tostring(bus_track)
                local group = ensure_bus_group(bus_key)
                group.bus_track = bus_track
                group.bus_name = getTrackNameSafe(bus_track)
                group.bus_index = getTrackNumberSafe(bus_track)
                table.insert(group.items, key)
            else
                bus_key = "UNROUTED"
                local group = ensure_bus_group(bus_key)
                group.bus_track = nil
                group.bus_name = "Unrouted"
                group.bus_index = 1e9
                table.insert(group.items, key)
            end

            group_bus_name[key] = bus_groups[bus_key].bus_name or ""
        end

        table.sort(bus_order, function(a, b)
            local ga, gb = bus_groups[a], bus_groups[b]
            local ia, ib = (ga and ga.bus_index) or 1e9, (gb and gb.bus_index) or 1e9
            if ia ~= ib then return ia < ib end
            return (ga.bus_name or a):lower() < (gb.bus_name or b):lower()
        end)

        for _, bus_key in ipairs(bus_order) do
            local group = bus_groups[bus_key]
            if group and group.items then
                table.sort(group.items, function(a, b)
                    local ga, gb = group_map[a], group_map[b]
                    return (ga and ga.name or a):lower() < (gb and gb.name or b):lower()
                end)
            end
        end

        -- Fall back to "All Buses" if the selected bus disappeared.
        if selected_bus_key ~= "ALL" and not bus_groups[selected_bus_key] then
            selected_bus_key = "ALL"
        end

        -- Sticky toolbar: selection buttons, apply, and search.
        local select_all_clicked = reaper.ImGui_Button(ctx, "Select All")
        if type(reaper.ImGui_IsItemHovered) == "function" and type(reaper.ImGui_SetTooltip) == "function"
            and reaper.ImGui_IsItemHovered(ctx) then
            reaper.ImGui_SetTooltip(ctx, "Select every instrument currently shown")
        end
        reaper.ImGui_SameLine(ctx)
        local deselect_all_clicked = reaper.ImGui_Button(ctx, "Deselect All")
        if type(reaper.ImGui_IsItemHovered) == "function" and type(reaper.ImGui_SetTooltip) == "function"
            and reaper.ImGui_IsItemHovered(ctx) then
            reaper.ImGui_SetTooltip(ctx, "Deselect every instrument currently shown")
        end

        reaper.ImGui_SameLine(ctx)

        -- green Apply Selection button
        local apply_clicked = false
        local push_ok = type(reaper.ImGui_PushStyleColor) == "function"
            and type(reaper.ImGui_PopStyleColor) == "function"
            and type(reaper.ImGui_ColorConvertDouble4ToU32) == "function"
            and type(reaper.ImGui_Col_Button) == "function"
            and type(reaper.ImGui_Col_ButtonHovered) == "function"
            and type(reaper.ImGui_Col_ButtonActive) == "function"
        if push_ok then
            local col_btn = reaper.ImGui_ColorConvertDouble4ToU32(0.20, 0.70, 0.20, 1.00)
            local col_hov = reaper.ImGui_ColorConvertDouble4ToU32(0.25, 0.80, 0.25, 1.00)
            local col_act = reaper.ImGui_ColorConvertDouble4ToU32(0.18, 0.60, 0.18, 1.00)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(), col_btn)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ButtonHovered(), col_hov)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ButtonActive(), col_act)
        end
        apply_clicked = reaper.ImGui_Button(ctx, "Apply Selection")
        if push_ok then
            reaper.ImGui_PopStyleColor(ctx, 3)
        end

        reaper.ImGui_SameLine(ctx)
        reaper.ImGui_SetNextItemWidth(ctx, -40)
        if focus_search and type(reaper.ImGui_SetKeyboardFocusHere) == "function" then
            reaper.ImGui_SetKeyboardFocusHere(ctx)
            focus_search = false
        end
        local search_changed, new_search_text
        if type(reaper.ImGui_InputTextWithHint) == "function" then
            search_changed, new_search_text = reaper.ImGui_InputTextWithHint(
                ctx,
                "##mctm_search",
                "Search instruments...",
                search_text
            )
        else
            search_changed, new_search_text = reaper.ImGui_InputText(ctx, "##mctm_search", search_text)
        end
        if search_changed and new_search_text then
            search_text = new_search_text
        end
        reaper.ImGui_SameLine(ctx)
        local clear_search_clicked = reaper.ImGui_Button(ctx, "X")
        if type(reaper.ImGui_IsItemHovered) == "function" and type(reaper.ImGui_SetTooltip) == "function"
            and reaper.ImGui_IsItemHovered(ctx) then
            reaper.ImGui_SetTooltip(ctx, "Clear search")
        end
        if clear_search_clicked then
            search_text = ""
            focus_search = true
        end

        reaper.ImGui_Separator(ctx)

        if apply_clicked then
            if #routing_errors > 0 then
                reaper.MB("Routing error(s) detected. Fix routing before applying selection.", "MCTM", 0)
            else
                local to_disable = {}
                local to_enable = {}
                local final_m_selection = {}
                local vepro_jobs = {}

                for _, key in ipairs(group_order) do
                    local grp = group_map[key]
                    local desired = getDesiredChecked(key, grp)

                    if desired and grp and grp.midi_track then
                        table.insert(final_m_selection, grp.midi_track)
                    end

                    if grp and grp.midi_track then
                        table.insert(vepro_jobs, {
                            midi_track = grp.midi_track,
                            base_name = grp.name,
                            desired = desired,
                            label = grp.name,
                        })
                    end

                    if grp then
                        local any_track = grp.midi_track or (grp.audio_tracks and grp.audio_tracks[1])
                        if (not desired) and (not grp.disabled) then
                            if any_track then table.insert(to_disable, any_track) end
                        elseif desired and grp.disabled then
                            if any_track then table.insert(to_enable, any_track) end
                        end
                    end
                end

                local toggle_script = "jg_MCTM_Toggle D prefix and visibility for track pair.lua"

                local failed = false
                local fail_msg = nil

                reaper.Undo_BeginBlock()
                reaper.PreventUIRefresh(1)

                -- The toggle script can sync VE Pro itself when used as a shortcut.
                -- Suppress that here so Apply performs one batched sync for all groups.
                _G.MCTM_SUPPRESS_VEPRO_SYNC = true

                repeat
                    _G.MCTM_FORCE_D_STATE = true
                    if #to_disable > 0 then
                        selectTracks(to_disable)
                        local ok, err = dofile_in_script_dir(toggle_script)
                        if not ok then
                            failed = true
                            fail_msg = "Failed running: " .. toggle_script .. "\n" .. tostring(err)
                            break
                        end
                    end

                    _G.MCTM_FORCE_D_STATE = false
                    if #to_enable > 0 then
                        selectTracks(to_enable)
                        local ok, err = dofile_in_script_dir(toggle_script)
                        if not ok then
                            failed = true
                            fail_msg = "Failed running: " .. toggle_script .. "\n" .. tostring(err)
                            break
                        end
                    end
                until true

                _G.MCTM_FORCE_D_STATE = nil
                _G.MCTM_SUPPRESS_VEPRO_SYNC = false

                reaper.TrackList_AdjustWindows(false)
                reaper.PreventUIRefresh(-1)
                reaper.Undo_EndBlock(failed and "MCTM Apply Selection (failed)" or "MCTM Apply Selection", -1)

                -- VE Pro changes are outside REAPER undo and outside the UI freeze.
                if not failed and #vepro_jobs > 0 then
                    local dry_run = reaper.GetExtState("MCTM", "vepro_dry_run") == "1"
                    local report = V.sync(vepro_jobs, { dry_run = dry_run })
                    local summary = report.summary

                    if summary.errors > 0 then
                        local lines = {
                            string.format("VE Pro sync reported %d error(s).", summary.errors),
                            "",
                        }
                        for index = 1, math.min(#report.errors, 8) do
                            local entry = report.errors[index]
                            local err = entry.error or {}
                            lines[#lines + 1] = string.format(
                                "- %s: %s %s",
                                tostring(entry.label),
                                tostring(err.code or "ERROR"),
                                tostring(err.message or "")
                            )
                        end
                        if #report.errors > 8 then
                            lines[#lines + 1] = "- ..."
                        end
                        reaper.MB(table.concat(lines, "\n"), "MCTM VE Pro sync", 0)
                    elseif dry_run and (summary.would_enable + summary.would_disable) > 0 then
                        reaper.MB(
                            string.format(
                                "Dry run: %d channel(s) would be enabled, %d disabled.\nNo VE Pro changes were applied.\n\nClear ExtState MCTM/vepro_dry_run to apply.",
                                summary.would_enable,
                                summary.would_disable
                            ),
                            "MCTM VE Pro sync",
                            0
                        )
                    end
                end

                -- Connect only the CTRLVE plugin instances the active M tracks
                -- need; take unused ones offline to save CPU.
                if not failed then
                    local ok_ctrlve_sync, ctrlve_err = pcall(C.sync_active, {
                        action_name = "Choose Tracks",
                    })
                    if not ok_ctrlve_sync then
                        reaper.ShowConsoleMsg(
                            "[MCTM] Choose Tracks CTRLVE sync error: " .. tostring(ctrlve_err) .. "\n"
                        )
                    end
                end

                -- Final selection: M tracks for checked instruments
                selectTracks(final_m_selection)

                if failed and fail_msg then
                    reaper.MB(fail_msg, "MCTM", 0)
                end
            end
        end

        -- Sidebar stays visible while the instrument list scrolls.
        local sidebar_width = 190
        reaper.ImGui_BeginChild(ctx, "mctm_bus_categories", sidebar_width, 0)
        do
            if reaper.ImGui_Selectable(ctx, "All Buses##mctm_all_buses", selected_bus_key == "ALL") then
                selected_bus_key = "ALL"
            end
            reaper.ImGui_Separator(ctx)
            for _, bus_key in ipairs(bus_order) do
                local bus = bus_groups[bus_key]
                local bus_name = (bus and bus.bus_name) or ""
                if bus_name == "" then bus_name = "(Unnamed bus)" end
                local label = bus_name .. "##" .. bus_key
                if reaper.ImGui_Selectable(ctx, label, selected_bus_key == bus_key) then
                    selected_bus_key = bus_key
                end
            end
        end
        reaper.ImGui_EndChild(ctx)

        -- The selected bus and search text are up to date now, so build the
        -- main list for this frame without a one-frame delay.
        local source_keys = group_order
        local selected_bus_name = "All Buses"
        if selected_bus_key ~= "ALL" then
            local bus_group = bus_groups[selected_bus_key]
            source_keys = (bus_group and bus_group.items) or {}
            selected_bus_name = (bus_group and bus_group.bus_name) or selected_bus_key
            if selected_bus_name == "" then selected_bus_name = "(Unnamed bus)" end
        end

        local library_order = {}
        local library_map = {}
        local visible_keys = {}

        for _, key in ipairs(source_keys) do
            local grp = group_map[key]
            local lib_name = library_prefix_from_name(grp and grp.name or key)
            if lib_name == "" then lib_name = "(No library)" end

            local haystack = table.concat({
                (grp and grp.name) or key,
                lib_name,
                group_bus_name[key] or selected_bus_name,
            }, "\n")

            if matches_search(haystack, search_text) then
                local lib_key = lib_name:lower()
                local section = library_map[lib_key]
                if not section then
                    section = { name = lib_name, items = {} }
                    library_map[lib_key] = section
                    table.insert(library_order, lib_key)
                end
                table.insert(section.items, key)
                table.insert(visible_keys, key)
            end
        end

        table.sort(library_order, function(a, b)
            return library_map[a].name:lower() < library_map[b].name:lower()
        end)

        if select_all_clicked then
            for _, key in ipairs(visible_keys) do selected_groups[key] = true end
        end
        if deselect_all_clicked then
            for _, key in ipairs(visible_keys) do selected_groups[key] = false end
        end

        reaper.ImGui_SameLine(ctx)

        -- Main list scrolls independently; toolbar and sidebar stay put.
        reaper.ImGui_BeginChild(ctx, "mctm_instrument_list", 0, 0)
        do
            if #routing_errors > 0 then
                reaper.ImGui_Text(ctx, "Routing error(s) detected. Fix routing and run again:")
                for _, msg in ipairs(routing_errors) do
                    reaper.ImGui_TextWrapped(ctx, msg)
                end

                -- also log to console for copy/paste (but avoid spamming every frame)
                local fingerprint = table.concat(routing_errors, "\n")
                if fingerprint ~= last_routing_error_fingerprint then
                    last_routing_error_fingerprint = fingerprint
                    reaper.ShowConsoleMsg("\n[MCTM Choose Tracks] Routing error(s):\n")
                    for _, msg in ipairs(routing_errors) do
                        reaper.ShowConsoleMsg("- " .. msg .. "\n")
                    end
                end
            else
                last_routing_error_fingerprint = nil

                if #library_order == 0 then
                    local empty_message
                    if search_text ~= "" then
                        if selected_bus_key ~= "ALL" then
                            empty_message = "No instruments match your search in this bus. Try All Buses."
                        else
                            empty_message = "No instruments match your search."
                        end
                    elseif selected_bus_key ~= "ALL" then
                        empty_message = "No instruments in this bus."
                    else
                        empty_message = "No instruments found."
                    end
                    reaper.ImGui_Text(ctx, empty_message)
                else
                    for _, lib_key in ipairs(library_order) do
                        local section = library_map[lib_key]
                        reaper.ImGui_Text(ctx, section.name)
                        if reaper.ImGui_Indent then reaper.ImGui_Indent(ctx, 12) end
                        for _, key in ipairs(section.items) do
                            local grp = group_map[key]
                            local label = ((grp and grp.name) or key) .. "##" .. key
                            local checked = getDesiredChecked(key, grp)
                            local changed, new_state = reaper.ImGui_Checkbox(ctx, label, checked)
                            if changed then
                                selected_groups[key] = new_state
                            end
                        end
                        if reaper.ImGui_Indent then reaper.ImGui_Unindent(ctx, 12) end
                        reaper.ImGui_Separator(ctx)
                    end
                end
            end
        end
        reaper.ImGui_EndChild(ctx)

        reaper.ImGui_End(ctx)
    end

    if show_window then
        reaper.defer(loop)
    end
end

loop()
