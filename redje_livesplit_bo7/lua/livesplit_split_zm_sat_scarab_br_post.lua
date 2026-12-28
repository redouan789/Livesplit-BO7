-- One small file per map: title is the text above the splits, rename gives a split another name on screen,
-- best can hold best segments in ms. The mod keeps your real times itself.
local all=rawget(_G,"LIVESPLIT_BO7_MAPS")
if type(all)~="table" then all={};rawset(_G,"LIVESPLIT_BO7_MAPS",all) end
all["zm_sat_scarab_br"]={
    title="REX INFERNUS - BOSS RUSH",
    rename={},
    best={}
}
