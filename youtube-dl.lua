-- If you experience some problems with with the old buggy dkjson version, like in issue #3
-- You need to download the latest version of dkjson until https://code.videolan.org/videolan/vlc/-/merge_requests/3318 is merged.

JSON = require "dkjson" -- load additional json routines

-- Probe function.
function probe()
    if vlc.access == "http" or vlc.access == "https" then
        local peeklen = 9
        local s = ""
        while string.len(s) < 9 and peeklen <= 256 do
            local peek = vlc.peek(peeklen)
            s = string.lower(string.gsub(peek or "", "%s", ""))
            peeklen = peeklen + 1
        end
        return s == "<!doctype"
    else
        return false
    end
end

function _get_format_url(format)
    -- prefer streaming formats
    if format.manifest_url then
        return format.manifest_url
    else
        return format.url
    end
end

-- Parse function.
function parse()
    local url = vlc.access .. "://" .. vlc.path -- get full url

    local function shell_quote(value)
        return "'" .. string.gsub(tostring(value), "'", "'\\''") .. "'"
    end

    -- Execute once and retain the first output line for streaming parsing.
    local function execute_command(program)
        local command = shell_quote(program) .. " -j --flat-playlist " .. shell_quote(url)
        local file = io.popen(command, 'r')
        if not file then
            return nil
        end

        local first_output = file:read("*l")
        if first_output then
            return file, first_output
        end

        file:close()
        return nil
    end

    -- Prefer yt-dlp, with youtube-dl retained as a fallback.
    local file, first_output = execute_command("yt-dlp")
    if not file then
        file, first_output = execute_command("youtube-dl")
        if not file then
            error("Both youtube-dl and yt-dlp failed to execute.")
        end
    end


    local tracks = {}
    local output = first_output
    while output do
        local json = JSON.decode(output) -- decode the json-output from youtube-dl

        if json then
            local outurl = json.url
            local out_includes_audio = true
            local audiourl = nil
            if not outurl then
                if json.requested_formats then
                    for index = 1, #json.requested_formats do
                        local format = json.requested_formats[index]
                        local has_video = format.vcodec and format.vcodec ~= "none"
                        local has_audio = format.acodec and format.acodec ~= "none"
                        if has_video then
                            outurl = _get_format_url(format)
                            out_includes_audio = has_audio
                        end
                        if has_audio then
                            audiourl = _get_format_url(format)
                        end
                    end
                elseif json.formats then
                    for index = 1, #json.formats do
                        local format = json.formats[index]
                        outurl = _get_format_url(format)
                    end
                    for index = 1, #json.formats do
                        local format = json.formats[index]
                        local has_video = format.vcodec and format.vcodec ~= "none"
                        local has_audio = format.acodec and format.acodec ~= "none"
                        if has_video and has_audio then
                            outurl = _get_format_url(format)
                        end
                    end
                end
            end

            if outurl then
                if (json._type == "url" or json._type == "url_transparent") and json.ie_key == "Youtube" then
                    outurl = "https://www.youtube.com/watch?v=" .. outurl
                end

                local category = nil
                if json.categories and #json.categories > 0 then
                    category = json.categories[1]
                end

                local year = nil
                if json.release_year then
                    year = json.release_year
                elseif json.release_date and type(json.release_date) == "string" then
                    year = string.sub(json.release_date, 1, 4)
                elseif json.upload_date and type(json.upload_date) == "string" then
                    year = string.sub(json.upload_date, 1, 4)
                end

                local thumbnail = nil
                if json.thumbnails and #json.thumbnails > 0 then
                    local last_thumbnail = json.thumbnails[#json.thumbnails]
                    if last_thumbnail and type(last_thumbnail.url) == "string" then
                        thumbnail = last_thumbnail.url
                    end
                end

                local jsoncopy = {}
                for k, v in pairs(json) do
                    jsoncopy[k] = tostring(v)
                end

                json = jsoncopy

                local item = {
                path        = outurl,
                name        = json.title,
                duration    = json.duration,

                -- for a list of these check vlc/modules/lua/libs/sd.c
                title       = json.track or json.title,
                artist      = json.artist or json.creator or json.uploader or json.playlist_uploader,
                genre       = json.genre or category,
                copyright   = json.license,
                album       = json.album or json.playlist_title or json.playlist,
                tracknum    = json.track_number or json.playlist_index,
                description = json.description,
                rating      = json.average_rating,
                date        = year,
                --setting
                url         = json.webpage_url or url,
                --language
                --nowplaying
                --publisher
                --encodedby
                arturl      = json.thumbnail or thumbnail,
                trackid     = json.track_id or json.episode_id or json.id,
                tracktotal  = json.n_entries,
                --director
                season      = json.season or json.season_number or json.season_id,
                episode     = json.episode or json.episode_number,
                show_name   = json.series,
                --actors

                meta        = json,
                options     = { "start-time=" .. (json.start_time or 0) },
                }

                if not out_includes_audio and audiourl and outurl ~= audiourl then
                    item.options[":input-slave"] = ":input-slave=" .. audiourl
                end

                table.insert(tracks, item)
            end
        end

        output = file:read('*l')
    end
    file:close()
    return tracks
end
