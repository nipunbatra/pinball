#!/usr/bin/env python3
"""Minimal App Store Connect API client.

Authenticates with the API key already installed on this machine
(~/.appstoreconnect/issuer_id + private_keys/AuthKey_<KEYID>.p8) by signing an
ES256 JWT, so no Apple ID password or 2FA is involved. The key and the token are
never printed.

  ./asc.py GET  /v1/apps
  ./asc.py POST /v1/bundleIds '{"data": {...}}'
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

HOME = Path.home()
BASE = "https://api.appstoreconnect.apple.com"


def b64url(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def token(key_id: str) -> str:
    issuer = (HOME / ".appstoreconnect/issuer_id").read_text().strip()
    pem = (HOME / f".appstoreconnect/private_keys/AuthKey_{key_id}.p8").read_bytes()
    key = serialization.load_pem_private_key(pem, password=None)

    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    now = int(time.time())
    payload = {"iss": issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}
    signing_input = f"{b64url(json.dumps(header).encode())}." \
                    f"{b64url(json.dumps(payload).encode())}".encode()

    der = key.sign(signing_input, ec.ECDSA(hashes.SHA256()))
    r, s = decode_dss_signature(der)                      # ES256 wants raw r||s
    raw = r.to_bytes(32, "big") + s.to_bytes(32, "big")
    return f"{signing_input.decode()}.{b64url(raw)}"


def call(method: str, path: str, body=None, key_id=None):
    key_id = key_id or os.environ.get("ASC_KEY_ID")
    if not key_id:
        keys = sorted((HOME / ".appstoreconnect/private_keys").glob("AuthKey_*.p8"))
        if not keys:
            raise SystemExit("no API key found")
        key_id = keys[0].stem.replace("AuthKey_", "")

    url = path if path.startswith("http") else BASE + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {token(key_id)}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw.decode(errors="replace")[:800]}


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    method, path = sys.argv[1].upper(), sys.argv[2]
    payload = json.loads(sys.argv[3]) if len(sys.argv) > 3 else None
    status, out = call(method, path, payload)
    print(f"HTTP {status}")
    print(json.dumps(out, indent=2)[:4000])
