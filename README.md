# msk_guitar

A free guitar resource for RedM servers using RSG. Use a guitar from your inventory to play a configured recording while walking or riding. Nearby players hear the music through xSound.

<img width="751" height="747" alt="preview" src="https://github.com/user-attachments/assets/4edced9d-8430-4c24-a1a1-abbac4afd3b0" />
[README.md](https://github.com/user-attachments/files/37073842/README.md)

## Requirements

- rsg-core
- rsg-inventory with the server export GetItemByName
- ox_lib
- xsound with positional audio, playback callbacks and isPlayerInStreamerMode

## Installation

1. Place the msk_guitar folder in your server resources.
2. Copy the entry from install/items.lua into the existing item table in rsg-core/shared/items.lua.
3. Copy install/guitar.png into rsg-inventory/html/images/.
4. Configure at least one track in config.lua. The release includes no music.
5. Start all dependencies first, then add `ensure msk_guitar` to server.cfg. Restart the server to load the new item.

## Adding songs

Place your own authorised MP3 files in songs/ and use a local NUI URL. Replace the sample filenames below with your actual filenames. The resource folder must be named msk_guitar for these URLs.

```lua
songs = {
    {
        artist = 'Artist',
        label = 'Song title',
        male = 'https://cfx-nui-msk_guitar/songs/campfire.mp3',
        female = 'https://cfx-nui-msk_guitar/songs/campfire.mp3'
    },
}
```

Omit either field to hide that song for the corresponding character. Use the same URL twice to share a recording. The menu sorts by artist and title. Restart the resource after changing the playlist. Keep the same song order on all clients and the server.

### YouTube links

You can also use YouTube videos that allow embedded playback. For example, add this entry inside the `songs` table in `config.lua`, alongside any local tracks.

```lua
    {
        artist = 'Artist',
        label = 'Song title',
        male = 'https://www.youtube.com/watch?v=VIDEO_ID_1',
        female = 'https://youtu.be/VIDEO_ID_2'
    },
```

Replace each placeholder with the 11-character video ID from the corresponding link. Use a standard watch link or a short link. Leave out playlist parameters and timestamps. No MP3 is needed for these entries.

If a video plays in your browser but stays silent in RedM, check whether it allows embedding and whether your xSound version supports YouTube playback. Set `debug = true` and check F8 for playback messages.

## Playing

Use the guitar item and choose a song. Use the item again to stop. The animation pauses while the weapon wheel is open. Equipping a weapon, running on foot, galloping, swimming, climbing or losing the item ends the performance. Each song plays once.

## Configuration

- volume sets the maximum playback volume from 0 to 1.
- distance sets the audible range in metres.
- debug enables playback and interruption messages in F8.
- editPosition is off by default. Set it to `true` to enable the optional positioning tools for all players.

## Adjusting the guitar position

1. Set `editPosition = true` in `config.lua` and restart the resource.
2. Start a song, stand still on foot and enter `guitargizmo` in F8. Close the console to adjust the guitar.
3. Use the controls below. Press Enter to apply the pose or Backspace to cancel.
4. Enter `guitarpos` in F8 to print the current offset and rotation. Copy both values into `config.lua`, set `editPosition = false` and restart the resource to keep the pose.

| Controls | Action |
| --- | --- |
| Arrow keys | Move the guitar horizontally relative to the camera |
| Mouse wheel | Raise or lower the guitar |
| Shift + arrow keys | Rotate the guitar |
| Shift + mouse wheel | Tilt the guitar in the camera view |
| Hold Ctrl | Make finer adjustments |

For manual adjustments, use `guitarpos X Y Z RX RY RZ` in F8. The first three values are offsets in metres, followed by rotations in degrees. Changes made in game are local and temporary until copied into the configuration.

## Licence

GNU General Public License v3.0. See LICENSE. Third-party dependencies are installed separately.
