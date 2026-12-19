"""Read-only verification through the authenticated MISSION administration API."""
import json
import os
from urllib.request import Request, build_opener, HTTPRedirectHandler


class FixedOrigin(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


if __name__ == "__main__":
    origin = "https://monexamen.vercel.app"
    if os.environ["MISSION_ORIGIN"] != origin:
        raise SystemExit("Origine de production non reconnue.")
    request = Request(origin + "/api/operations", data=b'{"action":"merchantStatus"}',
                      headers={"Content-Type": "application/json", "Origin": origin,
                               "Authorization": "Bearer " + os.environ["MISSION_ADMIN"]})
    with build_opener(FixedOrigin).open(request, timeout=20) as response:
        result = json.load(response)
    keys = ("connector", "http", "live", "merchant_active", "app_active", "webhook",
            "pass_courses", "sales_switch")
    print(json.dumps({k: result[k] for k in keys if type(result.get(k)) in (int, bool)}))
