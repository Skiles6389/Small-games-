#!/usr/bin/env python3
"""CI helper: import is separate; this finds/creates an App Store profile.

Given a distribution .p12 already imported into the keychain, talks to
App Store Connect to ensure an IOS_APP_STORE provisioning profile exists
for the bundle id and that certificate, downloads it, and prints:

    profile_name=<name>
    profile_path=<absolute path to .mobileprovision>
    certificate_id=<ASC certificate id>

No devices are required for App Store profiles.

    python3 prepare_app_store_signing.py <bundle id> <path to .p12> <p12 password> <output dir>

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH.
"""
from __future__ import annotations

import base64
import os
import re
import subprocess
import sys
import tempfile

from asc_auth import api_request, env_credentials, make_token

CERT_TYPE = "IOS_DISTRIBUTION"
PROFILE_TYPE = "IOS_APP_STORE"
# No spaces: used as PROVISIONING_PROFILE_SPECIFIER and in shell eval.
PROFILE_NAME = "SudokuAppStore"


def run(cmd, **kwargs):
    return subprocess.run(cmd, check=True, capture_output=True, text=True, **kwargs)


def p12_serial_hex(p12_path: str, password: str) -> str:
    """Certificate serial number from the .p12, as uppercase hex (no colons)."""
    with tempfile.TemporaryDirectory() as folder:
        pem = os.path.join(folder, "cert.pem")
        # -clcerts: certificate only; -nokeys: no private key in the PEM.
        run(
            [
                "openssl",
                "pkcs12",
                "-in",
                p12_path,
                "-out",
                pem,
                "-clcerts",
                "-nokeys",
                "-passin",
                f"pass:{password}",
            ]
        )
        text = run(["openssl", "x509", "-in", pem, "-noout", "-serial"]).stdout
        # serial=0ABC...
        match = re.search(r"serial=([0-9A-Fa-f]+)", text)
        if not match:
            raise SystemExit(f"::error::Could not read the certificate serial from {p12_path}")
        return match.group(1).upper().lstrip("0") or "0"


def find_certificate_id(token: str, serial_hex: str) -> str:
    response = api_request(
        "GET",
        "/certificates",
        token,
        query={"filter[certificateType]": CERT_TYPE, "limit": "200"},
    )
    want = serial_hex.upper().lstrip("0") or "0"
    for item in (response or {}).get("data") or []:
        # Apple returns serialNumber as a decimal string sometimes, or hex.
        raw = str((item.get("attributes") or {}).get("serialNumber") or "")
        as_hex = raw.upper().replace(":", "")
        if as_hex.isdigit() and not re.search(r"[A-F]", as_hex):
            # Decimal serial → hex
            as_hex = format(int(as_hex), "X")
        as_hex = as_hex.lstrip("0") or "0"
        if as_hex == want:
            return item["id"]
        # Also try matching the certificateContent DER serial via openssl
        # when the API field format is odd.
        content = (item.get("attributes") or {}).get("certificateContent")
        if content:
            try:
                der = base64.b64decode(content)
                with tempfile.NamedTemporaryFile(suffix=".cer") as tmp:
                    tmp.write(der)
                    tmp.flush()
                    serial_out = run(
                        ["openssl", "x509", "-inform", "DER", "-in", tmp.name, "-noout", "-serial"]
                    ).stdout
                match = re.search(r"serial=([0-9A-Fa-f]+)", serial_out)
                if match and (match.group(1).upper().lstrip("0") or "0") == want:
                    return item["id"]
            except Exception:
                pass
    raise SystemExit(
        "::error::The distribution certificate in IOS_DIST_P12_BASE64 is not "
        f"on this App Store Connect account (serial {serial_hex}). Re-run "
        "tool/testflight/create_distribution_cert.py with this account's API "
        "key, or use a .p12 that belongs to this team."
    )


def find_bundle_id_resource(token: str, bundle_id: str) -> tuple[str, str]:
    response = api_request(
        "GET",
        "/bundleIds",
        token,
        query={
            "filter[identifier]": bundle_id,
            "fields[bundleIds]": "identifier,seedId,platform",
            "limit": "200",
        },
    )
    for item in (response or {}).get("data") or []:
        if (item.get("attributes") or {}).get("identifier") == bundle_id:
            seed = (item.get("attributes") or {}).get("seedId") or ""
            return item["id"], seed
    raise SystemExit(
        f"::error::The bundle id {bundle_id} is not registered in this Apple "
        "Developer account."
    )


def list_app_store_profiles(token: str) -> list[dict]:
    response = api_request(
        "GET",
        "/profiles",
        token,
        query={
            "filter[profileType]": PROFILE_TYPE,
            "filter[name]": PROFILE_NAME,
            "limit": "50",
        },
    )
    return list((response or {}).get("data") or [])


def profile_matches_bundle_and_cert(
    token: str, profile_id: str, bundle_resource_id: str, cert_id: str
) -> bool:
    bundle = api_request(
        "GET", f"/profiles/{profile_id}/bundleId", token, query={"fields[bundleIds]": "identifier"}
    )
    certs = api_request(
        "GET",
        f"/profiles/{profile_id}/certificates",
        token,
        query={"fields[certificates]": "certificateType", "limit": "50"},
    )
    bundle_ok = bool(bundle and bundle.get("data") and bundle["data"]["id"] == bundle_resource_id)
    cert_ids = {item["id"] for item in (certs or {}).get("data") or []}
    return bundle_ok and cert_id in cert_ids


def ensure_profile(token: str, bundle_resource_id: str, cert_id: str) -> dict:
    for item in list_app_store_profiles(token):
        state = (item.get("attributes") or {}).get("profileState")
        if state != "ACTIVE":
            continue
        if profile_matches_bundle_and_cert(token, item["id"], bundle_resource_id, cert_id):
            return item

    # Replace a stale profile of the same name so the name stays stable for
    # PROVISIONING_PROFILE_SPECIFIER.
    for item in list_app_store_profiles(token):
        api_request("DELETE", f"/profiles/{item['id']}", token)

    created = api_request(
        "POST",
        "/profiles",
        token,
        body={
            "data": {
                "type": "profiles",
                "attributes": {
                    "name": PROFILE_NAME,
                    "profileType": PROFILE_TYPE,
                },
                "relationships": {
                    "bundleId": {
                        "data": {"type": "bundleIds", "id": bundle_resource_id}
                    },
                    "certificates": {
                        "data": [{"type": "certificates", "id": cert_id}]
                    },
                },
            }
        },
    )
    if not created or not created.get("data"):
        raise SystemExit("::error::App Store Connect did not create a provisioning profile.")
    return created["data"]


def write_profile(profile: dict, output_dir: str) -> tuple[str, str]:
    attrs = profile.get("attributes") or {}
    name = attrs.get("name") or PROFILE_NAME
    content = attrs.get("profileContent")
    if not content:
        raise SystemExit("::error::The provisioning profile had no profileContent.")
    os.makedirs(output_dir, exist_ok=True)
    # UUID from the profile is preferred as the filename Xcode looks for.
    uuid = attrs.get("uuid") or profile["id"]
    path = os.path.join(output_dir, f"{uuid}.mobileprovision")
    open(path, "wb").write(base64.b64decode(content))
    return name, path


def main():
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    bundle_id, p12_path, p12_password, output_dir = sys.argv[1:]
    if not os.path.isfile(p12_path):
        raise SystemExit(f"::error::No .p12 at {p12_path}")

    key_id, issuer_id, key_path = env_credentials()
    token = make_token(key_id, issuer_id, key_path)

    serial = p12_serial_hex(p12_path, p12_password)
    cert_id = find_certificate_id(token, serial)
    bundle_resource_id, _team = find_bundle_id_resource(token, bundle_id)
    profile = ensure_profile(token, bundle_resource_id, cert_id)
    name, path = write_profile(profile, output_dir)

    print(f"profile_name={name}")
    print(f"profile_path={path}")
    print(f"certificate_id={cert_id}")


if __name__ == "__main__":
    main()
