// For the LiveSplit program: Livesplit BO7 writes kronos\livesplit_bo7\live.json, this script reads it.
// It never touches the game itself: it only starts, splits and resets. LiveSplit counts its own time ( real time ).
state("cod25-cod") {}

startup
{
    refreshRate = 20;
}

init
{
    vars.file = null;
    try
    {
        // The kronos folder is next to the game, or one folder higher
        string folder = System.IO.Path.GetDirectoryName(game.MainModule.FileName);
        if (!System.IO.Directory.Exists(System.IO.Path.Combine(folder, "kronos")))
        {
            folder = System.IO.Path.GetDirectoryName(folder);
        }
        vars.file = System.IO.Path.Combine(folder, "kronos", "livesplit_bo7", "live.json");
    }
    catch (Exception e)
    {
        print("Livesplit BO7: cannot find the game folder: " + e.Message);
    }
    vars.changed = DateTime.MinValue;
    vars.seenIdle = false;      // "running" only counts after we saw "idle": an old file never starts anything
    vars.fallen = 0;            // splits we already gave to LiveSplit
    current.status = "";
    current.split = 0;
}

update
{
    if (vars.file == null)
    {
        return false;
    }
    try
    {
        var changed = System.IO.File.GetLastWriteTimeUtc(vars.file);
        if (changed != vars.changed)
        {
            string text;
            using (var stream = new System.IO.FileStream(vars.file, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite))
            using (var reader = new System.IO.StreamReader(stream))
            {
                text = reader.ReadToEnd();
            }
            var status = System.Text.RegularExpressions.Regex.Match(text, "\"status\"\\s*:\\s*\"(idle|running|done)\"");
            var split = System.Text.RegularExpressions.Regex.Match(text, "\"split\"\\s*:\\s*\"(\\d{1,3})\"");
            if (status.Success && split.Success)
            {
                current.status = status.Groups[1].Value;
                current.split = int.Parse(split.Groups[1].Value);
                vars.changed = changed;
                if (current.status == "idle")
                {
                    vars.seenIdle = true;
                    vars.fallen = 0;
                }
            }
        }
    }
    catch (System.IO.IOException)
    {
        // The game is writing the file right now: try again next time
    }
    catch (UnauthorizedAccessException)
    {
    }
}

start
{
    return vars.seenIdle && current.status == "running" && old.status != "running";
}

split
{
    // Two splits can fall at once: give them one by one. Never from a file of before a crash.
    if (vars.seenIdle && current.split > vars.fallen)
    {
        vars.fallen = vars.fallen + 1;
        return true;
    }
    return false;
}

reset
{
    return current.status == "idle" && old.status != "idle" && old.status != "";
}
