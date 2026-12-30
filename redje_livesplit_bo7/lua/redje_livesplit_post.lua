-- Livesplit BO7 by Redouan B: everything you see. The script ( scripts\redje_livesplit.gsc ) keeps the time and the
-- records and hands them over in dvars; this file draws them and gives choices back.
-- The full source code is included, so you can check everything yourself.
-- The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
--   1 helpers   2 beats and keys   3 timer panel   4 texts on screen   5 pause menu rows   6 Confirm Loadout   7 start
-- Titles and own split names are in one small file per map: livesplit_split_<map>_post.lua

-- ------------------------------------------------------------------ 1 helpers
-- The game knows many names only by their hash. CLUA of Kronos makes those.
local kronos = rawget( _G, "CLUA" )
local VERSION = "2.1"      -- the same as in mod.json
local function hasher( global_name, name )
	local f = rawget( _G, global_name ) or rawget( _G, name )
	if f == nil and type( kronos ) == "table" then
		f = kronos[ name ]
	end
	if type( f ) ~= "function" then
		return nil
	end
	-- the same hashes are needed every frame
	return setmetatable( {}, { __index = function( known, text )
		local h = f( text )
		rawset( known, text, h )
		return h
	end } )
end
local HASH, HASH_DVAR = hasher( "xhash", "PushXHash" ), hasher( "xhashdvar", "PushXHashDvar" )
if not HASH or not HASH_DVAR then
	return
end

-- When the game loads this file again the old one has to let go of the screen
local before = rawget( _G, "LivesplitBO7" )
if before then
	before.on = false
	for _, stop in ipairs( before.stops ) do
		pcall( stop )
	end
end
local MOD = { on = true, stops = {} }
rawset( _G, "LivesplitBO7", MOD )

-- Something of the game, by name or by hash. Asking for a name it does not have can be an error, so it is asked safely
local function look( t, k )
	return t[ k ]
end
local function field( t, name )
	for turn = 1, t ~= nil and 2 or 0 do
		local there, v = pcall( look, t, turn == 1 and name or HASH[ name ] )
		if there and v ~= nil then
			return v
		end
	end
	return nil
end

-- use( table, "Function", ... ) and tell( element, "Method", ... ). What does not exist is skipped
local function with( f, ... )
	if type( f ) ~= "function" then
		return nil
	end
	return f( ... )
end
local function use( t, name, ... )
	return with( field( t, name ), ... )
end
local function tell( el, name, ... )
	return with( field( el, name ), el, ... )
end
-- the same, for elements of the game itself: those can disappear while we look at them
local function ask( ... )
	local fine, answer = pcall( tell, ... )
	return fine and answer or nil
end
-- the elements in an element of the game, from top to bottom
local function inside( el )
	local list, child = {}, ask( el, "getFirstChild" )
	while child do
		list[ #list + 1 ], child = child, ask( child, "getNextSibling" )
	end
	return list
end

local function part( name )
	return rawget( _G, name )
end
local function put_field( el, name, v )
	el[ name ] = v
end
local function ask_kronos( name )
	local fine, answer = pcall( use, kronos, name )
	return fine and answer or nil
end
local function dvar( name )
	local v = use( part( "Dvar" ), "GetDvarString", HASH_DVAR[ name ] )
	return v ~= nil and tostring( v ) or nil
end
-- a number of the game itself, read the way its own options menu does
local function dvar_number( name )
	local dvars, kinds, id = part( "Dvar" ), part( "DvarTypeTable" ), HASH_DVAR[ name ]
	if use( dvars, "DvarExists", id ) ~= true then
		return nil
	end
	local kind = use( dvars, "GetDvarType", id )
	if kind == nil then
		return nil
	end
	if kind == field( kinds, "DvarFloat" ) then
		return tonumber( use( dvars, "GetDvarFloat", id ) )
	end
	return kind == field( kinds, "DvarInt" ) and tonumber( use( dvars, "GetDvarInt", id ) ) or nil
end
-- only works for dvars the script has made
local function dvar_put( name, value )
	use( part( "Dvar" ), "SetDvarString", HASH_DVAR[ name ], value )
end
local function in_match()
	return use( part( "Engine" ), "InFrontend" ) == false
end
local function menu_open( name )
	return use( field( part( "LUI" ), "FlowManager" ), "IsInStack", HASH[ name ] ) == true
end

-- A line for the console of the game. The two engines in this game want their values in a different order
local function console( command )
	local engine = part( "Engine" )
	for _, name in ipairs( { "Exec", "ExecNow" } ) do
		local f = field( engine, name )
		if type( f ) == "function" and ( pcall( f, command ) or pcall( f, 0, command ) ) then
			return true
		end
	end
	return false
end

-- The top of the screen of the first player: everything of ours hangs under it, so no menu can cut it off
local function screen()
	local el = use( field( part( "LUI" ), "UIRoot" ), "GetRootForControllerIndex", 0 )
	if type( field( el, "addElement" ) ) ~= "function" then
		return nil
	end
	local up, steps = tell( el, "getParent" ), 0
	while up and up ~= el and steps < 16 do
		el, steps = up, steps + 1
		up = tell( el, "getParent" )
	end
	return el
end

-- ---- making things. Nothing of ours may catch the mouse
local function make( kind )
	local new = field( field( part( "LUI" ), kind ), "new" )
	if type( new ) ~= "function" then
		error( "no " .. kind, 0 )
	end
	return new()
end
local function mouse_through( el )
	tell( el, "SetHandleMouse", false )
	tell( el, "setFocusable", false )
end
local function hang( el, parent )
	mouse_through( el )
	tell( parent, "addElement", el )
	return el
end
-- from the top left corner of the parent
local function at( el, x, y, w, h )
	tell( el, "SetAnchorsAndPosition", 0, 1, 0, 1, x, x + w, y, y + h )
end
local function colored( el, rgb, alpha )
	tell( el, "SetRGB", rgb )
	if alpha then
		tell( el, "SetAlpha", alpha )
	end
	return el
end
-- the first font of these that the game has
local function font_of( ... )
	local fonts = part( "FONT_HANDLE" )
	for i = 1, select( "#", ... ) do
		local font = field( fonts, ( select( i, ... ) ) )
		if font then
			return font
		end
	end
end
-- sizes are in points, the screen counts in pixels
local function write_with( el, font, size )
	if font then
		tell( el, "SetFont", font )
	end
	tell( el, "SetFontSize", size * ( tonumber( part( "_PT" ) ) or 1 ) )
	tell( el, "SetAlignment", 0 )
	return el
end
local function piece( kind, parent, rgb, ... )
	local el = colored( make( kind ), rgb )
	at( el, ... )
	return hang( el, parent )
end
local function box( parent, x, y, w, h, rgb, alpha )
	return colored( piece( "UIImage", parent, rgb, x, y, w, h ), rgb, alpha )
end
-- texts outside the timer panel: thin letters, or bold ones for what has to stand out
local function words( parent, x, y, w, h, size, rgb, bold )
	local font = bold and font_of( "PrimaryBold" ) or font_of( "TertiaryMedium", "SecondaryRegular", "PrimaryBold", "PrimaryRegular" )
	return write_with( piece( "UIStyledText", parent, rgb, x, y, w, h ), font, size )
end
-- a holder on the screen: priority decides what is on top
local function holder( parent, priority, l, r, t, b, x1, x2, y1, y2 )
	local el = make( "UIElement" )
	tell( el, "setPriority", priority )
	hang( el, parent )
	tell( el, "SetAnchorsAndPosition", l, r, t, b, x1, x2, y1, y2 )
	return el
end
local function gone( el )
	if el then
		pcall( tell, el, "closeTree" )
	end
end

-- ------------------------------------------------------------------ 2 beats and keys
-- A beat is a hidden element that waits 16 ms, does its step and waits again. The game throws it away together with the
-- screen ( new map ), so every key press looks whether it is still there.
-- menu_too = also in the main menu. The panel stops there: a beat that keeps going can hang the way back to the menu.
local function beat_new( step, failed, menu_too )
	local beat = {}
	local function stop()
		gone( beat.el )
		beat.el = nil
	end
	local function again( el )
		local wait = tell( el, "Wait", 16 )
		if not wait then
			beat.el = nil
			return
		end
		wait.onComplete = function()
			if not MOD.on or beat.el ~= el then
				return
			end
			if not pcall( step ) then
				failed()
			end
			if menu_too or in_match() then
				pcall( again, el )
			else
				stop()
			end
		end
	end
	function beat.check()
		if not MOD.on then
			return
		end
		if not menu_too and not in_match() then
			stop()
			return
		end
		local ok, root = pcall( use, part( "LUI" ), "GetRoot" )
		if not ok or not root then
			root = field( part( "LUI" ), "primaryRoot" )
		end
		if not root or ( beat.el and ask( beat.el, "getParent" ) == root ) then
			return
		end
		stop()
		pcall( function()
			beat.el = hang( make( "UIElement" ), root )
			again( beat.el )
		end )
	end
	return beat
end

-- F8 restarts the map, the same as START SPEEDRUN. It is the only key of the mod. Every key press also looks whether a beat
-- still runs, and then goes on to the game
local RESTART_KEY = { f8 = true, [ tostring( HASH[ "f8" ] ):lower() ] = true }
local beats, restart = {}, false
local function keys_listen()
	local ui = field( part( "LUI" ), "UIRoot" )
	local original = field( ui, "QueueInput" )
	if type( original ) ~= "function" or original == MOD.keys then
		return
	end
	MOD.keys = function( ... )
		if MOD.on then
			for _, beat in ipairs( beats ) do
				pcall( beat.check )
			end
			local _, _, _, down, button, _, _, _, _, _, key = ...
			if down == true and ( RESTART_KEY[ tostring( button ):lower() ] or RESTART_KEY[ tostring( key ):lower() ] ) then
				restart = true
			end
		end
		return original( ... )
	end
	ui.QueueInput = MOD.keys
	ui[ HASH[ "QueueInput" ] ] = MOD.keys
end

-- ------------------------------------------------------------------ 3 timer panel
local panel = {}
do
local SCALE=1.0
local BOLD=true
local MARGIN_X=30
local MARGIN_Y=173
local W=320
local MIN_H=300
local FS=1.06
local TEXT_EDGE="shadow"
local EDGE_PX=1.2
local VIS=6
local CHARW=0.57

local FONT_TEXT=""
local FONT_TITLE=""
local FONT_TIMER=""

local DEFAULT_TITLE="SPEEDRUN"


local ROWH=26
local GREEN,LGREEN,LRED,RED=0x00cc36,0x52cc73,0xfc7064,0xff1700
local CURRENT,PBBLUE,DIM,WHITE,IDLE=0x3373f4,0x16a6ff,0x9a9ea6,0xffffff,0xacacac
local GOLD=0xd8af1f
local GOLD_WHEN_BEHIND=false
local LIVE_WINDOW=30000
local LIVE_FROM=0xffffff
local GRAD_TOP,GRAD_BOT=0x3373f4,0x153574
local HL_BORDER=false
local BORDER_W=0.6
local GRAD_STRIPS=8
local SUB_MAX=0
local SUB_RGB=0xbfc6d0
local HL_ALPHA=0.9
local GLOSS_ALPHA=0
local GLOSS_H=0.3
local ACCENT=0x8cc4ff
local ACCENT_ALPHA=0
local RAINBOW_SPEED=3      -- graden kleurverschuiving per tick (hoger = sneller)
local GOLD_FLASH_TICKS=150
local GOLD_FLASH_ALPHA=0.55
local LAST_CHANCE_MS=25000
local ORANGE=0xff9a1f
local GAME_AHEAD=100

local P={ticks=0,cache={},raw={}}

local function readOffsets()
    local x=tonumber(dvar("zm_srx") or "")
    local y=tonumber(dvar("zm_sry") or "")
    if not x or not (math.abs(x)<math.huge) then x=MARGIN_X end
    if not y or not (math.abs(y)<math.huge) then y=MARGIN_Y end
    return x,y
end
local EDGE_OFFSETS={}
if TEXT_EDGE=="outline" then
    EDGE_OFFSETS={{-EDGE_PX,-EDGE_PX},{EDGE_PX,-EDGE_PX},{-EDGE_PX,EDGE_PX},{EDGE_PX,EDGE_PX}}
elseif TEXT_EDGE=="shadow" then
    EDGE_OFFSETS={{EDGE_PX*1.4,EDGE_PX*1.4}}
end
local function place(node,x,y,w,h)
    tell(node,"SetAnchorsAndPosition",0,1,0,1,x*SCALE,(x+w)*SCALE,y*SCALE,(y+h)*SCALE)
    local copies=P.edge and P.edge[node]
    if copies then
        for i,c in ipairs(copies) do
            local o=EDGE_OFFSETS[i]
            tell(c,"SetAnchorsAndPosition",0,1,0,1,(x+o[1])*SCALE,(x+w+o[1])*SCALE,(y+o[2])*SCALE,(y+h+o[2])*SCALE)
        end
    end
end
local function plainLabel(parent,x,y,w,h,size,rgb,bold)
    local font=FONT_TEXT~="" and font_of(FONT_TEXT) or (bold or BOLD) and font_of("PrimaryBold") or font_of("TertiaryMedium","SecondaryRegular","PrimaryBold","PrimaryRegular")
    local el=make("UIStyledText")
    place(el,x,y,w,h)
    return hang(colored(write_with(el,font,size*FS*SCALE),rgb),parent)
end
local function label(parent,x,y,w,h,size,rgb,bold)
    local copies
    if #EDGE_OFFSETS>0 then
        copies={}
        for i,o in ipairs(EDGE_OFFSETS) do
            copies[i]=plainLabel(parent,x+o[1],y+o[2],w,h,size,0x000000,bold)
        end
    end
    local element=plainLabel(parent,x,y,w,h,size,rgb,bold)
    if copies then
        if not P.edge then P.edge={} end
        P.edge[element]=copies
    end
    return element
end

local function rectangle(parent,x,y,w,h,rgb,alpha)
    local el=make("UIImage")
    place(el,x,y,w,h)
    return hang(colored(el,rgb,alpha),parent)
end

local function mapConfig(name)
    local all=rawget(_G,"LIVESPLIT_BO7_MAPS")
    if type(all)=="table" and name and name~="" then return all[name] end
end

local function parts(ms)
    ms=math.max(0,math.floor(ms))
    local cs=math.floor(ms/10)
    local s=math.floor(cs/100)
    local h=math.floor(s/3600)
    local m=math.floor((s%3600)/60)
    local main
    if h>0 then main=string.format("%d:%02d:%02d",h,m,s%60) else main=string.format("%d:%02d",m,s%60) end
    return main,string.format(".%02d",cs%100)
end
-- 710785 ms -> 11:50
local function fmtSec(ms)
    local s=math.floor(math.max(0,ms)/1000)
    return string.format("%d:%02d",math.floor(s/60),s%60)
end
-- 348400 ms -> 5:48.4
local function fmtTenth(ms)
    local t=math.floor(math.max(0,ms)/100)
    return string.format("%d:%02d.%d",math.floor(t/600),math.floor((t%600)/10),t%10)
end
-- +3.2 / -1:05.3
local function fmtDelta(d)
    local sign=d<0 and "-" or "+"
    local t=math.floor(math.abs(d)/100)
    local m=math.floor(t/600)
    local s=math.floor((t%600)/10)
    if m>0 then return string.format("%s%d:%02d.%d",sign,m,s,t%10) end
    return string.format("%s%d.%d",sign,s,t%10)
end

local function list(source,pattern,numeric)
    local raw=dvar(source) or ""
    local c=P.raw[source]
    if c and c.raw==raw then return c.list end
    local out={}
    for token in raw:gmatch(pattern) do
        out[#out+1]=numeric and (tonumber(token) or 0) or token
    end
    P.raw[source]={raw=raw,list=out}
    return out
end

local function tw(text,size)
    local em=0
    for i=1,#text do
        local ch=text:sub(i,i)
        if ch=="1" then em=em+0.34
        elseif ch:match("%d") then em=em+0.53
        elseif ch==":" or ch=="." or ch=="," or ch==" " then em=em+0.28
        elseif ch=="+" then em=em+0.55
        elseif ch=="-" then em=em+0.38
        elseif ch:match("%u") then em=em+0.46
        else em=em+0.55 end
    end
    return em*size*FS*CHARW/0.57
end
local function put(el,text,rgb)
    local c=P.cache[el]
    if not c then c={};P.cache[el]=c end
    if c.text~=text then
        tell(el,"setText",text);c.text=text
        local copies=P.edge and P.edge[el]
        if copies then for _,e in ipairs(copies) do tell(e,"setText",text) end end
    end
    if rgb and c.rgb~=rgb then tell(el,"SetRGB",rgb);c.rgb=rgb end
end
local function putR(el,text,rgb,right,y,h,size)
    local c=P.cache[el]
    if not c then c={};P.cache[el]=c end
    if c.px~=text then
        local width=tw(text,size)
        place(el,right-width,y,width+24,h)
        c.px=text
    end
    put(el,text,rgb)
end
local function putC(el,text,rgb,y,h,size)
    local c=P.cache[el]
    if not c then c={};P.cache[el]=c end
    if c.px~=text then
        local width=tw(text,size)
        place(el,(W-width)/2,y,width+24,h)
        c.px=text
    end
    put(el,text,rgb)
end
local function alpha(el,value)
    local c=P.cache[el]
    if not c then c={};P.cache[el]=c end
    if c.alpha~=value then tell(el,"SetAlpha",value);c.alpha=value end
end

local TITLE_Y,LABEL_Y,ROWS_Y=0,26,44
local DR,TR=W-62,W-6
local function heightFor(rc)
    return ROWS_Y+rc*ROWH+8+52+6+40+4+20+22+22+22
end
local NROW=VIS+SUB_MAX
local function mix(a,b,t)
    local function ch(c,sh) return math.floor(c/sh)%256 end
    local function m(sh) return math.floor(ch(a,sh)+(ch(b,sh)-ch(a,sh))*t+0.5) end
    return m(65536)*65536+m(256)*256+m(1)
end
local HEIGHT=math.max(MIN_H,heightFor(VIS))

local function clear()
    if P.frame then pcall(tell,P.frame,"closeTree") end
    P.frame=nil;P.parent=nil;P.rows=nil;P.title=nil;P.rc=nil;P.edge=nil
    P.roundEnemies=nil;P.roundEnemyY=nil
    P.cache={}
    P.frameX,P.frameY,P.frameHeight=nil,nil,nil
end

local function build(parent,x,y)
    clear()
    local frame=make("UIElement")
    tell(frame,"SetAlpha",1);tell(frame,"setPriority",1000);mouse_through(frame);tell(parent,"addElement",frame)
    tell(frame,"SetAnchorsAndPosition",1,0,0,1,-W*SCALE-x,-x,y,y+HEIGHT*SCALE)
    P.frameX,P.frameY,P.frameHeight=x,y,HEIGHT
    P.frame=frame;P.parent=parent
    P.title=label(frame,0,TITLE_Y,W,24,20,WHITE,true)
    P.colDelta=label(frame,DR-30,LABEL_Y,40,16,13,WHITE,true)
    P.colTime=label(frame,TR-30,LABEL_Y,40,16,13,WHITE,true)
    P.rows={}
    for i=1,NROW do
        local y=ROWS_Y+(i-1)*ROWH
        local hl=rectangle(frame,0,y,W,ROWH,CURRENT,0)
        local grad={}
        local sh=math.ceil(ROWH/GRAD_STRIPS)
        for k=1,GRAD_STRIPS do
            local sy=(k-1)*ROWH/GRAD_STRIPS
            grad[k]=rectangle(frame,0,y+math.floor(sy),W,math.min(sh,ROWH-math.floor(sy)),mix(GRAD_TOP,GRAD_BOT,(k-0.5)/GRAD_STRIPS),0)
        end
        P.rows[i]={
            grad=grad,
            hl=hl,
            hlg=rectangle(frame,0,y,W,math.floor(ROWH*GLOSS_H),WHITE,0),
            hla=rectangle(frame,0,y,3,ROWH,ACCENT,0),
            hlx=rectangle(frame,0,y,W,ROWH,GOLD,0),
            bd=HL_BORDER and {rectangle(frame,0,y,W,BORDER_W,WHITE,0),rectangle(frame,0,y+ROWH-BORDER_W,W,BORDER_W,WHITE,0),
                rectangle(frame,0,y,BORDER_W,ROWH,WHITE,0),rectangle(frame,W-BORDER_W,y,BORDER_W,ROWH,WHITE,0)} or nil,
            name=label(frame,6,y+2,DR-66,ROWH,17,WHITE,true),
            delta=label(frame,DR-60,y+2,70,ROWH,17,WHITE),
            time=label(frame,TR-60,y+2,70,ROWH,17,WHITE),
        }
    end
    P.big=label(frame,0,0,120,52,44,WHITE,true)
    P.bigd=label(frame,0,0,60,52,28,WHITE,true)
    P.pbl=label(frame,6,0,120,16,13,WHITE,true)
    P.bestl=label(frame,6,0,120,16,13,WHITE,true)
    P.seg=label(frame,0,0,120,40,30,WHITE,true)
    P.segd=label(frame,0,0,60,40,20,WHITE,true)
    P.ptsl=label(frame,6,0,160,18,13,WHITE,true)
    P.ptsv=label(frame,0,0,90,18,13,WHITE,true)
    P.sobl=label(frame,6,0,160,18,13,WHITE,true)
    P.sobv=label(frame,0,0,90,18,13,WHITE,true)
    P.bptl=label(frame,6,0,170,18,13,WHITE,true)
    P.bptv=label(frame,0,0,90,18,13,WHITE,true)
    P.rpl=label(frame,6,0,170,18,13,WHITE,true)
    P.rpv=label(frame,0,0,90,18,13,WHITE,true)
    P.roundEnemies=label(frame,6,0,W-12,18,13,WHITE,true)
    local hf=FONT_TITLE~="" and field(rawget(_G,"FONT_HANDLE"),FONT_TITLE)
    if hf then
        pcall(tell,P.title,"SetFont",hf)
        for _,c in ipairs((P.edge and P.edge[P.title]) or {}) do pcall(tell,c,"SetFont",hf) end
    end
    local tf=FONT_TIMER~="" and field(rawget(_G,"FONT_HANDLE"),FONT_TIMER)
    if tf then
        for _,e in ipairs({P.big,P.bigd,P.seg,P.segd}) do
            pcall(tell,e,"SetFont",tf)
            for _,c in ipairs((P.edge and P.edge[e]) or {}) do pcall(tell,c,"SetFont",tf) end
        end
    end
end

local function newRun()
    P.rexPb=nil
end

local function autoView(ms)
    local names=list("zm_srnames","[^|]+",false)
    local savedPb=list("zm_srpb","[^,]+",true)
    local pb=savedPb
    local times=list("zm_srt","[^,]+",true)
    local cfg=mapConfig(dvar("zm_srmap"))
    if cfg and dvar("redje_ls_clock")=="gt" then cfg={title=cfg.title,names=cfg.names,rename=cfg.rename,lead=cfg.lead} end
    local seed=cfg and (cfg.pb or cfg.seed)
    if #pb==0 and seed and #seed==#names then pb=seed end
    local total=#names
    local finished=total>0 and #times>=total
    local last=pb[total]
    return {names=names,pb=pb,savedPb=savedPb,times=times,shown=ms,cfg=cfg,best=list("zm_srbest","[^,]+",true),
        avg=list("zm_sravg","[^,]+",true),subs=list("zm_srsub","[^;]+",false),
        newpb=finished and (not last or last==0 or times[total]<last)}
end

-- The script did not say yet what this match is: only the clock
local function clockView(ms)
    return {names={},pb={},savedPb={},times={},shown=ms,best={},avg={},subs={},newpb=false,isolatedTimer=true}
end

local function validPb(view,i)
    local p=view.pb[i]
    if p and p>0 then return p end
end
local function deltaColor(view,idx,d)
    local prev=0
    if idx>1 then
        local pp=validPb(view,idx-1)
        if pp and view.times[idx-1] then prev=view.times[idx-1]-pp end
    end
    local gaining=d<prev
    if d<0 then return gaining and GREEN or LGREEN end
    return gaining and LRED or RED
end

local function liveColor(d)
    local t=1+d/LIVE_WINDOW
    if t<0 then t=0 elseif t>1 then t=1 end
    local function ch(shift)
        local from=math.floor(LIVE_FROM/shift)%256
        local to=math.floor(RED/shift)%256
        return math.floor(from+(to-from)*t+0.5)
    end
    return ch(65536)*65536+ch(256)*256+ch(1)
end
local function displayName(view,idx)
    local original=view.names[idx]
    local cfg=view.cfg
    if cfg then
        if cfg.names and cfg.names[idx] and #cfg.names==#view.names then return cfg.names[idx] end
        if cfg.rename and cfg.rename[original] then return cfg.rename[original] end
    end
    return original
end
local function fitName(name)
    local maxc=math.floor((DR-66)/(17*FS*CHARW))
    if #name>maxc then return string.sub(name,1,maxc-1).."." end
    return name
end

local function rainbow()
    local h=(P.ticks*RAINBOW_SPEED)%360/60
    local i=math.floor(h)
    local f=h-i
    local v,s=1,0.85
    local p,q,t=v*(1-s),v*(1-s*f),v*(1-s*(1-f))
    local r,g,b
    if i==0 then r,g,b=v,t,p elseif i==1 then r,g,b=q,v,p elseif i==2 then r,g,b=p,v,t
    elseif i==3 then r,g,b=p,q,v elseif i==4 then r,g,b=t,p,v else r,g,b=v,p,q end
    return math.floor(r*255)*65536+math.floor(g*255)*256+math.floor(b*255)
end

local function rexClockMs(ms,done,total,lastSplit)
    if ms<=0 or done>=total then P.rexClock=nil;return ms end
    local clock=P.rexClock
    if not clock or done<clock.done then
        clock={shown=ms,done=done}
        P.rexClock=clock
    end
    if dvar("zm_trun")=="0" then
        clock.floor=ms==lastSplit and clock.shown>ms and clock.shown or nil
    elseif done~=clock.done or (clock.floor and ms>=clock.floor) then
        clock.floor=nil
    end
    clock.shown=clock.floor or ms
    clock.done=done
    return clock.shown
end

local function rexPbRainbow(view,total,done)
    local run=P.rexPb
    if run and done<run.done then
        P.rexPb=nil
        run=nil
    end
    local saved=view.savedPb
    -- Capture the original record before the server can publish a finishing PB.
    if not run and done<total-1 and dvar("zm_trun")=="1" and (#saved==0 or #saved==total) then
        run={previous=saved[total] or 0}
        P.rexPb=run
    end
    if not run then return false end
    run.done=done
    local last=view.times[total]
    if done~=total or not last or last<=0 or (run.previous>0 and last>=run.previous) or #saved~=total then
        return false
    end
    -- The server only replaces the stored PB splits after its run validity checks.
    for i=1,total do
        if saved[i]~=view.times[i] then return false end
    end
    return true
end

local function render(view,x,y)
    local total=#view.names
    local done=#view.times
    if not P.goldSeen or done<(P.lastDone or 0) then P.goldSeen={} end
    P.lastDone=done
    local rexBossRush=view.rexClock and not view.isolatedTimer
    local showRainbow
    if rexBossRush then
        showRainbow=rexPbRainbow(view,total,done)
    else
        local fin=total>0 and done>=total
        if not fin then
            P.pbBefore=view.pb and view.pb[total];P.rbChecked=false;P.rainbow=false
            local p=P.pbBefore
            if total>0 and done==total-1 and dvar("zm_trun")=="0" and view.shown and view.shown>0 and p and p>0 and view.shown<p then
                P.rainbow=true
            end
        elseif not P.rbChecked then
            P.rbChecked=true
            local t=view.times[total]
            P.rainbow=(view.newpb and true or false) or (t and t>0 and P.pbBefore~=nil and (P.pbBefore==0 or t<P.pbBefore)) or false
        end
        showRainbow=P.rainbow
    end
    local shown=view.shown
    local rexWaiting=view.rexClock and done==0 and shown==0 and dvar("zm_trun")~="1"
    local cfg=view.cfg
    local timerOnly=view.timerOnly
    local cur=math.min(done+1,total)
    local first=1
    if total>VIS then first=math.max(1,math.min(done+(cfg and cfg.lead or -1),total-VIS+1)) end
    local entries={}
    if not timerOnly then
        for idx=first,math.min(total,first+VIS-1) do
            entries[#entries+1]={idx=idx}
            if SUB_MAX>0 and idx==done+1 and view.subs and #view.subs>0 then
                local subs={}
                for _,tok in ipairs(view.subs) do
                    local n,p,c=tok:match("^(.-),(%-?%d+),(%-?%d+)$")
                    if n then subs[#subs+1]={name=n,pb=tonumber(p),cur=tonumber(c)} end
                end
                local nd=0
                for k,sb in ipairs(subs) do if sb.cur>0 then nd=k end end
                local s0=math.max(1,math.min(nd,#subs-SUB_MAX+1))
                for k=s0,math.min(#subs,s0+SUB_MAX-1) do
                    entries[#entries+1]={sub=subs[k],next=(k==nd+1)}
                end
            end
        end
    end
    local rc=#entries
    for i=1,NROW do
        local r=P.rows[i]
        local e=entries[i]
        local idx=(e and e.idx) or (e and -1) or total+1
        local y=ROWS_Y+(i-1)*ROWH+2
        local name,dtext,drgb,ttext="","",WHITE,""
        local nrgb=WHITE
        local isCurrent=false
        if e and e.sub then
            local sb=e.sub
            name="   "..fitName(sb.name);nrgb=SUB_RGB
            if sb.cur>0 then
                ttext=fmtSec(sb.cur)
                local d=sb.cur-sb.pb
                dtext=fmtDelta(d);drgb=d<=0 and GREEN or RED
            else
                ttext=fmtSec(sb.pb)
                if e.next and shown>sb.pb-LIVE_WINDOW then dtext=fmtDelta(shown-sb.pb);drgb=liveColor(shown-sb.pb) end
            end
        elseif idx>=1 and idx<=total and not timerOnly then
            name=fitName(displayName(view,idx))
            local p=validPb(view,idx)
            if idx<=done then
                if view.times[idx]<=0 then
                    ttext="-"
                else
                    if p then
                        local d=view.times[idx]-p
                        dtext=fmtDelta(d);drgb=deltaColor(view,idx,d)
                        local b=view.best and view.best[idx]
                        local seg=view.times[idx]-(idx>1 and view.times[idx-1] or 0)
                        local pprev=idx>1 and validPb(view,idx-1) or 0
                        if b and b>0 and seg<=b and pprev and seg<p-pprev and (d<0 or GOLD_WHEN_BEHIND) then drgb=GOLD end
                    end
                    ttext=fmtSec(view.times[idx])
                end
            else
                ttext=p and fmtSec(p) or "-"
                if idx==done+1 then
                    isCurrent=true
                    if p and shown>p-LIVE_WINDOW then dtext=fmtDelta(shown-p);drgb=liveColor(shown-p) end
                end
            end
        end
        alpha(r.hl,0)
        for _,g in ipairs(r.grad) do alpha(g,isCurrent and HL_ALPHA or 0) end
        alpha(r.hlg,isCurrent and GLOSS_ALPHA or 0)
        alpha(r.hla,isCurrent and ACCENT_ALPHA or 0)
        local fl=0
        if idx>=1 and idx<=done and drgb==GOLD then
            P.goldSeen[idx]=P.goldSeen[idx] or P.ticks
            local dt=P.ticks-P.goldSeen[idx]
            if dt<GOLD_FLASH_TICKS then
                fl=GOLD_FLASH_ALPHA*(1-dt/GOLD_FLASH_TICKS)*(0.65+0.35*math.sin(dt*0.35))
            end
        end
        alpha(r.hlx,fl)
        if r.bd then for _,b in ipairs(r.bd) do alpha(b,isCurrent and 1 or 0) end end
        put(r.name,name,nrgb)
        if dtext~="" and not rexWaiting then putR(r.delta,dtext,drgb,DR,y,ROWH,17) else put(r.delta,"",drgb) end
        local trgb=WHITE
        if showRainbow and idx==total and idx<=done and not (e and e.sub) then trgb=rainbow() end
        if ttext~="" then putR(r.time,ttext,trgb,TR,y,ROWH,17) else put(r.time,"",WHITE) end
    end
    local bigY=ROWS_Y+rc*ROWH+8
    local segY=bigY+58
    if rc~=P.rc then
        place(P.big,0,bigY,120,52)
        place(P.bigd,0,bigY+14,60,38)
        place(P.pbl,6,segY+2,150,16)
        place(P.bestl,6,segY+20,150,16)
        place(P.seg,0,segY,120,40)
        place(P.segd,0,segY+8,60,32)
        place(P.ptsl,6,segY+44,170,18)
        place(P.ptsv,0,segY+44,90,18)
        place(P.sobl,6,segY+66,170,18)
        place(P.sobv,0,segY+66,90,18)
        place(P.bptl,6,segY+88,170,18)
        place(P.bptv,0,segY+88,90,18)
        place(P.rpl,6,segY+110,170,18)
        place(P.rpv,0,segY+110,90,18)
        P.rc=rc
        P.cache[P.big]=nil;P.cache[P.bigd]=nil;P.cache[P.seg]=nil;P.cache[P.segd]=nil;P.cache[P.ptsv]=nil;P.cache[P.sobv]=nil;P.cache[P.bptv]=nil;P.cache[P.rpv]=nil
    end
    local roundEnemyY=(view.isolatedTimer and bigY+54 or timerOnly and segY+44 or segY+132)
    if P.roundEnemyY~=roundEnemyY then
        place(P.roundEnemies,6,roundEnemyY,W-12,18)
        P.roundEnemyY=roundEnemyY
    end
    local height=math.max(MIN_H,heightFor(rc))
    if view.roundEnemies and view.roundEnemies~="" then height=math.max(height,roundEnemyY+18) end
    if height~=P.frameHeight or x~=P.frameX or y~=P.frameY then
        tell(P.frame,"SetAnchorsAndPosition",1,0,0,1,-W*SCALE-x,-x,y,y+height*SCALE)
        P.frameX,P.frameY,P.frameHeight=x,y,height
    end
    putC(P.title,view.isolatedTimer and "TIMER ONLY" or (cfg and cfg.title) or DEFAULT_TITLE,WHITE,TITLE_Y,24,22)
    putR(P.colDelta,timerOnly and "" or "+/-",WHITE,DR,LABEL_Y,16,13)
    putR(P.colTime,timerOnly and "" or "Time",WHITE,TR,LABEL_Y,16,13)

    local timerRgb=WHITE
    local finished=total>0 and done>=total
    if shown<=0 then timerRgb=IDLE
    elseif showRainbow then timerRgb=rainbow()
    elseif view.newpb and not rexBossRush then timerRgb=PBBLUE
    else
        local p=validPb(view,finished and total or cur)
        if p then
            timerRgb=shown<=p and GREEN or RED
            if not finished and shown<=p and p-shown<=LAST_CHANCE_MS then timerRgb=ORANGE end
        end
    end
    local clockMs=shown
    if view.rexClock then clockMs=rexClockMs(shown,done,total,view.times[done]) end
    local main,dec=parts(clockMs)
    local decW=tw(dec,28)
    local x2=W-6-decW
    local x1=x2-tw(main,44)
    local c=P.cache[P.big]
    if not c then c={};P.cache[P.big]=c end
    if c.px~=main then place(P.big,x1,bigY,tw(main,44)+24,52);c.px=main end
    c=P.cache[P.bigd]
    if not c then c={};P.cache[P.bigd]=c end
    if c.px~=dec then place(P.bigd,x2,bigY+14,decW+24,38);c.px=dec end
    put(P.big,main,timerRgb);put(P.bigd,dec,timerRgb)

    local segStart=0
    if done>0 then segStart=view.times[math.min(done,#view.times)] or 0 end
    local segMs=shown-segStart
    if finished then segMs=(view.times[total] or 0)-(view.times[total-1] or 0) end
    local sm,sd=parts(segMs)
    local sdW=tw(sd,20)
    local sx2=W-6-sdW
    local sx1=sx2-tw(sm,30)
    c=P.cache[P.seg]
    if not c then c={};P.cache[P.seg]=c end
    if c.px~=sm then place(P.seg,sx1,segY,tw(sm,30)+24,40);c.px=sm end
    c=P.cache[P.segd]
    if not c then c={};P.cache[P.segd]=c end
    if c.px~=sd then place(P.segd,sx2,segY+8,sdW+24,32);c.px=sd end
    put(P.seg,view.isolatedTimer and "" or sm,WHITE);put(P.segd,view.isolatedTimer and "" or sd,WHITE)

    local segPb
    local pcur=validPb(view,cur)
    if pcur then
        if cur==1 then segPb=pcur
        else
            local pprev=validPb(view,cur-1)
            if pprev then segPb=pcur-pprev end
        end
    end
    local best=view.best and view.best[cur]
    if not best or best<=0 then best=cfg and cfg.best and cfg.best[cur] end
    if best and best<=0 then best=nil end
    put(P.pbl,segPb and not timerOnly and ("PB: "..fmtTenth(segPb)) or "",WHITE)
    put(P.bestl,best and not timerOnly and ("Best: "..fmtTenth(best)) or "",WHITE)
    if segPb and best and not timerOnly then
        put(P.ptsl,"Possible Time Save",WHITE)
        putR(P.ptsv,fmtTenth(math.max(0,segPb-best)),WHITE,W-6,segY+44,18,13)
    else
        put(P.ptsl,"",WHITE);put(P.ptsv,"",WHITE)
    end
    local sum,known=0,total>0
    for i=1,total do
        local b=view.best and view.best[i]
        if not b or b<=0 then b=cfg and cfg.best and cfg.best[i] end
        if b and b>0 then sum=sum+b else known=false end
    end
    if known and not timerOnly then
        put(P.sobl,"Sum of Best",WHITE)
        putR(P.sobv,fmtTenth(sum),WHITE,W-6,segY+66,18,13)
    else
        put(P.sobl,"",WHITE);put(P.sobv,"",WHITE)
    end
    local bpt=nil
    local pbLast=validPb(view,total)
    if known and pbLast and not finished and not timerOnly and shown>0 then
        local bcur=view.best and view.best[cur]
        if not bcur or bcur<=0 then bcur=cfg and cfg.best and cfg.best[cur] end
        bpt=shown+math.max(0,(bcur or 0)-(shown-segStart))
        for i=cur+1,total do
            local b=view.best and view.best[i]
            if not b or b<=0 then b=cfg and cfg.best and cfg.best[i] end
            bpt=bpt+(b or 0)
        end
    end
    if bpt then
        local col=bpt<pbLast and GREEN or RED
        put(P.bptl,bpt<pbLast and "Best Possible (PB possible)" or "Best Possible (no PB)",col)
        putR(P.bptv,fmtTenth(bpt),col,W-6,segY+88,18,13)
    else
        put(P.bptl,"",WHITE);put(P.bptv,"",WHITE)
    end
    local rp=nil
    local avg=view.avg
    if avg and #avg>=total and total>0 and not finished and not timerOnly and shown>0 then
        local ok=true
        for i=cur,total do if not avg[i] or avg[i]<=0 then ok=false end end
        if ok then
            rp=shown+math.max(0,avg[cur]-(shown-segStart))
            for i=cur+1,total do rp=rp+avg[i] end
        end
    end
    if rp then
        put(P.rpl,"Run Prediction",WHITE)
        putR(P.rpv,fmtTenth(rp),WHITE,W-6,segY+110,18,13)
    else
        put(P.rpl,"",WHITE);put(P.rpv,"",WHITE)
    end
    put(P.roundEnemies,view.roundEnemies or "",WHITE)
end

-- The clock of the PC for the script ( ls_rt, in ms since the game started ). It runs on while the game is paused.
-- os.clock is exact; the other one can be in whole seconds, and then ls_rtq stays 0
local PC=rawget(_G,"LivesplitBO7Clock") or {}
rawset(_G,"LivesplitBO7Clock",PC)
local function pcClock()
    local os_=part("os")
    local ok,s=pcall(use,os_,"clock")
    if ok and type(s)=="number" then
        PC.exact=true
    else
        ok,s=pcall(use,part("Engine"),"GetSystemTime")
        if not ok or type(s)~="number" then return nil end
        PC.exact=PC.exact or s%1~=0
    end
    s=s*1000
    PC.first=PC.first or s
    pcall(dvar_put,"ls_rt",tostring(math.floor(s-PC.first)+1))
    pcall(dvar_put,"ls_rtq",PC.exact and "1" or "0")
    return s
end

local function syncBossRushBreak()
    if dvar("zm_srmap")~="zm_sat_scarab_br" then return end
    if not P.brCountdown then
        local source=field(rawget(_G,"LUI"),"DataSourceFromOmnvar")
        local ok,value=pcall(use,source,"new","ui_zm_echo_portal_timer_vis",false)
        if ok then P.brCountdown=value end
    end
    local ok,value=pcall(tell,P.brCountdown,"GetValue",0)
    if not ok or value==nil then return end
    local active=(value==true or value==1 or value=="1") and "1" or "0"
    if dvar("ls_br_break")~=active then
        pcall(use,rawget(_G,"Dvar"),"SetDvarString",HASH_DVAR["ls_br_break"],active)
    end
end

-- Private round enemy counter: the revision changes on each menu toggle and map initialization.
-- Only sample the value once per second, and hide immediately if the setting or revision changes.
local function roundCounter(now)
    local epoch=dvar("redje_ls_counter_epoch")
    local active=epoch and dvar("redje_ls_enemy_counter")=="1" and dvar("redje_ls_counter_available")=="1"
    if not active or epoch~=P.roundEnemyEpoch then
        P.roundEnemyEpoch=epoch;P.roundEnemiesText=""
    end
    if not active or not now then return "" end
    if not P.roundEnemyReadAt or now<P.roundEnemyReadAt or now-P.roundEnemyReadAt>=1000 then
        P.roundEnemyReadAt=now
        local received,count=(dvar("redje_ls_round_enemies") or ""):match("^(%d+)|(%d+)$")
        P.roundEnemiesText=received==epoch and ("Round enemies: "..count) or ""
    end
    return P.roundEnemiesText or ""
end

local function tick()
    P.ticks=P.ticks+1
    if not in_match() then
        if P.frame then clear() end
        newRun();P.raw={};P.rexClock=nil
        P.roundEnemyEpoch=nil;P.roundEnemyReadAt=nil;P.roundEnemiesText=""
        return
    end
    local now=pcClock()
    syncBossRushBreak()
    local ms=tonumber(dvar("zm_tms") or "")
    local parent=screen()
    if not ms or not parent then return end
    if ms~=P.rtMs or not now then P.rtMs=ms;P.rtAt=now end
    -- Rex Boss Rush uses the exact server clock for splits and holds.
    local rexBossRush=dvar("zm_srmap")=="zm_sat_scarab_br"
    if not rexBossRush and dvar("zm_trun")=="1" and now and P.rtAt then
        local ahead=math.floor(now-P.rtAt)
        if ahead>GAME_AHEAD and dvar("redje_ls_clock")=="gt" then ahead=GAME_AHEAD end
        local shown=ms+ahead
        if P.shown and shown<P.shown and shown>P.shown-1000 then shown=P.shown end
        P.shown=shown;ms=shown
    else
        P.shown=nil
    end
    local mode=dvar("zm_sr")
    local rexClock=rexBossRush and (mode=="1" or mode=="3")
    if not rexClock then P.rexClock=nil end
    if not rexClock or mode=="3" or (ms<=0 and dvar("zm_trun")=="0") then P.rexPb=nil end
    if mode=="2" then
        if P.frame then clear() end
        P.roundEnemiesText=""
        return
    end
    if dvar("ls_ptimer")=="0" then
        if P.frame then clear() end
        P.roundEnemiesText=""
        return
    end
    local view
    if mode=="1" or mode=="3" then
        view=autoView(ms)
        view.rexClock=rexClock
        view.isolatedTimer=mode=="3"
    else
        view=clockView(ms)
    end
    view.timerOnly=view.isolatedTimer or dvar("ls_pshow")=="0"
    view.roundEnemies=roundCounter(now)
    local x,y=readOffsets()
    if not P.frame or P.parent~=parent then build(parent,x,y) end
    render(view,x,y)
    if x~=P.frameX or y~=P.frameY then
        tell(P.frame,"SetAnchorsAndPosition",1,0,0,1,-W*SCALE-x,-x,y,y+P.frameHeight*SCALE)
        P.frameX,P.frameY=x,y
    end
end

panel.step,panel.clear=tick,clear
end

local S = { ticks = 0 }
-- ------------------------------------------------------------------ 4 texts on screen
local corner = {}

-- Anti-splice, bottom left: code of this game session, number of the attempt and the name. RNG in red when it is patched
local function corner_step()
	local text = in_match() and dvar( "ls_splice" ) or ""
	if text ~= "" and dvar( "ls_rngon" ) == "1" then
		text = text .. " ^1RNG"
	end
	if text == ( corner.text or "" ) then
		return
	end
	gone( corner.el )
	corner.el, corner.text = nil, nil
	local parent = text ~= "" and screen()
	if parent then
		corner.el = holder( parent, 1000, 0, 1, 1, 0, 20, 820, -38, -8 )
		tell( words( corner.el, 0, 0, 800, 24, 16, 0xffffff ), "setText", text )
		tell( corner.el, "SetAlpha", .35 )
		corner.text = text
	end
end

-- Names of the mods that are on, and their folders. Kronos gives text: a line per mod with folder, name and 1 or 0.
-- A list of names, or of tables with a name and enabled, works too
local ON = { [ true ] = true, [ 1 ] = true, [ "1" ] = true }
local MOD_NAME = {
	string = function( _, mod )
		return mod
	end,
	boolean = function( key, on )
		return on and type( key ) == "string" and key
	end,
	table = function( _, mod )
		local on = field( mod, "enabled" )
		return ( on == nil or ON[ on ] ) and ( field( mod, "name" ) or field( mod, "folder" ) or field( mod, "id" ) )
	end,
}
local function mods_on()
	local names, folders, list = {}, {}, ask_kronos( "GetMods" )
	if type( list ) == "string" then
		for line in list:gmatch( "[^\r\n]+" ) do
			local folder, name = line:match( "^([^\t]*)\t(.*)\t1%s*$" )
			if name then
				-- no colours in a name, and a mod without a name shows its folder: nobody can hide a mod that way
				name = name:gsub( "%^%d", "" ):gsub( "%c", " " )
				name = name:find( "%w" ) and name or folder
				names[ #names + 1 ], folders[ #names + 1 ] = name, folder
			end
		end
	end
	for key, mod in pairs( type( list ) == "table" and list or {} ) do
		local reader = MOD_NAME[ type( mod ) ]
		local name = reader and reader( key, mod )
		if name then
			names[ #names + 1 ] = tostring( name )
		end
	end
	return names, folders
end

-- The start of a run, top left beside the minimap: which launcher, which settings and every mod that is on. Small letters
-- without a plate, one page after another, then it is gone. It starts with the clock of the run: at the first step, when the
-- loading screen is gone. So again after START SPEEDRUN. Every mod is always named: more mods = more pages, never "and 5 more"
local PAGE_TICKS, PAGE_ROWS, PAGE_LETTERS = 300, 9, 116
local PAGE_SIZE, PAGE_HIGH = 16, 22
local CLOCKS = { GT = "GAME TIME", RT = "REAL TIME", BR = "BOSS RUSH" }

-- the letters the game uses for its own technical texts, when it has them
local function page_font()
	local fonts = part( "FONTS" )
	local file, none = field( field( fonts, "Dev" ), "File" ), field( field( fonts, "redje_no_such_font" ), "File" )
	return file ~= nil and file ~= none and font_of( "Dev" ) or font_of( "TertiaryMedium", "SecondaryRegular", "PrimaryBold", "PrimaryRegular" )
end
-- Kronos writes its version in the corner of the screen. Only shown when that text can be read, never made up
local function launcher_name()
	local fine, text = pcall( dvar, "cl_watermarktext" )
	return "Launcher: " .. ( fine and text and text:match( "Kronos v%d[%w%.%-]*" ) or "Kronos" )
end
-- the watermark is "CODE GT ^5#12 ^7Livesplit BO7 by Redouan B"
local function run_facts()
	local text = ( dvar( "ls_splice" ) or "" ):gsub( "%^%d", "" )
	local code, clock, number = text:match( "^(%S+) (%S+) (#%d+)" )
	return code or "?", CLOCKS[ clock ] or "?", number or ""
end
local function page_settings()
	local _, clock = run_facts()
	return { launcher_name(), "Livesplit BO7 v" .. VERSION, "TIMER: " .. clock .. "   RNG: " .. ( dvar( "ls_rngon" ) == "1" and "PATCHED" or "REAL" ) }
end
local function page_end( count )
	local code, _, number = run_facts()
	return { count > 0 and count .. ( count == 1 and " mod active" or " mods active" ) or "mods: could not be read", "custom_scripts: not checked", "identifier: " .. code .. " " .. number }
end
-- a row per mod: its folder and its name. What is too long goes on in the next row
local function mods_rows()
	local names, folders = mods_on()
	local rows = {}
	for i, name in ipairs( names ) do
		local folder = tostring( folders[ i ] or "" ):gsub( "%^%d", "" ):gsub( "%c", " " )
		rows[ i ] = folder ~= "" and "mods/" .. folder .. ": " .. name or name
	end
	table.sort( rows )
	local count, i = #rows, 1
	while rows[ i ] do
		if #rows[ i ] > PAGE_LETTERS then
			table.insert( rows, i + 1, "  " .. rows[ i ]:sub( PAGE_LETTERS + 1 ) )
			rows[ i ] = rows[ i ]:sub( 1, PAGE_LETTERS )
		end
		i = i + 1
	end
	return rows, count
end
local function pages_make()
	local pages, rows, count = { page_settings }, mods_rows()
	for from = 1, #rows, PAGE_ROWS do
		local page = {}
		for i = from, math.min( from + PAGE_ROWS - 1, #rows ) do
			page[ #page + 1 ] = rows[ i ]
		end
		pages[ #pages + 1 ] = function()
			return page
		end
	end
	pages[ #pages + 1 ] = function()
		return page_end( count )
	end
	return pages
end
local function page_draw( parent, rows )
	-- beside the minimap, under the red bar and above the name in the middle
	corner.mods = holder( parent, 1000, 0, 1, 0, 1, 380, 1560, 60, 60 + PAGE_HIGH * PAGE_ROWS )
	local font = page_font()
	for i, row in ipairs( rows ) do
		-- a dark copy just behind it keeps it readable on a bright background
		for _, layer in ipairs( { { 1.5, 0x000000 }, { 0, 0xe6e6e6 } } ) do
			local el = piece( "UIStyledText", corner.mods, layer[ 2 ], layer[ 1 ], PAGE_HIGH * ( i - 1 ) + layer[ 1 ], 1178, PAGE_HIGH - 2 )
			tell( write_with( el, font, PAGE_SIZE ), "setText", row )
		end
	end
end
-- a new screen has already thrown the old text away: then it may not be touched any more
local function page_gone()
	if corner.mods and screen() == corner.mods_on then
		gone( corner.mods )
	end
	corner.mods, corner.mods_on = nil, nil
end
local function mods_step( ticks )
	if not in_match() or ( dvar( "ls_splice" ) or "" ) == "" then
		page_gone()
		corner.mods_from, corner.pages, corner.page_text, corner.clock_was_off = nil, nil, nil, nil
		return
	end
	-- after START SPEEDRUN the old run's "1" is still there while loading: first see the clock stand still
	local running = dvar( "zm_trun" ) == "1"
	corner.clock_was_off = corner.clock_was_off or not running
	local parent = not corner.mods_from and running and corner.clock_was_off and screen()
	if parent then
		corner.mods_from, corner.pages = ticks, pages_make()
	end
	if not corner.pages then
		return
	end
	local page = corner.pages[ math.floor( ( ticks - corner.mods_from ) / PAGE_TICKS ) + 1 ]
	local rows = page and page() or {}
	local text = table.concat( rows, "\n" )
	if text == corner.page_text then
		return
	end
	page_gone()
	corner.page_text = text
	if not page then
		corner.pages = nil
		return
	end
	parent = parent or screen()
	if parent then
		corner.mods_on = parent
		page_draw( parent, rows )
	else
		corner.page_text = nil
	end
end

local GUARD_SELF={["redje_livesplit_bo7"]=true,["livesplit bo7 by redouan b"]=true}
local GUARD_SAME={["anti-cheat"]=true}
local function guardList()
    local names=mods_on()
    if not names then return nil end
    local bad={}
    for _,n in ipairs(names) do
        local low=string.lower(tostring(n))
        if not GUARD_SELF[low] and (GUARD_SAME[low] or low:find("livesplit",1,true) or low:find("speedrun",1,true)) then
            bad[#bad+1]=tostring(n)
        end
    end
    return bad
end
-- Red bar at the top while a second speedrun mod is on: two timers use the same settings and records
local function guard_step( ticks )
	if ticks % 30 ~= 0 then
		return
	end
	local others = guardList() or {}
	local parent = #others > 0 and screen() or nil
	local text = parent and "WARNING: another speedrun mod is enabled next to Livesplit BO7: " .. table.concat( others, ", " )
		.. "  -  enable only one in Kronos. Runs like this are not clean."
	if corner.guard and parent == corner.guard_on and text == corner.guard_text then
		return
	end
	gone( corner.guard )
	corner.guard, corner.guard_on, corner.guard_text = nil, parent, text
	if parent then
		corner.guard = holder( parent, 1003, 0.5, 0.5, 0, 1, -760, 760, 6, 50 )
		box( corner.guard, 0, 0, 1520, 44, 0x8a0f0f, 0.92 )
		tell( words( corner.guard, 14, 8, 1492, 28, 20, 0xffffff, true ), "setText", text )
	end
end

-- intro: when a run is set up (the watermark appears) the mod name and the maker are shown in the middle for 6 s
local INTRO_TICKS,INTRO_FADE=340,45
local function introStep()
    if not in_match() or (dvar("ls_splice") or "")=="" then
        if S.intro then pcall(tell,S.intro,"closeTree") end
        S.intro=nil;S.introAt=nil;return
    end
    if not S.introAt then
        local parent=screen()
        if not parent then return end
        S.introAt=S.ticks;S.introA=nil
        S.intro=make("UIElement")
        tell(S.intro,"setPriority",1002);mouse_through(S.intro);tell(parent,"addElement",S.intro)
        tell(S.intro,"SetAnchorsAndPosition",0.5,0.5,0.5,0.5,-400,400,-260,-170)
        local t1,t2="Livesplit BO7","by Redouan B"
        local function cx(t,size) return 400-#t*size*0.27 end
        tell(words(S.intro,cx(t1,44),0,800,52,44,0x3373f4,true),"setText",t1)
        tell(words(S.intro,cx(t2,24),52,800,30,24,0xffffff,true),"setText",t2)
        return
    end
    if not S.intro then return end
    local dt=S.ticks-S.introAt
    if dt>INTRO_TICKS+INTRO_FADE then pcall(tell,S.intro,"closeTree");S.intro=nil;return end
    local paused=use(field(rawget(_G,"LUI"),"FlowManager"),"IsInStack",HASH["MPPauseMenu"])==true
    local a=1
    if paused then a=0 elseif dt>INTRO_TICKS then a=1-(dt-INTRO_TICKS)/INTRO_FADE end
    if S.introA~=a then tell(S.intro,"SetAlpha",a);S.introA=a end
end
-- Livesplit BO7: Glocke counter (dvar from the GSC), top centre of the screen (only during a Glocke drop).
local INFO={{"ls_glocke",22}}
local function infoStep()
    if not in_match() then
        if S.info then pcall(tell,S.info,"closeTree") end
        S.info=nil;S.infoText=nil;return
    end
    if S.ticks%6~=0 then return end
    local texts,key={},""
    local off=dvar("ls_ptimer")=="0"
    for i,v in ipairs(INFO) do texts[i]=(not off and dvar(v[1])) or "";key=key..texts[i].."|" end
    if S.info and key==S.infoText then return end
    if not S.info then
        local parent=screen()
        if not parent then return end
        S.info=make("UIElement")
        tell(S.info,"setPriority",1000);mouse_through(S.info);tell(parent,"addElement",S.info)
        -- top centre: 1000 wide around the middle, 40 from the top
        tell(S.info,"SetAnchorsAndPosition",0.5,0.5,0,1,-500,500,40,110)
        S.infoL={}
        for i,v in ipairs(INFO) do S.infoL[i]=words(S.info,0,(i-1)*30,1000,28,v[2],0xffffff,true) end
    end
    S.infoText=key
    for i=1,#INFO do
        -- centred: estimated width of the text without the ^ colour codes
        local plain=texts[i]:gsub("%^%d","")
        at(S.infoL[i],500-#plain*INFO[i][2]*0.26,(i-1)*30,1000,28)
        tell(S.infoL[i],"setText",texts[i])
    end
end
local function fmtRun(ms)
    ms=tonumber(ms) or 0
    if ms<=0 then return "-" end
    local t=math.floor(ms/100)
    local tenth=t%10;t=math.floor(t/10)
    local sec=t%60;local min=math.floor(t/60)
    if min>=60 then return string.format("%d:%02d:%02d.%d",math.floor(min/60),min%60,sec,tenth) end
    return string.format("%d:%02d.%d",min,sec,tenth)
end
local function scoreboardOpen()
    local ok,res=pcall(function()
        local flow=field(rawget(_G,"LUI"),"FlowManager")
        if use(flow,"IsInStack",HASH["ZMScoreboardMenu"])==true then return true end
        if not S.sbOk then return false end
        local sl=field(_G,"ScoreboardLayer") or field(rawget(_G,"LUI"),"ScoreboardLayer")
        if sl==nil then return false end
        local inst=use(sl,"GetInstance")
        if inst==nil then inst=tell(sl,"GetInstance") end
        if inst==nil then return false end
        return tell(inst,"IsDisplayingScoreboard")==true
    end)
    return ok and res==true
end
local function statsStep()
    local mode=nil
    -- scoreboard check only after ~5 s of a running match (ls_stats is emptied by the GSC at every (re)start)
    if in_match() and (dvar("ls_stats") or "")~="" then S.sbWait=(S.sbWait or 0)+1 else S.sbWait=0 end
    S.sbOk=S.sbWait>300
    if in_match() then
        local lui=rawget(_G,"LUI")
        if use(field(lui,"FlowManager"),"IsInStack",HASH["MPPauseMenu"])==true then mode="pause"
        elseif scoreboardOpen() then mode="score" end
    end
    local open=mode~=nil
    local raw=open and dvar("ls_stats") or ""
    if raw=="" then
        if S.stats then pcall(tell,S.stats,"closeTree");S.stats=nil;S.statsRaw=nil;S.statsMode=nil end
        return
    end
    -- Astra: orrery directions (set by livesplit_astra.gsc) as an extra line, only in the pause menu
    local orr=dvar("ls_orrery") or ""
    -- Kowakujo + RNG: PATCHED: clock/banner solution per zone (redje_livesplit_kowakujo.gsc)
    local kw=dvar("ls_kowakujo") or ""
    local kw2=dvar("ls_kowakujo2") or ""
    if S.stats and raw==S.statsRaw and orr==S.statsOrr and kw==S.statsKw and kw2==S.statsKw2 and mode==S.statsMode then return end
    local parent=screen()
    if not parent then return end
    if not S.stats then
        S.stats=make("UIElement")
        tell(S.stats,"setPriority",1001);mouse_through(S.stats);tell(parent,"addElement",S.stats)
        S.statsL={}
        S.statsL[1]=words(S.stats,6,0,320,24,18,0x16a6ff,true)
        for i=2,5 do S.statsL[i]=words(S.stats,6,4+(i-1)*24,320,22,15,0xffffff,true) end
        S.statsL[6]=words(S.stats,6,4+8*24+4,320,20,13,0x3373f4,true)
        S.statsL[7]=words(S.stats,6,4+5*24,480,22,15,0xffc800,true)
        S.statsL[8]=words(S.stats,6,4+6*24,480,22,15,0xffc800,true)
        S.statsL[9]=words(S.stats,6,4+7*24,480,22,15,0xffc800,true)
        tell(S.statsL[6],"setText","Livesplit BO7 "..VERSION.." - by Redouan B")
    end
    if S.statsMode~=mode then
        if mode=="score" then tell(S.stats,"SetAnchorsAndPosition",0,1,0,1,40,520,170,396)
        else tell(S.stats,"SetAnchorsAndPosition",0,1,0,1,560,900,120,346) end
        S.statsMode=mode
    end
    S.statsRaw=raw;S.statsOrr=orr;S.statsKw=kw;S.statsKw2=kw2
    local v={}
    for x in string.gmatch(raw,"[^|]+") do v[#v+1]=x end
    local play=math.floor((tonumber(v[5]) or 0)/60000)
    tell(S.statsL[1],"setText","STATISTICS")
    tell(S.statsL[2],"setText","Attempts: "..(v[1] or "0").."    Finished: "..(v[2] or "0"))
    tell(S.statsL[3],"setText","PB: "..fmtRun(v[3]))
    tell(S.statsL[4],"setText","Average (finished): "..fmtRun(v[4]))
    tell(S.statsL[5],"setText","Play time: "..math.floor(play/60).." h "..(play%60).." min")
    local ln={"","",""}
    if kw~="" then
        local n=0
        for part in string.gmatch(kw,"[^~]+") do
            n=n+1
            if n<=3 then ln[n]=(part:gsub("|","   ")) end
        end
        if kw2~="" and n<3 then ln[n+1]=(kw2:gsub("|","   ")) end
    elseif orr~="" then ln[1]="Orrery: "..orr:gsub("|","   ")
    end
    tell(S.statsL[7],"setText",ln[1])
    tell(S.statsL[8],"setText",ln[2])
    tell(S.statsL[9],"setText",ln[3])
end
-- ------------------------------------------------------------------ 5 pause menu rows
local rows = { ticks = 0, pressed = 0, number = 0 }

-- first element below el with this in its id. Ids are hashes; the parts used here are
-- 62edd5b8255fc7b6 zmpausemenubuttons, fa04f4ef1995407e Text, a856229309a4d4b6 the hidden line at the bottom of the list
local function has_id( el, id )
	return tostring( field( el, "id" ) ):find( id, 1, true ) ~= nil
end
local function find_id( el, id, deep )
	for _, child in ipairs( inside( el ) ) do
		local found = has_id( child, id ) and child or deep > 0 and find_id( child, id, deep - 1 )
		if found then
			return found
		end
	end
end

-- A row is { text = function, press = function }
local function row_switch( title, name )
	local row = {}
	function row.text()
		return title .. ( dvar( name ) == "1" and ": ON" or ": OFF" )
	end
	function row.press()
		local turned = { [ "1" ] = "0" }
		dvar_put( name, turned[ dvar( name ) ] or "1" )
	end
	return row
end
-- timer with splits, only the timer, nothing
local function row_timer()
	local function state()
		if dvar( "ls_ptimer" ) == "0" then
			return 3
		end
		return dvar( "ls_pshow" ) == "0" and 2 or 1
	end
	return {
		text = function()
			return ( { "TIMER + SPLITS: ON", "TIMER: ON", "TIMER: OFF" } )[ state() ]
		end,
		press = function()
			local now = state()
			if now == 1 then
				dvar_put( "ls_pshow", "0" )
			elseif now == 2 then
				dvar_put( "ls_ptimer", "0" )
			else
				dvar_put( "ls_ptimer", "1" )
				dvar_put( "ls_pshow", "1" )
			end
		end,
	}
end
-- the script does the restart; a new number makes every press a new one
local function row_start()
	return {
		text = function()
			return "START SPEEDRUN"
		end,
		press = function()
			rows.number = rows.number + 1
			dvar_put( "ls_paction", "start " .. rows.number )
		end,
	}
end
local function prRoundCounter()
    return {text=function()
            return "ZOMBIE COUNTER: "..((dvar("redje_ls_counter_available")=="1" and dvar("redje_ls_enemy_counter")=="1") and "ON" or "OFF")
        end,
        press=function()
            if dvar("redje_ls_counter_available")~="1" then return end
            dvar_put("redje_ls_counter_epoch",tostring((tonumber(dvar("redje_ls_counter_epoch")) or 0)+1))
            dvar_put("redje_ls_enemy_counter",dvar("redje_ls_enemy_counter")=="1" and "0" or "1")
        end}
end
-- JUST PLAYING (dvar ls_tonly_next): only the timer, nothing is saved (no attempt, PB, gold, ghost,
-- runlog, live.json for LiveSplit). For casual play and new maps. Applies to the next run.
local MODES={"ee","none","pap","br","r5","r15","r30","r50","r70","r100"}
local function onRex() local m=dvar("zm_srmap");return type(m)=="string" and m:sub(1,13)=="zm_sat_scarab" end
local function prMode()
    return {text=function()
            local pending=dvar("ls_tonly_next")~=dvar("ls_tonly_saved")
            if dvar("ls_tonly_next")=="1" then
                return pending and "MODE: JUST PLAYING (SAVING)" or "MODE: JUST PLAYING (NEXT RUN)"
            end
            local m=dvar("ls_pmode")
            local label="MODE: EASTER EGG"
            if m=="pap" then label="MODE: PACK-A-PUNCH"
            elseif m=="br" then label="MODE: BOSS RUSH"
            elseif m and m:match("^r%d+$") then label="MODE: ROUND "..m:sub(2) end
            if pending then label=label.." (SAVING)"
            elseif dvar("zm_sr")=="3" then label=label.." (NEXT RUN)" end
            return label
        end,
        press=function()
            local m=dvar("ls_tonly_next")=="1" and "none" or dvar("ls_pmode")
            local n=1
            for i,v in ipairs(MODES) do if v==m then n=i%#MODES+1 end end
            if MODES[n]=="br" and not onRex() then n=n%#MODES+1 end
            if MODES[n]=="none" then
                dvar_put("ls_tonly_next","1")
            else
                dvar_put("ls_tonly_next","0")
                dvar_put("ls_pmode",MODES[n])
            end
        end}
end
local FOVS={["0"]="FOV: DEFAULT",["1"]="FOV: WIDE (110)",["2"]="FOV: EXTRA WIDE"}
local function prFov()
    return {text=function() return FOVS[dvar("ls_pfov")] or FOVS["0"] end,
        press=function() local v=dvar("ls_pfov");dvar_put("ls_pfov",v=="1" and "2" or (v=="2" and "0" or "1")) end}
end
local function prCycle(title,setting,vals,labels)
    return {text=function() local v=dvar(setting) or "0";return title..": "..(labels[v] or labels["0"]) end,
        press=function() local v,n=dvar(setting) or "0",1;for i,x in ipairs(vals) do if x==v then n=i%#vals+1 end end;dvar_put(setting,vals[n]) end}
end
-- RNG (Livesplit BO7), one row: PATCHED = every fix on (fish spot 1 after the JOTUNN Star, ravagers at the spawn,
-- every crate the AA shell, the 3 symbols fixed, radio code 1-1 / 1-1; Astra Malorum: O.S.C.A.R. code 3-4-6),
-- REAL = all off, the game's own RNG.
-- The crate changes at once, the rest from the next start (START SPEEDRUN).
local RNG_DVARS={"ls_ofish","ls_orav","ls_ocrate","ls_opyre","ls_oradio","ls_oastra","ls_oashes"}
local function prRng()
    return {text=function() return dvar("ls_ofish")=="1" and "RNG: PATCHED" or "RNG: REAL" end,
        press=function()
            local v=dvar("ls_ofish")=="1" and "0" or "1"
            for _,d in ipairs(RNG_DVARS) do dvar_put(d,v) end
        end}
end
local function rows_write()
	local list = rows.list or {}
	for i = 1, #list do
		with( list[ i ].write, list[ i ].label, list[ i ].text() )
	end
end

-- Makes one button of the game in the list, above `below`; without `below` at the end of the list. Returns it
local BUTTON, PRESSED = "0xe4df62cf810d16c2", "0xe7eefe998522ec88"      -- genericbutton, button_action
local function nothing() end
-- the game writes its own text in a button later on. So its setText goes to the row, and the button gets an empty one
local function row_take_text( row, button )
	row.label = find_id( button, "fa04f4ef1995407e", 8 )
	row.write = field( row.label, "setText" )
	pcall( put_field, row.label, "setText", nothing )
end
local function row_make( row, below, high )
	local button = part( "MenuBuilder" ).BuildRegisteredType( HASH[ BUTTON ], { controllerIndex = 0 } )
	row_take_text( row, button )
	tell( button, "addEventHandler", HASH[ PRESSED ], function()
		-- the game can report one press twice
		local since = rows.ticks - rows.pressed
		if since < 5 then
			return
		end
		rows.pressed = rows.ticks
		row.press()
		rows_write()
	end )
	if below then
		tell( button, "addElementBefore", below )
	else
		tell( rows.menu, "addElement", button )
	end
	tell( button, "SetAnchorsAndPosition", 0, 0, 0, 1, 0, 0, 0, high )
	return button
end

-- up and down on a controller: from one button to the other and back
local function rows_connect( upper, lower )
	local tools = part( "ElementAndButtonUtils" )
	local connect, way = field( tools, "0x42b31d442266478c" ), field( tools, "0x75992a095c731b0c" )
	pcall( connect, upper, lower, field( way, "0xdc04126761bb7455" ) )
	pcall( connect, lower, upper, field( way, "0x08c43a07b566d980" ) )
end

local function rows_choose()
	-- a map without splits: only what works on every map. ZOMBIE COUNTER comes after these
	if dvar( "redje_ls_no_splits" ) == "1" then
		return { row_switch( "TIMER", "ls_ptimer" ), row_switch( "INFINITE GUMS", "ls_pgums" ), prFov() }, false
	end
	return { row_timer(), row_switch( "INFINITE GUMS", "ls_pgums" ), prMode(), prFov(), prRng() }, true
end

-- GHOST is only for the easter egg and Pack-a-Punch: no row for the rounds and the boss rush
local function ghost_fits()
	local mode = dvar( "ls_pmode" ) or ""
	return mode ~= "br" and not mode:match( "^r%d+$" )
end
-- MODE changed while the menu is open: takes the row out, or puts it back above START SPEEDRUN
local function ghost_sync()
	local ghost = rows.ghost
	if not ghost or ghost.there == ghost_fits() then
		return
	end
	if ghost.there then
		-- first the controller past it: no button may still point at one that is gone
		rows_connect( ghost.above, ghost.below )
		table.remove( rows.list, ghost.place )
		ghost.there = false
		tell( ghost.button, "closeTree" )
	else
		ghost.button = row_make( ghost.row, ghost.below, ghost.high )
		rows_connect( ghost.above, ghost.button )
		rows_connect( ghost.button, ghost.below )
		table.insert( rows.list, ghost.place, ghost.row )
		ghost.there = true
	end
end

local function rows_step()
	if not menu_open( "MPPauseMenu" ) then
		rows.menu = nil
		return
	end
	-- also right after a press, so GHOST does not stay behind when MODE changes
	if rows.ticks % 15 ~= 0 and rows.ticks ~= rows.pressed + 1 then
		return
	end
	-- the script of the host fills one of these
	local timer = dvar( "ls_ptimer" )
	if timer ~= "0" and timer ~= "1" then
		return
	end
	local menu
	for _, el in ipairs( inside( use( part( "LUI" ), "GetRoot" ) ) ) do
		if tostring( field( el, "id" ) ) == "flowManager" then
			menu = find_id( el, "62edd5b8255fc7b6", 8 )
			break
		end
	end
	if not menu then
		return
	end
	if menu == rows.menu then
		ghost_sync()
		rows_write()
		return
	end
	rows.menu, rows.list, rows.ghost = menu, nil, nil
	-- ours come after the last button of the game that is visible, and before the hidden line. That line belongs to SAVE AND
	-- QUIT: with more players, or on a map that cannot save, the game makes neither. Then ours go at the end
	local buttons, place = inside( menu ), 1
	while buttons[ place ] and not has_id( buttons[ place ], "a856229309a4d4b6" ) do
		place = place + 1
	end
	local below, last = buttons[ place ], nil
	for i = place - 1, 1, -1 do
		last = last or ask( buttons[ i ], "IsVisible" ) and buttons[ i ]
	end
	if not last then
		return
	end
	local list, all = rows_choose()
	if dvar( "redje_ls_counter_available" ) == "1" then
		list[ #list + 1 ] = prRoundCounter()
	end
	local ghost
	if all then
		ghost = { row = prCycle( "GHOST", "ls_pghost", { "1", "3", "2", "0" }, { [ "1" ] = "PB", [ "3" ] = "GOLD (BEST SEGMENTS)", [ "2" ] = "FRIEND", [ "0" ] = "OFF" } ), place = #list + 1 }
		list[ ghost.place ] = ghost.row
		list[ #list + 1 ] = row_start()
	end
	-- there is place for 176 above the tokens. GHOST always counts, so the other rows keep their size when it comes and goes
	local high = math.min( 22, math.floor( 176 / #list ) )
	if ghost then
		ghost.high, ghost.there = high, ghost_fits()
		if not ghost.there then
			table.remove( list, ghost.place )
		end
	end
	for i, row in ipairs( list ) do
		local button = row_make( row, below, high )
		rows_connect( last, button )
		last = button
		if ghost and i == ghost.place - 1 then
			ghost.above = button
		elseif ghost and ghost.there and i == ghost.place then
			ghost.button = button
		elseif ghost and i == #list then
			ghost.below = button
		end
	end
	rows.list, rows.ghost = list, ghost
	rows_write()
end

-- ------------------------------------------------------------------ 6 Confirm Loadout
-- One button of ours between EDIT AUGMENTS and READY UP, TIMER: REAL TIME runs on while the game is paused, GAME TIME waits
-- with the game. What is picked there counts for the next match: the script asks for it once, at the start.
-- This table can stay when this file loads again, the rest is made again. A match starts with an empty one.
local pick = part( "redje_ls" )
if type( pick ) ~= "table" then
	pick = {}
	rawset( _G, "redje_ls", pick )
end

-- TIMER is kept in dvars: a match loads this file anew and remembers nothing of the menu. The button and the match read
-- the same ones, so the button cannot say anything else than what the match does. Not known: it only says TIMER.
--   redje_ls_choice              "rt" or "gt", as long as the game is open. The script writes the clock it took in it
--   kronos_bo6_zmb, zmb1 .. 39   for the next start of the game. Kronos fills and saves these, "name=value;" after each
--                                other, and leaves what it does not know. We use an empty one and only touch our own piece
--   kronos_bo6_var               the place of older versions, only read: 1000 characters for all mods, so often full
-- After a match Kronos does not save what a menu writes. In a match it does, but only what changes there. So the menu
-- writes GAME or REAL, and the match makes game or real of it.
local PIECE, CHOICE, SAVED, SAVED_OLD = "redje_ls_time=", "redje_ls_choice", "kronos_bo6_zmb", "kronos_bo6_var"
local function saved_all( name )
	if use( part( "Dvar" ), "0xe1fab6d9a30481f8", HASH_DVAR[ name ] ) then
		return dvar( name )
	end
end
-- place of our own piece: first and last position, and its value
local function saved_find( all )
	local from = 1
	while true do
		local first, last = all:find( PIECE, from, true )
		if not first then
			return nil
		end
		if first == 1 or all:sub( first - 1, first - 1 ) == ";" then
			local ends = all:find( ";", last + 1, true ) or #all + 1
			return first, ends, all:sub( last + 1, ends - 1 )
		end
		from = last + 1
	end
end
-- the one with our piece, or else an empty one. Not the first: Kronos fills them all again when that one is empty
local function saved_place()
	local empty
	for i = 39, 0, -1 do
		local name = i == 0 and SAVED or SAVED .. i
		local all = saved_all( name )
		if all and saved_find( all ) then
			return name, all
		elseif all == "" and i > 0 then
			empty = empty or name
		end
	end
	return empty, ""
end
local function timer_known()
	local choice = saved_all( CHOICE )
	if choice == "rt" or choice == "gt" then
		return choice
	end
	local _, all = saved_place()
	local _, _, value = saved_find( all )
	if not value then
		_, _, value = saved_find( saved_all( SAVED_OLD ) or "" )
	end
	value = value and value:lower()
	return value == "game" and "gt" or value == "real" and "rt" or nil
end
-- In the menu nobody made this dvar yet, and only the console can
local function choice_make()
	if not in_match() and ( pick.made or 0 ) < 5 and not saved_all( CHOICE ) then
		pick.made = ( pick.made or 0 ) + 1
		console( "set " .. CHOICE .. " -" )
	end
end
local function choice_put( timer )
	local was = saved_all( CHOICE )
	if was and was ~= timer then
		dvar_put( CHOICE, timer )
	end
end
-- writes the pick as soon as that is possible
local function saved_write()
	-- the script of this match took its clock: Kronos runs too, so now it is saved
	if pick.answered and ( dvar( "redje_ls_clock" ) or "" ) ~= "" then
		pick.answered, pick.save, pick.tries = nil, saved_all( CHOICE ) == "gt" and "game" or "real", 0
	end
	if not pick.save then
		return
	end
	local name, all = saved_place()
	if name then
		local first, ends = saved_find( all )
		local new = first and all:sub( 1, first - 1 ) .. PIECE .. pick.save .. all:sub( ends ) or PIECE .. pick.save .. ";"
		if new ~= all then
			dvar_put( name, new )
		end
		if dvar( name ) == new then
			pick.save = nil
			return
		end
	end
	pick.tries = pick.tries + 1
	if pick.tries == 60 then
		use( part( "KRONOS" ), "log", "Livesplit BO7: TIMER " .. pick.save .. " is not saved: "
			.. ( name and name .. " was not accepted" or saved_all( SAVED ) and "no empty " .. SAVED or "no " .. SAVED ) )
		pick.save = nil
	end
end

-- For the script, once per match. "-" = nobody ever picked anything
local function pick_answer()
	if dvar( "ls_lua" ) == "1" and dvar( "redje_ls_pick" ) == "" then
		dvar_put( "redje_ls_pick", ( timer_known() or "-" ) .. ",0" )
		pick.answered = true
	end
end

local LOBBY = {
	{ id = "timer", y = 322,
		text = function()
			local timer = timer_known()
			if timer then
				choice_put( timer )          -- what the button says goes to the match
			end
			return timer == "gt" and "TIMER: GAME TIME" or timer and "TIMER: REAL TIME" or "TIMER"
		end,
		press = function()
			local timer = timer_known() == "gt" and "rt" or "gt"
			choice_put( timer )
			pick.save, pick.tries = timer == "gt" and "GAME" or "REAL", 0
			saved_write()
		end,
	},
}
-- The places above belong to EDIT AUGMENTS on y = 262. The game can move that one ( 15 up ), then ours move along
local AUGMENTS, AUGMENTS_Y = "0x16F774A4F1015A7D", 262

-- up and down with the controller or keyboard: "up" goes to "el", "el" goes to "down"
local function lobby_connect( el, up, down )
	local connect = field( part( "Lobby" ), "setupcustombuttondirections" )
	if connect then
		connect( el, up, el, down, el, down )
	else
		el.navigation = { up = up, right = el, down = down, left = el }
		el.tabNavigation = { down = down }
	end
end
local function lobby_moved( menu )
	return field( menu, AUGMENTS ):GetAnchorsAndPosition().top - AUGMENTS_Y
end
local function lobby_write( el, button )
	local text = button.text()
	if el.redje_ls_text ~= text then
		el.redje_ls_text = text
		field( el, "Label" ):setText( text, 0 )
	end
end
-- the saved choice can come in while this screen is open. This waits on the button itself, so it stops with the menu
local function lobby_watch( el, button )
	local wait = el:Wait( 1000 )
	if wait then
		wait.onComplete = function()
			pcall( lobby_write, el, button )
			lobby_watch( el, button )
		end
	end
end
-- one press can come by name and by hash, and twice: within 80 ms it counts once
local function lobby_press( el, button )
	local busy = false
	local function pressed( self )
		if busy then
			return
		end
		busy = true
		local wait = self:Wait( 80 )
		if wait then
			wait.onComplete = function()
				busy = false
			end
		end
		pcall( button.press )
		pcall( lobby_write, self, button )
	end
	el:addEventHandler( "button_action", pressed )
	el:addEventHandler( HASH[ PRESSED ], pressed )
end
local function lobby_add( menu, opts )
	local ready, edit = field( menu, "ReadyButton" ), field( menu, "editloadout" )
	if menu.redje_ls_buttons or not ready or not edit or field( menu, "editgobblegumloadoutbutton" ) then
		return      -- not the screen we know: add nothing, move nothing
	end
	local types = part( "MenuBuilder" )
	if use( types, "IsTypeRegistered", "ZMMenuButton" ) == false then
		return
	end
	local made = {}
	for i = 1, #LOBBY do
		made[ i ] = types.BuildRegisteredType( "ZMMenuButton", { controllerIndex = type( opts ) == "table" and opts.controllerIndex or 0 } )
		if not made[ i ] or not field( made[ i ], "Label" ) then
			return
		end
	end
	menu.redje_ls_buttons = true
	local way = field( ready, "navigation" )
	local above = field( way, "up" ) or edit
	local above_up = field( field( above, "navigation" ), "up" ) or ready
	local after_ready = field( way, "down" ) or edit
	local placed, moved = pcall( lobby_moved, menu )
	moved = placed and moved or 0
	for i, button in ipairs( LOBBY ) do
		local el = made[ i ]
		el.id = "redje_ls_" .. button.id
		tell( el, "SetAnchorsAndPosition", 0, 1, 0, 1, 88, 398, button.y + moved, button.y + moved + 50 )
		lobby_write( el, button )
		lobby_press( el, button )
		tell( menu, "addElement", el )
		lobby_connect( above, above_up, el )
		above_up, above = above, el
		lobby_watch( el, button )
	end
	lobby_connect( above, above_up, ready )
	lobby_connect( ready, above, after_ready )
end

-- Runs after everything the game builds, so it has to be quick. The original always runs and its answer goes on unchanged
local LOBBY_MENU = "ZMLoadoutConfirmation"
pick.built = function( name, opts, el )
	if el and ( name == LOBBY_MENU or type( name ) ~= "string" and name == HASH[ LOBBY_MENU ] ) then
		pcall( lobby_add, el, opts )
	end
end
-- Other mods do the same. If somebody else is on top of us, or the game loaded MenuBuilder again, we go on top once more.
-- Every menu gets a mark, so nothing is added twice. Two mods that both want to be on top would pile up forever: after
-- WRAP_MAX times we stop, a mod on top of us still calls us
local WRAP_MAX = 20
pick.wraps = 0
pick.wrap = function()
	local builder = part( "MenuBuilder" )
	local original = type( builder ) == "table" and builder.BuildRegisteredType
	if type( original ) ~= "function" or original == pick.wrapper then
		return
	end
	if pick.wrapped ~= builder then
		pick.wrapped, pick.wraps = builder, 0
	end
	if pick.wraps >= WRAP_MAX then
		return
	end
	pick.wraps = pick.wraps + 1
	local function after( name, opts, el, ... )
		pick.built( name, opts, el )
		return el, ...
	end
	pick.wrapper = function( ... )
		local name, opts = ...
		return after( name, opts, original( ... ) )
	end
	builder.BuildRegisteredType = pick.wrapper
end
pcall( pick.wrap )
-- Kronos calls this when the game loads a module again. Asked once, it always runs the newest pick.wrap
local on_require = field( part( "KRONOS" ), "onRequire" )
if type( on_require ) == "function" and not pick.on_require then
	pick.on_require = true
	pcall( on_require, function()
		pcall( pick.wrap )
	end )
end
-- once per second: save what waits, and look whether the game made its tables again
local function lobby_step()
	pcall( choice_make )
	pcall( saved_write )
	if part( "MenuBuilder" ) ~= pick.wrapped then
		pcall( pick.wrap )
	end
end

-- ------------------------------------------------------------------ 7 start
-- FOV: DEFAULT gives the player back what he had himself. This looks until WIDE or EXTRA WIDE takes over; the game sets his
-- own value again at the start of a match. Not known: the normal 65
local own_fov = { half = false }
own_fov.look = function()
	local fov, scale = dvar_number( "cg_fov" ), dvar_number( "cg_fovscale" )
	if own_fov.half or not fov or not scale or fov < 30 or fov > 180 or scale < 0.1 or scale > 5 then
		return
	end
	if math.abs( fov - 110 ) < 0.01 and ( math.abs( scale - 1.1 ) < 0.01 or math.abs( scale - 1.3 ) < 0.01 ) then
		return
	end
	own_fov.fov, own_fov.scale = fov, scale
end
own_fov.back = function()
	console( string.format( "cg_fov %.5g", own_fov.fov or 65 ) )
	console( string.format( "cg_fovscale %.5g", own_fov.scale or 1 ) )
end
-- "<command> <time>" of the script goes to the console. The one that was already there is of the last match
local function console_step()
	local order = dvar( "ls_exec" ) or ""
	if MOD.order and MOD.order ~= order and order ~= "" then
		local command = order:match( "^(.-) %d+$" ) or ""
		if command == "redje_own_fov" then
			own_fov.half = false
			own_fov.back()
		else
			console( command )
			-- WIDE comes in two steps
			own_fov.half = command:match( "^cg_fov " ) ~= nil
		end
	elseif order == "" then
		own_fov.half = false
	end
	MOD.order = order
end

local function menu_step()
	rows.ticks = rows.ticks + 1
	local ticks = rows.ticks
	S.ticks = ticks
	if restart then
		restart = false
		if in_match() then
			console( "map_restart" )
		end
	end
	-- one that goes wrong may not stop the others
	pcall( rows_step )
	pcall( corner_step )
	pcall( introStep )
	pcall( mods_step, ticks )
	pcall( guard_step, ticks )
	pcall( infoStep )
	pcall( statsStep )
	if ticks % 3 == 1 and in_match() then
		-- the script wants to know that this file runs, before it asks for a restart
		if ticks % 30 == 1 and dvar( "ls_lua" ) ~= "1" then
			dvar_put( "ls_lua", "1" )
		end
		pick_answer()
		console_step()
		if ticks % 15 == 1 then
			pcall( own_fov.look )
		end
	end
	if ticks % 60 == 0 then
		lobby_step()
	end
end

beats[ 1 ] = beat_new( menu_step, function() end, true )
beats[ 2 ] = beat_new( panel.step, panel.clear, false )
MOD.stops = { panel.clear }
for _, beat in ipairs( beats ) do
	pcall( beat.check )
end
pcall( keys_listen )
