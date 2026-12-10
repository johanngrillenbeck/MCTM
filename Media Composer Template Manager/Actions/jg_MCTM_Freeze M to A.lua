--[[
Name: Freeze M to A
Author: JG
Usage: Select A or M track(s) of a group, launch script.
Action: External-group compatibility wrapper for the unified "Freeze tracks" action.

Logic:
1. Parse selected instrument groups from selection.
    - Identify A tracks to select and show them in TCP and MCP.
    - Store M tracks for later processing.
2. Execute REAPER's multichannel freeze (40877) once on all unfrozen A tracks.
3. Restore the original selection.
4. Iterate through all stored M tracks:
    - Mute all items on the track.
    - Lock all items on the track.
    - Hide the track from TCP.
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

local ok_run, err = pcall(F.freeze_external_selected)
if not ok_run then
    reaper.ShowConsoleMsg('[MCTM] Freeze M to A error: ' .. tostring(err) .. '\n')
end
