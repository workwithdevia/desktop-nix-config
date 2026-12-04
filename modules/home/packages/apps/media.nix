{pkgs, ...}: {
  home.packages = with pkgs; [
    ffmpeg
    vlc
  ];

  # Create the directory and link the .lua file to the correct Linux path automatically.
  home.file.".local/share/vlc/lua/extensions/subtitler.lua".source = ./subtitler.lua;
}
