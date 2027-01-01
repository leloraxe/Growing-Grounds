-- Palworld checks the local work bounds against a circle when choosing a job.
-- Offer an idle station inside that circle until a Pal takes it. The building,
-- its transform, the work amount and the assignment stay under game control.
return function(E,S)
    local W={}
    local valid,guid,now=E.valid,E.util.guid,E.clock or os.time
    local pending,epoch,resumeAt={},0,0
    local function same(p,x,y)
        return math.abs(p.X-x)<.01 and math.abs(p.Y-y)<.01
    end
    local function live(w)
        return valid(w) and not w:HasAnyFlags(0x30) and w:IsA('/Script/Pal.PalWorkProgress')
    end
    local function idle(w)
        return w.CurrentState==1 and #w.AssignRepInfoArray.Items==0 and #w.WorkingPlayerUIds==0
            and w:GetRequiredWorkAmount()>0 and not w:IsCompleted()
    end
    local function restore(item)
        local w=item.work
        if not live(w) or guid(w.ID)~=item.id then return end
        local p=w.WorkableBounds.Location
        if same(p,item.x,item.y) then p.X,p.Y=item.originalX,item.originalY end
    end
    function W.reset()
        epoch=epoch+1
        for _,item in ipairs(pending) do
            E.guard('restore station',function() restore(item) end)
        end
        pending={}
    end
    local function watch(token,untilTime)
        local ok=E.guard('station timer',function()
            ExecuteInGameThreadWithDelay(60,function()
                if token~=epoch then return end
                if now()>=untilTime then W.reset();return end
                for i=#pending,1,-1 do
                    local item=pending[i]
                    if not E.util.read(function() return live(item.work) and idle(item.work) end) then
                        E.guard('restore station',function() restore(item) end)
                        table.remove(pending,i)
                    end
                end
                if #pending>0 then watch(token,untilTime) end
            end)
        end)
        if not ok then W.reset() end
    end

    local function station(w,bases)
        if not live(w) then return end
        local key=guid(w.BaseCampIdBelongTo)
        local base=bases[key]
        if not base then return end
        local t=w.Transform
        if not valid(t) or t:GetClass():GetFName():ToString()~='PalWorkProgressTransformMapObject'
                or not t.bCached then return end
        local cache=t.TransformCache
        local at,q=cache.Translation,cache.Rotation
        local dx,dy=at.X-base.x,at.Y-base.y
        local outside=dx^2+dy^2>base.fp.scale^2
        if not outside then
            -- After a radius upgrade an interrupted job may now be inside.
            local p=w.WorkableBounds.Location
            if p.X==0 and p.Y==0 then return end
        elseif not base.fp:contains(dx,dy) then return end
        if not (math.abs(q.X)<.0001 and math.abs(q.Y)<.0001 and math.abs(q.W^2+q.Z^2-1)<.0001) then return end
        local id,owner=guid(w.ID),guid(w.OwnerMapObjectModelId)
        if id=='0:0:0:0' or owner=='0:0:0:0' then return end
        -- Inverse yaw. At most two radii from the centre, 45% stays inside
        -- even at a triangle's tip. This offset survives radius changes.
        local c,s=1-2*q.Z^2,2*q.Z*q.W
        return {work=w,id=id,owner=owner,key=key,base=base,outside=outside,
            shiftX=-.55*(c*dx+s*dy),shiftY=-.55*(c*dy-s*dx)}
    end
    local function offer(item)
        local base,w=item.base,item.work
        if not base.manager then
            local utility=E.objects.find('/Script/Pal.Default__PalUtility')
            base.manager=utility:GetMapObjectManager(base.model)
        end
        if not valid(base.manager) then return end
        local m=base.manager:FindModel(w.OwnerMapObjectModelId)
        if not valid(m) or m:HasAnyFlags(0x30) or guid(m.InstanceId)~=item.owner
                or guid(m.BaseCampIdBelongTo)~=item.key then return end
        local at=m.InitialTransformCache.Translation
        if not base.fp:contains(at.X-base.x,at.Y-base.y) then return end
        local original,p=m.WorkableBounds.Location,w.WorkableBounds.Location
        item.originalX,item.originalY=original.X,original.Y
        item.x,item.y=original.X+item.shiftX,original.Y+item.shiftY
        -- A shutdown can interrupt selection. Repair only our exact offset.
        if same(p,item.x,item.y) then p.X,p.Y=original.X,original.Y end
        if not item.outside or not same(p,original.X,original.Y) or not idle(w) then return end
        item.base=nil
        pending[#pending+1]=item
        p.X,p.Y=item.x,item.y
    end
    function W.refresh(own)
        if not S.hasCustom() or now()<resumeAt or #pending>0 then return end
        local bases={}
        for key,entry in pairs(own) do
            local b=entry.base
            if S.custom(key) and valid(b) and not b.bTemporary and b:IsAvailable() then
                local fp=S.visible(b)
                local origin=b:GetTransform().Translation
                if fp then bases[key]={x=origin.X,y=origin.Y,fp=fp,model=b} end
            end
        end
        if not next(bases) then return end
        for _,w in ipairs(E.objects.all('PalWorkProgress')) do
            E.guard('offer station',function()
                local item=station(w,bases)
                if item then offer(item) end
            end)
        end
        if #pending>0 then watch(epoch,now()+4) end
    end
    function W.install()
        local function beforeSave()
            resumeAt=now()+5
            W.reset()
        end
        for _,path in ipairs({'PalCloudSaveManager:EventOnWorldAutoSaveStart',
                               'PalSaveGameManager:StartWorldDataAutoSave'}) do
            local a,b=RegisterHook('/Script/Pal.'..path,beforeSave,function()end)
            assert(type(a)=='number' and a>=0 and type(b)=='number' and b>=0,'Missing hook '..path)
        end
    end
    return W
end
