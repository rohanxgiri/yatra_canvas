import json
import unittest

from tools.android_acceptance import collect, exit_counts, sanitized_log


class AndroidAcceptanceTests(unittest.TestCase):
    def test_missing_and_ambiguous_device_reports_never_expose_serials(self):
        self.assertEqual(collect(None)["physical_acceptance"], "BLOCKED")
        report = collect("adb", run=lambda *args: "privateA device\nprivateB device\nemulator-5554 device")
        self.assertEqual(report["reason"], "choose_device")
        self.assertNotIn("privateA", json.dumps(report))
        self.assertEqual(report["authorized_non_emulator_devices"], 2)

    def test_log_export_keeps_only_known_counters_and_typed_installs(self):
        raw = (
            "I/flutter: YC_ACCEPT app_started assistant=true\n"
            "I/flutter: YC_ACCEPT city_pack_open jaipur v5 8 2 cached\n"
            "I/flutter: YC_ACCEPT city_pack_open synthetic_private v4 5 3 copied\n"
            "I/flutter: SocketException: Bearer private-token\n"
            "I/flutter: YC_ACCEPT backend_unreachable\n"
            "I/flutter: YC_ACCEPT backend_response 200\n"
            "E/AndroidRuntime: FATAL EXCEPTION\nI/flutter: YC_ACCEPT assistant_failed\n"
        )
        report = sanitized_log(raw)
        self.assertEqual(report["events"], {
            "app_started": 1, "city_pack_open": 1, "backend_unreachable": 1, "assistant_failed": 1,
        })
        self.assertEqual(report["pack_opens"][0]["version"], "v5")
        self.assertEqual(report["error_counts"], {"network": 1, "fatal_exception": 1})
        self.assertEqual(report["backend_http_status_counts"], {"200": 1})
        self.assertTrue(report["assistant_enabled_at_start"])
        self.assertNotIn("private", json.dumps(report))

    def test_exit_history_exports_reason_counts_without_process_metadata(self):
        self.assertEqual(
            exit_counts("pid=4242 reason=4 (CRASH) detail=private\n"
                        "reason=5 (CRASH NATIVE)\nreason=10 (USER REQUESTED)\n"
                        "reason=6 (ANR)\nreason=4 (CRASH)"),
            {"crash": 2, "native_crash": 1, "anr": 1},
        )
