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
print('util ok')
