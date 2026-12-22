# Contrato entre escritorio y secretos: quien provea el agente SSH declara su socket.
{lib, ...}: {
  options.my.desktop.sshAgentSocket = lib.mkOption {
    type = lib.types.str;
    description = "Socket del agente SSH, relativo a XDG_RUNTIME_DIR.";
  };
}
