if application "Music" is not running then return "N"
tell application "Music"
    if player state is not playing then return "N"
    set selectedSong to current track
    set songName to name of selectedSong
    set performer to artist of selectedSong
    set recordName to album of selectedSong
    set libSource to first source whose kind is library
    set destinationID to "AAFB02AECDB4FC47"
    set destinations to (every user playlist of libSource whose persistent ID is destinationID)
    if (count destinations) is not 1 then error "Discoveries playlist not found. Wait for Music to sync and try again."
    set dest to item 1 of destinations
    if exists (some track of dest whose name is songName and artist is performer and album is recordName) then return "D"
    if player state is not playing or name of current track is not songName or artist of current track is not performer then error "The song changed. Try again."
    try
        duplicate selectedSong to dest
    on error reason number errCode
        if errCode is not in {-10006, -1708} then error reason number errCode
        set songsList to library playlist 1 of libSource
        set matchesFound to (every track of songsList whose name is songName and artist is performer and album is recordName)
        if matchesFound is {} then
            if player state is not playing or name of current track is not songName or artist of current track is not performer or album of current track is not recordName then error "The song changed. Try again."
            duplicate current track to libSource
            repeat 12 times
                delay 0.4
                set matchesFound to (every track of songsList whose name is songName and artist is performer and album is recordName)
                if matchesFound is not {} then exit repeat
            end repeat
        end if
        if matchesFound is {} then error "Waiting for the library to sync. Try again shortly."
        if exists (some track of dest whose name is songName and artist is performer and album is recordName) then return "S"
        duplicate (item 1 of matchesFound) to dest
    end try
    repeat 10 times
        if exists (some track of dest whose name is songName and artist is performer and album is recordName) then return "S"
        delay 0.3
    end repeat
    error "Could not confirm that Music saved the song."
end tell
