-- src/perf.lua: timing lines for the performance audit. They are written only when the mod folder holds a file
-- named perf.txt, read once when the mod loads. The file is never shipped (tools/release.py lists what ships).
local M = {}
function M.new(root, log, clock)
    clock = clock or os.clock
    local probe = io.open(root .. 'perf.txt', 'r')
    local on = probe ~= nil
    if probe then probe:close() end
    local P = {on = on}
    -- A start mark, or nil when timing is off (no clock read then).
    function P.start()
        if on then return clock() end
    end
    -- One line 'perf <label> <ms> ms[ <extra>]' for a start mark from P.start; nothing when off or without a mark.
    function P.stop(label, t0, extra)
        if on and t0 then
            log(string.format('perf %s %.1f ms%s', label, (clock() - t0) * 1000, extra and (' ' .. extra) or ''))
        end
    end
    return P
end
return M
