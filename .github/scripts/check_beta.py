"""Read-only public checks. Never log URL query parameters, credentials or response bodies."""
import hashlib
import json
import os
from pathlib import Path
import re
import ssl
import subprocess
import sys
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import urlopen

ORIGIN = "https://kizuna-free-beta.onrender.com"
REPO = "Noorislam-XD/kizuna-mobile"
CERT = "8f7e02b9f86c1ad2d9829fc78e3616965590feb7ceda135b340dc8297fcca1b0"


def require(condition, error):
    if not condition:
        raise RuntimeError(error)


def get(url, limit=128 * 1024):
    for attempt in range(3):
        try:
            with urlopen(url, timeout=75) as response:
                require(response.status == 200, "Unexpected HTTP status")
                body = response.read(limit + 1)
                require(len(body) <= limit, "Response is too large")
                return body
        except (URLError, TimeoutError) as error:
            if attempt == 2 or (isinstance(error, HTTPError) and error.code < 500):
                raise RuntimeError(f"Request failed ({getattr(error, 'code', 'timeout or connection')})") from None
            time.sleep(10 * (attempt + 1))


def health():
    status = json.loads(get(ORIGIN + "/readyz"))
    require(status.get("status") == "ready" and status.get("database") == "ok", "Database or API unavailable")
    print("Service and database ready")
    for path, marker in [("/privacy", "Contact Kizuna"), ("/terms", "Community rules"),
                         ("/delete-account", "Delete your Kizuna account")]:
        require(marker in get(ORIGIN + path).decode(), f"Missing content on {path}")
        print(path, "OK")


def verify_release():
    # Use the public release list because the latest stable release excludes prereleases.
    releases = json.loads(subprocess.check_output([
        "gh", "api", f"repos/{REPO}/releases?per_page=50"
    ]))
    tag = os.getenv("RELEASE_TAG")
    published = [r for r in releases if not r["draft"] and (not tag or tag == r["tag_name"])]
    require(published, "No matching published release")
    release = max(published, key=lambda r: r["published_at"])
    tag = quote(release["tag_name"], safe="")
    assets = {a["name"]: a for a in release["assets"] if a["state"] == "uploaded"}
    names = [n for n in assets if re.fullmatch(r"Kizuna-[0-9A-Za-z.-]+\.apk", n)]
    require(len(names) == 1, "Expected one signed Kizuna APK")
    apk = names[0]
    source = apk[:-4] + "-source.zip"
    prefix = f"https://github.com/{REPO}/releases/download/{tag}/"
    manifest = get(prefix + "SHA256SUMS.txt").decode()
    for name, limit in [(source, 64 << 20), (apk, 256 << 20)]:
        require(name in assets, f"Missing {name}")
        body = get(prefix + name, limit)
        digest = hashlib.sha256(body).hexdigest()
        require(manifest.splitlines().count(f"{digest}  {name}") == 1, f"Incorrect checksum for {name}")
        require(assets[name].get("digest") == f"sha256:{digest}", f"GitHub digest differs for {name}")
        print(name, "verified", digest)
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "beta.apk"
        path.write_bytes(body)
        builds = Path(os.environ["ANDROID_HOME"]) / "build-tools"
        tools = max((p for p in builds.iterdir() if re.fullmatch(r"\d+\.\d+\.\d+", p.name)
                     and (p / "apksigner").is_file()), key=lambda p: tuple(map(int, p.name.split("."))))
        # apksigner text labels vary between Android SDK versions. Use the certificate itself.
        certs = subprocess.check_output([tools / "apksigner", "verify", "--print-certs-pem", path], text=True)
        blocks = re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", certs, re.S)
        fingerprints = [hashlib.sha256(ssl.PEM_cert_to_DER_cert(pem)).hexdigest() for pem in blocks]
        print("SDK", tools.name, "signing certificates", fingerprints)
        require(fingerprints == [CERT], "Unexpected Android signing certificate")
        info = subprocess.check_output([tools / "aapt", "dump", "badging", path], text=True)
        require("package: name='com.kizuna.beta'" in info, "Unexpected package ID")
        require("com.android.vending.BILLING" not in info, "GitHub beta should not include Play billing")
        print("Android signature, package and billing checks passed")


if __name__ == "__main__":
    {"health": health, "release": verify_release}[sys.argv[1]]()
