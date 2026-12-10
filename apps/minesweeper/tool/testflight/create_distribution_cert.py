#!/usr/bin/env python3
"""One-time: create an Apple iOS Distribution certificate and a .p12 for CI.

Run this on any machine with Python 3 and openssl (Linux is fine). Apple
will not let you download the private key of a certificate that already
exists, so this must be done once and the .p12 stored as GitHub secrets.
Do not run it on every CI build — accounts are capped at a few
distribution certificates.

Needs the same App Store Connect Admin API key the workflow uses:

    export ASC_KEY_ID=...
    export ASC_ISSUER_ID=...
    export ASC_KEY_PATH=/path/to/AuthKey_XXXX.p8
    export IOS_DIST_P12_PASSWORD='pick-a-password-and-keep-it'

    python3 create_distribution_cert.py

Writes AppleDistribution.p12 in the current directory and prints the
exact `gh secret set` commands for:

    IOS_DIST_P12_BASE64
    IOS_DIST_P12_PASSWORD
"""
from __future__ import annotations

import base64
import os
import subprocess
import sys
import tempfile

from asc_auth import api_request, env_credentials, make_token

# iOS App Store / Ad Hoc distribution certificate (shows as
# "Apple Distribution" in the developer portal).
CERT_TYPE = "IOS_DISTRIBUTION"
OUT_P12 = "AppleDistribution.p12"


def run(cmd, **kwargs):
    return subprocess.run(cmd, check=True, capture_output=True, **kwargs)


def list_distribution_certs(token: str) -> list[dict]:
    response = api_request(
        "GET",
        "/certificates",
        token,
        query={
            "filter[certificateType]": CERT_TYPE,
            "limit": "200",
        },
    )
    return list((response or {}).get("data") or [])


def main():
    password = os.environ.get("IOS_DIST_P12_PASSWORD", "").strip()
    if not password:
        raise SystemExit(
            "Set IOS_DIST_P12_PASSWORD to the password you want on the .p12 "
            "(you will also store it as the GitHub secret of the same name)."
        )
    key_id, issuer_id, key_path = env_credentials()
    token = make_token(key_id, issuer_id, key_path)

    existing = list_distribution_certs(token)
    if existing:
        print(f"This account already has {len(existing)} {CERT_TYPE} certificate(s):")
        for item in existing:
            attrs = item.get("attributes") or {}
            print(
                f"  - id={item.get('id')}  "
                f"name={attrs.get('name')!r}  "
                f"expires={attrs.get('expirationDate')}"
            )
        print()
        print(
            "Creating another uses up one of Apple's limited slots. If you "
            "still have the original .p12 for one of the above, use that "
            "instead of running this script. Continue only if you need a "
            "brand-new certificate."
        )
        print()
        if "--yes" not in sys.argv:
            answer = input("Create a new distribution certificate anyway? [y/N] ").strip()
            if answer.lower() not in ("y", "yes"):
                raise SystemExit("Stopped. No certificate was created.")

    with tempfile.TemporaryDirectory() as folder:
        key_file = os.path.join(folder, "dist.key")
        csr_file = os.path.join(folder, "dist.csr")
        cer_file = os.path.join(folder, "dist.cer")
        pem_file = os.path.join(folder, "dist.pem")

        run(["openssl", "genrsa", "-out", key_file, "2048"])
        # Apple accepts a minimal CSR; email/CN are not used for matching.
        run(
            [
                "openssl",
                "req",
                "-new",
                "-key",
                key_file,
                "-out",
                csr_file,
                "-subj",
                "/CN=Sudoku Distribution/C=US",
            ]
        )
        csr_pem = open(csr_file, encoding="utf-8").read()

        created = api_request(
            "POST",
            "/certificates",
            token,
            body={
                "data": {
                    "type": "certificates",
                    "attributes": {
                        "certificateType": CERT_TYPE,
                        "csrContent": csr_pem,
                    },
                }
            },
        )
        if not created or not created.get("data"):
            raise SystemExit("::error::App Store Connect returned no certificate.")
        cert_id = created["data"]["id"]
        cert_b64 = created["data"]["attributes"]["certificateContent"]
        open(cer_file, "wb").write(base64.b64decode(cert_b64))
        run(["openssl", "x509", "-inform", "DER", "-in", cer_file, "-out", pem_file])
        run(
            [
                "openssl",
                "pkcs12",
                "-export",
                "-inkey",
                key_file,
                "-in",
                pem_file,
                "-out",
                OUT_P12,
                "-passout",
                f"pass:{password}",
                "-name",
                "Apple Distribution",
            ]
        )

    p12_b64 = base64.b64encode(open(OUT_P12, "rb").read()).decode()
    print()
    print(f"Created certificate id={cert_id}")
    print(f"Wrote {OUT_P12} in {os.path.abspath('.')}")
    print()
    print("Store these two GitHub repository secrets (Settings → Secrets → Actions),")
    print("or with the GitHub CLI from this directory:")
    print()
    print(f"  gh secret set IOS_DIST_P12_BASE64 --body '{p12_b64}'")
    print(f"  gh secret set IOS_DIST_P12_PASSWORD --body '{password}'")
    print()
    print(
        "Keep AppleDistribution.p12 somewhere safe as well (password manager / "
        "encrypted backup). Apple will not give you the private key again."
    )


if __name__ == "__main__":
    main()
