on run argv
    set commandName to item 1 of argv
    if application "Music" is not running then return "Music is closed" & tab
    tell application "Music"
        if commandName is "X" then
            next track
        else if commandName is "B" then
            playpause
        end if
        if player state is stopped then return "Nothing playing" & tab
        set songTitle to name of current track
        set musician to artist of current track
        if musician is missing value then set musician to ""
        return songTitle & tab & musician
    end tell
end run
