#!/usr/bin/env python3
"""Read-only GPU catalog clients for Runpod and Salad."""

import argparse
import json
import os
import re
import stat
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote, urlencode

API_BASE_URL = "https://api.runpod.io"
SALAD_API_BASE_URL = "https://api.salad.com/api/public"
RUNPOD_API_KEY_FILE_ENV = "RUNPOD_API_KEY_FILE"
SALAD_API_KEY_FILE_ENV = "SALAD_API_KEY_FILE"
CONNECT_TIMEOUT_SECONDS = "5"
MAX_TIMEOUT_SECONDS = "20"


class ClientError(Exception):
    """A safe-to-display API or configuration error."""


def load_api_key(
    file_env: str = RUNPOD_API_KEY_FILE_ENV,
    provider: str = "Runpod",
) -> str:
    secret_file = os.environ.get(file_env)
    if not secret_file:
        raise ClientError(
            f"{provider} API access is disabled; configure its SOPS key in the "
            "SecurityAudit Home Manager profile."
        )

    path = Path(secret_file)
    try:
        file_stat = path.stat()
        if not stat.S_ISREG(file_stat.st_mode):
            raise ClientError("SOPS API key path is not a regular file.")
        if file_stat.st_mode & 0o077:
            raise ClientError("SOPS API key file permissions must exclude group and other access.")
        api_key = path.read_text(encoding="utf-8").strip()
    except FileNotFoundError as error:
        raise ClientError(
            f"The {provider} SOPS API key is missing or disabled; add its key to the "
            "encrypted host secrets file and enable the provider option."
        ) from error
    except OSError as error:
        raise ClientError(f"Could not read the {provider} SOPS API key file.") from error

    if not api_key:
        raise ClientError(f"{provider} SOPS API key file is empty.")
    if any(character.isspace() for character in api_key):
        raise ClientError(f"{provider} SOPS API key must be a single token.")
    return api_key


def _request_json(
    url: str,
    api_key: str,
    header_name: str,
    provider: str,
    header_value_prefix: str = "",
) -> object:
    auth_config = (
        f"header = {json.dumps(f'{header_name}: {header_value_prefix}{api_key}')}\n"
        'header = "Accept: application/json"\n'
    )
    command = [
        "curl",
        "--config",
        "-",
        "--silent",
        "--show-error",
        "--fail-with-body",
        "--connect-timeout",
        CONNECT_TIMEOUT_SECONDS,
        "--max-time",
        MAX_TIMEOUT_SECONDS,
        "--max-redirs",
        "0",
        "--proto",
        "=https",
        "--request",
        "GET",
        "--write-out",
        "\n%{http_code}",
        url,
    ]
    try:
        response = subprocess.run(
            command,
            input=auth_config,
            capture_output=True,
            check=False,
            text=True,
        )
    except FileNotFoundError as error:
        raise ClientError("curl is unavailable in this environment.") from error
    except subprocess.TimeoutExpired as error:
        raise ClientError(f"{provider} request timed out.") from error
    except OSError as error:
        raise ClientError(f"Could not start the {provider} request.") from error

    try:
        body, status_text = response.stdout.rsplit("\n", 1)
        status = int(status_text)
    except (ValueError, AttributeError) as error:
        raise ClientError(
            f"{provider} request failed before returning an HTTP status "
            f"(curl exit {response.returncode})."
        ) from error

    if status == 0:
        if response.returncode == 28:
            raise ClientError(f"{provider} request timed out.")
        raise ClientError(f"{provider} request failed before receiving an HTTP response.")
    if status == 401:
        raise ClientError(f"{provider} rejected the API key (HTTP 401).")
    if status == 403:
        if provider == "Runpod":
            raise ClientError(
                "Runpod denied this read; check the account:read/catalog:read scopes (HTTP 403)."
            )
        raise ClientError(f"{provider} denied this read; check API key permissions (HTTP 403).")
    if status == 429:
        raise ClientError(f"{provider} rate limit reached (HTTP 429); retry later.")
    if status < 200 or status >= 300:
        raise ClientError(f"{provider} returned HTTP {status}.")
    if response.returncode != 0:
        raise ClientError(f"{provider} transfer failed (curl exit {response.returncode}).")

    try:
        return json.loads(body)
    except json.JSONDecodeError as error:
        raise ClientError(f"{provider} returned invalid JSON.") from error


class ReadOnlyRunpodClient:
    """Fixed-endpoint Runpod v2 client that issues GET requests only."""

    def __init__(self, api_key: str) -> None:
        self._api_key = api_key

    def _get_json(self, path: str, query: dict[str, str] | None = None) -> object:
        url = f"{API_BASE_URL}{path}"
        if query:
            url = f"{url}?{urlencode(query)}"
        return _request_json(
            url,
            self._api_key,
            "Authorization",
            "Runpod",
            "Bearer ",
        )

    def get_account(self) -> dict[str, object]:
        data = self._get_json("/v2/account")
        if (
            not isinstance(data, dict)
            or not isinstance(data.get("id"), str)
            or "email" not in data
        ):
            raise ClientError("Runpod returned an invalid account response.")
        email = data.get("email")
        if email is not None and not isinstance(email, str):
            raise ClientError("Runpod returned an invalid account response.")
        return data

    def get_account_limits(self) -> dict[str, object]:
        data = self._get_json("/v2/account/limits")
        if (
            not isinstance(data, dict)
            or not isinstance(data.get("spendRate"), dict)
            or not isinstance(data.get("serverlessWorkers"), dict)
        ):
            raise ClientError("Runpod returned an invalid account-limits response.")
        return data

    def get_gpu_types(self, product: str | None = None) -> list[dict[str, object]]:
        query = {"include": "AVAILABILITY", "product": product} if product else None
        data = self._get_json("/v2/catalog/gpus", query)
        if not isinstance(data, dict) or not isinstance(data.get("gpus"), list):
            raise ClientError("Runpod returned an invalid GPU catalog response.")

        gpus = data["gpus"]
        for gpu in gpus:
            if (
                not isinstance(gpu, dict)
                or not isinstance(gpu.get("id"), str)
                or not isinstance(gpu.get("name"), str)
                or not isinstance(gpu.get("price"), dict)
                or not gpu["price"]
            ):
                raise ClientError("Runpod returned an invalid GPU catalog entry.")
            for price in gpu["price"].values():
                if price is not None and (
                    not isinstance(price, (int, float)) or isinstance(price, bool)
                ):
                    raise ClientError("Runpod returned an invalid GPU price.")
        return gpus

    def get_data_centers(self, include_gpu_availability: bool = False) -> list[dict[str, object]]:
        query = {"include": "GPU_AVAILABILITY"} if include_gpu_availability else None
        data = self._get_json("/v2/catalog/datacenters", query)
        if not isinstance(data, dict) or not isinstance(data.get("dataCenters"), list):
            raise ClientError("Runpod returned an invalid data-center response.")

        data_centers = data["dataCenters"]
        if any(
            not isinstance(center, dict)
            or not isinstance(center.get("id"), str)
            or not isinstance(center.get("name"), str)
            for center in data_centers
        ):
            raise ClientError("Runpod returned an invalid data-center entry.")
        return data_centers


class ReadOnlySaladClient:
    """Fixed-endpoint Salad client that lists GPU classes and their prices."""

    def __init__(self, api_key: str, organization: str) -> None:
        if not re.fullmatch(r"[a-z][a-z0-9-]{0,61}[a-z0-9]", organization):
            raise ClientError("Salad organization name has an invalid format.")
        self._api_key = api_key
        self._organization = organization

    def get_gpu_classes(self) -> list[dict[str, object]]:
        organization = quote(self._organization, safe="")
        data = _request_json(
            f"{SALAD_API_BASE_URL}/organizations/{organization}/gpu-classes",
            self._api_key,
            "Salad-Api-Key",
            "Salad",
        )
        if not isinstance(data, dict) or not isinstance(data.get("items"), list):
            raise ClientError("Salad returned an invalid GPU-class catalog response.")

        gpu_classes = data["items"]
        for gpu_class in gpu_classes:
            if (
                not isinstance(gpu_class, dict)
                or not isinstance(gpu_class.get("id"), str)
                or not isinstance(gpu_class.get("name"), str)
                or not isinstance(gpu_class.get("prices"), list)
                or not gpu_class["prices"]
            ):
                raise ClientError("Salad returned an invalid GPU-class catalog entry.")
            for price in gpu_class["prices"]:
                if (
                    not isinstance(price, dict)
                    or not isinstance(price.get("priority"), (str, type(None)))
                    or not isinstance(price.get("price"), str)
                    or not price["price"]
                ):
                    raise ClientError("Salad returned an invalid GPU-class price.")
        return gpu_classes


PROVIDERS = ("runpod", "salad")


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Read-only GPU catalog and pricing queries; no cloud resource operations."
    )
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("providers", help="list supported read-only providers")

    account = commands.add_parser("account", help="show the Runpod account associated with the API key")
    account.add_argument("--provider", choices=PROVIDERS, default="runpod")
    limits = commands.add_parser("limits", help="show Runpod account spend and worker limits")
    limits.add_argument("--provider", choices=PROVIDERS, default="runpod")

    gpus = commands.add_parser("gpus", help="list provider GPU types and published prices")
    gpus.add_argument("--provider", choices=PROVIDERS, default="runpod")
    gpus.add_argument(
        "--organization",
        help="Salad organization name (required with --provider salad)",
    )
    gpus.add_argument(
        "--availability",
        action="store_true",
        help="include availability for a specified deployment product",
    )
    gpus.add_argument(
        "--product",
        choices=("POD", "CLUSTER", "SERVERLESS"),
        help="required with --availability",
    )

    data_centers = commands.add_parser("datacenters", help="list data-center regions")
    data_centers.add_argument("--provider", choices=PROVIDERS, default="runpod")
    data_centers.add_argument(
        "--gpu-availability",
        action="store_true",
        help="include GPU availability by data center",
    )
    commands.add_parser(
        "benchmark",
        help="run only the local Hashcat benchmark; no hashes or targets are accepted",
    )
    return parser


def _print_gpu(gpu: dict[str, object]) -> None:
    memory = gpu.get("memory")
    memory_text = (
        f", {memory} GB VRAM"
        if isinstance(memory, (int, float)) and not isinstance(memory, bool)
        else ""
    )
    prices = gpu["price"]
    price_text = ", ".join(
        f"{tier} ${price:.4f}/GPU-hour"
        for tier, price in prices.items()
        if isinstance(price, (int, float)) and not isinstance(price, bool)
    )
    if not price_text:
        price_text = "price unavailable"
    availability = gpu.get("availability")
    availability_text = f", availability {availability}" if isinstance(availability, str) else ""
    print(f"{gpu['name']} ({gpu['id']}){memory_text}: {price_text}{availability_text}")


def _print_salad_gpu_class(gpu_class: dict[str, object]) -> None:
    prices = ", ".join(
        f"{price['priority'] or 'default'}: {price['price']}/GPU-hour"
        for price in gpu_class["prices"]
    )
    print(f"{gpu_class['name']} ({gpu_class['id']}): {prices}")


def main(argv: list[str] | None = None) -> int:
    parser = _build_parser()
    args = parser.parse_args(argv)
    if args.command == "providers":
        print("\n".join(PROVIDERS))
        return 0

    if args.command == "benchmark":
        print("Running the local Hashcat benchmark only; no hash input is used.")
        try:
            return subprocess.run(["hashcat", "--benchmark"], check=False).returncode
        except FileNotFoundError:
            print("hashcat is unavailable in this environment.", file=sys.stderr)
            return 1

    if args.command == "gpus" and args.availability != (args.product is not None):
        parser.error("--product and --availability must be used together")

    try:
        if args.provider == "salad":
            if args.command != "gpus":
                raise ClientError("This Salad adapter supports GPU catalog queries only.")
            if args.availability or args.product:
                raise ClientError("Salad availability queries are not enabled in this read-only client.")
            if not args.organization:
                parser.error("--organization is required with --provider salad.")
            client = ReadOnlySaladClient(
                load_api_key(SALAD_API_KEY_FILE_ENV, "Salad"),
                args.organization,
            )
            for gpu_class in client.get_gpu_classes():
                _print_salad_gpu_class(gpu_class)
            return 0

        client = ReadOnlyRunpodClient(load_api_key())
        if args.command == "account":
            account = client.get_account()
            print(f"Account ID: {account['id']}")
            print(f"Email: {account.get('email') or 'not available'}")
        elif args.command == "limits":
            print(json.dumps(client.get_account_limits(), indent=2, sort_keys=True))
        elif args.command == "gpus":
            for gpu in client.get_gpu_types(args.product):
                _print_gpu(gpu)
        elif args.command == "datacenters":
            print(
                json.dumps(
                    client.get_data_centers(args.gpu_availability),
                    indent=2,
                    sort_keys=True,
                )
            )
    except ClientError as error:
        print(f"gpu-remote: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
