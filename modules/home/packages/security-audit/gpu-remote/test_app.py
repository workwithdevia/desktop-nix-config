import io
import json
import os
import subprocess
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch

import app


FAKE_API_KEY = "test-only-runpod-key-not-a-credential"
FAKE_SALAD_API_KEY = "test-only-salad-key-not-a-credential"


def mocked_response(payload, status=200, curl_status=0):
    return subprocess.CompletedProcess(
        args=[],
        returncode=curl_status,
        stdout=f"{json.dumps(payload)}\n{status}",
        stderr="",
    )


class ReadOnlyRunpodApiTests(unittest.TestCase):
    def test_api_key_file_is_read_only_when_private(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "secret"
            path.write_text(f"{FAKE_API_KEY}\n", encoding="utf-8")
            path.chmod(0o400)
            with patch.dict(os.environ, {app.RUNPOD_API_KEY_FILE_ENV: str(path)}):
                self.assertEqual(app.load_api_key(), FAKE_API_KEY)

    def test_api_key_file_rejects_broad_permissions_without_printing_value(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "secret"
            path.write_text(FAKE_API_KEY, encoding="utf-8")
            path.chmod(0o644)
            with patch.dict(os.environ, {app.RUNPOD_API_KEY_FILE_ENV: str(path)}):
                with self.assertRaises(app.ClientError) as error:
                    app.load_api_key()
        self.assertNotIn(FAKE_API_KEY, str(error.exception))

    def test_salad_api_key_uses_its_own_private_sops_path(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "salad-secret"
            path.write_text(FAKE_SALAD_API_KEY, encoding="utf-8")
            path.chmod(0o400)
            with patch.dict(os.environ, {app.SALAD_API_KEY_FILE_ENV: str(path)}):
                self.assertEqual(
                    app.load_api_key(app.SALAD_API_KEY_FILE_ENV, "Salad"),
                    FAKE_SALAD_API_KEY,
                )

    @patch("app.subprocess.run")
    def test_account_request_uses_production_https_get_and_keeps_key_off_argv(self, run):
        payload = {"id": "test-account", "email": "test@example.invalid"}
        run.return_value = mocked_response(payload)

        result = app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

        self.assertEqual(result, payload)
        command = run.call_args.args[0]
        self.assertIn("https://api.runpod.io/v2/account", command)
        self.assertEqual(command[command.index("--request") + 1], "GET")
        self.assertNotIn(FAKE_API_KEY, " ".join(command))
        self.assertIn(FAKE_API_KEY, run.call_args.kwargs["input"])
        self.assertTrue(run.call_args.kwargs["text"])

    @patch("app.subprocess.run")
    def test_account_limits_use_the_read_only_limits_endpoint(self, run):
        payload = {
            "spendRate": {"limit": 80, "current": 12.4},
            "serverlessWorkers": {"limit": 10},
        }
        run.return_value = mocked_response(payload)

        result = app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account_limits()

        self.assertEqual(result, payload)
        self.assertIn("https://api.runpod.io/v2/account/limits", run.call_args.args[0])

    @patch("app.subprocess.run")
    def test_gpu_availability_is_requested_only_with_a_known_product(self, run):
        run.return_value = mocked_response(
            {
                "gpus": [
                    {
                        "id": "Test GPU",
                        "name": "Test GPU",
                        "price": {"secure": 0.5},
                        "availability": "HIGH",
                    }
                ]
            }
        )

        gpus = app.ReadOnlyRunpodClient(FAKE_API_KEY).get_gpu_types("POD")

        self.assertEqual(gpus[0]["price"], {"secure": 0.5})
        command = run.call_args.args[0]
        self.assertIn(
            "https://api.runpod.io/v2/catalog/gpus?include=AVAILABILITY&product=POD",
            command,
        )
        self.assertEqual(command[command.index("--request") + 1], "GET")

    @patch("app.subprocess.run")
    def test_data_center_catalog_uses_documented_gpu_availability_query(self, run):
        run.return_value = mocked_response({"dataCenters": [{"id": "test-1", "name": "Test"}]})

        centers = app.ReadOnlyRunpodClient(FAKE_API_KEY).get_data_centers(True)

        self.assertEqual(centers[0]["id"], "test-1")
        self.assertIn(
            "https://api.runpod.io/v2/catalog/datacenters?include=GPU_AVAILABILITY",
            run.call_args.args[0],
        )

    @patch("app.subprocess.run")
    def test_http_authentication_error_does_not_expose_response_body_or_key(self, run):
        run.return_value = mocked_response(
            {"detail": "private-body-marker", "echo": FAKE_API_KEY},
            status=401,
            curl_status=22,
        )

        with self.assertRaises(app.ClientError) as error:
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

        self.assertIn("HTTP 401", str(error.exception))
        self.assertNotIn(FAKE_API_KEY, str(error.exception))
        self.assertNotIn("private-body-marker", str(error.exception))

    @patch("app.subprocess.run")
    def test_forbidden_response_explains_read_scope_without_echoing_body(self, run):
        run.return_value = mocked_response({"detail": "private provider detail"}, 403, 22)

        with self.assertRaises(app.ClientError) as error:
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_gpu_types()

        self.assertIn("account:read/catalog:read", str(error.exception))
        self.assertNotIn("private provider detail", str(error.exception))

    @patch("app.subprocess.run")
    def test_rate_limit_is_reported_without_retrying(self, run):
        run.return_value = mocked_response({"detail": "rate limited"}, 429, 22)

        with self.assertRaises(app.ClientError) as error:
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

        self.assertIn("HTTP 429", str(error.exception))
        run.assert_called_once()

    @patch("app.subprocess.run")
    def test_curl_timeout_is_reported(self, run):
        run.return_value = subprocess.CompletedProcess(
            args=[],
            returncode=28,
            stdout="\n000",
            stderr="",
        )

        with self.assertRaisesRegex(app.ClientError, "timed out"):
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

    @patch("app.subprocess.run")
    def test_connection_failure_is_reported_without_curl_diagnostics(self, run):
        run.return_value = subprocess.CompletedProcess(
            args=[],
            returncode=7,
            stdout="\n000",
            stderr=f"connection refused: {FAKE_API_KEY}",
        )

        with self.assertRaises(app.ClientError) as error:
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

        self.assertIn("before receiving an HTTP response", str(error.exception))
        self.assertNotIn(FAKE_API_KEY, str(error.exception))

    @patch("app.subprocess.run")
    def test_invalid_json_and_invalid_catalog_shapes_are_rejected(self, run):
        run.return_value = subprocess.CompletedProcess(
            args=[],
            returncode=0,
            stdout="not-json\n200",
            stderr="",
        )
        with self.assertRaisesRegex(app.ClientError, "invalid JSON"):
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_account()

        run.return_value = mocked_response({"gpus": [{"id": "missing-price"}]})
        with self.assertRaisesRegex(app.ClientError, "invalid GPU catalog entry"):
            app.ReadOnlyRunpodClient(FAKE_API_KEY).get_gpu_types()

    @patch("app.subprocess.run")
    def test_error_output_never_contains_api_key(self, run):
        run.return_value = mocked_response(
            {"detail": FAKE_API_KEY},
            status=500,
            curl_status=22,
        )
        stderr = io.StringIO()

        with patch.dict(os.environ, {app.RUNPOD_API_KEY_FILE_ENV: "/unused"}):
            with patch.object(app, "load_api_key", return_value=FAKE_API_KEY):
                with redirect_stderr(stderr):
                    self.assertEqual(app.main(["account"]), 1)

        self.assertNotIn(FAKE_API_KEY, stderr.getvalue())

    @patch("app.subprocess.run")
    @patch("app.load_api_key", return_value=FAKE_SALAD_API_KEY)
    def test_salad_gpu_catalog_uses_documented_endpoint_header_and_prices(self, _load_key, run):
        run.return_value = mocked_response(
            {
                "items": [
                    {
                        "id": "test-gpu-class",
                        "name": "Test GPU",
                        "prices": [{"priority": "batch", "price": "$0.20"}],
                    }
                ]
            }
        )
        stdout = io.StringIO()

        with redirect_stdout(stdout):
            result = app.main(
                [
                    "gpus",
                    "--provider",
                    "salad",
                    "--organization",
                    "test-org",
                ]
            )

        self.assertEqual(result, 0)
        command = run.call_args.args[0]
        self.assertIn(
            "https://api.salad.com/api/public/organizations/test-org/gpu-classes",
            command,
        )
        self.assertEqual(command[command.index("--request") + 1], "GET")
        self.assertNotIn(FAKE_SALAD_API_KEY, " ".join(command))
        self.assertIn(f"Salad-Api-Key: {FAKE_SALAD_API_KEY}", run.call_args.kwargs["input"])
        self.assertIn("batch: $0.20/GPU-hour", stdout.getvalue())

    @patch("app.subprocess.run")
    def test_salad_catalog_rejects_malformed_response_and_provider_errors(self, run):
        run.return_value = mocked_response({"items": [{"id": "missing-fields"}]})
        with self.assertRaisesRegex(app.ClientError, "invalid GPU-class catalog entry"):
            app.ReadOnlySaladClient(FAKE_SALAD_API_KEY, "test-org").get_gpu_classes()

        run.return_value = mocked_response({"detail": "private provider detail"}, 403, 22)
        with self.assertRaises(app.ClientError) as error:
            app.ReadOnlySaladClient(FAKE_SALAD_API_KEY, "test-org").get_gpu_classes()
        self.assertIn("HTTP 403", str(error.exception))
        self.assertNotIn("private provider detail", str(error.exception))
        self.assertNotIn(FAKE_SALAD_API_KEY, str(error.exception))

    def test_salad_organization_name_must_match_documented_format(self):
        for organization in ("", "A-team", "-team", "team-"):
            with self.subTest(organization=organization):
                with self.assertRaisesRegex(app.ClientError, "organization name"):
                    app.ReadOnlySaladClient(FAKE_SALAD_API_KEY, organization)

    def test_providers_command_lists_only_supported_catalog_adapters(self):
        stdout = io.StringIO()
        with redirect_stdout(stdout):
            self.assertEqual(app.main(["providers"]), 0)
        self.assertEqual(stdout.getvalue().splitlines(), ["runpod", "salad"])

    def test_salad_rejects_runpod_only_operations_before_authentication(self):
        stderr = io.StringIO()
        with patch.object(app, "load_api_key", side_effect=AssertionError):
            with redirect_stderr(stderr):
                self.assertEqual(app.main(["account", "--provider", "salad"]), 1)
        self.assertIn("GPU catalog queries only", stderr.getvalue())

    @patch("app.subprocess.run")
    def test_benchmark_remains_local_and_does_not_read_sops_key(self, run):
        run.return_value.returncode = 0
        stdout = io.StringIO()

        with patch.object(app, "load_api_key", side_effect=AssertionError):
            with redirect_stdout(stdout):
                self.assertEqual(app.main(["benchmark"]), 0)

        run.assert_called_once_with(["hashcat", "--benchmark"], check=False)
        self.assertIn("local Hashcat benchmark", stdout.getvalue())

    def test_cli_rejects_hash_inputs_and_mismatched_gpu_options(self):
        stderr = io.StringIO()
        with redirect_stderr(stderr), self.assertRaises(SystemExit):
            app.main(["account", "--hash", "example"])

        with redirect_stderr(stderr), self.assertRaises(SystemExit):
            app.main(["gpus", "--availability"])


if __name__ == "__main__":
    unittest.main()
