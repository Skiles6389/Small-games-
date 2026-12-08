#!/usr/bin/env python3
"""Asks App Store Connect which team owns the app's bundle id, and prints
that team's id (ten letters and digits). Xcode needs it to sign the app.

Used by .github/workflows/sudoku-testflight.yml. It doubles as an early
check that the App Store Connect API key works and that the bundle id has
been registered, before a long build is spent finding out.

    python3 asc_team_id.py <bundle id>

It reads the key from the environment:

    ASC_KEY_ID      the key's id (e.g. 2X9R4HXF34)
    ASC_ISSUER_ID   the issuer id (a long id with dashes)
    ASC_KEY_PATH    the path of the key's .p8 file

It needs only Python 3 and the `openssl` program, both on every macOS
runner. Nothing secret is printed.
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(signature: bytes) -> bytes:
    """openssl writes an ECDSA signature as two numbers wrapped in ASN.1.
    A token wants the two numbers alone, 32 bytes each."""

    def read_length(at):
        first = signature[at]
        if first < 0x80:
            return first, at + 1
        count = first & 0x7F
        return int.from_bytes(signature[at + 1 : at + 1 + count], "big"), at + 1 + count

    if signature[0] != 0x30:
        raise ValueError("not an ECDSA signature")
    _, at = read_length(1)
    numbers = []
    for _ in range(2):
        if signature[at] != 0x02:
            raise ValueError("not an ECDSA signature")
        length, at = read_length(at + 1)
        numbers.append(int.from_bytes(signature[at : at + length], "big"))
        at += length
    return b"".join(n.to_bytes(32, "big") for n in numbers)


def make_token(key_id: str, issuer_id: str, key_path: str, now=None) -> str:
    """A short-lived token for the App Store Connect API (ES256)."""
    now = int(time.time() if now is None else now)
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    claims = {
        "iss": issuer_id,
        "iat": now,
        "exp": now + 10 * 60,
        "aud": "appstoreconnect-v1",
    }
    signed = (
        b64url(json.dumps(header, separators=(",", ":")).encode())
        + "."
        + b64url(json.dumps(claims, separators=(",", ":")).encode())
    )
    result = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signed.encode(),
        capture_output=True,
    )
    if result.returncode != 0:
        raise SystemExit(
            "::error::The App Store Connect key could not be used to sign. "
            "ASC_KEY_P8 must be the whole text of the .p8 file, from "
            "-----BEGIN PRIVATE KEY----- to -----END PRIVATE KEY-----."
        )
    return signed + "." + b64url(der_to_raw(result.stdout))


def pick_team(response: dict, bundle_id: str):
    """The team id (Apple calls it the seed id) of exactly [bundle_id]."""
    for item in response.get("data", []):
        attributes = item.get("attributes", {})
        if attributes.get("identifier") == bundle_id:
            return attributes.get("seedId")
    return None


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    bundle_id = sys.argv[1]
    try:
        key_id = os.environ["ASC_KEY_ID"]
        issuer_id = os.environ["ASC_ISSUER_ID"]
        key_path = os.environ["ASC_KEY_PATH"]
    except KeyError as missing:
        raise SystemExit(f"::error::{missing.args[0]} is not set")

    query = urllib.parse.urlencode(
        {
            "filter[identifier]": bundle_id,
            "fields[bundleIds]": "identifier,seedId,platform",
            "limit": "200",
        }
    )
    request = urllib.request.Request(
        f"{API}/bundleIds?{query}",
        headers={"Authorization": "Bearer " + make_token(key_id, issuer_id, key_path)},
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as reply:
            response = json.load(reply)
    except urllib.error.HTTPError as error:
        if error.code == 401:
            raise SystemExit(
                "::error::App Store Connect did not accept the API key (401). "
                "Check that ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 all belong "
                "to the same key, and that the key has not been revoked."
            )
        if error.code == 403:
            raise SystemExit(
                "::error::The API key is not allowed to read the app's "
                "identifiers (403). It needs the Admin role."
            )
        raise SystemExit(f"::error::App Store Connect answered {error.code}: {error.reason}")
    except urllib.error.URLError as error:
        raise SystemExit(f"::error::App Store Connect could not be reached: {error.reason}")

    team = pick_team(response, bundle_id)
    if not team:
        raise SystemExit(
            f"::error::The bundle id {bundle_id} is not registered in this Apple "
            "Developer account. Register it first: developer.apple.com → "
            "Certificates, Identifiers & Profiles → Identifiers → + → App IDs."
        )
    print(team)


if __name__ == "__main__":
    main()
