#using scripts\common\utility;
#using scripts\common\callbacks;
#using scripts\mp\zm\systems\zm_round_accelerant;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Livesplit BO7: the pause menu row RAMPAGE INDUCER. It uses the functions of the game itself (zm_round_accelerant).
// Based on the Rampage toggle from the Vega mod (vega_menu\scripts\zm_rampage_toggle.gsc), credit to its maker.
// The choice is kept in kronos\redje_rampage\rampage.json. When the game changes it (the machine on the map, exfil), the row
// follows, and that is not saved.

#namespace redje_livesplit_rampage;

autoexec redje_rampage_init()
{
    // the row is not in the pause menu now, so the option is off: nothing starts, also when On was saved before
    level.redje_rp_in_use = 0;
    if ( !utility::iszm() || !level.redje_rp_in_use )
    {
        return;
    }
    // Lua can only write a dvar the GSC created first; it starts at the saved choice (Off if nothing saved)
    nengine_store_load( "redje_rampage", "rampage" );
    level.redje_rp_saved = nengine_store_get( "redje_rampage", "on" );
    if ( !( level.redje_rp_saved === "1" ) )
    {
        level.redje_rp_saved = "0";
    }
    setdvar( @"redje_rampage", level.redje_rp_saved );
    level thread redje_rampage_main();
}

redje_rampage_main()
{
    level endon( #"game_ended" );
    level.redje_rp = spawnstruct();
    level.redje_rp.last = level.redje_rp_saved;
    level.redje_rp.saved = level.redje_rp_saved;
    // saved On: apply it as soon as the map is ready (below)
    level.redje_rp.pending = level.redje_rp_saved == "1";
    while ( true )
    {
        wait 0.25;
        level.redje_rp.v = getdvar( @"redje_rampage" );
        if ( level.redje_rp.v != "0" && level.redje_rp.v != "1" )
        {
            continue;
        }
        if ( level.redje_rp.v != level.redje_rp.last )
        {
            // pressed in the pause menu
            level.redje_rp.last = level.redje_rp.v;
            level.redje_rp.pending = 1;
            // remember the choice: only here, once per press, and only if it differs from what is saved
            if ( level.redje_rp.v != level.redje_rp.saved )
            {
                level.redje_rp.saved = level.redje_rp.v;
                nengine_store_load( "redje_rampage", "rampage" );
                nengine_store_set( "redje_rampage", "on", level.redje_rp.v );
                nengine_store_save( "redje_rampage", "rampage" );
            }
        }
        if ( level.redje_rp.pending )
        {
            if ( utility::flag( "exfil_active" ) )
            {
                // exfil turns it off anyway (zm_exfil_started callback): drop the choice
                level.redje_rp.pending = 0;
            }
            else if ( !utility::flag( "zm_vote_active" ) && utility::flag_exist( "scriptables_ready" ) && utility::flag( "scriptables_ready" ) )
            {
                // a vote (machine or exfil) is running, or the map is not ready yet (match start): try again later
                level.redje_rp.pending = 0;
                redje_rampage_apply( level.redje_rp.last == "1" );
            }
        }
        if ( !level.redje_rp.pending )
        {
            // follow the game when it changed another way
            level.redje_rp.real = "0";
            if ( isdefined( level.s_rampage ) && level utility::flag( "rampage_inducer_activated" ) )
            {
                level.redje_rp.real = "1";
            }
            if ( level.redje_rp.real != level.redje_rp.last )
            {
                level.redje_rp.last = level.redje_rp.real;
                setdvar( @"redje_rampage", level.redje_rp.real );
            }
        }
    }
}

redje_rampage_apply( want )
{
    if ( !isdefined( level.s_rampage ) )
    {
        if ( !want )
        {
            return;
        }
        // the game's own machine: start it like a map that has it on (Vega does the same)
        if ( isdefined( utility::getstruct( "round_accelerant", "targetname" ) ) )
        {
            // the game reads this at every match start: left on 1, the next match has the machine too, also with this row off.
            // init reads it before its first wait (zm_round_accelerant.gsc 24), so it can go back right after
            level.redje_rp.was = getdvar( @"enable_rampage_inducer" );
            setdvar( @"enable_rampage_inducer", 1 );
            zm_round_accelerant::init_round_accelerant();
            setdvar( @"enable_rampage_inducer", level.redje_rp.was == "" ? "0" : level.redje_rp.was );
            level.redje_rp.waits = 0;
            while ( !isdefined( level.s_rampage ) && level.redje_rp.waits < 100 )
            {
                level.redje_rp.waits++;
                wait 0.1;
            }
        }
        // no machine on this map: an empty stand-in so set_round_accelerant works
        if ( !isdefined( level.s_rampage ) )
        {
            redje_rampage_stub();
        }
    }
    if ( want )
    {
        if ( level utility::flag( "rampage_inducer_activated" ) )
        {
            return;
        }
        zm_round_accelerant::set_round_accelerant( 1 );
    }
    else
    {
        if ( !level utility::flag( "rampage_inducer_activated" ) )
        {
            return;
        }
        zm_round_accelerant::set_round_accelerant( 0 );
    }
    // keep the machine's own state in step (as on_interact_round_accelerant does)
    if ( isdefined( level.s_rampage.interact ) )
    {
        level.s_rampage.interact.var_762f5d19a53f7c0 = want;
    }
}

redje_rampage_stub()
{
    level.s_rampage = spawnstruct();
    level.s_rampage.var_68f8b6d59d9f3560 = 0;
    level.s_rampage.var_e06b5c72f9591a0f = 0;
    level.s_rampage.n_round_count = 0;
    // same guard as vega_menu, so the callbacks are never added twice
    if ( istrue( level.rampage_toggle_hooked ) )
    {
        return;
    }
    level.rampage_toggle_hooked = 1;
    level callback::add( "on_zombie_ai_spawned", &zm_round_accelerant::function_691eb243fc280e3e );
    level callback::add( "zm_exfil_started", &zm_round_accelerant::deactivate_rampage_inducer );
}
