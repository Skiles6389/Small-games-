#!/usr/bin/env python3
"""Checks 2048: Gem Merge ASC helpers without talking to Apple.

    python3 tool/testflight/test_asc_team_id.py
"""
import base64
import json
import os
import subprocess
import sys
import tempfile
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_auth  # noqa: E402
import asc_team_id  # noqa: E402


def unpad(text):
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def der(raw):
    def number(data):
        data = data.lstrip(b"\x00") or b"\x00"
        if data[0] & 0x80:
            data = b"\x00" + data
        return b"\x02" + bytes([len(data)]) + data

    body = number(raw[:32]) + number(raw[32:])
    return b"\x30" + bytes([len(body)]) + body


def main():
    with tempfile.TemporaryDirectory() as folder:
        key = os.path.join(folder, "AuthKey_TEST.p8")
        public = os.path.join(folder, "public.pem")
        generated = subprocess.run(
            ["openssl", "ecparam", "-name", "prime256v1", "-genkey", "-noout"],
            capture_output=True,
            check=True,
        ).stdout
        subprocess.run(
            ["openssl", "pkcs8", "-topk8", "-nocrypt", "-out", key],
            input=generated,
            check=True,
            capture_output=True,
        )
        subprocess.run(
            ["openssl", "pkey", "-in", key, "-pubout", "-out", public],
            check=True,
            capture_output=True,
        )

        for index in range(40):
            token = asc_auth.make_token(
                "KEYID12345", "issuer-id", key, now=1_800_000_000 + index
            )
            head, claims, signature = token.split(".")
            assert json.loads(unpad(head)) == {
                "alg": "ES256",
                "kid": "KEYID12345",
                "typ": "JWT",
            }
            body = json.loads(unpad(claims))
            assert body["iss"] == "issuer-id"
            assert body["aud"] == "appstoreconnect-v1"
            raw = unpad(signature)
            assert len(raw) == 64, len(raw)
            signed = os.path.join(folder, "signed")
            sig = os.path.join(folder, "sig")
            with open(signed, "w") as file:
                file.write(head + "." + claims)
            with open(sig, "wb") as file:
                file.write(der(raw))
            check = subprocess.run(
                ["openssl", "dgst", "-sha256", "-verify", public, "-signature", sig, signed],
                capture_output=True,
                text=True,
            )
            assert "Verified OK" in check.stdout, check.stdout + check.stderr

    reply = {
        "data": [
            {
                "id": "bid-other",
                "attributes": {
                    "identifier": "com.cngproductions.merge2048.widget",
                    "seedId": "WRONG00000",
                },
            },
            {
                "id": "bid-main",
                "attributes": {
                    "identifier": "com.cngproductions.merge2048",
                    "seedId": "72T756RF3X",
                },
            },
        ]
    }
    with mock.patch.object(asc_team_id, "api_request", return_value=reply):
        found = asc_team_id.find_bundle("token", "com.cngproductions.merge2048")
        assert found == ("bid-main", "72T756RF3X")
        assert asc_team_id.find_bundle("token", "com.cngproductions.other") is None

    created = {
        "data": {
            "id": "bid-new",
            "attributes": {
                "identifier": "com.cngproductions.merge2048",
                "seedId": "72T756RF3X",
                "name": "2048: Gem Merge",
            },
        }
    }
    with mock.patch.object(asc_team_id, "api_request", return_value=created):
        with mock.patch.object(asc_team_id, "find_bundle", return_value=None):
            resource, team = asc_team_id.ensure_bundle(
                "token", "com.cngproductions.merge2048", "2048: Gem Merge"
            )
            assert resource == "bid-new"
            assert team == "72T756RF3X"

    print("asc_team_id: ok")


if __name__ == "__main__":
    main()
