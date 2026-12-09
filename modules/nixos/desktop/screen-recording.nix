# gpu-screen-recorder (backend del plugin Screen Recorder de Dux Shell).
# El módulo instala el paquete y un wrapper con CAP_SYS_ADMIN para gsr-kms-server,
# necesario para capturar toda la pantalla sin diálogo (Capture source = "screen").
# Para evitar esa capability: quitar esta opción, instalar solo el paquete y usar
# el modo de captura "portal" (pide elegir monitor en cada grabación).
{
  programs.gpu-screen-recorder.enable = true;
}
