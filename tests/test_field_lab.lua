local root=arg[1] or './'
function FName(s) return {ToString=function() return s end} end
function FText(s) return s end
local function dt(lab)
    local rows={Lab=lab}
    return {rows=rows,FindRow=function(_,k) return rows[k] end,
        AddRow=function(_,k,v) assert(not rows[k]); rows[k]=v end,
        RowStruct={ForEachProperty=function(_,f)
            for k in pairs(lab or {}) do f({GetFName=function() return FName(k) end}) end
        end}}
end
local master=dt({Hp=4000,BlueprintClassName=FName('BP_BuildObject_Lab')})
local build=dt({MapObjectId=FName('Lab'),SortId=5,Material1_Count=30})
local tech=dt({UnlockBuildObjects={FName('Lab'),FName('Neighbor')}})
local icon=dt({SoftIcon='installed'})
local names=dt()
local tables={MapObjectMasterDataTable=master,BuildObjectDataTable=build,BuildObjectIconDataTable=icon,
    MapObjectNameText=names,BuildObjectDescText=dt()}
local E={objects={find=function(path) return tables[path:match('%.DT_(%w+)$')] end},valid=function(x)return x~=nil end,
    colors={lab={settle=function(d,k,v) d.rows[k]=v end}},util={read=function(f)return f() end},culture=function()return 'en' end}
local F=dofile(root..'src/field_lab.lua')(E)
assert(not F.prepare() and not master.rows[F.id])
tables.TechnologyRecipeUnlock=tech
assert(F.prepare() and F.prepare())
local unlock=tech.rows.Lab.UnlockBuildObjects
assert(#unlock==3 and unlock[2]:ToString()=='Neighbor' and unlock[3]:ToString()==F.id)
assert(master.rows[F.id].BlueprintClassName:ToString()=='BP_BuildObject_Lab')
assert(build.rows.Lab.MapObjectId:ToString()=='Lab' and build.rows[F.id].MapObjectId:ToString()==F.id)
assert(build.rows[F.id].Material1_Count==30 and build.rows[F.id].SortId==6 and icon.rows[F.id].SoftIcon=='installed')
assert(names.rows['MAPOBJECT_NAME_'..F.id].TextData=='Field Research Lab')
print('Field Lab registration, retry, identity, source recipe and shared unlock passed')
