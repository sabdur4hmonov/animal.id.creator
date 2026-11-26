import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_public_policy_matches_single_source_in_four_languages(client):
    path = ROOT / "privacy_policy/pilot-v1.json"
    raw = path.read_bytes()
    assert (ROOT / "mobile/assets/privacy/pilot-v1.json").read_bytes() == raw
    data = json.loads(raw)
    assert set(data["languages"]) == {"uz_Latn", "uz_Cyrl", "ru", "en"}
    for language, copy in data["languages"].items():
        response = client.get("/privacy", params={"lang": language})
        assert response.status_code == 200
        assert "default-src 'none'" in response.headers["content-security-policy"]
        assert copy["title"] in response.text
        assert data["source_url"] in response.text
        assert data["version"] in response.text
        content = html.unescape(response.text)
        assert all(title in content and body in content for title, body in copy["sections"])
        assert "set-cookie" not in response.headers
    assert client.get("/privacy", params={"lang": "invalid"}).status_code == 422
