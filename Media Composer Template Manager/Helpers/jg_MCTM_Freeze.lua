-- jg_MCTM_Freeze.lua
-- Shared freeze/unfreeze logic for Media Composer Template Manager (MCTM).
--
-- Target classification:
--   A / M              -> external VE Pro group
--   N                  -> native track (freeze requires an instrument; unfreeze uses frozen state)
--   no known prefix    -> native/whole-track target
--   B / FX             -> native/whole-track target (freeze asks for confirmation)
--   D / CTRL           -> skipped
--
-- Freeze uses REAPER's multichannel freeze (40877) once for all render targets.
-- Unfreeze uses REAPER's unfreeze (41644) once for all frozen targets.
-- Routine console output is controlled by M.set_debug(); errors always print.
--
-- TODO (future): optional "Keep FX online" smart freeze. See README.md and
-- Docs/index.md for the deferred design.

local M = {}

local ok_helper, mctm = pcall(require, 'jg_MCTM_Helper')
if not ok_helper or not mctm then
    error('Could not require jg_MCTM_Helper.lua: ' .. tostring(mctm))
end

local FREEZE_ACTION_ID = 40877
local UNFREEZE_ACTION_ID = 41644
local UNSELECT_ALL_ACTION_ID = 40297

local debug_enabled = false

local function log_debug(message)
    if debug_enabled then
        reaper.ShowConsoleMsg(message)
    end
end

local function log_error(message)
    reaper.ShowConsoleMsg(message)
end

function M.set_debug(enabled)
    debug_enabled = enabled and true or false
end

local function trim(s)
    return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function get_track_name(track)
    local _, name = reaper.GetTrackName(track)
    return name or ''
end

local function get_selected_tracks()
    local tracks = {}
    for i = 0, reaper.CountSelectedTracks(0) - 1 do
        tracks[#tracks + 1] = reaper.GetSelectedTrack(0, i)
    end
    return tracks
end

local function select_tracks(tracks)
    reaper.Main_OnCommand(UNSELECT_ALL_ACTION_ID, 0)
    for _, track in ipairs(tracks) do
        if track then
            reaper.SetTrackSelected(track, true)
        end
    end
end

local function is_track_frozen(track)
    local ok_count, count = pcall(reaper.GetMediaTrackInfo_Value, track, 'I_FREEZECOUNT')
    count = ok_count and (tonumber(count) or 0) or 0
    if count > 0 then
        return true
    end

    -- Fallback for older REAPER builds.
    local ok_legacy, legacy = pcall(reaper.GetMediaTrackInfo_Value, track, 'I_FROZEN')
    legacy = ok_legacy and (tonumber(legacy) or 0) or 0
    return legacy > 0
end

local function has_instrument(track)
    local ok_instrument, instrument = pcall(reaper.TrackFX_GetInstrument, track)
    return ok_instrument and instrument and instrument >= 0
end

local function build_midi_base_set()
    local set = {}
    for i = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, i)
        local parsed = mctm.parse(get_track_name(track))
        if parsed and mctm.is_midi(parsed) then
            local base = trim(parsed.name)
            if base ~= '' then
                set[base] = true
            end
        end
    end
    return set
end

local function group_key_from_parsed(parsed, midi_bases)
    if not parsed then
        return ''
    end

    local base = trim(parsed.name)
    if base == '' then
        return ''
    end

    if mctm.is_audio(parsed) then
        local inside = base:match('%((.-)%)%s*$')
        if inside then
            inside = trim(inside)
            if inside ~= '' and midi_bases and midi_bases[inside] then
                return inside
            end
        end
    end

    return base
end

local function is_external_role(parsed)
    return parsed and (mctm.is_audio(parsed) or mctm.is_midi(parsed))
end

local function add_skipped(skipped, track, reason)
    skipped[#skipped + 1] = {
        track = track,
        name = get_track_name(track),
        reason = reason,
    }
end

local function collect_targets(include_whole_track)
    local selected = get_selected_tracks()
    local midi_bases = build_midi_base_set()
    local selected_group_keys = {}

    -- Find the external groups touched by the selection.
    for _, track in ipairs(selected) do
        local parsed = mctm.parse(get_track_name(track))
        if is_external_role(parsed)
            and not mctm.is_disabled(parsed)
            and not mctm.is_ctrl(parsed) then
            local key = group_key_from_parsed(parsed, midi_bases)
            if key ~= '' then
                selected_group_keys[key] = true
            end
        end
    end

    -- Collect every A/M member of those groups.
    local groups = {}
    local group_order = {}
    for i = 0, reaper.CountTracks(0) - 1 do
        local track = reaper.GetTrack(0, i)
        local parsed = mctm.parse(get_track_name(track))
        if is_external_role(parsed)
            and not mctm.is_disabled(parsed)
            and not mctm.is_ctrl(parsed) then
            local key = group_key_from_parsed(parsed, midi_bases)
            if key ~= '' and selected_group_keys[key] then
                local group = groups[key]
                if not group then
                    group = {
                        key = key,
                        name = key,
                        audio_tracks = {},
                        midi_tracks = {},
                    }
                    groups[key] = group
                    group_order[#group_order + 1] = group
                end

                if mctm.is_audio(parsed) then
                    group.audio_tracks[#group.audio_tracks + 1] = track
                else
                    group.midi_tracks[#group.midi_tracks + 1] = track
                end
            end
        end
    end

    local native_tracks = {}
    local bus_fx_tracks = {}
    local skipped = {}

    -- D and CTRL are always skipped, even in external-only mode.
    for _, track in ipairs(selected) do
        local parsed = mctm.parse(get_track_name(track))
        if parsed then
            if mctm.is_disabled(parsed) then
                add_skipped(skipped, track, 'disabled (D)')
            elseif mctm.is_ctrl(parsed) then
                add_skipped(skipped, track, 'CTRL track')
            end
        end
    end

    -- An external freeze group only makes sense with at least one A return.
    local valid_group_order = {}
    for _, group in ipairs(group_order) do
        if #group.audio_tracks == 0 then
            for _, track in ipairs(group.midi_tracks) do
                add_skipped(skipped, track, 'no A return in group')
            end
        else
            valid_group_order[#valid_group_order + 1] = group
        end
    end

    if include_whole_track then
        for _, track in ipairs(selected) do
            local parsed = mctm.parse(get_track_name(track))
            if parsed
                and not mctm.is_disabled(parsed)
                and not mctm.is_ctrl(parsed)
                and not is_external_role(parsed) then
                if mctm.is_native(parsed) then
                    native_tracks[#native_tracks + 1] = {
                        track = track,
                        kind = 'n',
                    }
                elseif mctm.is_bus(parsed) or mctm.is_fx(parsed) then
                    bus_fx_tracks[#bus_fx_tracks + 1] = track
                else
                    -- No recognised prefix: treat it as a native/whole-track target.
                    native_tracks[#native_tracks + 1] = {
                        track = track,
                        kind = 'unprefixed',
                    }
                end
            end
        end
    end

    return {
        groups = groups,
        group_order = valid_group_order,
        native_tracks = native_tracks,
        bus_fx_tracks = bus_fx_tracks,
        skipped = skipped,
        selected = selected,
    }
end

local function set_midi_items_state(track, mute, lock)
    for i = 0, reaper.CountTrackMediaItems(track) - 1 do
        local item = reaper.GetTrackMediaItem(track, i)
        if item then
            reaper.SetMediaItemInfo_Value(item, 'B_MUTE', mute)
            reaper.SetMediaItemInfo_Value(item, 'C_LOCK', lock)
        end
    end
end

local function apply_external_freeze_state(group_order)
    for _, group in ipairs(group_order) do
        for _, track in ipairs(group.midi_tracks) do
            set_midi_items_state(track, 1, 1)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINTCP', 0)
        end
        for _, track in ipairs(group.audio_tracks) do
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINTCP', 1)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINMIXER', 1)
        end
    end
end

local function show_external_audio(group_order)
    for _, group in ipairs(group_order) do
        for _, track in ipairs(group.audio_tracks) do
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINTCP', 1)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINMIXER', 1)
        end
    end
end

local function apply_external_unfreeze_state(group_order)
    for _, group in ipairs(group_order) do
        for _, track in ipairs(group.midi_tracks) do
            set_midi_items_state(track, 0, 0)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINTCP', 1)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINMIXER', 0)
        end
        for _, track in ipairs(group.audio_tracks) do
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINTCP', 0)
            reaper.SetMediaTrackInfo_Value(track, 'B_SHOWINMIXER', 1)
        end
    end
end

local always_visible_skip_reasons = {
    ['N track without instrument'] = true,
    ['no A return in group'] = true,
}

local function report_skipped(skipped)
    if #skipped == 0 then
        return
    end

    -- Debug shows every skip reason; otherwise only the actionable warnings.
    local lines = { '[MCTM] Skipped tracks:' }
    for _, entry in ipairs(skipped) do
        if debug_enabled or always_visible_skip_reasons[entry.reason] then
            local name = entry.name
            if name == '' then
                name = '<unnamed>'
            end
            lines[#lines + 1] = string.format('  - %s (%s)', name, entry.reason)
        end
    end

    if #lines == 1 then
        return
    end

    reaper.ShowConsoleMsg(table.concat(lines, '\n') .. '\n')
end

local function report_result(action, render_count, group_count)
    log_debug(string.format(
        '[MCTM] %s: %d target(s), %d external group(s).\n',
        action,
        render_count,
        group_count
    ))
end

local function show_no_targets(title, action)
    reaper.ShowMessageBox(
        'No ' .. action .. ' targets found. Select A/M group tracks, native (N/unprefixed) tracks, or B/FX tracks. D and CTRL tracks are skipped.',
        title,
        0
    )
end

local function show_no_external_targets(title)
    reaper.ShowMessageBox(
        'Select one or more A/M group tracks before running the script.',
        title,
        0
    )
end

local function run_with_undo(block_name, original_selection, fn)
    reaper.Undo_BeginBlock()
    reaper.PreventUIRefresh(1)

    local ok_run, err = xpcall(fn, debug.traceback)
    local ok_restore, restore_err = pcall(select_tracks, original_selection)

    reaper.TrackList_AdjustWindows(false)
    reaper.PreventUIRefresh(-1)
    reaper.Undo_EndBlock(block_name, -1)

    if not ok_run then
        log_error('[MCTM] ' .. tostring(err) .. '\n')
    end
    if not ok_restore then
        log_error('[MCTM] Could not restore track selection: ' .. tostring(restore_err) .. '\n')
    end

    return ok_run
end

local function confirm_bus_fx(count)
    if count <= 0 then
        return false
    end

    local text = string.format(
        'Freeze B/FX tracks?\n\nThe selection contains %d B/FX track(s). These will be frozen as whole tracks, like native instruments.\n\nContinue?',
        count
    )
    local result = reaper.ShowMessageBox(text, 'Freeze tracks', 4)
    return result == 6 -- Yes
end

function M.freeze_selected()
    local targets = collect_targets(true)
    local render_targets = {}

    for _, group in ipairs(targets.group_order) do
        for _, track in ipairs(group.audio_tracks) do
            if is_track_frozen(track) then
                add_skipped(targets.skipped, track, 'already frozen')
            else
                render_targets[#render_targets + 1] = track
            end
        end
    end

    for _, entry in ipairs(targets.native_tracks) do
        local track = entry.track
        if is_track_frozen(track) then
            add_skipped(targets.skipped, track, 'already frozen')
        elseif entry.kind == 'n' and not has_instrument(track) then
            add_skipped(targets.skipped, track, 'N track without instrument')
        else
            render_targets[#render_targets + 1] = track
        end
    end

    local unfrozen_bus_fx = {}
    for _, track in ipairs(targets.bus_fx_tracks) do
        if is_track_frozen(track) then
            add_skipped(targets.skipped, track, 'already frozen')
        else
            unfrozen_bus_fx[#unfrozen_bus_fx + 1] = track
        end
    end

    if #unfrozen_bus_fx > 0 then
        if confirm_bus_fx(#unfrozen_bus_fx) then
            for _, track in ipairs(unfrozen_bus_fx) do
                render_targets[#render_targets + 1] = track
            end
        else
            for _, track in ipairs(unfrozen_bus_fx) do
                add_skipped(targets.skipped, track, 'B/FX declined')
            end
        end
    end

    local group_count = #targets.group_order
    if #render_targets == 0 and group_count == 0 then
        show_no_targets('Freeze tracks', 'freeze')
        report_skipped(targets.skipped)
        return
    end

    local ok_run = run_with_undo('Freeze tracks', targets.selected, function()
        show_external_audio(targets.group_order)
        if #render_targets > 0 then
            select_tracks(render_targets)
            reaper.Main_OnCommand(FREEZE_ACTION_ID, 0)
        end

        apply_external_freeze_state(targets.group_order)
    end)

    if ok_run then
        report_result('Freeze complete', #render_targets, group_count)
    end
    report_skipped(targets.skipped)
end

function M.unfreeze_selected()
    local targets = collect_targets(true)
    local render_targets = {}

    for _, group in ipairs(targets.group_order) do
        for _, track in ipairs(group.audio_tracks) do
            if is_track_frozen(track) then
                render_targets[#render_targets + 1] = track
            end
        end
    end

    for _, entry in ipairs(targets.native_tracks) do
        local track = entry.track
        if is_track_frozen(track) then
            render_targets[#render_targets + 1] = track
        else
            add_skipped(targets.skipped, track, 'not frozen')
        end
    end

    for _, track in ipairs(targets.bus_fx_tracks) do
        if is_track_frozen(track) then
            render_targets[#render_targets + 1] = track
        else
            add_skipped(targets.skipped, track, 'not frozen')
        end
    end

    local group_count = #targets.group_order
    if #render_targets == 0 and group_count == 0 then
        show_no_targets('Unfreeze tracks', 'unfreeze')
        report_skipped(targets.skipped)
        return
    end

    local ok_run = run_with_undo('Unfreeze tracks', targets.selected, function()
        if #render_targets > 0 then
            select_tracks(render_targets)
            reaper.Main_OnCommand(UNFREEZE_ACTION_ID, 0)
        end

        apply_external_unfreeze_state(targets.group_order)
    end)

    if ok_run then
        report_result('Unfreeze complete', #render_targets, group_count)
    end
    report_skipped(targets.skipped)
end

function M.freeze_external_selected()
    local targets = collect_targets(false)
    local render_targets = {}

    for _, group in ipairs(targets.group_order) do
        for _, track in ipairs(group.audio_tracks) do
            if is_track_frozen(track) then
                add_skipped(targets.skipped, track, 'already frozen')
            else
                render_targets[#render_targets + 1] = track
            end
        end
    end

    if #targets.group_order == 0 then
        show_no_external_targets('Freeze M to A')
        report_skipped(targets.skipped)
        return
    end

    local ok_run = run_with_undo('Freeze M to A', targets.selected, function()
        show_external_audio(targets.group_order)
        if #render_targets > 0 then
            select_tracks(render_targets)
            reaper.Main_OnCommand(FREEZE_ACTION_ID, 0)
        end

        apply_external_freeze_state(targets.group_order)
    end)

    if ok_run then
        report_result('Freeze M to A complete', #render_targets, #targets.group_order)
    end
    report_skipped(targets.skipped)
end

function M.unfreeze_external_selected()
    local targets = collect_targets(false)
    local render_targets = {}

    for _, group in ipairs(targets.group_order) do
        for _, track in ipairs(group.audio_tracks) do
            if is_track_frozen(track) then
                render_targets[#render_targets + 1] = track
            end
        end
    end

    if #targets.group_order == 0 then
        show_no_external_targets('Unfreeze A and restore M')
        report_skipped(targets.skipped)
        return
    end

    local ok_run = run_with_undo('Unfreeze A and restore M', targets.selected, function()
        if #render_targets > 0 then
            select_tracks(render_targets)
            reaper.Main_OnCommand(UNFREEZE_ACTION_ID, 0)
        end

        apply_external_unfreeze_state(targets.group_order)
    end)

    if ok_run then
        report_result('Unfreeze A and restore M complete', #render_targets, #targets.group_order)
    end
    report_skipped(targets.skipped)
end

return M
