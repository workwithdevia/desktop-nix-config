// Explicit turn limit for the non-interactive pi-issue runs.
// This file is loaded explicitly in the sandbox; no other user or
// project extensions are discovered.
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
