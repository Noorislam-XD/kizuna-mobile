#!/usr/bin/env python3
"""Run from the release checkout with ANDROID_HOME and android/key.properties
configured locally. Use an absolute storeFile path. Never commit signing files.
Creates verified release assets in dist without uploading them.
"""
import hashlib
import os
from pathlib import Path
import re
import shutil
import ssl
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
os.chdir(root)
base = "Kizuna-0.3.3-beta-15"
origin = "https://kizuna-free-beta.onrender.com"
cert = "8f7e02b9f86c1ad2d9829fc78e3616965590feb7ceda135b340dc8297fcca1b0"

def check(condition, message):
    if not condition:
        raise SystemExit(message)

def output(*args):
    return subprocess.check_output(args, text=True)

def verify(path):
    builds = Path(os.environ["ANDROID_HOME"]) / "build-tools"
    tools = max((p for p in builds.iterdir() if re.fullmatch(r"\d+\.\d+\.\d+", p.name)
                 and (p / "apksigner").is_file()), key=lambda p: tuple(map(int, p.name.split("."))))
    certs = output(tools / "apksigner", "verify", "--print-certs-pem", path)
    blocks = re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", certs, re.S)
    check([hashlib.sha256(ssl.PEM_cert_to_DER_cert(p)).hexdigest() for p in blocks] == [cert],
          "Wrong signing certificate. Do not publish.")
    info = output(tools / "aapt", "dump", "badging", path)
    check("package: name='com.kizuna.beta'" in info and "versionCode='15'" in info
          and "versionName='0.3.3-beta'" in info and "com.android.vending.BILLING" not in info,
          "Unexpected package, build, version or billing permission")

def build():
    key = root / "android/key.properties"
    check(key.is_file(), "Configure the original beta signing key in android/key.properties first.")
    tracked = output("git", "ls-files").splitlines()
    check(not any(p.lower().endswith((".jks", ".keystore", ".p12", "key.properties")) for p in tracked),
          "Signing files must not be tracked")
    check(not output("git", "status", "--porcelain", "--untracked-files=no").strip(), "Use a clean checkout")
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        source = work / (base + "-source.zip")
        subprocess.run(["git", "archive", "--format=zip", "-o", source, "HEAD"], check=True)
        project = work / "project"
        with zipfile.ZipFile(source) as archive:
            archive.extractall(project)
        gradlew = project / "android/gradlew"
        if gradlew.exists():
            gradlew.chmod(0o755)
        shutil.copyfile(key, project / "android/key.properties")
        subprocess.run(["flutter", "pub", "get", "--enforce-lockfile"], cwd=project, check=True)
        subprocess.run(["flutter", "build", "apk", "--release", "--no-pub",
                        "--dart-define=API_BASE_URL=" + origin], cwd=project, check=True)
        apk = work / (base + ".apk")
        shutil.copyfile(project / "build/app/outputs/flutter-apk/app-release.apk", apk)
        verify(apk)
        dest = root / "dist" / base
        dest.mkdir(parents=True, exist_ok=False)
        with (dest / "SHA256SUMS.txt").open("w") as manifest:
            for path in (apk, source):
                shutil.copyfile(path, dest / path.name)
                print(hashlib.sha256(path.read_bytes()).hexdigest(), path.name, sep="  ", file=manifest)
        print("Verified release assets:", dest)

if __name__ == "__main__":
    build()
