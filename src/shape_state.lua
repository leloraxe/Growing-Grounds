-- Store settings next to the existing base-look and glyph records.
-- A missing file is a new installation. Refuse to rewrite unreadable data.
return function(E, fs)
    local path = E.root..'base-shapes.txt'
    local file = fs or io
    local data, names = {}, {}
    for _,name in ipairs(E.footprint.names()) do names[name]=true end
    local function valid(c)
        if type(c)~='table' or not names[c.shape] then return false end
        local degree=E.util.int(c.angle)
        return degree and degree>=0 and degree<360 and degree%15==0
            and (c.sizing=='equal' or c.sizing=='enclose' or c.sizing=='inside')
    end
    local function goodKey(key)
        return type(key)=='string' and key~='0:0:0:0' and
            key:match('^%-?%d+:%-?%d+:%-?%d+:%-?%d+$')
    end
    local function load()
        local f,_,err=file.open(path,'r')
        if not f then
            if err~=2 then return false end
            f,_,err=file.open(path..'.bak','r')
            if not f then return err==2 end
        end
        local fresh={}
        local ok=pcall(function()
            assert(f:read('l')=='GG shapes 1')
            for line in f:lines() do
                local key,name,size,a=line:match('^([%d:%-]+) (%l+) (%l+) (%d+)$')
                local item={shape=name,sizing=size,angle=tonumber(a)}
                assert(goodKey(key) and not fresh[key] and valid(item))
                fresh[key]=item
            end
        end)
        f:close()
        if ok then data=fresh end
        return ok
    end
    local readable=E.util.read(load)==true
    local S={valid=valid,readable=readable}
    function S.get(key) return data[key] end
    function S.any() return next(data)~=nil end
    function S.put(key,c)
        if not readable or not goodKey(key) or not valid(c) then return false end
        local nextData,keys={},{}
        for k,v in pairs(data) do nextData[k]=v end
        if c.shape=='circle' then nextData[key]=nil
        else nextData[key]={shape=c.shape,sizing=c.sizing,angle=math.tointeger(c.angle)} end
        for k in pairs(nextData) do keys[#keys+1]=k end
        table.sort(keys)
        local lines={'GG shapes 1'}
        for _,k in ipairs(keys) do
            local v=nextData[k]
            lines[#lines+1]=table.concat({k,v.shape,v.sizing,v.angle},' ')
        end
        if not E.util.writeState(fs,path,lines) then return false end
        data=nextData
        return true
    end
    return S
end
