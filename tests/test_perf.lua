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
clean()

-- The switch must be the file named perf.txt, not a similar name.
local folder2=os.tmpname()
os.remove(folder2)
assert(os.execute('mkdir -p "'..folder2..'"'))
local f=assert(io.open(folder2..'/perf.txt.bak','w')); f:write('x'); f:close()
assert(P.new(folder2..'/',log,fakeClock).on==false,'only perf.txt switches on')
os.execute('rm -rf "'..folder2..'"')
print('test_perf: ok')
