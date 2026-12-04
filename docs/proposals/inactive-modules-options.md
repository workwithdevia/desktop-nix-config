# Proposal: options for currently inactive modules

**Status:** proposal; not implemented or enabled on any host.

## Current convention

A module is inactive because it does not appear in the host's or profile's explicit imports. This convention prevents a broad import from accidentally adding services, packages, or hardware requirements.

## Proposed change

If an optional module needs to be managed from shared configuration, expose a typed `enable` option and gate all of its configuration behind that option. The existence of the option must not make the module part of active profiles: do not import whole directories or add the module to a real host without an explicit decision.

## Isolated CI validation

For each converted module, add a disposable test evaluation that imports only that module and the minimum required stubs, sets `enable = true`, and verifies that its options evaluate. The test must not import `hosts/*/configuration.nix`, secrets, hardware, disko, or real profiles. It must not alter `nixosConfigurations` or activate the module in a host build.

The CI job must fail if the isolated evaluation cannot enable the module, but must not modify the repository tree or generate an applicable system configuration. Use the nixpkgs revision pinned by the flake.

## Risks and prerequisites

- Review implicit dependencies, hardware requirements, services, ports, and packages.
- Keep an explicit list of modules covered by this test; do not automatically traverse or import directories.
- Confirm that `enable = false` leaves no incompatible options or side effects.
- Require separate approval before importing the module into a real host or profile.

Until this proposal is approved and implemented, “inactive” continues to mean “not imported.”
