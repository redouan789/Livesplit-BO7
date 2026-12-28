#using script_5b24a895b2f8c407;
#using scripts\common\utility;
#using scripts\mp\zm\systems\zm_quest;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Livesplit BO7, Kowakujo. Links against a script of this map, so it only loads there. Only with RNG: PATCHED:
// the answers of the mystery, the clock code 2-5-6-10, the banners 1-2-6-4-4-6 and their spots are fixed, the coin is at the box
// nearest to the spawn, and the toxic charge is done after one kill.
// Numbers like r.205 below are lines of script_5b24a895b2f8c407.gsc of the game.

autoexec redje_kw_init()
{
    level thread redje_kw_myst_early();
    level thread redje_kw_main();
}

// The mystery store is read right after quest init (r.207), long before the pause-menu choices are loaded
// (ls_rng_ready). So read the saved RNG choice from the store ourselves; without a saved choice it is REAL.
redje_kw_patched_early()
{
    nengine_store_load( "livesplit_bo7", "speedrun" );
    level.zkw_v = nengine_store_get( "livesplit_bo7", "rng_fish" );
    return level.zkw_v === "1";
}

// ---------------------------------------------------------------------------------------------------------------------
// 1. Mystery (K1). Queststore hash_bdb609e170f7f8b1 / hash_31a970df2e88b6ab is a bit field (r.205-250):
//    8407201 = bits 0, 5 (merchant), 7 (pufferfish), 11 (horse), 14, 23 -> method _paralysis, zodiac number 23.
//    When the store is set the game does not roll, it reads the bits (function_24ae2266c03ce254).
// ---------------------------------------------------------------------------------------------------------------------
redje_kw_myst_early()
{
    level endon( #"game_ended" );
    utility::flag_wait( "zm_quest_initialized" );
    level.zkw_myst = "uit";
    if ( !redje_kw_patched_early() )
    {
        level.zkw_myst_done = 1;
        return;
    }
    level.zkw_store_before = level zm_quest::function_73720cdf21c3cfd7( #"hash_bdb609e170f7f8b1", #"hash_31a970df2e88b6ab" );
    level zm_quest::function_4eefe6de31f5ddab( #"hash_bdb609e170f7f8b1", #"hash_31a970df2e88b6ab", 8407201 );
    utility::flag_wait( "mq_mss_init_complete" );
    level.zkw_mq = level.hornet_mq;
    level.zkw_info = level.zkw_mq.var_ae406a1876805d9e;
    level zm_quest::function_4eefe6de31f5ddab( #"hash_bdb609e170f7f8b1", #"hash_31a970df2e88b6ab", 8407201 );
    level.zkw_info.var_a8a5b45b54e68519 = 7;
    level.zkw_info.var_45826a2c03d171c9 = 5;
    level.zkw_info.var_7561d869389158cf = 23;
    level.zkw_mq.var_6d782833c5091fad.var_f4603954af61874 = "_paralysis";
    level.zkw_mq.var_6d782833c5091fad.var_3caa7b068d2f476b = 23;
    level.zkw_store = level zm_quest::function_73720cdf21c3cfd7( #"hash_bdb609e170f7f8b1", #"hash_31a970df2e88b6ab" );
    if ( level.zkw_store === 8407201 && level.zkw_info.var_a8a5b45b54e68519 === 7 && level.zkw_info.var_45826a2c03d171c9 === 5 && level.zkw_info.var_7561d869389158cf === 23 )
    {
        level.zkw_myst = "ja";
    }
    else
    {
        level.zkw_myst = "nee";
    }
    // Poster (r.9400) and zodiac answer (r.248, function_497d9478ac63940c) come from var_80e2d83e1c46eea0 (1-3),
    // which is rolled again every match (r.314). Only change it while the poster is not spawned yet; the answer
    // (var_27f7bdd4ae02e1c6) is only read when the zodiac is solved (r.423), so it is recomputed here.
    level.zkw_poster_game = level.zkw_mq.var_6d782833c5091fad.var_80e2d83e1c46eea0;
    level.zkw_poster_set = 0;
    if ( !isdefined( level.zkw_mq.var_b13513a678ed761 ) )
    {
        level.zkw_mq.var_6d782833c5091fad.var_80e2d83e1c46eea0 = 2;
        level.zkw_info.var_27f7bdd4ae02e1c6 = redje_kw_zodiac( level.zkw_info.var_a8a5b45b54e68519, level.zkw_info.var_7561d869389158cf, 2 );
        level.zkw_poster_set = 1;
    }
    level.zkw_info.var_27f7bdd4ae02e1c6 = redje_kw_zodiac( level.zkw_info.var_a8a5b45b54e68519, level.zkw_info.var_7561d869389158cf, level.zkw_mq.var_6d782833c5091fad.var_80e2d83e1c46eea0 );
    level.zkw_zod = level.zkw_info.var_27f7bdd4ae02e1c6;
    level.zkw_myst_done = 1;
}

// copy of function_497d9478ac63940c (r.330-395) with the poster number as a parameter
redje_kw_zodiac( a8a5, n7561, poster )
{
    v3985 = 1;
    v2406 = 2;
    v3efa = 1;
    if ( poster == 2 )
    {
        v3985 = 2;
        v2406 = 3;
        v3efa = 2;
    }
    else if ( poster == 3 )
    {
        v3985 = 3;
        v2406 = 4;
        v3efa = 2;
    }
    sub = v3985;
    if ( a8a5 == 6 )
    {
        sub = v3efa;
    }
    else if ( a8a5 == 8 )
    {
        sub = v2406;
    }
    base = n7561 - 18;
    if ( base - sub < 0 )
    {
        base += 12;
    }
    return base - sub;
}

// ---------------------------------------------------------------------------------------------------------------------
// main: the other parts wait for the pause-menu choices (as livesplit_astra.gsc / livesplit_ashes.gsc)
// ---------------------------------------------------------------------------------------------------------------------
redje_kw_main()
{
    level endon( #"game_ended" );
    level.zkw_wait = 0;
    while ( !isdefined( level.ls_practice ) && level.zkw_wait < 900 )
    {
        level.zkw_wait++;
        wait 0.1;
    }
    if ( !isdefined( level.ls_practice ) )
    {
        return;
    }
    level.zkw_wait = 0;
    while ( !isdefined( level.ls_rng_ready ) && level.zkw_wait < 1200 )
    {
        level.zkw_wait++;
        wait 0.1;
    }
    if ( getdvar( @"ls_ofish" ) != "1" )
    {
        return;
    }
    setdvar( @"ls_rngon", "1" );
    level.zkw_line_clock = "";
    setdvar( "ls_kowakujo2", "" );
    level thread redje_kw_myst_report();
    level thread redje_kw_menu_keep();
    level thread redje_kw_clock();
    level thread redje_kw_purse();
    level thread redje_kw_kills();
}

redje_kw_myst_report()
{
    level endon( #"game_ended" );
    level.zkw_wait = 0;
    while ( !isdefined( level.zkw_myst_done ) && level.zkw_wait < 600 )
    {
        level.zkw_wait++;
        wait 0.1;
    }
    while ( gettime() < 15000 )
    {
        wait 0.5;
    }
    if ( !isdefined( level.zkw_myst_done ) )
    {
        return;
    }
    if ( isdefined( level.hornet_mq ) && isdefined( level.hornet_mq.var_ae406a1876805d9e ) && isdefined( level.hornet_mq.var_ae406a1876805d9e.var_27f7bdd4ae02e1c6 ) )
    {
        level.zkw_zod = level.hornet_mq.var_ae406a1876805d9e.var_27f7bdd4ae02e1c6;
        redje_kw_menu_line();
    }
}

redje_kw_menu_keep()
{
    level endon( #"game_ended" );
    while ( true )
    {
        wait 2;
        if ( isdefined( level.zkw_menu ) && level.zkw_menu != "" )
        {
            setdvar( "ls_kowakujo", level.zkw_menu );
        }
        if ( isdefined( level.zkw_menu2 ) && level.zkw_menu2 != "" )
        {
            setdvar( "ls_kowakujo2", level.zkw_menu2 );
        }
    }
}

redje_kw_menu_line()
{
    level.zkw_menu = "";
    if ( isdefined( level.zkw_myst ) && level.zkw_myst == "ja" )
    {
        level.zkw_menu = "Board: Comb, Abacus, Pufferfish, Horse Statue, Crest";
    }
    if ( isdefined( level.zkw_zod ) )
    {
        level.zkw_animals = [ "Horse", "Goat", "Monkey", "Rooster", "Dog", "Boar", "Rat", "Ox", "Tiger", "Hare", "Dragon", "Snake" ];
        if ( level.zkw_menu != "" )
        {
            level.zkw_menu += "~";
        }
        if ( level.zkw_zod >= 0 && level.zkw_zod < 12 )
        {
            level.zkw_menu += "Zodiac dial: " + level.zkw_animals[ level.zkw_zod ];
            if ( isdefined( level.zkw_coin ) )
            {
                level.zkw_menu += "|Coin: " + level.zkw_coin;
            }
        }
        else
        {
            level.zkw_menu += "Zodiac " + level.zkw_zod;
        }
    }
    level.zkw_menu2 = "";
    if ( isdefined( level.zkw_line_clock ) && level.zkw_line_clock != "" )
    {
        level.zkw_menu2 = "Flags: " + level.zkw_line_clock;
    }
    setdvar( "ls_kowakujo", level.zkw_menu );
    setdvar( "ls_kowakujo2", level.zkw_menu2 );
}

// ---------------------------------------------------------------------------------------------------------------------
// 2. Clock + banners (K2). function_d40215239bfba47c (r.12671) rolls the 6 banner values (var_33fb16a4e407766e) and
//    the 4 code values (var_3a8e0d6da85ce85f), shuffles the 4 zones (var_811becafc86eae7e) and gives them the
//    visuals 1-4. It runs at the start, at step 29 (r.12498, then 0.5 s until the clock hand turns) and after a failed
//    special round (r.13319). The zone check is zone[i] sum == code[i] (r.12876). Banner i lands on start spot i
//    (r.12955). So after every roll: fixed values, zones and start spots sorted by position, visuals again.
//    Solution: 2 = banner 2, 5 = 1+4, 6 = banner 6, 10 = 4+6.
// ---------------------------------------------------------------------------------------------------------------------
redje_kw_clock()
{
    level endon( #"game_ended" );
    level endon( #"mq_step_30_complete" );
    level.zkw_bnr = [ 1, 2, 6, 4, 4, 6 ];
    level.zkw_code = [ 2, 5, 6, 10 ];
    level.zkw_sol = [ "2", "1+4", "6", "4+6" ];
    level.zkw_line_clock = "Stables 2|Courtyard 1+4|Outer Ward 6|Garden 4+6";
    while ( true )
    {
        redje_kw_clock_fix();
        waitframe();
    }
}

redje_kw_clock_fix()
{
    if ( !isdefined( level.hornet_mq ) || !isdefined( level.hornet_mq.var_655ae33163307740 ) || !isdefined( level.hornet_mq.var_4098063bf2feb2c5 ) )
    {
        return;
    }
    cl = level.hornet_mq.var_655ae33163307740;
    zn = level.hornet_mq.var_4098063bf2feb2c5;
    if ( !isarray( cl.var_33fb16a4e407766e ) || !isarray( cl.var_3a8e0d6da85ce85f ) || !isarray( zn.var_811becafc86eae7e ) || zn.var_811becafc86eae7e.size != 4 )
    {
        return;
    }
    changed = 0;
    if ( !redje_kw_same( cl.var_33fb16a4e407766e, level.zkw_bnr ) )
    {
        cl.var_33fb16a4e407766e = redje_kw_copy( level.zkw_bnr );
        changed = 1;
    }
    if ( !redje_kw_same( cl.var_3a8e0d6da85ce85f, level.zkw_code ) )
    {
        cl.var_3a8e0d6da85ce85f = redje_kw_copy( level.zkw_code );
        changed = 1;
    }
    sorted = redje_kw_sorted( zn.var_811becafc86eae7e );
    if ( !redje_kw_same( zn.var_811becafc86eae7e, sorted ) )
    {
        zn.var_811becafc86eae7e = sorted;
        // the game only reshuffles in function_d40215239bfba47c, which also sets these visuals
        for ( i = 0; i < sorted.size; i++ )
        {
            if ( isdefined( sorted[ i ].var_f9a9bc85e9ee6c26 ) )
            {
                sorted[ i ].var_f9a9bc85e9ee6c26 utility::function_7c10ea82c1e305b8( "visual", "" + ( i + 1 ) );
            }
        }
        changed = 1;
    }
    // banner start spots: only while no banner has been taken yet (index 0)
    if ( isarray( zn.var_746c0f5976b6c4b7 ) && zn.var_83935dd65ab04f37 === 0 )
    {
        sorted = redje_kw_sorted( zn.var_746c0f5976b6c4b7 );
        if ( !redje_kw_same( zn.var_746c0f5976b6c4b7, sorted ) )
        {
            zn.var_746c0f5976b6c4b7 = sorted;
            changed = 1;
        }
    }
    if ( !changed )
    {
        return;
    }
    redje_kw_menu_line();
}

redje_kw_same( a, b )
{
    if ( a.size != b.size )
    {
        return 0;
    }
    for ( i = 0; i < a.size; i++ )
    {
        if ( !( a[ i ] === b[ i ] ) )
        {
            return 0;
        }
    }
    return 1;
}

redje_kw_copy( a )
{
    out = [];
    for ( i = 0; i < a.size; i++ )
    {
        out[ i ] = a[ i ];
    }
    return out;
}

// structs sorted on origin x, then y (insertion sort on a copy)
redje_kw_sorted( a )
{
    out = redje_kw_copy( a );
    for ( i = 1; i < out.size; i++ )
    {
        j = i;
        while ( j > 0 )
        {
            if ( !redje_kw_before( out[ j ], out[ j - 1 ] ) )
            {
                break;
            }
            t = out[ j ];
            out[ j ] = out[ j - 1 ];
            out[ j - 1 ] = t;
            j--;
        }
    }
    return out;
}

redje_kw_before( a, b )
{
    if ( !isdefined( a ) || !isdefined( b ) || !isdefined( a.var_78ed774afe1cc998 ) || !isdefined( b.var_78ed774afe1cc998 ) )
    {
        return 0;
    }
    if ( a.var_78ed774afe1cc998[ 0 ] != b.var_78ed774afe1cc998[ 0 ] )
    {
        return a.var_78ed774afe1cc998[ 0 ] < b.var_78ed774afe1cc998[ 0 ];
    }
    return a.var_78ed774afe1cc998[ 1 ] < b.var_78ed774afe1cc998[ 1 ];
}

// ---------------------------------------------------------------------------------------------------------------------
// 3. Purse / coin. function_ce7b9e55c10eef1f (r.6114) picks a box spot (level.var_1bbb5557537e2c0c) more than 2500
//    from (-1421,-22179,137) and (1910.37,-22397.9,227), stores it in level.hornet_mq.var_dabcb42472a01d21 and spawns
//    the coin (var_723d6ef1a0f8b9e7) at the nearest mq_gc_loc within 200. The coin starts glowing at step 9
//    (r.2766 -> r.6158) and is freed after step 9 (r.2786). Here: the box spot nearest to the spawn (169,-24826).
// ---------------------------------------------------------------------------------------------------------------------
redje_kw_purse()
{
    level endon( #"game_ended" );
    level endon( #"mq_step_9_complete" );
    while ( !isdefined( level.hornet_mq ) || !isdefined( level.hornet_mq.var_dabcb42472a01d21 ) || !isdefined( level.hornet_mq.var_723d6ef1a0f8b9e7 ) || !isdefined( level.var_1bbb5557537e2c0c ) )
    {
        wait 0.25;
    }
    level.zkw_box = undefined;
    level.zkw_boxd = 0;
    foreach ( box in level.var_1bbb5557537e2c0c )
    {
        if ( !isdefined( box ) || !isdefined( box.var_78ed774afe1cc998 ) )
        {
            continue;
        }
        d = distance2d( box.var_78ed774afe1cc998, ( 169, -24826, 0 ) );
        if ( !isdefined( level.zkw_box ) || d < level.zkw_boxd )
        {
            level.zkw_box = box;
            level.zkw_boxd = d;
        }
    }
    if ( !isdefined( level.zkw_box ) )
    {
        return;
    }
    org = level.zkw_box.var_78ed774afe1cc998;
    if ( distance( org, ( -1421, -22179, 137 ) ) <= 50 || distance( org, ( 1910.37, -22397.9, 227 ) ) <= 50 )
    {
        return;
    }
    if ( level.hornet_mq.var_dabcb42472a01d21 == level.zkw_box )
    {
        // rolled there by the game itself: the pause line gets the coin from 15 seconds on
        while ( gettime() < 15000 )
        {
            wait 0.5;
        }
        level.zkw_coin = "Outer Ward box";
        redje_kw_menu_line();
        return;
    }
    level.hornet_mq.var_dabcb42472a01d21 = level.zkw_box;
    // the coin: same item at the mq_gc_loc next to that box (positions from script_1ad59bd1d20a5e58.gsc)
    gc = redje_kw_gc_near( org );
    if ( !isdefined( gc ) )
    {
        return;
    }
    coin = spawnscriptable( %"hash_6b38dbcac2d1dbc", gc[ 0 ], gc[ 1 ] );
    if ( !isdefined( coin ) )
    {
        return;
    }
    level.hornet_mq.var_723d6ef1a0f8b9e7 = coin;
    // the game sets the glow when step 9 starts (after step 8); only do it here if that moment has passed
    if ( utility::flag( "mq_step_8_complete" ) )
    {
        coin utility::function_7c10ea82c1e305b8( "fx", "coin_glow" );
    }
    level.zkw_coin = "Outer Ward box";
    redje_kw_menu_line();
}

// mq_gc_loc structs: [ origin, angles ]
redje_kw_gc_near( org )
{
    locs = [];
    locs[ locs.size ] = [ ( -1173, -18406, 1052 ), ( 360, 75.8, 0 ) ];
    locs[ locs.size ] = [ ( -1665, -21194, 293 ), ( 0, 0, 0 ) ];
    locs[ locs.size ] = [ ( -596, -18345, 1330 ), ( 0, 154.03, 0 ) ];
    locs[ locs.size ] = [ ( 380, -19164, 1051.01 ), ( 0, 118.12, 0 ) ];
    locs[ locs.size ] = [ ( 2129, -20235, 411 ), ( 359.56, 282.85, 0.86 ) ];
    locs[ locs.size ] = [ ( 1960, -22384, 246 ), ( 0, 307.29, 0 ) ];
    locs[ locs.size ] = [ ( -1473, -22194, 156 ), ( 0, 307.29, 0 ) ];
    locs[ locs.size ] = [ ( 42, -20776, 642 ), ( 0, 307.29, 0 ) ];
    locs[ locs.size ] = [ ( -306, -24308, 213 ), ( 0, 307.29, 0 ) ];
    best = undefined;
    bestd = 0;
    foreach ( loc in locs )
    {
        d = distance( loc[ 0 ], org );
        if ( d <= 200 && ( !isdefined( best ) || d < bestd ) )
        {
            best = loc;
            bestd = d;
        }
    }
    return best;
}

// ---------------------------------------------------------------------------------------------------------------------
// 4. Toxic charge (step 17). function_19e341ff8108fe97 (r.9188) counts level notify hash_70ac38c0185ecfbc: +5 when
//    .var_3510eba0a7ae5dbd is set, else +1, done above 40 (solo) / 60 (co-op). That loop (r.9216) is the only listener
//    of this notify in the hornet and zm sources. After the first real kill: elite notifies, 1 per frame, until step 17
//    is complete. The cutscene (step 18) is not touched.
// ---------------------------------------------------------------------------------------------------------------------
redje_kw_kills()
{
    level endon( #"game_ended" );
    level endon( #"mq_step_17_complete" );
    utility::flag_wait( "mq_step_16_complete" );
    level waittill( #"hash_70ac38c0185ecfbc", real );
    level.zkw_k_loc = real.loc;
    level.zkw_k_ent = real.var_f55c15c1ffb5a3c3;
    if ( !isdefined( level.zkw_k_loc ) )
    {
        level.zkw_k_loc = ( 0, 0, 0 );
    }
    level.zkw_k_n = 0;
    while ( level.zkw_k_n < 15 )
    {
        waitframe();
        if ( utility::flag( "mq_step_17_complete" ) )
        {
            return;
        }
        level.zkw_k_fake = spawnstruct();
        level.zkw_k_fake.damage = 500;
        level.zkw_k_fake.loc = level.zkw_k_loc;
        level.zkw_k_fake.var_f55c15c1ffb5a3c3 = level.zkw_k_ent;
        level.zkw_k_fake.var_3510eba0a7ae5dbd = 1;
        level.zkw_k_n++;
        level notify( #"hash_70ac38c0185ecfbc", level.zkw_k_fake );
    }
}

