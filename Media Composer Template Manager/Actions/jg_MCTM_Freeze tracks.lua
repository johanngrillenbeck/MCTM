--[[
Name: Freeze tracks
Author: JG
Usage: Select A/M group track(s), native N/unprefixed track(s), or B/FX track(s), launch script.
Action: Freeze external A returns and native tracks in one multichannel render pass.

Logic:
1. Classify the selected tracks.
    - A/M tracks select their whole external group and its A return track(s).
    - N, unprefixed, B and FX tracks are native/whole-track freeze targets.
    - D and CTRL tracks are skipped.
    - B/FX tracks require one confirmation prompt before freezing.
2. Select every unfrozen render target and execute REAPER's multichannel freeze (40877) once.
3. Restore the original selection.
4. For external groups: mute and lock all M items, hide M tracks from TCP,
   show A tracks in TCP and MCP.
]]

-- Set to true for verbose console diagnostics.
-- Errors and actionable warnings always print.
local DEBUG = false

local function add_script_dir_to_package_path()
    local info = debug.getinfo(1, 'S')
    if not info or not info.source then return end
    local source = info.source
    local script_dir = source:match('@?(.*[\\/])')
    if not script_dir then return end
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

local ok, F = pcall(require, 'jg_MCTM_Freeze')
if not ok or not F then
    reaper.ShowConsoleMsg('Could not require jg_MCTM_Freeze.lua\n' .. tostring(F) .. '\n')
    return
end

F.set_debug(DEBUG)

local ok_run, err = pcall(F.freeze_selected)
if not ok_run then
    reaper.ShowConsoleMsg('[MCTM] Freeze tracks error: ' .. tostring(err) .. '\n')
end
