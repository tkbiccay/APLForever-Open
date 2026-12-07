-- F1: actual released engine recommendations, no fabricated successful interrupts.
-- In-memory complete v1.2 + two stance-legal interrupts. No new revision until measured.
return function(describe,it,assert)
    local headless=require("Game.harness.headless")
    local C=require("Forever.helpers.warrior_world")
    local root=assert(os.getenv("APLFOREVER_ROOT"))
    local function read(path)
        local f=assert(io.open(root.."/"..path,"rb"))
        local s=assert(f:read("*a"));f:close();return s
    end
    local profiles={
        current=read("roles/Warrior/Current/APL_Warrior_Arms_DPS_v1.0_StaticValidated.txt"),
        omitted=read("roles/Warrior/Candidates/APL_Warrior_Arms_v1.1_Draft.txt"),
        guarded=read("roles/Warrior/Candidates/APL_Warrior_Arms_v1.2_Draft.txt"),
    }
    local anchor="actions=call_action_list,name=defensive_cures,if=toggle.defensives"
    local proposed,n=profiles.guarded:gsub(anchor,
        "actions=call_action_list,name=interrupts,if=toggle.interrupts\nactions+=/call_action_list,name=defensive_cures,if=toggle.defensives")
    assert.are.equal(1,n)
    profiles.proposed=proposed.."\nactions.interrupts=pummel,if=action.pummel.known&toggle.interrupts&target.casting&buff.berserker_stance.up&rage.lo>=action.pummel.cost\n"..
        "actions.interrupts+=/shield_bash,if=action.shield_bash.known&toggle.interrupts&target.casting&(buff.battle_stance.up|buff.defensive_stance.up)&rage.lo>=action.shield_bash.cost\n"
    for _,key in ipairs({"current","omitted","guarded"}) do
        assert.is_nil(profiles[key]:find("/pummel",1,true))
        assert.is_nil(profiles[key]:find("/shield_bash",1,true))
    end
    local function trial(profile,case)
        local character=C.character()
        character.form=case.form
        character.power.value=case.rage
        -- The released Arms fixture omits trained Shield Bash entirely (KIT);
        -- supplement its level-60 spellbook with the released class rank IDs.
        -- Keep this constant across every profile/context, including no-shield controls.
        for _,id in ipairs({72,1671,1672}) do
            character.known[#character.known+1]=id
        end
        for _,id in ipairs({72,1671,1672}) do
            local present=false
            for _,known in ipairs(character.known) do
                if known==id then present=true;break end
            end
            assert.is_true(present,"fixture rank not present before boot: "..id)
        end
        if case.shield then
            -- Released Protection weapon+shield equipment; retain Arms spells/talents.
            local equipment=C.Protection.character()
            character.items=equipment.items
            character.speed=equipment.speed
        end
        local H=headless.new({character=character,pack=C.PACK})
        assert.are.same({},H.loadErrors)
        assert.are.same({},H.Hekili.Class.loadErrors or {})
        -- State.computeKnown checks equipment before the spellbook (v1.0.0 State.lua 7436).
        -- The preboot rank assertion above independently checks training.
        assert.are.equal(case.shield==true,H.Hekili.State.action.shield_bash.known,
            "Shield Bash engine eligibility must match shield equipment")
        assert.is_true(H.Hekili.State.action.pummel.known,"level-60 Pummel training control missing")
        if profile~="shipped" then
            local lists,warnings=H.Hekili:ImportSimcAPL("Warrior_Arms","APLForever-Arms-interrupt-"..profile,profiles[profile],C.PACK)
            assert.is_table(lists.default);assert.is_table(lists.precombat)
            assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
            assert.is_falsy((warnings or ""):find("Unknown key",1,true))
            H.Hekili.DB.profile.packs[C.PACK].lists=lists
            H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
            for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
        end
        local t=H.Hekili.DB.profile.toggles
        t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
        t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
        t.defensives.value=false;t.movement.value=false
        t.interrupts.value=case.enabled;t.interrupts.separate=case.separate
        H.ctl.exists.target=true;H.ctl.inRange.target=true;H.ctl.distance.target=4
        H.ctl.power[1]=case.rage
        H.Fire("PLAYER_TARGET_CHANGED")
        H.Fire("UNIT_POWER_UPDATE","player","RAGE")
        H.Fire("SPELL_UPDATE_USABLE")
        H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
        H.Fire("UNIT_POWER_UPDATE","player","RAGE")
        if case.cast then
            H.ctl.targetCast={bar=42,channel=false}
            H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
            H.Fire(case.kickable and "UNIT_SPELLCAST_INTERRUPTIBLE" or "UNIT_SPELLCAST_NOT_INTERRUPTIBLE","target")
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
        assert.is_true(H.Hekili.Engine.Subscribe("Interrupts",function() end))
        local primary,interrupts={},{}
        local start=H.ctl.now
        for i=1,3 do
            local worked,err=headless.cycle(H,start+i*0.4)
            assert.is_true(worked,tostring(err));assert.are.same({},H.errors)
            for _,pair in ipairs({{"Primary",primary},{"Interrupts",interrupts}}) do
                local out=H.Hekili.Engine.Output[pair[1]]
                pair[2][i]=out and out.count>0 and out.recs[1].actionName or "NO_ACTION"
            end
            H.Hekili.State.reset("Primary",true)
            local S=H.Hekili.State
            assert.are.equal(case.cast,S.debuff.casting.up,"target cast observation not exercised")
            if case.cast and not case.kickable then assert.are.equal(1,S.debuff.casting.v2,"uninterruptible event not observed") end
            assert.are.equal(case.form==3,S.buff.berserker_stance.up,"stance control failed")
            if case.rage==0 then assert.is_true(S.rage.lo< S.action.pummel.cost,"low Rage control failed") end
        end
        local function contains(a,key) for _,v in ipairs(a) do if v==key then return true end end return false end
        local function has(a) return contains(a,"pummel") or contains(a,"shield_bash") end
        print("ARMS_INTERRUPT_V100",profile,case.name,table.concat(primary,","),table.concat(interrupts,","))
        return {primary=primary,interrupts=interrupts,any=has(primary) or has(interrupts),contains=contains}
    end
    describe("Arms exact v1.0.0 interrupt recommendation coverage",function()
        for _,case in ipairs({
            {name="pummel separate",form=3,rage=60,cast=true,kickable=true,enabled=true,separate=true,expected="pummel"},
            {name="pummel inline",form=3,rage=60,cast=true,kickable=true,enabled=true,separate=false,expected="pummel"},
            {name="shield bash separate",form=1,shield=true,rage=60,cast=true,kickable=true,enabled=true,separate=true,expected="shield_bash"},
            {name="toggle OFF",form=3,rage=60,cast=true,kickable=true,enabled=false,separate=true},
            {name="uninterruptible",form=3,rage=60,cast=true,kickable=false,enabled=true,separate=true},
            {name="no cast",form=3,rage=60,cast=false,kickable=false,enabled=true,separate=true},
            {name="insufficient Rage",form=3,rage=0,cast=true,kickable=true,enabled=true,separate=true},
            {name="battle two hand",form=1,rage=60,cast=true,kickable=true,enabled=true,separate=true},
        }) do
            it(case.name,function()
                local shipped=trial("shipped",case)
                for _,p in ipairs({"current","omitted","guarded"}) do
                    assert.is_false(trial(p,case).any,"unexpected interrupt from existing profile")
                end
                local revised=trial("proposed",case)
                if case.expected then
                    local key=case.separate and "interrupts" or "primary"
                    assert.is_true(shipped.contains(shipped[key],case.expected),"shipped positive opportunity missing")
                    assert.is_true(revised.contains(revised[key],case.expected),"proposed positive opportunity missing")
                    if case.separate then
                        assert.is_false(revised.contains(revised.primary,case.expected),"separate action leaked into Primary")
                    end
                else
                    assert.is_false(revised.any,"unsafe interrupt recommendation")
                end
            end)
        end
    end)
end
