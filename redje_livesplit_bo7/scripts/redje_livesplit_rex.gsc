#using scripts\common\utility;

// The full source code is included, so you can check everything yourself.
// The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission.
// Livesplit BO7, Rex Infernus. Only with RNG: PATCHED: in the Derby Demolition of the boss rush the game adds a random -10 to +10
// to the kills it asks for. Here it is always the base number (solo 100, 200, 300).

autoexec lsr_init()
{
    level.lsr = spawnstruct();
    level.lsr.derby = 0;
    level thread lsr_main();
}

lsr_main()
{
    level endon( #"game_ended" );
    wait 5;
    if ( !isdefined( level.mapname ) || level.mapname != "zm_sat_scarab" )
    {
        return;
    }
    nengine_store_load( "livesplit_bo7", "speedrun" );
    level.lsr.rng = nengine_store_get( "livesplit_bo7", "rng_fish" );
    // only a saved "1" is PATCHED; nothing saved yet = REAL
    if ( !( level.lsr.rng === "1" ) )
    {
        return;
    }
    // the red RNG in the corner, like the other maps
    setdvar( @"ls_rngon", "1" );
    level thread lsr_derby();
}

lsr_derby()
{
    level endon( #"game_ended" );
    while ( !level.lsr.derby )
    {
        waitframe();
        if ( !isdefined( level.var_337c966e1e2f1525 ) || !isdefined( level.var_337c966e1e2f1525.var_6d453312db09b27b ) )
        {
            continue;
        }
        level.lsr.n = level.players.size;
        if ( level.lsr.n < 1 )
        {
            level.lsr.n = 1;
        }
        if ( level.lsr.n > 4 )
        {
            level.lsr.n = 4;
        }
        level.lsr.base = level.var_337c966e1e2f1525.var_6d453312db09b27b[ level.lsr.n ];
        if ( !isdefined( level.lsr.base ) )
        {
            continue;
        }
        level.var_337c966e1e2f1525.var_54d559a90871e9c5 = level.lsr.base[ 0 ];
        level.var_337c966e1e2f1525.var_f0faf2b18b5603a0 = level.lsr.base[ 1 ];
        level.var_337c966e1e2f1525.var_1e81ea293f08567f = level.lsr.base[ 2 ];
        level.lsr.derby = 1;
    }
}
