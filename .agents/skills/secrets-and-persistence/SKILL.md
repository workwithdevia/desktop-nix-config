---
name: secrets-and-persistence
description: Use when touching SOPS, age, SSH credentials, persistent mounts, tmpfs, user data, datasets, caches, or cleanup/migration tasks.
---

# Secrets, mounts, and data safety

- Never display or copy decrypted secret values, private keys, tokens, passwords, or API credentials into logs or responses.
- Inspect SOPS references and encrypted-file metadata before changing secret declarations. Follow the repository's existing host-specific SOPS/age convention.
- Before any data movement or deletion, run `findmnt -T PATH`, inspect mount units/bind mounts, and review persistence declarations.
- `/agrolab` was confirmed to be on the root NVMe ext4 filesystem, not under `/persist`. Treat it as persistent unless the live mount table proves otherwise.
- `/home` has previously used tmpfs and `/persist` a separate ext4 mount, but always verify current mounts.
- Never infer that `cache`, `tmp`, a directory name, or a tmpfiles rule makes contents temporary. A directory-creation rule does not imply cleanup.
- Do not remove, truncate, migrate, or recursively change ownership/permissions of user data without explicit authorization and a written impact analysis.
