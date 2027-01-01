-- Optional Palbox record. X = shape + 10 * (size + 3 * rotation step),
-- Y = read-only (10), free (11) or a paid edit (1000 + host price).
-- D packs the displayed price and previous X so stale requests fail.
return function(E)
    local Y, P = {}, E.preview
    local W, int, read = P.wire, E.util.int, E.util.read
    local op, Z = W.MARK + W.shape.op, W.shape.z
    local board = P.board(Z)
    local PRICE_TAG, STRIDE = 1000, 1024
    -- Fixed v1 numbers independent of the order in the menu.
    local names = {'circle','square','hexagon','octagon','pentagon','triangle','rounded','rectangle','oval','capsule'}
    local modes = {'equal','enclose','inside'}
    local function index(list,value)
        for i,v in ipairs(list) do if v==value then return i end end
    end
    local function code(c)
        if type(c)~='table' then return end
        local n,m,a = index(names,c.shape),index(modes,c.sizing),int(c.angle)
        if n and m and a and a>=0 and a<360 and a%15==0 then
            return n + 10*(m-1+3*(a//15))
        end
    end
    local function choice(x)
        local n = int(x)
        if not n or n<1 or n>720 then return end
        n = n-1
        return {shape=names[n%10+1],sizing=modes[(n//10)%3+1],angle=(n//30)*15}
    end
    local function part(n)
        return int(n) and n>=-0x80000000 and n<=0xffffffff
    end
    local function guidKey(g)
        if g and part(g.A) and part(g.B) and part(g.C) and part(g.D)
                and (g.A~=0 or g.B~=0 or g.C~=0 or g.D~=0) then return E.util.guid(g) end
    end
    local function active()
        return not E.config.resetToVanilla and E.shapes and E.shapes.active()==true
    end
    local function show(key,base,box,noCreate)
        local x = code(E.shapes.choice(base))
        if not x then return false end
        local price=E.shapes.price
        local access=E.config.baseShapePerBase==false and 10 or (price==0 and 11 or PRICE_TAG+price)
        board.show(key,box,{X=x,Y=access,Z=Z},noCreate)
        return true
    end

    -- Use the existing five-second server pass. On reload, withdraw a former
    -- instance's record if support is now off. Never create one to remove it.
    local swept = false
    function Y.serve(own,boxes)
        own = own or P.ownBases()
        if not next(own) and not next(board.boards) then return end
        local enabled, seen = read(active), {}
        boxes = boxes or P.palboxes()
        if enabled or not swept then
            for key,entry in pairs(own) do
                local box = boxes[key]
                if E.valid(box) and read(function() return box.bReplicates end) then
                    E.guard('base shape record',function()
                        if enabled then
                            seen[key] = show(key,entry.base,box)
                        elseif not board.boards[key] then
                            board.show(key,box,{X=1,Y=10,Z=Z},true)
                        end
                    end)
                end
            end
            swept = next(own)~=nil
        end
        for key in pairs(board.boards) do if not seen[key] then board.hide(key) end end
    end

    -- A display pass can supply the Palbox already in hand. Recheck the
    -- actor's base before trusting it. No handle lives beyond this read.
    local function record(base,box)
        if not E.valid(base) or not base:IsAvailable() or base.bTemporary then return end
        local key = guidKey(base:GetId())
        if not key then return end
        if box==nil then
            box = P.palboxes()[key]
        else
            local model = E.valid(box) and box:GetModel()
            local concrete = E.valid(model) and model:GetConcreteModel(false)
            if not E.valid(concrete) or concrete.bForRaidBossArea or guidKey(concrete.BaseCampId)~=key then return end
        end
        if not E.valid(box) or not box.bReplicates then return end
        local component,extra = P.findRecord(box,Z)
        if not E.valid(component) or next(extra) then return end
        local at = component.RelativeLocation
        local y=int(at.Y)
        if at.Z~=Z or not y or (y~=10 and y~=11 and (y<=PRICE_TAG or y>PRICE_TAG+1000000)) then return end
        local c = choice(at.X)
        if c then
            c.canEdit=y~=10
            c.price=y>PRICE_TAG and y-PRICE_TAG or 0
        end
        return c
    end
    function Y.read(base,box)
        return read(function() return record(base,box) end)
    end
    local function send(base,want,quote)
        local current = record(base)
        if not current or not current.canEdit or current.price~=quote or E.runtime.isAuthority(base)~=false then return false end
        local previous = code(current)
        if previous==want then return false end
        local util = E.util.find('/Script/Pal.Default__PalUtility')
        if not E.valid(util) then return false end
        local pc = util:GetLocalPlayerController(base)
        if not E.valid(pc) or not E.valid(pc.PlayerState) or not E.valid(pc.Transmitter) then return false end
        local guild = pc.PlayerState.GuildBelongTo
        if not E.valid(guild) then return false end
        local id = guidKey(guild:GetId())
        if not id or id~=guidKey(base:GetGroupIdBelongTo()) then return false end
        local fp = E.stand.fingerprint(base:GetId())
        local net = pc.Transmitter:GetMapObject()
        if not fp or not E.valid(net) then return false end
        return net:RequestRepair_ToServer({A=op,B=E.util.signed(fp),C=want,D=previous+quote*STRIDE})~=false
    end
    function Y.request(base,c,quote)
        local want = code(c)
        if want and read(function() return send(base,want,quote) end) then return true,'Requested from server' end
        return false,'Shape request unavailable'
    end

    -- Dispatch only our own op. The server resolves the sender's guild and
    -- the target afresh, and requires the exact editable record advertised.
    local function receive(component,g)
        local b,c,d = int(g.B),choice(g.C),int(g.D)
        if not active() or E.config.baseShapePerBase==false then return false end
        if not part(b) or not c or not d or d//STRIDE~=E.shapes.price then return false end
        d=d%STRIDE
        if not choice(d) or g.C==d then return false end
        local guild,_,pc = E.stand.senderGuild(component)
        if not guild or guild=='0:0:0:0' then return false end
        local key,base
        for k,entry in pairs(P.ownBases()) do
            if entry.guild==guild and entry.fingerprint==E.util.u32(b) then
                if key then return false end
                key,base = k,entry.base
            end
        end
        if not E.valid(base) or guild~=guidKey(base:GetGroupIdBelongTo())
                or code(E.shapes.choice(base))~=d then return false end
        local current = record(base)
        if not current or not current.canEdit or current.price~=E.shapes.price or code(current)~=d then return false end
        local accepted = E.shapes.accept(base,c,guild,pc)
        if accepted~=true then return false end
        -- Never construct a component in the request hook. The next serve
        -- also reconciles a missing record or a Palbox replaced meanwhile.
        E.guard('base shape reply',function()
            local box = P.palboxes()[key]
            if E.valid(box) and box.bReplicates then show(key,base,box,true) end
        end)
        return true
    end
    function Y.onRequest(component,g)
        if read(function() return g.A end)~=op then return nil end
        return read(function() return receive(component,g) end)==true
    end
    return Y
end
