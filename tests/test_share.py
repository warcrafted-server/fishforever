#!/usr/bin/env python3
"""Lo que se pesca, el enlace para compartirlo y el aviso. Necesita lupa. Uso: python tests/test_share.py"""
import base64
import re
import zlib
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parents[1]
FILES = """Locales/enUS.lua Locales/esES.lua Core/Init.lua Core/Slash.lua Data/Defaults.lua Core/SavedVars.lua
    Modules/Recorder.lua Modules/ZoneStats.lua Modules/Share.lua UI/ShareWindow.lua""".split()

lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding="utf8")
lua.execute(r"""
    NOW,CLOCK,CHAT,LOOT,GUID,AT,SKILL,SECRET=1e9,100,{},{},nil,{0.5,0.5},100,{}
    ns,SlashCmdList,GameTooltip,UISpecialFrames={},{},{},{}
    ERR_FISH_ESCAPED="escapó"
    local REAL={ButtonFrameTemplate=1,InputBoxTemplate=1,UICheckButtonTemplate=1,UIPanelButtonTemplate=1}
    local M={__index=function(_,k) if type(k)=="string" and k:match("^%u%l") then return function() end end end}
    function CreateFrame(_,_,_,template)
        assert(not template or REAL[template],template)
        local f=setmetatable({scripts={},shown=true},M)
        f.SetScript=function(s,n,h) s.scripts[n]=h end f.SetText=function(s,t) s.text=t end
        f.Show=function(s) s.shown=true end f.Hide=function(s) s.shown=false end f.SetShown=function(s,v) s.shown=v and true or false end
        f.IsShown=function(s) return s.shown end f.SetChecked=function(s,v) s.checked=v and true or false end f.GetChecked=function(s) return s.checked end
        f.CreateFontString=function() return CreateFrame() end f.Inset=template=="ButtonFrameTemplate" and CreateFrame() or nil
        return f
    end
    DEFAULT_CHAT_FRAME={AddMessage=function(_,m) CHAT[#CHAT+1]=m end} UIParent=CreateFrame()
    strlower,strtrim=string.lower,function(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
    strsplit=function(_,s) local a,b=s:match("^(%S*)%s*(.*)$") return a,b end
    GetLocale=function() return "esES" end time=function() return NOW end GetTime=function() return CLOCK end
    issecretvalue=function(v) return SECRET[v] or false end
    C_Map={GetBestMapForUnit=function() return 1432 end,GetPlayerMapPosition=function() return AT[1] and {GetXY=function() return AT[1],AT[2] end} end,GetMapInfo=function(i) return {name="Z"..i} end}
    IsFishingLoot=function() return true end GetNumLootItems=function() return #LOOT end LootSlotHasItem=function() return true end LootSlot=function() end
    GetLootSlotLink=function(i) return "|Hitem:"..LOOT[i][1]..":0|h" end GetLootSlotInfo=function(i) return 1,"n",LOOT[i][2],nil,1 end
    GetLootSourceInfo=function() return GUID end
    GetBuildInfo=function() return "1.60.1","70009" end C_AddOns={GetAddOnMetadata=function() return VERSION end,IsAddOnLoaded=function() return false end} VERSION="0.14.0"
    C_Timer={After=function(_,f) f() end} Enum={CompressionMethod={Deflate=0}} C_EncodingUtil={}
    UnitName=function() return "Th\195\182rn" end NAME="!5468c3b6726e"
    IsResting=function() return REST end InCombatLockdown=function() return FIGHT end IsInInstance=function() return false end
    IsControlKeyDown=function() return true end IsMetaKeyDown=function() return false end
    function event(name,...) DISPATCH.scripts.OnEvent(DISPATCH,name,...) end
    -- Un jugador que viene de la 0.13.0: sabe qué pescó en cada zona y dónde lanzó, pero no qué salió en cada sitio.
    FishForeverDB={schemaVersion=1,installId="0123456789ab",consent={noticeSeen=1},finds={pools={},zones={},
        catches={[1432]={[6291]={total=30,shared=0},[6303]={total=4,shared=3}},[1429]={[6291]={total=7,shared=0}}},
        spots={["1432:100:200"]={mapID=1432,x=100,y=200,catches=20},["1432:105:200"]={mapID=1432,x=105,y=200,catches=5},["1429:900:800"]={mapID=1429,x=900,y=800,catches=6}}}}
""")


def comprimir(texto, _):
    z = zlib.compressobj(9, zlib.DEFLATED, -15)
    return (z.compress(texto.encode("latin-1")) + z.flush()).decode("latin-1")


def abrir(codigo):
    """Lo que hará la web: el texto original de un enlace, por partes."""
    assert re.fullmatch(r"fishforever\.1z\.[\w-]+", codigo), codigo[:80]
    datos = codigo.split(".", 2)[2]
    texto = zlib.decompress(base64.urlsafe_b64decode(datos + "=" * (-len(datos) % 4)), -15).decode("latin-1")
    version, build, install, batch, *lineas = texto.split("~")
    assert build == "70009" and re.fullmatch(r"[0-9a-f]{8}", install) and re.fullmatch(r"[\w.-]{1,20}", version), texto
    for linea in lineas:
        assert re.fullmatch(r"c\.\d+\.\d+\.\d+\.\d*\.\d+\.\d+|s\.\d+\.\d+\.\d+\.\d+|z(\.\d+){6}", linea), linea
    return int(batch), sorted(lineas)


lua.globals().C_EncodingUtil.CompressString = comprimir
lua.globals().C_EncodingUtil.EncodeBase64 = lambda s: base64.b64encode(s.encode("latin-1")).decode()
load = lua.eval("function(src,name) local f=assert(loadstring(src,name)) f('FishForever',ns) if name=='@Core/Init.lua' then ns.modules={} end end")
for name in FILES:
    if name == "Core/Init.lua":
        lua.execute("local plain=CreateFrame CreateFrame=function(...) CreateFrame=plain DISPATCH=plain(...) return DISPATCH end")
    load((ROOT / name).read_text(encoding="utf-8-sig"), "@" + name)
lua.execute("""
    ns.modules.Advisor={GetSkill=function() return SKILL end} ns.modules.Lure={GetEnchantID=function() return 263 end}
    ns.modules.FishingMode={IsActive=function() return ACTIVE end}
    S,W=ns.modules.Share,ns.UI.ShareWindow
    event("ADDON_LOADED","FishForever") event("PLAYER_LOGIN")
    function fish(id,n) LOOT={{id,n}} event("UNIT_SPELLCAST_CHANNEL_START","player",nil,7620) event("UNIT_SPELLCAST_CHANNEL_STOP","player") event("LOOT_READY") event("LOOT_OPENED") event("LOOT_CLOSED") end
    assert(S:Count()==41 and #FishForeverDB.finds.places==2,"lo de antes")
    -- Agua libre, un banco y un sitio que el juego no dice. Dos lances al lado son el mismo sitio.
    GUID="GameObject-0-57758-0-2423732-35591-6075C9A82E" fish(6291,1) AT={0.505,0.5} fish(6291,2)
    GUID="GameObject-0-57758-0-2423732-180662-6075C9A82E" fish(21071,1)
    AT={} fish(6291,1) AT={0.5,0.5}
    event("UI_INFO_MESSAGE",1,"escapó")
    W:Link() CODE=W.code assert(W.frame.box.text==W.frame.link and W.frame.link=="https://campfire.techmarc.es/#"..CODE..NAME)
    assert(W.frame.text.text:find("46",1,true) and not W.frame.never.shown)
    -- Lo que se pesca con el enlace ya hecho queda para el siguiente.
    fish(21071,1) W:Copied() assert(S:Count()==1 and W.frame.yes.shown and W.frame.yes.text=="Siguiente")
    W:Copied() W:Link() CODE2=W.code W:Copied() assert(S:Count()==0 and #FishForeverDB.finds.places==0 and not W.frame.yes.shown)
    W:Link() assert(W.frame.link:find(CODE2,1,true) and W.frame.text.text:find("nada nuevo"))
""")
tanda, lineas = abrir(str(lua.globals().CODE))
assert tanda == 1 and lineas == sorted("""s.1432.100.200.25 s.1429.900.800.6 c.1432.0.0..6291.31 c.1432.0.0..6303.4 c.1429.0.0..6291.7
    c.1432.500.500.0.6291.3 c.1432.505.500.180662.21071.1 z.1432.100.263.4.4.1""".split()), lineas
tanda, lineas = abrir(str(lua.globals().CODE2))
assert tanda == 2 and lineas == ["c.1432.505.500.180662.21071.1", "z.1432.100.263.1.1.0"], lineas
print("ok  apuntar y compartir")

# Lo que salió de verdad en Páramos de Poniente: el juego dice siempre que viene del corcho.
lua.execute("""
    GUID="GameObject-0-57758-0-2423732-35591-6075C9A82E"
    local function places() local t={} for _,s in ipairs(FishForeverDB.finds.places) do for id,n in pairs(s.items) do t[#t+1]=s.x.."."..tostring(s.object).."."..id.."."..n end end table.sort(t) return table.concat(t," ") end
    local function clean() for _,s in ipairs(FishForeverDB.finds.places) do s.items={} end FishForeverDB.finds.places={} end
    clean() AT={0.549,0.095}
    for _,id in ipairs{6361,6361,6358,6358,6358,6358,6358,6303,6303,6361,6303,6361,6303,6303} do fish(id,1) end
    assert(places()=="549.0.6303.5 549.0.6361.4 549.1.6358.5",places())
    -- Dos seguidos no bastan, y si el jugador se mueve la cuenta empieza de cero.
    clean() fish(6358,1) fish(6358,1) AT={0.7,0.2} fish(6358,1) fish(6361,1) assert(places()=="549.0.6358.2 700.0.6358.1 700.0.6361.1",places())
    for i=1,5 do W:Link() W:Copied() end clean() assert(S:Count()==0)
""")
print("ok  banco o agua libre")

lua.execute("""
    -- El aviso: descansando, sin pescar ni pelear, con bastantes peces y nunca antes de tiempo.
    FishForeverDB.share.asked=0 W.frame:Hide() for i=1,49 do fish(6291,1) end REST=true NOW=NOW+10 assert(not W:Due())
    fish(6291,1) assert(not W:Due(),"recién instalado") NOW=NOW+86400 assert(W:Due())
    for _,k in ipairs{"FIGHT","ACTIVE"} do _G[k]=true assert(not W:Due(),k) _G[k]=false end
    REST=false assert(not W:Due()) REST=true FishForeverDB.settings.share.notice=false assert(not W:Due()) FishForeverDB.settings.share.notice=true
    event("UNIT_SPELLCAST_CHANNEL_START","player",nil,7620) assert(not W:Due()) event("UNIT_SPELLCAST_CHANNEL_STOP","player")
    event("PLAYER_UPDATE_RESTING") assert(W.frame.shown and W.frame.text.text:find("50",1,true) and W.frame.yes.shown and W.frame.never.shown)
    event("PLAYER_REGEN_DISABLED") assert(not W.frame.shown)
    NOW=NOW+5*86400 assert(not W:Due(),"otro addon ya ha preguntado") CampfireAsked=nil assert(W:Due())
    -- Muchos sitios: van por tandas y no se pierde ninguno.
    for i=0,1299 do AT={(i%40)*0.025,math.floor(i/40)*0.03} fish(6000+i%7,1) end
    local all=S:Count() local seen=0 for _=1,3 do W:Link() local _,n=S:Build() seen=seen+n LONG=LONG or W.code W:Copied() end
    assert(seen==all and S:Count()==0,seen.."/"..all)
    -- Sin compresión, el texto tal cual; y una versión sin número no rompe el enlace.
    fish(6291,1) C_EncodingUtil.CompressString=nil VERSION="@project-version@" assert(S:Build():find("^fishforever%.1%.project%-version~70009~"))
    SlashCmdList.FISHFOREVER("share")
""")
assert len(str(lua.globals().LONG)) < 40000
print(f"ok  aviso y tandas ({len(str(lua.globals().LONG))} caracteres el enlace más largo)")
