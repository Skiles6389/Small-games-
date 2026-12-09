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
import sys

from asc_auth import api_request, env_credentials, make_token  # noqa: F401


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
    key_id, issuer_id, key_path = env_credentials()
    token = make_token(key_id, issuer_id, key_path)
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
    team = pick_team(response or {}, bundle_id)
    if not team:
        raise SystemExit(
            f"::error::The bundle id {bundle_id} is not registered in this Apple "
            "Developer account. Register it first: developer.apple.com → "
            "Certificates, Identifiers & Profiles → Identifiers → + → App IDs."
        )
    print(team)


if __name__ == "__main__":
    main()
