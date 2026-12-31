// Livesplit BO7 by Redouan B
// In-game timer, splits, records and ghost for Black Ops 7 Zombies on Kronos.
// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
//
// Where things are:
//   start and pause menu rows     boot, rows_*
//   a run                         run_main -> run_prepare -> run_begin -> run_step -> run_finish
//   what counts as a split        split_reached
//   real time                     clock_now, run_clock
//   REAL TIME or GAME TIME        pick_*, run_category, run_now
//   what the Lua draws            panel_* (timer panel), stats_*, ghost_*, sub_*
//   Rex Infernus boss rush        rush_*
//
// The run itself lives in level.ls_run (called "sr" below). Records are in kronos\livesplit_bo7\speedrun.json, those of
// GAME TIME in kronos\redje_livesplit_gt\speedrun.json (run.book). They never go through each other.
// Locals can be lost over a wait, so anything that has to survive one is kept on level.ls_run or a struct.
#using scripts\common\utility;
#using scripts\common\values;
#using scripts\common\callbacks;
#using scripts\mp\zm\systems\zm_quest;

#namespace redje_livesplit;

autoexec boot()
{
    if ( !utility::iszm() )
    {
        return;
    }
    if ( isdefined( level.ls_booted ) )
    {
        level thread boot_twice();
        return;
    }
    level.ls_booted = 1;
    // the RNG scripts only do something next to this mod
    level.ls_practice = 1;
    level.ls_timer_run = 1;
    boot_dvars();
    level callback::add( #"player_spawned", &player_spawned );
    level thread run_main();
    level thread panel_bridge();
}

function boot_twice()
{
    wait 20;
    iprintlnbold( "^1Livesplit BO7 is loaded twice. ^7Keep one version enabled in Kronos." );
}

function player_spawned( params )
{
    if ( isdefined( self ) )
    {
        self.ls_spawned = 1;
    }
}

// The Lua can only write a dvar that a script made first, so every dvar of this mod is made here.
function boot_dvars()
{
    // empty at the start of every match
    names = [ @"ls_lua", @"ls_exec", @"ls_ptimer", @"ls_pgums", @"ls_paction", @"ls_pshow", @"ls_pmode", @"ls_pfov",
        @"ls_splice", @"ls_glocke", @"ls_stats", @"ls_tonly_next", @"ls_tonly_saved", @"ls_br_break",
        @"ls_orrery", @"ls_kowakujo", @"ls_kowakujo2", @"redje_ls_round_enemies", @"redje_ls_pick", @"redje_ls_clock",
        @"redje_ls_start" ];
    foreach ( name in names )
    {
        setdvar( name, "" );
    }
    // off until something turns them on: the red RNG mark (RNG scripts), a map without splits, the zombie counter
    names = [ @"ls_rngon", @"redje_ls_no_splits", @"redje_ls_counter_available" ];
    foreach ( name in names )
    {
        setdvar( name, "0" );
    }
    // these outlive a map restart: only filled when they are new. run_prepare puts the saved choices in them
    rows = rng_rows();
    foreach ( row in rows )
    {
        boot_default( row[ 1 ], "0" );
    }
    boot_default( @"ls_pghost", "1" );
    // game settings that must be at their normal value
    setdvar( @"hash_3c05d1d16d772c9e", -1 );
    setdvar( @"hash_8054c9327575fd95", 0 );
    setdvar( @"redje_ls_enemy_counter", "1" );
    setdvar( @"redje_ls_counter_epoch", "" + ( getdvarint( @"redje_ls_counter_epoch", 0 ) + 1 ) );
}

function boot_default( name, value )
{
    if ( getdvar( name ) == "" )
    {
        setdvar( name, value );
    }
}

// ---------------------------------------------------------------- store: kronos\livesplit_bo7\speedrun.json
function store_read( key )
{
    nengine_store_load( "livesplit_bo7", "speedrun" );
    return nengine_store_get( "livesplit_bo7", key );
}

function store_keep( key, value )
{
    nengine_store_load( "livesplit_bo7", "speedrun" );
    nengine_store_set( "livesplit_bo7", key, value );
    nengine_store_save( "livesplit_bo7", "speedrun" );
}

// the same for records: book is the folder of the category
function book_read( book, key )
{
    nengine_store_load( book, "speedrun" );
    return nengine_store_get( book, key );
}

function book_keep( book, key, value )
{
    nengine_store_load( book, "speedrun" );
    nengine_store_set( book, key, value );
    nengine_store_save( book, "speedrun" );
}

// a saved choice, or the first one of the list when nothing usable was saved
function store_choice( key, choices )
{
    level.ls_choice = store_read( key );
    foreach ( choice in choices )
    {
        if ( level.ls_choice === choice )
        {
            return choice;
        }
    }
    return choices[ 0 ];
}

// split times "ms,ms,..." of a record. Another number of splits than the run has = made for other splits: not used.
// Without an end time above 0 it is no record either. A 0 at an earlier split is fine: a split without a time
function store_times( book, key, amount )
{
    level.ls_times_in = book_read( book, key );
    level.ls_times_out = [];
    if ( isdefined( level.ls_times_in ) )
    {
        foreach ( ms in strtok( level.ls_times_in, "," ) )
        {
            level.ls_times_out[ level.ls_times_out.size ] = int( ms );
        }
    }
    if ( key == "zm_sat_mantis" && amount == 7 && level.ls_times_out.size == 6 )
    {
        // Paradox had 6 splits in version 1.0.7. Chalk, Sundergat, Boss enter and the end are still the same moments,
        // the three splits in between are new: no time
        old = level.ls_times_out;
        level.ls_times_out = [ old[ 0 ], old[ 1 ], 0, 0, 0, old[ 4 ], old[ 5 ] ];
    }
    if ( level.ls_times_out.size == amount && amount > 0 && level.ls_times_out[ amount - 1 ] > 0 )
    {
        return level.ls_times_out;
    }
    return [];
}

// ---------------------------------------------------------------- the pick of Confirm Loadout
// REAL TIME: the timer runs on while the game is paused. GAME TIME: it waits, and that is another category with its own
// records. The Lua writes "rt" or "gt" (or "-": nobody ever picked) in redje_ls_pick as soon as this match runs. It is
// read once, before the run is made, so it cannot change in a match. No answer: what the button said (redje_ls_choice),
// the last pick, or REAL TIME. The clock it became goes back to redje_ls_choice, so the button knows it after this match.
function pick_load()
{
    if ( getdvar( @"redje_ls_pick" ) == "" )
    {
        // the RNG scripts may not wait for this
        rng_start();
        no_splits_early();
        level.ls_rng_ready = 1;
        level.redje_ls_pick_wait = 0;
        while ( getdvar( @"redje_ls_pick" ) == "" && level.redje_ls_pick_wait < 200 )
        {
            level.redje_ls_pick_wait++;
            wait 0.05;
        }
    }
    level.redje_ls_pick = strtok( getdvar( @"redje_ls_pick" ) + "," + getdvar( @"redje_ls_choice", "" ), "," );
    nengine_store_load( "redje_livesplit", "settings" );
    level.redje_ls_timer = nengine_store_get( "redje_livesplit", "timer" );
    if ( !( level.redje_ls_timer === "gt" ) )
    {
        level.redje_ls_timer = "rt";
    }
    if ( level.redje_ls_pick.size > 0 && ( level.redje_ls_pick[ 0 ] == "rt" || level.redje_ls_pick[ 0 ] == "gt" )
        && level.redje_ls_pick[ 0 ] != level.redje_ls_timer )
    {
        level.redje_ls_timer = level.redje_ls_pick[ 0 ];
        nengine_store_set( "redje_livesplit", "timer", level.redje_ls_timer );
        nengine_store_save( "redje_livesplit", "settings" );
    }
    level.redje_ls_game_time = level.redje_ls_timer == "gt";
    setdvar( @"redje_ls_choice", level.redje_ls_timer );
    setdvar( @"redje_ls_clock", level.redje_ls_timer );
}

// Everything a run has to know about its category: its clock, and where its records are (.book, and .map_key in the names)
function run_category( run, game_time )
{
    run.game_time = game_time;
    run.book = "livesplit_bo7";
    run.map_key = run.map;
    if ( game_time )
    {
        run.book = "redje_livesplit_gt";
        run.map_key = run.map + "_gt";
    }
    run.run_map_key = run.map_key;
    if ( isdefined( run.start ) )
    {
        // MODE changed before the first split
        run_from_first_step( run );
    }
    setdvar( @"redje_ls_clock", game_time ? "gt" : "rt" );
}

function run_from_first_step( run )
{
    run.start = istrue( run.game_time ) ? run.first_game : run.first_step;
}

// the time now on the clock of this run. The real clock is always asked, so it goes on counting for a boss rush
function run_now( run )
{
    now = clock_now();
    if ( istrue( run.game_time ) )
    {
        return gettime();
    }
    return now;
}

// ---------------------------------------------------------------- time
// Runs are in real time, but gettime() waits while the game is paused. The Lua writes the clock of the PC to ls_rt,
// and what that one gains on the game is added here. ls_rtq is 1 for a precise clock; a clock in whole seconds only
// counts when it is clearly ahead or behind.
function clock_now()
{
    if ( !isdefined( level.ls_clock ) )
    {
        level.ls_clock = spawnstruct();
        level.ls_clock.gained = 0;
    }
    pc = int( getdvar( @"ls_rt" ) );
    if ( pc > 0 )
    {
        ahead = pc - gettime();
        if ( !isdefined( level.ls_clock.zero ) )
        {
            level.ls_clock.zero = ahead;
        }
        ahead -= level.ls_clock.zero;
        margin = 1200;
        if ( getdvar( @"ls_rtq" ) == "1" )
        {
            margin = 0;
        }
        if ( ahead > level.ls_clock.gained + margin || ahead < level.ls_clock.gained - margin )
        {
            level.ls_clock.gained = ahead;
        }
    }
    return level.ls_clock.gained + gettime();
}

// the clock the splits use: stands still at the moment the last boss fell, and follows the boss rush in its breaks
function run_clock()
{
    run = level.ls_run;
    if ( run_on_last_boss( run ) && isdefined( run.boss_down ) )
    {
        return run.boss_down;
    }
    if ( run.run_map_key === "zm_sat_scarab_br" && isdefined( run.br_pause_total ) )
    {
        return isdefined( run.br_end_at ) ? run.br_end_at : rush_clock( run );
    }
    return run_now( run );
}

// 83456 -> "1:23.4"
function time_text( ms )
{
    if ( ms < 0 )
    {
        ms = 0;
    }
    tenths = int( ( ms - ms % 100 ) / 100 );
    seconds = int( ( tenths - tenths % 10 ) / 10 );
    minutes = int( ( seconds - seconds % 60 ) / 60 );
    seconds = seconds % 60;
    text = minutes + ":";
    if ( seconds < 10 )
    {
        text += "0";
    }
    return text + seconds + "." + tenths % 10;
}

// "  -0:03.2" in green or "  +0:03.2" in red behind a split, nothing when the PB has no time for it
function time_versus_pb( run, i )
{
    if ( !isdefined( run.pb[ i ] ) || run.pb[ i ] <= 0 )
    {
        return "";
    }
    behind = run.times[ i ] - run.pb[ i ];
    if ( behind > 0 )
    {
        return "  ^1+" + time_text( behind );
    }
    return "  ^2-" + time_text( 0 - behind );
}

// ---------------------------------------------------------------- players
function player_playing( player )
{
    return isdefined( player ) && isalive( player ) && player.sessionstate == "playing";
}

function players_ready()
{
    if ( isdefined( level.players ) )
    {
        foreach ( player in level.players )
        {
            if ( player_playing( player ) )
            {
                return true;
            }
        }
    }
    return false;
}

// The host is the player the game reports as host. In a solo match nobody may be reported: then it is the first player.
function players_host()
{
    host = level.players[ 0 ];
    foreach ( player in level.players )
    {
        if ( istrue( player function_b36623eefe0028c8() ) )
        {
            host = player;
        }
    }
    return host;
}

// the host is on the map (or gone)
function host_wait( run )
{
    while ( isdefined( run.host ) && !istrue( run.host.ls_spawned ) && !player_playing( run.host ) )
    {
        waitframe();
        run = level.ls_run;
    }
}

function anyone_holds( names )
{
    foreach ( player in level.players )
    {
        if ( !isdefined( player ) )
        {
            continue;
        }
        foreach ( gun in player getweaponslistprimaries() )
        {
            if ( !isdefined( gun ) || !isstring( gun.basename ) )
            {
                continue;
            }
            foreach ( name in names )
            {
                // a name that ends in _ stands for the whole family of that weapon
                if ( gun.basename == name || ( getsubstr( name, name.size - 1 ) == "_" && getsubstr( gun.basename, 0, name.size ) == name ) )
                {
                    return true;
                }
            }
        }
    }
    return false;
}

function round_now()
{
    if ( isdefined( level.round_number ) )
    {
        return level.round_number;
    }
    rounds = level.var_6781718da4f78d1c;
    if ( isdefined( rounds ) && isdefined( rounds.roundnumber ) )
    {
        return rounds.roundnumber;
    }
    return 1;
}

// ---------------------------------------------------------------- the splits
function flag_on( name )
{
    return utility::flag( name );
}

function split_add( run, name, goal )
{
    run.names[ run.names.size ] = name;
    run.flags[ run.flags.size ] = goal;
}

// The easter egg splits of a map, in quest order. Most goals are flags of the game itself, the others are explained in
// split_reached. False = this map has no splits.
function splits_easter_egg( run )
{
    run.names = [];
    run.flags = [];
    if ( run.map == "zm_sat_locust" )
    {
        split_add( run, "JOTUNN Star", "ww_step_08" );
        split_add( run, "Atomkraft core", "mq_rp_step_03" );
        split_add( run, "Boss enter", "boss_fight_start" );
        split_add( run, "End", "boss_fight_end" );
    }
    else if ( run.map == "zm_sat_ruby" )
    {
        split_add( run, "LGM-1", "ruby_wwq_complete" );
        split_add( run, "Brain", "ruby_mq_s2_defend_success" );
        split_add( run, "Mars", "ruby_mq_s3_orrery_defend_success" );
        split_add( run, "Ritual", "ruby_mq_all_5_melody_pillars_on" );
        split_add( run, "Caltheris", "ruby_boss_fight_complete" );
    }
    else if ( run.map == "zm_sat_firefly" )
    {
        split_add( run, "Gauntlet", "ash_ww" );
        split_add( run, "Lockdown end", "serum_t_finished" );
        split_add( run, "Keys", "mid_igc_started" );
        split_add( run, "Challenges", "MQ_STEP_18_COMPLETE" );
        split_add( run, "Veytarion", "firefly_boss_fight_complete" );
    }
    else if ( run.map == "zm_sat_mantis" )
    {
        // the 3 mini games can be done in any order; the piano split is the melody on the piano itself
        split_add( run, "Chalk", "chalk_picked_up" );
        split_add( run, "Sundergat", "wwu_weapon_retrieved" );
        split_add( run, "Piano", "start_lost_soul_collection" );
        split_add( run, "Mini games start", "mantis_mini_start" );
        split_add( run, "Mini games end", "mantis_mini_end" );
        split_add( run, "Boss enter", "start_boss_fight" );
        split_add( run, "End", "boss_fight_done" );
    }
    else if ( run.map == "zm_sat_hornet" )
    {
        split_add( run, "Cat", "hornet_ww" );
        split_add( run, "Mask", "mq_step_5_complete" );
        split_add( run, "Noble", "mq_acc_n_killed" );
        split_add( run, "Pufferfish", "mq_player_got_f_poi" );
        split_add( run, "Locations", "mq_step_31_complete" );
        split_add( run, "Onryo", "hornet_mq_onryo_killed" );
        split_add( run, "Boss", "hornet_boss_travel" );
        split_add( run, "End", "hornet_boss_fight_complete" );
    }
    else if ( run.map == "zm_sat_scarab" )
    {
        // the Pack-a-Punch quest of Rex has no flag for its end: the first split looks at the quest itself
        run.quest = zm_quest::function_bf48db63228e7ef( #"hash_fbb52a4fe83b2f5c" );
        if ( !isdefined( run.quest ) )
        {
            return false;
        }
        split_add( run, "Pap", run.quest );
        split_add( run, "House", "wanna_wingo_eh" );
        split_add( run, "Vey Finish", "vey_temples" );
        split_add( run, "Boss Enter", "enter_boss_fight_done" );
        split_add( run, "End", "scarab_boss_fight_complete" );
    }
    return run.names.size > 0;
}

// "r30" = play to round 30. Up to round 5 every round is a split, up to 30 every fifth, above that every tenth
function splits_rounds( run, last )
{
    run.counts_rounds = 1;
    apart = 10;
    if ( last <= 30 )
    {
        apart = 5;
    }
    if ( last <= 5 )
    {
        apart = 1;
    }
    for ( number = apart; number <= last; number += apart )
    {
        // the match begins in round 1
        if ( number > 1 )
        {
            split_add( run, "Round " + number, number );
        }
    }
}

// the splits and the record of the chosen MODE. Also used when MODE changes in the pause menu before the first split
function splits_for_mode( run )
{
    run.counts_rounds = undefined;
    // the boss rush has its own clock and records: it never hears of GAME TIME
    run_category( run, istrue( level.redje_ls_game_time ) && !( run.mode == "br" && run.map == "zm_sat_scarab" ) );
    splits_easter_egg( run );
    run.pb_key = run.run_map_key;
    if ( run.mode == "pap" )
    {
        // timing2: the split falls when the machine is there. Times under "_pap" are from the first upgraded weapon and stay there
        run.pb_key += "_pap_timing2";
        run.names = [ "Pack-a-Punch" ];
        run.flags = [ "pap" ];
        run.pap_open = undefined;
    }
    else if ( run.mode == "br" )
    {
        if ( run.map == "zm_sat_scarab" )
        {
            // "Warden" is the first time he goes down; he gets up again for "Warden 2". Bosses split on their health bar
            // (rush_dead), because the flags of the game come 5 to 10 seconds later
            // timing3: the Derby splits on its end flag. Times of timing2 are about 22 s shorter and stay under their own name
            run.run_map_key = "zm_sat_scarab_br";
            run.pb_key = "zm_sat_scarab_br_timing3";
            run.names = [ "Z-Rex", "Guardian", "Derby", "Caltheris", "Warden", "Warden 2" ];
            run.flags = [ "br_dead_phobos", "br_dead_triton", "br_derby", "br_dead_neptune", "br_warden", "br_dead_weyward" ];
        }
    }
    else if ( run.mode != "ee" )
    {
        run.pb_key += "_" + run.mode;
        run.names = [];
        run.flags = [];
        splits_rounds( run, int( getsubstr( run.mode, 1 ) ) );
    }
    run.pb = store_times( run.book, run.pb_key, run.flags.size );
}

// Is the Pack-a-Punch there, and is it switched on? Every map has its own moment for that
function pap_ready( run )
{
    if ( run.map == "zm_sat_locust" )
    {
        // it has landed
        return flag_on( "pap_step_12" );
    }
    if ( run.map == "zm_sat_ruby" )
    {
        return flag_on( "ruby_papq_complete" );
    }
    if ( run.map == "zm_sat_firefly" )
    {
        // it is on the truck
        return flag_on( "upgraded_pluto_to_stage_2" );
    }
    quest = pap_quest( run );
    if ( !isdefined( quest ) || !istrue( quest.completed ) )
    {
        return false;
    }
    // Paradox has no flag: the quest is done right after the machine has landed. On Kowakujo and Rex the quest is done 5 to
    // 25 seconds before the machine is there, and the power comes with the machine. Other game modes have power from the start
    return run.map == "zm_sat_mantis" || flag_on( "power_on" );
}

// the Pack-a-Punch quest of this map, or nothing when this game mode has none
function pap_quest( run )
{
    name = #"locust_quest_pap";
    if ( run.map == "zm_sat_ruby" )
    {
        name = #"ruby_pap";
    }
    else if ( run.map == "zm_sat_firefly" )
    {
        name = #"firefly_pap_quest";
    }
    else if ( run.map == "zm_sat_mantis" )
    {
        name = #"hash_69a26aa656916aca";
    }
    else if ( run.map == "zm_sat_hornet" )
    {
        name = #"hash_83cebfb153a856aa";
    }
    else if ( run.map == "zm_sat_scarab" )
    {
        name = #"hash_fbb52a4fe83b2f5c";
    }
    if ( !isdefined( level.zm_quests ) )
    {
        return undefined;
    }
    return level.zm_quests[ name ];
}

// a match that goes on after SAVE AND QUIT gets the machine back from the save: that is no time of this run
function pap_from_save( run )
{
    quest = pap_quest( run );
    if ( !isdefined( quest ) || !isdefined( quest.steps ) || quest.steps.size == 0 )
    {
        return false;
    }
    return istrue( quest.steps[ quest.steps.size - 1 ].b_save_restored );
}

function split_reached( run, i )
{
    goal = run.flags[ i ];
    if ( istrue( run.counts_rounds ) )
    {
        return round_now() >= goal;
    }
    if ( !isstring( goal ) )
    {
        // a quest of the game: this field turns 1 when it is done
        return goal.var_cb2962eb3d2eb963 == 1;
    }
    if ( getsubstr( goal, 0, 8 ) == "br_dead_" )
    {
        return rush_dead( getsubstr( goal, 8 ) );
    }
    if ( goal == "pap" )
    {
        if ( !pap_ready( run ) )
        {
            run.pap_open = 1;
            return false;
        }
        // it was there before this run looked for it (MODE changed later): no time for that either
        return istrue( run.pap_open ) && !pap_from_save( run );
    }
    if ( goal == "ruby_wwq_complete" && run.map == "zm_sat_ruby" && getdvar( @"ls_ofish" ) == "1" )
    {
        // RNG: PATCHED hands out the LGM-1 without its quest, so having one in hand counts there
        return anyone_holds( [ "sat_ww_ruby_" ] );
    }
    if ( goal == "ash_ww" )
    {
        // the wonder weapon quest of Ashes, or the weapon itself: a weapon that was given never completes the quest
        if ( isdefined( level.zm_quests ) && isdefined( level.zm_quests[ #"firefly_ww_quest" ] ) && istrue( level.zm_quests[ #"firefly_ww_quest" ].completed ) )
        {
            return true;
        }
        return anyone_holds( [ "sat_ww_firefly_zm", "sat_ww_firefly_ee_zm" ] );
    }
    if ( goal == "hornet_ww" )
    {
        return anyone_holds( [ "sat_ww_hornet_" ] );
    }
    if ( goal == "hornet_boss_travel" )
    {
        return istrue( run.hornet_boss_travel_started );
    }
    if ( goal == "vey_temples" )
    {
        return flag_on( "sst_made_nice1" ) && flag_on( "sst_made_nice2" ) && flag_on( "sst_made_nice3" ) && flag_on( "sst_made_nice4" );
    }
    if ( goal == "mantis_mini_start" )
    {
        return istrue( run.mini_started );
    }
    if ( goal == "mantis_mini_end" )
    {
        // the soul boxes of Hopscotch, Four Square and Zombie Jacks
        return flag_on( "music_box_delivered" ) && flag_on( "monkey_cymbals_delivered" ) && flag_on( "sheet_music_delivered" );
    }
    if ( goal == "br_warden" )
    {
        return rush_warden();
    }
    if ( goal == "br_derby" )
    {
        return rush_derby();
    }
    return flag_on( goal );
}

// ---------------------------------------------------------------- end of an easter egg run
// The end flag of a boss fight comes with the cutscene. The run ends earlier: when the health bar of the boss is gone.
function run_on_last_boss( run )
{
    return run.mode == "ee" && run.index == run.flags.size - 1;
}

function boss_watch( run )
{
    if ( boss_up( run ) )
    {
        // there can be more than one boss after each other (Astra Malorum): the last one counts
        run.boss_met = 1;
        run.boss_down = undefined;
    }
    else if ( istrue( run.boss_met ) && !isdefined( run.boss_down ) )
    {
        run.boss_down = run_now( run );
    }
}

function boss_up( run )
{
    // the boss whose health bar a player has on screen
    foreach ( player in level.players )
    {
        if ( isdefined( player.var_7fa280bb4c563541 ) )
        {
            run.boss_bar = 1;
            return true;
        }
    }
    // no bar has been seen yet: look for the boss himself
    return !istrue( run.boss_bar ) && boss_on_map();
}

function boss_lives( boss )
{
    return isdefined( boss ) && isalive( boss );
}

// boss fights that keep their boss in .entity
function boss_of_fight( fight )
{
    return isdefined( fight ) && boss_lives( fight.entity );
}

function boss_on_map()
{
    if ( boss_lives( level.zombie_neptune ) || boss_lives( level.var_99042256ee32a16d ) )
    {
        return true;
    }
    if ( isdefined( level.var_d61ad599a05754c7 ) && boss_lives( level.var_d61ad599a05754c7.var_469a4c6b75d9c6cd ) )
    {
        return true;
    }
    if ( boss_of_fight( level.var_302bd0b94da202e7 ) || boss_of_fight( level.var_703ffbe28e244b74 ) || boss_of_fight( level.var_4630353ece991c26 ) )
    {
        return true;
    }
    side = isdefined( level.zombie_team ) ? level.zombie_team : "team_two_hundred";
    foreach ( enemy in getaiarray( side ) )
    {
        if ( boss_lives( enemy ) && enemy.var_e4312c2c1a4a2190 === "boss" )
        {
            return true;
        }
    }
    return false;
}

// ---------------------------------------------------------------- a run
function run_main()
{
    level endon( #"game_ended" );
    while ( !players_ready() )
    {
        wait 0.05;
    }
    pick_load();
    only_timer_load();
    level.ls_timer_run = level.ls_timer_next === "1";
    run_prepare();
    level thread rows_main( level.ls_run );
    if ( istrue( level.ls_run.timer_only ) )
    {
        run_wait_move( level.ls_run );
        run_from_first_step( level.ls_run );
        return;
    }
    run_begin( level.ls_run );
    while ( level.ls_run.index < level.ls_run.flags.size )
    {
        if ( istrue( level.ls_run.br_timing_aborted ) )
        {
            live_write( level.ls_run, "idle" );
            return;
        }
        if ( !run_step( level.ls_run ) )
        {
            waitframe();
        }
    }
    live_write( level.ls_run, "done" );
    run_finish( level.ls_run );
}

function no_splits_early()
{
    look = spawnstruct();
    look.map = isdefined( level.mapname ) ? level.mapname : "zm_sat_scarab";
    if ( look.map != "zm_sat_scarab" && !splits_easter_egg( look ) )
    {
        setdvar( @"redje_ls_no_splits", "1" );
    }
}

function run_prepare()
{
    run = spawnstruct();
    run.map = isdefined( level.mapname ) ? level.mapname : "";
    run.timer_only = level.ls_timer_run;
    run.index = 0;
    run.times = [];
    run.pb = [];
    run.names = [];
    run.flags = [];
    run.timer_key = "timer";
    if ( !splits_easter_egg( run ) )
    {
        run.timer_only = 1;
        if ( run.map != "zm_sat_scarab" )
        {
            // a map without splits (a new or custom map): only the timer, whatever MODE says. The saved MODE stays as it is,
            // and TIMER is remembered apart from the maps with splits. (Rex without its quest keeps its own pause menu)
            run.no_splits = 1;
            run.timer_key = "redje_timer_other";
            setdvar( @"redje_ls_no_splits", "1" );
        }
    }
    if ( istrue( run.timer_only ) )
    {
        run.names = [];
        run.flags = [];
    }
    run.host = players_host();
    run.gums = store_choice( "gums", [ "0", "1" ] );
    run.timer = store_read( run.timer_key );
    run.show = store_choice( "show", [ "1", "0" ] );
    run.fov = store_choice( "fov", [ "0", "1", "2" ] );
    run.mode = store_choice( "mode", [ "ee", "pap", "r5", "r15", "r30", "r50", "r70", "r100", "br" ] );
    if ( run.mode == "br" && run.map != "zm_sat_scarab" )
    {
        run.mode = "ee";
    }
    // the MODE of the pause menu. After the first split it is only for the next run, and run.mode stays that of this run
    run.redje_mode_next = run.mode;
    rng_start();
    if ( getdvar( @"ls_ofish" ) == "1" && !istrue( run.no_splits ) )
    {
        // this match has fixed steps: red RNG until it is over
        setdvar( @"ls_rngon", "1" );
    }
    // GHOST: 1 PB, 3 GOLD, 2 FRIEND, 0 OFF
    setdvar( @"ls_pghost", store_choice( "ghost", [ "1", "0", "2", "3" ] ) );
    if ( istrue( run.timer_only ) )
    {
        run_category( run, level.redje_ls_game_time );
    }
    else
    {
        splits_for_mode( run );
        if ( store_read( "restart" ) === "1" )
        {
            // this match was started with START SPEEDRUN; the next restart is a normal one again
            store_keep( "restart", "0" );
        }
    }
    level.ls_run = run;
    // from here on the RNG scripts may read their choices
    level.ls_rng_ready = 1;
    if ( run.map == "zm_sat_hornet" )
    {
        level thread hornet_watch_boss_travel( run );
    }
}

function run_begin( run )
{
    live_write( run, "idle" );
    setdvar( @"redje_ls_start", run_start_text( run ) );
    run_new_attempt( run );
    stats_push( run );
    avg_push( run );
    if ( !( run.run_map_key === "zm_sat_scarab_br" ) || !rush_wait() )
    {
        run_wait_move( level.ls_run );
    }
    else
    {
        level.ls_run.first_game = gettime();
    }
    // MODE may have changed during the five steps. Keep the original step if BR is cancelled.
    if ( level.ls_run.run_map_key === "zm_sat_scarab_br" && !isdefined( level.ls_run.br_pause_total ) && rush_wait() )
    {
        level.ls_run.first_game = gettime();
    }
    run_from_first_step( level.ls_run );
    run_attempt_check( level.ls_run );
    level thread ghost_run( level.ls_run );
    level thread runlog( level.ls_run );
    live_write( level.ls_run, "running" );
}

// The host spawns about 30 seconds before he can walk, so a run starts at his first step. Five steps in a row are needed:
// the game also moves him around while the map starts, in single jumps
function run_wait_move( run )
{
    run.first_step = clock_now();
    run.first_game = gettime();
    run.stand = run.host.origin;
    run.walked = 0;
    while ( run.walked < 5 )
    {
        waitframe();
        run = level.ls_run;
        if ( !isdefined( run.host ) )
        {
            return;
        }
        run.step = run.host.origin - run.stand;
        run.stand = run.host.origin;
        run.step_sq = run.step[ 0 ] * run.step[ 0 ] + run.step[ 1 ] * run.step[ 1 ];
        if ( run.step_sq <= 2 || run.step_sq >= 2500 )
        {
            run.walked = 0;
            continue;
        }
        run.walked++;
        if ( run.walked == 1 )
        {
            run.first_step = clock_now();
            run.first_game = gettime();
        }
    }
}

// One look at the run. True = something happened, so look again at once.
function run_step( run )
{
    if ( run.run_map_key === "zm_sat_scarab_br" )
    {
        if ( !isdefined( run.br_pause_total ) )
        {
            // MODE was changed to boss rush in the pause menu, before the first split
            live_write( run, "idle" );
            if ( rush_wait() )
            {
                level.ls_run.first_game = gettime();
                run_from_first_step( level.ls_run );
                run_attempt_check( level.ls_run );
                level thread ghost_run( level.ls_run );
            }
            live_write( level.ls_run, "running" );
            return true;
        }
        rush_break( run );
        if ( istrue( run.br_timing_aborted ) )
        {
            return true;
        }
        if ( isdefined( run.br_pause_start ) )
        {
            return false;
        }
    }
    else
    {
        run_attempt_check( run );
        if ( istrue( run.gh_switch ) )
        {
            level thread ghost_run( run );
        }
    }
    if ( run.map == "zm_sat_mantis" && !istrue( run.mini_started ) )
    {
        mantis_mini_watch( run );
    }
    if ( run_on_last_boss( run ) )
    {
        boss_watch( run );
    }
    if ( !split_reached( run, run.index ) )
    {
        return false;
    }
    run_split( run );
    return true;
}

function run_split( run )
{
    // a boss of the boss rush is timed at the moment his bar went, not when that was noticed
    at = isdefined( run.br_split_at ) ? run.br_split_at : run_clock();
    run.br_split_at = undefined;
    run.times[ run.index ] = at - run.start;
    if ( !( run.run_map_key === "zm_sat_scarab_br" ) )
    {
        gold_track( run, run.index );
    }
    else if ( run.index < 5 )
    {
        rush_pause_at_split( run );
    }
    iprintlnbold( "^2Split " + ( run.index + 1 ) + "/" + run.flags.size + " ^7" + run.names[ run.index ] + "  ^3" + time_text( run.times[ run.index ] ) + time_versus_pb( run, run.index ) );
    run.index++;
    live_write( run, "running" );
}

function run_finish( run )
{
    if ( run.run_map_key === "zm_sat_scarab_br" )
    {
        if ( !rush_can_save( run ) )
        {
            return;
        }
        for ( run.gold_i = 0; run.gold_i < run.times.size; run.gold_i++ )
        {
            gold_track( run, run.gold_i );
        }
        rush_done( run );
    }
    total = run.times[ run.times.size - 1 ];
    better = run.pb.size == 0 || total < run.pb[ run.pb.size - 1 ];
    if ( better || !isdefined( run.sub_ref_k ) || run.sub_ref_k.size == 0 )
    {
        sub_save( run );
    }
    if ( better )
    {
        run.pb = run.times;
        nengine_store_load( run.book, "speedrun" );
        nengine_store_set( run.book, run.pb_key, panel_join( run.pb, "," ) );
        // the attempt that set it: the ghost needs its route
        nengine_store_set( run.book, "pbatt_" + run.pb_key, "" + run.att );
        nengine_store_save( run.book, "speedrun" );
        ghost_save( run );
        iprintlnbold( "^2New PB: " + time_text( total ) );
    }
    stats_finish( run, total );
}

function run_new_attempt( run )
{
    before = book_read( run.book, "att_" + run.run_map_key );
    run.att = 1;
    if ( isdefined( before ) && before != "" )
    {
        run.att += int( before );
    }
    stats_attempt( run );
    nengine_store_load( run.book, "speedrun" );
    nengine_store_set( run.book, "att_" + run.run_map_key, "" + run.att );
    stats_attempt_keep( run );
    nengine_store_save( run.book, "speedrun" );
    run.att_key = run.run_map_key;
    run_corner( run );
}

// anti-splice, bottom left: the code of this game session, the clock of this run and its number
function run_corner( run )
{
    setdvar( @"ls_splice", splice_code() + " " + run_clock_name( run ) + " ^5#" + run.att + " ^7Livesplit BO7 by Redouan B" );
}

// The boss rush counts its attempts apart. When MODE went to or from it in the pause menu, the run gets a number there
function run_attempt_check( run )
{
    if ( run.att_key == run.run_map_key )
    {
        return;
    }
    run_new_attempt( run );
    stats_push( run );
    avg_push( run );
    if ( isdefined( run.log_att ) )
    {
        level thread runlog( run );
    }
}

// next to the code in the corner: which clock this run has
function run_clock_name( run )
{
    if ( run.run_map_key === "zm_sat_scarab_br" )
    {
        return "BR";
    }
    return istrue( run.game_time ) ? "GT" : "RT";
}

// "REAL TIME | EASTER EGG | RNG: PATCHED" for the start of a match. A boss rush has no REAL or GAME TIME
function run_start_text( run )
{
    text = istrue( run.game_time ) ? "GAME TIME | " : "REAL TIME | ";
    if ( run.run_map_key === "zm_sat_scarab_br" )
    {
        text = "BOSS RUSH";
    }
    else if ( run.mode == "pap" )
    {
        text += "PACK-A-PUNCH";
    }
    else if ( istrue( run.counts_rounds ) )
    {
        text += "ROUND " + getsubstr( run.mode, 1 );
    }
    else
    {
        text += "EASTER EGG";
    }
    return text + ( getdvar( @"ls_ofish" ) == "1" ? " | RNG: PATCHED" : " | RNG: REAL" );
}

// Anti-splice: ten random characters that stay the same until the game is closed. In a video that was glued together from
// two sessions the code in the corner changes. Without I, O, 0 and 1: those look alike
function splice_code()
{
    code = getdvar( @"ls_session" );
    if ( code == "" )
    {
        signs = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        while ( code.size < 10 )
        {
            pick = randomint( signs.size );
            code += getsubstr( signs, pick, pick + 1 );
        }
        setdvar( @"ls_session", code );
    }
    return code;
}

// kronos\livesplit_bo7\live.json, for the LiveSplit program on the PC (livesplit\livesplit_bo7.asl)
function live_write( run, status )
{
    nengine_store_load( "livesplit_bo7", "live" );
    nengine_store_set( "livesplit_bo7", "status", status );
    nengine_store_set( "livesplit_bo7", "split", "" + run.index );
    nengine_store_save( "livesplit_bo7", "live" );
}

// ---------------------------------------------------------------- pause menu rows
// The Lua draws the rows and writes a choice in its dvar; ten times per second this looks what changed.
function rows_main( run )
{
    host_wait( run );
    run = level.ls_run;
    setdvar( @"ls_pshow", run.show );
    setdvar( @"ls_pmode", run.mode );
    setdvar( @"ls_pfov", run.fov );
    setdvar( @"ls_pgums", run.gums );
    counter_load( run );
    if ( run.gums == "1" )
    {
        run.host thread gums_main();
    }
    if ( run.fov != "0" )
    {
        // every map starts with the normal view
        level thread fov_apply( 4 );
    }
    // the Lua adds its rows once this one has a value
    setdvar( @"ls_ptimer", run.timer === "0" && rows_timer( run ) ? "0" : "1" );
    while ( isdefined( level.ls_run.host ) )
    {
        rows_step( level.ls_run );
        wait 0.1;
    }
    setdvar( @"redje_ls_counter_available", "0" );
    setdvar( @"redje_ls_round_enemies", "" );
}

function rows_step( run )
{
    only_timer_sync();
    if ( rows_timer( run ) )
    {
        run.timer = rows_choice( run.timer_key, run.timer, getdvar( @"ls_ptimer" ) );
    }
    run.was = run.gums;
    run.gums = rows_choice( "gums", run.gums, getdvar( @"ls_pgums" ) );
    if ( run.gums == "1" && run.was != "1" )
    {
        run.host thread gums_main();
    }
    run.show = rows_choice( "show", run.show, getdvar( @"ls_pshow" ) );
    run.was = run.fov;
    run.fov = rows_choice( "fov", run.fov, getdvar( @"ls_pfov" ) );
    if ( run.fov != run.was )
    {
        level thread fov_apply( 0 );
    }
    run.was = run.redje_mode_next;
    run.redje_mode_next = rows_choice( "mode", run.redje_mode_next, getdvar( @"ls_pmode" ) );
    if ( run.redje_mode_next != run.was )
    {
        rows_new_mode( run );
    }
    rng_sync( run );
    rng_mark( run );
    counter_step( run );
    rows_action( run );
}

// is TIMER remembered? Not for JUST PLAYING: that one always starts with the timer on
function rows_timer( run )
{
    return !istrue( run.timer_only ) || istrue( run.no_splits );
}

// saves a choice when it differs from the last one
function rows_choice( key, last, now )
{
    if ( now == "" || last === now )
    {
        return last;
    }
    store_keep( key, now );
    return now;
}

function rows_new_mode( run )
{
    if ( run.index > 0 || istrue( run.timer_only ) )
    {
        run.host iprintlnbold( "^3New mode starts with the next run (Start speedrun)" );
        return;
    }
    // Attempt numbers can coincide. Cancel even a loader waiting for a model.
    if ( run.mode == "br" || run.redje_mode_next == "br" )
    {
        ghost_stop( run );
        run.br_pause_total = undefined;
        run.gh_switch = 1;
    }
    run.mode = run.redje_mode_next;
    splits_for_mode( run );
    if ( isdefined( run.att ) )
    {
        // to or from the boss rush: BR in the corner
        run_corner( run );
        stats_new_mode( run );
    }
}

// START SPEEDRUN: the Lua writes "start <number>", a new number for every press
function rows_action( run )
{
    pressed = getdvar( @"ls_paction" );
    if ( pressed == "" || run.pressed === pressed )
    {
        return;
    }
    run.pressed = pressed;
    if ( issubstr( pressed, "start" ) )
    {
        run.host iprintln( "Start speedrun " + ( rows_restart( run ) ? "^2OK" : "^1failed" ) );
    }
}

function rows_restart( run )
{
    // the restart goes through the console, and only the Lua can reach that one
    if ( getdvar( @"ls_lua" ) != "1" )
    {
        return false;
    }
    only_timer_sync();
    if ( !istrue( run.timer_only ) && level.ls_timer_next != "1" )
    {
        store_keep( "restart", "1" );
    }
    if ( run.run_map_key === "zm_sat_scarab_br" )
    {
        run.br_restarting = 1;
        ghost_stop( run );
    }
    setdvar( @"ls_exec", "map_restart " + gettime() );
    return true;
}

// ---------------------------------------------------------------- infinite gums
// Runs on the host while INFINITE GUMS is on: remembers the gum of each of the 3 slots, and puts it back once it is used.
function gums_main()
{
    self notify( #"ls_gums_again" );
    self endon( #"ls_gums_again" );
    self.ls_gums = [];
    while ( isdefined( self ) && level.ls_run.gums == "1" )
    {
        if ( isdefined( level.gobblegums ) && isdefined( level.bgb ) && isdefined( self.var_b02f6e7abbbc8a84 ) )
        {
            self gums_slot( 1 );
            self gums_slot( 2 );
            self gums_slot( 3 );
        }
        wait 0.5;
    }
}

function gums_slot( slot )
{
    now = self.var_b02f6e7abbbc8a84[ slot ];
    if ( gums_number( now ) >= 0 )
    {
        self.ls_gums[ slot ] = now;
        return;
    }
    gum = self.ls_gums[ slot ];
    if ( !isdefined( gum ) || gums_in_use( self.var_f1dccd054c74a27e, slot ) || gums_in_use( self.bgb_activation_in_progress, slot ) )
    {
        return;
    }
    foreach ( held in self.var_b02f6e7abbbc8a84 )
    {
        // moved to another slot by the player
        if ( held === gum )
        {
            return;
        }
    }
    self.var_b02f6e7abbbc8a84[ slot ] = gum;
    // the pictures of the slots, and the small notice that a gum came in
    self setclientomnvar( "ui_gobblegum_slot_" + slot, gums_number( gum ) );
    self setclientomnvar( "ui_focused_gobblegum_slot_index", slot );
    self setclientomnvar( "ui_gobblegum_slot_acquired_notify", slot );
}

function gums_in_use( slots, slot )
{
    return isdefined( slots ) && istrue( slots[ slot ] );
}

// the number the game gives a gum, or -1 for an empty slot, a blocked gum and Mr. Peeks (he is no gum of the player)
function gums_number( gum )
{
    if ( !isdefined( gum ) || gum == "" || gum == "mr_peeks" || !isdefined( level.bgb[ gum ] ) )
    {
        return -1;
    }
    if ( !isdefined( level.bgb[ gum ].name ) || istrue( level.bgb[ gum ].banned ) )
    {
        return -1;
    }
    listed = level.gobblegums[ getxhash( gum ) ];
    if ( !isdefined( listed ) || !isdefined( listed.index ) )
    {
        return -1;
    }
    return listed.index;
}

// ---------------------------------------------------------------- RNG choices
// one row per fix: its name in the store and the dvar the RNG scripts read
function rng_rows()
{
    return [
        [ "rng_fish", @"ls_ofish" ],
        [ "rng_rav", @"ls_orav" ],
        [ "rng_crate", @"ls_ocrate" ],
        [ "rng_pyre", @"ls_opyre" ],
        [ "rng_radio", @"ls_oradio" ],
        [ "rng_astra", @"ls_oastra" ],
        [ "rng_ashes", @"ls_oashes" ]
    ];
}

// The pause menu has one row for all of them, so they all follow the choice of that row. A store of an older version can
// miss some of them, or have another choice there: then RNG: REAL would still have fixed steps on some maps
function rng_start()
{
    // nothing saved yet: REAL. The scripts that read the store themselves (Paradox, Rex, Kowakujo) do the same
    choice = rng_load( "rng_fish", "0" );
    rows = rng_rows();
    foreach ( row in rows )
    {
        setdvar( row[ 1 ], choice );
    }
}

function rng_load( key, def )
{
    nengine_store_load( "livesplit_bo7", "speedrun" );
    level.ls_rng_v = nengine_store_get( "livesplit_bo7", key );
    if ( !( level.ls_rng_v === "0" || level.ls_rng_v === "1" ) )
    {
        level.ls_rng_v = def;
    }
    return level.ls_rng_v;
}

// pause menu changes of the RNG fixes go to the store
function rng_sync( sr )
{
    rng_save( sr, "rng_fish", getdvar( @"ls_ofish" ) );
    rng_save( sr, "rng_rav", getdvar( @"ls_orav" ) );
    rng_save( sr, "rng_crate", getdvar( @"ls_ocrate" ) );
    rng_save( sr, "rng_pyre", getdvar( @"ls_opyre" ) );
    rng_save( sr, "rng_radio", getdvar( @"ls_oradio" ) );
    rng_save( sr, "rng_astra", getdvar( @"ls_oastra" ) );
    rng_save( sr, "rng_ashes", getdvar( @"ls_oashes" ) );
    rng_save( sr, "ghost", getdvar( @"ls_pghost" ) );
}

// On two maps the row changes something at once: the crates and the lab of Totenreich, and on Astra when the LGM-1 split
// falls. So PATCHED for a moment gives this match the red RNG, and going back to REAL does not take it away.
// Only a new match starts without it (boot_dvars). On the other maps the row counts from the next match
function rng_mark( run )
{
    if ( ( run.map == "zm_sat_locust" || run.map == "zm_sat_ruby" ) && getdvar( @"ls_ofish" ) == "1" )
    {
        setdvar( @"ls_rngon", "1" );
    }
}

function rng_save( sr, key, value )
{
    if ( !isdefined( sr.rng_last ) )
    {
        sr.rng_last = [];
    }
    if ( sr.rng_last[ key ] === value )
    {
        return;
    }
    if ( isdefined( sr.rng_last[ key ] ) )
    {
        store_keep( key, value );
    }
    sr.rng_last[ key ] = value;
}

function only_timer_load()
{
    nengine_store_load( "livesplit_bo7_timer", "settings" );
    level.ls_timer_next = nengine_store_get( "livesplit_bo7_timer", "only" );
    if ( !( level.ls_timer_next === "1" ) )
    {
        level.ls_timer_next = "0";
    }
    setdvar( @"ls_tonly_next", level.ls_timer_next );
    setdvar( @"ls_tonly_saved", level.ls_timer_next );
}

function only_timer_sync()
{
    level.ls_timer_choice = getdvar( @"ls_tonly_next" );
    if ( ( level.ls_timer_choice === "0" || level.ls_timer_choice === "1" ) && !( level.ls_timer_choice === level.ls_timer_next ) )
    {
        nengine_store_load( "livesplit_bo7_timer", "settings" );
        nengine_store_set( "livesplit_bo7_timer", "only", level.ls_timer_choice );
        nengine_store_save( "livesplit_bo7_timer", "settings" );
        level.ls_timer_next = level.ls_timer_choice;
        setdvar( @"ls_tonly_saved", level.ls_timer_next );
    }
}

// The horse travel starts with a level notify, not a persistent flag.
function hornet_watch_boss_travel( sr )
{
    level endon( #"game_ended" );
    level waittill( #"hornet_mq_bossfight_fasttravel_started" );
    sr.hornet_boss_travel_started = true;
}

// Paradox: "progressing_mini_games" is one flag for all 3 mini games. The game sets it when one starts and clears it when
// that one ends (won or lost), so the first start is remembered here, also while an earlier split is still open.
function mantis_mini_watch( sr )
{
    if ( utility::flag( "progressing_mini_games" ) || utility::flag( "hopscotch_success" ) || utility::flag( "foursquare_success" ) || utility::flag( "zombiejacks_success" ) )
    {
        sr.mini_started = 1;
    }
}

function rush_wait()
{
    sr = level.ls_run;
    while ( sr.run_map_key === "zm_sat_scarab_br" )
    {
        if ( utility::flag( "scarab_br_started" ) && isdefined( rush_boss( "phobos" ) ) )
        {
            sr.br_pause_total = 0;
            sr.br_breaks = 0;
            sr.first_step = clock_now();
            return true;
        }
        waitframe();
    }
    return false;
}

function rush_boss( key )
{
    if ( !isdefined( level.var_337c966e1e2f1525 ) || !isdefined( level.var_337c966e1e2f1525.var_624f382f9c0b1b73 ) )
    {
        return undefined;
    }
    return level.var_337c966e1e2f1525.var_624f382f9c0b1b73[ key ];
}

function rush_pause_at_split( sr )
{
    // Convert the committed split back to raw clock coordinates.
    sr.br_pause_start = sr.start + sr.times[ sr.index ] + sr.br_pause_total;
    sr.br_pause_wait_at = gettime();
    sr.br_pause_for_warden = sr.index == 4;
    sr.br_pause_saw_on = 0;

    if ( sr.br_pause_for_warden )
    {
        sr.br_pause_warden = rush_boss( "weyward" );
        if ( !level callback::exists( "weyward_restore_from_fake_death", &rush_on_warden_restored ) )
        {
            level callback::add( "weyward_restore_from_fake_death", &rush_on_warden_restored );
        }
    }
}

function rush_on_warden_restored( params )
{
    sr = level.ls_run;
    if ( !isdefined( sr ) || !( sr.run_map_key === "zm_sat_scarab_br" ) || sr.index != 5 || !isdefined( sr.br_pause_start ) || !istrue( sr.br_pause_for_warden ) || istrue( sr.br_timing_aborted ) )
    {
        return;
    }
    if ( !isdefined( sr.br_pause_warden ) || !( self === sr.br_pause_warden ) || !( self === rush_boss( "weyward" ) ) )
    {
        return;
    }

    sr.br_pause_total += clock_now() - sr.br_pause_start;
    sr.br_pause_start = undefined;
    sr.br_warden_pause_done = 1;

    // The game restores this bar before dispatching the callback. Arm the existing final edge now.
    if ( isdefined( level.players ) )
    {
        foreach ( player in level.players )
        {
            if ( isdefined( player ) && isdefined( player.var_7fa280bb4c563541 ) && player.var_7fa280bb4c563541 === self )
            {
                sr.br_watch = self;
                sr.br_bar_seen = 1;
                break;
            }
        }
    }
}

// The Lua uses the same omnvar as the native intermission countdown.
function rush_break( sr )
{
    if ( !isdefined( sr.br_pause_start ) )
    {
        return;
    }

    resume = false;
    if ( !sr.br_pause_for_warden )
    {
        native = getdvar( @"ls_br_break" );
        if ( native == "1" )
        {
            sr.br_pause_saw_on = 1;
        }
        resume = native == "0" && istrue( sr.br_pause_saw_on );
        if ( resume && sr.index == 4 )
        {
            resume = rush_warden_can_move( sr.host );
        }
    }

    if ( resume )
    {
        sr.br_pause_total += clock_now() - sr.br_pause_start;
        sr.br_pause_start = undefined;
        sr.br_breaks++;
    }
    else if ( gettime() - sr.br_pause_wait_at >= 120000 )
    {
        // A missing signal ends timing rather than leaving a frozen active run.
        sr.br_timing_aborted = 1;
    }
}

function rush_warden_can_move( host )
{
    if ( !isdefined( host ) || !isalive( host ) || !utility::flag( "scarab_boss_intro_done" ) )
    {
        return false;
    }

    if ( !istrue( host val::get( "allow_movement" ) ) || istrue( host val::get( "freezecontrols" ) ) || istrue( host val::get( "freezecontrols_allowlook" ) ) )
    {
        return false;
    }

    // Native zone lookup registered by zone_manager.
    in_zone = utility::getsharedfunc( #"zombie", #"hash_907ea089ee1bd681" );
    return isdefined( in_zone ) && [[ in_zone ]]( host.origin + ( 0, 0, 32 ), "zone_boss_arena" );
}

function rush_can_save( sr )
{
    return sr.br_breaks == 4 && istrue( sr.br_warden_pause_done ) && !isdefined( sr.br_pause_start ) && !istrue( sr.br_timing_aborted );
}

function rush_clock( sr )
{
    if ( isdefined( sr.br_pause_start ) )
    {
        return sr.br_pause_start - sr.br_pause_total;
    }
    return clock_now() - sr.br_pause_total;
}

function rush_on_killed( params )
{
    sr = level.ls_run;
    if ( isdefined( sr ) && isdefined( sr.br_watch ) && sr.br_watch === self && !isdefined( sr.br_kill_at ) )
    {
        sr.br_kill_at = rush_clock( sr );
    }
}

// Observe the health bar of this specific boss. A temporary hide by itself is not a split.
function rush_dead( key )
{
    sr = level.ls_run;
    boss = rush_boss( key );
    if ( isdefined( boss ) && ( !isdefined( sr.br_watch ) || !( sr.br_watch === boss ) ) )
    {
        sr.br_watch = boss;
        sr.br_bar_seen = 0;
        sr.br_bar_gone = undefined;
        sr.br_kill_at = undefined;
        if ( key != "weyward" )
        {
            boss callback::add( "on_zombie_ai_killed", &rush_on_killed );
        }
    }
    if ( isdefined( boss ) )
    {
        show = 0;
        has_player = 0;
        foreach ( player in level.players )
        {
            if ( !isdefined( player ) )
            {
                continue;
            }
            has_player = 1;
            if ( isdefined( player.var_7fa280bb4c563541 ) && player.var_7fa280bb4c563541 === boss )
            {
                show = 1;
                break;
            }
        }
        if ( key == "weyward" )
        {
            // Require a fresh visible-to-hidden edge on the final death frame.
            was_shown = istrue( sr.br_bar_seen );
            sr.br_bar_seen = show && !istrue( boss function_1a5ec9906adf7cfa( "in_fake_death" ) );
            if ( !has_player || !was_shown || show || !istrue( boss function_1a5ec9906adf7cfa( "in_real_death" ) ) )
            {
                return false;
            }
            sr.br_end_at = rush_clock( sr );
            sr.br_split_at = sr.br_end_at;
            return true;
        }
        if ( show )
        {
            sr.br_bar_seen = 1;
            sr.br_bar_gone = undefined;
        }
        else if ( istrue( sr.br_bar_seen ) && !isdefined( sr.br_bar_gone ) )
        {
            sr.br_bar_gone = rush_clock( sr );
        }
    }

    if ( key == "weyward" )
    {
        // Missing entity: there is no reliable final health bar observation.
        sr.br_bar_seen = 0;
        return false;
    }
    dead = isdefined( sr.br_kill_at ) || ( isdefined( sr.br_watch ) && ( !isdefined( boss ) || !isalive( boss ) ) );
    if ( !dead && !utility::flag( key + "_killed" ) )
    {
        return false;
    }

    ended_at = rush_clock( sr );
    if ( isdefined( sr.br_kill_at ) )
    {
        ended_at = sr.br_kill_at;
    }
    if ( isdefined( sr.br_bar_gone ) && sr.br_bar_gone <= ended_at )
    {
        ended_at = sr.br_bar_gone;
    }
    sr.br_split_at = ended_at;
    sr.br_watch = undefined;
    sr.br_bar_gone = undefined;
    sr.br_bar_seen = 0;
    sr.br_kill_at = undefined;
    return true;
}

// split 3: only the end flag of the Derby counts. The last number of the kill counter is not the end: the Derby goes
// on for about 22 s after it. The countdown of the break opens in the same frame as this flag.
function rush_derby()
{
    return utility::flag( "derby_complete" );
}

// split 5: the Warden's first death is a fake death (ent flag in_fake_death, script dad90bf99bb5efca), after it he
// comes back stronger. Time-outs in the cell (oubliette at 80/50/15 % health) do not count: the clock keeps running.
function rush_warden()
{
    sr = level.ls_run;
    if ( utility::flag( "weyward_killed" ) )
    {
        return true;
    }
    if ( !isdefined( level.var_337c966e1e2f1525 ) || !isdefined( level.var_337c966e1e2f1525.var_624f382f9c0b1b73 ) )
    {
        return false;
    }
    sr.br_w = level.var_337c966e1e2f1525.var_624f382f9c0b1b73[ "weyward" ];
    if ( !isdefined( sr.br_w ) || !isalive( sr.br_w ) )
    {
        sr.br_wseen = undefined;
        return false;
    }
    // the flag is made when he spawns: check it only after he has been there a few seconds
    if ( !isdefined( sr.br_wseen ) )
    {
        sr.br_wseen = clock_now();
    }
    if ( clock_now() - sr.br_wseen < 5000 )
    {
        return false;
    }
    return istrue( sr.br_w function_1a5ec9906adf7cfa( "in_fake_death" ) );
}

// The split clock has already excluded the actual intermission countdowns.
function rush_done( sr )
{
    sr.br_np = sr.times[ sr.times.size - 1 ];
    if ( sr.br_np < 0 )
    {
        sr.br_np = 0;
    }
    iprintlnbold( "^3Without breaks: ^7" + time_text( sr.br_np ) );
    nengine_store_load( "livesplit_bo7", "speedrun" );
    sr.br_best = nengine_store_get( "livesplit_bo7", sr.pb_key + "_nobreak" );
    if ( !isdefined( sr.br_best ) || sr.br_best == "" || int( sr.br_best ) > sr.br_np )
    {
        nengine_store_set( "livesplit_bo7", sr.pb_key + "_nobreak", "" + sr.br_np );
        nengine_store_save( "livesplit_bo7", "speedrun" );
        iprintlnbold( "^2New best without breaks" );
    }
}

// ZOMBIE COUNTER is remembered in kronos\redje_livesplit\settings.json, together with the default of
// boot_dvars at that moment: when that one changes, it counts again
function counter_load( sr )
{
    sr.counter_app = getdvar( @"redje_ls_enemy_counter" );
    nengine_store_load( "redje_livesplit", "settings" );
    sr.counter = nengine_store_get( "redje_livesplit", "counter" );
    if ( !( sr.counter === "0" || sr.counter === "1" ) || !( nengine_store_get( "redje_livesplit", "counter_app" ) === sr.counter_app ) )
    {
        sr.counter = sr.counter_app;
        return;
    }
    if ( sr.counter != sr.counter_app )
    {
        setdvar( @"redje_ls_enemy_counter", sr.counter );
    }
}

function counter_keep( sr )
{
    sr.counter_now = getdvar( @"redje_ls_enemy_counter" );
    if ( sr.counter_now === sr.counter )
    {
        return;
    }
    sr.counter = sr.counter_now;
    nengine_store_load( "redje_livesplit", "settings" );
    nengine_store_set( "redje_livesplit", "counter", sr.counter );
    nengine_store_set( "redje_livesplit", "counter_app", sr.counter_app );
    nengine_store_save( "redje_livesplit", "settings" );
}

function counter_step( sr )
{
    counter_keep( sr );
    available = 0;
    if ( isdefined( level.players ) && level.players.size == 1 && !istrue( level.gameended )
        && ( level.gametype === "zm_rb" || level.gametype === "zm_rb_survival" )
        && !( sr.map === "zm_sat_scarab" && ( sr.mode === "br" || sr.run_map_key === "zm_sat_scarab_br"
            || istrue( level.var_865fa84b8f7cc220 )
            || ( isdefined( level.var_337c966e1e2f1525 ) && isdefined( level.var_337c966e1e2f1525.var_624f382f9c0b1b73 ) ) ) )
        && getdvarint( @"zm_round_spawning_enabled", 1 ) > 0
        && utility::issharedfuncdefined( #"zombie", #"get_round_enemies" )
        && utility::flag( "zm_round_spawning_init_data_done" ) )
    {
        available = 1;
    }
    availability = "" + available;
    if ( getdvar( @"redje_ls_counter_available" ) != availability )
    {
        setdvar( @"redje_ls_counter_available", availability );
    }
    epoch = getdvar( @"redje_ls_counter_epoch" );
    enabled = available && getdvar( @"redje_ls_enemy_counter" ) == "1";
    if ( !enabled || !isdefined( sr.redje_ls_counter_epoch ) || sr.redje_ls_counter_epoch != epoch )
    {
        sr.redje_ls_counter_epoch = epoch;
        sr.redje_ls_counter_next = undefined;
        if ( getdvar( @"redje_ls_round_enemies" ) != "" )
        {
            setdvar( @"redje_ls_round_enemies", "" );
        }
        if ( !enabled )
        {
            return;
        }
    }

    now = gettime();
    if ( !isdefined( sr.redje_ls_counter_next ) )
    {
        sr.redje_ls_counter_next = now + 1000;
        return;
    }
    if ( now < sr.redje_ls_counter_next )
    {
        return;
    }
    sr.redje_ls_counter_next = now + 1000;
    enemies = utility::callsharedfunc( #"zombie", #"get_round_enemies" );
    value = "";
    if ( isdefined( enemies ) && isarray( enemies ) )
    {
        value = epoch + "|" + enemies.size;
    }
    if ( getdvar( @"redje_ls_round_enemies" ) != value )
    {
        setdvar( @"redje_ls_round_enemies", value );
    }
}

function fov_apply( delay )
{
    sr = level.ls_run;
    if ( delay > 0 )
    {
        wait delay;
    }
    // on the struct: locals came back undefined here
    sr.fov_a = "65";
    sr.fov_b = "1";
    if ( sr.fov === "1" )
    {
        sr.fov_a = "110";
        sr.fov_b = "1.1";
    }
    else if ( sr.fov === "2" )
    {
        sr.fov_a = "110";
        sr.fov_b = "1.3";
    }
    setdvar( @"cg_fov", sr.fov_a );
    setdvar( @"cg_fovscale", sr.fov_b );
    if ( sr.fov_a == "65" )
    {
        // DEFAULT is what the player had himself. Only the Lua knows that ( own_fov )
        setdvar( @"ls_exec", "redje_own_fov " + gettime() );
        return;
    }
    setdvar( @"ls_exec", "cg_fov " + sr.fov_a + " " + gettime() );
    wait 0.25;
    if ( sr.fov_a == "65" )
    {
        // DEFAULT was chosen in the meantime
        return;
    }
    setdvar( @"ls_exec", "cg_fovscale " + sr.fov_b + " " + gettime() );
}

function runlog( sr )
{
    level endon( #"game_ended" );
    // a run that got a new number (run_attempt_check) starts a new log
    level notify( #"redje_ls_runlog" );
    level endon( #"redje_ls_runlog" );
    if ( isdefined( sr.log_file ) )
    {
        // what the log before this one did not write yet
        runlog_write( sr );
    }
    sr.log_map = sr.run_map_key;
    sr.br_point = undefined;
    sr.br_point_split = undefined;
    sr.log_att = sr.att;
    sr.log_file = sr.run_map_key + "_" + sr.att;
    // the book of this log: MODE can go to the boss rush and its other book while this log still runs
    sr.log_book = sr.book + "_runlog";
    level.ls_runlog_add = &runlog_add;
    sr.log_wait = [];
    sr.log_route = [];
    sr.log_kept = 0;
    level thread runlog_game_over();
    sr.log_n = 0;
    sr.log_prev = [];
    sr.log_round = -1;
    sr.log_split = 0;
    sr.log_tick = 0;
    sr.log_pos = "";
    sub_init( sr );
    runlog_add( sr, 0, "START " + sr.run_map_key + " attempt " + sr.att + " mode " + sr.mode );
    while ( sr.log_att === sr.att )
    {
        // The next attempt does not begin until rush_wait returns.
        if ( sr.log_map != sr.run_map_key )
        {
            wait 0.25;
            continue;
        }
        runlog_tick( sr );
        sub_list( sr );
        runlog_pos( sr );
        if ( isdefined( sr.log_file ) && isdefined( level.ls_landing_fn ) )
        {
            [[ level.ls_landing_fn ]]( sr, run_now( sr ) - sr.start );
        }
        if ( sr.index >= sr.flags.size )
        {
            runlog_flush( sr );
            runlog_add( sr, run_now( sr ) - sr.start, "FINISHED" );
            // the run is over: this last block does not wait
            runlog_write( sr );
            return;
        }
        wait 0.25;
    }
}

function runlog_tick( sr )
{
    t = run_now( sr ) - sr.start;
    if ( isdefined( sr.log_file ) )
    {
        if ( sr.index != sr.log_split )
        {
            sr.log_split = sr.index;
            if ( sr.index > 0 && sr.index <= sr.names.size )
            {
                st = t;
                if ( isdefined( sr.times ) && isdefined( sr.times[ sr.index - 1 ] ) )
                {
                    st = sr.times[ sr.index - 1 ];
                }
                runlog_add( sr, st, "SPLIT " + sr.index + " " + sr.names[ sr.index - 1 ] + " (log " + t + ")" );
            }
        }
        r = round_now();
        if ( r != sr.log_round )
        {
            sr.log_round = r;
            runlog_add( sr, t, "ROUND " + r );
        }
    }
    if ( !isdefined( level.var_d5276f667352396b ) )
    {
        return;
    }
    i = 0;
    foreach ( q in level.var_d5276f667352396b )
    {
        i++;
        if ( isdefined( q ) )
        {
            bits = "";
            if ( isdefined( q.var_541f59354e1e2ddd ) )
            {
                foreach ( qstep in q.var_541f59354e1e2ddd )
                {
                    if ( isdefined( qstep ) && istrue( qstep.var_cb2962eb3d2eb963 ) )
                    {
                        bits = bits + "1";
                    }
                    else
                    {
                        bits = bits + "0";
                    }
                }
            }
            on = "-";
            if ( isdefined( q.var_7be076c9078045aa ) )
            {
                on = "" + q.var_7be076c9078045aa;
            }
            dn = "0";
            if ( istrue( q.var_cb2962eb3d2eb963 ) )
            {
                dn = "1";
            }
            line = "step " + on + " done " + dn + " " + bits;
            if ( !( sr.log_prev[ i ] === line ) )
            {
                if ( isdefined( sr.log_prev[ i ] ) )
                {
                    runlog_add( sr, t, "Q" + i + " " + line );
                    sub_step( sr, t, i, bits );
                }
                sr.log_prev[ i ] = line;
                sr.log_cnt[ i ] = sub_count( bits );
            }
        }
    }
}

function runlog_pos( sr )
{
    sr.log_tick++;
    if ( sr.log_map === "zm_sat_scarab_br" )
    {
        rush_position( sr );
    }
    else if ( isdefined( sr.log_file ) && sr.log_tick % 4 == 0 && isdefined( sr.host ) && isdefined( sr.host.origin ) )
    {
        o = sr.host.origin;
        sr.log_pos = sr.log_pos + int( ( run_now( sr ) - sr.start ) / 100 ) + "," + int( o[ 0 ] ) + "," + int( o[ 1 ] ) + "," + int( o[ 2 ] ) + ";";
    }
    if ( sr.log_tick % 80 == 0 )
    {
        stats_play( sr, 20000 );
        runlog_flush( sr );
    }
    // 2 seconds after the start and after stats_play, so those files are not written at the same moment
    if ( sr.log_tick >= 8 && ( !isdefined( sr.log_saved ) || gettime() - sr.log_saved >= 20000 ) )
    {
        runlog_write( sr );
    }
}

// BR only: milliseconds on the split clock, x, y, z, boss index.
// Include the first point after every hold, even for adjacent arenas.
function rush_position( sr )
{
    if ( !rush_ghost_live( sr ) || isdefined( sr.br_pause_start ) || !isdefined( sr.host.origin ) )
    {
        return;
    }
    first = !( sr.br_point_split === sr.index );
    if ( !first && sr.log_tick % 4 != 0 )
    {
        return;
    }
    ms = run_clock() - sr.start;
    if ( first )
    {
        ms = sr.index > 0 ? sr.times[ sr.index - 1 ] : 0;
    }
    if ( !first && ms <= sr.br_point )
    {
        return;
    }
    sr.br_point = ms;
    sr.br_point_split = sr.index;
    o = sr.host.origin;
    sr.log_pos = sr.log_pos + ms + "," + int( o[ 0 ] ) + "," + int( o[ 1 ] ) + "," + int( o[ 2 ] ) + "," + sr.index + ";";
}

// the route since the last part becomes the next part
function runlog_flush( sr )
{
    if ( !isdefined( sr.log_file ) )
    {
        return;
    }
    if ( sr.log_pos == "" )
    {
        return;
    }
    sr.log_route[ sr.log_route.size ] = sr.log_pos;
    sr.log_pos = "";
}

function runlog_add( sr, t, text )
{
    if ( !isdefined( sr.log_file ) )
    {
        return;
    }
    sr.log_n++;
    sr.log_wait[ sr.log_wait.size ] = "" + t + " | " + text;
}

// one block: the lines and the parts of the route that are not in the file yet
function runlog_write( sr )
{
    if ( sr.log_wait.size + sr.log_route.size == 0 )
    {
        return;
    }
    nengine_store_load( sr.log_book, sr.log_file );
    for ( sr.log_i = 0; sr.log_i < sr.log_wait.size; sr.log_i++ )
    {
        nengine_store_set( sr.log_book, "e" + ( 1001 + sr.log_n - sr.log_wait.size + sr.log_i ), sr.log_wait[ sr.log_i ] );
    }
    for ( sr.log_i = 0; sr.log_i < sr.log_route.size; sr.log_i++ )
    {
        nengine_store_set( sr.log_book, "p" + ( 1001 + sr.log_kept + sr.log_i ), sr.log_route[ sr.log_i ] );
    }
    sr.log_kept += sr.log_route.size;
    nengine_store_set( sr.log_book, "count", "" + sr.log_n );
    nengine_store_set( sr.log_book, "pcount", "" + sr.log_kept );
    nengine_store_save( sr.log_book, sr.log_file );
    sr.log_wait = [];
    sr.log_route = [];
    sr.log_saved = gettime();
}

// the match is over: the lines of the last seconds
function runlog_game_over()
{
    level endon( #"redje_ls_runlog" );
    level waittill( #"game_ended" );
    // from the level: a local can be gone after a wait
    runlog_write( level.ls_run );
}

function panel_join( arr, sep )
{
    out = "";
    if ( !isdefined( arr ) )
    {
        return out;
    }
    for ( i = 0; i < arr.size; i++ )
    {
        if ( i > 0 )
        {
            out = out + sep;
        }
        out = out + arr[ i ];
    }
    return out;
}

// best segments: kept per key in the store ("<map>_best", "<map>_pap_best", "<map>_r30_best"...) as "ms,ms,..."
// and updated each time a split ends faster than ever before
function panel_best_key( sr )
{
    key = sr.map;
    if ( isdefined( sr.pb_key ) )
    {
        key = sr.pb_key;
    }
    return key + "_best";
}

function panel_best_load( sr, st )
{
    st.bkey = panel_best_key( sr );
    st.best = [];
    st.bstr = book_read( sr.book, st.bkey );
    if ( isdefined( st.bstr ) && st.bstr != "" )
    {
        foreach ( part in strtok( st.bstr, "," ) )
        {
            st.best[ st.best.size ] = round_skipped( sr, int( part ) ) ? 0 : int( part );
        }
    }
    if ( st.best.size != sr.flags.size )
    {
        st.best = [];
    }
    st.nd = sr.times.size;
}

// Rounds of less than a second were skipped, not played: no best segment and no average
function round_skipped( sr, ms )
{
    return istrue( sr.counts_rounds ) && ms > 0 && ms < 1000;
}

function panel_best_text( sr, st )
{
    out = "";
    for ( i = 0; i < sr.flags.size; i++ )
    {
        if ( i > 0 )
        {
            out = out + ",";
        }
        if ( isdefined( st.best[ i ] ) )
        {
            out = out + st.best[ i ];
        }
        else
        {
            out = out + "0";
        }
    }
    return out;
}

function panel_best_update( sr, st )
{
    st.dirty = 0;
    while ( st.nd < sr.times.size )
    {
        st.seg = sr.times[ st.nd ];
        if ( st.nd > 0 )
        {
            st.seg = st.seg - sr.times[ st.nd - 1 ];
        }
        // two splits at the same moment: 0 is no best segment, just like in gold_track
        if ( st.seg > 0 && !round_skipped( sr, st.seg ) && ( !isdefined( st.best[ st.nd ] ) || st.best[ st.nd ] <= 0 || st.seg < st.best[ st.nd ] ) )
        {
            st.best[ st.nd ] = st.seg;
            st.dirty = 1;
        }
        st.nd++;
    }
    if ( st.dirty )
    {
        book_keep( sr.book, st.bkey, panel_best_text( sr, st ) );
    }
}

// the time on screen in ms, and whether it is running
function panel_time( ms, running )
{
    setdvar( "zm_tms", ms );
    setdvar( "zm_trun", running );
}

function panel_bridge()
{
    level endon( #"game_ended" );
    st = spawnstruct();
    st.active = 0;
    st.manual = 0;
    st.sent = "";
    st.nm_sent = "";
    st.pb_sent = "";
    st.bt_sent = "";

    setdvar( "zm_tms", 0 );
    setdvar( "zm_sr", 2 );
    setdvar( "zm_srmap", "" );
    setdvar( "zm_srnames", "" );
    setdvar( "zm_srpb", "" );
    setdvar( "zm_srbest", "" );
    setdvar( "zm_srt", "" );
    setdvar( "zm_sravg", "" );
    setdvar( "zm_srsub", "" );
    setdvar( "zm_split", 0 );
    setdvar( "zm_trun", 0 );
    setdvar( @"ls_rt", "0" );
    setdvar( @"ls_rtq", "0" );

    while ( !isdefined( level.players ) || level.players.size == 0 )
    {
        waitframe();
    }
    st.t0 = clock_now();
    st.game0 = gettime();

    while ( true )
    {
        sr = level.ls_run;
        if ( isdefined( sr ) && sr.run_map_key === "zm_sat_scarab_br" && istrue( sr.br_timing_aborted ) )
        {
            setdvar( "zm_sr", 2 );
            setdvar( "zm_trun", 0 );
            return;
        }
        if ( isdefined( sr ) && istrue( sr.timer_only ) )
        {
            if ( !st.active )
            {
                st.active = 1;
                setdvar( "zm_sr", 3 );
            }
            if ( isdefined( sr.start ) )
            {
                panel_time( run_now( sr ) - sr.start, 1 );
            }
            else
            {
                panel_time( 0, 0 );
            }
        }
        else if ( isdefined( sr ) && isdefined( sr.names ) && isdefined( sr.flags ) )
        {
            if ( !st.active )
            {
                st.active = 1;
                setdvar( "zm_sr", 1 );
            }
            // sent again when it changes (boss rush mode picked in the pause menu before the first split)
            st.map = istrue( sr.game_time ) ? sr.map : sr.run_map_key;
            if ( !( st.map_sent === st.map ) )
            {
                st.map_sent = st.map;
                setdvar( "zm_srmap", st.map );
            }
            // names and PB are re-sent when they change (PaP mode swaps the split list, a new PB replaces the old)
            st.nm = panel_join( sr.names, "|" );
            if ( st.nm != st.nm_sent )
            {
                st.nm_sent = st.nm;
                setdvar( "zm_srnames", st.nm );
            }
            st.pbs = panel_join( sr.pb, "," );
            if ( st.pbs != st.pb_sent )
            {
                st.pb_sent = st.pbs;
                setdvar( "zm_srpb", st.pbs );
            }
            st.key = "" + sr.index;
            st.times = panel_join( sr.times, "," );
            if ( !isdefined( st.bkey ) || st.bkey != panel_best_key( sr ) )
            {
                panel_best_load( sr, st );
            }
            if ( !( sr.run_map_key === "zm_sat_scarab_br" ) || ( sr.index >= sr.flags.size && rush_can_save( sr ) ) )
            {
                panel_best_update( sr, st );
            }
            st.bt = panel_best_text( sr, st );
            if ( st.bt != st.bt_sent )
            {
                st.bt_sent = st.bt;
                setdvar( "zm_srbest", st.bt );
            }
            if ( st.key != st.sent )
            {
                st.sent = st.key;
                setdvar( "zm_srt", st.times );
            }
            if ( !isdefined( sr.start ) || ( sr.run_map_key === "zm_sat_scarab_br" && !isdefined( sr.br_pause_total ) ) )
            {
                panel_time( 0, 0 );
            }
            else if ( sr.index >= sr.flags.size )
            {
                panel_time( sr.times[ sr.times.size - 1 ], 0 );
            }
            else
            {
                br_hold = sr.run_map_key === "zm_sat_scarab_br" && ( isdefined( sr.br_pause_start ) || isdefined( sr.br_end_at ) );
                panel_time( run_clock() - sr.start, !isdefined( sr.boss_down ) && !br_hold );
            }
        }
        else if ( clock_now() - st.t0 > 15000 )
        {
            // no splits for this map: own clock from the spawn, split by hand with F6
            if ( !st.manual )
            {
                st.manual = 1;
                setdvar( "zm_sr", 0 );
            }
            panel_time( istrue( level.redje_ls_game_time ) ? gettime() - st.game0 : clock_now() - st.t0, 1 );
        }
        waitframe();
    }
}

function sub_init( sr )
{
    sr.log_cnt = [];
    sr.sub_k = [];
    sr.sub_t = [];
    sub_refs( sr );
}

// the subsplits of the record: every MODE has its own, next to its own times. EASTER EGG: <map>_sub
function sub_refs( sr )
{
    sr.sub_ref_k = [];
    sr.sub_ref_t = [];
    sr.sub_str = book_read( sr.book, sr.pb_key + "_sub" );
    if ( isdefined( sr.sub_str ) && sr.sub_str != "" )
    {
        sr.sub_parts = strtok( sr.sub_str, "," );
        for ( sr.sub_j = 0; sr.sub_j < sr.sub_parts.size; sr.sub_j++ )
        {
            sr.sub_kv = strtok( sr.sub_parts[ sr.sub_j ], ":" );
            if ( sr.sub_kv.size == 2 )
            {
                sr.sub_ref_k[ sr.sub_ref_k.size ] = sr.sub_kv[ 0 ];
                sr.sub_ref_t[ sr.sub_ref_t.size ] = int( sr.sub_kv[ 1 ] );
            }
        }
    }
}

function sub_count( bits )
{
    level.ls_sub_n = 0;
    for ( level.ls_sub_c = 0; level.ls_sub_c < bits.size; level.ls_sub_c++ )
    {
        if ( bits[ level.ls_sub_c ] == "1" )
        {
            level.ls_sub_n++;
        }
    }
    return level.ls_sub_n;
}

// readable name of a sub-split key, with the step count of that quest when known
function sub_label( key )
{
    level.ls_sub_lp = strtok( key, "." );
    if ( level.ls_sub_lp.size != 2 )
    {
        return key;
    }
    level.ls_sub_q = level.ls_sub_lp[ 0 ];
    level.ls_sub_name = level.ls_sub_q;
    if ( isdefined( level.mapname ) && level.mapname == "zm_sat_locust" )
    {
        switch ( level.ls_sub_q )
        {
            case "Q5":
                level.ls_sub_name = "Pack-a-Punch";
                break;
            case "Q6":
                level.ls_sub_name = "JOTUNN";
                break;
            case "Q10":
                level.ls_sub_name = "Boss";
                break;
            case "Q11":
                level.ls_sub_name = "Main quest";
                break;
            case "Q12":
                level.ls_sub_name = "Reactor";
                break;
            case "Q13":
                level.ls_sub_name = "Compass";
                break;
        }
    }
    level.ls_sub_tot = "";
    if ( isdefined( level.var_d5276f667352396b ) )
    {
        level.ls_sub_qi = 0;
        foreach ( q in level.var_d5276f667352396b )
        {
            level.ls_sub_qi++;
            if ( "Q" + level.ls_sub_qi == level.ls_sub_q && isdefined( q ) && isdefined( q.var_541f59354e1e2ddd ) )
            {
                level.ls_sub_tot = "/" + q.var_541f59354e1e2ddd.size;
            }
        }
    }
    return level.ls_sub_name + " " + level.ls_sub_lp[ 1 ] + level.ls_sub_tot;
}

function sub_step( sr, t, i, bits )
{
    sr.sub_n = sub_count( bits );
    if ( !isdefined( sr.log_cnt[ i ] ) || sr.sub_n <= sr.log_cnt[ i ] )
    {
        return;
    }
    sr.sub_key = "Q" + i + "." + sr.sub_n;
    sr.sub_k[ sr.sub_k.size ] = sr.sub_key;
    sr.sub_t[ sr.sub_t.size ] = t;
}

function sub_save( sr )
{
    if ( !isdefined( sr.sub_k ) || sr.sub_k.size == 0 )
    {
        return;
    }
    sr.sub_save = "";
    for ( sr.sub_j = 0; sr.sub_j < sr.sub_k.size; sr.sub_j++ )
    {
        if ( sr.sub_j > 0 )
        {
            sr.sub_save = sr.sub_save + ",";
        }
        sr.sub_save = sr.sub_save + sr.sub_k[ sr.sub_j ] + ":" + sr.sub_t[ sr.sub_j ];
    }
    book_keep( sr.book, sr.pb_key + "_sub", sr.sub_save );
}

// ---------------------------------------------------------------- statistics (pause menu panel)
// Kept per map in kronos\livesplit_bo7\speedrun.json: fin_<map> finished runs, sum_<map> their total time (for the
// average), play_<map> ms played in logged runs. att_<map> (attempts) and the PB already exist.
// These count every MODE of the map together. The panel shows those of the chosen MODE: redje_att_, redje_fin_ and
// redje_sum_<pb key>. The first time the easter egg takes over what was counted until then. The boss rush was always apart.
function stats_get( sr, key )
{
    level.ls_st_v = book_read( sr.book, key );
    if ( !isdefined( level.ls_st_v ) || level.ls_st_v == "" )
    {
        return 0;
    }
    return int( level.ls_st_v );
}

// att, fin or sum of the chosen MODE
function stats_own( sr, what )
{
    level.ls_st_v = book_read( sr.book, "redje_" + what + "_" + sr.pb_key );
    if ( ( !isdefined( level.ls_st_v ) || level.ls_st_v == "" ) && sr.pb_key == sr.map_key )
    {
        return stats_get( sr, what + "_" + sr.map_key );
    }
    return ls_pbs_num( level.ls_st_v );
}

// a new attempt of the chosen MODE. The number in the corner and of the files stays the one of the map
function stats_attempt( sr )
{
    if ( sr.run_map_key === "zm_sat_scarab_br" )
    {
        return;
    }
    sr.own_att = stats_own( sr, "att" ) + 1;
    sr.own_key = sr.pb_key;
}

// only sets, run_new_attempt loads and saves
function stats_attempt_keep( sr )
{
    if ( sr.run_map_key === "zm_sat_scarab_br" )
    {
        return;
    }
    first = nengine_store_get( sr.book, "redje_att_" + sr.map_key );
    if ( !isdefined( first ) || first == "" )
    {
        foreach ( what in [ "att_", "fin_", "sum_" ] )
        {
            // att_ has this attempt in it already
            before = ls_pbs_num( nengine_store_get( sr.book, what + sr.map_key ) );
            nengine_store_set( sr.book, "redje_" + what + sr.map_key, "" + ( what == "att_" ? before - 1 : before ) );
        }
    }
    nengine_store_set( sr.book, "redje_att_" + sr.pb_key, "" + sr.own_att );
}

// MODE changed before the first split: the attempt goes along. To or from the boss rush it gets a new number instead
// (run_attempt_check)
function stats_new_mode( sr )
{
    if ( sr.run_map_key === "zm_sat_scarab_br" || !( sr.att_key === sr.run_map_key ) )
    {
        return;
    }
    if ( !( sr.own_key === sr.pb_key ) )
    {
        sr.own_att = stats_own( sr, "att" ) + 1;
        nengine_store_load( sr.book, "speedrun" );
        before = ls_pbs_num( nengine_store_get( sr.book, "redje_att_" + sr.own_key ) );
        nengine_store_set( sr.book, "redje_att_" + sr.own_key, "" + ( before - 1 ) );
        nengine_store_set( sr.book, "redje_att_" + sr.pb_key, "" + sr.own_att );
        nengine_store_save( sr.book, "speedrun" );
        sr.own_key = sr.pb_key;
    }
    sub_refs( sr );
    stats_push( sr );
    avg_push( sr );
}

function stats_push( sr )
{
    br = sr.run_map_key === "zm_sat_scarab_br";
    sr.st_fin = br ? stats_get( sr, "fin_" + sr.pb_key ) : stats_own( sr, "fin" );
    sr.st_sum = br ? stats_get( sr, "sum_" + sr.pb_key ) : stats_own( sr, "sum" );
    sr.st_play = stats_get( sr, "play_" + sr.map_key );
    sr.st_avg = 0;
    if ( sr.st_fin > 0 )
    {
        sr.st_avg = int( sr.st_sum / sr.st_fin );
    }
    sr.st_pb = 0;
    if ( isdefined( sr.pb ) && sr.pb.size > 0 )
    {
        sr.st_pb = sr.pb[ sr.pb.size - 1 ];
    }
    sr.st_att = 0;
    if ( isdefined( sr.att ) )
    {
        sr.st_att = br ? sr.att : sr.own_att;
    }
    setdvar( @"ls_stats", "" + sr.st_att + "|" + sr.st_fin + "|" + sr.st_pb + "|" + sr.st_avg + "|" + sr.st_play );
}

function ls_pbs_num( v )
{
    if ( !isdefined( v ) || v == "" )
    {
        return 0;
    }
    return int( v );
}

function stats_play( sr, ms )
{
    nengine_store_load( sr.book, "speedrun" );
    sr.st_v = nengine_store_get( sr.book, "play_" + sr.map_key );
    sr.st_n = 0;
    if ( isdefined( sr.st_v ) && sr.st_v != "" )
    {
        sr.st_n = int( sr.st_v );
    }
    nengine_store_set( sr.book, "play_" + sr.map_key, "" + ( sr.st_n + ms ) );
    nengine_store_save( sr.book, "speedrun" );
    stats_push( sr );
}

function stats_finish( sr, final_ms )
{
    br = sr.run_map_key === "zm_sat_scarab_br";
    record = br ? sr.pb_key : sr.map_key;
    sr.st_f = stats_get( sr, "fin_" + record ) + 1;
    sr.st_s = stats_get( sr, "sum_" + record ) + final_ms;
    sr.st_fin = stats_own( sr, "fin" ) + 1;
    sr.st_sum = stats_own( sr, "sum" ) + final_ms;
    nengine_store_load( sr.book, "speedrun" );
    nengine_store_set( sr.book, "fin_" + record, "" + sr.st_f );
    nengine_store_set( sr.book, "sum_" + record, "" + sr.st_s );
    if ( !br )
    {
        nengine_store_set( sr.book, "redje_fin_" + sr.pb_key, "" + sr.st_fin );
        nengine_store_set( sr.book, "redje_sum_" + sr.pb_key, "" + sr.st_sum );
    }
    nengine_store_save( sr.book, "speedrun" );
    stats_push( sr );
}

// ---------------------------------------------------------------- ghost run
// A run log (p1001.. = "tenths,x,y,z;" every second) is replayed: a zombie walks that route at the same run time.
// Routes are kept in their own store, kronos\livesplit_bo7_ghost\<map>_<attempt>.json (copied from the run log when a run
// sets a PB or a gold segment): reading them through the run log store mixed old runs into new run logs.
// Pause menu row GHOST: "1" PB = your PB run;
// "3" GOLD = your best segments: each segment walked by the run that set it, one after the other (sum of best);
// "2" FRIEND = a friend's run (his run log for this map as kronos\livesplit_bo7_friend\<map>.json); "0" off.
function ghost_has( sr )
{
    return !istrue( sr.counts_rounds );
}

function ghost_stop( sr )
{
    level notify( #"redje_ls_ghost_stop" );
    if ( isdefined( sr.ghost ) )
    {
        sr.ghost delete();
        sr.ghost = undefined;
    }
}

function rush_ghost_live( sr )
{
    return isdefined( sr.start ) && isdefined( sr.br_pause_total ) && sr.index < sr.flags.size
        && !istrue( sr.br_timing_aborted ) && !istrue( sr.br_restarting ) && !istrue( level.gameended )
        && player_playing( sr.host );
}

function ghost_run( sr )
{
    level endon( #"game_ended" );
    level endon( #"redje_ls_ghost_stop" );
    sr.gh_switch = undefined;
    sr.gh_br = sr.run_map_key === "zm_sat_scarab_br";
    if ( sr.gh_br && !rush_ghost_live( sr ) )
    {
        return;
    }
    sr.gh_mode = getdvar( @"ls_pghost" );
    if ( !isdefined( sr.pb_key ) || !ghost_has( sr ) || !( sr.gh_mode === "1" || sr.gh_mode === "2" || sr.gh_mode === "3" ) )
    {
        return;
    }
    sr.gh_runs = [];
    sr.gh_seg_run = [];
    sr.gh_seg_st = [];
    sr.gh_seg_end = [];
    if ( sr.gh_mode == "2" )
    {
        sr.gh_r = ghost_load( "livesplit_bo7_friend", sr.gh_br ? sr.run_map_key : sr.map, sr.gh_br );
        if ( !isdefined( sr.gh_r ) )
        {
            return;
        }
        sr.gh_runs[ 0 ] = sr.gh_r;
    }
    else if ( sr.gh_mode == "1" )
    {
        sr.gh_att = book_read( sr.book, "pbatt_" + sr.pb_key );
        if ( !isdefined( sr.gh_att ) || sr.gh_att == "" )
        {
            return;
        }
        sr.gh_r = ghost_load( sr.book + "_ghost", sr.run_map_key + "_" + sr.gh_att, sr.gh_br );
        if ( !isdefined( sr.gh_r ) )
        {
            return;
        }
        sr.gh_runs[ 0 ] = sr.gh_r;
    }
    else
    {
        nengine_store_load( sr.book, "speedrun" );
        sr.gh_ga = nengine_store_get( sr.book, "goldatt_" + sr.pb_key );
        sr.gh_gs = nengine_store_get( sr.book, "goldst_" + sr.pb_key );
        sr.gh_gd = nengine_store_get( sr.book, "golddur_" + sr.pb_key );
        if ( !isdefined( sr.gh_ga ) || !isdefined( sr.gh_gs ) || !isdefined( sr.gh_gd ) )
        {
            return;
        }
        sr.gh_ga = strtok( sr.gh_ga, "," );
        sr.gh_gs = strtok( sr.gh_gs, "," );
        sr.gh_gd = strtok( sr.gh_gd, "," );
        if ( sr.gh_ga.size != sr.flags.size || sr.gh_ga.size != sr.gh_gs.size || sr.gh_ga.size != sr.gh_gd.size )
        {
            return;
        }
        sr.gh_byatt = [];
        sr.gh_cum = 0;
        for ( sr.gh_s = 0; sr.gh_s < sr.gh_ga.size; sr.gh_s++ )
        {
            sr.gh_key = "a" + sr.gh_ga[ sr.gh_s ];
            if ( !isdefined( sr.gh_byatt[ sr.gh_key ] ) )
            {
                sr.gh_r = ghost_load( sr.book + "_ghost", sr.run_map_key + "_" + sr.gh_ga[ sr.gh_s ], sr.gh_br );
                if ( !isdefined( sr.gh_r ) )
                {
                    // no route for this segment: the ghost waits out that segment hidden
                    sr.gh_r = spawnstruct();
                    sr.gh_r.missing = 1;
                }
                sr.gh_byatt[ sr.gh_key ] = sr.gh_runs.size;
                sr.gh_runs[ sr.gh_runs.size ] = sr.gh_r;
            }
            sr.gh_seg_run[ sr.gh_s ] = sr.gh_byatt[ sr.gh_key ];
            sr.gh_seg_st[ sr.gh_s ] = int( sr.gh_gs[ sr.gh_s ] );
            sr.gh_cum = sr.gh_cum + int( sr.gh_gd[ sr.gh_s ] );
            sr.gh_seg_end[ sr.gh_s ] = sr.gh_cum;
        }
    }
    if ( !isdefined( sr.host ) )
    {
        return;
    }
    if ( sr.gh_br )
    {
        sr.gh_any = 0;
        foreach ( route in sr.gh_runs )
        {
            if ( !istrue( route.missing ) )
            {
                sr.gh_any = 1;
            }
        }
        if ( !sr.gh_any )
        {
            return;
        }
    }
    // Boss Rush waits for a live, ordinary zombie throughout the active run.
    sr.gh_att_wait = 0;
    sr.gh_model = undefined;
    while ( !isdefined( sr.gh_model ) && ( sr.gh_br || sr.gh_att_wait < 1200 ) )
    {
        if ( sr.gh_br && !rush_ghost_live( sr ) )
        {
            return;
        }
        foreach ( gh_ai in getaiarray() )
        {
            if ( !isdefined( sr.gh_model ) && isdefined( gh_ai ) && isalive( gh_ai ) && isdefined( gh_ai.model ) && !istrue( gh_ai.isboss ) )
            {
                // isboss can be absent on bosses. Unknown classes must never supply a Boss Rush model.
                if ( sr.gh_br && !( gh_ai.type === "zombie" && gh_ai.aicategory === "normal"
                    && gh_ai.subclass === "zombie_base" && gh_ai.model != "" ) )
                {
                    continue;
                }
                sr.gh_model = gh_ai.model;
            }
        }
        if ( !isdefined( sr.gh_model ) )
        {
            sr.gh_att_wait++;
            wait 0.5;
        }
    }
    if ( !isdefined( sr.gh_model ) )
    {
        return;
    }
    if ( sr.gh_br )
    {
        while ( isdefined( sr.br_pause_start ) && rush_ghost_live( sr ) )
        {
            waitframe();
        }
        if ( !rush_ghost_live( sr ) )
        {
            return;
        }
    }
    sr.gh_spawnpos = sr.host.origin;
    foreach ( gh_run in sr.gh_runs )
    {
        if ( !istrue( gh_run.missing ) )
        {
            sr.gh_spawnpos = gh_run.p[ 0 ];
        }
    }
    sr.ghost = utility::spawn_model( sr.gh_model, sr.gh_spawnpos, ( 0, 0, 0 ) );
    if ( !isdefined( sr.ghost ) )
    {
        return;
    }
    sr.ghost notsolid();
    sr.gh_att_run = sr.att;
    while ( sr.gh_att_run === sr.att && sr.index < sr.flags.size && isdefined( sr.ghost ) )
    {
        if ( sr.gh_br && !rush_ghost_live( sr ) )
        {
            break;
        }
        // MODE can still change in the pause menu before the first split
        if ( getdvar( @"ls_pghost" ) == "0" || !ghost_has( sr ) )
        {
            sr.ghost hide();
        }
        else
        {
            if ( sr.gh_br && isdefined( sr.br_pause_start ) )
            {
                waitframe();
                continue;
            }
            sr.ghost show();
            sr.gh_now = ( sr.gh_br ? run_clock() : run_now( sr ) ) - sr.start;
            sr.gh_run = sr.gh_runs[ 0 ];
            sr.gh_tt = sr.gh_now;
            if ( sr.gh_seg_end.size > 0 )
            {
                // gold: the segment the ghost is in, and the time inside the run that set it
                sr.gh_s = sr.gh_seg_end.size - 1;
                for ( sr.gh_k = sr.gh_seg_end.size - 1; sr.gh_k >= 0; sr.gh_k-- )
                {
                    if ( sr.gh_now < sr.gh_seg_end[ sr.gh_k ] )
                    {
                        sr.gh_s = sr.gh_k;
                    }
                }
                sr.gh_prev = 0;
                if ( sr.gh_s > 0 )
                {
                    sr.gh_prev = sr.gh_seg_end[ sr.gh_s - 1 ];
                }
                sr.gh_run = sr.gh_runs[ sr.gh_seg_run[ sr.gh_s ] ];
                sr.gh_tt = sr.gh_seg_st[ sr.gh_s ] + ( sr.gh_now - sr.gh_prev );
            }
            if ( istrue( sr.gh_run.missing ) )
            {
                sr.ghost hide();
            }
            else
            {
                ghost_step( sr, sr.gh_run, sr.gh_tt );
            }
        }
        if ( sr.gh_br )
        {
            waitframe();
        }
        else
        {
            wait 0.25;
        }
    }
    if ( isdefined( sr.ghost ) )
    {
        sr.ghost delete();
    }
}

// one run log -> struct with .t (ms) and .p (positions), or undefined
function ghost_load( store, file, br )
{
    run = spawnstruct();
    // a file that is not there leaves the one before it in the memory of the store
    if ( !istrue( nengine_store_load( store, file ) ) )
    {
        return undefined;
    }
    run.cnt = nengine_store_get( store, "pcount" );
    if ( br )
    {
        if ( !isstring( run.cnt ) || run.cnt.size == 0 || run.cnt.size > 4 || !( ( "" + int( run.cnt ) ) === run.cnt ) || int( run.cnt ) > 1000 )
        {
            return undefined;
        }
        run.arena = [];
        run.n = 0;
    }
    if ( !isdefined( run.cnt ) || run.cnt == "" )
    {
        return undefined;
    }
    run.t = [];
    run.p = [];
    run.j = 0;
    for ( run.c = 1; run.c <= int( run.cnt ); run.c++ )
    {
        run.chunk = nengine_store_get( store, "p" + ( 1000 + run.c ) );
        if ( br && ( !isstring( run.chunk ) || run.chunk.size == 0 || run.chunk.size > 2048 ) )
        {
            return undefined;
        }
        if ( !isdefined( run.chunk ) )
        {
            continue;
        }
        run.pts = strtok( run.chunk, ";" );
        for ( run.i = 0; run.i < run.pts.size; run.i++ )
        {
            run.v = strtok( run.pts[ run.i ], "," );
            if ( br )
            {
                if ( !rush_point_read( run ) )
                {
                    return undefined;
                }
            }
            else if ( run.v.size == 4 )
            {
                run.t[ run.t.size ] = int( run.v[ 0 ] ) * 100;
                run.p[ run.p.size ] = ( float( run.v[ 1 ] ), float( run.v[ 2 ] ), float( run.v[ 3 ] ) );
            }
        }
        if ( run.c % 10 == 0 )
        {
            waitframe();
        }
    }
    if ( !br )
    {
        run.n = run.t.size;
    }
    if ( run.n < 2 )
    {
        return undefined;
    }
    return run;
}

// BR never accepts the four-column EE format, including a renamed FRIEND file.
function rush_point_read( run )
{
    if ( run.v.size != 5 )
    {
        return false;
    }
    foreach ( field in run.v )
    {
        if ( field.size > 9 || !( ( "" + int( field ) ) === field ) )
        {
            return false;
        }
    }
    ms = int( run.v[ 0 ] );
    arena = int( run.v[ 4 ] );
    n = run.n;
    if ( arena < 0 || arena > 5 || ms < 0 || ( n == 0 && ( ms != 0 || arena != 0 ) ) )
    {
        return false;
    }
    // A kill may be confirmed seconds after the bar vanished. The next arena
    // starts at the committed split. Discard provisional points past that time.
    if ( n > 0 && arena == run.arena[ n - 1 ] + 1 )
    {
        while ( n > 1 && run.arena[ n - 2 ] == arena - 1 && run.t[ n - 1 ] >= ms )
        {
            n--;
        }
    }
    if ( n > 0 && ( ms <= run.t[ n - 1 ] || arena < run.arena[ n - 1 ] || arena > run.arena[ n - 1 ] + 1 ) )
    {
        return false;
    }
    for ( i = 1; i <= 3; i++ )
    {
        if ( int( run.v[ i ] ) < -131072 || int( run.v[ i ] ) > 131072 )
        {
            return false;
        }
    }
    run.t[ n ] = ms;
    run.n = n + 1;
    run.arena[ n ] = arena;
    run.p[ n ] = ( float( run.v[ 1 ] ), float( run.v[ 2 ] ), float( run.v[ 3 ] ) );
    return true;
}

// put the ghost where the run was at time tt (ms), between the two logged points around it
function ghost_step( sr, run, tt )
{
    if ( run.j > 0 && run.t[ run.j ] > tt )
    {
        run.j = 0;
    }
    while ( run.j < run.n - 2 && run.t[ run.j + 1 ] <= tt )
    {
        run.j++;
    }
    sr.gh_a = run.p[ run.j ];
    sr.gh_b = run.p[ run.j + 1 ];
    sr.gh_span = run.t[ run.j + 1 ] - run.t[ run.j ];
    sr.gh_f = 0;
    if ( sr.gh_span > 0 )
    {
        sr.gh_f = ( tt - run.t[ run.j ] ) / sr.gh_span;
    }
    if ( sr.gh_f < 0 )
    {
        sr.gh_f = 0;
    }
    if ( sr.gh_f > 1 )
    {
        sr.gh_f = 1;
    }
    // Never interpolate across a break or a teleport within a fight (including vertical jumps).
    if ( sr.gh_br && ( run.arena[ run.j ] != run.arena[ run.j + 1 ] || distance( sr.gh_a, sr.gh_b ) > 512 ) )
    {
        sr.ghost.origin = tt < run.t[ run.j + 1 ] ? sr.gh_a : sr.gh_b;
        return;
    }
    sr.gh_pos = sr.gh_a + ( sr.gh_b - sr.gh_a ) * sr.gh_f;
    if ( distance2d( sr.gh_a, sr.gh_b ) > 8 )
    {
        sr.gh_ang = vectortoangles( sr.gh_b - sr.gh_a );
        sr.ghost.angles = ( 0, sr.gh_ang[ 1 ], 0 );
    }
    if ( sr.gh_br )
    {
        // No move left running over a hold, a GOLD change or a jump.
        sr.ghost.origin = sr.gh_pos;
        return;
    }
    sr.ghost moveto( sr.gh_pos, 0.25 );
}

// a split just finished: if its segment is the fastest so far, remember which run set it and where it started
// (goldatt_ / goldst_ / golddur_<pb key>, one value per split) for the GOLD ghost
function gold_track( sr, i )
{
    sr.gt_start = 0;
    if ( i > 0 )
    {
        sr.gt_start = sr.times[ i - 1 ];
    }
    sr.gt_seg = sr.times[ i ] - sr.gt_start;
    if ( sr.gt_seg <= 0 || round_skipped( sr, sr.gt_seg ) )
    {
        return;
    }
    avg_add( sr, i, sr.gt_seg );
    nengine_store_load( sr.book, "speedrun" );
    sr.gt_a = gold_list( nengine_store_get( sr.book, "goldatt_" + sr.pb_key ), sr.flags.size );
    sr.gt_s = gold_list( nengine_store_get( sr.book, "goldst_" + sr.pb_key ), sr.flags.size );
    sr.gt_d = gold_list( nengine_store_get( sr.book, "golddur_" + sr.pb_key ), sr.flags.size );
    if ( int( sr.gt_d[ i ] ) > 0 && !round_skipped( sr, int( sr.gt_d[ i ] ) ) && sr.gt_seg >= int( sr.gt_d[ i ] ) )
    {
        return;
    }
    sr.gt_a[ i ] = "" + sr.att;
    sr.gt_s[ i ] = "" + sr.gt_start;
    sr.gt_d[ i ] = "" + sr.gt_seg;
    nengine_store_set( sr.book, "goldatt_" + sr.pb_key, panel_join( sr.gt_a, "," ) );
    nengine_store_set( sr.book, "goldst_" + sr.pb_key, panel_join( sr.gt_s, "," ) );
    nengine_store_set( sr.book, "golddur_" + sr.pb_key, panel_join( sr.gt_d, "," ) );
    nengine_store_save( sr.book, "speedrun" );
    ghost_save( sr );
}

// copy this run's route (p1001.. from the run log) to kronos\livesplit_bo7_ghost\<map>_<attempt>.json for the ghost
function ghost_save( sr )
{
    // All BR golds and the PB are committed together, so one route write suffices.
    if ( sr.run_map_key === "zm_sat_scarab_br" && ( istrue( sr.br_saved ) || !rush_can_save( sr ) ) )
    {
        return;
    }
    if ( !ghost_has( sr ) )
    {
        return;
    }
    if ( !isdefined( sr.log_file ) )
    {
        return;
    }
    if ( sr.log_map != sr.run_map_key )
    {
        return;
    }
    runlog_flush( sr );
    sr.gs_cnt = sr.log_kept + sr.log_route.size;
    if ( sr.gs_cnt == 0 )
    {
        return;
    }
    if ( sr.log_kept > 0 )
    {
        loaded = nengine_store_load( sr.log_book, sr.log_file );
        if ( sr.run_map_key === "zm_sat_scarab_br" && !istrue( loaded ) )
        {
            return;
        }
    }
    nengine_store_load( sr.book + "_ghost", sr.run_map_key + "_" + sr.att );
    for ( sr.gs_c = 0; sr.gs_c < sr.gs_cnt; sr.gs_c++ )
    {
        // the parts that are in the run log already, and then the ones that still wait
        if ( sr.gs_c < sr.log_kept )
        {
            sr.gs_v = nengine_store_get( sr.log_book, "p" + ( 1001 + sr.gs_c ) );
        }
        else
        {
            sr.gs_v = sr.log_route[ sr.gs_c - sr.log_kept ];
        }
        if ( sr.run_map_key === "zm_sat_scarab_br" && !isstring( sr.gs_v ) )
        {
            return;
        }
        if ( isdefined( sr.gs_v ) )
        {
            nengine_store_set( sr.book + "_ghost", "p" + ( 1001 + sr.gs_c ), sr.gs_v );
        }
    }
    nengine_store_set( sr.book + "_ghost", "pcount", "" + sr.gs_cnt );
    nengine_store_save( sr.book + "_ghost", sr.run_map_key + "_" + sr.att );
    if ( sr.run_map_key === "zm_sat_scarab_br" )
    {
        sr.br_saved = 1;
    }
}

// ---------------------------------------------------------------- average segments (run prediction)
// avgsum_ / avgcnt_<pb key>: per split the sum and count of all finished segments; zm_sravg = averages in ms
function avg_add( sr, i, seg )
{
    nengine_store_load( sr.book, "speedrun" );
    sr.av_s = gold_list( nengine_store_get( sr.book, "avgsum_" + sr.pb_key ), sr.flags.size );
    sr.av_c = gold_list( nengine_store_get( sr.book, "avgcnt_" + sr.pb_key ), sr.flags.size );
    avg_skipped( sr );
    sr.av_s[ i ] = "" + ( int( sr.av_s[ i ] ) + seg );
    sr.av_c[ i ] = "" + ( int( sr.av_c[ i ] ) + 1 );
    nengine_store_set( sr.book, "avgsum_" + sr.pb_key, panel_join( sr.av_s, "," ) );
    nengine_store_set( sr.book, "avgcnt_" + sr.pb_key, panel_join( sr.av_c, "," ) );
    nengine_store_save( sr.book, "speedrun" );
    avg_push( sr );
}

// averages with a skipped round in them came from a run that was not played: start again
function avg_skipped( sr )
{
    sr.av_bad = 0;
    for ( sr.av_i = 0; sr.av_i < sr.flags.size; sr.av_i++ )
    {
        if ( int( sr.av_c[ sr.av_i ] ) > 0 && round_skipped( sr, int( int( sr.av_s[ sr.av_i ] ) / int( sr.av_c[ sr.av_i ] ) ) ) )
        {
            sr.av_bad = 1;
        }
    }
    if ( sr.av_bad )
    {
        sr.av_s = gold_list( "", sr.flags.size );
        sr.av_c = gold_list( "", sr.flags.size );
    }
}

function avg_push( sr )
{
    if ( !isdefined( sr.pb_key ) )
    {
        return;
    }
    nengine_store_load( sr.book, "speedrun" );
    sr.av_s = gold_list( nengine_store_get( sr.book, "avgsum_" + sr.pb_key ), sr.flags.size );
    sr.av_c = gold_list( nengine_store_get( sr.book, "avgcnt_" + sr.pb_key ), sr.flags.size );
    avg_skipped( sr );
    sr.av_out = [];
    for ( sr.av_i = 0; sr.av_i < sr.flags.size; sr.av_i++ )
    {
        sr.av_out[ sr.av_i ] = "0";
        if ( int( sr.av_c[ sr.av_i ] ) > 0 )
        {
            sr.av_out[ sr.av_i ] = "" + int( int( sr.av_s[ sr.av_i ] ) / int( sr.av_c[ sr.av_i ] ) );
        }
    }
    setdvar( "zm_sravg", panel_join( sr.av_out, "," ) );
}

// "a,b,c" -> array of n strings ("0" where nothing is known yet). Another number = made for other splits: start again
function gold_list( str, n )
{
    level.ls_gl = [];
    if ( isdefined( str ) && str != "" )
    {
        level.ls_gl = strtok( str, "," );
    }
    if ( level.ls_gl.size != n )
    {
        level.ls_gl = [];
    }
    while ( level.ls_gl.size < n )
    {
        level.ls_gl[ level.ls_gl.size ] = "0";
    }
    return level.ls_gl;
}

// subsplits under the current split (like LiveSplit): the PB run's quest steps inside this segment, with this run's
// time where done. zm_srsub = "label,pb ms,this run ms (0 = not yet);..."
function sub_list( sr )
{
    sr.sl_out = "";
    if ( isdefined( sr.pb ) && sr.pb.size > sr.index && sr.sub_ref_k.size > 0 )
    {
        sr.sl_lo = 0;
        if ( sr.index > 0 )
        {
            sr.sl_lo = sr.pb[ sr.index - 1 ];
        }
        sr.sl_hi = sr.pb[ sr.index ];
        for ( sr.sl_j = 0; sr.sl_j < sr.sub_ref_k.size; sr.sl_j++ )
        {
            if ( sr.sub_ref_t[ sr.sl_j ] > sr.sl_lo && sr.sub_ref_t[ sr.sl_j ] <= sr.sl_hi )
            {
                sr.sl_cur = 0;
                for ( sr.sl_m = 0; sr.sl_m < sr.sub_k.size; sr.sl_m++ )
                {
                    if ( sr.sub_k[ sr.sl_m ] == sr.sub_ref_k[ sr.sl_j ] )
                    {
                        sr.sl_cur = sr.sub_t[ sr.sl_m ];
                    }
                }
                if ( sr.sl_out != "" )
                {
                    sr.sl_out = sr.sl_out + ";";
                }
                sr.sl_out = sr.sl_out + sub_label( sr.sub_ref_k[ sr.sl_j ] ) + "," + sr.sub_ref_t[ sr.sl_j ] + "," + sr.sl_cur;
            }
        }
    }
    if ( !( sr.sl_out === sr.sl_sent ) )
    {
        sr.sl_sent = sr.sl_out;
        setdvar( "zm_srsub", sr.sl_out );
    }
}

// Thanks to Fuzion28, who made the first timer and splits this mod grew out of.
