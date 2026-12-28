#using scripts\common\utility;
#using scripts\common\callbacks;
#using scripts\common\math;
#using scripts\common\scripted_widgets;
#using scripts\mp\zm\systems\zm_quest;
#using scripts\mp\zm\maps\zm_sat_locust\zm_sat_locust_rej;
#using scripts\mp\zm\maps\zm_sat_locust\zm_sat_locust_util;
#using script_6d876fa941c49c7;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Totenreich only: links against the map's own scripts (robot ejection, power quest),
// so it does not load on other maps.
// Patched options (LiveSplit BO7, RNG: PATCHED):
//    - irradiated fish always on spot 1, at the latest on the first round start after the Jotunn Star
//    - after that fish is caught, the first irradiated ravagers always come at the spawn
//    - every cargo crate can hold the AA shell
//    - radio code (transmitter in Tyr's Head) always 1-1 then 1-1 (amplitude lamps - frequency lamps)
//    - opening the lab puts the Crab Lockpick at its native landing spot
//    - star puzzle in the crypt: the symbols around the lantern stand still
//    - lockpick on the lab cell door: still 3 pins, but on the easiest level
autoexec redje_totenreich_init()
{
    level thread zm_practice_main();
    level thread zm_locust_lab_lockpick_main();
}

zm_qobj( ref )
{
    if ( !isdefined( level.quest_objects ) )
    {
        return undefined;
    }
    return level.quest_objects[ ref ];
}

zm_locust_lab_lockpick_main()
{
    level endon( #"game_ended" );
    utility::flag_wait( "zone_fishery_lab_opened" );
    // Let the native door and save-restore callbacks finish setting up the lab.
    wait level.framedurationseconds;

    if ( !istrue( level.ls_practice ) || !istrue( level.ls_rng_ready ) || getdvar( @"ls_ofish" ) != "1" )
    {
        return;
    }
    // the lab is patched now, so this match keeps the red RNG
    setdvar( @"ls_rngon", "1" );
    if ( !isdefined( level.power_quest ) || utility::flag( "mq_rp_step_01_c" )
        || istrue( level.power_quest.lockpick_held ) || isdefined( zm_qobj( #"lab_lockpick" ) ) )
    {
        return;
    }

    lock = zm_qobj( #"hash_6c7f753a7756664" );
    cell = zm_qobj( #"lab_uranium_cell_door" );
    machine = zm_qobj( #"hash_f48d6a93accac874" );
    jars = zm_qobj( #"hash_2ae4cc0540a8e80b" );
    spawn_point = zm_qobj( #"hash_ec5ede4c7c6a23f9" );
    if ( !isdefined( lock ) || !isdefined( cell ) || !isdefined( machine ) || !isdefined( jars )
        || !isdefined( spawn_point ) || !isdefined( spawn_point.var_ff3f156fcd8fe422 )
        || !isdefined( level.power_quest.jars_held ) )
    {
        return;
    }
    if ( istrue( lock.completed ) || istrue( level.power_quest.var_197e94c7b715f219 )
        || level.power_quest.jars_held.size || machine.jars_placed || istrue( machine.activated )
        || istrue( machine.var_92312339e02c8408 ) || istrue( level.power_quest.var_afad28a32492da42 ) )
    {
        return;
    }

    landing = spawn_point.var_ff3f156fcd8fe422;
    if ( !isvector( landing.origin ) )
    {
        return;
    }
    params = { #spawntype: #"spawn_at_pos", #spawnorigin: landing.origin, #spawnangles: landing.angles,
        #asset: %"zmloot_sat_locust_quest_ziggy" };
    item = zm_sat_locust_util::spawn_quest_item( params );
    if ( !isdefined( item ) )
    {
        return;
    }

    zm_sat_locust_util::function_295a36ef38f5acae( #"lab_lockpick", item );
    level.ls_lab_lockpick_pending = 1;
    level callback::add( "quest_item_used", &zm_locust_lab_lockpick_used );

    // Once the key exists, block the mixing route so it cannot produce a duplicate.
    directed = zm_quest::function_b0a5181ebe7bb905();
    machine setscriptablepartstate( #"sat_zm_prop_kenton", #"unusable" );
    foreach ( jar in jars )
    {
        jar setscriptablepartstate( #"usable", #"disabled" );
        if ( directed )
        {
            jar setscriptablepartstate( #"objective", #"none" );
        }
    }
    if ( directed )
    {
        machine setscriptablepartstate( #"objective", #"none" );
        // Advance the three Directed prompts from jar collection to lockpick pickup.
        utility::flag_set( #"hash_f86abad0731a55c2" );
        utility::flag_set( #"hash_f86abbd0731a5775" );
        utility::flag_set( #"hash_f86abcd0731a5928" );
        level thread utility::callsharedfunc( #"locust_dm", #"hash_2105e0b9cf6e1f5b" );
    }
}

zm_locust_lab_lockpick_used( params )
{
    if ( !istrue( level.ls_lab_lockpick_pending ) || !isdefined( params.bundle ) || !isdefined( params.player )
        || params.bundle.scriptable != %"zmloot_sat_locust_quest_ziggy" )
    {
        return;
    }
    lock = zm_qobj( #"hash_6c7f753a7756664" );
    if ( !isdefined( lock ) || istrue( lock.completed ) )
    {
        return;
    }

    level.ls_lab_lockpick_pending = 0;
    zm_sat_locust_util::function_63a23256772ea1b9( params.player );
    zm_quest::function_b57dfe9625966b0b( #"hash_570d84750250b155", 0, #"crab_lockpick", 1 );
    zm_quest::show_splash_item_picked_up( #"hash_570d84750250b155", #"crab_lockpick", 1, params.player );
    level.power_quest.lockpick_held = 1;
    lock setscriptablepartstate( #"misc_puzzles_lockpick_interact", #"usable_no_hint" );
    if ( zm_quest::function_b0a5181ebe7bb905() )
    {
        utility::flag_set( #"hash_f86abdd0731a5adb" );
        level thread utility::callsharedfunc( #"locust_dm", #"hash_2105e0b9cf6e1f5b" );
    }
}

zm_practice_main()
{
    level endon( #"game_ended" );
    level.zmp_wait = 0;
    while ( !isdefined( level.ls_practice ) && level.zmp_wait < 900 )
    {
        level.zmp_wait++;
        wait 0.1;
    }
    if ( !isdefined( level.ls_practice ) )
    {
        return;
    }
    // the pause menu choices are loaded once a player is in (redje_livesplit.gsc run_prepare)
    level.zmp_wait = 0;
    while ( !isdefined( level.ls_rng_ready ) && level.zmp_wait < 1200 )
    {
        level.zmp_wait++;
        wait 0.1;
    }
    level.zmp = spawnstruct();
    // each fix on or off from the pause menu (Livesplit BO7, redje_livesplit.gsc); read once at the start of the match,
    // only the crate follows the menu live
    level.zmp.on_fish = getdvar( @"ls_ofish" ) == "1";
    level.zmp.on_rav = getdvar( @"ls_orav" ) == "1";
    level.zmp.on_pyre = getdvar( @"ls_opyre" ) == "1";
    level.zmp.on_radio = getdvar( @"ls_oradio" ) == "1";
    // no row of its own: follows RNG: PATCHED (ls_ofish), same dvar as the Crab Lockpick
    level.zmp.on_stars = getdvar( @"ls_ofish" ) == "1";
    level.zmp.stars_told = 0;
    level.zmp.on_lock = getdvar( @"ls_ofish" ) == "1";
    level.zmp.lock_done = 0;
    level.zmp.lock_sent = 0;
    level.zmp.rngon = 0;
    level.zmp.fish_ordered = 0;
    level.zmp.fish_forced = 0;
    level.zmp.guard = 0;
    level.zmp.round_seen = -1;
    level.zmp.round_at = 0;
    level.zmp.rav_set = 0;
    level.zmp.rav_done = 0;
    level.zmp.crate_applied = "0";
    level.zmp.radio_done = 0;
    level.zmp.pyre_checked = 0;
    if ( !level.zmp.on_pyre )
    {
        level.zmp.pyre_checked = 1;
    }
    if ( !level.zmp.on_radio )
    {
        level.zmp.radio_done = 1;
    }
    if ( !level.zmp.on_rav )
    {
        level.zmp.rav_done = 1;
    }
    // compass order: for symbol 1, 2 and 3 the pyre nearest to these map points (x, y), around the spawn and Tyr's Head:
    // Eidskallen Market, above Pack-a-Punch, Tyr's Foot.
    level.zmp.pyre_route = [ ( 6400, 6350, 0 ), ( 2050, 6900, 0 ), ( -1050, 8450, 0 ) ];
    if ( level.zmp.on_stars )
    {
        level thread zm_practice_stars_main();
    }
    while ( true )
    {
        zm_practice_lock_tick();
        zm_practice_fish_tick();
        zm_practice_ravager_tick();
        zm_practice_crate_tick();
        zm_practice_radio_tick();
        zm_practice_pyre_tick();
        zm_practice_rngon();
        wait 0.25;
    }
}

// the game shuffles fish spots 1, 4 and 9 at the start and uses the first: spot 1 is put first.
// After the Jotunn Star the game rolls for the fish at every round start (round*(round+1)/2 percent).
// On the first round start after the Jotunn Star: if the game's roll missed, the fish is shown on spot 1 anyway.
// The game's own roll then stays armed; if it hits on a later round start it would light the same spot again,
// so that one re-light is undone.
zm_practice_fish_tick()
{
    if ( !level.zmp.on_fish )
    {
        return;
    }
    spots = zm_qobj( #"hash_e14c6ea2335d2754" );
    if ( !isdefined( spots ) )
    {
        return;
    }
    if ( !level.zmp.fish_ordered )
    {
        level.zmp.fish_ordered = 1;
        level.zmp.order = [];
        foreach ( s in spots )
        {
            if ( isdefined( s.idx ) && s.idx == 1 )
            {
                level.zmp.order[ level.zmp.order.size ] = s;
            }
        }
        foreach ( s in spots )
        {
            if ( !isdefined( s.idx ) || s.idx != 1 )
            {
                level.zmp.order[ level.zmp.order.size ] = s;
            }
        }
        level.quest_objects[ #"hash_e14c6ea2335d2754" ] = level.zmp.order;
        if ( isdefined( level.power_quest ) )
        {
            level.power_quest.var_e29658758f888ffd = 0;
        }
        return;
    }
    if ( !isdefined( level.fishing_struct ) || !isdefined( level.power_quest ) || !isdefined( level.round_number ) )
    {
        return;
    }
    if ( level.zmp.round_seen != level.round_number )
    {
        level.zmp.round_seen = level.round_number;
        level.zmp.round_at = gettime();
    }
    if ( level.zmp.fish_forced )
    {
        zm_practice_fish_reroll_guard();
        return;
    }
    if ( istrue( level.fishing_struct.var_cbec9bf7ad43437e ) )
    {
        // the game rolled the fish itself (on spot 1): its roll is now finished
        level.zmp.fish_forced = 1;
        return;
    }
    if ( !isdefined( level.zmp.jotunn_round ) )
    {
        if ( zm_quest::is_quest_complete( #"hash_709d77ab2b2005c5" ) )
        {
            level.zmp.jotunn_round = level.round_number;
        }
        return;
    }
    // first round start after the Jotunn Star; give the game's own roll a second first
    if ( level.round_number > level.zmp.jotunn_round && gettime() - level.zmp.round_at > 1000 )
    {
        level.zmp.fish_forced = 1;
        level.zmp.guard = 1;
        level.power_quest.var_e29658758f888ffd = 0;
        namespace_7acb35c452673b3::function_5826c8ca68de9fc1();
        level.zmp.g_idx = 0;
        level.zmp.g_on = 1;
    }
}

// after a forced fish: a re-light of the same spot right at a round start comes from the game's leftover roll
zm_practice_fish_reroll_guard()
{
    if ( !level.zmp.guard )
    {
        return;
    }
    if ( utility::flag( "mq_rp_step_01_b" ) )
    {
        level.zmp.guard = 0;
        return;
    }
    spots = zm_qobj( #"hash_e14c6ea2335d2754" );
    idx = level.power_quest.var_e29658758f888ffd;
    if ( !isdefined( idx ) || !isdefined( spots[ idx ] ) || !isdefined( spots[ idx ].scriptable ) )
    {
        return;
    }
    on = 0;
    if ( spots[ idx ].scriptable getscriptablepartstate( "vfx" ) == "enabled_irradiated" )
    {
        on = 1;
    }
    if ( on && !level.zmp.g_on && idx == level.zmp.g_idx && gettime() - level.zmp.round_at < 3000 )
    {
        spots[ idx ].scriptable setscriptablepartstate( #"vfx", #"disabled" );
        spots[ idx ].scriptable.active_fish = 0;
        level.zmp.guard = 0;
        on = 0;
    }
    level.zmp.g_idx = idx;
    level.zmp.g_on = on;
}

// after the fish is caught the game sorts the first ravager spots by distance to the catch and picks one of the two
// closest (spot 1: spawn or Melee Macchiato). Until the first ravager is out, only the spot nearest the spawn is offered.
zm_practice_ravager_tick()
{
    if ( level.zmp.rav_done || !isdefined( level.power_quest ) || !isdefined( level.power_quest.var_9ce2644b06c95783 ) )
    {
        return;
    }
    locs = zm_qobj( #"hash_b7b3993133f11424" );
    if ( !isdefined( locs ) )
    {
        return;
    }
    if ( !level.zmp.rav_set )
    {
        level.zmp.rav_set = 1;
        level.zmp.rav_orig = locs;
        level.zmp.rav_best = undefined;
        level.zmp.rav_bestd = 0;
        foreach ( l in locs )
        {
            d = distance2d( l.origin, ( 3873, -465, 0 ) );
            if ( !isdefined( level.zmp.rav_best ) || d < level.zmp.rav_bestd )
            {
                level.zmp.rav_best = l;
                level.zmp.rav_bestd = d;
            }
        }
        if ( isdefined( level.zmp.rav_best ) )
        {
            level.quest_objects[ #"hash_b7b3993133f11424" ] = [ level.zmp.rav_best ];
        }
        return;
    }
    if ( isdefined( zm_qobj( #"quest_ravager" ) ) )
    {
        level.quest_objects[ #"hash_b7b3993133f11424" ] = level.zmp.rav_orig;
        level.zmp.rav_done = 1;
    }
}

// cargo crates: the note picks which crate holds the AA shell; with the option on every crate holds it
// (the original contents are kept and put back when the option is turned off)
zm_practice_crate_tick()
{
    crates = zm_qobj( #"hash_66bc71bf51846d35" );
    if ( !isdefined( crates ) )
    {
        return;
    }
    want = getdvar( @"ls_ocrate" );
    if ( want != "1" )
    {
        want = "0";
    }
    if ( want == level.zmp.crate_applied )
    {
        return;
    }
    level.zmp.crate_applied = want;
    foreach ( crate in crates )
    {
        if ( isdefined( crate ) )
        {
            if ( !isdefined( crate.zmp_orig ) )
            {
                crate.zmp_orig = crate.contents;
            }
            if ( want == "1" )
            {
                crate.contents = "shell";
            }
            else
            {
                crate.contents = crate.zmp_orig;
            }
        }
    }
}

// radio code: the game picks 2 codes (amplitude 1-7, frequency 1-8), shows them with the lamps in Tyr's Head
// and checks the puzzle against cypher_keys. Set once, before the first code is solved.
zm_practice_radio_tick()
{
    if ( level.zmp.radio_done )
    {
        return;
    }
    puzzle = zm_qobj( #"radio_tower_puzzle" );
    if ( !isdefined( puzzle ) || !isdefined( puzzle.cypher_keys ) )
    {
        return;
    }
    level.zmp.radio_done = 1;
    if ( isdefined( puzzle.solved_count ) && puzzle.solved_count > 0 )
    {
        return;
    }
    puzzle.var_c60823282e971ebb = [ 1, 1 ];
    puzzle.var_dd4ec9a0e7aabfe3 = [ 1, 1 ];
    level.zmp.keys = [];
    for ( level.zmp.k = 0; level.zmp.k < 2; level.zmp.k++ )
    {
        level.zmp.key = spawnstruct();
        level.zmp.key.amp = math::lerp_fraction( 1, 7, puzzle.var_c60823282e971ebb[ level.zmp.k ] );
        level.zmp.key.freq = math::lerp_fraction( 1, 8, puzzle.var_dd4ec9a0e7aabfe3[ level.zmp.k ] );
        level.zmp.keys[ level.zmp.keys.size ] = level.zmp.key;
    }
    puzzle.cypher_keys = level.zmp.keys;
}

// compass step: the compass shows 3 symbols, the pyres holding them must be hit in that order.
// With a route set, the compass order becomes the symbols of those 3 spots, and those 3 plus 2 decoys are the pyres shown.
// Only before the step starts (no pyre lit, code_index 0).
zm_practice_pyre_tick()
{
    if ( level.zmp.pyre_checked )
    {
        return;
    }
    pyres = zm_qobj( #"hash_fe8af74b7a14db1e" );
    compass = zm_qobj( #"hash_e254894438a37f89" );
    if ( !isdefined( pyres ) || !isdefined( compass ) || !isdefined( compass.full_code ) )
    {
        return;
    }
    level.zmp.pyre_checked = 1;
    if ( level.zmp.pyre_route.size != 3 || ( isdefined( compass.code_index ) && compass.code_index > 0 ) )
    {
        return;
    }
    level.zmp.pt = [];
    foreach ( spot in level.zmp.pyre_route )
    {
        level.zmp.best = undefined;
        level.zmp.bestd = 0;
        foreach ( pyre in pyres )
        {
            if ( isdefined( pyre.code ) && !arraycontains( level.zmp.pt, pyre ) )
            {
                level.zmp.d = distance2d( pyre.origin, spot );
                if ( !isdefined( level.zmp.best ) || level.zmp.d < level.zmp.bestd )
                {
                    level.zmp.best = pyre;
                    level.zmp.bestd = level.zmp.d;
                }
            }
        }
        if ( isdefined( level.zmp.best ) )
        {
            level.zmp.pt[ level.zmp.pt.size ] = level.zmp.best;
        }
    }
    if ( level.zmp.pt.size != 3 )
    {
        return;
    }
    level.zmp.code = [];
    level.zmp.shown = [];
    foreach ( pyre in level.zmp.pt )
    {
        level.zmp.code[ level.zmp.code.size ] = pyre.code;
        level.zmp.shown[ level.zmp.shown.size ] = pyre;
    }
    // 2 decoys: other pyres, not targets
    level.zmp.decoys = 0;
    foreach ( pyre in array_randomize_copy( pyres ) )
    {
        if ( level.zmp.decoys < 2 && !arraycontains( level.zmp.pt, pyre ) )
        {
            level.zmp.shown[ level.zmp.shown.size ] = pyre;
            level.zmp.decoys++;
        }
    }
    compass.full_code = level.zmp.code;
    compass.code_index = 0;
    compass.pyres = level.zmp.shown;
}

array_randomize_copy( arr )
{
    return arrayrandomize( arraycopy( arr ) );
}

// star puzzle in the crypt (quest step solve_lantern, between flags ww_step_03_a and ww_step_03_b): the game places the
// symbols around the lantern and then turns them on a circle; outside their quarter they are switched off.
// Here every symbol stays where it appeared. The game's own stop signal for that circle is used (interrupt_circle_move);
// the code, the catching, the wall and the reset after a mistake stay the game's own.
zm_practice_stars_main()
{
    level endon( #"game_ended" );
    level endon( #"ww_step_03_b" );
    if ( utility::flag( "ww_step_03_b" ) )
    {
        return;
    }
    utility::flag_wait( "ww_step_03_a" );
    while ( !utility::flag( "ww_step_03_b" ) )
    {
        zm_practice_stars_tick();
        waitframe();
    }
}

// The game makes a new list with new symbols after every catch and every reset, so the list is read again each frame.
// Nothing is written while a symbol is already in its place.
zm_practice_stars_tick()
{
    stars = zm_qobj( #"hash_c98526cdf85af191" );
    lantern = zm_qobj( #"hash_90013a88c1591def" );
    if ( !isdefined( stars ) || !isdefined( lantern ) )
    {
        return;
    }
    foreach ( star in stars )
    {
        if ( !isdefined( star.object ) )
        {
            continue;
        }
        if ( !isdefined( star.zmp_home ) )
        {
            star.zmp_home = zm_practice_star_home( star, lantern.origin );
        }
        if ( distance2d( star.object.origin, star.zmp_home ) > 0.5 )
        {
            star.object notify( #"interrupt_circle_move" );
            star.object dontinterpolate();
            star.object.origin = star.zmp_home;
        }
    }
}

// the spot on the wall circle at the angle where the symbol appeared, kept at least 1 degree inside its quarter (20-65, 110-155, 200-245, 290-335):
// a symbol that stands still right on the edge could otherwise stay switched off
zm_practice_star_home( star, center )
{
    angles = vectortoangles( star.origin - center );
    yaw = angles[ 1 ];
    safe = yaw;
    foreach ( low in [ 20, 110, 200, 290 ] )
    {
        if ( yaw > low - 2 && yaw < low + 1 )
        {
            safe = low + 1;
        }
        else if ( yaw > low + 44 && yaw < low + 47 )
        {
            safe = low + 44;
        }
    }
    // on the wall circle (radius 300), where the game shows them while they turn, at the angle they appeared
    radius = 300;
    return ( center[ 0 ] + cos( safe ) * radius, center[ 1 ] + sin( safe ) * radius, star.origin[ 2 ] );
}

// lockpick on the lab cell door: the game opens it with 3 pins on level 2 ("hard"), fixed in its own script.
// The game limits every screen field to the highest value known for that field, right before it is sent. For the
// difficulty of this one screen that limit is put on 0 (easy), so the screen opens on easy. Nothing of the lock is touched.
zm_practice_lock_tick()
{
    if ( !level.zmp.on_lock )
    {
        return;
    }
    if ( !level.zmp.lock_done )
    {
        zm_practice_lock_limit();
    }
    zm_practice_lock_check();
}

zm_practice_lock_limit()
{
    if ( !isdefined( level.scripted_widgets ) || !isdefined( level.scripted_widgets.widget_types ) )
    {
        return;
    }
    widget = level.scripted_widgets.widget_types[ hashcat( %"scriptedwidget:", "scripted_widget_lockpick" ) ];
    if ( !isdefined( widget ) )
    {
        return;
    }
    // same order as the game: the screen's own layout, else the one of its archetype
    layout = widget.data_layout;
    if ( !isdefined( layout ) && isdefined( widget.archetype ) )
    {
        layout = level.scripted_widgets.archetypes[ widget.archetype ];
    }
    if ( !isdefined( layout ) || !isdefined( layout.fields ) )
    {
        return;
    }
    field = layout.fields[ getxhash( "difficulty" ) ];
    if ( !isdefined( field ) || !isdefined( field.max_value ) )
    {
        return;
    }
    field.max_value = 0;
    level.zmp.lock_done = 1;
}

// While the lockpick screen is open: read back which difficulty it really has.
// Not 0 (the limit did not work) = send the game's own 4 fields once more with difficulty 0, once per opening.
zm_practice_lock_check()
{
    player = zm_qobj( #"hash_f461616130a30415" );
    if ( !isdefined( player ) || !isplayer( player ) || !player scripted_widgets::is_active( "lockpick" ) )
    {
        level.zmp.lock_sent = 0;
        return;
    }
    now = player scripted_widgets::function_1cbc8727b7beb808( "lockpick", [ "difficulty" ] );
    if ( !isdefined( now ) || !isdefined( now[ "difficulty" ] ) )
    {
        return;
    }
    if ( now[ "difficulty" ] == 0 )
    {
        return;
    }
    if ( level.zmp.lock_sent || !isdefined( level.lockpicking ) )
    {
        return;
    }
    level.zmp.lock_sent = 1;
    fields = [];
    fields[ "difficulty" ] = 0;
    fields[ "pins" ] = 3;
    fields[ "allow_exit" ] = 1;
    fields[ "control_type" ] = level.lockpicking.control_type;
    player scripted_widgets::function_dd7a63eea5bde0dc( "lockpick", fields, 1 );
}

// Once any fix was active the watermark shows RNG until the match is over. Never back to "0" here
zm_practice_rngon()
{
    if ( level.zmp.rngon )
    {
        return;
    }
    if ( level.zmp.on_fish || level.zmp.on_rav || level.zmp.on_pyre || level.zmp.on_radio || level.zmp.on_stars || level.zmp.on_lock || getdvar( @"ls_ocrate" ) == "1" )
    {
        level.zmp.rngon = 1;
        setdvar( @"ls_rngon", "1" );
    }
}
