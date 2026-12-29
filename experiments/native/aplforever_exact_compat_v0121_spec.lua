-- Independent exact protected/latest import audit, not the historical selected manifest.
-- Historical compiler allowances are deliberately not carried forward.
-- No mutation, combat validation, promotion or breadth credit.
local headless=require("Game.harness.headless")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local manifest=assert(dofile(assert(os.getenv("APLFOREVER_NATIVE_MANIFEST"))))
local sourceRelease=assert(os.getenv("APLFOREVER_SOURCE_RELEASE"))
local currentOnly=os.getenv("APLFOREVER_CURRENT_ONLY")=="1"
local releaseAudit=os.getenv("APLFOREVER_RELEASE_AUDIT")=="1"
if releaseAudit then assert.are.equal("v1.0.0",sourceRelease) end
if currentOnly then
    assert.is_truthy(sourceRelease:match("^v%d+%.%d+%.%d+$"))
    assert.are.equal(23,#manifest,"one exact Current per Supported role")
    for _,row in ipairs(manifest) do assert.is_truthy(row.apl_file:find("/Current/",1,true)) end
else
    assert.is_truthy(sourceRelease:match("^v%d+%.%d+%.%d+$"))
end
local worlds={
    Druid=require("Forever.helpers.druid_loop_world"),
    Hunter=require("Forever.helpers.hunter_world"),
    Mage=require("Forever.helpers.mage_world"),
    Paladin=require("Forever.helpers.paladin_world"),
    Priest=require("Forever.helpers.priest_world"),
    Rogue=require("Forever.helpers.rogue_world"),
    Shaman=require("Forever.helpers.shaman_world"),
    Warlock=require("Forever.helpers.warlock_world"),
    Warrior=require("Forever.helpers.warrior_world"),
}
local function fixture(entry)
    if entry.apl_name=="Warrior_Protection" then
        return assert(require("Forever.helpers.protection_gate").content())
    end
    local base=assert(worlds[entry.class],"missing released class world "..entry.class)
    if entry.class=="Warrior" and entry.spec=="Arms" then return base end
    if entry.class=="Hunter" and (entry.spec=="BeastMastery" or entry.spec=="Marksmanship") then
        return assert(base[entry.spec.."Turret"],"missing published Hunter turret "..entry.spec)
    end
    return assert(base[entry.spec],"missing published world "..entry.apl_name)
end
local function read(path)
    local f=assert(io.open(root.."/"..path,"rb"))
    local data=assert(f:read("*a"));f:close();return data
end
local function one(entry)
    local C=fixture(entry)
    local H=headless.new({character=C.character(),pack=C.PACK})
    assert.are.same({},H.loadErrors)
    assert.are.same({},H.Hekili.Class.loadErrors or {})
    local apl=read(entry.apl_file)
    local lists,warnings=H.Hekili:ImportSimcAPL(entry.apl_name,
        "APLForever-v0121-Catalogue-Import",apl,C.PACK)
    assert.is_table(lists)
    assert.is_table(lists.default)
    assert.is_table(lists.precombat)
    assert.is_true(#lists.default>0,"empty default list")
    local rejects={}
    -- Record all importer warning text, not only hard failures.
    for msg in (warnings or ""):gmatch("[^\n]+") do
        print("V0121_IMPORT_WARNING",entry.apl_name,entry.revision,msg)
        if msg:find("Unsupported action",1,true) or msg:find("Unknown key",1,true) then
            rejects[#rejects+1]=msg
        end
    end
    local pack=assert(H.Hekili.DB.profile.packs[C.PACK])
    pack.lists=lists
    H.Hekili:LoadScripts()
    H.Hekili:ReviewPacks()
    local inactive={}
    for name in pairs(lists) do
        if not H.Hekili:IsListActive(C.PACK,name) then inactive[#inactive+1]=name end
    end
    table.sort(inactive)
    local count=0
    for _ in pairs(lists) do count=count+1 end
    local errors={}
    for _,e in ipairs(H.errors) do errors[#errors+1]=tostring(e) end
    print(("ALLROLE_V0121 role=%s revision=%s file=%s bytes=%s lists=%d compiler_errors=%d importer_rejects=%d inactive_lists=%d"):format(
        entry.apl_name,entry.revision,entry.apl_file,
        entry.sha256,count,
        #errors,#rejects,#inactive))
    for i,e in ipairs(errors) do print(("ALLROLE_COMPILER_DETAIL role=%s i=%d info=%s"):format(entry.apl_name,i,e:sub(1,250))) end
    for i,e in ipairs(rejects) do print(("ALLROLE_IMPORT_REJECT role=%s i=%d detail=%s"):format(entry.apl_name,i,e:sub(1,250))) end
    if #inactive>0 then print("ALLROLE_INACTIVE role="..entry.apl_name.." lists="..table.concat(inactive,",")) end
    -- Separate conservative syntax audit of explicit self-health predicates.
    -- This is a source-documented guard convention, not runtime health proof.
    -- Exclude target.health.* and other qualified namespaces.
    local guardDebt=0
    local lineNo=0
    for line in (apl.."\n"):gmatch("([^\n]*)\n") do
        lineNo=lineNo+1
        local cond=line:match(",if=([^,\r]+)")
        if cond then
            local selfHealth=false
            for expr in cond:gmatch("[%a_][%w_.]*") do
                if expr=="health.pct" or expr=="health.current" then selfHealth=true end
            end
            if selfHealth and not cond:match("^health%.known&") then
                guardDebt=guardDebt+1
                print("V0121_HEALTH_GUARD_REVIEW",entry.apl_file,lineNo,cond)
            end
        end
    end
    return {compiler=#errors,rejects=#rejects,inactive=#inactive,guardDebt=guardDebt,errors=errors,rejectDetails=rejects}
end
describe("v0.12.1 exact protected/latest compatibility diagnostic",function()
    it("checks every exact profile; classifies only the precisely reproduced Ret failure",function()
        local roles,seen,unexpected={}, {}, {}
        local clean,known,guardDebt=0,0,0
        local report={}
        for _,r in ipairs(manifest) do
            assert.is_nil(seen[r.apl_file],"duplicate manifest file")
            seen[r.apl_file]=true
            roles[r.apl_name]=true
            local ok,result=pcall(one,r)
            local key=r.apl_name.."/"..r.revision
            if not ok then
                unexpected[#unexpected+1]=key..": harness/engine exception "..tostring(result)
            else
                guardDebt=guardDebt+result.guardDebt
                local isRet=r.apl_name=="Paladin_Retribution"
                    and r.apl_file=="roles/Paladin/Current/APL_Paladin_Retribution_DPS_v1.0_Draft.txt"
                    and r.sha256=="dcbfa7e6c9ba4d34d40c3d464652917c47b240c4743ace3f2ba89595f693a3aa"
                local hasFailure=result.compiler>0 or result.rejects>0 or result.inactive>0
                if isRet and not hasFailure then
                    print("BLOCKED-RESOLVED",sourceRelease,r.apl_name,r.apl_file,r.sha256,"exact import CLEAN; reassess catalogue, no automatic selection")
                end
                -- Exact independent reproductions: v0.12.1 run47510475916;
                -- v1.0.0 run47678855122 and 47678854857. BLOCKED, never CLEAN.
                -- v1.3.0 Current run51937044275 job160578873194 exact head07c997b.
                -- Other releases/scopes and changed error sets must fail closed.
                local reproducedPin=sourceRelease=="v0.12.1" or sourceRelease=="v1.0.0"
                    or (currentOnly and sourceRelease=="v1.3.0")
                if isRet and reproducedPin and (not currentOnly or hasFailure) then
                    local exact=result.compiler==2 and result.rejects==1 and result.inactive==0
                      and result.rejectDetails[1]:find("Line 1: Unsupported action 'blessing_of_might'.",1,true)
                      and result.errors[1]:find("Unable to compile 'action.blessing_of_might.known'",1,true)
                      and result.errors[2]:find("precombat:1 conditions",1,true)
                    if exact then
                        for _,e in ipairs(result.errors) do
                            if not e:find("attempt to index field 'blessing_of_might' (a nil value)",1,true) then exact=false end
                        end
                    end
                    if exact then
                        known=known+1
                        report[#report+1]=table.concat({r.apl_name,r.apl_file,r.sha256,"BLOCKED"},"\t")
                        print("EXACT_COMPAT_BLOCKED",key,"known unsupported Blessing; NOT importable")
                    else unexpected[#unexpected+1]=key..": known error set changed; reassess" end
                elseif result.compiler>0 or result.rejects>0 or result.inactive>0 then
                    unexpected[#unexpected+1]=key..": compiler="..result.compiler.." rejected="..result.rejects.." inactive="..result.inactive
                else
                    clean=clean+1
                    report[#report+1]=table.concat({r.apl_name,r.apl_file,r.sha256,"CLEAN"},"\t")
                end
            end
        end
        local n=0;for _ in pairs(roles) do n=n+1 end
        assert.are.equal(23,n)
        print("EXACT_COMPAT_SUMMARY",n,#manifest,clean,known,#unexpected,guardDebt,"IMPORT_ONLY")
        for _,v in ipairs(unexpected) do print("EXACT_COMPAT_UNEXPECTED",v) end
        if not currentOnly and (sourceRelease=="v0.12.1" or releaseAudit) then
            assert.are.equal(1,known,"expected historical incompatibility must be independently confirmed")
        end
        assert.are.same({},unexpected,"additional exact profile incompatibility; diagnose, do not waive")
        assert.are.equal(#manifest,clean+known)
        if currentOnly or releaseAudit then
            local f=assert(io.open(assert(os.getenv("APLFOREVER_CURRENT_IMPORT_REPORT")),"w"))
            f:write(table.concat(report,"\n"),"\n");f:close()
            print(currentOnly and "CURRENT_IMPORT_SUMMARY" or "EXACT_RELEASE_IMPORT_SUMMARY",sourceRelease,"clean",clean,"blocked",known,"total",#manifest)
        end
    end)
end)
