"""Verify a Zuber archive and optionally submit the exact tested bytes to CurseForge."""
import argparse
import http.client
import json
import os
from pathlib import Path
import re
import secrets
from zipfile import ZipFile


HOST = "wow.curseforge.com"
FOREVER = 88568
VERSION = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)"


def release_info(tag=None):
    toc = Path("Zuber/Zuber.toc").read_text(encoding="utf8")
    versions = re.findall(rf"^## Version: ({VERSION})$", toc, re.M)
    runtime = re.findall(r'^Z\.VERSION = "([^"]+)"$', Path("Zuber/Core.lua").read_text(encoding="utf8"), re.M)
    if len(versions) != 1 or versions != runtime:
        raise ValueError("The TOC and runtime must have the same major.minor.patch version.")
    version = versions[0]
    if tag is not None and tag != f"v{version}":
        raise ValueError(f"Expected the release tag v{version}.")
    interface = re.findall(r"^## Interface: (1)(60)([0-9]{2})$", toc, re.M)
    if len(interface) != 1:
        raise ValueError("Expected one WoW Forever interface in the TOC.")
    game = ".".join(str(int(n)) for n in interface[0])
    short = version[:-2] if version.endswith(".0") else version
    notes = Path(f"CurseForge/Changelog-{short}.md")
    if not notes.is_file() or not notes.read_text(encoding="utf8").strip():
        raise ValueError(f"Missing release notes in {notes}.")
    archive = Path(f"Zuber-{version}.zip")
    files = {p.as_posix(): p for p in Path("Zuber").rglob("*") if p.is_file()}
    with ZipFile(archive) as package:
        if sorted(package.namelist()) != sorted(files) or package.testzip() is not None:
            raise ValueError("Package contents differ from the Zuber folder.")
        for name, path in files.items():
            if path.is_symlink() or package.read(name) != path.read_bytes():
                raise ValueError(f"File mismatch for {name}.")
    return version, game, notes, archive


def request(path, token, body=None, content_type=None):
    # Use the token only as a header to a fixed HTTPS origin. Never follow
    # redirects, print response bodies, or automatically retry an upload.
    connection = http.client.HTTPSConnection(HOST, timeout=60)
    headers = {"X-Api-Token": token, "User-Agent": "Zuber-Release/1.0", "Accept": "application/json"}
    if content_type:
        headers["Content-Type"] = content_type
    try:
        connection.request("GET" if body is None else "POST", path, body, headers)
        response = connection.getresponse()
        if not 200 <= response.status < 300:
            raise ValueError(f"CurseForge returned HTTP {response.status}. Check the project and upload permissions.")
        return json.loads(response.read())
    except (OSError, http.client.HTTPException, json.JSONDecodeError, UnicodeError):
        raise ValueError("CurseForge request failed. Check the project files before retrying.") from None
    finally:
        connection.close()


def game_id(records, game):
    matches = [r.get("id") for r in records if isinstance(r, dict) and r.get("name") == game
               and str(r.get("gameVersionTypeID")) == str(FOREVER)]
    if len(matches) != 1 or type(matches[0]) is not int or matches[0] < 1:
        raise ValueError(f"Could not identify exactly one Forever {game} version on CurseForge.")
    return matches[0]


def multipart(metadata, archive):
    boundary = "Zuber" + secrets.token_hex(16)
    first = (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
             'Content-Type: application/json\r\n\r\n').encode()
    second = (f'\r\n--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{archive.name}"\r\n'
              'Content-Type: application/zip\r\n\r\n').encode()
    body = first + json.dumps(metadata).encode() + second + archive.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    return body, f"multipart/form-data; boundary={boundary}"


def submit(info, project, token, *, upload=False):
    if not re.fullmatch("[1-9][0-9]{0,9}", project):
        raise ValueError("Set the CF_PROJECT_ID Actions variable to Zuber's numeric project ID.")
    if not token or any(c.isspace() for c in token):
        raise ValueError("Set the CF_API_KEY Actions secret to a CurseForge author upload token.")
    version, game, notes, archive = info
    target = game_id(request("/api/game/versions", token), game)
    print(f"Resolved WoW Forever {game} to version {target} for project {project}.")
    if not upload:
        return
    metadata = {"displayName": f"Zuber {version}", "releaseType": "release", "gameVersions": [target],
                "changelogType": "markdown", "changelog": notes.read_text(encoding="utf8")}
    body, content_type = multipart(metadata, archive)
    result = request(f"/api/projects/{project}/upload-file", token, body, content_type)
    if not isinstance(result, dict) or type(result.get("id")) is not int or result["id"] < 1:
        raise ValueError("No upload ID was returned. Verify the project files before retrying.")
    print(f"CurseForge received file {result['id']}. Approval and distribution are handled by CurseForge.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=["verify", "preflight", "upload"])
    parser.add_argument("--tag")
    args = parser.parse_args()
    if args.operation == "upload" and not args.tag:
        parser.error("A matching --tag is required to publish.")
    info = release_info(args.tag)
    version, game, notes, archive = info
    print(f"Verified {archive} for WoW Forever {game}.")
    if args.operation == "verify" and os.getenv("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf8") as output:
            print(f"version={version}\narchive={archive.name}\nnotes={notes.as_posix()}", file=output)
    if args.operation != "verify":
        submit(info, os.getenv("CF_PROJECT_ID", ""), os.getenv("CF_API_KEY", ""), upload=args.operation == "upload")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        raise SystemExit(str(error)) from None
