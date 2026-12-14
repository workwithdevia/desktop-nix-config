# `gpu-remote`: read-only GPU provider catalog

This command is installed only in the SecurityAudit Home Manager profile. It
lists the supported catalog providers with `gpu-remote providers`.

Runpod supports account identity, account limits, GPU catalog/pricing, and data
center queries. Salad supports GPU class and published price queries for an
organization:

```sh
gpu-remote providers
gpu-remote account --provider runpod
gpu-remote limits --provider runpod
gpu-remote gpus --provider runpod
gpu-remote gpus --provider runpod --availability --product POD
gpu-remote datacenters --provider runpod --gpu-availability
gpu-remote gpus --provider salad --organization acme-corp
gpu-remote benchmark
```

The Salad adapter uses the documented `GET
/organizations/{organization_name}/gpu-classes` endpoint and displays the
prices returned for each priority. It does not query live availability.
`benchmark` runs only local `hashcat --benchmark`; it does not contact either
provider. No create, start, stop, delete, SSH, arbitrary URL, hash-input, or
remote workload operations are implemented. The API client uses fixed HTTPS
GET endpoints, short timeouts, disabled redirect following, and response-shape
validation. API keys are sent to curl through its configuration on stdin, not
through arguments, environment values, logs, or the Nix store.

## Secret setup

The Runpod and Salad SOPS integrations are enabled only on `desktop`, where
`runpod-api-key` and `salad-api-key` are present in the encrypted host secrets
file. Both keys are declared with mode `0400` only in SecurityAudit and read
from their SOPS runtime paths. Never put plaintext in the repository, shell
history, command arguments, or terminal output.

Create a Runpod key with only the `account:read` and `catalog:read` scopes.
The documented Runpod and Salad API hosts are production endpoints; neither
documents a separate sandbox. These commands read real account/catalog data
but do not create cloud resources or incur GPU compute charges.

Tests replace curl with mocked HTTP responses. They do not read a real secret
or make network requests.
