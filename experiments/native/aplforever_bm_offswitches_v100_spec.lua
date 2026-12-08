-- Functional settings coverage, not a new HHA or DPS experiment.
return function(describe,it,assert)
    local loop=require("Game.harness.loop")
    local hunter=require("Forever.helpers.hunter_world")
    local stock=hunter.BeastMasteryTurret
    local root=assert(os.getenv("APLFOREVER_ROOT"))
    local function read(p)
        local f=assert(io.open(root.."/"..p,"rb"))
        local s=assert(f:read("*a"));f:close();return s
    end
    local apl={
        current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt"),
        base=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.6_Draft.txt"),
        revised=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.7_Draft.txt"),
    }
    local keys={"summon_hawk","aimed_shot","arcane_shot"}
    local expected=apl.base
    for _,key in ipairs(keys) do
        local n
        expected,n=expected:gsub("actions%+=/"..key..",if=","actions+=/"..key..",if=settings.use_"..key.."&")
        assert.are.equal(1,n,key)
    end
    assert.are.equal(expected,apl.revised,"only the three verified gates may differ")
    local function run(profile,seed,case,off)
        off=off or {}
        local C=setmetatable({
            SCENARIO="game",
            WORLD=setmetatable({distance=12,power=stock.WORLD.max,mobHealth=1e9,
                attackers=case.aoe and 2 or 1,
                ranged=case.slow and hunter.SurvivalRanged.WORLD.ranged or stock.WORLD.ranged},
                {__index=stock.WORLD}),
            character=function()
                local char=stock.character()
                -- The released BM turret kit omits trained Multi-Shot. Its source
                -- maps spell 2643 and a real ranged cost/cooldown; add only on AoE.
                stock.IDS.multi_shot=nil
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
        local name=C.PACK
        local sp=assert(rawget(hk.DB.profile.specs,stock.SPEC))
        if profile~="shipped" then
            local lists,warnings=hk:ImportSimcAPL("Hunter_BeastMastery","APLForever-BM-offswitch-"..profile,apl[profile],C.PACK)
            for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
            assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
            assert.is_falsy((warnings or ""):find("Unknown key",1,true))
            -- Test the real per-priority settings store with a fresh custom id,
            -- not the built-in scenario's saved WoWSims switches.
            name="APLForever BM "..profile
            H.ns.ImportPack(name,{spec=stock.SPEC,lists=lists,builtIn=false})
            sp.package=name
            hk:LoadScripts();hk:ReviewPacks();hk:SettingsChanged()
            assert.is_true(H.ns.PackID(name):match("^custom%-")~=nil)
            for k in pairs(lists) do assert.is_true(hk:IsListActive(name,k),k) end
        end
        local id=assert(H.ns.PackID(name))
        local E=hk.Engine
        for _,key in ipairs(keys) do
            local setting="use_"..key
            local entry=assert(H.ns.SettingEntry(stock.SPEC,setting),setting)
            assert.is_true(E.SettingDefault(entry,id),setting.." default")
            assert.is_true(E.SettingValue(sp,entry,id),setting.." fresh value")
            if off[key] then assert.is_true(E.SetSetting(sp,entry,id,false)) end
        end
        hk:SettingsChanged()
        for _,key in ipairs(keys) do
            assert.are.equal(not off[key],E.effective["use_"..key],key.." actual settings read")
            assert.is_true(hk.State:IsKnown(key),key.." trained positive control")
        end
        local t=hk.DB.profile.toggles
        t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
        t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
        t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
        -- Exercise the released manual AoE control, not an invented enemy read.
        -- State.lua 6843-6844: Primary in aoe mode takes the spec AoE minimum.
        if case.aoe then
            sp.aoe=2
            t.mode.value="aoe"
            assert.is_true(hk.State:IsKnown("multi_shot"),"trained Multi-Shot control")
            hk.State.reset("Primary",true)
            assert.is_true(hk.State.active_enemies>=2,"manual AoE target observation")
        end
        assert.are.same({},H.errors)
        local rr=loop.run(L,seed,{duration=95},{{H=H}})
        assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
        local p=rr.pressedBy or {}
        local raw=0
        for _,n in pairs(rr.refused or {}) do raw=raw+n end
        local spells={}
        for key,ids in pairs(stock.IDS) do
            for _,spell in ipairs(ids) do spells[spell]=key end
        end
        local paid,autos,seq={},0,{}
        for _,ev in ipairs(rr.W.truth) do
            if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
                if ev.spell==75 then autos=autos+1 end
                local key=spells[ev.spell]
                if key then paid[key]=(paid[key] or 0)+1;seq[#seq+1]=key end
            end
        end
        print("BM_OFFSWITCH",profile,seed,case.name,id,p.summon_hawk or 0,p.aimed_shot or 0,p.arcane_shot or 0,p.multi_shot or 0,p.serpent_sting or 0,autos,raw,rr.us.power)
        if profile~="shipped" then
            assert.are.equal(0,raw,"custom raw refusal")
            assert.is_true((p.serpent_sting or 0)>0 or (p.multi_shot or 0)>0,"remaining ranged fallback not exercised")
            assert.is_true(autos>0,"auto-shot continuation missing")
            for _,key in ipairs(keys) do
                if off[key] and profile=="revised" then
                    assert.are.equal(0,p[key] or 0,key.." OFF press")
                    assert.are.equal(0,paid[key] or 0,key.." OFF cast")
                end
            end
        end
        stock.IDS.multi_shot=nil
        return {pressed=p,paid=paid,sequence=seq,autos=autos,mana=rr.us.power,raw=raw}
    end
    describe("BM v1.7 exact stored native settings and fallback",function()
        for _,seed in ipairs({40111,40123,40127}) do
            it("fresh defaults and all OFF "..seed,function()
                local case={name="ST"}
                local old=run("base",seed,case)
                local new=run("revised",seed,case)
                assert.are.same(old,new,"fresh defaults must preserve exact v1.6 behaviour")
                assert.is_true((new.pressed.summon_hawk or 0)>0,"Hawk positive missing")
                assert.is_true((new.pressed.arcane_shot or 0)>0,"Arcane positive missing")
                run("revised",seed,case,{summon_hawk=true,aimed_shot=true,arcane_shot=true})
            end)
        end
        it("shipped and working comparator; individual off-switches",function()
            local case={name="ST"}
            run("shipped",40111,case)
            run("current",40111,case)
            run("revised",40111,case,{summon_hawk=true})
            run("revised",40111,case,{arcane_shot=true})
            -- The released slow ranged fixture opens a legal Aimed Shot timing
            -- window that a 1.8 s turret bow may never offer. Isolate the switch.
            local slow={name="slow ranged Aimed",slow=true}
            local on=run("revised",40111,slow,{summon_hawk=true,arcane_shot=true})
            assert.is_true((on.pressed.aimed_shot or 0)>0,"Aimed positive opportunity not exercised")
            run("revised",40111,slow,{summon_hawk=true,arcane_shot=true,aimed_shot=true})
            run("revised",40111,case,{aimed_shot=true})
        end)
        it("automatic Multi-Shot remains active with default and optional shots OFF",function()
            local case={name="two attackers",aoe=true}
            local old=run("base",40123,case)
            local new=run("revised",40123,case)
            assert.are.same(old,new)
            local off=run("revised",40123,case,{summon_hawk=true,arcane_shot=true,aimed_shot=true})
            assert.is_true((new.pressed.multi_shot or 0)>0,"AoE positive opportunity not exercised")
            assert.is_true((off.pressed.multi_shot or 0)>0,"Multi-Shot disabled by unrelated switches")
        end)
    end)
end
