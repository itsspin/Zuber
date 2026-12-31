"""Exercise the CurseForge request locally. No live API or credential required."""
from email.parser import BytesParser
from email.policy import default
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import release


@patch("builtins.print")
class Publishing(unittest.TestCase):
    def setUp(self):
        self.info = release.release_info()
        self.versions = [
            {"gameVersionTypeID": 517, "name": self.info[1], "id": 1},
            {"gameVersionTypeID": 88568, "name": self.info[1], "id": 2},
        ]

    def test_refuse_mismatch(self, _print):
        release.release_info("v" + self.info[0])
        for tag in ("v0.0", "latest", "v" + self.info[0] + "-test", "v9.9.999"):
            with self.assertRaises(ValueError):
                release.release_info(tag)
        for records in ([], self.versions[:1], self.versions * 2):
            with self.assertRaises(ValueError):
                release.game_id(records, self.info[1])

    @patch("http.client.HTTPSConnection")
    def test_credentials_and_preflight(self, connect, _print):
        for project, token in (("", "test"), ("123", ""), ("1/2", "test")):
            with self.assertRaises(ValueError):
                release.submit(self.info, project, token, upload=True)
        connect.assert_not_called()
        conn = connect.return_value
        response = conn.getresponse.return_value
        response.status = 200
        response.read.return_value = json.dumps(self.versions).encode()
        release.submit(self.info, "123", "test")
        connect.assert_called_once_with("wow.curseforge.com", timeout=60)
        conn.request.assert_called_once()
        method, path, body, headers = conn.request.call_args.args
        self.assertEqual((method, path, body), ("GET", "/api/game/versions", None))
        self.assertEqual(headers["X-Api-Token"], "test")
        conn.close.assert_called_once()

    @patch("http.client.HTTPSConnection")
    def test_refuse_redirect(self, connect, _print):
        conn = connect.return_value
        conn.getresponse.return_value.status = 302
        with self.assertRaisesRegex(ValueError, "HTTP 302"):
            release.submit(self.info, "123", "test", upload=True)
        connect.assert_called_once()
        conn.request.assert_called_once()
        conn.close.assert_called_once()

    @patch("http.client.HTTPSConnection")
    def test_upload(self, connect, _print):
        conn = connect.return_value
        response = conn.getresponse.return_value
        response.status = 200
        response.read.side_effect = [json.dumps(self.versions).encode(), b'{"id": 456}']
        release.submit(self.info, "123", "test", upload=True)
        self.assertEqual(conn.request.call_count, 2)
        self.assertEqual(conn.close.call_count, 2)
        method, path, body, headers = conn.request.call_args.args
        self.assertEqual((method, path), ("POST", "/api/projects/123/upload-file"))
        self.assertEqual(headers["X-Api-Token"], "test")
        content_type = headers["Content-Type"]
        msg = BytesParser(policy=default).parsebytes(f"Content-Type: {content_type}\r\n\r\n".encode() + body)
        meta, addon = msg.iter_parts()
        self.assertEqual(meta.get_param("name", header="Content-Disposition"), "metadata")
        self.assertEqual(addon.get_param("name", header="Content-Disposition"), "file")
        fields = json.loads(meta.get_payload(decode=True))
        self.assertEqual(fields["gameVersions"], [2])
        self.assertEqual(fields["changelog"], self.info[2].read_text(encoding="utf8"))
        self.assertEqual(fields["releaseType"], "release")
        self.assertEqual(addon.get_filename(), self.info[3].name)
        self.assertEqual(addon.get_payload(decode=True), self.info[3].read_bytes())


if __name__ == "__main__":
    unittest.main()
