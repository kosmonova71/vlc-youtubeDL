# vlc-youtubeDL

A VLC Lua playlist parser that plays YouTube (and other sites supported by yt-dlp/youtube-dl) links directly in VLC.

### Prerequisites
- A working `yt-dlp` installation (preferred) and/or `youtube-dl` 

### Installation
- In Windows: `%APPDATA%\vlc\lua\playlist\`
- In Mac OS X: `/Users/%your_name%/Library/Application Support/org.videolan.vlc/lua/playlist/`
- In Linux: `~/.local/share/vlc/lua/playlist/`

Copy `youtube-dl.lua` into the `playlist` directory above. Ensure `dkjson.lua` is available on VLC's Lua path (e.g. `~/.local/share/vlc/lua/modules/` on Linux).

### Usage
Simply open a YouTube link in VLC. The script prefers `yt-dlp` and falls back to `youtube-dl` if `yt-dlp` is unavailable.