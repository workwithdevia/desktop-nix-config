# Contract between desktop and secrets: the SSH agent provider declares its socket.
{lib, ...}: {
  options.my.desktop.sshAgentSocket = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "SSH agent socket, relative to XDG_RUNTIME_DIR.";
  };
}
