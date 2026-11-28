-- Portfolio Fury v0.12.1: exact shipped/current/v1.2/v1.3 and bounded test-only +1/+2 Whirlwind margins.
-- No APL changes, no damage superiority claim.
local loop=require("Game.harness.loop")
local gate=require("Forever.helpers.fury_gate")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local paths={
  current="roles/Warrior/Current/APL_Warrior_Fury_DPS_v1.0_Draft.txt",
  candidate="roles/Warrior/Candidates/APL_Warrior_Fury_v1.2_Draft.txt",
  revised="roles/Warrior/Candidates/APL_Warrior_Fury_v1.3_Draft.txt"
}
local data={}
for name,path in pairs(paths) do
  local f=assert(io.open(root.."/"..path,"rb"))
  data[name]=assert(f:read("*a"))
  f:close()
end
for _,margin in ipairs({1,2}) do
  local changed,n=data.revised:gsub("rage%.lo>=action%.whirlwind%.cost%+5","rage.lo>=action.whirlwind.cost+"..margin)
  assert.are.equal(2,n,"unexpected Whirlwind margin match count")
  data["margin"..margin]=changed
end
assert.is_truthy(data.candidate:find("rage.lo>=action.bloodthirst.cost+5",1,true))
assert.is_nil(data.current:find("toggle.movement",1,true),
  "selected protected Current unexpectedly added Movement guard")
assert.is_truthy(data.candidate:find("toggle.movement",1,true))
assert.is_truthy(data.revised:find("actions.aoe=whirlwind,if=rage.lo>=action.whirlwind.cost+5",1,true))
assert.is_truthy(data.revised:find("actions.single_target+=/whirlwind,if=rage.lo>=action.whirlwind.cost+5",1,true))
local offensive={bloodthirst=true,whirlwind=true,overpower=true,slam=true,
  heroic_strike=true,cleave=true,execute=true,thunder_clap=true,rend=true,
  sunder_armor=true,spearing_strike=true,victory_rush=true}
local majors={blood_fury=true,berserking=true,eureka=true,elunes_light=true,
  recklessness=true,death_wish=true,sweeping_strikes=true}
local function one(profile,level,seed,startRage,attackers,duration)
  local base=gate.content(level)
  assert.are.equal("Fury (wowsims.com)",base.PACK,
    "must load actual Fury shipped pack, never inherited Arms")
  local W=setmetatable({power=startRage,attackers=attackers,mobHealth=1000000000},
    {__index=base.WORLD})
  local C=setmetatable({WORLD=W},{__index=base})
  local L=loop.new(C);local H=L.us
  assert.are.same({},H.loadErrors)
  assert.are.same({},H.Hekili.Class.loadErrors or {})
  if profile~="shipped" then
    local lists,warnings=H.Hekili:ImportSimcAPL(
      "Warrior_Fury","APLForever-Fury-v0121-"..profile,data[profile],C.PACK)
    assert.is_table(lists)
    for _,name in ipairs({"precombat","default","interrupts","engage",
      "defensives","reactive_stances","stance_recovery","upkeep",
      "minor_cooldowns","major_cooldowns","pack_mitigation",
      "aoe","single_target","boss_armor","rage_dumps","final_fallback"}) do
      assert.is_table(lists[name],name.." absent in complete "..profile)
    end
    assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
    assert.is_falsy((warnings or ""):find("Unknown key",1,true))
    H.Hekili.DB.profile.packs[C.PACK].lists=lists
    H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
    for name in pairs(lists) do
      assert.is_true(H.Hekili:IsListActive(C.PACK,name),
        "inactive "..name.." in "..profile)
    end
    assert.are.same({},H.errors)
  end
  local toggles=H.Hekili.DB.profile.toggles
  toggles.cooldowns.value=false;toggles.cooldowns.override=false;toggles.cooldowns.infusion=false
  toggles.minor_cooldowns.value=false;toggles.minor_cooldowns.override=false
  toggles.defensives.value=false
  toggles.interrupts.value=false
  if toggles.movement then toggles.movement.value=false end
  local acceptedEvents,failedEvents={},{}
  local minWW,nearWW,nearBT,wwCost,btCost=math.huge,0,0,0,0
  local installed=false
  local rr=loop.run(L,seed,{
    duration=duration,
    on=function(run)
      if installed then return end
      local previous=run.W.press
      run.W.press=function(player,key,p)
        local t=run.W.t
        local rage=player.power
        local castRemainder=(player.castUntil or 0)-t
        local ok,why=previous(player,key,p)
        if player==run.us and t>=loop.PULL and type(key)=="string" then
          if ok then
            acceptedEvents[#acceptedEvents+1]={t=t,key=key,rage=rage}
            if key=="whirlwind" then
              local cost=assert(p.cost);minWW=math.min(minWW,rage-cost);wwCost=wwCost+cost
              if rage-cost<5 then nearWW=nearWW+1 end
            elseif key=="bloodthirst" then
              local cost=assert(p.cost);btCost=btCost+cost
              if rage-cost<5 then nearBT=nearBT+1 end
            end
          else
            failedEvents[#failedEvents+1]={t=t,key=key,rage=rage,
              reason=why,castRemainder=castRemainder}
          end
        end
        return ok,why
      end
      installed=true
    end
  },{{H=H}})
  assert.are.equal(0,rr.errors)
  assert.are.equal(0,rr.raises)
  assert.is_true(math.abs(rr.us.power0-startRage)<1e-6,"starting Rage not matched")
  local refused,cost=0,0
  for why,n in pairs(rr.refused or {}) do
    refused=refused+n
    if why=="cost" then cost=cost+n end
  end
  for _,e in ipairs(failedEvents) do
    print(("FURY_REFUSED profile=%s level=%d seed=%d rage0=%d attackers=%d t=%.17g key=%s trueRage=%.5f reason=%s castRemainder=%.17g"):format(
      profile,level,seed,startRage,attackers,e.t,e.key,e.rage,
      tostring(e.reason),e.castRemainder))
  end
  assert.are.equal(refused,#failedEvents,"raw refusal trace mismatch")
  local counted=rr.pressedBy or {}
  local blood=counted.bloodthirst or 0
  local offence,major,charge=0,0,0
  for name in pairs(offensive) do offence=offence+(counted[name] or 0) end
  for name in pairs(majors) do major=major+(counted[name] or 0) end
  charge=(counted.charge or 0)+(counted.intercept or 0)
  local followOn=0
  local seenUpkeep=false
  for _,e in ipairs(acceptedEvents) do
    if e.key=="battle_shout" or e.key=="berserker_stance" then
      seenUpkeep=true
    elseif seenUpkeep and offensive[e.key] then
      followOn=followOn+1
    end
  end
  local traceFirst={}
  for i=1,math.min(12,#acceptedEvents) do
    local e=acceptedEvents[i]
    traceFirst[#traceFirst+1]=e.key
  end
  print(("FURY_V011 profile=%s level=%d seed=%d startRage=%d attackers=%d accepted=%d offensive=%d bloodthirst=%d rawRefused=%d costRefused=%d majors=%d movement=%d observedPostUpkeep=%d first=%s"):format(
    profile,level,seed,startRage,attackers,rr.presses,offence,blood,
    refused,cost,major,charge,followOn,table.concat(traceFirst,",")))
  print("FURY_PORTFOLIO",profile,level,seed,startRage,attackers,rr.presses,offence,blood,counted.whirlwind or 0,refused,cost,major,charge,followOn,rr.us.power, minWW==math.huge and -1 or minWW,nearWW,nearBT,wwCost,btCost)
  return {accepted=rr.presses,offensive=offence,blood=blood,ww=counted.whirlwind or 0,
    refused=refused,cost=cost,majors=major,movement=charge,
    followOn=followOn,failed=failedEvents}
end
describe("Fury v0.12.1 independent reserve hypothesis and complete fallback",function()
  local exposure={margin1=0,margin2=0,revised=0,candidate=0}
  local offence={margin1=0,margin2=0,revised=0,candidate=0}
  local ww={margin1=0,margin2=0,revised=0,candidate=0}
  for _,seed in ipairs({30417,30437,30461}) do
    for _,scenario in ipairs({
      {60,25,2,80},
      {60,90,1,70},
      {60,0,1,95},
      {24,25,1,55},
    }) do
      local level,rage,attackers,duration=unpack(scenario)
      it(("level %d rage %d attackers %d seed %d"):format(level,rage,attackers,seed),function()
        local results={}
        for _,profile in ipairs({"shipped","current","candidate","revised","margin1","margin2"}) do
          results[profile]=one(profile,level,seed,rage,attackers,duration)
        end
        local cur,new=results.current,results.revised
        assert.is_true(cur.accepted>=3 and new.accepted>=3,"whole profile progression failed")
        assert.is_true(new.offensive>=2)
        assert.are.equal(0,new.refused,"v1.3 current-release regression: diagnose")
        assert.are.equal(0,new.majors);assert.are.equal(0,new.movement)
        if level==60 then assert.is_true(new.blood>=1,"no trained Bloodthirst") else
          assert.are.equal(0,new.blood);assert.are.equal(0,new.ww)
        end
        for _,profile in ipairs({"candidate","revised","margin1","margin2"}) do
          local r=results[profile]
          exposure[profile]=exposure[profile]+r.refused
          offence[profile]=offence[profile]+r.offensive
          ww[profile]=ww[profile]+r.ww
          assert.are.equal(0,r.majors);assert.are.equal(0,r.movement)
          if level<60 then assert.are.equal(0,r.blood);assert.are.equal(0,r.ww) end
        end
        -- A rejected test-only margin is evidence, not a waiver: no promotion by this test.
        -- Historical v1.2 negative need not reproduce on this release.
      end)
    end
  end
  it("reports independent margin safety and cast counts without an optimisation claim",function()
    for _,p in ipairs({"candidate","revised","margin1","margin2"}) do
      print("FURY_MARGIN_SUMMARY",p,exposure[p],offence[p],ww[p])
    end
  end)
end)
