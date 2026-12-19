"""Start a private local studio, with session-only credentials for a demonstration."""
import os
import secrets
import sys
from pathlib import Path


def main():
    if not sys.stdout.isatty() or not sys.stdin.isatty():
        raise SystemExit("Lancez le studio depuis un terminal privé.")
    if os.getenv("MISSION_MODE", "local") != "local":
        raise SystemExit("Le studio de démonstration exige le mode local.")
    os.umask(0o077)
    folder = Path(os.environ.get("MISSION_LIBRARY", Path.home() / ".mission-studio")).resolve()
    folder.mkdir(exist_ok=True, mode=0o700)
    os.environ["MISSION_DB"] = str(folder / "atelier.sqlite")
    labels = {"SUPERADMIN": "Super administrateur", "AUTHOR": "Auteur", "REVIEWER": "Relecteur"}
    for role in labels:
        os.environ["MISSION_" + role] = secrets.token_urlsafe(30)
    import server
    port = server.validate_config()
    with server.ThreadingHTTPServer(("127.0.0.1", port), server.Handler) as http:
        print(f"Studio de démonstration • http://127.0.0.1:{port}/")
        print("Clés locales temporaires à garder privées. Pour les renouveler, redémarrez le studio.")
        for role, label in labels.items():
            print(label, os.environ["MISSION_" + role], sep="  ")
        print("Base locale persistante", server.DB)
        print("Arrêt avec Ctrl+C")
        try:
            http.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
