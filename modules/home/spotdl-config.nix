# Shared spotDL configuration.
{
  xdg.configFile."spotdl/config.json".text = builtins.toJSON {
    # Do not query or download lyrics.
    lyrics_providers = [];
    generate_lrc = false;

    # Use the authenticated Chromium profile for age-restricted YouTube videos.
    yt_dlp_args = "--cookies-from-browser chromium+gnomekeyring";

    load_config = true;
  };
}
