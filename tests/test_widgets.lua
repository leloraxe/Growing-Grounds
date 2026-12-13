-- The shared hook registry (src/widgets.lua): one RegisterHook per path, one dispatcher over every function added.
local root=assert(arg[1],'pass mod root with trailing slash')
local logs,registered,registerFails,found={}, {}, 0, {}
function RegisterHook(path,fn,extra)
    assert(extra==nil,'one callback only (a post-hook)')
    if registerFails>0 then registerFails=registerFails-1;error('not there yet',0) end
    registered[#registered+1]={path=path,fn=fn}
end
local E={root=root,valid=function(o) return o and o:IsValid() end,log=function(m) logs[#logs+1]=m end}
E.objects={find=function(path) return found[path] and {IsValid=function() return true end} or nil end}
local K=dofile(root..'src/widgets.lua')(E)
assert(E.widgets==K and E.hook==K.hook,'the kit is on the env')
assert(dofile(root..'src/widgets.lua')(E)==K,'loading it again gives the same kit')

local A,B='/Game/A.A_C:Event','/Game/B.B_C:Event'
local seen={}
local function first(...) seen[#seen+1]={'first',...} end
local function second(...) seen[#seen+1]={'second',...} end

-- a class not in memory: nothing is registered, the answer is no, and asking again later works
assert(K.hook(A,first)==false and #registered==0 and not K.hooked(A),'no class, no RegisterHook')
found[A]=true
assert(K.hook(A,first)==true and #registered==1 and K.hooked(A),'in memory: hooked')
-- a second module on the same path: no second registration, the same dispatcher calls both, in the order added
assert(K.hook(A,second)==true and #registered==1,'one RegisterHook per path')
assert(K.hook(A,first)==true and K.hook(A,second)==true and #registered==1,'a function is added once, by identity')
registered[1].fn('ctx',7)
assert(#seen==2 and seen[1][1]=='first' and seen[2][1]=='second','in the order added, once each')
assert(seen[1][2]=='ctx' and seen[1][3]==7 and seen[2][3]==7,'every function gets the event\'s arguments')

-- a function that fails is logged once and does not stop the next one
seen={}
local function broken() error('boom',0) end
found[B]=true
K.hook(B,broken);K.hook(B,second)
registered[2].fn('x');registered[2].fn('y')
assert(#seen==2 and seen[1][1]=='second','the next function still runs')
local n=0 for _,l in ipairs(logs) do if l:find('boom',1,true) then n=n+1 end end
assert(n==1,'the failure is logged once: '..n)

-- bounded tries (no class lookup): the same callback each time, then given up
local C='/Game/C.C_C:Event'
registerFails=2
local ok,err=K.hook(C,first,3)
assert(ok==false and err=='not there yet' and #registered==2,'first try fails')
assert(K.hook(C,first,3)==false)
assert(K.hook(C,first,3)==true and #registered==3 and K.hooked(C),'third try goes in')
local D='/Game/D.D_C:Event'
registerFails=100
for _=1,5 do K.hook(D,first,3) end
assert(registerFails==97,'three tries only, then none: '..registerFails)
registerFails=0
assert(K.hook(D,first,3)==false and not K.hooked(D),'given up stays given up')

print('PASS: the hook registry registers a path once, dispatches to every function, isolates failures and bounds its tries')
