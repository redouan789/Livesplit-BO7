#using scripts\common\utility;
#using scripts\mp\zm\zm_utility;
#using scripts\mp\zm\systems\zm_quest;
#using scripts\mp\loot\common_item;
#using scripts\mp\zm\maps\zm_sat_firefly\zm_sat_firefly_script_mq;
#using scripts\mp\zm\maps\zm_sat_firefly\zm_sat_firefly_europa_unlock_quest;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Livesplit BO7, Ashes of the Damned. Links against a script of this map, so it only loads there. Only with RNG: PATCHED:
// the Viper box is ready from round 1, the serum is always mushroom, eyes, bones, every key in the fog has its own fixed spot,
// the farm clock points at 3, and there is a storm every round that lasts 120 seconds. The clock tower and the launch code
// of the rocket are left as the game does them.

autoexec redje_ashes_init()
{
    level thread zm_ashes_main();
}

zm_ashes_main()
{
    level endon( #"game_ended" );
    level.zma_wait = 0;
    while ( !isdefined( level.ls_practice ) && level.zma_wait < 900 )
    {
        level.zma_wait++;
        wait 0.1;
    }
    if ( !isdefined( level.ls_practice ) )
    {
        return;
    }
    level.zma_wait = 0;
    while ( !isdefined( level.ls_rng_ready ) && level.zma_wait < 1200 )
    {
        level.zma_wait++;
        wait 0.1;
    }
    if ( getdvar( @"ls_oashes" ) != "1" )
    {
        return;
    }
    setdvar( @"ls_rngon", "1" );
    // LS_ASHES_KEYSPOT: spot per key [ red, yellow, green ], 0 = random
    level.zma_keyspot = [ 5, 7, 2 ];
    level thread zm_ashes_viper();
    level thread zm_ashes_serum();
    level thread zm_ashes_keys();
    level thread zm_ashes_farmclock();
    level thread zm_ashes_storm();
}

zm_ashes_flag( name )
{
    return utility::flag( name );
}

// 1. Viper box ready from round 1
zm_ashes_viper()
{
    level endon( #"game_ended" );
    while ( !isdefined( level.europa_unlock_ee ) || !isdefined( level.europa_unlock_ee.viper_box ) )
    {
        wait 0.5;
    }
    level.zma_vround = 0;
    while ( !zm_ashes_flag( "viper_activated" ) )
    {
        level.zma_round = zm_utility::get_round_number();
        if ( level.zma_round >= 1 && level.zma_round != level.zma_vround )
        {
            level.zma_vround = level.zma_round;
            // after the game's own round start update
            wait 1;
            level.europa_unlock_ee.viper_box utility::function_32b24db3127bff40( "box_indicator", "eight_lights" );
            if ( !zm_ashes_flag( "viper_box_ready" ) )
            {
                utility::flag_set( "viper_box_ready" );
            }
        }
        wait 0.5;
    }
}

// 2. Serum recipe mushroom, eyes, bones
zm_ashes_serum()
{
    level endon( #"game_ended" );
    while ( !zm_ashes_flag( "mq_asset_setup_complete" ) )
    {
        wait 0.25;
    }
    while ( !zm_ashes_flag( "p_added_serum" ) )
    {
        if ( !( level zm_quest::function_73720cdf21c3cfd7( #"firefly_mq", #"s_code_1" ) === 2 ) )
        {
            level zm_quest::function_4eefe6de31f5ddab( #"firefly_mq", #"s_code_1", 2 );
            level zm_quest::function_4eefe6de31f5ddab( #"firefly_mq", #"s_code_2", 4 );
            level zm_quest::function_4eefe6de31f5ddab( #"firefly_mq", #"s_code_3", 5 );
        }
        // the ingredients the game calls correct (hint when one is picked up)
        if ( zm_ashes_flag( "mq_serum_recipe_setup_done" ) && isdefined( level.firefly_main_quest ) && !istrue( level.zma_recipe_set ) )
        {
            level.zma_recipe_set = 1;
            level.firefly_main_quest.var_f728ac4d2490fb1c = [ "2", "4", "5" ];
        }
        wait 0.25;
    }
}

zm_ashes_keys()
{
    level endon( #"game_ended" );
    while ( !zm_ashes_flag( "MQ_STEP_10_INITIALIZED" ) )
    {
        wait 0.25;
    }
    wait 0.5;
    level.zma_spotpos = [];
    level.zma_spotang = [];
    level.zma_spotpos[ 1 ] = ( 8484.98, -6485.25, 496.73 );
    level.zma_spotang[ 1 ] = ( 359.83, 222.38, 7.17 );
    level.zma_spotpos[ 2 ] = ( 7974.93, -3941.91, 573.25 );
    level.zma_spotang[ 2 ] = ( 6.39, 103.96, -3.25 );
    level.zma_spotpos[ 3 ] = ( 8199.48, -3149.73, 522.17 );
    level.zma_spotang[ 3 ] = ( 0, 239.24, 0.02 );
    level.zma_spotpos[ 4 ] = ( -3877.73, 3353.35, 305.41 );
    level.zma_spotang[ 4 ] = ( 9.1, 129.12, -36.14 );
    level.zma_spotpos[ 5 ] = ( -8461.14, 2010.63, 287.98 );
    level.zma_spotang[ 5 ] = ( 0, 0, 0 );
    level.zma_spotpos[ 6 ] = ( -3013.29, 890.21, -79.25 );
    level.zma_spotang[ 6 ] = ( 4.96, 136.1, 5.71 );
    level.zma_spotpos[ 7 ] = ( 1037.09, -3243.44, 539.57 );
    level.zma_spotang[ 7 ] = ( 0, 0, 0 );
    level.zma_spotpos[ 8 ] = ( -5527.34, -6519.58, 1752.4 );
    level.zma_spotang[ 8 ] = ( 0.6, 139.88, -0.21 );
    level.zma_spotpos[ 9 ] = ( -456.28, -4158.03, 865.93 );
    level.zma_spotang[ 9 ] = ( 1.1, 94.82, 0.74 );
    level.zma_types = [ "zmloot_quest_firefly_k_1", "zmloot_quest_firefly_k_2", "zmloot_quest_firefly_k_3" ];
    for ( level.zma_i = 0; level.zma_i < 3; level.zma_i++ )
    {
        level.zma_t = level.zma_types[ level.zma_i ];
        level.zma_want = level.zma_keyspot[ level.zma_i ];
        level.zma_cur = level.firefly_main_quest.var_17cf20b23559c948[ level.zma_t ];
        level.zma_res = "?";
        if ( isdefined( level.zma_cur ) && isdefined( level.zma_cur.origin ) )
        {
            for ( level.zma_n = 1; level.zma_n <= 9; level.zma_n++ )
            {
                if ( distance( level.zma_cur.origin, level.zma_spotpos[ level.zma_n ] ) < 50 )
                {
                    level.zma_res = "" + level.zma_n;
                }
            }
        }
        if ( level.zma_want > 0 && level.zma_res != "" + level.zma_want )
        {
            level.zma_old = level.firefly_main_quest.var_c05225eadb335d26[ level.zma_t ];
            if ( isdefined( level.zma_old ) )
            {
                level.var_76c45cae2094c966 = arrayremove( level.var_76c45cae2094c966, level.zma_old );
                level common_item::function_869d7676e359a627( level.zma_old );
            }
            // keep the game's spot object (its flags and endons), only move it
            if ( isdefined( level.zma_cur ) )
            {
                level.zma_cur.origin = level.zma_spotpos[ level.zma_want ];
                level.zma_cur.angles = level.zma_spotang[ level.zma_want ];
            }
            else
            {
                level.zma_cur = spawnstruct();
                level.zma_cur.origin = level.zma_spotpos[ level.zma_want ];
                level.zma_cur.angles = level.zma_spotang[ level.zma_want ];
                level.firefly_main_quest.var_17cf20b23559c948[ level.zma_t ] = level.zma_cur;
            }
            zm_ashes_spawnkey( level.zma_t, level.zma_cur );
        }
    }
}

zm_ashes_spawnkey( type, spot )
{
    level.firefly_main_quest.var_c05225eadb335d26[ type ] = undefined;
    angles = spot.angles;
    if ( !isdefined( angles ) )
    {
        angles = ( 0, 0, 0 );
    }
    spawnoptions = common_item::function_bc5ff2958b71a708( spot.origin, angles );
    spawnoptions.var_fd47e835523b473f = 1;
    spawnoptions.dropradiusscale = 0;
    spawnoptions.critical = 1;
    key = common_item::items_spawnitemfromscriptable( type, 1, spawnoptions );
    if ( !isdefined( key ) )
    {
        return;
    }
    level.firefly_main_quest.var_c05225eadb335d26[ type ] = key;
    key setscriptablepartstate( type, "unusable" );
    level.var_76c45cae2094c966[ level.var_76c45cae2094c966.size ] = key;
    key.ground_offset = ( 0, 0, 2 );
    key thread zm_ashes_keyfog( type );
}

// copy of function_f9efe139e20ee1f8: hidden in the fog until the wonder weapon finds it, then visible for 60 s
zm_ashes_keyfog( type )
{
    level endon( #"game_ended" );
    self endon( #"death" );
    level.firefly_main_quest.var_17cf20b23559c948[ type ] endon( #"MQ_STEP_10_SUBPART_COMPLETE" );
    self utility::ent_flag_wait( "fireflyww_is_retrieved" );
    self setscriptablepartstate( type, "visible" );
    self.angles = ( 0, 0, self.angles[ 2 ] );
    wait 60;
    self notify( #"hash_3c618e3bf9af25ed" );
    level thread zm_ashes_keyagain( type, self );
}

zm_ashes_keyagain( type, old )
{
    level endon( #"game_ended" );
    if ( isdefined( old ) )
    {
        level.var_76c45cae2094c966 = arrayremove( level.var_76c45cae2094c966, old );
        level common_item::function_869d7676e359a627( old );
    }
    zm_ashes_spawnkey( type, level.firefly_main_quest.var_17cf20b23559c948[ type ] );
}

// 5. Farm clock at 3
zm_ashes_farmclock()
{
    level endon( #"game_ended" );
    while ( !isdefined( level.firefly_main_quest ) || !isdefined( level.firefly_main_quest.var_675e96bb33ae0cef ) || !isdefined( level.farm_clock_trigger ) )
    {
        wait 0.25;
    }
    level.zma_fc3 = utility::getstruct( "3_ct", "script_noteworthy" );
    if ( isdefined( level.zma_fc3 ) && !( level.farm_clock_trigger === level.zma_fc3 ) )
    {
        level.farm_clock_trigger = level.zma_fc3;
        level.firefly_main_quest.var_675e96bb33ae0cef setscriptablepartstate( "time", "three" );
        level.var_1a21ca402bc88876 = ( 0, 6, 0 );
    }
}

// 7. Storm every round, 120 s
zm_ashes_storm()
{
    level endon( #"game_ended" );
    while ( true )
    {
        if ( !utility::flag( "storm_round_active" ) )
        {
            level.storm_round = zm_utility::get_round_number() - 2;
        }
        if ( isdefined( level.firefly_main_quest ) && isdefined( level.firefly_main_quest.storm_time ) && level.firefly_main_quest.storm_time == 60 )
        {
            level.firefly_main_quest.storm_time = 120;
        }
        wait 0.05;
    }
}
