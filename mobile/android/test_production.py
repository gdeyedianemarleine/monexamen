"""Exécuter avec python3 android/test_production.py, hors réseau."""

from email.message import Message
from unittest import TestCase, main
from unittest.mock import patch

import production

API = "https://ecole.edu.ci/api/lessons"


class ProductionChecks(TestCase):
    def test_public_endpoint(self):
        self.assertEqual(production.validate_url(API), ("ecole.edu.ci", 443))

    def test_reject_invalid_urls(self):
        for value in (
            "", "http://ecole.edu.ci/api/lessons", API + "?token=a", API + "#a",
            "https://localhost/api/lessons", "https://127.0.0.1/api/lessons",
            "https://x.example.org/api/lessons", "https://utilisateur@ecole.edu.ci/api/lessons",
            "https://ecole.edu.ci:0/api/lessons", "https://ecole.edu.ci/api",
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                production.validate_url(value)

    @patch("production.socket.getaddrinfo", return_value=[(0, 0, 0, "", ("10.1.1.2", 443))])
    def test_private_dns(self, lookup):
        with self.assertRaises(ValueError):
            production.probe(API)

    @patch("production.http.client.HTTPSConnection")
    @patch("production.socket.getaddrinfo", return_value=[(0, 0, 0, "", ("8.8.8.8", 443))])
    def test_catalogue(self, lookup, connect):
        response = connect.return_value.getresponse.return_value
        response.headers = Message()
        response.headers["Content-Type"] = "application/json"
        response.status = 200
        response.read.return_value = b'{"role":null,"lessons":[]}'
        production.probe(API)
        response.status = 302
        with self.assertRaises(ValueError):
            production.probe(API)
        response.status = 200
        for data in (b'{}', b'{"role":"author","lessons":[]}', b'not json'):
            response.read.return_value = data
            with self.assertRaises(ValueError):
                production.probe(API)


if __name__ == "__main__":
    main()
