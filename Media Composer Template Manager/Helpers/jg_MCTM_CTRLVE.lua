-- jg_MCTM_CTRLVE.lua
-- Takes the Vienna Ensemble Pro plugin on every CTRLVE track offline or online.
-- Bringing the plugins back online makes VE Pro search for its preserved
-- instances again, which reconnects instances that were started after REAPER.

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

local function collect_targets()
    local targets = {}
    local scanned_tracks = 0

    for index = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, index)
        local _, track_name = reaper.GetTrackName(track)
        if is_ctrlve_track(track_name) then
            scanned_tracks = scanned_tracks + 1

            local fx_count = reaper.TrackFX_GetCount(track) or 0
            for fx = 0, fx_count - 1 do
                local _, fx_name = reaper.TrackFX_GetFXName(track, fx, '')
                if is_vepro_fx_name(fx_name) then
                    targets[#targets + 1] = {
                        track = track,
                        track_name = track_name,
                        fx = fx,
                        fx_name = fx_name,
                        offline = to_bool(reaper.TrackFX_GetOffline(track, fx)),
                    }
                end
            end
        end
    end

    return targets, scanned_tracks
end

local function show_error(action_name, err)
    local message = string.format('[MCTM] %s error: %s', action_name, tostring(err))
    reaper.ShowConsoleMsg(message .. '\n')
    reaper.ShowMessageBox(message, action_name, 0)
end

local function set_offline_state(offline, action_name)
    local targets, scanned_tracks = collect_targets()

    if #targets == 0 then
        reaper.ShowMessageBox(
            'No "Vienna Ensemble Pro" plugin was found on any CTRLVE track.',
            action_name,
            0
        )
        return
    end

    local changed = {}
    local already_in_state = 0
    for _, target in ipairs(targets) do
        if target.offline == offline then
            already_in_state = already_in_state + 1
        else
            changed[#changed + 1] = target
        end
    end

    if #changed > 0 then
        reaper.Undo_BeginBlock()
        reaper.PreventUIRefresh(1)

        local ok_run, err = xpcall(function()
            for _, target in ipairs(changed) do
                reaper.TrackFX_SetOffline(target.track, target.fx, offline)
            end
        end, debug.traceback)

        reaper.TrackList_AdjustWindows(false)
        reaper.PreventUIRefresh(-1)
        reaper.Undo_EndBlock(action_name, -1)

        if not ok_run then
            show_error(action_name, err)
            return
        end
    end

    local state_text = offline and 'offline' or 'online'
    reaper.ShowConsoleMsg(string.format(
        '[MCTM] %s: %d plugin(s) set %s, %d already %s, %d CTRLVE track(s) scanned.\n',
        action_name,
        #changed,
        state_text,
        already_in_state,
        state_text,
        scanned_tracks
    ))
end

function M.set_offline()
    set_offline_state(true, 'CTRLVE set offline')
end

function M.bring_online()
    set_offline_state(false, 'CTRLVE bring online')
end

return M
