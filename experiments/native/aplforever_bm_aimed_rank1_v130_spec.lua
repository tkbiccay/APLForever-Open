-- One product experiment: full BM v1.7 + a last-resort rank-1 Aimed Shot.
-- Runtime is the released hunter_world and loop, unchanged. No damage claim.
return function(describe,it,assert)
    local loop=require("Game.harness.loop")
    local hunter=require("Forever.helpers.hunter_world")
    local stock=hunter.BeastMasteryTurret
    local root=assert(os.getenv("APLFOREVER_ROOT"))
    local function read(path)
        local f=assert(io.open(root.."/"..path,"rb"))
        local t=assert(f:read("*a"));f:close();return t
    end
    local current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt")
    local base=read("roles/Hunter/Archive/APL_Hunter_BeastMastery_v1.7_Draft.txt")
    local line="actions+=/aimed_shot_rank1,if=settings.use_aimed_shot&action.aimed_shot_rank1.known&target.outside8&action.aimed_shot_rank1.in_range&ranged_remains>action.aimed_shot.cast+0.15&mana.lo>=action.aimed_shot_rank1.cost&mana.lo<action.aimed_shot.cost&(!settings.use_summon_hawk|!action.summon_hawk.known|pet.hawk.count>=2)"
    local revised,n=base:gsub("\nactions%.melee=", "\n"..line.."\nactions.melee=",1)
    assert.are.equal(1,n,"exact one-line terminal delta")
    local stored=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.8_Draft.txt")
    assert.are.equal(revised,stored,"exact full BM v1.8 file")
    local apl={current=current,base=base,revised=stored}
    local highIDs={[20900]=true,[20901]=true,[20902]=true,[20903]=true,[20904]=true}
    local function run(profile,seed,case)
        local off=case.off or {}
        local previousMulti=stock.IDS.multi_shot
        stock.IDS.multi_shot=nil
        local C=setmetatable({
            SCENARIO="game",
            WORLD=setmetatable({
                distance=case.distance or 12,
                power=case.low and 150 or stock.WORLD.max,
                ranged=case.fast and stock.WORLD.ranged or hunter.SurvivalRanged.WORLD.ranged,
                attackers=case.aoe and 2 or 1,
                mobHealth=1e9,
            },{__index=stock.WORLD}),
            character=function()
                local char=stock.character()
                -- Isolate rank visibility without inventing level/gear scaling:
                -- the source build stays level 60; only higher Aimed ranks are removed.
                if case.firstRank then
                    local ids={}
                    for _,id in ipairs(char.known) do
                        if not highIDs[id] then ids[#ids+1]=id end
                    end
                    char.known=ids
                end
                if case.aoe then
                    char.known[#char.known+1]=2643
                    stock.IDS.multi_shot={2643}
                end
                return char
            end,
        },{__index=stock})
        local L=loop.new(C)
        local H=L.us
        local hk=H.Hekili
        assert.are.same({},H.loadErrors)
        assert.are.same({},hk.Class.loadErrors or {})
        local sp=assert(rawget(hk.DB.profile.specs,stock.SPEC))
        local name=C.PACK
        if profile~="shipped" then
            local lists,warnings=hk:ImportSimcAPL("Hunter_BeastMastery","APLForever rank1 "..profile,apl[profile],C.PACK)
            for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
            assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
            assert.is_falsy((warnings or ""):find("Unknown key",1,true))
            name="APLForever BM rank1 "..profile
            H.ns.ImportPack(name,{spec=stock.SPEC,lists=lists,builtIn=false})
            sp.package=name
            hk:LoadScripts();hk:ReviewPacks();hk:SettingsChanged()
            for k in pairs(lists) do assert.is_true(hk:IsListActive(name,k),k) end
        end
        local id=assert(H.ns.PackID(name))
        local E=hk.Engine
        for _,key in ipairs({"summon_hawk","aimed_shot","arcane_shot"}) do
            local entry=assert(H.ns.SettingEntry(stock.SPEC,"use_"..key))
            if profile~="shipped" then
                assert.is_true(E.SettingDefault(entry,id),"custom setting default "..key)
                assert.is_true(E.SettingValue(sp,entry,id),"fresh "..key)
            end
            if off[key] then assert.is_true(E.SetSetting(sp,entry,id,false)) end
        end
        hk:SettingsChanged()
        local t=hk.DB.profile.toggles
        t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
        t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
        t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
        if case.aoe then sp.aoe=2;t.mode.value="aoe" end
        hk.State.reset("Primary",true)
        if profile=="revised" then
            assert.are.equal(not case.firstRank,hk.State:IsKnown("aimed_shot_rank1"),"rank variant visibility")
            assert.is_true(hk.State:IsKnown("aimed_shot"))
            for _,key in ipairs({"summon_hawk","aimed_shot","arcane_shot"}) do
                assert.are.equal(not off[key],E.effective["use_"..key],key)
            end
            local low,high=C.resolve("aimed_shot_rank1",H),C.resolve("aimed_shot",H)
            assert.are.equal(19434,low.spell)
            assert.are.equal(6,low.cooldown)
            assert.are.same(high.range,low.range)
            assert.are.equal(high.cast,low.cast)
            if not case.firstRank then
                assert.is_true(low.cost<high.cost,"rank-specific price")
                assert.is_true(low.spell~=high.spell)
            else assert.are.equal(low.cost,high.cost) end
            if case.aoe then
                local shared=false
                for _,spell in ipairs(low.ids) do if spell==2643 then shared=true end end
                assert.is_true(shared,"Multi-Shot category included in actual resolver")
            end
        end
        local rr=loop.run(L,seed,{duration=case.duration or 55},{{H=H}})
        local p=rr.pressedBy or {}
        local raw=0
        for _,v in pairs(rr.refused or {}) do raw=raw+v end
        local paid,autos,rank1=0,0,0
        for _,ev in ipairs(rr.W.truth) do
            if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
                if ev.spell==75 then autos=autos+1
                elseif ev.spell==19434 then
                    rank1=rank1+1
                    if (ev.cost or 0)>0 then paid=paid+1 end
                end
            end
        end
        print("BM_RANK1_V130",case.name,profile,seed,"rank1Press",p.aimed_shot_rank1 or 0,"rank1Events",rank1,"paidRank1",paid,
            "aimed",p.aimed_shot or 0,"hawk",p.summon_hawk or 0,"arcane",p.arcane_shot or 0,"sting",p.serpent_sting or 0,
            "multi",p.multi_shot or 0,"autos",autos,"raw",raw,"mana",rr.us.power,"errors",rr.errors,"raises",rr.raises)
        stock.IDS.multi_shot=previousMulti
        assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
        if profile~="shipped" then assert.are.equal(0,raw,"custom raw refusal") end
        if profile=="revised" and (off.aimed_shot or case.firstRank or case.distance==6) then
            assert.are.equal(0,p.aimed_shot_rank1 or 0,"forbidden rank-1 press")
        end
        return {p=p,rank1=rank1,paid=paid,autos=autos,raw=raw,mana=rr.us.power}
    end
    describe("BM v1.7 rank-1 last-resort experiment exact v1.3.0",function()
        for _,seed in ipairs({40111,40123,40127}) do
            it("low Mana slow bow, isolated Aimed setting "..seed,function()
                local case={name="low-isolated",low=true,off={summon_hawk=true,arcane_shot=true}}
                local before=run("base",seed,case)
                local after=run("revised",seed,case)
                assert.are.equal(0,before.p.aimed_shot_rank1 or 0)
                assert.is_true((after.p.aimed_shot_rank1 or 0)>0,"positive rank-1 fallback not exercised")
                assert.is_true(after.rank1>0 and after.paid>0,"paid rank-1 event required, not just a recommendation")
                assert.is_true(after.autos>0,"Auto Shot continuation")
                assert.is_true((after.p.aimed_shot or 0)+(after.p.serpent_sting or 0)>0,"normal follow-on")
            end)
            it("ordinary and low Mana default settings, Hawk priority "..seed,function()
                local normal={name="ordinary",duration=12}
                local a,b=run("base",seed,normal),run("revised",seed,normal)
                assert.are.equal(0,b.p.aimed_shot_rank1 or 0,"no ordinary downrank")
                assert.are.same(a.p,b.p,"ordinary accepted sequence counts")
                assert.are.equal(a.autos,b.autos)
                local low={name="low-default",low=true}
                local x,y=run("base",seed,low),run("revised",seed,low)
                assert.is_true((y.p.summon_hawk or 0)>=(x.p.summon_hawk or 0),"Hawk refill lost")
                assert.is_true(y.paid>0,"default paid fallback")
                assert.are.equal(x.autos,y.autos)
                assert.is_true(y.autos>0,"Auto Shot continuation")
            end)
        end
        it("reference profiles, off switch, trained rank-one only, deadzone and fast bow",function()
            local low={name="low-reference",low=true}
            run("current",40111,low);run("shipped",40111,low)
            run("revised",40111,{name="aimed-off",low=true,off={aimed_shot=true,summon_hawk=true,arcane_shot=true}})
            run("revised",40111,{name="rank-one-known",low=true,firstRank=true,off={summon_hawk=true,arcane_shot=true}})
            run("revised",40111,{name="deadzone",low=true,distance=6})
            local fastBase=run("base",40111,{name="fast-bow",low=true,fast=true})
            local fastNew=run("revised",40111,{name="fast-bow",low=true,fast=true})
            assert.are.equal(fastBase.autos,fastNew.autos,"fast bow Auto count")
            run("base",40111,{name="manual-aoe",low=true,aoe=true})
            run("revised",40111,{name="manual-aoe",low=true,aoe=true})
            local full={name="manual-aoe-full",aoe=true,duration=95}
            local a,b=run("base",40111,full),run("revised",40111,full)
            assert.is_true((a.p.multi_shot or 0)>0,"baseline Multi-Shot control")
            assert.is_true((b.p.multi_shot or 0)>0,"stored Multi-Shot control")
        end)
    end)
end
