-- src/util.lua: the helpers every module shares. Same answers for the same inputs as the copies it replaced.
local root=assert(arg[1],'pass mod root with trailing slash')
local logs={}
local E={log=function(m) logs[#logs+1]=m end}
local U=dofile(root..'src/util.lua')(E)

-- read: the value, nil for a raising call, a false value kept
assert(U.read(function() return 7 end)==7)
assert(U.read(function() error('dead object') end)==nil)
assert(U.read(function() return false end)==false)
assert(U.read(function() return nil end)==nil)

-- guid: the four parts joined, signed parts as they are
assert(U.guid({A=1,B=2,C=3,D=4})=='1:2:3:4')
assert(U.guid({A=-5,B=0,C=-2147483648,D=7})=='-5:0:-2147483648:7')
assert(not pcall(U.guid,nil),'no id: it raises, as every copy did')

-- int: whole numbers only
assert(U.int(5)==5 and U.int(5.0)==5 and math.type(U.int(5.0))=='integer')
assert(U.int(5.5)==nil and U.int('5')==nil and U.int(nil)==nil and U.int(true)==nil)
assert(U.int(0/0)==nil and U.int(math.huge)==nil)

-- u32: negative parts read as 32 bits; no whole number, nil
assert(U.u32(-1)==0xFFFFFFFF and U.u32(-2147483648)==0x80000000)
assert(U.u32(7)==7 and U.u32(7.0)==7 and U.u32(0xFFFFFFFF)==0xFFFFFFFF)
assert(U.u32(7.5)==nil and U.u32(nil)==nil and U.u32({})==nil)
-- signed: back from 32 bits
assert(U.signed(0xFFFFFFFF)==-1 and U.signed(0x80000000)==-2147483648 and U.signed(0x7FFFFFFF)==0x7FFFFFFF and U.signed(0)==0)
assert(U.signed(U.u32(-123456))==-123456 and U.signed(-1)==-1)
assert(not pcall(U.signed,nil),'nothing to read: it raises, as every copy did')

-- find: asks E.objects at call time, so a replaced table is the one used
local asked
E.objects={find=function(path) asked=path;return 'first' end}
assert(U.find('/Script/X')=='first' and asked=='/Script/X')
E.objects={find=function() return 'second' end}
assert(U.find('/Script/Y')=='second','the replaced objects table answers')

-- newOnce: each maker has its own table; a message says once; the key may be the message
local a,b=U.newOnce(),U.newOnce()
a('request guild','guild: first');a('request guild','guild: again')
assert(#logs==1 and logs[1]=='guild: first')
b('request guild','guild: from the other module')
assert(#logs==2 and logs[2]=='guild: from the other module','one module cannot silence another')
a('plain message');a('plain message')
assert(#logs==3 and logs[3]=='plain message')
E.log=function(m) logs[#logs+1]='new:'..m end
a('late','after');assert(logs[4]=='new:after','E.log is read at call time')

-- State files: an in-memory disk (name -> text) with switches for the failures a real one has
local disk,deny={},{}
local function memfs()
    return {
        open=function(path,mode)
            if deny['open '..mode..' '..path] then return nil end
            if mode=='r' then
                if disk[path]==nil then return nil end
                return {close=function() return true end,lines=function() return disk[path]:gmatch('[^\n]+') end,text=disk[path]}
            end
            local f={buf=''}
            function f:write(t) self.buf=self.buf..t;if deny['write '..path] then return nil end return self end
            function f:close() disk[path]=self.buf;return not deny['close '..path] end
            return f
        end,
        rename=function(a,b)
            if deny['rename '..a..' '..b] or disk[a]==nil then return nil end
            disk[b]=disk[a];disk[a]=nil;return true
        end,
        remove=function(path) local had=disk[path]~=nil;disk[path]=nil;return had or nil end,
    }
end
local fs=memfs()
local P='state.txt'
-- first write: no old file, no .bak left behind, the lines end with a newline
assert(U.writeState(fs,P,{'a','b'})==true)
assert(disk[P]=='a\nb\n' and disk[P..'.tmp']==nil and disk[P..'.bak']==nil)
-- a second write replaces it; the old text is gone once the new one is in
assert(U.writeState(fs,P,{'c'})==true and disk[P]=='c\n' and disk[P..'.bak']==nil and disk[P..'.tmp']==nil)
-- the file cannot be opened for writing: false, old file untouched
deny['open w state.txt.tmp']=true
assert(U.writeState(fs,P,{'x'})==false and disk[P]=='c\n');deny={}
-- a write that fails, or a close that fails, keeps the old file (the temp is not renamed over it)
deny['write state.txt.tmp']=true
assert(U.writeState(fs,P,{'x'})==false and disk[P]=='c\n');deny={}
deny['close state.txt.tmp']=true
assert(U.writeState(fs,P,{'x'})==false and disk[P]=='c\n');deny={}
-- the old file cannot be moved to .bak: false, nothing lost
deny['rename state.txt state.txt.bak']=true
assert(U.writeState(fs,P,{'x'})==false and disk[P]=='c\n');deny={}
-- the new file cannot be moved in: the old one is put back
disk[P..'.tmp']=nil
deny['rename state.txt.tmp state.txt']=true
assert(U.writeState(fs,P,{'x'})==false and disk[P]=='c\n' and disk[P..'.bak']==nil);deny={}
-- read: the file, else its .bak, else nothing
assert(U.openState(fs,P).text=='c\n')
disk[P..'.bak']=disk[P];disk[P]=nil
assert(U.openState(fs,P).text=='c\n','a write cut short leaves the .bak')
disk[P..'.bak']=nil
assert(U.openState(fs,P)==nil)
-- the real files: the same steps through io and os
local dir=os.tmpname();os.remove(dir)
local real=dir..'.txt'
assert(U.writeState(nil,real,{'one'})==true and U.writeState(nil,real,{'two','three'})==true)
local h=assert(U.openState(nil,real));assert(h:read('a')=='two\nthree\n');h:close()
assert(io.open(real..'.bak')==nil and io.open(real..'.tmp')==nil)
os.remove(real)
assert(U.openState(nil,real)==nil)

-- budget: one costly first-sight step a pass (main.lua's 1 s loop), shared by the dock, glyph and colour passes; as in the
-- game, every step still needed asks again in each pass
do
    local B=U.budget()
    B.pass()
    assert(B.take('dock','A')==true,'the first step of a pass runs')
    assert(B.take('glyph','A')==false and B.take('colour','B')==false,'the others wait')
    B.close()
    B.pass()
    assert(B.take('dock','C')==false,'a newcomer waits behind the ones refused before')
    assert(B.take('glyph','A')==true,'the one refused first goes first')
    assert(B.take('colour','B')==false)
    B.close()
    B.pass()
    assert(B.take('glyph','A')==false,'one step a pass')
    assert(B.take('colour','B')==true,'then the next in line, wherever it comes in the pass')
    assert(B.take('dock','C')==false)
    B.close()
    -- a step that keeps failing never holds the others back: it takes its turn and goes to the back
    B.pass();assert(B.take('glyph','A')==false,'in line behind C');assert(B.take('dock','C')==true);B.close()
    B.pass();assert(B.take('glyph','A')==true);B.close()
    for _=1,3 do
        B.pass();assert(B.take('dock','X')==true);assert(B.take('glyph','Y')==false);B.close()
        B.pass();assert(B.take('dock','X')==false);assert(B.take('glyph','Y')==true);B.close()
    end
    -- a turn not asked for is dropped: that Palbox is done or gone
    B.pass();assert(B.take('dock','X')==true);assert(B.take('colour','Z')==false);B.close()
    B.pass();assert(B.take('dock','X')==false,'Z has the turn');B.close()   -- Z never asks
    B.pass();assert(B.take('dock','X')==true,'Z dropped: X runs');B.close()
    B.pass();B.close();B.pass();assert(B.take('glyph','W')==true,'nobody waiting: the first one runs');B.close()
    -- any step not asked for in a pass is dropped, not only the turn: a dock dressed for free (another Palbox loaded its
    -- look), a Palbox gone, a world changed never take a turn later (audit, 14 Dec: each one used to cost a whole second)
    B.pass();assert(B.take('dock','X')==true);assert(B.take('dock','Y')==false);assert(B.take('glyph','Z')==false);B.close()
    B.pass();assert(B.take('dock','Y')==true);B.close()   -- Z needs no step any more: it never asks
    B.pass();assert(B.take('colour','V')==true,'Z dropped though it was not the turn: the next one runs at once');B.close()
    -- the timing lines (perf.txt): a start at the step, a done line at the pass's end naming it and the Palbox's own name
    local lines,marks={},0
    E.perf={start=function(label) lines[#lines+1]='start '..label;marks=marks+1;return marks end,
        done=function(label,mark,detail) lines[#lines+1]='done '..label..' '..mark..' '..detail end}
    local P2=U.budget()
    P2.pass();P2.close()
    assert(#lines==0,'a pass without a step writes nothing')
    P2.pass();assert(P2.take('glyph','BP_BuildObject_PalBoxV2_C /Game/Map.Map:PersistentLevel.BP_BuildObject_PalBoxV2_C_21'));P2.take('dock','B');P2.close()
    assert(lines[1]=='start first sight' and lines[2]=='done first sight 1 glyph, palbox BP_BuildObject_PalBoxV2_C_21' and #lines==2,table.concat(lines,' / '))
    E.perf=nil
    P2.pass();assert(P2.take('dock','B'));P2.close()
    assert(#lines==2,'no perf: no line')
    E.perf={start=function() return 1 end,done=function(_,_,detail) lines[#lines+1]=detail end}
    P2.pass();assert(P2.take('dock effect'));P2.close()
    assert(lines[3]=='dock effect','a step of no Palbox: its name alone')
    E.perf=nil
end

print('util ok')
