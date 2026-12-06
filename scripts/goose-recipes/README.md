# Goose + GitLab issue workflow (v2)

## Flujo

- `goose-issue <iid>` exige `agent::todo`, crea una rama y un worktree, ejecuta el planner, publica el plan en el issue y pide aprobación humana antes de implementar.
- La receta de implementación delega en `implementer`. Después, el wrapper anfitrión calcula el diff y llama a `reviewer.yaml` en una sesión separada `chat`, sin extensiones ni herramientas.
- `goose-issue --resume <iid>` reanuda un worktree existente y vuelve a implementar/revisar.
- `goose-issue --publish <iid>` valida que el diff no haya cambiado desde la revisión, comprueba el mensaje Conventional Commit y nombres sensibles, hace commit/push y abre un MR en estado Draft.
- No se hace merge, deploy, `nixos-rebuild`, `switch`, `gc` ni operación de disco.

## Permisos y aislamiento

Goose se ejecuta en `GOOSE_MODE=auto` solo dentro de Bubblewrap. El sandbox comparte red con OpenRouter y el MCP remoto de GitLab; la raíz del sistema se monta en solo lectura.

El proceso Goose no recibe variables/token de `glab`, credenciales SSH ni claves SOPS. La raíz del sistema se monta en solo lectura y se ocultan HOME, `/persist`, `/mnt`, `/media`, `/srv`, `/run/media`, secretos runtime y sockets de sesión mediante tmpfs. El Git dir común y el puntero `.git` del worktree se montan en solo lectura; solo el directorio administrativo del worktree actual (índice/HEAD), su contenido, `agent-results` y el perfil Goose dedicado son escribibles. La metadata que controla rama/base/issue y el log del wrapper quedan en solo lectura para Goose. `glab` realiza las operaciones GitLab desde el wrapper anfitrión y fuera de Goose, con confirmación humana antes de publicar. Bubblewrap comparte red y no es una VM ni sustituye revisión humana.

### GitLab

1. Crea las etiquetas `agent::todo`, `agent::doing` y `agent::review`.
2. Usa `agent::todo` como opt-in explícito; el runner no toma otros issues.
3. Autentica `glab` con una credencial limitada al proyecto, rol Developer, expiración corta y permisos necesarios para API + push (`api` y `write_repository` cuando corresponda). No la montes en el sandbox ni la guardes en el repo.
4. El MCP oficial de GitLab no acepta Project Access Tokens ni Group Access Tokens. Goose usa OAuth MCP con el scope `mcp` en un perfil separado; autorízalo con una cuenta dedicada de rol Reporter, sin otros proyectos ni membresías innecesarias. Reporter permite leer el repositorio privado. El servidor debe tener permitido MCP para el grupo/proyecto.
5. El perfil Goose aislado se guarda en `~/.local/share/goose-issue-agent`. Autoriza el MCP con ese perfil, no con el Goose interactivo: `mkdir -p ~/.local/share/goose-issue-agent && HOME="$HOME/.local/share/goose-issue-agent" goose configure`. Verifica que esa ruta esté persistida si quieres conservar OAuth entre reinicios en tu NixOS.

El MCP se carga solo en la fase de planificación y solicita únicamente herramientas de lectura mediante `X-Gitlab-Enabled-Mcp-Server-Tools`: proyectos, issues, MRs, archivos/repositorio, ramas, commits y pipelines. Implementer y reviewer no reciben esa extensión. El filtro limita las herramientas MCP que Goose recibe; no restringe la API REST. Como Goose dispone de shell y red, trata el token OAuth del perfil MCP como credencial accesible al agente: el rol Reporter, la cuenta dedicada y la ausencia de permisos de Developer/Maintainer son controles importantes, no una garantía absoluta de solo lectura. Para una barrera fuerte contra escrituras, no entregues OAuth al proceso Goose: usa un proxy MCP remoto que solo publique operaciones de lectura o elimina la extensión MCP y entrega el contexto mediante `glab` desde el wrapper anfitrión.

## Modelos

`modules/home/packages/cli/goose-models.nix` es la fuente única usada por `agent.nix` y Lazygit. Valores iniciales:

- Planner: `deepseek/deepseek-v4-pro-0813`.
- Implementer: `deepseek/deepseek-v4.1-flash-1017`.
- Reviewer y generador de commit: `openrouter/free`.

Los identificadores, proveedores, límites gratuitos y tarifas de OpenRouter cambian. Verifica la consola antes de depender de un modelo. Puedes sobreescribir `GOOSE_MODEL_PLAN`, `GOOSE_MODEL_IMPLEMENT` y `GOOSE_MODEL_REVIEW`. El wrapper usa el secreto SOPS `openrouter-api-key` de Home Manager cuando está definido; también acepta `OPENROUTER_API_KEY` o `GOOSE_OPENROUTER_KEY_FILE`. Usa una clave OpenRouter independiente con límite bajo de gasto: las herramientas shell de Goose pueden inspeccionar su propio entorno y, por tanto, leer esa clave. Nunca pases tokens GitLab, claves SSH o material SOPS a Goose.

## Uso

```bash
# Issue con etiqueta agent::todo
goose-issue 42

# Reanudar después de aprobar el plan o corregir una implementación
goose-issue --resume 42

# Publicar el resultado revisado
goose-issue --publish 42
```

Worktrees: `.worktrees/issue-<iid>`. Metadatos, plan, diff de revisión y logs: `.worktrees/.meta/issue-<iid>`. La carpeta `.worktrees` se excluye mediante `.git/info/exclude` local, no mediante `.gitignore` compartido.

## Validación y límites

La receta intenta ejecutar `nix fmt`, `statix check` y `nix flake check --no-update-lock-file` dentro del worktree. `validation.txt` es un resumen generado por el implementer, no una atestación independiente. El wrapper calcula el diff por su cuenta y ejecuta el reviewer en otra sesión `chat` sin herramientas; revisa los logs/resultados y vuelve a ejecutar CI antes de mergear.

Las `sub_recipes` de Goose son experimentales y no se pueden anidar. El Git dir común y el puntero `.git` del worktree se montan en solo lectura; solo el directorio administrativo del worktree actual se puede escribir para el índice. El reviewer se ejecuta aparte en modo `chat`, sin extensiones ni herramientas. El wrapper anfitrión conserva las operaciones Git de publicación. Bubblewrap no aísla red ni recursos como lo haría una VM. Usa un token OpenRouter de gasto limitado y no habilites acceso a secretos en el entorno del proceso.
