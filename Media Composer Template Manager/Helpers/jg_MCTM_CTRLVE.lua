-- jg_MCTM_CTRLVE.lua
-- Manages the Vienna Ensemble Pro plugin online/offline state on CTRLVE tracks.
--
-- Offline fully unloads the plugin and drops the instance to 0% CPU. Bringing
-- it back online makes VE Pro search for its preserved instance again, which
-- reconnects instances that were started after REAPER.
--
-- Active M tracks (M tracks without the D prefix) determine which CTRLVE
-- tracks are needed: an M track's sends point at the CTRLVE track whose plugin
-- instance it uses. CTRLVE tracks with no active M track referencing them are
-- taken offline.

-- Make sure the sibling helper is findable even if the caller only added Actions/.
do
    local info = debug.getinfo(1, 'S')
    local src = info and info.source
    if src then
        local dir = src:match('@?(.*[\\/])')
        if dir then
            package.path = dir .. '?.lua;' .. dir .. '?/init.lua;' .. package.path
        end
    end
end

local mctm = require('jg_MCTM_Helper')

local M = {}

local VEPRO_FX_NAME = 'vienna ensemble pro'

local function to_bool(value)
    return value == true or value == 1 or value == 1.0
end

-- CTRLVE tracks are named like "CTRLVE1" (no space after CTRL), so they do not
-- parse as CTRL-prefixed tracks in jg_MCTM_Helper. Match the name directly.
local function is_ctrlve_track(name)
    return tostring(name or ''):upper():match('^CTRL%s*VE') ~= nil
end

local function is_vepro_fx_name(name)
    return tostring(name or ''):lower():find(VEPRO_FX_NAME, 1, true) ~= nil
end

local function track_number(track)
    local n = reaper.GetMediaTrackInfo_Value(track, 'IP_TRACKNUMBER')
    return math.floor((tonumber(n) or 0) + 0.5)
end

-- Returns a list of CTRLVE tracks that host a Vienna Ensemble Pro plugin:
--   { { track, track_name, fx_list = { { index, name, offline } } } }
local function collect_tracks()
    local entries = {}
    local by_number = {}
    local scanned_tracks = 0

    for index = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, index)
        local _, track_name = reaper.GetTrackName(track)
        if is_ctrlve_track(track_name) then
            scanned_tracks = scanned_tracks + 1

            local fx_list = {}
            local fx_count = reaper.TrackFX_GetCount(track) or 0
            for fx = 0, fx_count - 1 do
                local _, fx_name = reaper.TrackFX_GetFXName(track, fx, '')
                if is_vepro_fx_name(fx_name) then
                    fx_list[#fx_list + 1] = {
                        index = fx,
                        name = fx_name,
                        offline = to_bool(reaper.TrackFX_GetOffline(track, fx)),
                    }
                end
            end

            if #fx_list > 0 then
                local entry = {
                    track = track,
                    track_name = track_name,
                    fx_list = fx_list,
                }
                entries[#entries + 1] = entry
                by_number[track_number(track)] = entry
            end
        end
    end

    return entries, by_number, scanned_tracks
end

-- Return the set of CTRLVE track entries referenced by at least one active M
-- track, plus the number of active M tracks seen. D M tracks are ignored.
local function collect_needed(by_number)
    local needed = {}
    local active_m_tracks = 0

    for index = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, index)
        local _, track_name = reaper.GetTrackName(track)
        local parsed = mctm.parse(track_name)

        if mctm.is_midi(parsed) and not mctm.is_disabled(parsed) then
            active_m_tracks = active_m_tracks + 1

            local send_count = reaper.GetTrackNumSends(track, 0) or 0
            for send = 0, send_count - 1 do
                local dest = reaper.GetTrackSendInfo_Value(track, 0, send, 'P_DESTTRACK')
                if dest then
                    local entry = by_number[track_number(dest)]
                    if entry then
                        needed[entry] = true
                    end
                end
            end
        end
    end

    return needed, active_m_tracks
end

local function show_error(action_name, err)
    local message = string.format('[MCTM] %s error: %s', action_name, tostring(err))
    reaper.ShowConsoleMsg(message .. '\n')
    reaper.ShowMessageBox(message, action_name, 0)
end

-- Apply a list of { track, fx_index, offline } changes in one undo block.
local function apply_changes(changes, action_name)
    if #changes == 0 then
        return true
    end

    reaper.Undo_BeginBlock()
    reaper.PreventUIRefresh(1)

    local ok_run, err = xpcall(function()
        for _, change in ipairs(changes) do
            reaper.TrackFX_SetOffline(change.track, change.fx_index, change.offline)
        end
    end, debug.traceback)

    reaper.TrackList_AdjustWindows(false)
    reaper.PreventUIRefresh(-1)
    reaper.Undo_EndBlock(action_name, -1)

    if not ok_run then
        show_error(action_name, err)
        return false
    end

    return true
end

local function set_offline_state(offline, action_name)
    local entries, _, scanned_tracks = collect_tracks()

    if #entries == 0 then
        reaper.ShowMessageBox(
            'No "Vienna Ensemble Pro" plugin was found on any CTRLVE track.',
            action_name,
            0
        )
        return
    end

    local changes = {}
    local already_in_state = 0

    for _, entry in ipairs(entries) do
        for _, fx in ipairs(entry.fx_list) do
            if fx.offline == offline then
                already_in_state = already_in_state + 1
            else
                changes[#changes + 1] = {
                    track = entry.track,
                    fx_index = fx.index,
                    offline = offline,
                }
            end
        end
    end

    if not apply_changes(changes, action_name) then
        return
    end

    local state_text = offline and 'offline' or 'online'
    reaper.ShowConsoleMsg(string.format(
        '[MCTM] %s: %d plugin(s) set %s, %d already %s, %d CTRLVE track(s) scanned.\n',
        action_name,
        #changes,
        state_text,
        already_in_state,
        state_text,
        scanned_tracks
    ))
end

-- Reconcile every CTRLVE track with the active M tracks:
--   - referenced by at least one active M track -> plugin online
--   - referenced by none                          -> plugin offline
-- Only plugins whose state actually differs are touched.
function M.sync_active(opts)
    opts = opts or {}
    local action_name = opts.action_name or 'Sync vepro online'

    local entries, by_number, scanned_tracks = collect_tracks()
    local needed, active_m_tracks = collect_needed(by_number)

    local changes = {}
    local online_tracks, offline_tracks = 0, 0
    local brought_online, set_offline, already_online, already_offline = 0, 0, 0, 0

    for _, entry in ipairs(entries) do
        local want_online = needed[entry] == true
        local track_changed = false

        for _, fx in ipairs(entry.fx_list) do
            local want_offline = not want_online
            if fx.offline ~= want_offline then
                changes[#changes + 1] = {
                    track = entry.track,
                    fx_index = fx.index,
                    offline = want_offline,
                }
                track_changed = true
            end
        end

        if want_online then
            online_tracks = online_tracks + 1
            if track_changed then
                brought_online = brought_online + 1
            else
                already_online = already_online + 1
            end
        else
            offline_tracks = offline_tracks + 1
            if track_changed then
                set_offline = set_offline + 1
            else
                already_offline = already_offline + 1
            end
        end
    end

    local report = {
        action_name = action_name,
        scanned_tracks = scanned_tracks,
        ctrlve_tracks = #entries,
        active_m_tracks = active_m_tracks,
        online = online_tracks,
        offline = offline_tracks,
        brought_online = brought_online,
        set_offline = set_offline,
        already_online = already_online,
        already_offline = already_offline,
        changed_fx = #changes,
        ok = true,
    }

    if #entries == 0 then
        reaper.ShowConsoleMsg(string.format(
            '[MCTM] %s: no "Vienna Ensemble Pro" plugin found on any CTRLVE track (%d CTRLVE track(s) scanned).\n',
            action_name,
            scanned_tracks
        ))
        return report
    end

    if not apply_changes(changes, action_name) then
        report.ok = false
        return report
    end

    reaper.ShowConsoleMsg(string.format(
        '[MCTM] %s: %d active M track(s); %d CTRLVE track(s) online (%d brought online, %d already online), %d offline (%d set offline, %d already offline).\n',
        action_name,
        active_m_tracks,
        online_tracks,
        brought_online,
        already_online,
        offline_tracks,
        set_offline,
        already_offline
    ))

    return report
end

function M.set_offline()
    set_offline_state(true, 'CTRLVE set offline')
end

function M.bring_online()
    set_offline_state(false, 'CTRLVE bring online')
end

return M
