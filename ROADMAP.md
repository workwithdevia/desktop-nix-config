# Project Roadmap

This roadmap collects candidate improvements for `desktop-nix-config`. Priorities
are suggestions, not commitments or authorization to implement changes. Each
item still requires a scoped review, validation plan, and approval where it can
affect system activation, personal data, credentials, or billing.

## Immediate reliability follow-up

- **Investigate the failed `desktop` switch before another attempt.** The current
  report showed `home-operator-.local-share-dms.mount` failing with
  `Result=resources`. Its destination was a symlink from `.local/share/dms` to
  `DankMaterialShell`, while both names have separate paths under `/persist`.
  The mount unit's journal had no retained entries. Determine the intended
  canonical data path and a non-destructive migration before changing
  persistence declarations; do not remove either stored directory speculatively.
  A read-only check on 2027-01-01 found the active desktop session belongs to
  `workwithdevia`, with DMS running and its `.config/dms` and
  `.local/state/dms` mounts read-write from `/persist`. The historical
  `home-operator` unit and legacy paths were absent in that session, so the
  reported mount failure remains unverified rather than resolved. Current DMS
  logs did show writes failing because `session.json` was a Home Manager link
  into the Nix store; the module now seeds a mutable persistent file on the
  next Home Manager activation. No activation or legacy-path migration was run.
- Improve switch-failure diagnostics so the failing activation unit and
  relevant logs are easy to retrieve, without automatically retrying or
  switching generations.

## CI and configuration confidence

- Generate host and work-mode tables from Nix evaluation and fail CI on drift
  from the README and project context.
- Add headless tests for Development, Design, and SecurityAudit package
  isolation; keep VM/KVM-dependent jobs optional when runners cannot provide
  virtualization.
- Add secret-hygiene checks: scan tracked files for accidental credentials and
  verify SOPS metadata without decrypting secrets.
- Publish read-only closure-diff artifacts for host builds when the CI runner
  can do so within reasonable resource limits.

## SecurityAudit and local lab

- Pin Juice Shop and DVWA images by digest and add an automated check for
  loopback-only ports and the internal Podman network.
- Consider a Salad availability query only after verifying its current API
  contract and ensuring it remains a read-only query; cover it with mocks and
  do not add container-group creation or lifecycle operations by implication.
- Keep C2 frameworks disabled and the package list empty unless a separate,
  explicit design and approval changes that boundary.

## Optional Salad AI Gateway integration

- If desired, add a separate integration for Salad AI Gateway model discovery.
  It is a different product from the GPU catalog and requires a distinct,
  organization-specific Bearer key. Keep that key in its own SOPS secret.
- Start with mocked tests and non-billable `GET /v1/models` discovery. Do not
  send chat-completion requests, prompts, or other token-billed workloads
  unless separately requested and explicitly confirmed.

## Data durability and platform changes

- Design encrypted backups alongside the MEGAcmd bidirectional local sync to MEGA:
  define the persisted-data scope, SOPS-encrypted MEGA credentials, retention, laptop
  battery behavior, and a documented restore test before implementation.
- Prepare a Secure Boot proposal covering the existing bootloader, TPM2/LUKS
  PCR re-enrollment, specialisations, key persistence under `/persist`, and
  rollback.
- Add flake templates for Typst and marimo using existing pinned inputs only.
- Audit legacy DankMaterialShell persistence paths after the mount issue is
  understood and important data is backed up; remove or migrate paths only with
  an explicit data-preservation plan.

## Operating constraints

- Keep Common, Development, Design, and SecurityAudit boundaries explicit.
- Do not add flake inputs or update `flake.lock` without approval.
- Build and evaluate proposed changes; never switch, deploy, collect
  generations, or start lab containers as part of roadmap work.
- Treat provider credentials, system activation, persistent data, and
  billable cloud requests as separate approval boundaries.
