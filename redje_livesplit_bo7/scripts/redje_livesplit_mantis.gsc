#using scripts\common\utility;
#using scripts\mp\zm\maps\zm_sat_mantis\zm_sat_mantis_echo;
#using script_29f1dd8318cea141;
#using script_7c8eac47648e6881;
#using script_6f175ab567ad9495;
#using scripts\mp\loot\common_item;
#using scripts\mp\zm\systems\zm_quest;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Livesplit BO7, Paradox Junction. Links against a script of this map, so it only loads there. Only with RNG: PATCHED:
//   the three parts of the wonder weapon are always on the same spots (they follow the seed of the match, and that is fixed);
//   the Temporal Conduits work from the start and are free; the RC-XD controller is always in the garage;
//   the piano teacher comes after about 5 seconds; the music notes have a fixed order, and come back 5 seconds after a
//   wrong one; the Four Square ball always starts at the same spot; the clock starts at 0:0;
//   the Sundergat upgrade only needs the mimic, in the garden of the yellow house;
//   a Combat Axe at the grown tree and a Molotov at the fireplace, like the game does in Directed Mode.
// Locals can be lost over a wait, so everything is kept on level.lsm.
// Numbers like Q4051 below are lines of the game scripts: Q = script_29f1dd8318cea141.gsc, S = script_5159f51168e1e19a.gsc,
// K = script_7c8eac47648e6881.gsc, U = script_6f175ab567ad9495.gsc.

lsm_note_route()
{
    route = [];
    route[ route.size ] = ( 56540.8, -30920.4, -87.63 ); // 1 = S334
    route[ route.size ] = ( 57107.8, -32145.7, -84.45 ); // 2 = S331
    route[ route.size ] = ( 55433.3, -31226.9, -78.77 ); // 3 = S415
    route[ route.size ] = ( 55302.9, -32296.3, -59.36 ); // 4 = S319
    route[ route.size ] = ( 54087.8, -33108.6, -54.66 ); // 5 = S497
    route[ route.size ] = ( 53739.8, -32104, -70.66 ); // 6 = S563
    route[ route.size ] = ( 54559.8, -31415.4, -91.69 ); // 7 = S325
    route[ route.size ] = ( 55293.8, -29459.2, -79.74 ); // 8 = S328
    return route;
}

// Wait after a wrong music note: the game waits 60 s (Q4051). PATCHED: the same restore after this many ms.
lsm_note_cooldown_ms()
{
    return 5000;
}

autoexec lsm_init()
{
    level.lsm = spawnstruct();
    level.lsm.on = 0;
    nengine_store_load("livesplit_bo7", "speedrun");
    level.lsm.rng = nengine_store_get("livesplit_bo7", "rng_fish");
    if (!(level.lsm.rng === "1"))
    {
        // nothing saved yet: REAL, like the row in the pause menu says
        level.lsm.rng = "0";
    }
    if (level.lsm.rng == "0")
    {
        lsm_tw_start();
        return;
    }
    level.lsm.on = 1;
    level.saved_seed = 37;
    level.lsm.tw = 1;
    level.lsm.tw_done = 1;
    if (level.lsm.tw)
    {
        level.lsm.tw_done = 0;
        lsm_tw_start();
    }
    level.lsm.reported = 0;
    level.lsm.frames = 0;
    level.lsm.t_rc = (56628, -31516, -99.81);
    level thread lsm_watch();
    level thread lsm_rc();
    level thread lsm_piano();
    level thread lsm_notes();
    level thread lsm_ball();
    level thread lsm_clock();
    level thread lsm_tz();
    level thread lsm_items();
}

lsm_watch()
{
    level endon(#"game_ended");
    while ((!level.lsm.reported || !level.lsm.tw_done) && level.lsm.frames < 6000)
    {
        level.lsm.frames++;
        if (!level.lsm.reported)
        {
            lsm_report_step();
        }
        if (!level.lsm.tw_done && level.lsm.frames % 20 == 0)
        {
            lsm_tw_step();
        }
        waitframe();
    }
}

// ---------- Temporal Conduit right away ----------

// The conduits of the game wait for a level notify. Its name comes from the map, or from dvar hash_cae386dc274b4c2e when that
// one exists (time_travel_timewarps.gsc init, 36 and 57-72). RNG: PATCHED needs its own name there, but a dvar stays when the
// map restarts, and one that did not exist cannot be taken away again. Directed Mode only fills it when it does not exist
// (script_35efc59124dbb5db.gsc 432). So redje_ls_tw keeps what was there before us, and it stays just as long:
//   ""       nothing of ours is left: with RNG: REAL this script does nothing
//   "old x"  it was x, and it is x again as soon as the game has read it
//   "new"    it did not exist. The next match on RNG: REAL starts the conduits on the event the game would have used
// Our name in the dvar without that memory is also "new": then nobody knows what was there, and the conduits must open
// Called from autoexec, so before any init of the game
lsm_tw_start()
{
    level.lsm.tw_old = getdvar(@"redje_ls_tw");
    if (level.lsm.tw_old == "" && getdvar(@"hash_cae386dc274b4c2e") == "lsm_tw_now")
    {
        level.lsm.tw_old = "new";
        setdvar(@"redje_ls_tw", "new");
    }
    if (!level.lsm.on && level.lsm.tw_old == "")
    {
        return;
    }
    if (!level.lsm.on && getsubstr(level.lsm.tw_old, 0, 4) == "old ")
    {
        // the match before this one stopped before the game had read it
        lsm_tw_back();
        return;
    }
    if (level.lsm.tw_old == "")
    {
        level.lsm.tw_old = getdvar(@"hash_cae386dc274b4c2e");
        setdvar(@"redje_ls_tw", level.lsm.tw_old == "" ? "new" : "old " + level.lsm.tw_old);
    }
    setdvar(@"hash_cae386dc274b4c2e", "lsm_tw_now");
    level thread lsm_tw_run();
}

lsm_tw_run()
{
    level endon(#"game_ended");
    // level.timewarps is made right before the game reads the dvar, without a wait in between. The other two: no conduits here
    while (!isdefined(level.timewarps) && !istrue(level.timetravel_disabled) && !istrue(level.var_9317e385dbcadec8))
    {
        waitframe();
    }
    if (level.lsm.on && isdefined(level.timewarps))
    {
        level.timewarps.data.cost = 0;
        level.timewarps.data.cooldown = 15;
    }
    lsm_tw_back();
    if (level.lsm.on || !isdefined(level.timewarps))
    {
        return;
    }
    // RNG: REAL after RNG: PATCHED. The conduits wait for our name, so pass the event of the game on at the moment it comes
    if (isdefined(level.lsm.tw_event))
    {
        level waittill(level.lsm.tw_event);
    }
    while (!isdefined(level.timewarps.initialized))
    {
        level notify("lsm_tw_now");
        waitframe();
    }
}

// the game has read the dvar: put back what belongs there
lsm_tw_back()
{
    level.lsm.tw_old = getdvar(@"redje_ls_tw");
    if (getsubstr(level.lsm.tw_old, 0, 4) == "old ")
    {
        setdvar(@"hash_cae386dc274b4c2e", getsubstr(level.lsm.tw_old, 4));
        setdvar(@"redje_ls_tw", "");
        return;
    }
    if (getdvar(@"hash_614c73605c999a65") != "")
    {
        // Directed Mode makes this dvar and the one of the event together (430 and 432), so without us it would be there, with this
        level.lsm.tw_event = "papq_truck_keys_picked_up";
        setdvar(@"hash_cae386dc274b4c2e", level.lsm.tw_event);
        setdvar(@"redje_ls_tw", "");
        return;
    }
    bundle = getactivemapinfobundle();
    level.lsm.tw_event = bundle.timetravel.var_69993ef3301b08ec;
    if (isstring(level.lsm.tw_event))
    {
        // the same as no dvar at all
        setdvar(@"hash_cae386dc274b4c2e", level.lsm.tw_event);
    }
}

lsm_tw_step()
{
    if (!isdefined(level.timewarps) || !isdefined(level.timewarps.instances) || level.timewarps.instances.size == 0)
    {
        return;
    }
    if (!isdefined(level.timewarps.initialized))
    {
        // the conduit init waits for this event; sent again each second until it was heard
        level notify("lsm_tw_now");
        return;
    }
    if (isdefined(level.timetravel) && !istrue(level.timetravel.enabled))
    {
        utility::callsharedfunc(#"sat_timetravel", #"enable");
    }
    level.lsm.tw_base = level.timewarps.instances[0] getscriptablepartstate("base");
    if (level.lsm.tw_base != "usable")
    {
        utility::callsharedfunc(#"sat_timetravel", #"hash_a33e784c7bb751b3");
    }
    if (!isdefined(level.players) || level.players.size == 0 || level.lsm.frames < 400)
    {
        return;
    }
    level.lsm.tw_done = 1;
}

// ---------- all three parts are there: the red RNG mark ----------

lsm_report_step()
{
    if (!isdefined(level.mantis_ww_quest))
    {
        return;
    }
    level.lsm.cq = level.mantis_ww_quest.var_1e5d963acb8a335e;
    level.lsm.sq = level.mantis_ww_quest.var_1e5d943acb8a2ef8;
    level.lsm.bq = level.mantis_ww_quest.var_1e5d973acb8a3591;
    if (!isdefined(level.lsm.cq) || !isdefined(level.lsm.cq.var_59abac7fc5ba5112))
    {
        return;
    }
    if (!isdefined(level.lsm.sq) || !isdefined(level.lsm.sq.ww_part))
    {
        return;
    }
    if (!isdefined(level.lsm.bq) || !isdefined(level.lsm.bq.selected_cyst))
    {
        return;
    }
    if (!isdefined(level.players) || level.players.size == 0 || level.lsm.frames < 400)
    {
        return;
    }
    level.lsm.reported = 1;
    setdvar(@"ls_rngon", "1");
}

// RC-XD controller (remote control, after Pack-a-Punch): the game shuffles its 3 spots once and spawns at index 0;
// with RNG: PATCHED every entry becomes the garage spot next to the stock wall, also after a respawn.
lsm_rc()
{
    level endon(#"game_ended");
    level.lsm.rc_wait = 0;
    while (level.lsm.rc_wait < 7200)
    {
        if (isdefined(level.var_3d600fedb9fb047c) && isdefined(level.var_3d600fedb9fb047c.var_38b77197c6ee907c) && level.var_3d600fedb9fb047c.var_38b77197c6ee907c.size > 0)
        {
            break;
        }
        level.lsm.rc_wait++;
        wait 0.5;
    }
    if (level.lsm.rc_wait >= 7200)
    {
        return;
    }
    level.lsm.rc_list = level.var_3d600fedb9fb047c.var_38b77197c6ee907c;
    level.lsm.rc_pick = undefined;
    for (level.lsm.rc_i = 0; level.lsm.rc_i < level.lsm.rc_list.size; level.lsm.rc_i++)
    {
        if (distance(level.lsm.rc_list[level.lsm.rc_i].origin, level.lsm.t_rc) < 64)
        {
            level.lsm.rc_pick = level.lsm.rc_list[level.lsm.rc_i];
        }
    }
    if (!isdefined(level.lsm.rc_pick))
    {
        return;
    }
    level.lsm.rc_new = [];
    for (level.lsm.rc_i = 0; level.lsm.rc_i < level.lsm.rc_list.size; level.lsm.rc_i++)
    {
        level.lsm.rc_new[level.lsm.rc_i] = level.lsm.rc_pick;
    }
    level.var_3d600fedb9fb047c.var_38b77197c6ee907c = level.lsm.rc_new;
}

// Piano teacher: the game spawns her after you stay 60 s in the greenhouse backyard (future). It keeps the start time
// on struct "piano_teacher" (var_ed06a437a3433802); with RNG: PATCHED we move that start back so she comes after ~5 s.
lsm_piano()
{
    level endon(#"game_ended");
    level.lsm.pi_wait = 0;
    while (level.lsm.pi_wait < 7200 && !utility::flag("piano_teacher_teleport_to_past"))
    {
        wait 0.5;
        level.lsm.pi_wait++;
        if (!isdefined(level.lsm.pi_s))
        {
            level.lsm.pi_s = utility::getstruct("piano_teacher", "targetname");
            continue;
        }
        if (!isdefined(level.lsm.pi_s.var_ed06a437a3433802))
        {
            continue;
        }
        if (gettime() - level.lsm.pi_s.var_ed06a437a3433802 < 55000)
        {
            level.lsm.pi_s.var_ed06a437a3433802 = gettime() - 55000;
        }
    }
}

// 1+2. Music notes (Q3890-3919). The game shuffles the 8 spots (Q3894) and numbers them in the same frame (no wait in
// that function), before anybody can touch a note. Right after that (next frame), and only if no note was played yet, we
// give the spots the numbers of the route above: number (var_8ad19e0baa8daade), the board sign with that number
// (var_8fa2da1f88557039, same lookup as Q3901), the number on the note (part "base", Q3902) and the order list that the
// check reads (var_98ed75c61e984a2f, Q3987). Interactions stay on their own spot. Then the game's own marker refresh
// (function_4ef47d3c5c627fb6, also called by the mini-game scripts) so Directed points at the new number 1.
lsm_notes()
{
    level endon( #"game_ended" );
    level.lsm.nt_state = 0;
    while ( true )
    {
        if ( namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "music_notes_puzzle_completed" ) )
        {
            return;
        }
        if ( isdefined( level.var_45b8a25dc0fa23a6 ) && isdefined( level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f ) )
        {
            break;
        }
        waitframe();
    }
    lsm_notes_apply();
    if ( level.lsm.nt_state != 1 )
    {
        return;
    }
    level thread lsm_notes_cooldown();
}

lsm_notes_apply()
{
    list = level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f;
    route = lsm_note_route();
    if ( list.size != 8 || route.size != 8 )
    {
        level.lsm.nt_state = 2;
        return;
    }
    if ( isdefined( level.var_45b8a25dc0fa23a6.var_5856c7aa0b38499 ) && level.var_45b8a25dc0fa23a6.var_5856c7aa0b38499.size > 0 )
    {
        level.lsm.nt_state = 2;
        return;
    }
    if ( namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "notes_cooldown" ) )
    {
        level.lsm.nt_state = 2;
        return;
    }
    found = [];
    for ( r = 0; r < 8; r++ )
    {
        foreach ( spot in list )
        {
            if ( distance( spot.origin, route[ r ] ) < 16 )
            {
                if ( isdefined( found[ r ] ) )
                {
                    level.lsm.nt_state = 2;
                    return;
                }
                found[ r ] = spot;
            }
        }
        if ( !isdefined( found[ r ] ) )
        {
            level.lsm.nt_state = 2;
            return;
        }
        for ( k = 0; k < r; k++ )
        {
            if ( found[ k ] == found[ r ] )
            {
                level.lsm.nt_state = 2;
                return;
            }
        }
    }
    signs = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "music_note_signs" );
    newlist = [];
    for ( r = 0; r < 8; r++ )
    {
        found[ r ].var_8ad19e0baa8daade = r + 1;
        found[ r ].var_8fa2da1f88557039 = namespace_2d09656773c0c203::function_d629465dc8648c8c( r + 1, signs );
        if ( isdefined( found[ r ].var_b3094325c71b38c9 ) )
        {
            found[ r ].var_b3094325c71b38c9 function_7555d0f6ef1562a9( "base", function_ceb954994e3b72ff( r + 1 ) );
        }
        newlist[ r ] = found[ r ];
    }
    level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f = newlist;
    namespace_2d09656773c0c203::function_4ef47d3c5c627fb6();
    level.lsm.nt_state = 1;
}

// 2. After a wrong note the game resets everything, sets flag notes_cooldown and waits 60 s (Q4026-4063). PATCHED: when
// that reset is done and 5 s have passed, we do the same restore as Q4052-4062 (numbers back on, notes usable, flag off)
// plus the marker refresh the game does after the wait (Q4019). Same numbers = same route for the new attempt.
// The game's own restore still comes at 60 s; it would switch on notes that were already played in the new attempt, so
// for those we put back what the game had (part "off", not usable, as Q3968/Q3989). After the puzzle is done, the list
// is emptied once the game removed the notes (Q3639-3643), so a late restore of the game has nothing left to touch.
lsm_notes_cooldown()
{
    level endon( #"game_ended" );
    level.lsm.nt_cd = 0;
    level.lsm.nt_pend = [];
    while ( !namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "music_notes_puzzle_completed" ) )
    {
        level.lsm.nt_now = gettime();
        if ( !level.lsm.nt_cd && namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "notes_cooldown" ) )
        {
            level.lsm.nt_cd = 1;
            level.lsm.nt_fail_t = level.lsm.nt_now;
            level.lsm.nt_pend[ level.lsm.nt_pend.size ] = level.lsm.nt_now + 60000;
        }
        if ( level.lsm.nt_cd && level.lsm.nt_now - level.lsm.nt_fail_t >= lsm_note_cooldown_ms() )
        {
            level.lsm.nt_cd = 0;
            if ( namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "notes_cooldown" ) )
            {
                lsm_notes_restore();
            }
        }
        if ( level.lsm.nt_pend.size > 0 )
        {
            lsm_notes_keep_played();
            if ( level.lsm.nt_now > level.lsm.nt_pend[ 0 ] + 3000 )
            {
                level.lsm.nt_keep = [];
                for ( level.lsm.nt_i = 1; level.lsm.nt_i < level.lsm.nt_pend.size; level.lsm.nt_i++ )
                {
                    level.lsm.nt_keep[ level.lsm.nt_keep.size ] = level.lsm.nt_pend[ level.lsm.nt_i ];
                }
                level.lsm.nt_pend = level.lsm.nt_keep;
            }
        }
        waitframe();
    }
    if ( level.lsm.nt_pend.size > 0 )
    {
        // the game removes the notes right after the flag (Q3636-3643, no wait in between); wait until that is done
        waitframe();
        waitframe();
        for ( level.lsm.nt_i = 0; level.lsm.nt_i < 20 && lsm_notes_models_left(); level.lsm.nt_i++ )
        {
            waitframe();
        }
        level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f = [];
        return;
    }
}

lsm_notes_restore()
{
    foreach ( spot in level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f )
    {
        if ( isdefined( spot.var_b3094325c71b38c9 ) )
        {
            spot.var_b3094325c71b38c9 function_7555d0f6ef1562a9( "base", function_ceb954994e3b72ff( spot.var_8ad19e0baa8daade ) );
        }
        if ( isdefined( spot.interaction ) )
        {
            spot.interaction.var_f1fbc291f2430b1e = 1;
        }
    }
    level namespace_60b3bdcc70f79fc6::function_bb43e9471feff54e( "notes_cooldown" );
    namespace_2d09656773c0c203::function_4ef47d3c5c627fb6();
}

lsm_notes_keep_played()
{
    if ( !isdefined( level.var_45b8a25dc0fa23a6.var_5856c7aa0b38499 ) )
    {
        return;
    }
    foreach ( spot in level.var_45b8a25dc0fa23a6.var_5856c7aa0b38499 )
    {
        if ( isdefined( spot.interaction ) && spot.interaction.var_f1fbc291f2430b1e == 1 )
        {
            spot.interaction.var_f1fbc291f2430b1e = 0;
            if ( isdefined( spot.var_b3094325c71b38c9 ) )
            {
                spot.var_b3094325c71b38c9 function_7555d0f6ef1562a9( "base", "off" );
            }
        }
    }
}

lsm_notes_models_left()
{
    foreach ( spot in level.var_45b8a25dc0fa23a6.var_98ed75c61e984a2f )
    {
        if ( isdefined( spot.var_b3094325c71b38c9 ) )
        {
            return 1;
        }
    }
    return 0;
}

// 3. Four Square ball (Q6186-6194): the game picks 1 of the 3 "ball_start_pos" structs (S431, S458, S654) when the ball
// step starts, spawns the ball on its origin and follows its target chain to the cross (Q6308-6338). PATCHED: before that
// step, the other two structs get origin and target of S431. The game still makes its own pick; every pick is now S431.
lsm_ball()
{
    level endon( #"game_ended" );
    level.lsm.ba_t = ( 53878.5, -32302.5, 1 );
    for ( level.lsm.ba_wait = 0; level.lsm.ba_wait < 2400; level.lsm.ba_wait++ )
    {
        if ( isdefined( level.var_febb73ba168af1a3 ) )
        {
            return;
        }
        level.lsm.ba_list = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "ball_start_pos", "targetname" );
        if ( isdefined( level.lsm.ba_list ) && level.lsm.ba_list.size == 3 )
        {
            break;
        }
        wait 0.5;
    }
    if ( !isdefined( level.lsm.ba_list ) || level.lsm.ba_list.size != 3 )
    {
        return;
    }
    lsm_ball_apply();
}

lsm_ball_apply()
{
    best = undefined;
    foreach ( s in level.lsm.ba_list )
    {
        if ( distance( s.origin, level.lsm.ba_t ) < 16 )
        {
            best = s;
        }
    }
    if ( !isdefined( best ) || !isdefined( best.target ) )
    {
        return;
    }
    foreach ( s in level.lsm.ba_list )
    {
        if ( s == best )
        {
            continue;
        }
        s.origin = best.origin;
        s.target = best.target;
    }
}

// 4. Clock (K583-628): at the start the game turns both hands to a random time h:m (K614-618, K798-824: h never 1,
// m never 3) and keeps the text in var_c9edd6dd50c3f381. A time is only checked after a shot (K663, K788), so a start
// time triggers nothing by itself. PATCHED: right after that start, before any shot, both hands go back to the game's
// own 0:0 position (hour = the angle saved at K613, minute + 30 per step back), the same normalisation as K619-620, and
// the game's own reader (K737-747) must say 0 and 0; otherwise everything is put back as it was.
// One shot on the minute hand then gives 0:1 (K775-776, K664-671).
lsm_clock()
{
    level endon( #"game_ended" );
    for ( level.lsm.ck_wait = 0; level.lsm.ck_wait < 3000; level.lsm.ck_wait++ )
    {
        if ( isdefined( level.var_1afbd4d6fe9ef1fe ) && isdefined( level.var_1afbd4d6fe9ef1fe.var_c9edd6dd50c3f381 ) && isdefined( level.var_1afbd4d6fe9ef1fe.var_6d18a09fb1a59ed4 ) && isdefined( level.var_1afbd4d6fe9ef1fe.var_b05d5ab7261f1292 ) && isdefined( level.var_1afbd4d6fe9ef1fe.var_abac0a810e144f57 ) )
        {
            break;
        }
        wait 0.1;
    }
    if ( level.lsm.ck_wait >= 3000 )
    {
        return;
    }
    lsm_clock_apply();
}

lsm_clock_apply()
{
    c = level.var_1afbd4d6fe9ef1fe;
    if ( namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "clock_hand_damage_taken" ) || namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "has_set_clock_time_for_mq" ) )
    {
        return;
    }
    parts = strtok( c.var_c9edd6dd50c3f381, ":" );
    if ( parts.size != 2 )
    {
        return;
    }
    h = int( parts[ 0 ] );
    m = int( parts[ 1 ] );
    if ( h == 0 && m == 0 )
    {
        return;
    }
    old_h = c.var_6d18a09fb1a59ed4.angles;
    old_m = c.var_b05d5ab7261f1292.angles;
    c.var_6d18a09fb1a59ed4.angles = ( old_h[ 0 ], old_h[ 1 ], c.var_abac0a810e144f57 );
    c.var_b05d5ab7261f1292.angles = old_m + ( 0, 0, m * 30 );
    c.var_6d18a09fb1a59ed4 zm_sat_mantis::function_8fe7c5778fbca935();
    c.var_b05d5ab7261f1292 zm_sat_mantis::function_8fe7c5778fbca935();
    rh = c.var_6d18a09fb1a59ed4 zm_sat_mantis::function_480c03b11721dc89();
    rm = c.var_b05d5ab7261f1292 zm_sat_mantis::function_480c03b11721dc89();
    if ( rh != 0 || rm != 0 )
    {
        c.var_6d18a09fb1a59ed4.angles = old_h;
        c.var_b05d5ab7261f1292.angles = old_m;
        return;
    }
    c.var_c9edd6dd50c3f381 = function_ceb954994e3b72ff( 0 ) + ":" + function_ceb954994e3b72ff( 0 );
}

// 5. Sundergat upgrade (U = script_6f175ab567ad9495.gsc). The game spawns 1 tortured zombie per round (U138) on a random spot
// from a list of 4 (U243); the type follows the soul counter: 0 and 1 = husk, 2 = mimic, 3 = done (U30, U164, U927).
// PATCHED:
// - spot: while no tortured zombie is alive the list holds only the yellow house garden. As soon as he is there
//   (var_e96a69ca900d4223, set at the spawn, U328) the normal list is back, because the extra zombies use it too (U851).
//   The garden is chosen by position (yellow house: script_1fd3c1c0eb847e19.gsc:456-457), not by name: the zone names are
//   not in the dump with a position. zone_backyard1 is the piano garden, so this should be zone_backyard2_b_f.
// - souls: after the wonder weapon quest the counter goes to 2, so the first one is the mimic and 1 soul is enough.
//   The game itself does the rest (free round, future only, kill check, flag wwu_case_charged).
lsm_tz()
{
    level endon( #"game_ended" );
    level.lsm.tz_t = ( 57050, -31650, -125 );
    while ( !isdefined( level.var_ebfb26f91bd45893 ) || !isdefined( level.var_ebfb26f91bd45893.var_1e5d943acb8a2ef8 ) || !isdefined( level.var_ebfb26f91bd45893.var_1e5d943acb8a2ef8.var_5b9a86092022ff31 ) )
    {
        wait 0.5;
    }
    lsm_tz_find();
    while ( !namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "wwu_case_charged" ) )
    {
        lsm_tz_tick();
        wait 0.2;
    }
    level.var_ebfb26f91bd45893.var_1e5d943acb8a2ef8.var_5b9a86092022ff31 = level.lsm.tz_all;
}

lsm_tz_find()
{
    level.lsm.tz_all = level.var_ebfb26f91bd45893.var_1e5d943acb8a2ef8.var_5b9a86092022ff31;
    level.lsm.tz_garden = [];
    best = undefined;
    bestd = 1200;
    foreach ( spot in level.lsm.tz_all )
    {
        if ( !isdefined( spot ) )
        {
            continue;
        }
        d = distance( spot.origin, level.lsm.tz_t );
        if ( d < bestd )
        {
            bestd = d;
            best = spot;
        }
    }
    if ( isdefined( best ) )
    {
        level.lsm.tz_garden[ 0 ] = best;
    }
}

lsm_tz_tick()
{
    w = level.var_ebfb26f91bd45893.var_1e5d943acb8a2ef8;
    if ( isdefined( w.var_e96a69ca900d4223 ) )
    {
        w.var_5b9a86092022ff31 = level.lsm.tz_all;
        return;
    }
    if ( level.lsm.tz_garden.size == 1 )
    {
        w.var_5b9a86092022ff31 = level.lsm.tz_garden;
    }
    if ( w.var_b4aaed2635ae669d < 2 && namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "mantis_ww_quest_completed" ) )
    {
        w.var_b4aaed2635ae669d = 2;
        namespace_e5bec19a2173f137::function_f456a8cc7447551e( 2 );
    }
}

lsm_items()
{
    level endon( #"game_ended" );
    level.lsm.it_axe = 0;
    level.lsm.it_mol = 0;
    while ( !level.lsm.it_axe || !level.lsm.it_mol )
    {
        wait 1;
        lsm_items_tick();
    }
}

lsm_items_tick()
{
    if ( zm_quest::function_b0a5181ebe7bb905() )
    {
        level.lsm.it_axe = 1;
        level.lsm.it_mol = 1;
        return;
    }
    if ( namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "all_strange_firewood_collected" ) )
    {
        level.lsm.it_axe = 1;
        if ( !level.lsm.it_mol )
        {
            level.lsm.it_mol = 1;
            if ( !namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "fireplace_light_on" ) )
            {
                lsm_item_spawn( "dm_mol", "itemspawnentry:zm_sat_item_molotov" );
            }
        }
        return;
    }
    if ( level.lsm.it_axe )
    {
        return;
    }
    tree = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "future_magic_tree_pos", "targetname" );
    if ( isdefined( tree ) && isdefined( tree.var_9dc14f3b2f869aa5 ) )
    {
        level.lsm.it_axe = 1;
        lsm_item_spawn( "dm_axe", "itemspawnentry:zm_sat_item_combataxe" );
    }
}

lsm_item_spawn( spot, item )
{
    s = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( spot, "targetname" );
    if ( !isdefined( s ) )
    {
        return;
    }
    opt = common_item::function_bc5ff2958b71a708( s.origin, s.angles );
    common_item::function_57b88e025e5fb03e( item, 1, opt );
}
