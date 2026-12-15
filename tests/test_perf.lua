-- src/perf.lua: timing lines only when a perf.txt sits in the mod folder (read once, at boot).
local root=assert(arg[1],'pass mod root with trailing slash')
local P=dofile(root..'src/perf.lua')

-- A scratch mod folder: the switch file is the only thing that turns timing on.
local folder=os.tmpname()
os.remove(folder)
assert(os.execute('mkdir -p "'..folder..'"'))
local function touch(name) local f=assert(io.open(folder..'/'..name,'w')); f:write('x'); f:close() end
local function clean() os.execute('rm -rf "'..folder..'"') end

local clock=0
local function fakeClock() return clock end
local lines={}
local function log(m) lines[#lines+1]=m end

-- Without perf.txt: off, no line, the start mark is nil.
local off=P.new(folder..'/',log,fakeClock)
assert(off.on==false)
local t0=off.start('card open')
assert(t0==nil,'no clock read when off')
clock=0.5
off.done('card open',t0,'colours 20')
off.line('card glyph rows done (rows 6, ticks 7)')
assert(#lines==0,'off writes nothing')

-- With perf.txt: on, read at creation; a later delete does not switch it off.
touch('perf.txt')
local on=P.new(folder..'/',log,fakeClock)
assert(on.on==true)
os.remove(folder..'/perf.txt')
assert(on.on==true,'read once at boot')
clock=1.0
local t1=on.start('card open')
assert(lines[1]=='perf card open start','start line: '..tostring(lines[1]))
clock=1.25
on.done('card open',t1,'colours 20')
assert(lines[2]=='perf card open done (colours 20; 250.0 ms os.clock)','done line: '..tostring(lines[2]))
on.done('card open',t1)
assert(lines[3]=='perf card open done (250.0 ms os.clock)','done without detail: '..tostring(lines[3]))
on.done('no start',nil)
assert(#lines==3,'a missing start writes nothing')
on.line('card glyph rows done (rows 6, ticks 7)')
assert(lines[4]=='perf card glyph rows done (rows 6, ticks 7)','plain line: '..tostring(lines[4]))
-- (14 Dec, perf audit) the 5 s refresh: one line with the longest of at least 12 passes, at most once a minute.
do
    local now=1000
    touch('perf.txt')
    local timed=P.new(folder..'/',log,fakeClock,function() return now end)
    local peak=timed.peak('refresh',12,60)
    local before=#lines
    local function pass(ms) local m=peak.start(); clock=clock+ms/1000; peak.done(m); now=now+5 end
    for i=1,11 do pass(i==4 and 3.5 or 1) end
    assert(#lines==before,'no line before 12 passes')
    pass(2)
    assert(#lines==before+1 and lines[#lines]=='perf refresh max 3.5 ms over 12 passes','the longest of 12: '..tostring(lines[#lines]))
    for _=1,12 do now=now-4; pass(1) end   -- 12 more passes inside 12 s: notifications run it more often than every 5 s
    assert(#lines==before+1,'at most one line a minute')
    now=now+60; pass(1)
    assert(#lines==before+2 and lines[#lines]=='perf refresh max 1.0 ms over 13 passes','the next minute: '..tostring(lines[#lines]))
    local quiet=off.peak('refresh',12,60)
    assert(quiet.start()==nil,'off: no clock read')
    for _=1,30 do quiet.done(quiet.start()) end
    assert(#lines==before+2,'off: no line')
end
clean()

-- The switch must be the file named perf.txt, not a similar name.
local folder2=os.tmpname()
os.remove(folder2)
assert(os.execute('mkdir -p "'..folder2..'"'))
local f=assert(io.open(folder2..'/perf.txt.bak','w')); f:write('x'); f:close()
assert(P.new(folder2..'/',log,fakeClock).on==false,'only perf.txt switches on')
os.execute('rm -rf "'..folder2..'"')
print('test_perf: ok')
