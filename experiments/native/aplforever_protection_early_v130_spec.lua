-- Released v1.3.0 Protection kit. Synthetic gear and manual target count.
-- Isolate levels before Thunder Clap without changing the Rage threshold.
return function(describe,it,assert)
    local loop=require("Game.harness.loop")
    local gate=require("Forever.helpers.protection_gate")
    local root=assert(os.getenv("APLFOREVER_ROOT"))
    local function read(path)
        local f=assert(io.open(root.."/"..path,"rb"))
        local data=assert(f:read("*a"))
        f:close()
        return data
    end
    local base=read("roles/Warrior/Archive/APL_Warrior_Protection_v1.1_Draft.txt")
    local old="actions.early+=/heroic_strike,use_off_gcd=1,focus=2,if=active_enemies=1&rage.lo>=40"
    local new="actions.early+=/heroic_strike,use_off_gcd=1,focus=2,if=(active_enemies=1|(active_enemies>=2&!action.thunder_clap.known&!action.sunder_armor.known))&rage.lo>=40"
    local first,last=base:find(old,1,true)
    assert(first and not base:find(old,last+1,true),"one early Heroic Strike")
    local profiles={current=read("roles/Warrior/Current/APL_Warrior_Protection_Tank_v1.0_PendingInGame.txt"),base=base,
        trial=read("roles/Warrior/Candidates/APL_Warrior_Protection_v1.2_Draft.txt")}
    assert.are.equal(base:sub(1,first-1)..new..base:sub(last+1),profiles.trial,"only the reviewed guard changed")
    local function run(name,level,n,seed)
        local C=gate.content(level)
        local original=C.character
        if level<10 then
            function C.character()
                local c=original()
                c.form=1 -- trained Battle Stance, as in warriorProtSunder
                return c
            end
        end
        C.WORLD=setmetatable({attackers=n,mobHealth=1e9,mobDamage={1,2},mobPeriod=2},
            {__index=C.WORLD})
        local L=loop.new(C)
        local H=L.us
        local hk=H.Hekili
        assert.are.same({},H.loadErrors)
        if name~="shipped" then
            local lists,w=hk:ImportSimcAPL("Warrior_Protection","Protection "..name,profiles[name],C.PACK)
            assert.is_table(lists.early)
            assert.is_table(lists.default)
            assert.is_falsy((w or ""):find("Unsupported action",1,true))
            assert.is_falsy((w or ""):find("Unknown key",1,true))
            hk.DB.profile.packs[C.PACK].lists=lists
            hk:LoadScripts()
            hk:ReviewPacks()
            for k in pairs(lists) do assert.is_true(hk:IsListActive(C.PACK,k),k) end
        end
        local db=hk.DB.profile
        local t=db.toggles
        t.cooldowns.value=false
        t.cooldowns.override=false
        t.defensives.value=false
        t.movement.value=false
        t.interrupts.value=false
        if n>1 then db.specs[C.SPEC].aoe=n end
        t.mode.value=n>1 and "aoe" or "single"
        hk.State.reset("Primary",true)
        local S=hk.State
        assert.is_true(S:IsKnown("heroic_strike"))
        assert.are.equal(level>=6,S:IsKnown("thunder_clap"))
        assert.are.equal(level>=10,S:IsKnown("sunder_armor"))
        assert.are.equal(level>=14,S:IsKnown("revenge"))
        local id=assert(H.ns.VirtualState.KnownID(hk.Class.abilities.heroic_strike.id))
        local r=loop.run(L,seed,{duration=36},{{H=H}})
        local paid,queue,cancel,raw,spend=0,0,0,0,0
        for _,v in pairs(r.refused or {}) do raw=raw+v end
        for _,e in ipairs(r.W.truth) do
            if e.src==r.us and e.spell==id and e.t>=loop.PULL then
                if e.kind=="queue" then queue=queue+1
                elseif e.kind=="unqueue" then cancel=cancel+1
                elseif e.kind=="strike" and (e.cost or 0)>0 then
                    paid=paid+1
                    spend=spend+e.cost
                end
            end
        end
        local p=r.pressedBy or {}
        print("PROT_EARLY_V130",name,level,n,seed,"queue",queue,"paid",paid,"spent",spend,
            "cancel",cancel,"raw",raw,"shout",p.battle_shout or 0,"clap",p.thunder_clap or 0,"endRage",r.us.power)
        assert.are.equal(0,r.errors)
        assert.are.equal(0,r.raises)
        if name~="shipped" then assert.are.equal(0,raw,"custom refusal") end
        return {paid=paid,queue=queue,cancel=cancel,p=p,rage=r.us.power,spent=spend}
    end
    describe("Protection pre-Clap multi-target fallback",function()
        for _,seed in ipairs({30417,30419,30427}) do
            for _,level in ipairs({1,5}) do
                it("paid fallback L"..level.." seed "..seed,function()
                    run("shipped",level,2,seed)
                    local c=run("current",level,2,seed)
                    local a=run("base",level,2,seed)
                    local b=run("trial",level,2,seed)
                    assert.are.equal(0,c.paid)
                    assert.are.equal(0,a.paid)
                    assert.is_true(b.paid>=2 and b.queue>=b.paid,"repeated paid Heroic Strikes")
                    assert.are.equal(0,b.cancel)
                    assert.are.equal(a.p.battle_shout or 0,b.p.battle_shout or 0)
                end)
            end
        end
        it("independent three-target L3 holdout",function()
            local a=run("base",3,3,30439)
            local b=run("trial",3,3,30439)
            assert.are.equal(0,a.paid)
            assert.is_true(b.paid>0 and b.queue>=b.paid)
            assert.are.equal(0,b.cancel)
            assert.are.equal(a.p.battle_shout,b.p.battle_shout)
        end)
        for _,case in ipairs({{1,1},{5,1},{6,2},{10,2},{14,2}}) do
            local level,n=case[1],case[2]
            it("unchanged L"..level.." targets "..n,function()
                local a=run("base",level,n,30417)
                local b=run("trial",level,n,30417)
                assert.are.same(a,b)
            end)
        end
    end)
end
