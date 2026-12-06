"""App Store signing for CI, through the App Store Connect API.

    python3 tools/asc_signing.py setup <out-dir> <bundle-id> [<bundle-id> ...]
    python3 tools/asc_signing.py cleanup <out-dir>

`setup` makes a temporary Apple Distribution certificate and an App Store profile
for each bundle ID, and writes into <out-dir>: dist.p12 (password in p12.pass),
one <bundle-id>.mobileprovision per ID, profiles.env (KEY=profile-name lines) and
state.json. `cleanup` revokes that certificate and deletes the profiles, so runs
never pile up certificates. Builds already uploaded are not affected by the revoke.

Reads ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH from the environment.
Needs: pip install pyjwt cryptography
"""
import base64
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request

import jwt
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

API = "https://api.appstoreconnect.apple.com/v1"


def token():
    key = open(os.environ["ASC_KEY_PATH"]).read()
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1000,
                       "aud": "appstoreconnect-v1"}, key, algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(),
                                          "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path} failed: {e.code} {e.read().decode()[:1500]}")


def setup(out, ids):
    os.makedirs(out, exist_ok=True)
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (x509.CertificateSigningRequestBuilder()
           .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "PawKeys CI")]))
           .sign(key, hashes.SHA256()))
    pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    cert = call("POST", "/certificates", {"data": {"type": "certificates", "attributes": {
        "csrContent": pem, "certificateType": "DISTRIBUTION"}}})["data"]
    state = {"certificate": cert["id"], "profiles": []}
    json.dump(state, open(os.path.join(out, "state.json"), "w"))
    der = base64.b64decode(cert["attributes"]["certificateContent"])
    password = secrets.token_hex(16)
    enc = (serialization.PrivateFormat.PKCS12.encryption_builder()  # 3DES/SHA1: what `security import` reads
           .kdf_rounds(50000)
           .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC)
           .hmac_hash(hashes.SHA1()).build(password.encode()))
    p12 = pkcs12.serialize_key_and_certificates(b"PawKeys CI", key, x509.load_der_x509_certificate(der),
                                                None, enc)
    open(os.path.join(out, "dist.p12"), "wb").write(p12)
    open(os.path.join(out, "p12.pass"), "w").write(password)

    env = []
    stamp = time.strftime("%Y%m%d%H%M%S")
    for ident in ids:
        found = call("GET", "/bundleIds?filter[identifier]=" + ident + "&limit=200")["data"]
        match = [b for b in found if b["attributes"]["identifier"] == ident]
        if not match:
            sys.exit(f"Bundle ID {ident} is not registered on this team.")
        name = f"PawKeys CI {ident} {stamp}"
        prof = call("POST", "/profiles", {"data": {
            "type": "profiles",
            "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
            "relationships": {
                "bundleId": {"data": {"type": "bundleIds", "id": match[0]["id"]}},
                "certificates": {"data": [{"type": "certificates", "id": cert["id"]}]}}}})["data"]
        state["profiles"].append(prof["id"])
        json.dump(state, open(os.path.join(out, "state.json"), "w"))
        open(os.path.join(out, ident + ".mobileprovision"), "wb").write(
            base64.b64decode(prof["attributes"]["profileContent"]))
        env.append(f"{ident}={name}")
    open(os.path.join(out, "profiles.env"), "w").write("\n".join(env) + "\n")
    print(f"Made certificate {cert['id']} and {len(ids)} App Store profiles.")


def cleanup(out):
    path = os.path.join(out, "state.json")
    if not os.path.exists(path):
        return
    state = json.load(open(path))
    for p in state["profiles"]:
        call("DELETE", "/profiles/" + p)
    call("DELETE", "/certificates/" + state["certificate"])
    print("Removed the temporary certificate and profiles.")


if __name__ == "__main__":
    if sys.argv[1] == "setup":
        setup(sys.argv[2], sys.argv[3:])
    else:
        cleanup(sys.argv[2])
