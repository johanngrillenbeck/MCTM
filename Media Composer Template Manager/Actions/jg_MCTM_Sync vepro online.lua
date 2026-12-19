--[[
ReaScript Name: Sync vepro online
Author: JG
Action: Bring CTRLVE plugins online for active M tracks and take unused CTRLVE plugins offline.
Usage: Run from the Action List or a toolbar shortcut. No track selection is required.

Active M tracks are M tracks without the D prefix. Each M track's sends point
at the CTRLVE track whose Vienna Ensemble Pro plugin instance it uses.
]]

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

local ok, C = pcall(require, 'jg_MCTM_CTRLVE')
if not ok or not C then
    reaper.ShowConsoleMsg('Could not require jg_MCTM_CTRLVE.lua\n' .. tostring(C) .. '\n')
    return
end

local ok_run, err = pcall(C.sync_active, { action_name = 'Sync vepro online' })
if not ok_run then
    reaper.ShowConsoleMsg('[MCTM] Sync vepro online error: ' .. tostring(err) .. '\n')
end
