-- F1: real engine recommendations from fake-client observations, not healing or interrupt outcomes.
return function(describe,it,assert)
    local headless=require("Game.harness.headless")
    local fake=require("Game.State.helpers.fake_api")
    local loop=require("Game.harness.loop")
    local C=require("Forever.helpers.druid_loop_world").Guardian
    local root=assert(os.getenv("APLFOREVER_ROOT"))
    local function read(path)
        local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
    end
    local profiles={
        current=read("roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt"),
        candidate=read("roles/Druid/Candidates/APL_Druid_Guardian_v1.9_Draft.txt"),
    }
    local function install(H,profile)
        assert.are.same({},H.loadErrors)
        assert.are.same({},H.Hekili.Class.loadErrors or {})
        if profile~="shipped" then
            local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Guardian","APLForever-Guardian-"..profile,profiles[profile],C.PACK)
            assert.is_table(lists.default);assert.is_table(lists.precombat)
            assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
            assert.is_falsy((warnings or ""):find("Unknown key",1,true))
            if profile=="candidate" then
                assert.is_table(lists.interrupts);assert.is_table(lists.emergency_defensives)
            end
            H.Hekili.DB.profile.packs[C.PACK].lists=lists
            H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
            for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
        end
        assert.are.same({},H.errors)
        return H.Hekili.DB.profile.toggles
    end
    local function controls(t)
        t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
        t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
        t.movement.value=false;t.potions.value=false;t.potions.override=false
    end
    local function contains(a,key)
        for _,v in ipairs(a) do if v==key then return true end end
        return false
    end
    local additions={"feral_charge_interrupt","frenzied_regeneration","healthstone","healing_potion"}
    local function trial(profile,case)
        local char=C.character()
        char.power={type=1,token="RAGE",max=100,value=case.rage or 60}
        -- The released Hybrid world does not carry Feral Charge; use its pinned
        -- spellbook ranks and the native 8-25 yd client range definition.
        if not case.untrained then
            char.known[#char.known+1]=1238122
            char.known[#char.known+1]=16979
        end
        if case.nofr then
            for i=#char.known,1,-1 do if char.known[i]==22842 then table.remove(char.known,i) end end
        end
        if case.caster then char.form=0 end
        char.ranges=char.ranges or {};char.ranges[1238122]={8,25};char.ranges[16979]={8,25}
        local H=headless.new({character=char,pack=C.PACK})
        local t=install(H,profile);controls(t)
        t.interrupts.value=case.interrupt==true;t.interrupts.separate=case.inline~=true
        t.defensives.value=case.defensive==true;t.defensives.separate=true
        H.ctl.exists.target=true;H.ctl.inRange.target=true
        H.ctl.distance.target=case.secretRange and fake.SECRET or (case.distance or 4)
        H.ctl.power[1]=case.rage or 60
        H.ctl.healthPlain=case.health~=nil
        H.ctl.health=case.health or 200;H.ctl.healthMax=1000
        if case.item then
            H.ctl.itemCount[case.item]=1
            H.ctl.itemUsable[case.item]=case.unusable~=true
            if case.itemCD then H.ctl.itemCooldown[case.item]={H.ctl.now,120,1} end
        end
        H.Fire("PLAYER_TARGET_CHANGED")
        H.Fire("UNIT_POWER_UPDATE","player","RAGE");H.Fire("SPELL_UPDATE_USABLE")
        H.Fire("BAG_UPDATE_DELAYED")
        H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
        H.Fire("UNIT_POWER_UPDATE","player","RAGE")
        H.Fire("UNIT_HEALTH","player")
        if case.cast then
            H.ctl.targetCast={bar=42,channel=false}
            H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
            H.Fire(case.uninterruptible and "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" or "UNIT_SPELLCAST_INTERRUPTIBLE","target")
        end
        local result={Primary={},Interrupts={},Defensives={}}
        for _,name in ipairs({"Primary","Interrupts","Defensives"}) do
            assert.is_true(H.Hekili.Engine.Subscribe(name,function() end))
        end
        local start=H.ctl.now
        for i=1,6 do
            local ok,err=headless.cycle(H,start+i*0.4)
            assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
            for _,name in ipairs({"Primary","Interrupts","Defensives"}) do
                local out=H.Hekili.Engine.Output[name]
                result[name][i]=out and out.count>0 and out.recs[1].actionName or "NO_ACTION"
            end
            H.Hekili.State.reset("Primary",true)
            local S=H.Hekili.State
            assert.are.equal(case.cast==true,S.debuff.casting.up,"real target cast observation")
            if case.uninterruptible then assert.are.equal(1,S.debuff.casting.v2) end
            assert.are.equal(case.caster~=true,S.buff.bear_form.up,"real form observation")
            assert.are.equal(case.health~=nil,S.health.known,"real health observation")
            if case.health then assert.is_true(math.abs(S.health.pct-case.health/10)<0.01,"observed health percentage") end
            if case.rage==0 then assert.is_true(S.rage.lo<5,"low Rage observation") end
        end
        print("GUARDIAN_FUNCTIONAL",profile,case.name,table.concat(result.Primary,","),table.concat(result.Interrupts,","),table.concat(result.Defensives,","))
        return result
    end
    local cases={
        {name="charge separate",distance=12,interrupt=true,cast=true,expected="feral_charge_interrupt",display="Interrupts",shipped=true},
        {name="charge inline",distance=12,interrupt=true,cast=true,inline=true,expected="feral_charge_interrupt",display="Primary"},
        {name="charge too close",distance=4,interrupt=true,cast=true},
        {name="charge too far",distance=30,interrupt=true,cast=true},
        {name="charge secret range",secretRange=true,interrupt=true,cast=true},
        {name="charge off",distance=12,cast=true},
        {name="charge uninterruptible",distance=12,interrupt=true,cast=true,uninterruptible=true},
        {name="charge no cast",distance=12,interrupt=true},
        {name="charge low rage",distance=12,interrupt=true,cast=true,rage=0},
        {name="charge untrained",distance=12,interrupt=true,cast=true,untrained=true},
        {name="caster no new interrupt",distance=12,interrupt=true,cast=true,caster=true},
        {name="FR low known health",defensive=true,health=270,expected="frenzied_regeneration",display="Defensives",shipped=true},
        {name="FR above threshold",defensive=true,health=290},
        {name="FR unknown health",defensive=true},
        {name="FR defensives off",health=200},
        {name="FR untrained",defensive=true,health=200,nofr=true},
        {name="healthstone",defensive=true,health=290,nofr=true,item=5509,expected="healthstone",display="Defensives",shipped=true},
        {name="healthstone unusable",defensive=true,health=290,nofr=true,item=5509,unusable=true},
        {name="healthstone above threshold",defensive=true,health=310,nofr=true,item=5509},
        {name="healthstone unknown health",defensive=true,nofr=true,item=5509},
        {name="healing potion with Potions OFF",defensive=true,health=240,nofr=true,item=929,expected="healing_potion",display="Defensives",shipped=true},
        {name="healing potion cooldown",defensive=true,health=240,nofr=true,item=929,itemCD=true},
        {name="healing potion defensives OFF",health=240,nofr=true,item=929},
        {name="healing potion unknown health",defensive=true,nofr=true,item=929},
        {name="no consumables in bags",defensive=true,health=200,nofr=true},
    }
    describe("Guardian exact v1.9 functional observations",function()
        for _,case in ipairs(cases) do
            it(case.name,function()
                local old=trial("current",case)
                local new=trial("candidate",case)
                for _,key in ipairs(additions) do
                    for _,display in ipairs({"Primary","Interrupts","Defensives"}) do
                        assert.is_false(contains(old[display],key),"old profile unexpectedly contains addition")
                        if key~=case.expected or display~=case.display then
                            assert.is_false(contains(new[display],key),"unexpected new recommendation "..key.." in "..display)
                        end
                    end
                end
                if case.expected then
                    assert.is_true(contains(new[case.display],case.expected),"candidate positive opportunity not exercised")
                    if case.shipped then
                        local default=trial("shipped",case)
                        assert.is_true(contains(default[case.display],case.expected),"shipped positive opportunity not exercised")
                    end
                end
            end)
        end
    end)
    local function progression(profile,seed,rage,attackers)
        local content=setmetatable({SCENARIO="game",WORLD=setmetatable({power=rage,attackers=attackers,mobHealth=1e9},{__index=C.WORLD})},{__index=C})
        local L=loop.new(content)
        local H=L.us;local t=install(H,profile);controls(t)
        t.defensives.value=false;t.interrupts.value=true;t.interrupts.separate=false
        local rr=loop.run(L,seed,{duration=75},{{H=H}})
        assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
        local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
        local p=rr.pressedBy or {}
        for _,key in ipairs(additions) do assert.are.equal(0,p[key] or 0) end
        local offensive=(p.primal_bite or 0)+(p.lacerate or 0)+(p.swipe_bear or 0)+(p.maul or 0)
        print("GUARDIAN_FUNCTIONAL_PROGRESS",profile,seed,rage,attackers,rr.presses,offensive,raw,rr.us.power)
        assert.is_true(offensive>0,"ordinary rotation not exercised")
        assert.are.equal(0,raw,"ordinary refusal")
        return {pressed=p,raw=raw,rage=rr.us.power,accepted=rr.presses}
    end
    describe("Guardian ordinary no-cast, no-emergency fallback",function()
        for _,case in ipairs({{30417,0,1},{30503,25,2},{30509,90,3}}) do
            it("matched seed "..case[1],function()
                assert.are.same(progression("current",case[1],case[2],case[3]),progression("candidate",case[1],case[2],case[3]))
            end)
        end
    end)
end
