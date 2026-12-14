-- src/perf.lua: timing lines for the performance audit. They are written only when the mod folder holds a file
-- named perf.txt, read once when the mod loads. The file is never shipped (tools/release.py lists what ships).
-- A costly block writes a start line and a done line: the time between them is read from UE4SS.log's own timestamps
-- (sub-millisecond), since os.clock may count processor time rather than wall time under Proton. The done line also
-- carries os.clock's figure, as a hint only.
local M = {}
function M.new(root, log, clock)
    clock = clock or os.clock
    local probe = io.open(root .. 'perf.txt', 'r')
    local on = probe ~= nil
    if probe then probe:close() end
    local P = {on = on}
    -- 'perf <label> start' and a mark for P.done; nil and no line when timing is off (no clock read then).
    function P.start(label)
        if not on then return end
        log('perf ' .. label .. ' start')
        return clock()
    end
    -- 'perf <label> done (<detail>; <ms> ms os.clock)' for a mark from P.start; nothing when off or without a mark.
    function P.done(label, mark, detail)
        if on and mark then
            log(string.format('perf %s done (%s%.1f ms os.clock)', label, detail and (detail .. '; ') or '', (clock() - mark) * 1000))
        end
    end
    -- One line 'perf <text>' when timing is on: a block whose parts are spread over several ticks.
    function P.line(text)
        if on then log('perf ' .. text) end
    end
    return P
end
return M
