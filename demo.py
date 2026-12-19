"""Démo locale en lecture seule, sans dépendance externe ni clé de connexion."""
from pathlib import Path
from http.server import ThreadingHTTPServer
import tempfile
import server


class DemoHandler(server.Handler):
    def role(self):
        if self.headers.get('Authorization'):
            raise server.Problem(403,"Démo sans compte. Utilisez server.py pour activer le circuit de publication.")
        return None


if __name__ == '__main__':
    if not (Path(__file__).parent / "mobile/build/web/main.dart.js").is_file():
        raise SystemExit("Compilation Flutter Web absente. Consultez README.md.")
    with tempfile.TemporaryDirectory() as folder:
        server.DB = str(Path(folder) / 'demo.sqlite')
        with ThreadingHTTPServer(('127.0.0.1',8765),DemoHandler) as http:
            print('Application Flutter     http://127.0.0.1:8765/app/')
            print('Studio pédagogique     http://127.0.0.1:8765/')
            print('Utilisez Ctrl+C pour arrêter la démonstration.')
            try:
                http.serve_forever()
            except KeyboardInterrupt:
                pass
