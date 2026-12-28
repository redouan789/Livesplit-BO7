-- One small file per map: title is the text above the splits, rename gives a split another name on screen,
-- best can hold best segments in ms. The mod keeps your real times itself.
local all=rawget(_G,"LIVESPLIT_BO7_MAPS")
if type(all)~="table" then all={};rawset(_G,"LIVESPLIT_BO7_MAPS",all) end
all["zm_sat_locust"]={
    title="TOTENREICH",
    rename={["JOTUNN Star"]="JOTUNN",["Atomkraft core"]="CORE",["Boss enter"]="BOSS",["End"]="END"},
    best={}
}
