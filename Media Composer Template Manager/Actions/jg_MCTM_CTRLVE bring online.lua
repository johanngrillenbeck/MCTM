--[[
ReaScript Name: CTRLVE bring online
Author: JG
Action: Bring the Vienna Ensemble Pro plugin on every CTRLVE track back online.
Usage: Run from the Action List or a toolbar shortcut. No track selection is required.

Bringing the plugins online makes VE Pro search for its preserved instances
again, just like a fresh start, and reconnect them automatically.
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

local ok_run, err = pcall(C.bring_online)
if not ok_run then
    reaper.ShowConsoleMsg('[MCTM] CTRLVE bring online error: ' .. tostring(err) .. '\n')
end
