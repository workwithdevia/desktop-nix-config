{
  # GPUI Shell state is persisted by the NixOS persistence collector.
  # This module is imported only when the host selects the GPUI shell.
  my.persistence.directories = [
    ".config/gpuishell"
    ".cache/gpuishell"
    ".local/state/gpuishell"
  ];
}
