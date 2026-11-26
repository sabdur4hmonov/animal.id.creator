"""Generate the four-language review copy and the offline app's policy asset."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    raw = (ROOT / "privacy_policy/pilot-v1.json").read_bytes()
    policy = json.loads(raw)
    asset = ROOT / "mobile/assets/privacy/pilot-v1.json"
    asset.parent.mkdir(parents=True, exist_ok=True)
    asset.write_bytes(raw)
    lines = ["# Chorvam Privacy Policy", "", f"{policy['version']} · {policy['effective']}", ""]
    for lang, copy in policy["languages"].items():
        lines.extend([f"## {copy['title']} · {lang}", ""])
        for title, body in copy["sections"]:
            lines.extend([f"### {title}", "", body, ""])
        lines.extend([f"[LexUZ — Law O‘RQ-547]({policy['source_url']})", ""])
    (ROOT / "docs/PRIVACY_POLICY.md").write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
