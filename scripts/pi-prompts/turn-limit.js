// Límite explícito de turnos para las ejecuciones no interactivas de pi-issue.
// Este archivo se carga de forma explícita en el sandbox; no se descubren otras
// extensiones del usuario ni del proyecto.
export default function (pi) {
  const raw = Number.parseInt(process.env.PI_MAX_TURNS ?? "60", 10);
  const maxTurns = Number.isFinite(raw) && raw > 0 ? raw : 60;
  let turns = 0;

  pi.on("turn_start", (_event, ctx) => {
    turns += 1;
    if (turns > maxTurns) {
      ctx.abort();
    }
  });
}
