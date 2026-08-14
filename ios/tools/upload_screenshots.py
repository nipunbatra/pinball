#!/usr/bin/env python3
"""Upload App Store screenshots for the current version.

Apple's screenshot flow is three-legged: reserve an asset (which hands back
one or more pre-signed upload operations), PUT the bytes, then commit with an
MD5 of the source file so the service can verify what landed.
"""
import hashlib
import pathlib
import sys
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from asc import call  # noqa: E402

DISPLAY_TYPE = "APP_IPHONE_67"     # the 6.9/6.7-inch slot
SHOTS = ["01-menu.png", "02-play.png", "03-tours.png", "04-scores.png"]


def main():
    version_id = pathlib.Path("/tmp/nt_version_id").read_text().strip()

    status, out = call("GET", f"/v1/appStoreVersions/{version_id}"
                              "/appStoreVersionLocalizations")
    loc = next(l for l in out["data"] if l["attributes"]["locale"] == "en-US")

    # Reuse the set if a previous run made one.
    status, out = call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}"
                              "/appScreenshotSets")
    existing = [s for s in out.get("data", [])
                if s["attributes"]["screenshotDisplayType"] == DISPLAY_TYPE]
    if existing:
        set_id = existing[0]["id"]
        print(f"reusing screenshot set {set_id}")
    else:
        body = {"data": {"type": "appScreenshotSets",
                         "attributes": {"screenshotDisplayType": DISPLAY_TYPE},
                         "relationships": {"appStoreVersionLocalization": {
                             "data": {"type": "appStoreVersionLocalizations",
                                      "id": loc["id"]}}}}}
        status, out = call("POST", "/v1/appScreenshotSets", body)
        if status not in (200, 201):
            print("set creation failed:", status)
            for e in out.get("errors", [])[:3]:
                print("  ", e.get("title"), "|", str(e.get("detail"))[:200])
            return 1
        set_id = out["data"]["id"]
        print(f"created screenshot set {set_id}")

    base = pathlib.Path(__file__).parent.parent / "store/screenshots"
    for name in SHOTS:
        path = base / name
        blob = path.read_bytes()

        body = {"data": {"type": "appScreenshots",
                         "attributes": {"fileSize": len(blob), "fileName": name},
                         "relationships": {"appScreenshotSet": {
                             "data": {"type": "appScreenshotSets", "id": set_id}}}}}
        status, out = call("POST", "/v1/appScreenshots", body)
        if status not in (200, 201):
            print(f"  {name}: reserve failed {status}")
            for e in out.get("errors", [])[:2]:
                print("    ", e.get("title"), "|", str(e.get("detail"))[:200])
            continue

        shot_id = out["data"]["id"]
        for op in out["data"]["attributes"]["uploadOperations"]:
            chunk = blob[op["offset"]:op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], data=chunk, method=op["method"])
            for h in op["requestHeaders"]:
                req.add_header(h["name"], h["value"])
            urllib.request.urlopen(req).read()

        commit = {"data": {"type": "appScreenshots", "id": shot_id,
                           "attributes": {"uploaded": True,
                                          "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}}
        status, out = call("PATCH", f"/v1/appScreenshots/{shot_id}", commit)
        state = out.get("data", {}).get("attributes", {}).get("assetDeliveryState", {})
        print(f"  {name}: HTTP {status}  {state.get('state')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
